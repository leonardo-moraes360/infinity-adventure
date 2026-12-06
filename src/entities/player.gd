class_name Player
extends Node3D
## Personagem de um jogador. O servidor simula; o cliente só envia intenções por RPC
## e desenha o estado replicado pelo MultiplayerSynchronizer.

signal notified(text: String)
signal state_changed
## Cliente: o inventário do próprio jogador mudou (inventory_view, carry).
signal inventory_changed

## Visual em camadas (corpo da classe por sexo, arma, cabeça), compostas no cliente.
const LAYER_DIR: String = "res://assets/art/personagens/"
const VAGANTE_MOD_DIR: String = LAYER_DIR + "vagantes/modulares/"
const SHEET: String = LAYER_DIR + "corpo/vagante_m.png"
## Ciclo de variações de idle dos Vagantes (Síntese 5 · 10 animações).
const VAGANTE_IDLE_CYCLE: Array[StringName] = [&"idle_1", &"idle_2", &"idle_1", &"idle_3"]
const VAGANTE_IDLE_SWITCH_SEC: float = 4.5
## Cabeça sem nada equipado: o estilo de cabelo da aparência (D18).
const DEFAULT_HAIR: String = "cabelo_curto"
const RESPAWN_TIME: float = 3.0
## Quanto cada ponto de defesa tira do dano recebido.
const DEFENSE_FACTOR: float = 0.5
const TrapScene: PackedScene = preload("res://scenes/entities/trap.tscn")
const SpiritScene: PackedScene = preload("res://scenes/entities/spirit.tscn")
const PetScene: PackedScene = preload("res://scenes/entities/pet.tscn")
## Intervalo entre passos (som) enquanto anda.
const STEP_INTERVAL: float = 0.34
## Som de ataque por classe (assets/audio/README.md).
const ATTACK_SOUNDS: Dictionary = {
	GameClasses.Id.VAGANTE: &"golpe_espada",
	GameClasses.Id.GUERREIRO: &"golpe_espada",
	GameClasses.Id.ARQUEIRO: &"disparo_flecha",
	GameClasses.Id.MAGO: &"graca_fogo",  # Graça soa limpa (som §3.6)
	GameClasses.Id.CURADOR: &"graca_luz",
	GameClasses.Id.INVOCADOR: &"graca_sombra",
	GameClasses.Id.VAGANTE_GRACA: &"graca_centelha",
}
## Família de som por tipo de arma (som §3.5): antecipa_<família> e ataque_<família>.
const WEAPON_SOUND_FAMILY: Dictionary = {"porrete": "contundente"}
## Corpo usado enquanto a classe não tem arte própria (Vagantes M/F × Sem/Com Graça já têm arte própria).
const BODY_FALLBACK: Dictionary = {}
## Tags dos placeholders antigos (4 direções, lado espelhado).
const LEGACY_ANIMS: Dictionary = {
	"andar": {"s": "walk_down", "so": "walk_down", "sl": "walk_down", "n": "walk_up",
		"no": "walk_up", "nl": "walk_up", "l": "walk_side", "o": "walk_side", "flip_left": true},
}

## Replicados (ver scenes/entities/player.tscn).
@export var facing: int = Dir8.S  ## Dir8, relativo à tela
@export var moving: bool = false
@export var state: Dictionary = {}
## Ação corrente (ADR-0004 decisão 3): ActionView.SEQ..FLAGS. Muda só no início e no
## cancelamento; as fases o cliente deriva.
@export var action: PackedInt32Array = PackedInt32Array()

var peer_id: int = 1
var stats: CharacterStats  ## só existe no servidor
var inventory: Inventory  ## só existe no servidor
var equipment: Inventory  ## só existe no servidor; slots = Items.Slot
## Cliente (só o dono): o equipamento, no mesmo formato de inventory_view.
var equipment_view: Array = []
## Cliente (só o dono): o que o servidor mandou do inventário. Por slot, [def, qty] ou null.
var inventory_view: Array = []
## Cliente (só o dono): peso carregado e máximo, em kg.
var carry: Vector2 = Vector2.ZERO
## Cliente (só o dono): ouro.
var gold: int = 0
var _stuck_warned: bool = false

var _input_dir: Vector3 = Vector3.ZERO
var _respawn_left: float = 0.0
var _sprite: AnimatedSprite3D
var _label: Label3D
## Cliente: leitura do `action` e predição do dono.
var _view: ActionView = ActionView.new()
## Cliente: efeito da ação recebida esperando o fim do preparo [s restantes, code, aim].
var _pending_fx: Array = []
## Cliente: voz da antecipação em andamento (cortada no cancelamento).
var _antecipa: Node
## Cliente: animação cartum no motor (story animacao/001–003).
var anim: SpriteMotion
var _anim_last_pos: Vector3 = Vector3.ZERO
var _anim_speed: float = 0.0
var _was_dead: bool = false
## Servidor: último view_tick mandado pelo dono (esquiva compensada, story combate/006).
var last_view_tick: int = 0
## Servidor: view_tick do comando de Rolamento em execução.
var _roll_view_tick: int = 0
## Servidor: histórico curto, i-frames de Rolamento e mordidas pendentes (ADR-0004 decisão 6).
var dodge: DodgeHistory = DodgeHistory.new()
## Testes: RTT fixo em ms (< 0 = medir no ENetPacketPeer).
var rtt_override_ms: float = -1.0
var _attack_anim_left: float = 0.0
var _visual_combo: int = 0
var _visual_combo_left: float = 0.0
var _oneshot_anim: StringName = &""
var _oneshot_left: float = 0.0
var _idle_var_idx: int = 0
var _idle_var_timer: float = VAGANTE_IDLE_SWITCH_SEC
var _step_left: float = 0.0
var _steps: int = 0
var _last_sound_state: Dictionary = {}


func _enter_tree() -> void:
	peer_id = str(name).to_int()


func _ready() -> void:
	add_to_group("players")
	_gather_rng.randomize()
	_craft_rng.randomize()
	if multiplayer.is_server():
		stats = CharacterStats.new()
		stats.leveled_up.connect(_on_leveled_up)
		stats.gold_moved.connect(func(amount: int, reason: String) -> void:  # telemetria de ouro
			Telemetry.gold(Session.account_name(peer_id), stats.level, reason, amount))
		inventory = Inventory.new()
		equipment = Inventory.new(Items.Slot.size())
		_publish_state()
	elif is_local():
		rpc_request_inventory.rpc_id(1)
	if World.visuals_enabled():
		_build_visuals()


func is_local() -> bool:
	return peer_id == multiplayer.get_unique_id()


func is_dead() -> bool:
	return int(state.get("hp", 1)) <= 0


func class_id() -> int:
	return int(state.get("class_id", GameClasses.Id.VAGANTE))


# --- RPCs: cliente → servidor -------------------------------------------------

@rpc("any_peer", "call_local", "unreliable_ordered")
func rpc_input(dir: Vector2) -> void:
	if not _from_owner():
		return
	_input_dir = Iso.screen_to_world(dir.limit_length(1.0))


## Skills (D5, D8): subir rank, pôr na barra, usar e refazer os pontos.
@rpc("any_peer", "call_local", "reliable")
func rpc_skill_up(id: String) -> void:
	if _from_owner():
		server_skill_up(id)


@rpc("any_peer", "call_local", "reliable")
func rpc_choose_variant(id: String, v: String) -> void:
	if _from_owner():
		server_choose_variant(id, v)


@rpc("any_peer", "call_local", "reliable")
func rpc_bind_skill(slot: int, id: String) -> void:
	if _from_owner():
		server_bind_skill(slot, id)


@rpc("any_peer", "call_local", "reliable")
func rpc_cast(slot: int, dir: Vector2, client_seq: int, view_tick: int) -> void:
	if _from_owner():
		last_view_tick = view_tick
		server_cast(slot, dir, client_seq)


@rpc("any_peer", "call_local", "reliable")
func rpc_respec() -> void:
	if _from_owner():
		server_respec()


## Ataque na direção da mira (x, z no chão). Vector2.ZERO = mira assistida (tecla).
@rpc("any_peer", "call_local", "reliable")
func rpc_attack(dir: Vector2, client_seq: int, view_tick: int) -> void:
	if _from_owner():
		last_view_tick = view_tick
		server_attack(dir, client_seq)


@rpc("any_peer", "call_local", "reliable")
func rpc_use_potion(kind: int) -> void:
	if _from_owner():
		server_use_potion(kind)


@rpc("any_peer", "call_local", "reliable")
func rpc_evolve(target_class: int) -> void:
	if _from_owner():
		server_evolve(target_class)


@rpc("any_peer", "call_local", "reliable")
func rpc_request_inventory() -> void:
	if _from_owner():
		send_inventory()


@rpc("any_peer", "call_local", "reliable")
func rpc_move_item(from: int, to: int, qty: int) -> void:
	if _from_owner():
		server_move_item(from, to, qty)


@rpc("any_peer", "call_local", "reliable")
func rpc_use_item(slot: int) -> void:
	if _from_owner():
		server_use_item(slot)


@rpc("any_peer", "call_local", "reliable")
func rpc_equip(inv_slot: int) -> void:
	if _from_owner():
		server_equip(inv_slot)


@rpc("any_peer", "call_local", "reliable")
func rpc_unequip(equip_slot: int, to_slot: int) -> void:
	if _from_owner():
		server_unequip(equip_slot, to_slot)


## Criação (grátis, uma vez) ou mudança de aparência no NPC (paga). D2, D18.
@rpc("any_peer", "call_local", "reliable")
func rpc_customize(look: Dictionary, grace: bool = false) -> void:
	if _from_owner():
		server_customize(look, grace)


## Tratar a Exposição com a curandeira.
## Coleta ou pesca no ponto mais perto (D11).
@rpc("any_peer", "call_local", "reliable")
func rpc_gather() -> void:
	if not _from_owner():
		return
	if not _gather.is_empty() and _gather.get("bite", -1.0) >= 0.0:
		server_hook()  # G durante a pesca: fisgada (oficios §3.2 item 4)
	else:
		server_start_gather()


## Pede ao mercador as ferramentas de coleta que faltam.
@rpc("any_peer", "call_local", "reliable")
func rpc_ask_tools() -> void:
	if _from_owner():
		server_give_tools()


## Missão com o aldeão do tipo `kind` (aceitar ou entregar).
@rpc("any_peer", "call_local", "reliable")
func rpc_quest_talk(kind: String) -> void:
	if _from_owner():
		server_quest_talk(kind)


@rpc("any_peer", "call_local", "reliable")
func rpc_buy(def: String) -> void:
	if _from_owner():
		server_buy(def)


@rpc("any_peer", "call_local", "reliable")
func rpc_sell(def: String, qty: int, confirm_zero: bool) -> void:
	if _from_owner():
		server_sell(def, qty, confirm_zero)


## Opções que o aldeão oferece a este jogador (npcs §3.3): serviço do perfil e missões.
## Vazio = só conversa (balão). Ids: conserto, tratamento, loja, visual, missao.
func npc_offers(v: Villager) -> Array:
	var out: Array = []
	match String(Villager.profile(v.kind).get("servico", "")):
		"conserto":
			out.append("conserto")
		"tratamento":
			if not stats.has_grace():  # com Graça a opção não aparece (economia §5)
				out.append("tratamento")
		"loja":
			out.append("loja")
		"visual":
			out.append("visual")
	if v.kind in state.get("missao_npc", []):
		out.append("missao")
	for craft: String in Crafts.TRAINERS:  # escolha do ramo no 50 (oficios §3.1; D20, V37)
		if String(Crafts.TRAINERS[craft]) == v.kind and Crafts.lock_reason(stats.crafts, craft) == Crafts.LOCK_BRANCH:
			for branch: String in Crafts.BRANCHES[craft]:
				out.append(["ramo:%s:%s" % [craft, branch], "Ramo de %s: %s (definitivo)" % [Crafts.NAMES[craft], branch.replace("_", " ")], true])
	return out


## G num aldeão (npcs §3.3): segura o NPC 6 s e responde ao dono com balão (só conversa) ou
## caixa com retrato (serviço ou missão). A fala é escolhida no servidor para este jogador.
@rpc("any_peer", "call_local", "reliable")
func rpc_talk_villager(villager_name: String) -> void:
	if _from_owner():
		server_talk_villager(villager_name)


func server_talk_villager(villager_name: String) -> void:
	var world: World = World.find(self)
	var v: Node = world.villagers.get_node_or_null(villager_name) if world else null
	if not v is Villager or (v as Villager).position.distance_to(position) > WorldLayout.INTERACT_RADIUS + 1.0:
		return
	var vil: Villager = v
	vil.hold()
	var line: String = vil.talk_line(self)
	var offers: Array = npc_offers(vil)
	if peer_id == multiplayer.get_unique_id():
		rpc_npc_talk(villager_name, line, offers)
	elif multiplayer.get_peers().has(peer_id):
		rpc_npc_talk.rpc_id(peer_id, villager_name, line, offers)


## Cliente: resposta do G (balão ou caixa); o ClientMain apresenta.
signal npc_talked(villager_name: String, line: String, offers: Array)


@rpc("authority", "call_local", "reliable")
func rpc_npc_talk(villager_name: String, line: String, offers: Array) -> void:
	play_npc_talk_anim()
	npc_talked.emit(villager_name, line, offers)


## G num aldeão: o servidor segura ele parado (npcs §3.2).
@rpc("any_peer", "call_local", "reliable")
func rpc_hold_villager(villager_name: String) -> void:
	if not _from_owner():
		return
	var world: World = World.find(self)
	var v: Node = world.villagers.get_node_or_null(villager_name) if world else null
	if v is Villager and (v as Villager).position.distance_to(position) <= WorldLayout.INTERACT_RADIUS + 1.0:
		(v as Villager).hold()
		_on_quest_steps(Quests.on_talk(stats.quests, (v as Villager).kind))  # passos "falar" (missoes §3.3)


@rpc("any_peer", "call_local", "reliable")
func rpc_treat_exposure() -> void:
	if _from_owner():
		server_treat_exposure()


## Conserto no ferreiro. container: 0 inventário, 1 equipamento; slot -1 = tudo.
@rpc("any_peer", "call_local", "reliable")
func rpc_repair(container: int, slot: int) -> void:
	if _from_owner():
		server_repair(container, slot)


@rpc("any_peer", "call_local", "reliable")
func rpc_pick_up() -> void:
	if _from_owner():
		server_pick_up()


@rpc("any_peer", "call_local", "reliable")
func rpc_discard_item(slot: int) -> void:
	if _from_owner():
		server_discard_item(slot)


## Atalho de teste: só funciona quando o servidor roda em build de debug.
@rpc("any_peer", "call_local", "reliable")
func rpc_debug_xp() -> void:
	if _from_owner() and OS.is_debug_build():
		server_grant_xp(500)


# --- Troca entre jogadores (economia §3.8) -------------------------------------------

signal trade_viewed(view: Dictionary)


## Pede troca ao jogador `peer`, ou age na troca aberta ("aceitar", "recusar", "oferta",
## "travar", "confirmar", "cancelar"). `items` = [[slot, def, qty]]. Devolve "" ou o motivo.
func server_trade(action: String, peer: int = 0, items: Array = [], gold: int = 0) -> String:
	var world: World = World.find(self)
	if world == null or world.trade_desk == null:
		return "sem mesa"
	var why: String = ""
	if action == "pedir":
		var other: Player = world.get_player(peer)
		why = world.trade_desk.request(self, other, Time.get_ticks_msec() / 1000.0)
		if why == "" and other:
			var who: String = Session.account_name(peer_id)
			other.notify("%s quer trocar com você." % (who if who != "" else "J%d" % peer_id))
		elif why != "":
			notify(why)
		return why
	return world.trade_desk.act(self, action, items, gold)


@rpc("any_peer", "call_local", "reliable")
func rpc_trade(action: String, peer: int, items: Array, gold: int) -> void:
	if _from_owner():
		server_trade(action, peer, items, gold)


## Manda a vista da troca ao dono ({} = fechou).
func send_trade_view(view: Dictionary) -> void:
	if peer_id == multiplayer.get_unique_id():
		trade_viewed.emit(view)
	elif multiplayer.get_peers().has(peer_id):
		rpc_trade_view.rpc_id(peer_id, view)


@rpc("authority", "call_local", "reliable")
func rpc_trade_view(view: Dictionary) -> void:
	trade_viewed.emit(view)


# --- Sonhos vazados (historia-e-progressao §3.6) ----------------------------------

signal dreamed(text: String, seconds: float)
var _dream_check_left: float = 0.0
var _last_dream_at: float = -100000.0


## Servidor: a cada `checa_s`, vê se um fragmento novo cabe e manda ao dono.
func _tick_dreams(delta: float) -> void:
	_dream_check_left -= delta
	if _dream_check_left > 0.0:
		return
	var cfg: Dictionary = Dreams.data()
	_dream_check_left = float(cfg.get("checa_s", 2.0))
	if _now() - _last_dream_at < float(cfg.get("intervalo_s", 90.0)):
		return
	var zone: int = WorldLayout.zone(floori(position.x), floori(position.z))
	var night: bool = WorldClock.is_rule_night(WorldClock.day_phase())
	var d: Dictionary = Dreams.next_dream(stats.story, stats.exposure, zone, night, stats.has_grace())
	if d.is_empty():
		return
	_last_dream_at = _now()
	Dreams.mark_seen(stats.story, String(d["id"]))
	stats.progressed.emit()
	var secs: float = float(cfg.get("duracao_s", 4.0))
	if peer_id == multiplayer.get_unique_id():
		dreamed.emit(String(d["texto"]), secs)
	elif multiplayer.get_peers().has(peer_id):
		rpc_dream.rpc_id(peer_id, String(d["texto"]), secs)


@rpc("authority", "call_local", "reliable")
func rpc_dream(text: String, seconds: float) -> void:
	dreamed.emit(text, seconds)


# --- RPCs: servidor → dono ----------------------------------------------------

@rpc("authority", "call_local", "reliable")
func rpc_notify(text: String) -> void:
	notified.emit(text)


@rpc("authority", "call_local", "reliable")
func rpc_inventory(view: Array, equip_view: Array, weight: float, max_weight: float, gold_now: int) -> void:
	inventory_view = view
	equipment_view = equip_view
	gold = gold_now
	carry = Vector2(weight, max_weight)
	inventory_changed.emit()


## Som que só o dono do personagem ouve (ação recusada, ataque sem alvo...).
@rpc("authority", "call_local", "reliable")
func rpc_cue(id: StringName, pitch: float = 0.0) -> void:
	Sfx.play(id, null, 0.0, {"pitch": pitch} if pitch != 0.0 else {})
	if id == &"queima_zumbido":  # Queimado levando dano: o mundo abafa por um instante (som §3.6)
		Sfx.muffle(1.5)
	if id == &"ataque_erro" and _sprite:  # golpe sem alvo: "errou" só para o dono
		FloatingText.pop(FloatingText.Kind.ERROU, 0, 0.0, self)
	if id == &"ataque_erro" or id == &"ui_erro":
		if _view.refuse():
			_cut_attack_anim()


func _from_owner() -> bool:
	return multiplayer.is_server() and multiplayer.get_remote_sender_id() == peer_id


## Circuito a até 10 m do guarda (npcs §3.5): aviso; 3 no mesmo dia de jogo → Vila −20.
func _circuit_seen_by_guard() -> void:
	var world: World = World.find(self)
	if world == null:
		return
	var r: float = float(Reputation.cfg()["circuito_guarda"]["raio_m"])
	for v: Villager in world.villagers.get_children():
		if v.kind == "guarda" and v.position.distance_to(position) <= r:
			var day: String = str(floori(WorldClock.now() / WorldClock.DAY_LENGTH))
			if Reputation.circuit_near_guard(stats.story, day):
				send_bark(String(v.name), "Guarda: Isso é coisa de herege, dizem na capital.")
				notify("A Vila não gostou de ver Corrente na mão. (Vila −20)")
			else:
				send_bark(String(v.name), "Guarda: Guarde essa coisa. Aqui não.")
			return


## Bark de aldeão para este jogador (npcs §3.3): o cliente mostra o balão sobre o NPC.
@rpc("authority", "call_local", "reliable")
func rpc_bark(villager_name: String, text: String) -> void:
	var world: World = World.find(self)
	var v: Node = world.villagers.get_node_or_null(villager_name) if world else null
	if v is Villager:
		(v as Villager).show_bark(text)


## Servidor: manda o bark ao dono deste personagem.
func send_bark(villager_name: String, text: String) -> void:
	if peer_id == multiplayer.get_unique_id():
		rpc_bark(villager_name, text)
	elif multiplayer.get_peers().has(peer_id):
		rpc_bark.rpc_id(peer_id, villager_name, text)


## Contexto das falas de NPC (npcs §3.4) deste jogador.
func npc_context(period: String) -> Dictionary:
	var rep: Dictionary = stats.story.get("rep", {})
	return {"nascimento": "graca" if stats.has_grace() else "sem_graca",
		"exposicao": "queimado" if stats.burned else ("exposto" if stats.exposure >= Exposure.WEAKENED_AT else "estavel"),
		"classe": GameClasses.display_name(stats.class_id).to_lower(), "nivel": stats.level,
		"capitulo": int(stats.story.get("chapter", 0)), "flags": stats.story.get("flags", []),
		"rep_faixa": {"vila": NpcLines.rep_band(int(rep.get("vila", 0))), "raizes": NpcLines.rep_band(int(rep.get("raizes", 0)))},
		"periodo": period, "morte_recente": _now() - _died_at < 300.0}


## Servidor: hora da última morte (morte_recente) e do último bark de proximidade ouvido.
var _died_at: float = -1000.0
var last_bark_at: float = -1000.0


func notify(text: String) -> void:
	if not multiplayer.is_server():
		return
	if peer_id == multiplayer.get_unique_id():
		notified.emit(text)
	elif multiplayer.get_peers().has(peer_id):
		rpc_notify.rpc_id(peer_id, text)


func cue(id: StringName, pitch: float = 0.0) -> void:
	if not multiplayer.is_server():
		return
	if peer_id == multiplayer.get_unique_id():
		rpc_cue(id, pitch)
	elif multiplayer.get_peers().has(peer_id):
		rpc_cue.rpc_id(peer_id, id, pitch)


## Carga ganha (som §3.6, §4): estalo seco com a altura subindo com o nível; ao cruzar 20, 35
## e 100 (custos de D24), o clique de acumulador.
func _cue_charge(before: float) -> void:
	var now_c: float = stats.charge
	if now_c <= before:
		return
	cue(&"carga_ganho", 0.8 + 0.4 * clampf(now_c / 100.0, 0.0, 1.0) - 1.0)
	for mark: float in CHARGE_MARKS:
		if before < mark and now_c >= mark:
			cue(&"carga_pronta")
			break


## Níveis de Carga que avisam com o clique de acumulador (custos dos circuitos, D24).
const CHARGE_MARKS: Array[float] = [20.0, 35.0, 100.0]


# --- Regras (servidor) --------------------------------------------------------

func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		_server_tick(delta)
	if _sprite:
		_update_visuals()


## Servidor: efeitos de skills (buffs) no jogador.
var status: StatusEffects = StatusEffects.new()
var _fx_seq: int = 0
## Cliente: último efeito de skill desenhado (-1 = ainda não viu o estado).
var _shown_fx: int = -1
## [seq, tipo, x, y, z, raio] do último efeito visual de skill (vai no state).
var _fx_state: Array = []

## Servidor: deslocamento em andamento (Rolamento, Investida, Recuo, Teleporte).
var motion: Motion = Motion.new()
## Servidor: segundos restantes sem levar dano (Rolamento).
var _invuln_left: float = 0.0
## Grito de guerra: não é empurrado enquanto durar (§3.7).
var _push_resist_left: float = 0.0
## Servidor: último alvo que o personagem acertou (o pet ataca o mesmo).
var last_hit_target: Node3D
## Servidor: o pet em campo (D17), ou null.
var pet_node: Pet
## Última vez (s, _now) que usou uma habilidade de Graça: "núcleo quente" para os autômatos (V6).
var last_grace_at: float = -1000.0
## Servidor: coleta em andamento {tile, left, total, src}; vazio = nenhuma (D11).
var _gather: Dictionary = {}


func _server_tick(delta: float) -> void:
	actions.advance()
	signature.class_id = stats.class_id
	signature.tick(delta, _input_dir.length() > 0.05 and not motion.active())
	_sync_action()
	dodge.record(actions.tick, position, _invuln_left > 0.0)
	for hit: Dictionary in dodge.due(actions.tick):
		_resolve_bite(hit)
	_invuln_left = maxf(0.0, _invuln_left - delta)
	_push_resist_left = maxf(0.0, _push_resist_left - delta)
	_contra_passo_left = maxf(0.0, _contra_passo_left - delta)
	CombatResolver.burn(self, status.tick(delta))
	if status.has(StatusEffects.Kind.REGENERA) and not stats.is_dead():
		stats.heal(status.power(StatusEffects.Kind.REGENERA) * delta)
	var carried: float = load_ratio()
	stats.tick(delta, carried <= Inventory.LOAD_HEAVY, Weather.protected_resource(Weather.resource_factors(position), _weather_protection()))
	_tick_campfire(delta)
	if motion.active():
		if stats.is_dead():
			motion.stop()
		else:
			position = motion.step(position)
			moving = false
			_tick_gather(delta)
			return
	if stats.is_dead():
		moving = false
		_respawn_left -= delta
		if _respawn_left <= 0.0:
			stats.refill()
			position = WorldLayout.spawn_point()
			notify("Você despertou na vila.")
	else:
		var speed: float = GameClasses.get_def(stats.class_id)["speed"] * status.speed_factor()
		if stats.is_exhausted():
			speed *= GameClasses.EXHAUSTED_SPEED  # Exausto (classes §3.1)
		if carried > Inventory.LOAD_HEAVY:
			speed *= Inventory.HEAVY_SPEED
		var act_move: float = actions.move_factor()  # preparo sem `move` e recuperação travam
		speed *= act_move
		moving = _input_dir.length() > 0.05 and act_move > 0.0
		if moving and carried > Inventory.LOAD_STUCK:
			moving = false  # D9: travado até largar itens
			if not _stuck_warned:
				_stuck_warned = true
				notify("Peso demais! Largue itens pelo inventário (I) para andar.")
				cue(&"ui_erro")
		elif carried <= Inventory.LOAD_STUCK:
			_stuck_warned = false
		if moving:
			position = WorldLayout.slide(position, _input_dir * speed * delta)
			_face(_input_dir)
		_still_time = 0.0 if (moving or actions.runner.is_busy()) else _still_time + delta
	_tick_gather(delta)
	_tick_dreams(delta)
	_check_pet_hunger()
	_quest_reach_left -= delta
	if _quest_reach_left <= 0.0:  # passos "ir" (missoes §3.3), duas vezes por segundo
		_quest_reach_left = 0.5
		_on_quest_steps(Quests.on_reach(stats.quests, position, WorldClock.is_rule_night(WorldClock.day_phase())))
		if live_steps == null:
			live_steps = QuestLive.new(self)
		for id: String in live_steps.tick(0.5, _now()):  # escoltar, defender, guiar (missoes §3.3)
			stats.progressed.emit()
			if Quests.state_of(stats.quests, id) == Quests.ACTIVE:
				notify(Quests.tracker_line(stats.quests, id, inventory.count))
	_publish_state()


var _quest_reach_left: float = 0.0
## Passos ao vivo deste jogador (servidor).
var live_steps: QuestLive


## Missões que avançaram de passo: grava e avisa o rastreador.
func _on_quest_steps(ids: Array[String]) -> void:
	for id: String in ids:
		stats.progressed.emit()
		notify(Quests.tracker_line(stats.quests, id, inventory.count))


## Servidor: última direção em que o personagem se virou (no chão).
var _facing_vec: Vector3 = Vector3(0, 0, 1)


func _face(dir: Vector3) -> void:
	if dir.length_squared() > 0.0001:
		facing = Dir8.from_world(dir)
		_facing_vec = Vector3(dir.x, 0, dir.z).normalized()


func _publish_state() -> void:
	if equipment:
		stats.gear_bonus = Items.gear_bonus(equipment.slots, stats.has_grace())  # feitios (itens §3.3)
	var d: Dictionary = stats.to_dict()
	d.merge(_look)
	d["assinatura"] = signature.view()  # marcador do HUD (classes §3.3)
	d["attack"] = attack_power()
	d["defense"] = defense()
	d["status"] = status.mask()
	d["loja"] = {"rep": int(stats.story.get("rep", {}).get("vila", 0)), "ferramentas": stats.story.get("ferramentas", []),
		"vendido_hoje": Economy.sold_today(stats.story, Economy.today())}  # janela do Otávio (economia §3.3, §3.6)
	d["fx"] = _fx_state
	if not stats.pet.is_empty():  # modo e loot do pet para a roda (pets §3.3)
		d["pet_modo"] = String(stats.pet.get("mode", "segue"))
		d["pet_loot"] = bool(stats.pet.get("loot_on", true))
		var sp: String = String(stats.pet["species"])  # painel do pet (pets §3.1, §3.8)
		d["pet_painel"] = {"nome": Pets.display_name(stats.pet), "especie": String(Pets.DEFS[sp]["name"]), "nivel": int(stats.pet["level"]),
			"vida": int(stats.pet.get("hp", 0)), "vida_max": Pets.max_hp(sp, int(stats.pet["level"])),
			"fome": roundi(float(stats.pet["hunger"])), "vinculo": Pets.bond_band(int(stats.pet.get("bond", 0))),
			"dieta": Pets.diet_name(sp)}
	if inventory:
		var have: Callable = inventory.count
		var lines: Array = []
		for id: String in stats.quests:
			if Quests.state_of(stats.quests, id) == Quests.ACTIVE and Quests.DEFS.has(id):
				lines.append(Quests.tracker_line(stats.quests, id, have))
		var badges: Dictionary = Quests.npc_quest_badges(stats.quests, stats.level, stats.story, stats.has_grace(), have)
		var givers: Array = badges.keys()
		var details: Array = Quests.active_summary(stats.quests, have)
		var next_story: Dictionary = Quests.next_story_hint(stats.quests, stats.level, stats.story, stats.has_grace())
		d["missoes"] = lines
		d["missao_npc"] = givers
		d["missao_badges"] = badges
		d["missoes_detalhe"] = details
		d["proxima_historia"] = next_story
		var diario: Dictionary = Story.journal(stats.story)  # diário do arco (historia §3.3; story arco/008)
		diario["ativas"] = details
		diario["concluidas"] = Quests.done_summary(stats.quests)
		diario["proxima"] = next_story
		d["diario"] = diario
		d["marcas"] = Quests.visible_marks(stats.quests) + _rite_marks()  # pistas, rastro e alvos (missoes §3.3)
	d["canal"] = [_gather["label"], snappedf(1.0 - _gather["left"] / _gather["total"], 0.05)] if not _gather.is_empty() else []
	var locks: Array = []
	for craft: String in Crafts.PRODUCTION:  # trava do 50 no HUD (oficios §3.1)
		var why: String = Crafts.lock_reason(stats.crafts, craft)
		if why != "":
			locks.append("%s 50: %s" % [Crafts.NAMES[craft], Crafts.lock_text(craft, why)])
	d["trava"] = locks
	d["construcao"] = Crafts.level_of(stats.crafts, Crafts.CONSTRUCAO)  # menu de construção (construcoes §3.6)
	d["fisgada"] = not _gather.is_empty() and float(_gather.get("bite", -1.0)) >= 0.0 and not _gather.get("pressed", false) \
		and float(_gather["total"]) - float(_gather["left"]) >= float(_gather["bite"])  # a boia afundou (cliente: som e aviso)
	if d != state:
		state = d
		state_changed.emit()


## Ataque (D7): `dir` é a direção da mira no chão (x, z). Com Vector2.ZERO (tecla de
## ataque) mira no alvo mais próximo ao alcance; sem alvo, não gasta nada.
## O padrão vem do tipo de arma (Combat.PATTERNS): arco corpo a corpo acerta tudo dentro
## do arco; armas à distância disparam um projétil simulado no ShotSystem.
func server_attack(dir: Vector2 = Vector2.ZERO, client_seq: int = 0) -> String:
	var reason: String = stats.attack_block_reason()
	if reason != "":
		if reason != "cooldown":
			notify(reason)
			cue(&"ui_erro")
		return reason
	var aim: Vector3 = _aim(dir)
	if aim == Vector3.ZERO:
		cue(&"ataque_erro")
		return "Nenhum alvo ao alcance."
	var pat: Dictionary = Combat.pattern(_look["arma"])
	var melee: bool = pat["kind"] == Combat.Kind.ARCO
	var elo: int = actions.next_elo(melee)
	if melee and _contra_passo_left > 0.0:  # Contra-passo (§3.6): básico logo após rolar é fecho
		elo = 3
		_contra_passo_left = 0.0
	var basic: Dictionary = Combat.basic_action(elo, stats.has_grace())
	var cmd: Dictionary = basic.duplicate()
	cmd["id"] = "basico"
	cmd["code"] = Skills.CODE_BASIC
	cmd["client_seq"] = client_seq
	cmd["elo"] = elo
	cmd["aim"] = Vector2(aim.x, aim.z)
	cmd["flags"] = (ActionRunner.FLAG_CLOSER if elo >= 3 else 0) \
		| (ActionRunner.FLAG_GRACE if stats.has_grace() and float(basic["windup"]) > 0.0 else 0)
	cmd["on_pay"] = func() -> void:
		stats.spend_attack(float(basic["cooldown_mult"]) * Combat.cadence(_look["arma"]))  # cadência da arma (F2)
		var def: Dictionary = GameClasses.get_def(stats.class_id)
		if def.has("heal_on_attack"):
			stats.heal(def["heal_on_attack"])
	cmd["on_fire"] = func() -> String:
		if stats.is_dead():
			return "Você está caído."
		var e: float = float(basic["e"])
		var k_arma: float = Combat.weapon_knockback_k(_look["arma"]) if basic.get("knockback_weapon", false) \
			else (Combat.PROJECTILE_K if not melee else 1.0)
		var fx: Dictionary = {"knockback": float(basic["knockback"]) * k_arma, "weight": basic["hitstop"], "e": e,
			"kind": HitEvent.Kind.FECHO if elo >= 3 else HitEvent.Kind.BASICO, "melee": melee}
		if basic.has("unbalance"):
			fx["unbalance"] = float(basic["unbalance"])
		var arma: float = Combat.weapon_factor(Combat.cadence(_look["arma"]))  # classes F2
		_strike(aim, roundi(attack_power() * arma * e), fx)  # direção travada no comando (§5)
		_publish_state()
		return ""
	return _request(cmd)


## Direção da mira no chão; com `dir` zero/inválido, mira no alvo mais próximo ao alcance
## da arma. Vector3.ZERO se não houver para onde mirar.
func _aim(dir: Vector2) -> Vector3:
	var aim: Vector3 = Combat.ground_dir(dir)
	if aim != Vector3.ZERO:
		return aim
	var pat: Dictionary = Combat.pattern(_look["arma"])
	var reach: float = (pat["range"] + Combat.TARGET_RADIUS) * Items.protected_factor(Weather.perception_factor(position), _weather_protection())  # mira assistida no clima
	var target: Node3D = World.find(self).nearest_target(position, reach)
	if target == null:
		return Vector3.ZERO
	var to: Vector3 = target.position - position
	to.y = 0
	return to.normalized() if to.length() > 0.01 else Vector3(0, 0, 1)


## Golpe com a arma na direção `aim` (padrão do tipo de arma), com `damage` por acerto.
## `fx`: efeitos extras do acerto (stun, root, slow...). `arc` = [alcance, ângulo] força um
## golpe em arco (Giro), mesmo com arma de distância.
func _strike(aim: Vector3, damage: int, fx: Dictionary = {}, arc: Array = []) -> void:
	var pat: Dictionary = Combat.pattern(_look["arma"])
	if not arc.is_empty():
		pat = {"kind": Combat.Kind.ARCO, "range": arc[0], "angle": arc[1]}
	var world: World = World.find(self)
	_face(aim)
	var targets: Array = get_tree().get_nodes_in_group("targets")
	if pat["kind"] == Combat.Kind.ARCO:
		var hits: Array = Combat.arc_targets(targets, position, aim, pat["range"], pat["angle"])
		if hits.is_empty():
			cue(&"ataque_erro")
		for t: Node3D in hits:
			server_apply_hit(t, damage, fx)
	else:
		_fire(aim, pat["speed"], pat["range"], damage, fx)


## Dispara um projétil no ShotSystem e marca o desenho para os clientes.
func _fire(aim: Vector3, speed: float, reach: float, damage: int, fx: Dictionary = {}) -> void:
	var from: Vector3 = position + aim * 0.3
	signature.class_id = stats.class_id
	var pf: Dictionary = signature.on_fire()  # Pé firme do Arqueiro (classes §3.3)
	World.find(self).shots.fire(self, from, aim, speed * float(pf["speed"]), reach,
		roundi(damage * float(pf["damage"])), fx)


# --- Skills (servidor) --------------------------------------------------------

func server_skill_up(id: String) -> String:
	var reason: String = stats.rank_up(id)
	if reason != "":
		notify(reason)
		cue(&"ui_erro")
	else:
		notify("%s: rank %d." % [Skills.display_name(id), int(stats.skills[id])])
		cue(&"ui_clique")
	_publish_state()
	return reason


## Escolha no rank 3 das básicas (§3.6).
func server_choose_variant(id: String, v: String) -> String:
	var reason: String = stats.choose_variant(id, v)
	if reason != "":
		notify(reason)
		cue(&"ui_erro")
	else:
		notify("%s: %s." % [Skills.display_name(id), Skills.variant_def(id, v)["nome"]])
		cue(&"ui_clique")
	_publish_state()
	return reason


func server_bind_skill(slot: int, id: String) -> String:
	var reason: String = stats.bind_skill(slot, id)
	if reason != "":
		notify(reason)
	_publish_state()
	return reason


## Servidor: true enquanto o efeito de uma skill executa (o acerto sai como SKILL).
var _casting: bool = false
## Servidor: elo da cadeia da skill em execução (0 = fora da cadeia).
var _cast_elo: int = 0
## Servidor: mecânica-assinatura da classe (classes §3.3).
var signature: ClassSignature = ClassSignature.new()
## Servidor: o circuito em execução saiu com a Carga cheia (transbordar).
var _overflow: bool = false
## Servidor: o Rolamento em execução saiu em Exausto (recarga cheia).
var _roll_exhausted: bool = false
## Servidor: tempo parado e sem atacar (Guarda da espada e escudo).
var _still_time: float = 0.0
## Servidor: fases das ações, buffer e cadeia do básico (ADR-0004; habilidades §3.1).
var actions: PlayerActions = PlayerActions.new(Engine.get_physics_frames())


## Usa a skill do slot da barra na direção da mira. Retorna "" ou o motivo. A skill entra
## na máquina de fases: o custo e o efeito saem no fim do preparo (sem preparo, na hora);
## ocupado, vai para o buffer. Rolamento corta preparo/recuperação canceláveis.
func server_cast(slot: int, dir: Vector2, client_seq: int = 0) -> String:
	if slot < 0 or slot >= Skills.BAR_SIZE or stats.skill_bar[slot] == "":
		return "vazio"
	var id: String = stats.skill_bar[slot]
	var rank: int = int(stats.skills.get(id, 0))
	var reason: String = _cast_block(id, rank)
	if reason != "":
		if reason != "cooldown":
			notify(reason)
			cue(&"ui_erro")
		return reason
	var cmd: Dictionary = Skills.action(id)
	var view: int = last_view_tick
	last_view_tick = 0
	cmd["aim"] = dir
	cmd["client_seq"] = client_seq
	cmd["roll"] = Skills.DEFS[id]["effect"] == "esquiva"
	# Skill corpo a corpo de golpe conta como elo da cadeia (§3.2); o 3º vira fecho.
	var melee_skill: bool = Skills.DEFS[id]["effect"] == "golpe" and Combat.pattern(_look["arma"])["kind"] == Combat.Kind.ARCO
	cmd["elo"] = actions.next_elo(true) if melee_skill else 0
	var elo_now: int = int(cmd["elo"])
	if Circuits.is_circuit(id):
		cmd["flags"] = ActionRunner.FLAG_CIRCUIT
	elif stats.has_grace() and float(cmd["windup"]) > 0.0:
		cmd["flags"] = ActionRunner.FLAG_GRACE
	cmd["on_fire"] = func() -> String:
		if stats.is_dead():
			return "Você está caído."
		_casting = true
		_cast_elo = elo_now
		_roll_view_tick = view
		var r: String = _server_cast(slot, dir)
		_roll_view_tick = 0
		_cast_elo = 0
		_casting = false
		return r
	return _request(cmd)


## Proteção de clima do equipamento contra o estado da zona agora (itens §3.14).
func _weather_protection() -> float:
	if equipment == null:
		return 0.0
	return Items.weather_protection(equipment.slots, String(Weather.state_at_pos(position, WorldClock.now())))


## Pede a ação e publica o campo `action` se ela começou ou foi cancelada.
func _request(cmd: Dictionary) -> String:
	var r: String = actions.request(cmd)
	_sync_action()
	return r


func _sync_action() -> void:
	var packed: PackedInt32Array = actions.runner.to_packed()
	if packed != action and actions.runner.seq > 0:
		action = packed


func _server_cast(slot: int, dir: Vector2) -> String:
	if slot < 0 or slot >= Skills.BAR_SIZE or stats.skill_bar[slot] == "":
		return "vazio"
	var id: String = stats.skill_bar[slot]
	var rank: int = int(stats.skills.get(id, 0))
	var reason: String = _cast_block(id, rank)
	if reason != "":
		if reason != "cooldown":
			notify(reason)
			cue(&"ui_erro")
		return reason
	var def: Dictionary = Skills.DEFS[id]
	var effect: String = def["effect"]
	_overflow = def.get("circuit", false) and stats.charge >= stats.max_charge()  # antes de pagar a Carga
	if effect == "golpe" and (def.has("angle") or def.has("stun")):
		effect = "golpe_especial"  # Giro e Golpe esmagador: tratados junto com as das classes
	match effect:
		"golpe":
			var aim: Vector3 = _aim(dir)
			if aim == Vector3.ZERO:
				cue(&"ataque_erro")
				return "Nenhum alvo ao alcance."
			_pay(def)
			var gfx: Dictionary = _skill_hit_fx(id, rank)
			var gdmg: float = attack_power() * _sv(id, "mult", rank)
			if def.get("circuit", false) and _overflow:
				gdmg *= 1.0 + GameClasses.OVERFLOW_BONUS  # transbordar (classes §3.1)
			if _cast_elo >= 3:  # skill como 3º elo vira fecho (§3.2)
				gfx["e"] = float(Combat.BASIC_FECHO["e"])
				gfx["unbalance"] = float(Combat.BASIC_FECHO["unbalance"])
				gdmg *= float(Combat.BASIC_FECHO["e"])
			_strike(aim, roundi(gdmg), gfx)
		"esquiva":
			var aim: Vector3 = Combat.ground_dir(dir)
			if aim == Vector3.ZERO:
				aim = _facing_vec  # sem mira: rola para onde está virado
			_pay(def)
			var roll_ticks: int = Ticks.from_s(Combat.DASH_ACTIVE_S)
			var invuln_ticks: int = roll_ticks + Ticks.from_s(Combat.ROLL_INVULN_EXTRA_S)
			_dash(aim, _sv(id, "distance", rank))  # o corpo anda a partir de agora
			if _sv(id, "contra_passo", rank) > 0.0:
				_contra_passo_left = _sv(id, "contra_passo", rank)
			_invuln_left = Ticks.to_s(invuln_ticks)
			# O i-frame vale desde o tick que o cliente via (limitado a 150 ms; decisão 6).
			dodge.add_roll(_roll_view_tick if _roll_view_tick > 0 else actions.tick, actions.tick, invuln_ticks)
			cue(&"passo_terra")
		"recupera":
			_pay(def)
			var amount: float = _sv(id, "amount", rank)
			if GameClasses.uses_mana(stats.class_id):
				stats.mana = minf(stats.max_mana(), stats.mana + amount)
			else:
				stats.stamina = minf(stats.max_stamina(), stats.stamina + amount)
			if def.get("zera_atraso", false):  # Vaso: a estamina volta a regenerar na hora (§3.7)
				stats.since_stamina_spend = GameClasses.STAMINA_REGEN_DELAY
			cue(&"pocao_beber")
		_:
			var why: String = _cast_class_skill(id, rank, def, dir)
			if why != "":
				if why != "silencioso":
					notify(why)
					cue(&"ui_erro")
				return why
	stats.skill_cooldowns[id] = float(Skills.DEFS[id]["cooldown"]) if _roll_exhausted else Skills.cooldown(id, rank, stats.variant_of(id))
	_roll_exhausted = false
	_publish_state()
	return ""


## Valor da skill no rank com a variante escolhida no rank 3 (§3.6).
func _sv(id: String, key: String, rank: int) -> float:
	return Skills.value(id, key, rank, stats.variant_of(id))


## Servidor: Contra-passo armado (s restantes; §3.6).
var _contra_passo_left: float = 0.0


## Peso, multiplicador e empurrão de um golpe de skill (F2/F3): knockback da skill × k_arma.
## Variante do rank 3 pode trocar o empurrão (Arremesso) ou somar Desequilibrado (Quebra-guarda).
func _skill_hit_fx(id: String, rank: int) -> Dictionary:
	var act: Dictionary = Skills.action(id)
	var unbalance: float = _sv(id, "unbalance", rank)
	if unbalance > 0.0:
		var hit: Dictionary = _skill_hit_fx_base(id, rank, act)
		hit["unbalance"] = unbalance
		return hit
	return _skill_hit_fx_base(id, rank, act)


func _skill_hit_fx_base(id: String, rank: int, act: Dictionary) -> Dictionary:
	return {"knockback": _sv(id, "knockback", rank) * Combat.weapon_knockback_k(_look["arma"]),
		"weight": act["hitstop"], "m": _sv(id, "mult", rank), "skill": id,
		"melee": Combat.pattern(_look["arma"])["kind"] == Combat.Kind.ARCO}


## Efeitos das skills das classes e especiais. Paga o custo só quando a skill sai.
## Retorna "" ou o motivo de não sair.
func _cast_class_skill(id: String, rank: int, def: Dictionary, dir: Vector2) -> String:
	var aim: Vector3 = Combat.ground_dir(dir)
	var mult: float = _sv(id, "mult", rank)
	if def.get("circuit", false) and _overflow:
		mult *= 1.0 + GameClasses.OVERFLOW_BONUS  # transbordar: circuito com a Carga cheia (classes §3.1)
	if def.get("circuit", false):
		mult *= Weather.combat_factor(position, "circuito_efeito")  # cinza: Lâmina e Descarga ×1,1 (§3.8)
	var dmg: int = roundi(attack_power() * mult)
	match def["effect"]:
		"golpe":  # Giro, Golpe esmagador
			if aim == Vector3.ZERO:
				aim = _aim(dir) if def.get("angle", 0.0) < 360.0 else _facing_vec
			if aim == Vector3.ZERO:
				return "Nenhum alvo ao alcance."
			_pay(def)
			var fx: Dictionary = _skill_hit_fx(id, rank)
			if def.has("unbalance"):  # Lâmina carregada (§3.7)
				fx["unbalance"] = float(def["unbalance"])
			if _cast_elo >= 3:  # skill como 3º elo vira fecho (§3.2)
				fx["e"] = float(Combat.BASIC_FECHO["e"])
				fx["unbalance"] = float(Combat.BASIC_FECHO["unbalance"])
				dmg = roundi(dmg * float(Combat.BASIC_FECHO["e"]))
			if def.has("stun"):
				fx["stun"] = _sv(id, "stun", rank)
				if id == "golpe_esmagador":  # consome o Ímpeto: +0,25 s de atordoar cada
					fx["stun"] = float(fx["stun"]) + signature.consume_impeto()
			var arc: Array = [float(def["reach"]), float(def["angle"])] if def.has("angle") else []
			_strike(aim, dmg, fx, arc)
			if def.has("angle"):
				_show_fx(&"giro", position, float(def["reach"]))
		"investida":
			if aim == Vector3.ZERO:
				aim = _aim(Vector2.ZERO)
			if aim == Vector3.ZERO:
				aim = _facing_vec
			_pay(def)
			var targets: Array = get_tree().get_nodes_in_group("targets")
			var dist: float = _sv(id, "distance", rank)
			var first: Node3D = Combat.first_on_segment(targets, position, position + aim * dist)
			if first:  # para logo antes do alvo
				dist = maxf(0.0, Vector2(first.position.x - position.x, first.position.z - position.z).length() - 0.8)
			var stun: float = _sv(id, "stun", rank)
			_dash(aim, dist, func() -> void:  # acerta ao chegar (fim do ativo)
				if first and is_instance_valid(first) and not stats.is_dead():
					server_apply_hit(first, dmg, {"stun": stun, "skill": id, "melee": true, "weight": &"medio"}))
		"buff":
			_pay(def)
			var kind: int = {"defesa": StatusEffects.Kind.DEFESA, "escudo": StatusEffects.Kind.ESCUDO,
				"regenera": StatusEffects.Kind.REGENERA, "ataque": StatusEffects.Kind.ATAQUE}[def["buff"]]
			var power: float = _sv(id, "power", rank)
			if id == "bencao":
				power *= signature.consume_graca()  # Graça guardada (classes §3.3)
			for p: Player in _allies(float(def.get("radius", 0.0))):
				p.status.apply(kind, float(def["duration"]), power)
				p._push_resist_left = float(def["duration"]) if def.get("push_resist", false) else p._push_resist_left
				p._publish_state()
			_show_fx(StringName(def["buff"]), position, float(def.get("radius", 1.0)))
			cue(&"classe_escolhida")
		"projetil":
			if aim == Vector3.ZERO:
				aim = _aim(Vector2.ZERO)
			if aim == Vector3.ZERO:
				return "Nenhum alvo ao alcance."
			_pay(def)
			var fx: Dictionary = {"skill": id}
			for k: String in ["pierce", "splash", "lifesteal", "lifesteal_presa"]:
				if def.has(k):
					fx[k] = def[k]
			if def.has("slow"):
				fx["slow"] = [float(def["slow"]), _sv(id, "slow_time", rank)]
			if def.has("root"):
				fx["root"] = _sv(id, "root", rank)
			if _sv(id, "pierce_count", rank) > 0.0:  # Fagulha: atravessa 1 alvo (§3.6)
				fx["pierce"] = int(_sv(id, "pierce_count", rank))
			if _sv(id, "stun", rank) > 0.0:  # Faísca densa
				fx["stun"] = _sv(id, "stun", rank)
			_face(aim)
			_fire(aim, float(def["speed"]), float(def["range"]), dmg, fx)
		"area":
			var at: Vector3 = _point_in_range(dir, float(def["range"]))
			_pay(def)
			var area_fx: Dictionary = (def.get("area_fx", {}) as Dictionary).duplicate()
			area_fx["from"] = at
			World.find(self).shots.drop_area(self, at, float(def["radius"]), float(def["delay"]), dmg, area_fx)
			_show_fx(StringName(id), at, float(def["radius"]), float(def["delay"]))  # marcador até cair (§3.4)
		"armadilha":
			var at: Vector3 = _point_in_range(dir, float(def["range"]))
			_pay(def)
			var trap: Trap = TrapScene.instantiate()
			trap.name = "Armadilha%d" % Time.get_ticks_usec()
			trap.owner_player = self
			trap.damage = dmg
			trap.root_time = _sv(id, "root", rank)
			trap.unbalance = float(def.get("unbalance", 0.0))
			trap.left = float(def["duration"])
			trap.position = at
			World.find(self).loot.add_child(trap, true)
		"recuo":
			if aim == Vector3.ZERO:
				aim = _aim(Vector2.ZERO)
			if aim == Vector3.ZERO:
				aim = _facing_vec
			_pay(def)
			_dash(-aim, _sv(id, "distance", rank), func() -> void:
				if def.get("arma_pe_firme", false):  # pousa com o Pé firme armado (§3.7)
					signature.pe_firme = true)
			var pat: Dictionary = Combat.pattern(_look["arma"])
			_face(aim)
			_fire(aim, float(pat.get("speed", 14.0)), float(pat["range"]) + 2.0, dmg, {})
		"teleporte":
			if aim == Vector3.ZERO:
				aim = _facing_vec
			var dist: float = _sv(id, "distance", rank)
			var dest: Vector3 = position
			var step: float = 0.25
			var walked: float = step
			while walked <= dist + 0.001:  # o ponto mais longe, na linha, onde dá para ficar
				var p: Vector3 = position + aim * walked
				if WorldLayout.is_walkable(p) and absf(WorldLayout.height_at(p) - position.y) <= 2.0:
					dest = p
				walked += step
			if dest == position:
				return "Não há onde aparecer."
			_pay(def)
			_show_fx(&"teleporte", position, 0.8)
			if def.has("trail"):  # rastro: Lento em quem estava no caminho (§3.7)
				_trail_slow(position, dest, def["trail"])
			dest.y = WorldLayout.height_at(dest)
			_face(aim)
			if Combat.TELEPORT_TRAVERSE:  # percorrido no ativo, sem colisão no meio
				motion.start_free(position, dest, Ticks.from_s(Combat.DASH_ACTIVE_S),
					func() -> void: _show_fx(&"teleporte", dest, 0.8))
			else:
				position = dest
				_show_fx(&"teleporte", position, 0.8)
		"cura":
			_pay(def)
			var amount: float = _sv(id, "amount", rank) * signature.consume_graca()  # Graça guardada
			var regen_s: float = _sv(id, "regen_s", rank)  # Alento Brando: vira Regenera (§3.6)
			for p: Player in _allies(float(def["radius"])):
				if regen_s > 0.0:
					p.status.apply(StatusEffects.Kind.REGENERA, regen_s, amount / regen_s)
				else:
					p.stats.heal(amount)
				p._publish_state()
			_show_fx(&"cura", position, float(def["radius"]))
			cue(&"graca_alento" if stats.has_grace() else &"pocao_beber")
		"purificar":
			_pay(def)
			var amount: float = _sv(id, "amount", rank)
			for p: Player in _allies(float(def["radius"])):
				p.status.purify()  # tira Em brasa e dá imunidade a controle duro (§3.7)
				p.stats.heal(amount)
				p._publish_state()
			_show_fx(&"cura", position, float(def["radius"]))
		"pacto":
			var cost: float = stats.max_hp() * float(def["hp_cost"])
			if stats.hp <= cost + 1.0:
				return "Vida baixa demais para o Pacto."
			if stats.mana >= stats.max_mana():
				return "Mana já está cheia."
			stats.hp -= cost
			stats.mana = minf(stats.max_mana(), stats.mana + cost * _sv(id, "mana_gain", rank))
			_show_fx(&"pacto", position, 1.0)
		"invocar":
			_pay(def)
			for s: Node in get_tree().get_nodes_in_group("spirits"):  # um espírito por vez
				if s is Spirit and (s as Spirit).owner_player == self:
					s.queue_free()
			var spirit: Spirit = SpiritScene.instantiate()
			spirit.name = "Espirito%d" % Time.get_ticks_usec()
			spirit.owner_player = self
			spirit.damage = maxi(1, dmg)
			spirit.left = _sv(id, "duration", rank)
			spirit.position = WorldLayout.slide(position, _facing_vec * 0.8)
			World.find(self).monsters.add_child(spirit, true)
			_show_fx(&"invocar", spirit.position, 0.8)
		_:
			return "Skill ainda sem efeito."
	return ""


## Teleporte: quem está a até `trail.width` do segmento a→b fica Lento.
func _trail_slow(a: Vector3, b: Vector3, trail: Dictionary) -> void:
	var seg: Vector2 = Vector2(b.x - a.x, b.z - a.z)
	for t: Node in get_tree().get_nodes_in_group("targets"):
		if t is Player or t.is_dead():
			continue
		var p: Vector2 = Vector2((t as Node3D).position.x - a.x, (t as Node3D).position.z - a.z)
		var k: float = clampf(p.dot(seg) / maxf(seg.length_squared(), 0.0001), 0.0, 1.0)
		if (p - seg * k).length() <= float(trail["width"]):
			var st: StatusEffects = t.get("status")
			if st:
				st.apply(StatusEffects.Kind.LENTO, float(trail["slow"][1]), float(trail["slow"][0]))


## Ponto do chão na direção da mira, limitado ao alcance (o cliente manda o vetor até o
## cursor, então o comprimento é a distância).
func _point_in_range(dir: Vector2, reach: float) -> Vector3:
	var v: Vector2 = dir if dir.is_finite() else Vector2.ZERO
	if v.length() > reach:
		v = v.normalized() * reach
	if v == Vector2.ZERO:
		v = Vector2(_facing_vec.x, _facing_vec.z) * minf(3.0, reach)
	var at: Vector3 = position + Vector3(v.x, 0, v.y)
	at.y = WorldLayout.height_at(at)
	return at


## Jogadores vivos a até `radius` (inclui você).
func _allies(radius: float) -> Array[Player]:
	var out: Array[Player] = [self]
	if radius <= 0.0:
		return out
	for p: Player in get_tree().get_nodes_in_group("players"):
		if p != self and p.stats and not p.stats.is_dead() and p.position.distance_to(position) <= radius:
			out.append(p)
	return out


## Efeito visual de skill para os clientes (vai no state replicado).
func _show_fx(kind: StringName, at: Vector3, radius: float, duration: float = 0.0) -> void:
	_fx_seq += 1
	_fx_state = [_fx_seq, String(kind), snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01), radius, duration]


func _cast_block(id: String, rank: int) -> String:
	if stats.is_dead():
		return "Você está caído."
	if rank <= 0:
		return "Você ainda não aprendeu %s." % Skills.display_name(id)
	if stats.skill_cooldowns.has(id):
		return "cooldown"
	if Circuits.is_circuit(id):
		if stats.has_grace():
			return "Quem nasceu com Graça não usa circuitos."
		if stats.charge < float(Skills.DEFS[id]["carga"]):
			return "Carga insuficiente. Abata criaturas ou use um cristal."
		return ""
	var cost: float = float(Skills.DEFS[id]["cost"])
	var is_roll: bool = Skills.DEFS[id]["effect"] == "esquiva"
	if GameClasses.uses_stamina(stats.class_id) and stats.is_exhausted():
		return "" if is_roll else "Exausto."  # Exausto: só o Rolamento (sai sem custo; classes §5)
	if GameClasses.uses_mana(stats.class_id) and stats.mana < cost:
		return "Mana insuficiente."
	if GameClasses.uses_stamina(stats.class_id) and stats.stamina < cost:
		return "Estamina insuficiente."
	return ""


func _pay(def: Dictionary) -> void:
	if def.get("effect", "") == "esquiva" and GameClasses.uses_stamina(stats.class_id) and stats.is_exhausted():
		_roll_exhausted = true  # Rolamento em Exausto: custo zero, recarga cheia
		return
	if pet_node and is_instance_valid(pet_node) and (def.get("circuit", false) or stats.has_grace()):
		pet_node.on_owner_power(def.get("circuit", false))  # o pet sente o nascimento (pets §3.10)
	if stats.has_grace() and not def.get("circuit", false):
		last_grace_at = _now()  # núcleo quente por 5 s (bestiário §3.6)
	if def.get("circuit", false):
		var before: float = stats.exposure
		stats.spend_charge(float(def["carga"]), String(def.get("book", "")))
		if String(def.get("book", "")).begins_with("circuito_"):  # o circuito e o pulso de Exposição (som §3.6)
			cue(StringName(String(def["book"])))
			cue(&"exposicao_pulso_exposto" if stats.exposure >= Exposure.WEAKENED_AT else &"exposicao_pulso")
		_unguento_refund(before)
		_circuit_seen_by_guard()
		return
	var cost: float = float(def["cost"])
	if GameClasses.uses_mana(stats.class_id):
		stats.mana -= cost
	else:
		stats.stamina -= cost


## Desliza `distance` na direção ao longo do ativo do deslocamento, um passo por tick
## (Motion; ADR-0004 decisão 8). `on_done` roda no último passo.
func _dash(dir: Vector3, distance: float, on_done: Callable = Callable()) -> void:
	_face(dir)
	motion.start(position, dir, distance, Ticks.from_s(Combat.DASH_ACTIVE_S), on_done)


## Refaz os pontos com o Mestre de Classes, por ouro (D5). Ouro e skills na mesma linha.
func server_respec() -> String:
	if position.distance_to(WorldLayout.mestre_position()) > WorldLayout.INTERACT_RADIUS + 0.5:
		notify("Fale com o Mestre de Classes para refazer os pontos.")
		cue(&"ui_erro")
		return "longe"
	if stats.skills.is_empty():
		return "nada"
	if not stats.spend_gold(Skills.RESPEC_PRICE, "respec"):
		notify("Refazer os pontos custa %d de ouro." % Skills.RESPEC_PRICE)
		cue(&"ui_erro")
		return "sem ouro"
	stats.reset_skills()
	stats.progressed.emit()
	notify("Mestre: Seus pontos estão livres de novo. Escolha com sabedoria.")
	_publish_state()
	send_inventory()
	return ""


## Aplica um acerto (golpe ou projétil) e as consequências: desgaste da arma e abate.
func server_resolve_hit(target: Node3D, damage: int) -> void:
	server_apply_hit(target, damage, {})


## Acerto com efeitos de skill: stun/root (s), slow [força, s], lifesteal (fração do dano).
func server_apply_hit(target: Node3D, damage: int, fx: Dictionary) -> void:
	if target.is_dead() or (target.has_method("can_be_seen_by") and not target.can_be_seen_by(peer_id)):
		return  # alvo de passo de outro jogador: nem vê nem acerta (missoes §3.6)
	_last_combat = _now()
	var st: StatusEffects = target.get("status")
	# Brecha (habilidades §3.3 item 7, F1 B): alvo já controlado antes deste acerto leva +20%.
	var brecha: bool = st != null and (st.has(StatusEffects.Kind.ATORDOADO) or st.has(StatusEffects.Kind.PRESO)
		or st.has(StatusEffects.Kind.DESEQUILIBRADO))
	if brecha:
		damage = roundi(damage * (1.0 + Combat.BRECHA_BONUS))
	if stats.has_grace() and String(fx.get("skill", "")) != "" and not Circuits.is_circuit(String(fx["skill"])):
		damage = roundi(damage * (1.0 + int(stats.gear_bonus.get("spell_pct", 0)) / 100.0))  # Rúnica
		if equipment and WorldClock.is_rule_night(WorldClock.day_phase()):  # Lanterna de patrulha apagada
			damage = roundi(damage * (1.0 + Items.relic_trait(equipment.slots, "noite_magia") / 100.0))
	var info: Dictionary = {"kind": int(fx.get("kind", HitEvent.Kind.SKILL if (_casting or fx.get("summon", false)) else HitEvent.Kind.BASICO)),
		"skill": fx.get("skill", ""), "melee": fx.get("melee", false), "summon": fx.get("summon", false),
		"action_seq": action[0] if not action.is_empty() else -1}
	signature.class_id = stats.class_id
	var sig: Dictionary = signature.on_hit(target, info, st)  # assinatura da classe (classes §3.3)
	damage = maxi(1, roundi(damage * float(sig["mult"])))
	if fx.get("skill", "") == "correntes_sombrias" and fx.has("root") and signature.is_presa(target):
		fx = fx.duplicate()
		fx["root"] = float(fx["root"]) * ClassSignature.PRESA_ROOT_FACTOR
	var resisted: bool = false  # F4: controle duro negado pela Resistência vira "Resiste"
	if st:
		if fx.has("stun"):
			resisted = st.apply(StatusEffects.Kind.ATORDOADO, float(fx["stun"])) <= 0.0
		if fx.has("root"):
			resisted = st.apply(StatusEffects.Kind.PRESO, float(fx["root"])) <= 0.0 or resisted
		if fx.has("slow"):
			st.apply(StatusEffects.Kind.LENTO, float(fx["slow"][1]), float(fx["slow"][0]))
		if fx.has("unbalance"):
			st.apply(StatusEffects.Kind.DESEQUILIBRADO, float(fx["unbalance"]))
	last_hit_target = target
	var hp_before: int = int(target.get("hp"))
	var killed: bool = target.server_take_damage(damage, self)
	var kind: int = int(fx.get("kind", HitEvent.Kind.SKILL if (_casting or fx.get("summon", false)) else HitEvent.Kind.BASICO))
	var push: Dictionary = {}
	if not killed and float(fx.get("knockback", 0.0)) > 0.0:
		var from: Vector3 = fx.get("from", position)  # área empurra a partir do ponto de impacto
		push = CombatResolver.push(target, target.position - from, float(fx["knockback"]))
	var weight: StringName = fx.get("weight", &"leve" if kind == HitEvent.Kind.BASICO else &"medio")
	if weight == &"leve" and fx.get("melee", kind == HitEvent.Kind.BASICO) and status.has(StatusEffects.Kind.ATAQUE):
		weight = StringName(Skills.DEFS["furia_do_urso"].get("hitstop_min", &"leve"))  # Fúria: médio no mínimo
	CombatResolver.emit(self, target, hp_before - int(target.get("hp")), kind, weight, killed,
		float(fx.get("m", 1.0)), float(fx.get("e", 1.0)), push, -1, (HitEvent.FLAG_BRECHA if brecha else 0) | int(sig["flags"])
		| (HitEvent.FLAG_RESISTE if resisted else 0))
	signature.after_hit(info, st, self, attack_power())
	if fx.has("lifesteal"):
		var ls: float = float(fx["lifesteal"])
		if fx.has("lifesteal_presa") and signature.is_presa(target):  # Drenar na Presa (§3.7)
			ls = float(fx["lifesteal_presa"])
		stats.heal(damage * ls)
	if not fx.get("summon", false):  # mordida do espírito não gasta a arma do dono
		wear(Items.Slot.ARMA, 1)
	if killed:
		server_on_kill(target)
	_publish_state()


## Crédito em grupo (missoes §3.3): o abate conta para todo jogador que feriu o alvo (dano de
## pet e espírito já chega como do dono) e tem um passo "matar" dessa espécie.
func _credit_group_kill(target: Node3D) -> void:
	var world: World = World.find(self)
	var hit: Variant = target.get("hitters")
	if world == null or not hit is PackedInt32Array:
		return
	for pid: int in hit:
		var p: Player = world.get_player(pid)
		if p == null or p == self or p.stats.is_dead():
			continue
		for sp: String in kill_names(target):
			for id: String in Quests.on_kill(p.stats.quests, sp):
				p.stats.progressed.emit()
				p.notify(Quests.tracker_line(p.stats.quests, id, p.inventory.count))


## Servidor: dano no tempo deste jogador (Em brasa) num alvo; conta como skill e dá o abate.
func server_dot_hit(target: Node3D, amount: int) -> void:
	if target is Player or target.is_dead() or (target.has_method("can_be_seen_by") and not target.can_be_seen_by(peer_id)):
		return
	var hp_before: int = int(target.get("hp"))
	var killed: bool = target.server_take_damage(amount, self)
	CombatResolver.emit(self, target, hp_before - int(target.get("hp")), HitEvent.Kind.DANO_NO_TEMPO, &"nenhum", killed)
	if killed:
		server_on_kill(target)
	_publish_state()


## Recompensa por abater um lobo ou animal (qualquer nó do grupo "targets").
func server_on_kill(target: Node3D) -> void:
	server_grant_xp(target.xp_reward)
	var charge_before: float = stats.charge
	stats.add_charge(Circuits.KILL_CHARGE + int(stats.gear_bonus.get("charge_per_kill", 0)))  # D24; Absorvente
	if not stats.has_grace():
		_cue_charge(charge_before)
	var relic_stamina: float = Items.relic_trait(equipment.slots, "abate_estamina") if equipment else 0.0
	if relic_stamina > 0.0 and stats.max_stamina() > 0:  # Baioneta do 3º Batalhão (itens §3.7)
		stats.stamina = minf(stats.max_stamina(), stats.stamina + relic_stamina)
	var kill_zone: int = WorldLayout.zone(floori(target.position.x), floori(target.position.z))
	if not Contracts.on_kill(_contracts(), species_of_kill(target), kill_zone).is_empty():
		stats.progressed.emit()  # avisos de caça do quadro (missoes §3.5)
	for sp: String in kill_names(target):
		for id: String in Quests.on_kill(stats.quests, sp):
			stats.progressed.emit()
			notify(Quests.tracker_line(stats.quests, id, inventory.count))
	_credit_group_kill(target)
	if not stats.pet.is_empty():  # o pet cresce junto (D17)
		if Pets.add_xp(stats.pet, int(target.xp_reward) / 2) > 0:
			notify("Seu %s subiu para o nível %d!" % [Pets.display_name(stats.pet).to_lower(), stats.pet["level"]])
	var loot: Array = []
	if randf() < float(target.potion_drop_chance):
		loot.append([Items.potion_def(Items.POTIONS.keys().pick_random()), 1])
	var species: String = (target as Wolf).loot_key() if target is Wolf else str(target.get("species"))
	var rare: Dictionary = {}
	var drop_rng := RandomNumberGenerator.new()
	drop_rng.randomize()
	rare = Items.roll_gear_drop(species, WorldLayout.zone(floori(target.position.x), floori(target.position.z)),
		stats.class_id, drop_rng)  # viés de classe e tier por fonte (itens §3.4, §3.6)
	var coins: int = Items.gold_for_kill(species, drop_rng)  # k_ouro_abate (economia §4.1)
	if coins > 0:
		loot.append([Items.GOLD, coins])
	for drop: Array in Items.DROPS.get(species, []):
		if randf() < float(drop[2]):
			loot.append([drop[0], int(drop[1])])
	# D3: cai no chão, reservado para quem abateu.
	var world: World = World.find(self)
	for pair: Array in loot:
		world.drop_item(Items.new_instance(pair[0], pair[1]), target.position, PackedInt32Array([peer_id]))
		notify("%s deixou cair: %s%s." % [target.display_name(), Items.display_name(pair[0]),
			" ×%d" % pair[1] if pair[1] > 1 else ""])
	if not rare.is_empty():
		world.drop_item(rare, target.position, PackedInt32Array([peer_id]))
		notify("%s deixou cair algo raro: %s!" % [target.display_name(), Items.instance_name(rare["def"], rare["data"])])
	if not loot.is_empty() or not rare.is_empty():
		cue(&"item_drop")
	_publish_state()


# --- Inventário (servidor) ----------------------------------------------------

func load_ratio() -> float:
	if inventory == null or stats == null:
		return 0.0
	return (inventory.weight() + equipment.weight()) / max_carry()


## Peso máximo: o do nível, mais o bônus do pet (D17).
func max_carry() -> float:
	return Inventory.max_weight(stats.level) + Pets.carry_bonus(stats.pet)  # D25 + Lombo de carga do veado


# --- Equipamento (servidor) ---------------------------------------------------

## Camadas visuais vindas do equipamento: replicadas a todos em `state`.
var _look: Dictionary = {"arma": "", "cabeca": ""}


func refresh_look() -> void:
	var weapon: Variant = equipment.slots[Items.Slot.ARMA]
	var head: Variant = equipment.slots[Items.Slot.CABECA]
	_look = {
		"arma": Items.gear(weapon["def"]).get("weapon", "") if weapon else "",
		"cabeca": Items.gear(head["def"]).get("look", "") if head else "",
	}
	_publish_state()


func attack_power() -> int:
	var base: int = GameClasses.attack(stats.class_id, stats.level)
	base += Items.stat(equipment.slots[Items.Slot.ARMA], "attack") if equipment else 0
	return roundi(base * (1.0 + status.power(StatusEffects.Kind.ATAQUE)))


func defense() -> int:
	var total: int = roundi(status.power(StatusEffects.Kind.DEFESA))
	if equipment:
		for it: Variant in equipment.slots:
			total += Items.stat(it, "defense")
	return total


## Motivo para não poder equipar `def`, ou "".
func equip_block_reason(def: String) -> String:
	if not Items.is_gear(def):
		return "Isso não se equipa."
	var weapon: String = Items.gear(def).get("weapon", "")
	if weapon != "" and not GameClasses.can_use_weapon(stats.class_id, weapon):
		return "%s não usa %s." % [GameClasses.display_name(stats.class_id), Items.display_name(def).to_lower()]
	return ""


## Equipa o item do slot do inventário; o que estava equipado volta para esse slot.
func server_equip(inv_slot: int) -> String:
	if not inventory.is_valid_slot(inv_slot) or inventory.slots[inv_slot] == null:
		return "vazio"
	var it: Dictionary = inventory.slots[inv_slot]
	var reason: String = equip_block_reason(it["def"])
	if reason != "":
		notify(reason)
		cue(&"ui_erro")
		send_inventory()
		return reason
	var eq: int = int(Items.gear(it["def"])["slot"])
	var inv_snap: Array = inventory.snapshot()
	var eq_snap: Array = equipment.snapshot()
	inventory.slots[inv_slot] = equipment.slots[eq]
	equipment.slots[eq] = it
	if not Session.commit_items(self, PackedInt32Array([inv_slot]), PackedInt32Array([eq]), inv_snap, eq_snap):
		send_inventory()
		return "erro"
	cue(UiSounds.equip(String(it["def"])))  # metal, couro ou tecido (som §3.9)
	refresh_look()
	send_inventory()
	return ""


## Tira o equipamento para `to_slot` do inventário (ou o primeiro vazio, se -1).
## Se `to_slot` tiver um equipamento do mesmo tipo de slot, troca.
func server_unequip(equip_slot: int, to_slot: int = -1) -> String:
	if not equipment.is_valid_slot(equip_slot) or equipment.slots[equip_slot] == null:
		return "vazio"
	if to_slot < 0:
		to_slot = inventory.first_empty()
	if to_slot < 0 or not inventory.is_valid_slot(to_slot):
		notify("Inventário cheio.")
		cue(&"ui_erro")
		return "cheio"
	var target: Variant = inventory.slots[to_slot]
	if target != null:
		return server_equip(to_slot) if Items.is_gear(target["def"]) \
			and int(Items.gear(target["def"])["slot"]) == equip_slot else "ocupado"
	var inv_snap: Array = inventory.snapshot()
	var eq_snap: Array = equipment.snapshot()
	inventory.slots[to_slot] = equipment.slots[equip_slot]
	equipment.slots[equip_slot] = null
	if not Session.commit_items(self, PackedInt32Array([to_slot]), PackedInt32Array([equip_slot]), inv_snap, eq_snap):
		send_inventory()
		return "erro"
	refresh_look()
	send_inventory()
	return ""


## Gasta durabilidade do equipamento do slot (D16). Ao chegar a zero, avisa: o item
## continua equipado, mas sem atributos até ser consertado.
func wear(eq: int, amount: int) -> void:
	var it: Variant = equipment.slots[eq] if equipment else null
	if it == null or amount <= 0:
		return
	var dur: int = int(it["data"].get("dur", 0))
	if dur <= 0:
		return
	var snap: Array = equipment.snapshot()
	it["data"]["dur"] = maxi(0, dur - amount)
	if not Session.commit_items(self, PackedInt32Array(), PackedInt32Array([eq]), [], snap):
		return
	if int(it["data"]["dur"]) == 0:
		notify("%s quebrou! Fica sem atributos até ser consertado." % Items.display_name(it["def"]))
		cue(&"ui_erro")
		_publish_state()
		send_inventory()


## NPC de um tipo ao alcance?
func near_villager_kind(kind: String) -> bool:
	var v: Villager = World.find(self).nearest_villager(position, WorldLayout.INTERACT_RADIUS)
	return v != null and v.kind == kind


## Aplica a aparência. A primeira vez (criação) é grátis e em qualquer lugar e também
## define o nascimento (`grace`: com Graça vira Vagante de mana); depois só com a barbeira, por
## ouro (sexo 50, o resto 20), e `grace` é ignorado. Grava ouro e aparência juntos.
func server_customize(look: Dictionary, grace: bool = false) -> String:
	var reason: String = Appearance.validate(look)
	if reason != "":
		notify(reason)
		return reason
	var cost: int = 0
	if stats.customized:
		if not near_villager_kind("barbeira"):
			notify("Procure a barbeira da vila para mudar a aparência.")
			cue(&"ui_erro")
			return "longe"
		cost = Appearance.price(stats.appearance, look)
		if cost == 0:
			return ""
		if not stats.spend_gold(cost, "barbeira"):
			notify("Custa %d de ouro; você tem %d." % [cost, stats.gold])
			cue(&"ui_erro")
			return "sem ouro"
	var born: bool = not stats.customized
	if born and grace and stats.choose_birth(true) == "":
		server_give_class_kit()  # troca o porrete pelo cajado de quem tem Graça
	if born:
		Reputation.start(stats.story, stats.has_grace())  # Vila 100 sem Graça, 0 com Graça (npcs §3.5)
	stats.appearance = look.duplicate()
	stats.customized = true
	stats.progressed.emit()  # uma linha só: ouro, classe e aparência gravados juntos
	if cost > 0:
		notify("Rosa: Ficou ótimo! (%d de ouro)" % cost)
	cue(&"ui_clique")
	_publish_state()
	send_inventory()
	return ""


## Espécie de um abatido ("lobo" para o Wolf).
## Nomes que um abate cumpre: a espécie e, se houver, a variante (alvo de passo, missoes §3.6).
static func kill_names(target: Node) -> Array[String]:
	var out: Array[String] = [species_of_kill(target)]
	var v: Variant = target.get("variant")
	if v is String and String(v) != "" and String(v) != out[0]:
		out.append(String(v))
	return out


static func species_of_kill(target: Node) -> String:
	return "lobo" if target is Wolf else str(target.get("species"))


## Fala de missão com o aldeão `kind`: entrega a missão cumprida, senão aceita a próxima
## disponível, senão mostra o progresso. Retorna "" ou o motivo.
func server_quest_talk(kind: String) -> String:
	if not near_villager_kind(kind):
		return "longe"
	if kind == "bruxa" and inventory.count("coracao_cinza") > 0 and Story.ending(stats.story).is_empty():
		return server_hand_heart("coracao_raizes")  # a bruxa queima o coração (historia §3.5)
	_on_quest_steps(Quests.on_talk(stats.quests, kind))
	var have: Callable = inventory.count
	var active: String = Quests.active_from(stats.quests, kind)
	if active != "" and Quests.is_complete(stats.quests, active, have):
		return _finish_quest(active)
	var offer: Array[String] = Quests.available(stats.quests, kind, stats.level, stats.story, stats.has_grace())
	if active == "" and not offer.is_empty():
		var id: String = offer[0]
		_accept_quest(id)
		stats.progressed.emit()
		notify(Quests.DEFS[id]["text"])
		notify("Missão aceita: %s." % Quests.DEFS[id]["name"])
		cue(&"ui_notificacao")
		_publish_state()
		return ""
	if active != "":
		notify(Quests.tracker_line(stats.quests, active, have))
		return "em andamento"
	return "nada"


# --- Rendição de povo (missoes §3.9) --------------------------------------------------

## Caixa da rendição para este jogador, ou {} se ele não pode decidir. O rendido é qualquer nó
## com `surrender: Surrender` (os povos, quando existirem; bestiário §3.8).
func server_surrender_view(target: Node) -> Dictionary:
	var s: Variant = target.get("surrender") if target else null
	if not s is Surrender or (s as Surrender).outcome != "" or not peer_id in (s as Surrender).hitters:
		return {}
	return Surrender.view(String(target.call("display_name")) if target.has_method("display_name") else (s as Surrender).povo)


## Resposta na caixa: decide (o primeiro vale), muda a reputação só de quem decidiu e conta a
## derrota nos objetivos de todos que feriram. A XP já saiu na derrota, igual nos três fins.
func server_surrender_answer(target: Node, choice: String) -> String:
	var s: Variant = target.get("surrender") if target else null
	if not s is Surrender:
		return "nada"
	var witness: bool = target.call("village_witness") if target.has_method("village_witness") else true
	var why: String = (s as Surrender).decide(peer_id, choice, stats.story, Economy.today(), witness)
	if why != "":
		notify(why)
		cue(&"ui_erro")
		return why
	stats.progressed.emit()
	_publish_state()
	server_finish_surrender(target)
	return ""


## Fecha a rendição (escolha, omissão ou fuga): objetivos de todos que feriram e o povo reage.
func server_finish_surrender(target: Node) -> void:
	var s: Surrender = target.get("surrender")
	var world: World = World.find(self)
	var moved: Dictionary = s.count_defeat(species_of_kill(target), func(peer: int) -> Dictionary:
		var p: Player = world.get_player(peer) if world else null
		return p.stats.quests if p else {})
	for peer: Variant in moved:
		var p: Player = world.get_player(int(peer))
		for id: String in moved[peer]:
			p.stats.progressed.emit()
			p.notify(Quests.tracker_line(p.stats.quests, id, p.inventory.count))
	if target.has_method("on_surrender_done"):
		target.call("on_surrender_done", s.outcome)  # tributo, fuga ou corpo (itens §3.13)


@rpc("any_peer", "call_local", "reliable")
func rpc_surrender_view(entity: Dictionary) -> void:
	if not _from_owner():
		return
	var world: World = World.find(self)
	var target: Node = world.entity_from_id(entity) if world else null
	var view: Dictionary = server_surrender_view(target)
	if view.is_empty():
		return
	var povo: String = (target.get("surrender") as Surrender).povo
	if peer_id == multiplayer.get_unique_id():
		rpc_surrender_dialog(entity, povo, String(view["texto"]), view["opcoes"])
	elif multiplayer.get_peers().has(peer_id):
		rpc_surrender_dialog.rpc_id(peer_id, entity, povo, String(view["texto"]), view["opcoes"])


@rpc("any_peer", "call_local", "reliable")
func rpc_surrender_answer(entity: Dictionary, choice: String) -> void:
	if _from_owner():
		var world: World = World.find(self)
		server_surrender_answer(world.entity_from_id(entity) if world else null, choice)


signal surrender_dialog(entity: Dictionary, povo: String, text: String, options: Array)


@rpc("authority", "call_local", "reliable")
func rpc_surrender_dialog(entity: Dictionary, povo: String, text: String, options: Array) -> void:
	surrender_dialog.emit(entity, povo, text, options)


# --- Marcas de missão (missoes §3.3) -------------------------------------------------

## Marca de missão ao alcance do G: pista a coletar ou alvo de "usar_em" com o item.
func quest_mark_near() -> Dictionary:
	return Quests.mark_at(stats.quests, position, WorldLayout.INTERACT_RADIUS + 0.5, inventory.count)


## G numa marca: coleta a pista ou usa o item no alvo (tirado do inventário). "" ou o motivo.
func server_quest_mark() -> String:
	var world: World = World.find(self)
	if world and world.area_events:  # o rito da Pedra vem antes das marcas de missão (historia §3.5)
		var rite: String = world.area_events.rite_g(self, WorldClock.now())
		if rite != "nada":
			cue(&"ui_notificacao" if rite == "" else &"ui_erro")
			_publish_state()
			return rite
	var mark: Dictionary = quest_mark_near()
	if mark.is_empty():
		return "nada"
	if mark["tipo"] == "usar_em":
		if int(mark["falta"]) > 0:
			notify("Precisa de %d × %s." % [int(mark["quantidade"]), Items.display_name(String(mark["item"]))])
			cue(&"ui_erro")
			return "sem item"
		var snap: Array = inventory.snapshot()
		if not Session.commit_inventory(self, inventory.remove(String(mark["item"]), int(mark["quantidade"])), snap):
			send_inventory()
			return "erro"
		send_inventory()
	Quests.apply_mark(stats.quests, mark)
	cue(&"ui_notificacao")
	_on_quest_steps([String(mark["id"])] as Array[String])
	_publish_state()
	return ""


@rpc("any_peer", "call_local", "reliable")
func rpc_quest_mark() -> void:
	if _from_owner():
		server_quest_mark()


# --- Quadro de avisos (missoes §3.5) -------------------------------------------------

## Quadro ao alcance? (Praça do Poço; posição em data/missoes/contratos.json)
func near_board() -> bool:
	var t: Array = Contracts.cfg().get("quadro", [0, 0])
	return Vector2(position.x - (float(t[0]) + 0.5), position.z - (float(t[1]) + 0.5)).length() <= WorldLayout.INTERACT_RADIUS + 0.5


func _contracts() -> Dictionary:
	return Contracts.state(stats.story, Session.account_name(peer_id), stats.level, Contracts.board_day())


## Vista do quadro: os 3 avisos do dia com estado e progresso, entregas e custo da troca.
func server_board_view() -> Dictionary:
	var c: Dictionary = _contracts()
	var rows: Array = []
	for id: String in c["oferta"]:
		var t: Dictionary = Contracts.template(id)
		var st: String = "feito" if id in c["feitos"] else ("pronto" if Contracts.ready(c, id, inventory.count) else ("ativo" if c["ativos"].has(id) else "livre"))
		var have: int = inventory.count(String(t["alvo"])) if String(t["objetivo"]) == "entregar" else int(c["ativos"].get(id, 0))
		rows.append({"id": id, "texto": Contracts.text(id, String(c["dia"])), "remetente": String(t["remetente"]),
			"estado": st, "progresso": "%d/%d" % [mini(have, int(t["quantidade"])), int(t["quantidade"])],
			"recompensa": Contracts.reward(id, stats.level)})
	return {"avisos": rows, "entregas": int(c["entregas"]), "max": int(Contracts.cfg().get("entregas_dia", 3)),
		"troca": Contracts.swap_cost(c)}


## Ação no quadro: aceitar, entregar ou trocar um aviso. "" ou o motivo.
func server_board_action(action: String, id: String) -> String:
	if not near_board():
		return "longe"
	var c: Dictionary = _contracts()
	var reason: String = ""
	match action:
		"aceitar":
			reason = Contracts.accept(c, id)
		"entregar":
			if not Contracts.ready(c, id, inventory.count):
				reason = "Ainda não está pronto."
			elif not Contracts.can_turn_in(c):
				reason = "Já entregou %d avisos hoje. Volte amanhã." % int(Contracts.cfg().get("entregas_dia", 3))
			else:
				var t: Dictionary = Contracts.template(id)
				if String(t["objetivo"]) == "entregar":
					var snap: Array = inventory.snapshot()
					if not Session.commit_inventory(self, inventory.remove(String(t["alvo"]), int(t["quantidade"])), snap):
						send_inventory()
						return "erro"
				var r: Dictionary = Contracts.reward(id, stats.level)
				Contracts.turn_in(c, id)
				stats.story["rep"]["vila"] = clampi(int(stats.story["rep"].get("vila", 0)) + int(r["vila"]), 0, 1000)
				stats.add_gold(int(r["gold"]), "missao")
				notify("Aviso cumprido: %s (+%d XP, +%d de ouro, Vila +%d)." % [String(t["remetente"]), int(r["xp"]), int(r["gold"]), int(r["vila"])])
				server_grant_xp(int(r["xp"]))
				cue(UiSounds.QUEST_DONE)
				cue(UiSounds.COIN)
				send_inventory()
		"trocar":
			var cost: int = Contracts.swap_cost(c)
			if stats.gold < cost:
				reason = "Trocar custa %d de ouro." % cost
			else:
				var rng := RandomNumberGenerator.new()
				rng.randomize()
				if Contracts.swap(c, id, stats.level, rng) == "":
					reason = "Não há outro aviso para trocar."
				elif cost > 0:
					stats.spend_gold(cost, "quadro")
		_:
			reason = "?"
	if reason != "":
		notify(reason)
		cue(&"ui_erro")
		return reason
	stats.progressed.emit()
	_publish_state()
	return ""


@rpc("any_peer", "call_local", "reliable")
func rpc_board(action: String, id: String) -> void:
	if not _from_owner():
		return
	if action != "ver":
		server_board_action(action, id)
	var view: Dictionary = server_board_view()
	if peer_id == multiplayer.get_unique_id():
		rpc_board_view(view)
	elif multiplayer.get_peers().has(peer_id):
		rpc_board_view.rpc_id(peer_id, view)


signal board_viewed(view: Dictionary)


@rpc("authority", "call_local", "reliable")
func rpc_board_view(view: Dictionary) -> void:
	board_viewed.emit(view)


## Caixa da missão (missoes §3.4): texto e opções para o aldeão `kind`. Oferta: Aceitar e
## Agora não; em andamento: a linha do rastreador; pronta: Entregar, ou as respostas do passo
## "escolher" (escolhas avisam "Isso não tem volta"; sabor só fala e volta).
func server_quest_view(kind: String) -> Dictionary:
	if not near_villager_kind(kind):
		return {}
	_on_quest_steps(Quests.on_talk(stats.quests, kind))
	var have: Callable = inventory.count
	var active: String = Quests.active_from(stats.quests, kind)
	var pick: String = _quest_to_answer(kind)
	if pick != "":
		var opts: Array = []
		var cs: Array = Quests.choices_of(stats.quests, pick)
		for i: int in cs.size():
			var sabor: bool = String(cs[i].get("tipo", "escolha")) == "sabor"
			opts.append(["%s:%d" % ["sabor" if sabor else "escolha", i], String(cs[i]["texto"]), not sabor])
		if opts.is_empty():
			opts.append(["entregar", "Entregar", false])
		return {"texto": Quests.tracker_line(stats.quests, pick, have), "opcoes": opts}
	if active != "":
		var pt: String = String(Quests.DEFS[active].get("progress_text", ""))
		return {"texto": pt if pt != "" else Quests.tracker_line(stats.quests, active, have), "opcoes": []}
	var offer: Array[String] = Quests.available(stats.quests, kind, stats.level, stats.story, stats.has_grace())
	if not offer.is_empty():
		var qid: String = offer[0]
		var def: Dictionary = Quests.DEFS[qid]
		var tag: String = "História" if String(def["tipo"]) == "historia" else "Secundária"
		var rew: String = Quests.reward_summary(qid, stats.level, stats.has_grace())
		var txt: String = "[%s · Nv %d] %s\n%s" % [tag, int(def["level"]), String(def["name"]), String(def["text"])]
		if rew != "":
			txt += "\nRecompensa: %s" % rew
		return {"texto": txt, "opcoes": [["aceitar:" + qid, "Aceitar", false], ["recusar", "Agora não", false]]}
	return {}


## Resposta na caixa da missão. Devolve a próxima vista (sabor volta à mesma caixa) ou {}.
func server_quest_answer(kind: String, option: String) -> Dictionary:
	if not near_villager_kind(kind):
		return {}
	if option.begins_with("aceitar:"):
		var id: String = option.substr(8)
		if id in Quests.available(stats.quests, kind, stats.level, stats.story, stats.has_grace()):
			_accept_quest(id)
			stats.progressed.emit()
			notify("Missão aceita: %s." % Quests.DEFS[id]["name"])
			cue(&"ui_notificacao")
			_publish_state()
		return {}
	if option == "recusar":
		return {}  # a oferta continua lá
	var active: String = _quest_to_answer(kind)
	if active == "":
		return {}
	if option == "entregar":
		if not Quests.is_complete(stats.quests, active, inventory.count):
			return {}
		_finish_quest(active)
		return {}
	var i: int = option.get_slice(":", 1).to_int()
	var c: Dictionary = Quests.choose(stats.quests, stats.story, active, i)
	if c.is_empty():
		return {}
	if String(c.get("tipo", "escolha")) == "sabor":
		var view: Dictionary = server_quest_view(kind)
		view["texto"] = String(c.get("fala", view.get("texto", "")))
		return view
	if c.has("fala"):  # a escolha também pode ter fala (o sonho que a bruxa conta)
		notify(String(c["fala"]))
	if not Quests.is_complete(stats.quests, active, inventory.count):  # escolha no meio da cadeia
		Quests.after_choice(stats.quests, active)
		_on_quest_steps([active] as Array[String])  # flag e reputação gravadas (sem volta)
		_publish_state()
		return {}
	stats.progressed.emit()  # flag e reputação gravadas junto com a missão (sem volta)
	_finish_quest(active)
	return {}


## Missão que o aldeão `kind` está esperando responder: a pronta para entregar a ele ou a que
## está num passo "escolher" com ele. "" se nenhuma.
func _quest_to_answer(kind: String) -> String:
	var active: String = Quests.active_from(stats.quests, kind)
	if active != "" and Quests.is_complete(stats.quests, active, inventory.count):
		return active
	return Quests.choice_from(stats.quests, kind)


@rpc("any_peer", "call_local", "reliable")
func rpc_quest_view(kind: String) -> void:
	if _from_owner():
		_send_quest_dialog(kind, server_quest_view(kind))


@rpc("any_peer", "call_local", "reliable")
func rpc_quest_answer(kind: String, option: String) -> void:
	if _from_owner():
		_send_quest_dialog(kind, server_quest_answer(kind, option))


func _send_quest_dialog(kind: String, view: Dictionary) -> void:
	if view.is_empty():
		return
	if peer_id == multiplayer.get_unique_id():
		rpc_quest_dialog(kind, String(view["texto"]), view["opcoes"])
	elif multiplayer.get_peers().has(peer_id):
		rpc_quest_dialog.rpc_id(peer_id, kind, String(view["texto"]), view["opcoes"])


signal quest_dialog(kind: String, text: String, options: Array)


@rpc("authority", "call_local", "reliable")
func rpc_quest_dialog(kind: String, text: String, options: Array) -> void:
	quest_dialog.emit(kind, text, options)


## Aceita a missão `id`: abre o capítulo dela e grava o nome do Cinzento que a oferta diz
## (historia-e-progressao §3.3, §3.4).
func _accept_quest(id: String) -> void:
	stats.quests[id] = {"state": Quests.ACTIVE, "passo": 0, "count": 0, "escolhas": {}}
	var d: Dictionary = Quests.DEFS[id]
	Story.enter_chapter(stats.story, int(d.get("capitulo", 0)))
	if d.get("ouve_nome", {}).has("oferta"):
		Story.hear(stats.story, String(d["ouve_nome"]["oferta"]))


func _finish_quest(id: String) -> String:
	var d: Dictionary = Quests.DEFS[id]
	var goal: Dictionary = Quests.goal_of(stats.quests, id)
	var reward: Dictionary = d["reward"].duplicate()
	reward.merge(Quests.reward_for(id, stats.level), true)  # fórmula do tipo e queda fora de faixa (missoes §4)
	reward = Quests.birth_reward(reward, stats.has_grace())  # par por nascimento (missoes §3.7)
	if goal["type"] == "entregar":
		var snap: Array = inventory.snapshot()
		if not Session.commit_inventory(self, inventory.remove(goal["what"], int(goal["count"])), snap):
			send_inventory()
			return "erro"
	stats.quests[id]["state"] = Quests.DONE
	if d.get("ouve_nome", {}).has("entrega"):
		Story.hear(stats.story, String(d["ouve_nome"]["entrega"]))
	for f: Variant in d.get("flags_fim", []):
		Story.add_flag(stats.story, String(f))
	if bool(d.get("sonho_emprestado", false)):
		Story.lend_dream(stats.story)
	stats.add_gold(int(reward.get("gold", 0)), "missao")
	if reward.has("exposure"):
		stats._set_exposure(stats.exposure - float(reward["exposure"]))
	for pair: Array in reward.get("items", []):
		server_give_item(pair[0], int(pair[1]))
	notify(d["done_text"])
	notify("Missão concluída: %s (+%d XP, +%d de ouro)." % [d["name"], int(reward.get("xp", 0)), int(reward.get("gold", 0))])
	server_grant_xp(int(reward.get("xp", 0)))
	stats.progressed.emit()
	cue(UiSounds.QUEST_DONE)  # som próprio (som §3.9)
	if int(reward.get("gold", 0)) > 0:
		cue(UiSounds.COIN)
	send_inventory()
	_publish_state()
	return ""


## Trata a Exposição com a curandeira, com o ouro que houver. Retorna "" ou o motivo.
func server_treat_exposure() -> String:
	var reason: String = ""
	if not near_villager_kind("curandeira"):
		reason = "Procure a curandeira da vila."
	elif stats.has_grace():
		reason = "Curandeira: Você nasceu com Graça. A Corrente não deixa marca em você."
	elif Exposure.treat_points(stats.exposure) <= 0:
		reason = "Curandeira: Não há Queima em você. Volte se a mata te ferir."
	if reason != "":
		notify(reason)
		cue(&"ui_erro")
		return reason
	var price: int = Exposure.treat_price(stats.exposure)
	var points: int = stats.treat_exposure()
	if points <= 0:
		notify("Curandeira: O tratamento custa %d de ouro por ponto (tudo: %d). Você tem %d. Faltam %d de ouro." \
			% [Exposure.TREAT_PRICE_PER_POINT, price, stats.gold, Exposure.TREAT_PRICE_PER_POINT - stats.gold])
		cue(&"ui_erro")
		return "sem ouro"
	notify("Curandeira: Pronto, tirei %d de Exposição (%d de ouro). Restam %d." \
		% [points, points * Exposure.TREAT_PRICE_PER_POINT, ceili(stats.exposure)])
	cue(&"exposicao_tratar")  # pano molhado e suspiro, nunca a poção (som §3.6)
	_publish_state()
	send_inventory()  # o ouro aparece no inventário
	return ""


## Começa a coletar ou pescar no ponto mais perto (D11): confere ferramenta, alcance e
## cargas; o resultado sai em _tick_gather depois do tempo da ação. Retorna "" ou o motivo.
func server_start_gather() -> String:
	var reason: String = ""
	var tile: Vector2i = Gathering.find_target(position, _facing_vec)
	var src: Dictionary = Gathering.source_at(tile) if tile.x >= 0 else {}
	if stats.is_dead():
		reason = "Você está caído."
	elif not _gather.is_empty():
		reason = "Você já está coletando."
	elif src.is_empty():
		reason = "Nada para coletar aqui."
	elif inventory.count(src["tool"]) <= 0:
		reason = "Precisa de %s. O mercador Otávio, na praça, empresta." % Items.display_name(src["tool"]).to_lower()
	elif bool(src.get("noite", false)) and not WorldClock.is_rule_night(WorldClock.day_phase()):
		reason = "A %s só abre à noite." % String(src["name"])  # flor-da-lua (bestiário §3.10)
	elif World.find(self).gathering.charges(tile, _now()) <= 0:
		reason = "Esgotado. Volta em %d s." % ceili(World.find(self).gathering.respawn_in(tile, _now()))
	elif inventory.room_for(Gathering.item_at(tile)) <= 0 or not _fits_weight(Gathering.item_at(tile)):
		reason = "Sem espaço."  # checado antes de gastar a carga (oficios §3.2 item 6)
	if reason != "":
		notify(reason)
		cue(&"ui_erro")
		return reason
	_face(Vector3(tile.x + 0.5 - position.x, 0, tile.y + 0.5 - position.z))
	var verb: String = "Pescando" if src["craft"] == Crafts.PESCA else "Coletando"
	var level: int = Crafts.level_of(stats.crafts, src["craft"])
	var t: float = Gathering.duration(float(src["time"]), level, tool_grade(String(src["tool"])))  # 4.2
	_gather = {"tile": tile, "left": t, "total": t, "src": src,
		"label": "%s: %s" % [verb, Items.display_name(Gathering.item_at(tile))], "bite": -1.0, "hooked": false}
	if src["craft"] == Crafts.PESCA:  # a boia afunda num instante sorteado aqui (4.5)
		var j: float = float(Gathering.cfg().get("fisgada", {}).get("janela_s", 0.6))
		_gather["bite"] = minf(Gathering.roll_bite(_gather_rng), maxf(0.0, t - j))
	_publish_state()
	return ""


var _gather_rng := RandomNumberGenerator.new()


## Grau da melhor ferramenta `def` no inventário (feita com qualidade: Bom/Fino/Obra-prima;
## emprestada ou comprada: Comum). Reduz o tempo da coleta (oficios §3.2 item 5).
func tool_grade(def: String) -> String:
	var best: int = -1
	for it: Variant in inventory.slots:
		if it != null and String(it["def"]) == def:
			best = maxi(best, int((it.get("data", {}) as Dictionary).get("q", -1)))
	return Items.grade_of(best) if best >= 0 else "Comum"


## G durante a pesca: vale se cair na janela depois da boia afundar (4.5, com a latência).
## Errar ou apertar antes não perde o peixe nem cancela. Devolve true se fisgou.
func server_hook() -> bool:
	if _gather.is_empty() or float(_gather.get("bite", -1.0)) < 0.0 or _gather.get("hooked", false) or _gather.get("pressed", false):
		return false
	var t_g: float = float(_gather["total"]) - float(_gather["left"])
	if t_g < float(_gather["bite"]):
		return false  # antes da boia: não conta e não cancela
	_gather["pressed"] = true
	_gather["hooked"] = Gathering.hook_ok(float(_gather["bite"]), t_g, rtt_ms())
	if _gather["hooked"]:
		cue(&"ui_notificacao")
		notify("Fisgou!")
	return _gather["hooked"]


## Servidor: avança a coleta; cancela se andou ou caiu, entrega quando o tempo acaba.
func _tick_gather(delta: float) -> void:
	_tick_consumables(delta)
	if _gather.is_empty():
		return
	if _gather.get("kind", "") == "atadura":
		_tick_bandage(delta)
		return
	if stats.is_dead() or moving:
		_cancel_gather({"craft": "Produção interrompida.", "montar": "Montagem interrompida."}.get(String(_gather.get("kind", "")), "Coleta interrompida."))
		return
	if _gather.get("kind", "") == "craft":
		_tick_craft(delta)
		return
	if _gather.get("kind", "") == "socorro":
		_tick_rescue(delta)
		return
	if _gather.get("kind", "") == "desmonte":
		_tick_dismantle(delta)
		return
	if _gather.get("kind", "") == "montar":
		_tick_build(delta)
		return
	_gather["left"] -= delta
	if _gather["left"] > 0.0:
		return
	var tile: Vector2i = _gather["tile"]
	var src: Dictionary = _gather["src"]
	var hooked: bool = bool(_gather.get("hooked", false))
	_gather = {}
	var item: String = Gathering.item_at(tile)
	if inventory.room_for(item) <= 0 or not _fits_weight(item):  # encheu durante a ação: a carga fica no ponto
		notify("Sem espaço.")
		cue(&"ui_erro")
		_publish_state()
		return
	var w: World = World.find(self)
	if not w.gathering.take(tile, _now()):
		notify("Alguém chegou antes: o ponto se esgotou.")
		cue(&"ui_erro")
		return
	if w.gathering.charges(tile, _now()) <= 0:
		w.server_notify_gather_depleted(tile, w.gathering.respawn_in(tile, _now()))
	var craft: String = src["craft"]
	var level: int = Crafts.level_of(stats.crafts, craft)
	var zone: int = WorldLayout.zone(tile.x, tile.y)
	var qty: int = Gathering.roll_yield(level, _gather_rng)  # rendimento extra (4.3)
	var find: Dictionary = Gathering.roll_find(src, zone, level, hooked, _gather_rng)  # achado (4.4)
	var xp: float = float(src["xp"]) * (float(Gathering.cfg().get("fisgada", {}).get("xp_mult", 1.5)) if hooked else 1.0)
	if find.get("graudo", false):
		qty *= int(find["qtd_mult"])
		xp *= float(find["xp_mult"])
	var got: int = server_give_item(item, mini(qty, inventory.room_for(item)))
	if got <= 0:
		return
	var extra: String = Gathering.roll_secondary(src, zone, _gather_rng)  # bolota, resina (bestiário §3.10)
	if extra != "" and inventory.room_for(extra) > 0:
		server_give_item(extra, 1)
		notify("+1 %s" % Items.display_name(extra))
	if find.has("item") and inventory.room_for(String(find["item"])) > 0:
		server_give_item(String(find["item"]), int(find["qtd"]))
	if String(find.get("texto", "")) != "":
		notify(String(find["texto"]))
		cue(&"item_drop")
	for i: int in got:
		_on_quest_steps(Quests.on_craft(stats.quests, item, WorldClock.is_rule_night(WorldClock.day_phase())))  # "oficio" (D23)
	var ups: int = craft_xp(craft, roundi(xp))
	notify("+%d %s (+%d XP de %s)" % [got, Items.display_name(item), roundi(xp), Crafts.NAMES[craft]])
	if ups > 0:
		notify("%s nível %d!" % [Crafts.NAMES[craft], Crafts.level_of(stats.crafts, craft)])


## Cabe mais um `def` sem passar do peso que trava o personagem?
func _fits_weight(def: String) -> bool:
	return (inventory.weight() + equipment.weight() + Items.weight(def)) / max_carry() <= Inventory.LOAD_STUCK


# --- Produção (oficios §3.3, §3.4, §3.8) -----------------------------------------------

## Começa a fazer `n` unidades da receita na estação ao alcance: canaliza t por unidade
## (andar ou levar dano cancela a unidade sem gastar material). "" ou o motivo.
func server_craft(id: String, n: int = 1, core: Array = []) -> String:
	var station: String = Recipes.station_near(position)
	var reason: String = ""
	if stats.is_dead():
		reason = "Você está caído."
	elif not _gather.is_empty():
		reason = "Você já está ocupado."
	elif station == "":
		reason = "Procure uma estação de ofício."
	else:
		reason = Recipes.check(id, station, stats.crafts, inventory.count, stats.gold, core)
	if reason != "":
		notify(reason)
		cue(&"ui_erro")
		return reason
	_start_craft_unit(id, station, clampi(n, 1, 99), core)
	return ""


func _start_craft_unit(id: String, station: String, n: int, core: Array = []) -> void:
	var r: Dictionary = Recipes.get_def(id)
	var t: float = float(r.get("t", 3))
	_gather = {"kind": "craft", "recipe": id, "station": station, "n": n, "left": t, "total": t, "core": core,
		"label": "Fazendo: %s%s" % [Items.display_name(String(r["produto"])), " (%d)" % n if n > 1 else ""]}
	_publish_state()


## Fim de uma unidade: material e taxa saem juntos, o item entra (ou cai no chão reservado ao
## artesão se não couber, D3), XP de produção; o lote segue com a próxima.
func _tick_craft(delta: float) -> void:
	_gather["left"] -= delta
	if _gather["left"] > 0.0:
		return
	var id: String = _gather["recipe"]
	var station: String = _gather["station"]
	var n: int = int(_gather["n"])
	var chosen: Array = _gather.get("core", [])
	_gather = {}
	var why: String = Recipes.check(id, station, stats.crafts, inventory.count, stats.gold, chosen)
	if why != "":  # o material sumiu no meio: nada é gasto
		notify(why)
		cue(&"ui_erro")
		_publish_state()
		return
	var r: Dictionary = Recipes.get_def(id)
	var snap: Array = inventory.snapshot()
	var changed := PackedInt32Array()
	var core: Array = Recipes.pick_core(id, inventory.count, chosen)  # núcleo de alquimia (§3.5)
	for pair: Array in r["insumos"] + core:
		changed.append_array(inventory.remove(String(pair[0]), int(pair[1])))
	if not Session.commit_inventory(self, changed, snap):
		send_inventory()
		_publish_state()
		return
	if Recipes.is_village(station):
		stats.spend_gold(Recipes.village_fee(), "estacao")  # taxa da estação da vila (§3.8)
	var prod: String = String(r["produto"])
	var qty: int = int(r.get("qtd", 1))
	var data: Dictionary = craft_data(id, core)
	var given: int = 0
	var room: int = inventory.room_for(prod)
	if room > 0 and _fits_weight(prod):
		given = server_give_item(prod, mini(qty, room), data)
	if given < qty:  # não coube: cai no chão reservado ao artesão (oficios §5)
		World.find(self).drop_item(Items.new_instance(prod, qty - given, data), position, PackedInt32Array([peer_id]))
		notify("Sem espaço: %s ficou no chão." % Items.display_name(prod))
	var craft: String = String(r["oficio"])
	var xp: int = Recipes.xp_for(id, Crafts.level_of(stats.crafts, craft))
	craft_xp(craft, xp)
	notify("+%d %s (+%d XP de %s)" % [qty, Items.display_name(prod), xp, Crafts.NAMES[craft]])
	cue(&"item_drop")
	send_inventory()
	if data.has("q") and Items.grade_of(int(data["q"])) == Items.GRADE_MASTERWORK:
		_announce_masterwork(id, prod)
	if n > 1:
		_start_craft_unit(id, station, n - 1, chosen)
	else:
		_publish_state()


var _craft_rng := RandomNumberGenerator.new()


## Dados da instância feita (oficios §3.7; itens 4.3): qualidade Q = 50 + 2·min(L_of − L_rec,
## 10) + B_mat + U(−15, 15) e o nome do artesão. Intermediários (barra, tábua) não têm grau.
## Equipamento nasce com a durabilidade cheia do grau.
func craft_data(id: String, core: Array = []) -> Dictionary:
	var r: Dictionary = Recipes.get_def(id)
	var prod: String = String(r.get("produto", ""))
	var data: Dictionary = Items.new_gear(prod)["data"] if Items.is_gear(prod) else {}
	if int(Items.DEFS.get(prod, {}).get("kind", -1)) == Items.Kind.MATERIAL:
		return data
	var l_of: int = Crafts.level_of(stats.crafts, String(r["oficio"]))
	var bm: int = Recipes.b_mat(id, core)
	if _relic_bonus and Items.is_gear(prod):  # peça de Relíquia desmontada vale como material especial
		bm = mini(bm + int(Recipes.dismantle_cfg().get("reliquia_b_esp", 15)), 15)
		_relic_bonus = false
	data["q"] = Items.quality_q(l_of, int(r["nivel"]), bm, _craft_rng.randi_range(-15, 15))
	data["crafter"] = Session.account_name(peer_id).substr(0, Items.CRAFTER_MAX)
	if Items.is_gear(prod):
		data["dur"] = Items.max_durability_of({"def": prod, "data": data})
	return data


# --- Desmonte (oficios §3.4, §4.8, §5) ---------------------------------------------------

## Próximo equipamento feito ganha o b_esp de Relíquia (oficios §5).
var _relic_bonus: bool = false


## Desmonta o equipamento do slot na forja: canaliza 3 s; a peça sai e os materiais entram
## só ao concluir; feitio se perde; Relíquia pede confirmação. "" ou o motivo.
func server_dismantle(slot: int, confirm: bool = false) -> String:
	var c: Dictionary = Recipes.dismantle_cfg()
	var it: Variant = inventory.slots[slot] if inventory.is_valid_slot(slot) else null
	var station: String = Recipes.station_near(position)
	var reason: String = ""
	if stats.is_dead():
		reason = "Você está caído."
	elif not _gather.is_empty():
		reason = "Você já está ocupado."
	elif not station in c.get("estacoes", ["forja"]):
		reason = "Desmonte na forja."
	elif it == null or not Items.is_gear(String(it["def"])):
		reason = "Só equipamento se desmonta."
	elif Recipes.is_village(station) and stats.gold < Recipes.village_fee():
		reason = "A estação cobra %d de ouro." % Recipes.village_fee()
	elif String(it.get("data", {}).get("reliquia", "")) != "" and not confirm:
		reason = "Relíquia: confirme de novo para desmontar (a peça some)."
	if reason != "":
		notify(reason)
		cue(&"ui_erro")
		return reason
	var t: float = float(c.get("t", 3))
	_gather = {"kind": "desmonte", "slot": slot, "def": String(it["def"]), "station": station, "left": t, "total": t,
		"label": "Desmontando: %s" % Items.instance_name(String(it["def"]), it.get("data", {}))}
	_publish_state()
	return ""


func _tick_dismantle(delta: float) -> void:
	_gather["left"] -= delta
	if _gather["left"] > 0.0:
		return
	var slot: int = _gather["slot"]
	var station: String = _gather["station"]
	var def: String = _gather["def"]
	_gather = {}
	var it: Variant = inventory.slots[slot] if inventory.is_valid_slot(slot) else null
	if it == null or String(it["def"]) != def:  # a peça saiu do lugar: nada acontece
		notify("A peça não está mais aí.")
		_publish_state()
		return
	var back: Array = Recipes.dismantle_return(it)
	var relic: bool = String(it.get("data", {}).get("reliquia", "")) != ""
	var snap: Array = inventory.snapshot()
	if not Session.commit_inventory(self, inventory.remove_at(slot, 1), snap):
		send_inventory()
		_publish_state()
		return
	if Recipes.is_village(station):
		stats.spend_gold(Recipes.village_fee(), "estacao")
	var parts: PackedStringArray = []
	for pair: Array in back:
		var got: int = server_give_item(String(pair[0]), mini(int(pair[1]), inventory.room_for(String(pair[0]))))
		if got < int(pair[1]):
			World.find(self).drop_item(Items.new_instance(String(pair[0]), int(pair[1]) - got), position, PackedInt32Array([peer_id]))
		parts.append("%d × %s" % [int(pair[1]), Items.display_name(String(pair[0]))])
	if relic:
		_relic_bonus = true
	var c: Dictionary = Recipes.dismantle_cfg()
	var craft: String = String(c.get("oficio", "forja"))
	var xp: int = Crafts.production_xp(int(c.get("xp", 5)), int(c.get("nivel", 1)), Crafts.level_of(stats.crafts, craft))
	craft_xp(craft, xp)
	notify("Desmontado: %s (+%d XP de %s)." % [", ".join(parts), xp, Crafts.NAMES[craft]])
	cue(&"item_drop")
	send_inventory()
	_publish_state()


@rpc("any_peer", "call_local", "reliable")
func rpc_dismantle(slot: int, confirm: bool) -> void:
	if _from_owner():
		server_dismantle(slot, confirm)


# --- Circuitos na forja (oficios §3.6, §4.7, §5) --------------------------------------

## Desencaixa o circuito `id` na Oficina: serviço com taxa para todos, ou de graça para o
## ferreiro de armas. Pode partir (4.7) e vira 1 sucata; o aviso sai antes, e só segue com
## `confirm`. O slot da barra esvazia. "" ou o motivo.
func server_unfit_circuit(id: String, confirm: bool = false) -> String:
	var c: Dictionary = Recipes.circuit_cfg()
	var smith: bool = Recipes.is_weaponsmith(stats.crafts)
	var fee: int = 0 if smith else int(c.get("taxa_desencaixe", 30))
	var p: float = Recipes.p_break(stats.crafts)
	var reason: String = ""
	if not Circuits.is_circuit(id) or int(stats.skills.get(id, 0)) <= 0:
		reason = "Esse circuito não está encaixado."
	elif Recipes.station_near(position) != String(c.get("estacao", "oficina")):
		reason = "Desencaixe na Oficina de circuitos."
	elif stats.gold < fee:
		reason = "O desencaixe custa %d de ouro." % fee
	elif inventory.room_for(id) <= 0:
		reason = "Sem espaço."
	elif not confirm:
		reason = "Desencaixar %s: %d%% de partir%s. Confirme." % [Skills.display_name(id), roundi(p * 100.0),
			", %d de ouro" % fee if fee > 0 else ""]
	if reason != "":
		notify(reason)
		if confirm or not reason.ends_with("Confirme."):
			cue(&"ui_erro")
		return reason
	var cq: Dictionary = stats.circuit_quality.get(id, {})
	var broke: bool = _craft_rng.randf() < p
	var snap: Array = inventory.snapshot()
	var res: Dictionary = {}
	if broke:
		res = inventory.add(String(c.get("partido", "sucata_trincheira")), 1)
	else:
		var data: Dictionary = {}
		if int(cq.get("q", -1)) >= 0:
			data["q"] = int(cq["q"])
		if bool(cq.get("iso", false)):
			data["feitios"] = [{"id": "isolado", "v": 1}]
		res = inventory.add(id, 1, data)
	var keep_skill: int = int(stats.skills[id])
	var bar_slot: int = stats.skill_bar.find(id)
	stats.skills.erase(id)
	stats.circuit_quality.erase(id)
	if bar_slot >= 0:
		stats.skill_bar[bar_slot] = ""
	if not Session.commit_items(self, res["changed"], PackedInt32Array(), snap, [], true):
		stats.skills[id] = keep_skill
		if not cq.is_empty():
			stats.circuit_quality[id] = cq
		if bar_slot >= 0:
			stats.skill_bar[bar_slot] = id
		send_inventory()
		return "erro"
	if fee > 0:
		stats.spend_gold(fee, "desencaixe")
	notify("O circuito partiu: virou sucata." if broke else "%s desencaixado." % Skills.display_name(id))
	cue(&"ui_erro" if broke else &"item_drop")
	send_inventory()
	_publish_state()
	return ""


## Ferreiro de armas estuda um circuito caído (consumido) e aprende o molde para sempre.
func server_study_circuit(slot: int) -> String:
	var it: Variant = inventory.slots[slot] if inventory.is_valid_slot(slot) else null
	var reason: String = ""
	if it == null or not Circuits.is_circuit(String(it["def"])):
		reason = "Só circuito se estuda."
	elif not Recipes.is_weaponsmith(stats.crafts):
		reason = "Só o ferreiro de armas estuda circuitos."
	elif Recipes.station_near(position) != String(Recipes.circuit_cfg().get("estacao", "oficina")):
		reason = "Estude na Oficina de circuitos."
	elif String(it["def"]) in Crafts.molds(stats.crafts):
		reason = "Você já conhece esse molde."
	if reason != "":
		notify(reason)
		cue(&"ui_erro")
		return reason
	var def: String = String(it["def"])
	var snap: Array = inventory.snapshot()
	var molds: Array = Crafts.molds(stats.crafts).duplicate()
	molds.append(def)
	stats.crafts[Crafts.MOLDS_KEY] = molds
	if not Session.commit_items(self, inventory.remove_at(slot, 1), PackedInt32Array(), snap, [], true):
		molds.erase(def)
		stats.crafts[Crafts.MOLDS_KEY] = molds
		send_inventory()
		return "erro"
	notify("Molde aprendido: %s." % Skills.display_name(def))
	cue(UiSounds.BOOK_READ)  # livro lido (som §3.9)
	send_inventory()
	_publish_state()
	return ""


@rpc("any_peer", "call_local", "reliable")
func rpc_unfit_circuit(id: String, confirm: bool) -> void:
	if _from_owner():
		server_unfit_circuit(id, confirm)


@rpc("any_peer", "call_local", "reliable")
func rpc_study_circuit(slot: int) -> void:
	if _from_owner():
		server_study_circuit(slot)


## Primeira Obra-prima de cada receita no servidor: o treinador comenta por 24 h (oficios §3.7).
static var _masterworks: Dictionary = {}


func _announce_masterwork(id: String, prod: String) -> void:
	if _masterworks.has(id):
		return
	_masterworks[id] = Session.account_name(peer_id)
	var trainer: String = String(Crafts.TRAINERS.get(String(Recipes.get_def(id)["oficio"]), ""))
	var hours: float = float(Catalog.load_json(Recipes.PLANTS).get("obra_prima_bark_h", 24))
	Villager.add_news(trainer, "Vi %s que %s fez. Coisa fina." % [Items.display_name(prod).to_lower(), _masterworks[id]],
		WorldClock.now() + hours * 3600.0)


## Vista da estação ao alcance para a janela de ofício (oficios §3.3): receitas com o que
## falta, tempo, taxa e XP; as acima do nível ou do ramo vêm em cinza com o motivo; plantas do
## núcleo que servem; e, na forja, o que dá para desmontar. {} longe de estação.
func server_station_view() -> Dictionary:
	var station: String = Recipes.station_near(position)
	if station == "":
		return {}
	var have: Callable = inventory.count
	var rows: Array = []
	for id: String in Recipes.at_station(station):
		var r: Dictionary = Recipes.get_def(id)
		var craft: String = String(r["oficio"])
		var lock: String = Crafts.can_make(stats.crafts, craft, int(r["nivel"]))
		if lock == "" and r.has("ramo") and Crafts.branch_of(stats.crafts, craft) != String(r["ramo"]):
			lock = "Só o %s." % String(r["ramo"]).replace("_", " ")
		if lock == "" and bool(r.get("molde", false)) and not String(r["produto"]) in Crafts.molds(stats.crafts):
			lock = "Falta o molde."
		var ins: Array = []
		for pair: Array in r["insumos"]:
			ins.append([String(pair[0]), int(have.call(String(pair[0]))), int(pair[1])])
		var core: Dictionary = {}
		if r.has("nucleo"):
			core = {"qualidade": String(r["nucleo"]["qualidade"]), "qtd": int(r["nucleo"]["qtd"]),
				"opcoes": Recipes.core_options(id, have).map(func(d: String) -> Array: return [d, int(have.call(d))])}
		rows.append({"id": id, "produto": String(r["produto"]), "oficio": craft, "nivel": int(r["nivel"]),
			"insumos": ins, "nucleo": core, "t": float(r.get("t", 3)), "xp": Recipes.xp_for(id, Crafts.level_of(stats.crafts, craft)),
			"cinza": lock != "", "motivo": lock,
			"pode": lock == "" and Recipes.check(id, station, stats.crafts, have, stats.gold) == ""})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return [a["oficio"], a["nivel"]] < [b["oficio"], b["nivel"]])
	var parts: Array = []
	if station in Recipes.dismantle_cfg().get("estacoes", ["forja"]):
		for i: int in inventory.slots.size():
			var it: Variant = inventory.slots[i]
			if it != null and Items.is_gear(String(it["def"])):
				parts.append([i, Items.instance_name(String(it["def"]), it.get("data", {})),
					Recipes.dismantle_return(it).map(func(p: Array) -> String: return "%d × %s" % [p[1], Items.display_name(p[0])])])
	return {"estacao": station, "nome": String(Recipes.stations_cfg().get("estacoes", {}).get(station, {}).get("nome", station)),
		"taxa": Recipes.village_fee() if Recipes.is_village(station) else 0, "ouro": stats.gold, "receitas": rows, "desmontar": parts}


## Janela de ofício: "ver", "fazer" (receita, quantidade, plantas do núcleo) e "desmontar"
## (slot); responde com a vista nova.
@rpc("any_peer", "call_local", "reliable")
func rpc_station(action: String, id: String, n: int, core: Array) -> void:
	if not _from_owner():
		return
	match action:
		"fazer":
			server_craft(id, n, core)
		"desmontar":
			server_dismantle(id.to_int(), n > 0)
	var view: Dictionary = server_station_view()
	if peer_id == multiplayer.get_unique_id():
		rpc_station_view(view)
	elif multiplayer.get_peers().has(peer_id):
		rpc_station_view.rpc_id(peer_id, view)


signal station_viewed(view: Dictionary)


@rpc("authority", "call_local", "reliable")
func rpc_station_view(view: Dictionary) -> void:
	station_viewed.emit(view)


@rpc("any_peer", "call_local", "reliable")
func rpc_craft(id: String, n: int, core: Array = []) -> void:
	if _from_owner():
		server_craft(id, n, core)


## XP de ofício com o aviso da trava do 50 (oficios §3.1, §5): no máximo um por minuto.
## Devolve quantos níveis subiu.
func craft_xp(id: String, amount: int) -> int:
	var ups: int = stats.add_craft_xp(id, amount)
	var why: String = Crafts.lock_reason(stats.crafts, id)
	if why != "" and _now() - _lock_warned_at >= 60.0:
		_lock_warned_at = _now()
		notify(Crafts.lock_text(id, why))
	return ups


var _lock_warned_at: float = -1000.0


## Escolhe o ramo (D20) com o treinador do ofício, no nível 50. Definitivo (V37). "" ou o motivo.
func server_choose_branch(id: String, branch: String) -> String:
	var reason: String = ""
	if not Crafts.TRAINERS.has(id):
		reason = "Ofício sem ramo."
	elif not near_villager_kind(String(Crafts.TRAINERS[id])):
		reason = "Procure %s." % String(Villager.KINDS.get(Crafts.TRAINERS[id], ["", "o treinador"])[1])
	elif Crafts.level_of(stats.crafts, id) < Crafts.LOCK_LEVEL:
		reason = "O ramo se escolhe no nível %d de %s." % [Crafts.LOCK_LEVEL, Crafts.NAMES[id]]
	else:
		reason = Crafts.choose_branch(stats.crafts, id, branch)
	if reason != "":
		notify(reason)
		cue(&"ui_erro")
		return reason
	stats.progressed.emit()
	notify("Ramo de %s escolhido: %s." % [Crafts.NAMES[id], branch.replace("_", " ")])
	cue(&"level_up")
	_publish_state()
	return ""


@rpc("any_peer", "call_local", "reliable")
func rpc_choose_branch(id: String, branch: String) -> void:
	if _from_owner():
		server_choose_branch(id, branch)


# --- Acampamento (construcoes §3.6; ADR 0007) ----------------------------------------

## Fogueira (construcoes §3.6, §4.1): a ≤ 4 tiles e sem dano há 5 s, vida e estamina voltam
## × MULT_FOGO (soma o que falta além da regeneração base). Não acumula com outra fogueira.
func _tick_campfire(delta: float) -> void:
	if stats.is_dead():
		return
	var f: Dictionary = PlacedRules.cfg().get("fogo", {})
	var world: World = World.find(self)
	if world == null or world.placed == null or _now() - _last_combat < float(f.get("sem_dano_s", 5.0)):
		return
	if world.fire_near(position, float(f.get("raio_tiles", 4.0))) == null:
		return
	var extra: float = float(f.get("mult", 2.0)) - 1.0
	stats.heal(GameClasses.HP_REGEN * extra * delta)
	if stats.since_stamina_spend >= GameClasses.STAMINA_REGEN_DELAY:
		stats.stamina = minf(stats.max_stamina(), stats.stamina + GameClasses.STAMINA_REGEN * extra * delta)


## Conserto de campo na bancada (construcoes §3.6, D16): até 75% da durabilidade máxima, pelo
## preço por ponto do ferreiro. Devolve "" ou o motivo.
func server_field_repair() -> String:
	var cc: Dictionary = PlacedRules.cfg().get("conserto_campo", {})
	var world: World = World.find(self)
	var bench: Placed = world.placed_near(position, float(cc.get("raio_tiles", 2.5))) if world else null
	if bench == null or not bench.kind in cc.get("tipos", []):
		notify("Procure uma bancada de campanha.")
		return "longe"
	var cap_k: float = float(cc.get("teto", 0.75))
	var cost: int = 0
	var plan: Array = []  # [inv, slot, novo dur]
	for inv: Inventory in [inventory, equipment]:
		for i: int in inv.size():
			var it: Variant = inv.slots[i]
			if it == null or not Items.is_gear(String(it["def"])):
				continue
			var cap: int = floori(Items.max_durability_of(it) * cap_k)
			var dur: int = int(it["data"].get("dur", 0))
			if dur < cap:
				plan.append([inv, i, cap])
				cost += ceili((cap - dur) * int(Items.gear(it["def"])["tier"]) * Items.REPAIR_GOLD_PER_POINT)
	if plan.is_empty():
		notify("Na bancada só dá para consertar até %d%%." % roundi(cap_k * 100))
		return "nada"
	if stats.gold < cost:
		notify("O conserto de campo custa %d de ouro; você tem %d." % [cost, stats.gold])
		cue(&"ui_erro")
		return "sem ouro"
	var inv_snap: Array = inventory.snapshot()
	var eq_snap: Array = equipment.snapshot()
	var inv_changed := PackedInt32Array()
	var eq_changed := PackedInt32Array()
	for row: Array in plan:
		(row[0] as Inventory).slots[int(row[1])]["data"]["dur"] = int(row[2])
		(inv_changed if row[0] == inventory else eq_changed).append(int(row[1]))
	stats.spend_gold(cost, "conserto")
	if not Session.commit_items(self, inv_changed, eq_changed, inv_snap, eq_snap, true):
		stats.gold += cost
		send_inventory()
		return "erro"
	notify("Conserto de campo: tudo até %d%% (%d de ouro)." % [roundi(cap_k * 100), cost])
	cue(&"ui_clique")
	send_inventory()
	_publish_state()
	return ""


## Chave do dono das estruturas (a conta; um personagem por conta).
func owner_key() -> String:
	var who: String = Session.account_name(peer_id)
	return who if who != "" else "J%d" % peer_id


func _build_ctx() -> Dictionary:
	var world: World = World.find(self)
	var occupied: Array = []
	for p: Node in world.players.get_children():
		if p != self and p is Player:
			occupied.append(Vector2i(floori((p as Player).position.x), floori((p as Player).position.z)))
	if pet_node and is_instance_valid(pet_node):
		occupied.append(Vector2i(floori(pet_node.position.x), floori(pet_node.position.z)))
	var combat: bool = _now() - _last_combat < float(PlacedRules.cfg().get("combate_s", 5.0))
	return PlacedRules.ctx(owner_key(), position, combat, Crafts.level_of(stats.crafts, Crafts.CONSTRUCAO),
		world.placed_rules_list(), occupied)


## Começa a montar `kind` com o canto em `origin` (canalização; o material só sai ao concluir).
## Devolve "" ou o motivo.
func server_build(kind: String, origin: Vector2i) -> String:
	var reason: String = ""
	var d: Dictionary = PlacedRules.def_of(kind)
	if stats.is_dead():
		reason = "Você está caído."
	elif not _gather.is_empty():
		reason = "Você já está ocupado."
	else:
		reason = PlacedRules.check(kind, origin, _build_ctx())
	if reason == "":
		for pair: Array in d.get("custo", []):
			if inventory.count(String(pair[0])) < int(pair[1]):
				reason = "Falta %d × %s." % [int(pair[1]) - inventory.count(String(pair[0])), Items.display_name(String(pair[0]))]
				break
	if reason != "":
		notify(reason)
		cue(&"ui_erro")
		return reason
	var t: float = float(d.get("montar_s", 5.0))
	_gather = {"kind": "montar", "estrutura": kind, "origin": origin, "left": t, "total": t,
		"label": "Montando: %s" % String(d.get("nome", kind))}
	_publish_state()
	return ""


## Fim da montagem: confere de novo (outro pode ter montado no lugar), gasta o material e
## põe a estrutura no mundo.
func _tick_build(delta: float) -> void:
	_gather["left"] -= delta
	if _gather["left"] > 0.0:
		return
	var kind: String = _gather["estrutura"]
	var origin: Vector2i = _gather["origin"]
	_gather = {}
	var why: String = PlacedRules.check(kind, origin, _build_ctx())
	if why != "":
		notify("Lugar ocupado: %s" % why if why == "Muito perto de outra estrutura." else why)
		cue(&"ui_erro")
		_publish_state()
		return
	var d: Dictionary = PlacedRules.def_of(kind)
	var snap: Array = inventory.snapshot()
	var changed: PackedInt32Array = []
	for pair: Array in d.get("custo", []):
		var got: PackedInt32Array = inventory.remove(String(pair[0]), int(pair[1]))
		if got.is_empty():
			inventory.restore(snap)
			notify("Faltou material.")
			_publish_state()
			return
		changed.append_array(got)
	if not Session.commit_inventory(self, changed, snap):
		send_inventory()
		_publish_state()
		return
	var world: World = World.find(self)
	var node: Placed = World.PlacedScene.instantiate()
	node.name = "Estrutura_%s_%d_%d" % [kind, origin.x, origin.y]
	node.setup(kind, origin, owner_key(), owner_key())
	node.owner_char_id = Session.character_id_of(peer_id)
	world.placed.add_child(node, true)
	var last: Array = _built_at.get(kind, [Vector2i(-999, -999), -1000.0])
	var repeat: bool = last[0] == origin and _now() - float(last[1]) < float(PlacedRules.cfg().get("repetir_s", 300.0))
	_built_at[kind] = [origin, _now()]
	if not repeat:  # montar de novo no mesmo lugar antes de 5 min não dá XP (§4.3)
		craft_xp(Crafts.CONSTRUCAO, PlacedRules.xp(kind))
	notify("%s montada." % node.display_name())
	cue(&"ui_notificacao")
	stats.progressed.emit()
	send_inventory()
	_publish_state()


## Último lugar e instante em que montou cada tipo (anti-repetição de XP).
var _built_at: Dictionary = {}


## Desmonta a estrutura ao alcance (só o dono): devolve metade do material (§3.6).
func server_take_down() -> String:
	var world: World = World.find(self)
	var p: Placed = world.placed_near(position, WorldLayout.INTERACT_RADIUS + 1.0) if world else null
	if p == null:
		return "nada"
	if p.owner_key != owner_key():
		notify("Só o dono desmonta.")
		cue(&"ui_erro")
		return "dono"
	if p.has_items():
		notify("Esvazie o baú antes de desmontar.")
		cue(&"ui_erro")
		return "cheio"
	var back: float = float(PlacedRules.cfg().get("devolve", 0.5))
	for pair: Array in PlacedRules.def_of(p.kind).get("custo", []):
		var n: int = floori(int(pair[1]) * back)
		if n > 0:
			var got: int = server_give_item(String(pair[0]), mini(n, inventory.room_for(String(pair[0]))))
			if got < n:
				world.drop_item(Items.new_instance(String(pair[0]), n - got), position, PackedInt32Array([peer_id]))
	notify("%s desmontada." % p.display_name())
	p.queue_free()
	send_inventory()
	_publish_state()
	return ""


## Baú de acampamento ao alcance (só o dono abre): "ver", "guardar" (slot do inventário) ou
## "pegar" (slot do baú). Move a pilha inteira e grava os dois lados juntos. "" ou o motivo.
func server_chest(action: String, slot: int = -1) -> String:
	var world: World = World.find(self)
	var p: Placed = world.placed_near(position, WorldLayout.INTERACT_RADIUS + 1.0) if world else null
	if p == null or p.kind != "bau":
		return "longe"
	if p.owner_key != owner_key():
		notify("Só o dono abre este baú.")
		cue(&"ui_erro")
		return "dono"
	var from: Inventory = inventory if action == "guardar" else p.chest
	var to: Inventory = p.chest if action == "guardar" else inventory
	if action in ["guardar", "pegar"]:
		var it: Variant = from.slots[slot] if from.is_valid_slot(slot) else null
		if it == null:
			return "vazio"
		if action == "guardar" and Quests.reserved(stats.quests, String(it["def"])) > 0 and from.count(String(it["def"])) - int(it["qty"]) < Quests.reserved(stats.quests, String(it["def"])):
			notify("Isso está reservado para uma missão.")
			return "reservado"
		var dest: int = to.first_empty()
		if dest < 0:
			notify("Não cabe.")
			cue(&"ui_erro")
			return "cheio"
		var inv_snap: Array = inventory.snapshot()
		var chest_snap: Array = p.chest.snapshot()
		to.slots[dest] = it
		from.slots[slot] = null
		var inv_changed := PackedInt32Array([slot if action == "guardar" else dest])
		var chest_changed := PackedInt32Array([dest if action == "guardar" else slot])
		if not Session.commit_chest(self, p.chest, inv_changed, chest_changed, inv_snap, chest_snap):
			send_inventory()
			return "erro"
		send_inventory()
	_send_chest_view(p)
	return ""


signal chest_viewed(view: Array)


func _send_chest_view(p: Placed) -> void:
	var v: Array = p.chest.to_view()
	if peer_id == multiplayer.get_unique_id():
		chest_viewed.emit(v)
	elif multiplayer.get_peers().has(peer_id):
		rpc_chest_view.rpc_id(peer_id, v)


@rpc("authority", "call_local", "reliable")
func rpc_chest_view(view: Array) -> void:
	chest_viewed.emit(view)


@rpc("any_peer", "call_local", "reliable")
func rpc_chest(action: String, slot: int) -> void:
	if _from_owner():
		server_chest(action, slot)


@rpc("any_peer", "call_local", "reliable")
func rpc_build(action: String, kind: String, x: int, z: int) -> void:
	if not _from_owner():
		return
	if action == "montar":
		server_build(kind, Vector2i(x, z))
	elif action == "desmontar":
		server_take_down()
	elif action == "consertar":
		server_field_repair()


func _cancel_gather(text: String) -> void:
	if _gather.is_empty():
		return
	_gather = {}
	notify(text)
	_publish_state()


## Relógio da coleta (s). Usa o tempo do processo: as cargas vivem só em memória.
func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## Loja do Otávio (economia §3.3, §4.5): compra um item da lista pelo preço com o desconto
## da Vila; a 1ª ferramenta de cada tipo sai de graça. Ouro e item na mesma transação.
func server_buy(def: String) -> String:
	var reason: String = ""
	var price: int = Economy.shop_price(def, int(stats.story.get("rep", {}).get("vila", 0)), stats.story.get("ferramentas", []))
	if not near_villager_kind("mercador"):
		reason = "Procure o mercador Otávio na praça."
	elif Economy.shop_value(def) <= 0:
		reason = "Otávio: Isso eu não vendo."
	elif stats.gold < price:
		reason = "Otávio: Custa %d de ouro. Faltam %d." % [price, price - stats.gold]
	elif inventory.room_for(def) <= 0:
		reason = "Sem espaço no inventário."
	elif (inventory.weight() + equipment.weight() + Items.weight(def)) / max_carry() > Inventory.LOAD_STUCK:
		reason = "Peso demais para carregar isso."
	if reason != "":
		notify(reason)
		cue(&"ui_erro")
		return reason
	var snap: Array = inventory.snapshot()
	var gold_before: int = stats.gold
	var story_before: Dictionary = stats.story.duplicate(true)
	var data: Dictionary = Items.new_gear(def)["data"] if Items.is_gear(def) else {}
	var res: Dictionary = inventory.add(def, 1, data)
	stats.spend_gold(price, "loja")
	if def in Gathering.TOOLS and not def in stats.story.get("ferramentas", []):
		stats.story["ferramentas"] = (stats.story.get("ferramentas", []) as Array) + [def]
	if int(res["added"]) <= 0 or not Session.commit_items(self, res["changed"], PackedInt32Array(), snap, [], true):
		stats.gold = gold_before  # tudo ou nada (economia §3.1)
		stats.story = story_before
		inventory.restore(snap)
		send_inventory()
		return "erro"
	notify("Comprou %s por %d de ouro." % [Items.display_name(def), price])
	cue(&"item_drop")
	send_inventory()
	_publish_state()
	return ""


## O mercador Otávio entrega as ferramentas de coleta que faltam (grátis até haver loja).
func server_give_tools() -> String:
	if not near_villager_kind("mercador"):
		notify("Procure o mercador Otávio na praça.")
		cue(&"ui_erro")
		return "longe"
	var given: Array[String] = []
	for tool: String in Gathering.TOOLS:
		if inventory.count(tool) <= 0 and server_give_item(tool, 1) > 0:
			given.append(Items.display_name(tool).to_lower())
	if given.is_empty():
		notify("Otávio: Você já tem tudo o que eu empresto. Volte com o que a floresta der.")
		return "tem tudo"
	notify("Otávio: Leve %s. Por conta da casa, até eu abrir a loja." % ", ".join(given))
	return ""


## Lê um livro de skill especial (D14): consome o livro e a skill fica no personagem.
func server_read_book(slot: int, skill_id: String) -> String:
	if int(stats.skills.get(skill_id, 0)) > 0:
		notify("Você já conhece %s." % Skills.display_name(skill_id))
		cue(&"ui_erro")
		return "já conhece"
	if Circuits.is_circuit(skill_id):  # encaixar circuito (D24)
		var why: String = ""
		if stats.has_grace():
			why = "Quem nasceu com Graça não precisa de circuitos: a Corrente já corre em você."
		elif Circuits.fitted(stats.skills).size() >= Circuits.slots(stats.level):
			why = "Sem encaixe livre (%d). O segundo abre no nível %d." % [Circuits.slots(stats.level), Circuits.SECOND_SLOT_LEVEL]
		if why != "":
			notify(why)
			cue(&"ui_erro")
			return why
	var snap: Array = inventory.snapshot()
	if Circuits.is_circuit(skill_id):  # guarda grau e Isolado do circuito encaixado (itens §3.10)
		var cdata: Dictionary = inventory.slots[slot].get("data", {})
		var iso: bool = cdata.get("feitios", []).any(func(f: Variant) -> bool: return f is Dictionary and f.get("id", "") == "isolado")
		stats.circuit_quality[skill_id] = {"q": int(cdata.get("q", -1)), "iso": iso}
	stats.skills[skill_id] = 1
	var free: int = stats.skill_bar.find("")
	if free >= 0:
		stats.skill_bar[free] = skill_id
	# livro e skill na mesma transação (o personagem vai junto)
	if not Session.commit_items(self, inventory.remove_at(slot, 1), PackedInt32Array(), snap, [], true):
		stats.skills.erase(skill_id)
		if free >= 0:
			stats.skill_bar[free] = ""
		send_inventory()
		return "erro"
	notify("Você aprendeu %s!" % Skills.display_name(skill_id))
	cue(UiSounds.BOOK_READ)  # livro lido (som §3.9)
	_publish_state()
	send_inventory()
	return ""


## Venda de material ao Otávio (economia §4.2): por lote, cota diária; `confirm_zero` para
## aceitar uma venda que dá 0 de ouro. Ouro e itens na mesma transação. "" ou o motivo.
func server_sell(def: String, qty: int, confirm_zero: bool = false) -> String:
	var reason: String = ""
	if not near_villager_kind("mercador"):
		reason = "Procure o mercador Otávio na praça."
	elif not Economy.sellable(def):
		reason = "Otávio: Isso eu não compro. Só material."
	elif qty <= 0 or inventory.count(def) - Quests.reserved(stats.quests, def) < qty:
		reason = "Você não tem isso para vender (o que é de missão fica)."
	var day: String = Economy.today()
	var lot: Dictionary = {def: qty}
	var deal: Dictionary = Economy.sale(lot, Economy.sold_today(stats.story, day)) if reason == "" else {}
	if reason == "" and int(deal["gold"]) == 0 and not confirm_zero:
		reason = "zero"
		notify("Otávio: Por isso eu pago 0 de ouro. Confirme se quer vender assim mesmo.")
	if reason != "":
		if reason != "zero":
			notify(reason)
		cue(&"ui_erro")
		return reason
	var snap: Array = inventory.snapshot()
	var gold_before: int = stats.gold
	var story_before: Dictionary = stats.story.duplicate(true)
	var changed: PackedInt32Array = inventory.remove(def, qty)
	stats.add_gold(int(deal["gold"]), "venda")
	Telemetry.over_quota(Session.account_name(peer_id), stats.level, int(deal["over"][def]))
	Economy.register_sale(stats.story, day, lot)
	if not Session.commit_items(self, changed, PackedInt32Array(), snap, [], true):
		stats.gold = gold_before  # tudo ou nada (economia §3.1)
		stats.story = story_before
		send_inventory()
		return "erro"
	if int(deal["over"][def]) > 0:
		notify("Otávio: Disso já tenho bastante hoje. (%d acima da cota)" % int(deal["over"][def]))
	notify("Vendeu %d × %s por %d de ouro." % [qty, Items.display_name(def), int(deal["gold"])])
	cue(UiSounds.COIN if int(deal["gold"]) > 0 else &"item_drop")
	send_inventory()
	_publish_state()
	return ""


## Ferreiro da vila ao alcance?
func near_blacksmith() -> bool:
	var v: Villager = World.find(self).nearest_villager(position, WorldLayout.INTERACT_RADIUS)
	return v != null and v.kind == "ferreiro"


## Conserta (D16): container 0 = inventário, 1 = equipamento; slot -1 = tudo que precisa.
## Cobra o ouro e grava itens e ouro na mesma transação. Retorna "" ou o motivo.
func server_repair(container: int, slot: int) -> String:
	if not near_blacksmith():
		notify("Procure o ferreiro da vila para consertar.")
		cue(&"ui_erro")
		return "longe"
	var targets: Array = []  # [container, slot]
	for c: int in [0, 1]:
		var inv: Inventory = inventory if c == 0 else equipment
		for i: int in inv.size():
			if (slot < 0 or (c == container and i == slot)) and Items.repair_cost(inv.slots[i]) > 0:
				targets.append([c, i])
	if targets.is_empty():
		notify("Nada para consertar.")
		return "nada"
	var cost: int = 0
	for t: Array in targets:
		cost += Items.repair_cost((inventory if t[0] == 0 else equipment).slots[t[1]])
	var partial: int = -1  # pontos consertáveis de um item só, com o ouro que houver (economia §5)
	if stats.gold < cost and slot >= 0:
		var one: Dictionary = (inventory if targets[0][0] == 0 else equipment).slots[targets[0][1]]
		var per_point: float = Items.REPAIR_GOLD_PER_POINT * int(Items.gear(one["def"])["tier"])
		partial = floori(stats.gold / per_point + 0.000001)
		cost = ceili(partial * per_point - 0.000001)
	if stats.gold < cost or partial == 0:
		notify("O conserto custa %d de ouro; você tem %d. Faltam %d de ouro." % [cost, stats.gold, maxi(1, cost - stats.gold)])
		cue(&"ui_erro")
		return "sem ouro"
	var inv_snap: Array = inventory.snapshot()
	var eq_snap: Array = equipment.snapshot()
	var inv_changed := PackedInt32Array()
	var eq_changed := PackedInt32Array()
	for t: Array in targets:
		var it: Dictionary = (inventory if t[0] == 0 else equipment).slots[t[1]]
		var full: int = Items.max_durability_of(it)
		it["data"]["dur"] = full if partial < 0 else mini(full, int(it["data"].get("dur", 0)) + partial)
		(inv_changed if t[0] == 0 else eq_changed).append(t[1])
	stats.spend_gold(cost, "conserto")
	if not Session.commit_items(self, inv_changed, eq_changed, inv_snap, eq_snap, true):
		stats.gold += cost
		send_inventory()
		return "erro"
	notify("Ferreiro: Pronto, como novo! (%d de ouro)" % cost if partial < 0 else "Ferreiro: Consertei %d pontos com o que você tinha (%d de ouro)." % [partial, cost])
	cue(&"ui_clique")
	_publish_state()
	send_inventory()
	return ""


## Troca o kit ao evoluir de classe: equipa a arma (e a cabeça) da classe nova; o que
## sai vai para o inventário, ou para o chão se não couber.
func server_give_class_kit() -> void:
	for def: String in Items.CLASS_KIT.get(stats.class_id, []):
		if def.is_empty():
			continue
		var eq: int = int(Items.gear(def)["slot"])
		var old: Variant = equipment.slots[eq]
		var inv_snap: Array = inventory.snapshot()
		var eq_snap: Array = equipment.snapshot()
		var inv_changed := PackedInt32Array()
		if old != null:
			var free: int = inventory.first_empty()
			if free >= 0:
				inventory.slots[free] = old
				inv_changed.append(free)
			else:
				World.find(self).drop_item(old, position)
		equipment.slots[eq] = Items.new_gear(def)
		Session.commit_items(self, inv_changed, PackedInt32Array([eq]), inv_snap, eq_snap)
	refresh_look()
	send_inventory()


## Põe o item no inventário, grava e avisa o dono. Retorna quantos entraram.
func server_give_item(def: String, qty: int, data: Dictionary = {}) -> int:
	var snap: Array = inventory.snapshot()
	var res: Dictionary = inventory.add(def, qty, data)
	if not Session.commit_inventory(self, res["changed"], snap):
		return 0
	if int(res["added"]) < qty:
		notify("Inventário cheio: %s perdido." % Items.display_name(def))
		cue(&"ui_erro")
	if int(res["added"]) > 0:
		cue(&"item_drop")
	send_inventory()
	return res["added"]


func server_move_item(from: int, to: int, qty: int) -> bool:
	var snap: Array = inventory.snapshot()
	var changed: PackedInt32Array = inventory.move(from, to, qty)
	var ok: bool = not changed.is_empty() and Session.commit_inventory(self, changed, snap)
	send_inventory()  # mesmo recusado: o cliente volta a ver o estado real
	return ok


## Pega o item do chão mais próximo ao alcance. Retorna "" ou o motivo da recusa.
## Se só parte couber no inventário, o resto fica no chão.
func server_pick_up() -> String:
	if stats.is_dead():
		return "caído"
	var world: World = World.find(self)
	var g: GroundItem = world.nearest_ground_item(position, GroundItem.PICKUP_RADIUS, peer_id)
	if g == null:
		var any: GroundItem = world.nearest_ground_item(position, GroundItem.PICKUP_RADIUS, 0)
		var reason: String = "Nada para pegar aqui."
		if any:
			reason = "Reservado para quem abateu (por mais alguns segundos)."
		notify(reason)
		cue(&"ui_erro")
		return reason
	if g.def == Items.GOLD:  # moedas viram ouro na hora
		if stats.gold + g.qty > CharacterStats.max_gold():  # teto (economia §5): a moeda fica no chão
			notify("Bolsa cheia de ouro.")
			cue(&"ui_erro")
			return "bolsa cheia"
		world.server_notify_loot_picked(g.position, g.def, g.relic_id, peer_id, g)
		g.taken = true
		g.queue_free()
		stats.add_gold(g.qty, "abate")
		notify("+%d de ouro." % g.qty)
		cue(&"item_drop")
		send_inventory()
		return ""
	var snap: Array = inventory.snapshot()
	var res: Dictionary = inventory.add(g.def, g.qty, g.item.get("data", {}))
	var added: int = res["added"]
	if added <= 0:
		notify("Inventário cheio.")
		cue(&"ui_erro")
		return "cheio"
	if not Session.commit_inventory(self, res["changed"], snap):
		return "erro"
	world.server_notify_loot_picked(g.position, g.def, g.relic_id, peer_id, g)
	if added >= g.qty:
		g.taken = true  # pedidos seguintes no mesmo frame já veem o item como pego
		g.queue_free()
	else:
		g.qty -= added
		g.item["qty"] = g.qty
		g.partial_seq += 1
		notify("Inventário cheio: sobrou %d no chão." % g.qty)
	notify("Pegou %s%s." % [Items.display_name(g.def), " ×%d" % added if added > 1 else ""])
	cue(&"item_drop")
	send_inventory()
	return ""


## Usa o item do slot: poção bebe, equipamento equipa.
func server_use_item(slot: int) -> String:
	if not inventory.is_valid_slot(slot) or inventory.slots[slot] == null:
		return "vazio"
	if Items.is_gear(inventory.slots[slot]["def"]):
		return server_equip(slot)
	if Pets.FOOD.has(inventory.slots[slot]["def"]) or Pets.NUTS.has(inventory.slots[slot]["def"]):
		return server_use_food(slot)
	if inventory.slots[slot]["def"] == Circuits.CRYSTAL:
		return server_use_crystal(slot)
	if not Items.consumable(inventory.slots[slot]["def"]).is_empty():
		return server_use_consumable(slot)
	var taught: String = Skills.taught_by(inventory.slots[slot]["def"])
	if taught != "":
		return server_read_book(slot, taught)
	var kind: int = Items.potion_kind(inventory.slots[slot]["def"])
	if kind < 0:
		notify("Esse item não se usa assim.")
		cue(&"ui_erro")
		return "não usável"
	return server_use_potion(kind, slot)


# --- Consumíveis novos (itens §3.9) ---------------------------------------------

## Servidor: comida em efeito (s restantes, vida/s) e unguento (s restantes, fator).
var _food_left: float = 0.0
var _food_rate: float = 0.0
var _food_combat_s: float = 5.0
var _unguento_left: float = 0.0
var _unguento_mult: float = 1.0
## Último acerto dado ou recebido (relógio de _now), para "fora de combate".
var _last_combat: float = -1000.0


## Unguento, comida e atadura. A atadura só gasta ao terminar o canal.
func server_use_consumable(slot: int) -> String:
	var it: Dictionary = inventory.slots[slot]
	var c: Dictionary = Items.consumable(it["def"])
	var mult: float = Items.grade_mult(it.get("data", {}))
	if stats.is_dead():
		notify("Você está caído.")
		return "caído"
	match String(c["efeito"]):
		"atadura":
			if not _gather.is_empty():
				return "ocupado"
			_gather = {"kind": "atadura", "slot": slot, "def": it["def"], "left": float(c["canal_s"]),
				"total": float(c["canal_s"]), "label": "Atadura", "amount": float(c["cura"]) * mult}
			_publish_state()
			return ""
	var snap: Array = inventory.snapshot()
	if not Session.commit_inventory(self, inventory.remove_at(slot, 1), snap):
		send_inventory()
		return "erro"
	match String(c["efeito"]):
		"unguento":
			_unguento_left = float(c["duracao_s"])
			_unguento_mult = float(c["exposicao_mult"])
			notify("Unguento passado: a Corrente pega menos por %d min." % roundi(_unguento_left / 60.0))
		"comida":
			_food_left = float(c["duracao_s"])
			_food_rate = float(c["vida_s"]) * mult
			_food_combat_s = float(c.get("combate_s", 5.0))
	cue(&"pocao_beber")
	send_inventory()
	_publish_state()
	return ""


func _tick_consumables(delta: float) -> void:
	_unguento_left = maxf(0.0, _unguento_left - delta)
	if _food_left <= 0.0:
		return
	if _now() - _last_combat < _food_combat_s:  # entrou em combate: a comida para
		_food_left = 0.0
		return
	_food_left -= delta
	stats.heal(_food_rate * delta)


## Unguento ativo: devolve a parte da Exposição ganha desde `before` que ele segura.
func _unguento_refund(before: float) -> void:
	var gained: float = stats.exposure - before
	if _unguento_left > 0.0 and gained > 0.0:
		stats._set_exposure(stats.exposure - gained * (1.0 - _unguento_mult))


func _tick_bandage(delta: float) -> void:
	if stats.is_dead() or moving:
		_cancel_gather("Atadura interrompida.")
		return
	_gather["left"] -= delta
	if _gather["left"] > 0.0:
		return
	var g: Dictionary = _gather
	_gather = {}
	var slot: int = int(g["slot"])
	if not inventory.is_valid_slot(slot) or inventory.slots[slot] == null or inventory.slots[slot]["def"] != g["def"]:
		slot = -1
		for i: int in inventory.slots.size():
			if inventory.slots[i] != null and inventory.slots[i]["def"] == g["def"]:
				slot = i
	if slot < 0:
		return
	var snap: Array = inventory.snapshot()
	if not Session.commit_inventory(self, inventory.remove_at(slot, 1), snap):
		send_inventory()
		return
	stats.heal(float(g["amount"]))
	cue(&"pocao_beber")
	send_inventory()
	_publish_state()


## Comida (carne, peixe, planta): alimenta o pet se for da dieta dele; sem pet, serve de isca
## para domar um animal enfraquecido que come aquilo (D17, D25).
func server_use_food(slot: int) -> String:
	var def: String = inventory.slots[slot]["def"]
	var why: String = ""
	var tame: Node3D = null
	if stats.is_dead():
		why = "Você está caído."
	elif not stats.pet.is_empty():
		var sp: String = stats.pet["species"]
		if not Pets.eats(sp, def):
			why = "Seu %s não come %s (é %s)." % [Pets.display_name(stats.pet).to_lower(), Items.display_name(def).to_lower(), Pets.diet_name(sp)]
		elif float(stats.pet["hunger"]) >= Pets.HUNGER_MAX - 1.0:
			why = "Seu %s não está com fome." % Pets.display_name(stats.pet).to_lower()
	else:
		tame = _tame_candidate(def)
		var wait: String = Pets.tame_wait(Pets.species_of(tame), stats.story.get("pet_solto", {}), WorldClock.now()) if tame else ""
		if wait != "":
			why = wait
		elif tame == null:
			why = "Para domar, enfraqueça (vida até %d%%) um animal que coma %s: lobo come carne e peixe, veado come plantas, javali come de tudo." \
				% [roundi(Pets.TAME_HP_RATIO * 100), Items.display_name(def).to_lower()]
	if why != "":
		notify(why)
		cue(&"ui_erro")
		return why
	var snap: Array = inventory.snapshot()
	if not Session.commit_inventory(self, inventory.remove_at(slot, 1), snap):
		send_inventory()
		return "erro"
	send_inventory()
	if tame == null:
		if float(stats.pet["hunger"]) < Pets.BOND_FOOD_BELOW:
			Pets.add_bond(stats.pet, Pets.BOND_FOOD)  # comida com fome < 50 (pets F5)
		stats.pet["hunger"] = minf(Pets.HUNGER_MAX, float(stats.pet["hunger"]) + float(Pets.FOOD.get(def, Pets.NUTS.get(def, 0.0))))
		if pet_node and is_instance_valid(pet_node):
			pet_node.greet()  # comida: saudação
		stats.progressed.emit()
		notify("Seu %s comeu. Fome %d/100." % [Pets.display_name(stats.pet).to_lower(), int(stats.pet["hunger"])])
		cue(&"pocao_beber")
		_publish_state()
		return ""
	if randf() >= Pets.TAME_CHANCE:
		notify("O animal recusou a isca. Tente de novo.")
		cue(&"ui_erro")
		return "falhou"
	var species: String = Pets.species_of(tame)
	tame.server_take_damage(int(tame.get("hp")), null)  # sai do mundo (renasce se for de ninho), sem XP
	stats.pet = Pets.new_pet(species)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	stats.pet["name"] = Pets.pick_name(species, rng)  # nome sugerido; o dono troca no painel (pets §3.1)
	stats.progressed.emit()
	server_spawn_pet()
	notify("Você domou um %s! %s vai segui-lo e lutar ao seu lado." % [String(Pets.DEFS[species]["name"]).to_lower(), Pets.display_name(stats.pet)])
	cue(UiSounds.PET_TAMED)
	send_inventory()  # a carga máxima cresce com o pet
	_publish_state()
	return ""


var _pet_hunger_warned: bool = false


## Avisa uma vez quando o pet fica com fome (bate a metade).
func _check_pet_hunger() -> void:
	if stats.pet.is_empty():
		return
	var hungry: bool = float(stats.pet["hunger"]) < Pets.HUNGRY_BELOW
	if hungry and not _pet_hunger_warned:
		notify("Seu %s está com fome e bate menos. Dê comida da dieta dele (%s) pelo inventário." \
			% [Pets.display_name(stats.pet).to_lower(), Pets.diet_name(stats.pet["species"])])
	_pet_hunger_warned = hungry


# --- Comandos do pet (pets §3.3) ------------------------------------------------------

## Comando ao pet. `entity` é o alvo do Ataca (id de World.entity_id; vazio = o último que o
## dono acertou). "" ou o motivo, avisado ao dono.
func server_pet_command(cmd: String, entity: Dictionary = {}) -> String:
	if pet_node == null or not is_instance_valid(pet_node):
		notify("Você não tem pet.")
		return "sem pet"
	var world: World = World.find(self)
	var target: Node3D = world.entity_from_id(entity) if world and not entity.is_empty() else null
	var why: String = pet_node.command(cmd, target)
	if why == "com medo":
		notify("%s rosna e não sai do lugar: está com medo (vínculo Leal para atacar autômatos)." % Pets.display_name(stats.pet))
		cue(&"ui_erro")
	elif why != "":
		notify(why)
		cue(&"ui_erro")
	else:
		_publish_state()
	return why


@rpc("any_peer", "call_local", "reliable")
func rpc_pet_command(cmd: String, entity: Dictionary) -> void:
	if _from_owner():
		server_pet_command(cmd, entity)


## Sentinela do veado (pets §3.4): bufa e aponta a direção do perigo por 2 s.
func on_pet_alert(dir: Vector2) -> void:
	const NAMES: Array[String] = ["leste", "sudeste", "sul", "sudoeste", "oeste", "noroeste", "norte", "nordeste"]
	var i: int = posmod(roundi(atan2(dir.y, dir.x) / (PI / 4.0)), 8)
	notify("%s bufa: perigo a %s!" % [Pets.display_name(stats.pet), NAMES[i]])
	cue(&"ui_notificacao")


# --- Socorro do pet (pets §3.5) ---------------------------------------------------------

## O pet entrega um item (pets §3.7): ouro vira ouro; o resto entra no inventário se couber
## em espaço e peso. Devolve quanto sobrou.
func pet_deliver(item: Dictionary) -> int:
	var def: String = String(item["def"])
	var qty: int = int(item["qty"])
	if def == Items.GOLD:
		var room: int = maxi(0, CharacterStats.max_gold() - stats.gold)
		stats.add_gold(mini(qty, room), "abate")
		send_inventory()
		return qty - mini(qty, room)
	var fit: int = mini(qty, inventory.room_for(def))
	while fit > 0 and (inventory.weight() + equipment.weight() + Items.weight(def) * fit) / max_carry() > Inventory.LOAD_STUCK:
		fit -= 1
	if fit <= 0:
		notify("%s largou %s aos seus pés: mochila cheia." % [Pets.display_name(stats.pet), Items.display_name(def)])
		return qty
	var snap: Array = inventory.snapshot()
	var res: Dictionary = inventory.add(def, fit, item.get("data", {}))
	if not Session.commit_inventory(self, res["changed"], snap):
		send_inventory()
		return qty
	notify("%s trouxe %s%s." % [Pets.display_name(stats.pet), Items.display_name(def), " ×%d" % int(res["added"]) if int(res["added"]) > 1 else ""])
	cue(&"item_drop")
	send_inventory()
	return qty - int(res["added"])


## O pet desmaiou: avisa (o item na boca cai com a story de loot).
func on_pet_fainted() -> void:
	notify("%s caiu! Socorra com comida da dieta (G perto dele) ou espere ele levantar." % Pets.display_name(stats.pet))
	cue(&"ui_erro")


## Começa o socorro: perto do pet caído, com comida da dieta; segura 1,5 s (andar ou levar
## dano cancela). A comida só sai ao concluir. "" ou o motivo.
func server_rescue_pet() -> String:
	var reason: String = ""
	var food: String = _pet_food()
	if pet_node == null or not is_instance_valid(pet_node) or not pet_node.is_down():
		reason = "Seu pet não está caído."
	elif pet_node.position.distance_to(position) > Pets.RESCUE_RANGE:
		reason = "Chegue mais perto do pet."
	elif not _gather.is_empty():
		reason = "Você já está ocupado."
	elif food == "":
		reason = "Precisa de comida (dieta: %s)." % Pets.diet_name(stats.pet["species"])
	if reason != "":
		notify(reason)
		cue(&"ui_erro")
		return reason
	_gather = {"kind": "socorro", "left": Pets.RESCUE_S, "total": Pets.RESCUE_S, "food": food,
		"label": "Socorrendo %s" % Pets.display_name(stats.pet)}
	_publish_state()
	return ""


func _tick_rescue(delta: float) -> void:
	_gather["left"] -= delta
	if _gather["left"] > 0.0:
		return
	var food: String = _gather["food"]
	_gather = {}
	if pet_node == null or not is_instance_valid(pet_node) or not pet_node.is_down() or inventory.count(food) <= 0:
		_publish_state()
		return
	var snap: Array = inventory.snapshot()
	if not Session.commit_inventory(self, inventory.remove(food, 1), snap):
		send_inventory()
		return
	pet_node.rescue()
	notify("%s levantou." % Pets.display_name(stats.pet))
	cue(&"level_up")
	send_inventory()
	_publish_state()


## Comida da dieta do pet no inventário (a primeira que achar), ou "".
func _pet_food() -> String:
	if stats.pet.is_empty():
		return ""
	for it: Variant in inventory.slots:
		if it != null and Pets.eats(String(stats.pet["species"]), String(it["def"])):
			return String(it["def"])
	return ""


@rpc("any_peer", "call_local", "reliable")
func rpc_rescue_pet() -> void:
	if _from_owner():
		server_rescue_pet()


## Solta o pet (pets §3.9): ele anda para longe, olha para trás e some; o estado é apagado e a
## mesma espécie só se doma de novo em 5 min. O "segurar 1,5 s" é do botão no painel.
func server_release_pet() -> String:
	if stats.pet.is_empty():
		notify("Você não tem pet.")
		return "sem pet"
	var name: String = Pets.display_name(stats.pet)
	stats.story["pet_solto"] = {"species": String(stats.pet["species"]), "at": WorldClock.now()}
	stats.pet = {}
	if pet_node and is_instance_valid(pet_node):
		pet_node.release()
	pet_node = null
	stats.progressed.emit()
	notify("%s foi embora para a mata." % name)
	send_inventory()  # a carga máxima cai
	_publish_state()
	return ""


@rpc("any_peer", "call_local", "reliable")
func rpc_release_pet() -> void:
	if _from_owner():
		server_release_pet()


## Dá nome ao pet (pets §3.1): até 14 caracteres, mesmo filtro do nome. "" ou o motivo.
func server_rename_pet(new_name: String) -> String:
	var reason: String = ""
	if stats.pet.is_empty():
		reason = "Você não tem pet."
	elif not Pets.valid_name(new_name):
		reason = "Nome de %d a %d letras ou números, sem espaço." % [Pets.NAME_MIN, Pets.NAME_MAX]
	if reason != "":
		notify(reason)
		cue(&"ui_erro")
		return reason
	stats.pet["name"] = new_name
	stats.progressed.emit()
	if pet_node and is_instance_valid(pet_node):
		pet_node.pet_name = new_name
	_publish_state()
	return ""


@rpc("any_peer", "call_local", "reliable")
func rpc_rename_pet(new_name: String) -> void:
	if _from_owner():
		server_rename_pet(new_name)


## Animal domável enfraquecido ao alcance que come `bait`, ou null.
func _tame_candidate(bait: String) -> Node3D:
	for t: Node in get_tree().get_nodes_in_group("targets"):
		var n: Node3D = t as Node3D
		if n == null or n.is_dead() or not Pets.eats(Pets.species_of(n), bait):
			continue
		var max_hp: float = float(Wolf.MAX_HP) if n is Wolf else float(n.call("max_hp"))
		if n.position.distance_to(position) <= Pets.TAME_RANGE and float(n.get("hp")) <= max_hp * Pets.TAME_HP_RATIO:
			return n
	return null


## Põe o pet do personagem em campo (servidor). Nada se não tem pet ou se já está.
func server_spawn_pet() -> void:
	if stats == null or stats.pet.is_empty() or (pet_node and is_instance_valid(pet_node)):
		return
	var world: World = World.find(self)
	if world == null:
		return
	pet_node = PetScene.instantiate()
	pet_node.name = "Pet%d" % peer_id
	pet_node.species = stats.pet["species"]
	pet_node.owner_peer = peer_id
	pet_node.level = int(stats.pet["level"])
	pet_node.pet_name = Pets.display_name(stats.pet)
	pet_node.master = self
	pet_node.position = position + Vector3(0.6, 0, 0.6)
	world.monsters.add_child(pet_node, true)
	pet_node.greet()  # o dono entrou no jogo (pets §3.2)


func _exit_tree() -> void:
	if pet_node and is_instance_valid(pet_node):
		pet_node.queue_free()
	if live_steps:  # escoltado some, bicho atraído é solto (o passo volta ao início ao entrar)
		live_steps.clear()


## Quebra um cristal de Corrente e absorve a carga (só sem Graça).
func server_use_crystal(slot: int) -> String:
	var why: String = ""
	if stats.has_grace():
		why = "Quem nasceu com Graça não absorve cristais."
	elif stats.charge >= stats.max_charge():
		why = "Carga já está cheia."
	if why != "":
		notify(why)
		cue(&"ui_erro")
		return why
	var snap: Array = inventory.snapshot()
	if not Session.commit_inventory(self, inventory.remove_at(slot, 1), snap):
		send_inventory()
		return "erro"
	var charge_before: float = stats.charge
	var got: float = stats.add_charge(Circuits.CRYSTAL_CHARGE)
	stats.progressed.emit()
	notify("+%d de Carga." % roundi(got))
	cue(&"cristal_absorver")  # vidro trincando e zumbido que entra no corpo (som §3.6)
	_cue_charge(charge_before)
	_publish_state()
	send_inventory()
	return ""


## Larga a pilha do slot no chão, aos pés do jogador (livre para qualquer um pegar).
func server_discard_item(slot: int) -> bool:
	if not inventory.is_valid_slot(slot) or inventory.slots[slot] == null:
		return false
	var instance: Dictionary = inventory.slots[slot].duplicate(true)
	var snap: Array = inventory.snapshot()
	var ok: bool = Session.commit_inventory(self, inventory.remove_at(slot), snap)
	if ok:
		World.find(self).drop_item(instance, position)
		notify("%s largado no chão." % Items.display_name(instance["def"]))
	send_inventory()
	return ok


## Manda ao dono o que ele carrega (só ele vê o próprio inventário).
func send_inventory() -> void:
	if not multiplayer.is_server() or inventory == null:
		return
	var w: float = snappedf(inventory.weight(), 0.01)
	var wmax: float = max_carry()
	w = snappedf(w + equipment.weight(), 0.01)
	if peer_id == multiplayer.get_unique_id():
		rpc_inventory(inventory.to_view(), equipment.to_view(), w, wmax, stats.gold)
	elif multiplayer.get_peers().has(peer_id):
		rpc_inventory.rpc_id(peer_id, inventory.to_view(), equipment.to_view(), w, wmax, stats.gold)


func server_grant_xp(amount: int) -> void:
	var before: int = stats.level
	stats.add_xp(amount)
	if stats.level == before:
		notify("+%d XP" % amount)
	_publish_state()


func _on_leveled_up(new_level: int) -> void:
	notify("Nível %d!" % new_level)
	if new_level == 15:
		Telemetry.balance_at_15(Session.account_name(peer_id), stats.gold)
	send_inventory()  # a carga máxima cresce com o nível
	if new_level == Progression.EVOLUTION_LEVEL and GameClasses.is_start_class(stats.class_id):
		notify("Você pode escolher uma classe. Fale com o Mestre de Classes na praça.")


func server_use_potion(kind: int, slot: int = -1) -> String:
	if not Items.POTIONS.has(kind):
		return "Item desconhecido."
	var def: String = Items.potion_def(kind)
	var reason: String = stats.potion_block_reason(kind)
	if reason == "" and inventory.count(def) <= 0:
		reason = "Sem %s." % Items.potion_name(kind).to_lower()
	if slot < 0 or not inventory.is_valid_slot(slot) or inventory.slots[slot] == null or inventory.slots[slot]["def"] != def:
		slot = -1
		for i: int in inventory.slots.size():
			if inventory.slots[i] != null and inventory.slots[i]["def"] == def:
				slot = i
				break
	var mult: float = Items.grade_mult(inventory.slots[slot].get("data", {})) if slot >= 0 else 1.0
	if reason == "":
		var snap: Array = inventory.snapshot()
		if not Session.commit_inventory(self, inventory.remove_at(slot, 1), snap):
			reason = "Não foi possível usar o item."
	if reason != "":
		notify(reason)
		cue(&"pocao_vazia")
		_publish_state()
		return reason
	stats.drink_potion(kind, mult)
	cue(&"pocao_beber")
	send_inventory()
	_publish_state()
	return ""


# --- Desfecho do Cinzento (historia-e-progressao §3.5) --------------------------------

## Marcas do rito: as pedras de vigília durante o rito; antes, a Pedra para quem tem o amuleto
## e ainda não tem desfecho.
func _rite_marks() -> Array:
	var world: World = World.find(self)
	if world == null or world.area_events == null:
		return []
	var r: Rite = world.area_events.rite_of(peer_id)
	if r != null:
		return r.marks()
	if inventory.count("amuleto_seiva") > 0 and Story.ending(stats.story).is_empty():
		var at: Vector3 = Rite.pedra_point()
		return [{"p": [at.x, at.z], "t": "usar_em", "g": true, "n": "Pedra do Uivo"}]
	return []


## Entrega o Coração de Cinza ao Mestre (`coracao_mestre`) ou à bruxa (`coracao_raizes`).
## Devolve "" ou o motivo.
func server_hand_heart(flag: String) -> String:
	if inventory.count("coracao_cinza") <= 0:
		return "sem coração"
	if not Story.ending(stats.story).is_empty():
		return "já tem desfecho"
	var snap: Array = inventory.snapshot()
	if not Session.commit_inventory(self, inventory.remove("coracao_cinza", 1), snap):
		send_inventory()
		return "erro"
	server_close_arc(flag)
	return ""


## Fecha o arco com o desfecho `flag` (qualquer rota): flag, título, reputação, itens, fala e o
## último sonho. Um Coração guardado sem escolha vira "Coração apagado" (historia §5).
func server_close_arc(flag: String) -> bool:
	var d: Dictionary = Story.resolve_ending(stats.story, flag)
	if d.is_empty():
		return false
	var hearts: int = inventory.count("coracao_cinza")
	if hearts > 0:
		var snap: Array = inventory.snapshot()
		if Session.commit_inventory(self, inventory.remove("coracao_cinza", hearts), snap):
			server_give_item("coracao_apagado", hearts)
	for pair: Array in d.get("itens", []):
		server_give_item(String(pair[0]), int(pair[1]))
	notify(String(d.get("fala", "")))
	notify("Título: %s" % String(d.get("titulo", "")))
	if d.has("sonho"):
		if peer_id == multiplayer.get_unique_id():
			dreamed.emit(String(d["sonho"]), float(Dreams.data().get("duracao_s", 4.0)))
		elif multiplayer.get_peers().has(peer_id):
			rpc_dream.rpc_id(peer_id, String(d["sonho"]), float(Dreams.data().get("duracao_s", 4.0)))
	stats.progressed.emit()
	cue(&"level_up")
	send_inventory()
	_publish_state()
	return true


## G no Mestre de Classes: entrega o Coração, senão a fala de evolução (historia §3.7).
## Devolve "coracao", "siga", "volte" ou "evoluir" (o cliente abre a janela).
func server_master_talk() -> String:
	if position.distance_to(WorldLayout.mestre_position()) > WorldLayout.INTERACT_RADIUS + 0.5:
		return "longe"
	if inventory.count("coracao_cinza") > 0 and Story.ending(stats.story).is_empty():
		server_hand_heart("coracao_mestre")
		return "coracao"
	if not GameClasses.is_start_class(stats.class_id):
		notify("Mestre: Siga firme no caminho do %s." % GameClasses.display_name(stats.class_id))
		return "siga"
	if stats.level < Progression.EVOLUTION_LEVEL:
		notify("Mestre: Volte quando chegar ao nível %d. Os lobos da Floresta das Bruxas, a leste, são um bom começo." % Progression.EVOLUTION_LEVEL)
		return "volte"
	notify(master_line())
	_send_master_dialog()
	return "evoluir"


## Fala do Mestre no rito do 15 (historia §3.7): por desfecho e nascimento.
func master_line() -> String:
	var lines: Dictionary = Catalog.load_json("res://data/historia/mestre.json").get("rito", {})
	var ending: String = Story.ending(stats.story)
	var by_birth: Dictionary = lines.get(ending if ending != "" else "nenhum", lines.get("nenhum", {}))
	return String(by_birth.get("com_graca" if stats.has_grace() else "sem_graca", ""))


signal master_dialog_opened(from_class: int)


func _send_master_dialog() -> void:
	if peer_id == multiplayer.get_unique_id():
		master_dialog_opened.emit(stats.class_id)
	elif multiplayer.get_peers().has(peer_id):
		rpc_master_dialog.rpc_id(peer_id, stats.class_id)


@rpc("authority", "call_local", "reliable")
func rpc_master_dialog(from_class: int) -> void:
	master_dialog_opened.emit(from_class)


@rpc("any_peer", "call_local", "reliable")
func rpc_master_talk() -> void:
	if _from_owner():
		server_master_talk()


func server_evolve(target_class: int) -> String:
	if position.distance_to(WorldLayout.mestre_position()) > WorldLayout.INTERACT_RADIUS + 0.5:
		notify("Chegue mais perto do Mestre de Classes.")
		cue(&"ui_erro")
		return "longe"
	var reason: String = stats.evolve(target_class)
	if reason != "":
		notify(reason)
		cue(&"ui_erro")
	else:
		notify("Você agora é %s!" % GameClasses.display_name(target_class))
		if Story.add_flag(stats.story, "evoluiu") and not Quests.available(stats.quests, "guarda", stats.level, stats.story, stats.has_grace()).is_empty():
			notify(String(Catalog.load_json("res://data/historia/mestre.json").get("ponte", "")))  # missão-ponte (historia §3.7)
		stats.progressed.emit()
		if ClassSignature.HINTS.has(target_class):
			notify(ClassSignature.HINTS[target_class])  # aviso de uma linha da assinatura (§3.5)
		server_give_class_kit()
	_publish_state()
	return reason


## Dano depois da defesa: cada ponto de defesa tira meio ponto, mínimo 1.
static func mitigate(amount: float, def_points: int) -> float:
	return maxf(1.0, amount - def_points * DEFENSE_FACTOR)


## Guarda: espada e escudo, parado e sem atacar há GUARD_TIME s, golpe vindo da frente.
func _guarding(from: Vector3) -> bool:
	if _look.get("arma", "") != "espada_escudo" or _still_time < Combat.GUARD_TIME:
		return false
	var to := Vector3(from.x - position.x, 0, from.z - position.z)
	return to.length() > 0.01 and _facing_vec.dot(to.normalized()) > 0.0


## RTT do dono em ms (0 no próprio servidor).
func rtt_ms() -> float:
	if rtt_override_ms >= 0.0:
		return rtt_override_ms
	var peer: MultiplayerPeer = multiplayer.multiplayer_peer
	if peer is ENetMultiplayerPeer and peer_id != multiplayer.get_unique_id():
		var p: ENetPacketPeer = (peer as ENetMultiplayerPeer).get_peer(peer_id)
		if p:
			return p.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)
	return 0.0


## Mordida no fim do preparo de um bicho (ADR-0004 decisão 6): testa o alcance com a
## posição do histórico no tick E e segura o dano por w = min(150 ms, RTT/2 + 1 tick),
## para um Rolamento que o cliente mandou antes de E ainda chegar. Devolve se pegou.
func server_incoming_bite(mob: Node3D, damage: float, attack_range: float) -> bool:
	if stats.is_dead():
		return false
	if pet_node and is_instance_valid(pet_node) and pet_node.takes_bite_from(mob, attack_range):
		pet_node.server_take_damage(damage, mob)  # o bicho que o pet mordeu morde o pet (pets §3.5)
		return true
	var e: int = actions.tick
	# O bicho chama isto no próprio tick E: a posição em E é a de agora (o histórico só
	# serve para ticks passados).
	var pos: Vector3 = position
	if not MobAttack.in_reach(Vector2(pos.x - mob.position.x, pos.z - mob.position.z).length(), attack_range):
		return false
	dodge.add_pending({"mob": mob, "damage": damage}, e, e + DodgeHistory.wait_ticks(rtt_ms()))
	return true


func _resolve_bite(hit: Dictionary) -> void:
	var mob: Node3D = hit["mob"]
	if not is_instance_valid(mob) or stats.is_dead():
		return
	if dodge.invuln_at(int(hit["e"])):  # Rolamento cobriu o fim do preparo: anula
		CombatResolver.emit(mob, self, 0, HitEvent.Kind.INIMIGO, &"leve", false, 1.0, 1.0, {},
			CombatResolver.material_of(mob), HitEvent.FLAG_ESQUIVOU)
		return
	CombatResolver.mob_hits_player(mob, self, float(hit["damage"]), true)


## Escudo arcano quebrou: empurra quem está em volta (§3.7).
func _shield_break() -> void:
	var d: Dictionary = Skills.DEFS["escudo_arcano"]
	for t: Node in get_tree().get_nodes_in_group("targets"):
		if t is Player or t.is_dead():
			continue
		var to: Vector3 = (t as Node3D).position - position
		if Vector2(to.x, to.z).length() <= float(d.get("break_radius", 2.0)):
			CombatResolver.push(t, to, float(d.get("break_push", 1.5)))
	_show_fx(&"escudo", position, float(d.get("break_radius", 2.0)))


## Aplica dano de inimigo (depois de defesa e escudo). Devolve o dano tirado da vida
## (0 se invulnerável ou já caído). Chamado por CombatResolver, que gera o HitEvent.
func server_take_damage(amount: float, checked_at_e: bool = false, from: Variant = null) -> int:
	if stats.is_dead() or (_invuln_left > 0.0 and not checked_at_e):
		return 0
	if from is Vector3 and _guarding(from):
		amount *= Combat.GUARD_FACTOR  # Guarda (classes §3.4)
	_last_combat = _now()
	_cancel_gather({"atadura": "Atadura interrompida pelo ataque.", "craft": "Produção interrompida pelo ataque.", "socorro": "Socorro interrompido pelo ataque.", "montar": "Montagem interrompida pelo ataque."}.get(String(_gather.get("kind", "")), "Coleta interrompida pelo ataque."))
	var hp_before: int = stats.hp
	var shielded: bool = status.has(StatusEffects.Kind.ESCUDO)
	stats.take_damage(status.absorb(mitigate(amount, defense())))
	if shielded and not status.has(StatusEffects.Kind.ESCUDO):
		_shield_break()
	var applied: int = hp_before - stats.hp
	if applied > 0 and stats.burned:
		cue(&"queima_zumbido")  # Queimado: zumbido de ouvido ao levar dano (som §3.6)
	wear(Items.Slot.CABECA, 1)
	wear(Items.Slot.CORPO, 1)
	if stats.is_dead():
		actions.abort()  # morrer no preparo cancela sem pagar (§5)
		dodge.clear_pending()
		_sync_action()
		motion.stop()
		_respawn_left = RESPAWN_TIME
		_died_at = _now()
		for eq: int in Items.Slot.values():  # D16: morrer desgasta o equipamento
			var it: Variant = equipment.slots[eq]
			if it != null:
				var death_wear: float = Items.DEATH_WEAR  # Couraça de quem voltou: 5% (itens §3.7)
				if Items.relic_def(String(it["data"].get("reliquia", ""))).get("traco", "") == "morte_desgaste":
					death_wear = float(Items.relic_def(String(it["data"]["reliquia"]))["valor"])
				wear(eq, ceili(Items.max_durability_of(it) * death_wear))
		var before_death: float = stats.exposure
		stats.on_death()
		_unguento_refund(before_death)
		var exposed: float = stats.exposure - before_death
		if exposed > 0.0:
			notify("Você caiu! Voltando à vila... (equipamento desgastado, Exposição %d)" % ceili(stats.exposure))
			if stats.burned:
				notify("A Queima tomou seu corpo. Procure a curandeira da vila.")
		else:
			notify("Você caiu! Voltando à vila... (equipamento desgastado)")
	_publish_state()
	return applied


# --- Visual (cliente) ---------------------------------------------------------

## Ação da animação: atacar, andar ou parado. "parado" (pose em contraposto da arte de
## 128 px) só quando a sheet tem as 8 direções dela; senão fica no quadro 0 de andar.
static func anim_action(frames: SpriteFrames, is_moving: bool, is_attacking: bool) -> String:
	if is_attacking:
		return "atacar"
	if not is_moving and DirAnim.has_eight_directions(frames, "parado"):
		return "parado"
	return "andar"

## Ordem declarativa de empilhamento (trás -> frente) dos slots modulares por direção Dir8
## (padrão Flare RPG `hero_layers.txt` + `HANDOFF_SPRITES_MODULARES.md` §5.3).
const VAGANTE_LAYER_ORDER_BY_DIR: Dictionary = {
	Dir8.S: ["calcas", "sapatos", "arma", "torso", "cabeca", "bracos", "fx"],
	Dir8.SL: ["calcas", "sapatos", "arma", "torso", "cabeca", "bracos", "fx"],
	Dir8.SO: ["calcas", "sapatos", "arma", "torso", "cabeca", "bracos", "fx"],
	Dir8.L: ["calcas", "sapatos", "torso", "cabeca", "arma", "bracos", "fx"],
	Dir8.O: ["calcas", "sapatos", "torso", "cabeca", "arma", "bracos", "fx"],
	Dir8.N: ["arma", "bracos", "calcas", "sapatos", "torso", "cabeca", "fx"],
	Dir8.NL: ["arma", "bracos", "calcas", "sapatos", "torso", "cabeca", "fx"],
	Dir8.NO: ["arma", "bracos", "calcas", "sapatos", "torso", "cabeca", "fx"],
}


## Ação da animação dos Vagantes Síntese 5 (10 animações: idle_1/2/3, caminhada, corrida,
## ataque, interacao_npc, interacao_coleta, defesa, esquiva). Quando a sheet trouxer tags
## direcionais (`<acao>_<dir>` ou `andar_<dir>`), prioriza a direção `dir`.
static func vagante_anim_action(
	frames: SpriteFrames,
	is_moving: bool,
	is_running: bool,
	oneshot: StringName = &"",
	idle_variant: StringName = &"idle_1",
	dir: int = Dir8.S,
) -> StringName:
	var suffix: String = "_" + Dir8.name_of(dir)
	var base: StringName = idle_variant
	if oneshot != &"" and (frames.has_animation(StringName(str(oneshot) + suffix)) or frames.has_animation(oneshot)):
		base = oneshot
	elif is_moving:
		if is_running and (frames.has_animation(StringName("corrida" + suffix)) or frames.has_animation(&"corrida")):
			base = &"corrida"
		elif frames.has_animation(StringName("andar" + suffix)):
			return StringName("andar" + suffix)
		elif frames.has_animation(StringName("caminhada" + suffix)) or frames.has_animation(&"caminhada"):
			base = &"caminhada"
	var dir_tag := StringName(str(base) + suffix)
	if frames.has_animation(dir_tag):
		return dir_tag
	# Em direções diferentes de SL (3/4 frente-dir), mantém `idle_1_<dir>` ao invés de girar para `idle_2`/`idle_3` frontal
	if not is_moving and oneshot == &"" and dir != Dir8.SL:
		var idle_dir := StringName("idle_1" + suffix)
		if frames.has_animation(idle_dir):
			return idle_dir
	if frames.has_animation(base):
		return base
	return &"idle_1"


## Mapa `{slot -> png_path}` das camadas modulares 88×128 (291 quadros · 8 direções) de um Vagante.
static func vagante_modular_slot_paths(
	id: int,
	sex: String = "m",
	weapon: String = "",
	armor: Dictionary = {},
) -> Dictionary:
	var is_grace: bool = (id == GameClasses.Id.VAGANTE_GRACA)
	var def_set: String = "academia" if is_grace else "trincheira"
	var cab_set: String = str(armor.get("cabeca", def_set))
	var tor_set: String = str(armor.get("torso", def_set))
	var bra_set: String = str(armor.get("bracos", def_set))
	var cal_set: String = str(armor.get("calcas", def_set))
	var sap_set: String = str(armor.get("sapatos", def_set))
	var eff_wpn: String = weapon
	if eff_wpn == "cajado_carvalho":
		eff_wpn = "cajado"
	var base: String = VAGANTE_MOD_DIR + "%s/" % sex
	var wpn_path: String = ""
	if eff_wpn == "porrete":
		wpn_path = base + ("arma_porrete_alto.png" if bra_set == "academia" else "arma_porrete.png")
	elif eff_wpn == "cajado":
		wpn_path = base + ("arma_cajado.png" if bra_set == "academia" else "arma_cajado_baixo.png")
	var fx_path: String = ""
	if eff_wpn != "":
		var grace_fx: bool = (eff_wpn == "cajado") or (eff_wpn != "porrete" and is_grace)
		fx_path = base + ("fx_com_graca.png" if grace_fx else "fx_sem_graca.png")
	return {
		"calcas": base + "calcas_%s.png" % cal_set,
		"sapatos": base + "sapatos_%s.png" % sap_set,
		"arma": wpn_path,
		"torso": base + "torso_%s.png" % tor_set,
		"cabeca": base + "cabeca_%s.png" % cab_set,
		"bracos": base + "bracos_%s.png" % bra_set,
		"fx": fx_path,
	}


## Camadas modulares 88×128 (291 quadros · 8 direções) para Vagantes com armadura substituível por slot
## (Cabeça, Torso, Braços, Calças, Sapatos e Arma) em ambos os sexos (`m` / `f`), respeitando
## a ordem de profundidade por direção `dir` (Dir8).
static func vagante_modular_layers(
	id: int,
	sex: String = "m",
	weapon: String = "",
	armor: Dictionary = {},
	dir: int = Dir8.S,
) -> Array:
	var is_grace: bool = (id == GameClasses.Id.VAGANTE_GRACA)
	var def_set: String = "academia" if is_grace else "trincheira"
	var cab_set: String = str(armor.get("cabeca", def_set))
	var tor_set: String = str(armor.get("torso", def_set))
	var bra_set: String = str(armor.get("bracos", def_set))
	var cal_set: String = str(armor.get("calcas", def_set))
	var sap_set: String = str(armor.get("sapatos", def_set))
	var default_wpn: String = "cajado" if is_grace else "porrete"
	var eff_wpn: String = weapon
	if eff_wpn == "cajado_carvalho":
		eff_wpn = "cajado"
	# Kit inicial padrão completo → usa a sheet composta direta de 1 textura (zero custo de composição)
	var is_default_armor: bool = (
		cab_set == def_set and tor_set == def_set and bra_set == def_set
		and cal_set == def_set and sap_set == def_set
	)
	if is_default_armor and eff_wpn == default_wpn and dir == Dir8.S:
		var cls_name: String = "vagante_graca" if is_grace else "vagante"
		return [LAYER_DIR + "corpo/%s_%s.png" % [cls_name, sex]]
	var slot_paths: Dictionary = vagante_modular_slot_paths(id, sex, weapon, armor)
	var order: Array = VAGANTE_LAYER_ORDER_BY_DIR.get(dir, VAGANTE_LAYER_ORDER_BY_DIR[Dir8.S])
	var out: Array = []
	for slot_name: String in order:
		var p: String = str(slot_paths.get(slot_name, ""))
		if p != "":
			out.append(p)
	return out


## Camadas do visual: para Vagantes usa a arte Síntese 5 (88×128, 10 animações, armadura modular);
## para as demais classes mantém o empilhamento legado (corpo, arma, cabeça).
static func layers_for(id: int, sex: String = "m", weapon: String = "", head: String = "", hair: String = DEFAULT_HAIR, armor: Dictionary = {}) -> Array:
	if id == GameClasses.Id.VAGANTE or id == GameClasses.Id.VAGANTE_GRACA:
		return vagante_modular_layers(id, sex, weapon, armor)
	var cls: String = BODY_FALLBACK.get(id, String(GameClasses.Id.keys()[id]).to_lower())
	var out: Array = [LAYER_DIR + "corpo/%s_%s.png" % [cls, sex]]
	if weapon != "":
		out.append(LAYER_DIR + "arma/%s_%s.png" % [weapon, sex])
	out.append(LAYER_DIR + "cabeca/%s_%s.png" % [head if head != "" else hair, sex])
	return out


var _sprite_look: String = ""
## Cliente: aparência mostrada só localmente enquanto a janela de criação está aberta.
var preview_look: Dictionary = {}


## Recompõe as camadas quando a classe, o sexo ou o equipamento visível muda.
func _apply_class_sprite() -> void:
	var app: Dictionary = preview_look if not preview_look.is_empty() else Appearance.sanitize(state.get("aparencia", {}))
	var sex: String = app["sexo"]
	var weapon: String = str(state.get("arma", ""))
	var head: String = str(state.get("cabeca", ""))
	var armor: Dictionary = state.get("armadura_visual", {}) if state.get("armadura_visual", {}) is Dictionary else {}
	var look: String = "%d_%s_%s_%s_%s" % [class_id(), weapon, head, str(armor), Appearance.key(app)]
	if look == _sprite_look:
		return
	_sprite_look = look
	var paths: Array = layers_for(class_id(), sex, weapon, head, app["cabelo"], armor)
	paths = paths.filter(func(p: String) -> bool: return p == paths[0] or SpriteSheet.exists(p))
	if not SpriteSheet.exists(paths[0]):
		paths[0] = SHEET
	var is_vagante: bool = class_id() == GameClasses.Id.VAGANTE or class_id() == GameClasses.Id.VAGANTE_GRACA
	# Vagantes Síntese 5 já usam a paleta definitiva; recolor legado só nas demais classes
	if is_vagante and paths.size() > 1:
		var slot_paths: Dictionary = vagante_modular_slot_paths(class_id(), sex, weapon, armor)
		SpriteSheet.apply_directional_layers(_sprite, slot_paths, VAGANTE_LAYER_ORDER_BY_DIR, VAGANTE_LAYER_ORDER_BY_DIR[Dir8.SL])
	else:
		var recolor: Dictionary = {} if is_vagante else Appearance.recolor_map(app)
		var recolor_key: String = "" if is_vagante else Appearance.key(app)
		SpriteSheet.apply_layers(_sprite, paths, recolor, recolor_key)


func _build_visuals() -> void:
	_sprite = SpriteSheet.make_animated(SHEET)
	add_child(_sprite)
	_apply_class_sprite()
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position = Vector3(0, SpriteSheet.world_height(SHEET) + 0.15, 0)
	_label.pixel_size = 0.007
	_label.font_size = 28
	_label.outline_size = 8
	_label.no_depth_test = true
	_label.modulate = Color(1, 0.95, 0.8) if is_local() else Color(0.85, 0.9, 1)
	add_child(_label)
	add_child(SpriteSheet.make_shadow(0.75))
	anim = SpriteMotion.new()
	anim.profile = MotionProfile.for_kind("jogador")
	_sprite.add_child(anim)
	_anim_last_pos = position


## Cliente: estados do jogador local (a máscara vem no estado privado): ícones sobre a
## cabeça e contorno da cor do buff (habilidades §3.5).
func _update_status_view() -> void:
	if not state.has("status"):
		return
	var mask: int = int(state["status"])
	if _status_view == null:
		_status_view = StatusView.new()
		add_child(_status_view)
	_status_view.show_mask(mask & ~_buff_bits(), SpriteSheet.world_height(SHEET) * 0.9)
	var mat: ShaderMaterial = _sprite.material_override as ShaderMaterial
	if mat:
		mat.set_shader_parameter(&"buff_outline", StatusView.buff_color(mask))


static func _buff_bits() -> int:
	var m: int = 0
	for k: int in StatusView.BUFFS:
		m |= int(StatusEffects.BIT[k])
	return m


var _status_view: StatusView


## Dispara uma animação pontual (ataque, esquiva, defesa, interacao_coleta, interacao_npc)
## quando a sheet atual possui essa tag.
func _play_oneshot_anim(anim_name: StringName, min_duration: float = 0.0) -> void:
	if _sprite == null or _sprite.sprite_frames == null:
		return
	var frames: SpriteFrames = _sprite.sprite_frames
	var dir_tag := StringName(str(anim_name) + "_" + Dir8.name_of(facing))
	var play_tag: StringName = dir_tag if frames.has_animation(dir_tag) else anim_name
	if not frames.has_animation(play_tag):
		return
	var total: float = 0.0
	var spd: float = maxf(frames.get_animation_speed(play_tag), 0.001)
	for i: int in frames.get_frame_count(play_tag):
		total += frames.get_frame_duration(play_tag, i) / spd
	_oneshot_anim = anim_name
	_oneshot_left = maxf(total, min_duration)
	_sprite.play(play_tag)
	_sprite.frame = 0


func play_pickup_anim() -> void:
	_play_oneshot_anim(&"interacao_coleta")


func play_npc_talk_anim() -> void:
	_play_oneshot_anim(&"interacao_npc", 1.1)


func play_defense_anim() -> void:
	_play_oneshot_anim(&"defesa")


func play_dodge_anim() -> void:
	_play_oneshot_anim(&"esquiva")


func _update_visuals() -> void:
	_apply_class_sprite()
	var fx: Array = state.get("fx", [])
	if not fx.is_empty() and int(fx[0]) != _shown_fx:
		if _shown_fx >= 0:  # não repete o último efeito ao entrar no jogo
			SkillFx.spawn(get_parent(), fx[1], Vector3(fx[2], fx[3], fx[4]), fx[5], float(fx[6]) if fx.size() > 6 else 0.0)
		_shown_fx = int(fx[0])
	elif fx.is_empty() and _shown_fx < 0:
		_shown_fx = 0
	var dt: float = get_physics_process_delta_time()
	_attack_anim_left = maxf(0.0, _attack_anim_left - dt)
	if _visual_combo_left > 0.0:
		_visual_combo_left = maxf(0.0, _visual_combo_left - dt)
		if _visual_combo_left <= 0.0:
			_visual_combo = 0
	if _oneshot_left > 0.0:
		_oneshot_left -= dt
		if _oneshot_left <= 0.0:
			_oneshot_anim = &""
	var frames: SpriteFrames = _sprite.sprite_frames
	if frames != null and frames.has_animation(&"idle_1"):
		# Arte definitiva dos Vagantes (Síntese 5 · 10 animações com ciclo de 3 idles)
		if moving or _oneshot_anim != &"":
			_idle_var_idx = 0
			_idle_var_timer = VAGANTE_IDLE_SWITCH_SEC
		else:
			_idle_var_timer -= dt
			if _idle_var_timer <= 0.0:
				_idle_var_idx = (_idle_var_idx + 1) % VAGANTE_IDLE_CYCLE.size()
				_idle_var_timer = VAGANTE_IDLE_SWITCH_SEC if VAGANTE_IDLE_CYCLE[_idle_var_idx] == &"idle_1" else 1.4
		var v_ref: float = float(GameClasses.get_def(class_id())["speed"])
		var is_running: bool = moving and _anim_speed > v_ref * 1.15
		var active_one: StringName = &"ataque" if _attack_anim_left > 0.0 else _oneshot_anim
		var target_anim: StringName = vagante_anim_action(frames, moving, is_running, active_one, VAGANTE_IDLE_CYCLE[_idle_var_idx], facing)
		var has_dir_suffix: bool = str(target_anim).ends_with("_" + Dir8.name_of(facing))
		if _sprite.animation != target_anim:
			if has_dir_suffix:
				DirAnim.switch(_sprite, target_anim)  # virar em 8 direções mantém o quadro do passo
			else:
				_sprite.play(target_anim)
		elif not _sprite.is_playing():
			_sprite.play(target_anim)
		_sprite.flip_h = false if has_dir_suffix else Dir8.faces_left(facing)
	else:
		var attacking: bool = _attack_anim_left > 0.0
		var pick: Array = DirAnim.resolve(frames, anim_action(frames, moving, attacking), facing, LEGACY_ANIMS)
		var anim_name: StringName = pick[0]
		DirAnim.switch(_sprite, anim_name)  # virar mantém o quadro do passo
		_sprite.flip_h = pick[1]
		if moving or attacking:
			if not _sprite.is_playing():
				_sprite.play(anim_name)
		else:
			_sprite.pause()
			_sprite.frame = 0
	_update_anim_motion()
	_sprite.visible = not is_dead() or (anim != null and anim.dying())
	_update_status_view()
	_label.text = "J%d · %s Nv %d" % [peer_id, GameClasses.display_name(class_id()), int(state.get("level", 1))]
	var hp: int = int(state.get("hp", 0))
	_update_action_view()
	_update_sounds()


## Ritmo do passo pela velocidade real (speed_scale) e morte/renascer no motor.
func _update_anim_motion() -> void:
	if anim == null:
		return
	var dt: float = maxf(get_physics_process_delta_time(), 0.0001)
	var measured: float = Vector2(position.x - _anim_last_pos.x, position.z - _anim_last_pos.z).length() / dt
	_anim_last_pos = position
	_anim_speed += (measured - _anim_speed) * (1.0 - exp(-12.0 * dt))
	var v_ref: float = float(GameClasses.get_def(class_id())["speed"])
	anim.walk_factor = _anim_speed / v_ref if moving else 1.0
	var dead: bool = is_dead()
	if dead and not _was_dead:
		anim.die()
	elif not dead and _was_dead:
		anim.reset_alive()
	_was_dead = dead


# --- Som (cliente) ------------------------------------------------------------

func _update_sounds() -> void:
	if moving and not is_dead():
		_step_left -= get_physics_process_delta_time()
		if _step_left <= 0.0:
			var v_base: float = float(GameClasses.get_def(class_id())["speed"])
			var load: float = carry.x / carry.y if is_local() and carry.y > 0.0 else 0.0
			_step_left = Footsteps.interval(v_base, _anim_speed if _anim_speed > 0.05 else v_base, load)
			var opts: Dictionary = {} if is_local() else {"priority": Footsteps.OTHERS_PRIORITY, "others": true, "source": self}
			var db: float = 0.0 if is_local() else Footsteps.OTHERS_DB
			Sfx.play(Footsteps.sound_at(position), position, db, opts)
			_steps += 1
			if _steps % Footsteps.ARMOR_EVERY == 0:  # placas e fivelas (ou tecido, com Graça) a cada 2 passos
				Sfx.play(Footsteps.armor_sound(GameClasses.has_grace(class_id())), position, db, opts)
	else:
		_step_left = STEP_INTERVAL * 0.5
	if state.is_empty():
		return
	var before: Dictionary = _last_sound_state
	_last_sound_state = state.duplicate(true)
	if before.is_empty():
		return
	var hp: int = int(state.get("hp", 0))
	var hp_before: int = int(before.get("hp", 0))
	if hp < hp_before:
		Sfx.play(&"morte_jogador" if hp <= 0 else &"dano_jogador", position, 0.0,
			{"priority": 0 if is_local() else 3, "others": not is_local(), "source": self})
		if hp <= 0 and is_local():
			Musica.stinger("derrota")  # som §3.2
	if not is_local():
		return
	# Daqui para baixo, só o próprio jogador ouve (progressão e inventário).
	if hp > 0 and hp_before <= 0:
		Sfx.play(&"retorno_vila")
	if int(state.get("class_id", 0)) != int(before.get("class_id", 0)):
		Sfx.play(&"classe_escolhida")
		Musica.stinger("evolucao")  # som §3.2
	elif int(state.get("level", 1)) > int(before.get("level", 1)):
		Sfx.play(&"level_up")
	elif int(state.get("xp", 0)) > int(before.get("xp", 0)):
		Sfx.play(&"xp_ganho")
	# Sons de poção e item vêm do servidor (cue), junto com a mudança no inventário.


## Cliente: reage ao campo `action` (início, cancelamento) e à predição do dono.
func _update_action_view() -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	var res: Dictionary = _view.on_action(action)
	match res.get("event", "none"):
		"start":
			if not res["predicted"]:  # previsto pelo dono: já está tocando, não reinicia
				_begin_action_fx(int(res["code"]), res["aim"], float(res["fire_in"]), int(res["flags"]))
		"cancel":
			_cut_attack_anim()
	if _view.prediction_failed(now):
		_cut_attack_anim()
	if not _pending_fx.is_empty():
		_pending_fx[0] -= get_physics_process_delta_time()
		if _pending_fx[0] <= 0.0:
			var p: Array = _pending_fx
			_pending_fx = []
			_play_attack_fx(int(p[1]), p[2], false, int(p[3]) if p.size() > 3 else 0)


## Dono (cliente): começa a animação da ação na hora e devolve o client_seq para o RPC.
## Nunca prevê dano, número, som de acerto, posição (ADR-0004 decisão 5).
func predict_action(code: int, aim: Vector2) -> int:
	var rtt: float = 0.2
	var peer: MultiplayerPeer = multiplayer.multiplayer_peer
	if peer is ENetMultiplayerPeer and not multiplayer.is_server():
		var server: ENetPacketPeer = (peer as ENetMultiplayerPeer).get_peer(1)
		if server:
			rtt = server.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) / 1000.0
	var cs: int = _view.predict(Time.get_ticks_msec() / 1000.0, rtt)
	if anim and Skills.id_of(code) == "rolamento":
		anim.end_hitstop()  # Rolamento local encerra o próprio hit-stop na hora
	var windup: float = 0.0
	var flags: int = 0
	if code == Skills.CODE_BASIC:
		var melee: bool = Combat.pattern(str(state.get("arma", "")))["kind"] == Combat.Kind.ARCO
		var next_elo: int = (3 if (_visual_combo == 2 and _visual_combo_left > 0.0) else 1) if melee else 0
		windup = float(Combat.basic_action(next_elo, GameClasses.has_grace(class_id()))["windup"])
		if next_elo >= 3:
			flags |= ActionRunner.FLAG_CLOSER
		if GameClasses.has_grace(class_id()) and windup > 0.0:
			flags |= ActionRunner.FLAG_GRACE
	elif Skills.id_of(code) != "":
		var sid: String = Skills.id_of(code)
		windup = float(Skills.action(sid)["windup"])
		if Circuits.is_circuit(sid):
			flags |= ActionRunner.FLAG_CIRCUIT
		elif GameClasses.has_grace(class_id()) and windup > 0.0:
			flags |= ActionRunner.FLAG_GRACE
	_begin_action_fx(code, aim, windup, flags)
	return cs


## Começa a apresentação de uma ação: brilho no preparo (Graça/circuito, §3.4) e o golpe
## no fim do preparo.
func _begin_action_fx(code: int, aim: Vector2, fire_in: float, flags: int) -> void:
	if aim.length_squared() > 0.0001:
		facing = Dir8.from_world(Vector3(aim.x, 0.0, aim.y))
	if fire_in > 0.0 and code == Skills.CODE_BASIC and not GameClasses.has_grace(class_id()):
		var fam: String = WEAPON_SOUND_FAMILY.get(str(state.get("arma", "")), "")
		if fam != "" and Sfx.has_sound(StringName("antecipa_" + fam)):  # 1º quadro da antecipação
			_antecipa = Sfx.play(StringName("antecipa_" + fam), position, 0.0,
				{"priority": 1 if is_local() else 3, "others": not is_local(), "source": self})
	var skill_id: String = Skills.id_of(code)
	if skill_id in ["rolamento", "recuo", "teleporte"]:
		play_dodge_anim()
	elif skill_id != "" and String(Skills.DEFS.get(skill_id, {}).get("buff", "")) in ["defesa", "escudo"]:
		play_defense_anim()
	if fire_in > 0.0 and skill_id != "" and Skills.action(skill_id)["telegraph"] == "ground" and World.visuals_enabled():
		# marcador no chão do início do preparo até o golpe (habilidades §3.4)
		var dir := Vector3(aim.x, 0, aim.y)
		if dir.length() < 0.01:
			for t: Node3D in get_tree().get_nodes_in_group("targets"):
				if not t.is_dead() and t.position.distance_to(position) < 3.0:
					dir = t.position - position
					break
		dir.y = 0
		var reach: float = float(Combat.pattern(str(state.get("arma", "")))["range"])
		var center: Vector3 = position + (dir.normalized() * reach * 0.5 if dir.length() > 0.01 else Vector3.ZERO)
		SkillFx.spawn(get_parent(), skill_id, center, reach * 0.5, fire_in)
	if fire_in > 0.0 and flags & (ActionRunner.FLAG_GRACE | ActionRunner.FLAG_CIRCUIT) and _sprite:
		var glow: Color = Color(1.6, 1.5, 1.0) if flags & ActionRunner.FLAG_GRACE else Color(1.0, 1.3, 1.8)
		var tw: Tween = create_tween()
		_sprite.modulate = glow
		tw.tween_property(_sprite, "modulate", Color.WHITE, fire_in)
	if fire_in <= 0.0:
		_play_attack_fx(code, aim, true, flags)
	else:
		if anim:
			anim.windup(fire_in, Vector3(aim.x, 0, aim.y))  # segura o preparo até o golpe
		_pending_fx = [fire_in, code, aim, flags]


func _cut_attack_anim() -> void:
	_pending_fx = []
	if _antecipa and is_instance_valid(_antecipa) and _antecipa.has_method("stop"):
		_antecipa.call("stop")  # cancelado: corta a antecipação
	_antecipa = null
	_attack_anim_left = 0.0
	_oneshot_anim = &""
	_oneshot_left = 0.0
	if anim:
		anim.cancel()
	if _sprite:
		_sprite.modulate = Color.WHITE


## Golpe ou skill visível: animação de sprite, arco/efeito 3D, pulso no motor, som e projétil.
## O som do acerto vem só do acerto confirmado (CombatFeed → World._present_hit).
func _play_attack_fx(code: int = Skills.CODE_BASIC, aim2: Vector2 = Vector2.ZERO, quick: bool = false, flags: int = 0) -> void:
	var skill: String = Skills.id_of(code)
	var effect: String = String(Skills.DEFS[skill]["effect"]) if skill != "" else "basico"
	if effect not in ["basico", "golpe", "investida", "projetil", "area", "recuo"]:
		_play_non_attack_skill_fx(skill, effect)
		return
	var aim := Vector3(aim2.x, 0, aim2.y)
	if aim.length() < 0.01:  # mira assistida sem direção: o alvo vivo mais perto deste lado
		var best: float = INF
		for t: Node3D in get_tree().get_nodes_in_group("targets"):
			var d: float = t.position.distance_to(position)
			if not t.is_dead() and d < best and d > 0.01:
				best = d
				aim = t.position - position
		aim.y = 0
	if aim.length_squared() > 0.0001:
		aim = aim.normalized()
		facing = Dir8.from_world(aim)
	if _sprite and _sprite.sprite_frames:
		var attack_anim := StringName("atacar_%s" % Dir8.name_of(facing))
		if _sprite.sprite_frames.has_animation(attack_anim):
			var frames: SpriteFrames = _sprite.sprite_frames
			_attack_anim_left = frames.get_frame_count(attack_anim) / maxf(frames.get_animation_speed(attack_anim), 0.001)
			_sprite.play(attack_anim)
			_sprite.frame = 0
		elif _sprite.sprite_frames.has_animation(&"ataque"):
			_play_oneshot_anim(&"ataque")
			_attack_anim_left = _oneshot_left
	if anim:  # sem preparo de regra: antecipação ≤ 40 ms; depois do preparo: golpe direto
		if quick:
			anim.quick_strike(aim)
		else:
			anim.strike(aim)
	var weapon_type: String = str(state.get("arma", ""))
	var is_closer: bool = bool(flags & ActionRunner.FLAG_CLOSER)
	var is_circuit: bool = bool(flags & ActionRunner.FLAG_CIRCUIT) or (skill != "" and Circuits.is_circuit(skill))
	var is_grace: bool = bool(flags & ActionRunner.FLAG_GRACE) or GameClasses.has_grace(class_id())
	var elo_now: int = 1
	if effect == "basico":
		if is_closer:
			elo_now = 3
			_visual_combo = 0
		else:
			_visual_combo = (_visual_combo % 2) + 1
			elo_now = _visual_combo
		_visual_combo_left = Combat.CHAIN_WINDOW_S
	if World.visuals_enabled() and get_parent() != null:
		var override_col: Color = SkillFx.COLORS.get(skill, Color(0, 0, 0, 0)) if skill != "" else Color(0, 0, 0, 0)
		if effect != "area":
			AttackFx.spawn_swing(get_parent(), position, aim, weapon_type, elo_now,
				is_closer or skill in ["golpe_firme", "golpe_esmagador"], is_circuit, is_grace, override_col)
		if skill in ["golpe_firme", "golpe_esmagador", "circuito_lamina"]:
			var reach_s: float = float(Combat.pattern(weapon_type)["range"])
			SkillFx.spawn(get_parent(), skill, position + aim * (reach_s * 0.55), maxf(0.8, reach_s * 0.6))
		elif skill in ["investida", "recuo"]:
			SkillFx.spawn(get_parent(), skill, position, 0.85)
	var fam: String = WEAPON_SOUND_FAMILY.get(weapon_type, "")
	var swing: StringName = StringName("ataque_" + fam) if fam != "" and Sfx.has_sound(StringName("ataque_" + fam)) \
		else ATTACK_SOUNDS.get(class_id(), &"golpe_espada")
	Sfx.play(swing, position, 0.0, {"priority": 1 if is_local() else 3, "others": not is_local(), "source": self})
	_antecipa = null
	var pat: Dictionary = Combat.pattern(weapon_type)
	var speed: float = 0.0
	var reach: float = 0.0
	if effect == "projetil":
		speed = float(Skills.DEFS[skill]["speed"])
		reach = float(Skills.DEFS[skill]["range"])
	elif (effect == "basico" or effect == "recuo") and pat["kind"] == Combat.Kind.PROJETIL:
		speed = float(pat["speed"])
		reach = float(pat["range"]) + (2.0 if effect == "recuo" else 0.0)
	if speed > 0.0 and World.visuals_enabled() and get_parent() != null:
		var from: Vector3 = position + Vector3(0, 0.6, 0)
		var end: Vector3 = position + aim * reach
		var first: Node3D = Combat.first_on_segment(get_tree().get_nodes_in_group("targets"), position, end)
		var to: Vector3 = (first.position if first else end) + Vector3(0, 0.4, 0)
		Projectile.spawn(get_parent(), from, to, class_id(), speed, skill)


## Animação de personagem e VFX local para skills sem golpe direto (esquiva, fôlego, buffs,
## curas, invocações, pacto, armadilha, teleporte).
func _play_non_attack_skill_fx(skill: String, effect: String) -> void:
	match effect:
		"esquiva", "teleporte":
			play_dodge_anim()
		"buff":
			var b: String = String(Skills.DEFS.get(skill, {}).get("buff", ""))
			if b in ["defesa", "escudo"]:
				play_defense_anim()
			elif anim:
				anim.cast_pulse()
		_:
			if anim:
				anim.cast_pulse()
			if _sprite and _sprite.sprite_frames and _sprite.sprite_frames.has_animation(&"interacao_coleta"):
				_play_oneshot_anim(&"interacao_coleta", 0.35)
	if World.visuals_enabled() and get_parent() != null and skill in ["rolamento", "folego", "circuito_vaso", "armadilha"]:
		SkillFx.spawn(get_parent(), skill, position, 0.9)
