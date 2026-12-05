extends Node
## Contas, entrada no jogo e gravação dos personagens (ADR 0002).
##
## Servidor: abre o Store quando o servidor sobe, autentica cada peer antes de o World
## criar o personagem e grava o progresso (na hora para XP/nível/classe/poções; a cada
## AUTOSAVE_INTERVAL s e ao sair para posição e recursos).
## Cliente: ao conectar num servidor, envia nome e senha (flags --account= e --password=,
## ou o painel de login).

## Emitido no servidor quando um peer entrou numa conta; o World cria o personagem.
signal authenticated(peer_id: int)
## Emitido no cliente com a resposta do servidor ao login.
signal login_result(ok: bool, message: String)

const LoginPanelScript := preload("res://src/client/login_panel.gd")

const AUTOSAVE_INTERVAL: float = 30.0
const AUTH_TIMEOUT: float = 60.0
const MAX_ATTEMPTS: int = 5
const NAME_MIN: int = 3
const NAME_MAX: int = 16
const PASSWORD_MIN: int = 6
const PASSWORD_MAX: int = 72
const LOCAL_ACCOUNT: String = "solo"

## Iterações do PBKDF2 para contas novas. Os testes baixam para rodar rápido.
var hash_iterations: int = Password.DEFAULT_ITERATIONS

var store: Store

## peer -> {account_id, account, character_id, character: Dictionary}
var _sessions: Dictionary = {}
## peer -> {task, name, ok, message, ...} enquanto o hash roda numa thread
var _pending: Dictionary = {}
## peer -> segundos desde que conectou sem entrar
var _unauthed: Dictionary = {}
var _attempts: Dictionary = {}
var _dirty: Dictionary = {}
var _flush_queued: bool = false
var _autosave_left: float = AUTOSAVE_INTERVAL
var _panel: CanvasLayer


func _ready() -> void:
	Network.server_started.connect(func(_port: int) -> void:
		if start_server(Store.default_path()) != OK:
			push_error("[session] não deu para abrir o banco; encerrando para não perder progresso")
			get_tree().quit(1))
	Network.connected_to_server.connect(_on_connected_to_server)


# --- Servidor -----------------------------------------------------------------


## Abre o banco e passa a exigir login. Chamado ao subir o servidor (ou pelos testes).
var _telemetry_on: bool = false


func start_server(db_path: String) -> Error:
	if store and store.is_open():
		return OK
	store = Store.new()
	_telemetry_on = db_path != ":memory:"  # testes com banco em memória não gravam telemetria
	var err: Error = store.open(db_path)
	if err != OK:
		push_error("[session] sem banco: os personagens não serão gravados")
		store = null
		return err
	print("[session] banco em %s (versão %d)" % [ProjectSettings.globalize_path(db_path), store.schema_version()])
	var purged: int = store.purge_expired_stash()
	if purged > 0:
		print("[session] guarda-volumes: %d itens vencidos apagados" % purged)
	for char_id: int in store.characters_with_chest():  # baú sem acampamento vivo: vai ao guarda-volumes
		var moved: int = store.move_chest_to_stash(char_id)
		if moved > 0:
			print("[session] baú de acampamento do personagem %d: %d itens no guarda-volumes" % [char_id, moved])
	if not multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.connect(_on_peer_connected)
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	return OK


func stop_server() -> void:
	save_all()
	_sessions.clear()
	_unauthed.clear()
	_attempts.clear()
	_dirty.clear()
	for peer: int in _pending.keys():
		WorkerThreadPool.wait_for_task_completion(_pending[peer]["task"])
	_pending.clear()
	if store:
		store.close()
		store = null


func is_authenticated(peer_id: int) -> bool:
	return _sessions.has(peer_id)


func account_name(peer_id: int) -> String:
	return _sessions[peer_id]["account"] if _sessions.has(peer_id) else ""


## Dados gravados do personagem do peer (vazio se não entrou).
func character_of(peer_id: int) -> Dictionary:
	return _sessions[peer_id]["character"] if _sessions.has(peer_id) else {}


## Entrada do jogador do próprio processo (listen server): confia no dono do banco,
## sem senha. Se a conta não existe, é criada com um hash aleatório (nenhuma senha
## entra nela pela rede).
func login_local(peer_id: int, name: String = "") -> void:
	if name.is_empty():
		name = _arg_value("--account=")
	if name.is_empty():
		name = LOCAL_ACCOUNT
	if not store:
		push_error("[session] login local sem banco")
		return
	var account: Dictionary = store.find_account(name)
	if not account.is_empty():
		_finish_login(peer_id, int(account["id"]), str(account["name"]))
		return
	var crypto := Crypto.new()
	var job: Dictionary = {
		"name": name, "salt": Password.new_salt(), "iter": hash_iterations, "account": {},
		"out": [crypto.generate_random_bytes(Password.HASH_BYTES)],
	}
	_complete_login(peer_id, job)


## Aplica o que está gravado ao personagem recém-criado e passa a gravar seu progresso.
func attach(player: Player) -> void:
	var data: Dictionary = character_of(player.peer_id)
	if data.is_empty() or player.stats == null:
		return
	player.stats.apply_save(data)
	var saved_pos := Vector3(float(data["pos_x"]), 0.0, float(data["pos_z"]))
	if WorldLayout.is_walkable(saved_pos):
		saved_pos.y = WorldLayout.height_at(saved_pos)
		player.position = saved_pos
	if player.inventory:
		player.inventory.load_rows(_sessions[player.peer_id].get("items", []))
		player.equipment.load_rows(_sessions[player.peer_id].get("equip", []))
		player.refresh_look()
		if player.is_local():  # remoto pede quando o nó chega (rpc_request_inventory)
			player.send_inventory()
	var peer: int = player.peer_id
	player.stats.progressed.connect(func() -> void: mark_dirty(peer))


## Grava os slots `changed` do inventário do jogador numa transação. Se falhar, volta
## o inventário para `snap` (tirado antes da operação) e retorna false.
func commit_inventory(player: Player, changed: PackedInt32Array, snap: Array) -> bool:
	return commit_items(player, changed, PackedInt32Array(), snap, [])


## Como commit_inventory, mas grava inventário e equipamento na mesma transação
## (equipar, desequipar, desgaste). Os snapshots são de antes da operação.
## `with_character`: grava também o personagem (ouro gasto junto com o serviço).
## Testes: a próxima gravação de itens falha (e desfaz), para provar a atomicidade.
var fail_next_commit: bool = false


func commit_items(player: Player, inv_changed: PackedInt32Array, equip_changed: PackedInt32Array,
		inv_snap: Array, equip_snap: Array, with_character: bool = false) -> bool:
	if inv_changed.is_empty() and equip_changed.is_empty() and not with_character:
		return true
	if fail_next_commit:  # testes: simula falha de gravação (economia §8 critério 7)
		fail_next_commit = false
		if not inv_changed.is_empty():
			player.inventory.restore(inv_snap)
		if not equip_changed.is_empty():
			player.equipment.restore(equip_snap)
		return false
	if not store or not _sessions.has(player.peer_id):
		return true  # sem banco (não deveria acontecer no jogo): fica só na memória
	var inv_changes: Dictionary = {}
	for slot: int in inv_changed:
		inv_changes[slot] = player.inventory.slots[slot]
	var eq_changes: Dictionary = {}
	for slot: int in equip_changed:
		eq_changes[slot] = player.equipment.slots[slot]
	var char_id: int = int(_sessions[player.peer_id]["character_id"])
	var ok: bool = store.transaction(func() -> bool:
		# Um item que troca de contêiner precisa sair do antigo antes de entrar no novo:
		# write_slots apaga por slot, e o UPDATE muda o contêiner pelo uid.
		var moving: PackedInt64Array = _uids(inv_changes) + _uids(eq_changes)
		return store.write_slots(char_id, Store.INVENTORY, inv_changes, moving) \
			and store.write_slots(char_id, Store.EQUIPMENT, eq_changes, moving) \
			and (not with_character or store.save_character(char_id, _character_data(player))))
	if not ok:
		if not inv_changed.is_empty():
			player.inventory.restore(inv_snap)
		if not equip_changed.is_empty():
			player.equipment.restore(equip_snap)
		push_error("[session] itens de %s não gravados; operação desfeita" % account_name(player.peer_id))
	return ok


## Troca entre jogadores (economia §3.8): grava os inventários e o ouro dos dois personagens
## numa transação só (ADR 0002). Falhou: desfaz os dois inventários e devolve false.
func commit_trade(pa: Player, pb: Player, changed_a: PackedInt32Array, changed_b: PackedInt32Array,
		snap_a: Array, snap_b: Array) -> bool:
	if fail_next_commit:  # testes: simula falha de gravação
		fail_next_commit = false
		pa.inventory.restore(snap_a)
		pb.inventory.restore(snap_b)
		return false
	if not store or not _sessions.has(pa.peer_id) or not _sessions.has(pb.peer_id):
		return true  # sem banco: fica só na memória
	var ca: Dictionary = {}
	for slot: int in changed_a:
		ca[slot] = pa.inventory.slots[slot]
	var cb: Dictionary = {}
	for slot: int in changed_b:
		cb[slot] = pb.inventory.slots[slot]
	var id_a: int = int(_sessions[pa.peer_id]["character_id"])
	var id_b: int = int(_sessions[pb.peer_id]["character_id"])
	var ok: bool = store.transaction(func() -> bool:
		var moving: PackedInt64Array = _uids(ca) + _uids(cb)
		return store.write_slots(id_a, Store.INVENTORY, ca, moving) \
			and store.write_slots(id_b, Store.INVENTORY, cb, moving) \
			and store.save_character(id_a, _character_data(pa)) \
			and store.save_character(id_b, _character_data(pb)))
	if not ok:
		pa.inventory.restore(snap_a)
		pb.inventory.restore(snap_b)
		push_error("[session] troca entre %s e %s não gravada; desfeita" % [account_name(pa.peer_id), account_name(pb.peer_id)])
	return ok


## Id do personagem do peer no banco, ou -1 (sem sessão).
func character_id_of(peer_id: int) -> int:
	return int(_sessions[peer_id]["character_id"]) if _sessions.has(peer_id) else -1


## Baú de acampamento (construcoes §3.6; ADR 0007 decisão 5): grava o inventário do dono e o
## baú numa transação só. Falhou: desfaz os dois e devolve false.
func commit_chest(player: Player, chest: Inventory, inv_changed: PackedInt32Array, chest_changed: PackedInt32Array,
		inv_snap: Array, chest_snap: Array) -> bool:
	if fail_next_commit:
		fail_next_commit = false
		player.inventory.restore(inv_snap)
		chest.restore(chest_snap)
		return false
	if not store or not _sessions.has(player.peer_id):
		return true
	var ci: Dictionary = {}
	for slot: int in inv_changed:
		ci[slot] = player.inventory.slots[slot]
	var cc: Dictionary = {}
	for slot: int in chest_changed:
		cc[slot] = chest.slots[slot]
	var id: int = int(_sessions[player.peer_id]["character_id"])
	var ok: bool = store.transaction(func() -> bool:
		var moving: PackedInt64Array = _uids(ci) + _uids(cc)
		return store.write_slots(id, Store.INVENTORY, ci, moving) and store.write_slots(id, Store.CHEST, cc, moving))
	if not ok:
		player.inventory.restore(inv_snap)
		chest.restore(chest_snap)
		push_error("[session] baú de %s não gravado; desfeito" % account_name(player.peer_id))
	return ok


func mark_dirty(peer_id: int) -> void:
	_dirty[peer_id] = true
	if not _flush_queued:
		_flush_queued = true
		_flush.call_deferred()


## Grava o personagem do peer agora. Retorna false se não havia o que gravar.
func save_player(peer_id: int) -> bool:
	if not store or not _sessions.has(peer_id):
		return false
	var world: World = World.find(self)
	var player: Player = world.get_player(peer_id) if world else null
	if player == null or player.stats == null:
		return false
	var data: Dictionary = _character_data(player)
	var ok: bool = store.transaction(func() -> bool:
		return store.save_character(int(_sessions[peer_id]["character_id"]), data))
	if ok:
		_sessions[peer_id]["character"].merge(data, true)
	return ok


func save_all() -> int:
	var count: int = 0
	for peer: int in _sessions:
		if save_player(peer):
			count += 1
	_dirty.clear()
	return count


var _clock_left: float = WorldClock.RESEND_S


func _process(delta: float) -> void:
	if not store:
		return
	_poll_pending()
	for peer: int in _unauthed.keys():
		_unauthed[peer] += delta
		if _unauthed[peer] > AUTH_TIMEOUT:
			_kick(peer, "tempo de login esgotado")
	_clock_left -= delta
	if _clock_left <= 0.0:  # reenvia a hora do mundo (ADR-0005)
		_clock_left = WorldClock.RESEND_S
		for peer: int in _sessions:
			if peer != multiplayer.get_unique_id() and multiplayer.get_peers().has(peer):
				_rpc_world_clock.rpc_id(peer, WorldClock.now())
	_autosave_left -= delta
	if _autosave_left <= 0.0:
		_autosave_left = AUTOSAVE_INTERVAL
		var n: int = save_all()
		if n > 0:
			print("[session] autosave: %d personagem(ns)" % n)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		if store:
			stop_server()


func _flush() -> void:
	_flush_queued = false
	for peer: int in _dirty.keys():
		save_player(peer)
	_dirty.clear()
	if store and _telemetry_on:
		Telemetry.flush()  # agregados de ouro junto com o save (economia §8 critério 9)


func _on_peer_connected(peer_id: int) -> void:
	_unauthed[peer_id] = 0.0


func _on_peer_disconnected(peer_id: int) -> void:
	# Roda antes do World remover o nó (queue_free é adiado), então ainda dá para gravar.
	if _sessions.has(peer_id):
		save_player(peer_id)
		print("[session] %s saiu (gravado)" % _sessions[peer_id]["account"])
	_sessions.erase(peer_id)
	_unauthed.erase(peer_id)
	_attempts.erase(peer_id)
	_dirty.erase(peer_id)
	# Um hash em andamento termina sozinho; o resultado é descartado em _poll_pending.


@rpc("any_peer", "reliable")
func _rpc_login(name: String, password: String) -> void:
	if multiplayer.is_server():
		begin_login(multiplayer.get_remote_sender_id(), name, password)


## Valida e dispara o hash. A resposta chega por _rpc_login_result (ou login_result,
## se `peer` for o próprio processo) e, em caso de sucesso, por `authenticated`.
func begin_login(peer: int, name: String, password: String) -> void:
	if not store:
		return
	if _sessions.has(peer) or _pending.has(peer):
		return
	_attempts[peer] = int(_attempts.get(peer, 0)) + 1
	if _attempts[peer] > MAX_ATTEMPTS:
		_kick(peer, "tentativas demais")
		return
	var reason: String = validate_credentials(name, password)
	if reason != "":
		_reply(peer, false, reason)
		return
	if _is_online(name):
		_reply(peer, false, "Essa conta já está em jogo.")
		return
	var account: Dictionary = store.find_account(name)
	if account.is_empty():
		_start_hash(peer, name, password, Password.new_salt(), hash_iterations, {})
	else:
		_start_hash(peer, name, password, account["pass_salt"], int(account["pass_iter"]), account)


static func validate_credentials(name: String, password: String) -> String:
	var re := RegEx.create_from_string("^[A-Za-z0-9_]{%d,%d}$" % [NAME_MIN, NAME_MAX])
	if re.search(name) == null:
		return "Nome deve ter de %d a %d letras, números ou _." % [NAME_MIN, NAME_MAX]
	if password.length() < PASSWORD_MIN or password.length() > PASSWORD_MAX:
		return "Senha deve ter de %d a %d caracteres." % [PASSWORD_MIN, PASSWORD_MAX]
	return ""


## O PBKDF2 leva centenas de ms: roda numa thread para não travar o servidor.
## `account` vazio = conta nova; senão compara com o hash gravado.
func _start_hash(peer: int, name: String, password: String, salt: PackedByteArray, iterations: int, account: Dictionary) -> void:
	# A thread só escreve em `out`; a thread principal só lê depois que a tarefa termina.
	var out: Array = [PackedByteArray()]
	var job: Dictionary = {"name": name, "salt": salt, "iter": iterations, "account": account, "out": out}
	job["task"] = WorkerThreadPool.add_task(func() -> void:
		out[0] = Password.pbkdf2(password, salt, iterations), false, "pbkdf2")
	_pending[peer] = job
	_unauthed.erase(peer)


func _poll_pending() -> void:
	for peer: int in _pending.keys():
		var job: Dictionary = _pending[peer]
		if not WorkerThreadPool.is_task_completed(job["task"]):
			continue
		WorkerThreadPool.wait_for_task_completion(job["task"])
		_pending.erase(peer)
		if not _peer_present(peer):
			continue  # desconectou durante o hash
		_complete_login(peer, job)


func _complete_login(peer: int, job: Dictionary) -> void:
	var account: Dictionary = job["account"]
	var name: String = job["name"]
	if account.is_empty():
		var created: Array = [-1]
		var ok: bool = store.transaction(func() -> bool:
			var id: int = store.create_account(name, job["out"][0], job["salt"], job["iter"])
			if id < 0:
				return false
			created[0] = id
			var char_id: int = store.create_character(id, name, _new_character_data())
			return char_id >= 0 and store.write_slots(char_id, Store.INVENTORY, _starting_slots()) \
				and store.write_slots(char_id, Store.EQUIPMENT, _starting_equipment()))
		if not ok:
			_retry_or_reply(peer, "Esse nome já está em uso.")
			return
		print("[session] conta nova: %s" % name)
		_finish_login(peer, created[0], name)
		return
	if not Password.constant_time_equal(job["out"][0], account["pass_hash"]):
		_retry_or_reply(peer, "Nome ou senha incorretos.")
		return
	if _is_online(name):
		_reply(peer, false, "Essa conta já está em jogo.")
		return
	_finish_login(peer, int(account["id"]), str(account["name"]))


func _finish_login(peer: int, account_id: int, name: String) -> void:
	var character: Dictionary = store.load_character(account_id)
	if character.is_empty():  # conta sem personagem (não deveria acontecer hoje)
		var data: Dictionary = _new_character_data()
		store.transaction(func() -> bool:
			var char_id: int = store.create_character(account_id, name, data)
			return char_id >= 0 and store.write_slots(char_id, Store.INVENTORY, _starting_slots()) \
				and store.write_slots(char_id, Store.EQUIPMENT, _starting_equipment()))
		character = store.load_character(account_id)
	if character.is_empty():
		_reply(peer, false, "Erro ao carregar o personagem.")
		return
	_sessions[peer] = {
		"account_id": account_id, "account": name,
		"character_id": int(character["id"]), "character": character,
		"items": store.load_items(int(character["id"])),
		"equip": store.load_items(int(character["id"]), Store.EQUIPMENT),
	}
	_unauthed.erase(peer)
	_attempts.erase(peer)
	print("[session] %s entrou (peer %d, nível %d)" % [name, peer, int(character["level"])])
	if peer != multiplayer.get_unique_id():
		_reply(peer, true, "")
		_rpc_world_clock.rpc_id(peer, WorldClock.now())  # hora do mundo (ADR-0005)
	authenticated.emit(peer)


func _retry_or_reply(peer: int, message: String) -> void:
	if peer == multiplayer.get_unique_id():
		push_warning("[session] login local falhou: %s" % message)
	else:
		_unauthed[peer] = 0.0
	_reply(peer, false, message)


func _reply(peer: int, ok: bool, message: String) -> void:
	if peer == multiplayer.get_unique_id():
		login_result.emit(ok, message)
	else:
		_rpc_login_result.rpc_id(peer, ok, message)


func _kick(peer: int, why: String) -> void:
	print("[session] desconectando peer %d: %s" % [peer, why])
	_unauthed.erase(peer)
	var mp: MultiplayerPeer = multiplayer.multiplayer_peer
	if mp:
		mp.disconnect_peer(peer)


func _peer_present(peer: int) -> bool:
	return peer == multiplayer.get_unique_id() or peer in multiplayer.get_peers()


func _is_online(name: String) -> bool:
	for s: Dictionary in _sessions.values():
		if str(s["account"]).to_lower() == name.to_lower():
			return true
	for job: Dictionary in _pending.values():
		if str(job["name"]).to_lower() == name.to_lower() and job["account"].is_empty():
			return true
	return false


## Slots do inventário inicial: {slot: instância}.
static func _starting_slots() -> Dictionary:
	var inv := Inventory.new()
	for pair: Array in Items.starting_items():
		inv.add(pair[0], pair[1])
	var out: Dictionary = {}
	for i: int in inv.size():
		if inv.slots[i] != null:
			out[i] = inv.slots[i]
	return out


static func _character_data(player: Player) -> Dictionary:
	var data: Dictionary = player.stats.to_save()
	data["pos_x"] = player.position.x
	data["pos_z"] = player.position.z
	return data


static func _uids(changes: Dictionary) -> PackedInt64Array:
	var out: PackedInt64Array = []
	for it: Variant in changes.values():
		if it != null and int(it["uid"]) > 0:
			out.append(int(it["uid"]))
	return out


## Equipamento inicial (kit do Vagante): {slot: instância}.
static func _starting_equipment() -> Dictionary:
	var out: Dictionary = {}
	for def: String in Items.CLASS_KIT[GameClasses.Id.VAGANTE]:
		if not def.is_empty():
			out[int(Items.gear(def)["slot"])] = Items.new_gear(def)
	return out


static func _new_character_data() -> Dictionary:
	var stats := CharacterStats.new()
	var data: Dictionary = stats.to_save()
	var spawn: Vector3 = WorldLayout.spawn_point()
	data["pos_x"] = spawn.x
	data["pos_z"] = spawn.z
	return data


# --- Cliente ------------------------------------------------------------------


## Envia nome e senha ao servidor.
func login(name: String, password: String) -> void:
	_rpc_login.rpc_id(1, name, password)


## Cliente: hora do servidor para o relógio do mundo (ADR-0005 decisão 1).
@rpc("authority", "reliable")
func _rpc_world_clock(server_unix: float) -> void:
	var rtt: float = 0.0
	var peer: MultiplayerPeer = multiplayer.multiplayer_peer
	if peer is ENetMultiplayerPeer:
		var server: ENetPacketPeer = (peer as ENetMultiplayerPeer).get_peer(1)
		if server:
			rtt = server.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)
	if WorldClock.set_offset(server_unix, rtt):
		print("[session] relógio do mundo: desvio %.1f s" % WorldClock.offset)


@rpc("authority", "reliable")
func _rpc_login_result(ok: bool, message: String) -> void:
	login_result.emit(ok, message)


func _on_connected_to_server() -> void:
	var name: String = _arg_value("--account=")
	var password: String = _arg_value("--password=")
	if not name.is_empty() and not password.is_empty():
		login_result.connect(func(ok: bool, message: String) -> void:
			if ok:
				print("[session] entrou como %s" % name)
			else:
				print("[session] login recusado: %s" % message)
				if Network.has_flag("--smoke-test"):
					get_tree().quit(1), CONNECT_ONE_SHOT)
		login(name, password)
		return
	if not World.visuals_enabled():
		push_error("[session] cliente sem janela precisa de --account= e --password=")
		return
	_panel = LoginPanelScript.new()
	get_tree().root.add_child(_panel)
	_panel.submitted.connect(login)
	login_result.connect(_panel.show_result)


static func _arg_value(prefix: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(prefix):
			return arg.substr(prefix.length())
	return ""
