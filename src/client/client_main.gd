extends Node3D
## Raiz do cliente: rede, câmera, input e HUD.
##
## Sem argumentos, abre um servidor local (listen server) e joga sozinho.
## Com --connect=ip entra num servidor dedicado. --smoke-test encerra o processo
## com código 0 assim que o próprio personagem e os lobos chegam pela rede.

const INPUT_RESEND: float = 0.2
const SMOKE_TIMEOUT: float = 15.0

@onready var camera: Camera3D = $Camera3D

var hud: Hud
var inventory_window: InventoryWindow
var repair_window: RepairWindow
var shop_window: ShopWindow
var npc_dialog: NpcDialog
var board_window: BoardWindow
var craft_window: CraftWindow
var pet_wheel: PetWheel
var pet_panel: PetPanel
var trade_window: TradeWindow
var chest_window: ChestWindow
var build_window: BuildWindow
## Estrutura escolhida no menu de construção ("" = sem prévia) e a prévia no chão.
var _build_kind: String = ""
var _build_ghost: Node3D
var _build_ok: bool = false
var journal_window: JournalWindow
var world_map_window: WorldMapWindow
var speech_log: SpeechLog
var options_window: OptionsWindow
var _had_pet: bool = true
## Alvo sob o cursor quando a roda do pet abriu (id de entidade).
var _wheel_target: Dictionary = {}
var _last_canal: bool = false
var _last_trava: Array = []
var quest_marks: QuestMarks
var creation_window: CreationWindow
var skill_book: SkillBook
var skill_bar_view: SkillBarView
var _creation_offered: bool = false
var world: World
var _last_dir: Vector2 = Vector2.ZERO
var _resend_left: float = 0.0
var _window_focused: bool = true
var _bound_player: Player
var atmosphere: Atmosphere
var _smoke_left: float = SMOKE_TIMEOUT
var _smoke_phase: int = 0
var _smoke_item: Array = []
var _shot_left: float = 3.0


func _ready() -> void:
	print("[client] Infinity Adventure iniciado")
	Controls.ensure_actions()
	Iso.setup_camera(camera)
	atmosphere = Atmosphere.setup(self, camera, $WorldEnvironment, $Sun)
	Nameplates.setup(self, camera)
	hud = Hud.new()
	add_child(hud)
	hud.potion_requested.connect(_use_potion)
	inventory_window = InventoryWindow.new()
	hud.add_child(inventory_window)
	inventory_window.move_requested.connect(func(from: int, to: int, qty: int) -> void:
		if _bound_player:
			_bound_player.rpc_move_item.rpc_id(1, from, to, qty))
	inventory_window.use_requested.connect(func(slot: int) -> void:
		if _bound_player:
			_bound_player.rpc_use_item.rpc_id(1, slot))
	inventory_window.discard_requested.connect(func(slot: int) -> void:
		if _bound_player:
			_bound_player.rpc_discard_item.rpc_id(1, slot))
	creation_window = CreationWindow.new()
	hud.add_child(creation_window)
	creation_window.preview_changed.connect(func(look: Dictionary) -> void:
		if _bound_player:
			_bound_player.preview_look = look)
	creation_window.confirmed.connect(func(look: Dictionary, grace: bool) -> void:
		if _bound_player:
			_bound_player.rpc_customize.rpc_id(1, look, grace)
			_bound_player.preview_look = {})
	creation_window.cancelled.connect(func() -> void:
		if _bound_player:
			_bound_player.preview_look = {})
	skill_book = SkillBook.new()
	hud.add_child(skill_book)
	skill_book.rank_up_requested.connect(func(id: String) -> void:
		if _bound_player:
			_bound_player.rpc_skill_up.rpc_id(1, id))
	skill_book.variant_requested.connect(func(id: String, v: String) -> void:
		if _bound_player:
			_bound_player.rpc_choose_variant.rpc_id(1, id, v))
	skill_book.bind_requested.connect(func(slot: int, id: String) -> void:
		if _bound_player and slot >= 0:
			_bound_player.rpc_bind_skill.rpc_id(1, slot, id))
	skill_book.respec_requested.connect(func() -> void:
		if _bound_player:
			_bound_player.rpc_respec.rpc_id(1))
	skill_bar_view = SkillBarView.new(hud.skill_slots)
	repair_window = RepairWindow.new()
	hud.add_child(repair_window)
	shop_window = ShopWindow.new()
	hud.add_child(shop_window)
	npc_dialog = NpcDialog.new()
	hud.add_child(npc_dialog)
	board_window = BoardWindow.new()
	hud.add_child(board_window)
	pet_panel = PetPanel.new()  # painel do pet (pets §3.8, §3.9)
	hud.add_child(pet_panel)
	build_window = BuildWindow.new()  # menu de construção do acampamento (construcoes §3.6)
	hud.add_child(build_window)
	build_window.kind_chosen.connect(func(kind: String) -> void: _build_kind = kind)
	chest_window = ChestWindow.new()  # baú de acampamento (construcoes §3.6)
	hud.add_child(chest_window)
	chest_window.action_requested.connect(func(action: String, slot: int) -> void:
		if _bound_player:
			_bound_player.rpc_chest.rpc_id(1, action, slot))
	trade_window = TradeWindow.new()  # troca entre jogadores (economia §3.8)
	hud.add_child(trade_window)
	trade_window.action_requested.connect(func(action: String, items: Array, gold: int) -> void:
		if _bound_player:
			_bound_player.rpc_trade.rpc_id(1, action, 0, items, gold))
	journal_window = JournalWindow.new()  # diário do arco (historia §3.3)
	hud.add_child(journal_window)
	world_map_window = WorldMapWindow.new()  # mapa completo da região (M)
	hud.add_child(world_map_window)
	speech_log = SpeechLog.new()  # registro de falas (ux V31)
	hud.add_child(speech_log)
	options_window = OptionsWindow.new()  # opções e acessibilidade (ux §3.4)
	hud.add_child(options_window)
	options_window.prefs_changed.connect(_apply_ui_scale)
	UiPrefs.ensure_loaded()
	_apply_ui_scale()
	pet_panel.rename_requested.connect(func(n: String) -> void:
		if _bound_player:
			_bound_player.rpc_rename_pet.rpc_id(1, n))
	pet_panel.release_requested.connect(func() -> void:
		if _bound_player:
			_bound_player.rpc_release_pet.rpc_id(1))
	pet_wheel = PetWheel.new()  # roda de comandos do pet (pets §3.3)
	hud.add_child(pet_wheel)
	pet_wheel.command_chosen.connect(func(cmd: String) -> void:
		if _bound_player:
			_bound_player.rpc_pet_command.rpc_id(1, cmd, _wheel_target if cmd == "ataca" else {}))
	craft_window = CraftWindow.new()  # janela de ofício (oficios §3.3)
	hud.add_child(craft_window)
	craft_window.craft_requested.connect(func(id: String, n: int, core: Array) -> void:
		if _bound_player:
			_bound_player.rpc_station.rpc_id(1, "fazer", id, n, core))
	craft_window.dismantle_requested.connect(func(slot: int, confirm: bool) -> void:
		if _bound_player:
			_bound_player.rpc_station.rpc_id(1, "desmontar", str(slot), 1 if confirm else 0, []))
	board_window.action_requested.connect(func(action: String, id: String) -> void:
		if _bound_player:
			_bound_player.rpc_board.rpc_id(1, action, id))
	npc_dialog.option_chosen.connect(_on_npc_option)
	shop_window.buy_requested.connect(func(def: String) -> void:
		if _bound_player:
			_bound_player.rpc_buy.rpc_id(1, def))
	shop_window.sell_requested.connect(func(def: String, qty: int, confirm_zero: bool) -> void:
		if _bound_player:
			_bound_player.rpc_sell.rpc_id(1, def, qty, confirm_zero))
	repair_window.repair_requested.connect(func(container: int, slot: int) -> void:
		if _bound_player:
			_bound_player.rpc_repair.rpc_id(1, container, slot))
	inventory_window.equip_requested.connect(func(slot: int) -> void:
		if _bound_player:
			_bound_player.rpc_equip.rpc_id(1, slot))
	inventory_window.unequip_requested.connect(func(eq: int, to: int) -> void:
		if _bound_player:
			_bound_player.rpc_unequip.rpc_id(1, eq, to))
	hud.evolve_requested.connect(func(class_id: int) -> void:
		if _bound_player:
			_bound_player.rpc_evolve.rpc_id(1, class_id))
	UiKit.apply_theme(hud)
	var address: String = Network.requested_address()
	var main: Node = get_parent()
	if address.is_empty():
		if Network.start_server(Network.requested_port()) != OK:
			hud.show_message("Não foi possível abrir o servidor local.")
			return
		world = main.add_world(true)
		hud.show_message("Pedravale, periferia do Império. WASD move, Espaço ataca, G interage, M mapa, L diário, Q/E/R/F skills (K livro), 1/2/3 poções, I inventário.")
	else:
		Network.connection_failed.connect(func() -> void:
			hud.show_message("Falha ao conectar em %s." % address)
			if Network.has_flag("--smoke-test"):
				get_tree().quit(1))
		Network.connected_to_server.connect(func() -> void:
			print("[client] conectado como peer %d" % multiplayer.get_unique_id()))
		if Network.connect_to_server(address, Network.requested_port()) != OK:
			hud.show_message("Endereço inválido: %s" % address)
			return
		world = main.add_world(false)
		hud.show_message("Conectando a %s..." % address)


func _process(delta: float) -> void:
	if atmosphere:
		hud.set_day_phase(atmosphere.day_phase())
	var player: Player = world.get_player(multiplayer.get_unique_id()) if world else null
	if player != _bound_player:
		_bind(player)
	if Network.has_flag("--smoke-test"):
		_smoke_check(delta)
	_screenshot_check(delta)
	if player == null:
		return
	hud.update_state(player.state)
	if world_map_window:
		world_map_window.update_quests(player.state)
	_update_build_ghost(player)
	_update_music(player, delta)
	if player.state.has("max_hp"):  # vida baixa no som (som §3.8)
		Sfx.update_low_health(float(player.state.get("hp", 0)) / maxf(1.0, float(player.state["max_hp"])), delta)
	var has_pet: bool = player.state.has("pet_painel")
	if has_pet and not _had_pet:  # acabou de domar: caixa de nome com o sugerido (pets §3.1)
		pet_panel.show_pet(player.state["pet_painel"], true)
	elif pet_panel.visible:
		pet_panel.show_pet(player.state.get("pet_painel", {}))
	_had_pet = has_pet or player.state.is_empty()
	_update_quest_marks(player)
	_update_villager_badges(player)
	hud.set_weather(Weather.hud_line(player.position))
	skill_bar_view.update(player.state, Input.is_key_pressed(KEY_SHIFT))
	skill_book.update(player.state, player.position.distance_to(WorldLayout.mestre_position()) <= WorldLayout.INTERACT_RADIUS)
	# Personagem ainda sem aparência escolhida: abre a criação uma vez.
	if not player.state.is_empty() and not player.state.get("criado", true) and not _creation_offered \
			and not Network.has_flag("--smoke-test"):
		_creation_offered = true
		creation_window.open(player.state.get("aparencia", {}), false, player.gold)
	if inventory_window.visible:
		inventory_window.set_stats(int(player.state.get("attack", 0)), int(player.state.get("defense", 0)))
	camera.position = camera.position.lerp(player.position + Iso.camera_offset(), minf(1.0, delta * 8.0))
	Sfx.set_listener(player.position, camera.global_transform.basis)
	var zone: int = WorldLayout.zone(floori(player.position.x), floori(player.position.z))
	_update_ambience(player, zone, delta)  # cama, eventos soltos e guerra (som §3.3)
	_update_weather_sound(player, zone, delta)  # camada, aviso e legibilidade do clima (som §3.11)
	var near_mestre: bool = player.position.distance_to(WorldLayout.mestre_position()) <= WorldLayout.INTERACT_RADIUS
	var villager: Villager = _near_villager(player) if not near_mestre else null
	if repair_window.visible:  # afastou do ferreiro: fecha
		var smith: Villager = world.nearest_villager(player.position, WorldLayout.INTERACT_RADIUS + 1.0)
		if smith == null or smith.kind != "ferreiro":
			repair_window.visible = false
	if board_window.visible and not player.near_board():  # afastou do quadro: fecha
		board_window.visible = false
	if craft_window.visible and Recipes.station_near(player.position) == "":  # afastou da estação: fecha
		craft_window.visible = false
	var canal: bool = not (player.state.get("canal", []) as Array).is_empty()
	if craft_window.visible and _last_canal and not canal:  # unidade pronta: vista nova
		player.rpc_station.rpc_id(1, "ver", "", 0, [])
	_last_canal = canal
	var trava: Array = player.state.get("trava", [])
	if trava != _last_trava and not trava.is_empty():  # trava do 50 (oficios §3.1)
		hud.show_message(String(trava[0]))
	_last_trava = trava
	if shop_window.visible:  # afastou do Otávio: fecha
		var seller: Villager = world.nearest_villager(player.position, WorldLayout.INTERACT_RADIUS + 1.0)
		if seller == null or seller.kind != "mercador":
			shop_window.visible = false
		else:
			shop_window.update(player.inventory_view, player.gold, player.state.get("loja", {}))
	var hint: String = ""
	var ground: GroundItem = world.nearest_ground_item(player.position, GroundItem.PICKUP_RADIUS, multiplayer.get_unique_id())
	var mark: Dictionary = _mark_near(player)
	if _kneeler_near(player):
		mark = {"n": "Decidir: Vá embora. / Não."}
	if _pet_down_near(player):
		hint = "G — socorrer o pet (comida da dieta)"
	elif ground:  # pegar tem prioridade sobre conversar
		hint = "G — pegar %s" % Items.display_name(ground.def)
	elif not mark.is_empty():
		hint = "G — %s" % String(mark["n"]).to_lower()
	elif near_mestre:
		hint = "G — falar com o Mestre de Classes"
	elif player.near_board():
		hint = "G — quadro de avisos"
	elif villager == null and Recipes.station_near(player.position) != "":
		hint = "G — %s" % String(Recipes.stations_cfg()["estacoes"][Recipes.station_near(player.position)]["nome"])
	elif villager and villager.kind in player.state.get("missao_npc", []):
		hint = "G — missão com %s" % villager.display_name()
	elif villager and villager.kind == "ferreiro":
		hint = "G — consertar com %s" % villager.display_name()
	elif villager and villager.kind == "barbeira":
		hint = "G — mudar o visual com %s" % villager.display_name()
	elif villager and villager.kind == "mercador":
		hint = "G — pedir ferramentas a %s" % villager.display_name()
	elif villager:
		hint = "G — falar com %s" % villager.display_name()
	else:
		hint = _gather_hint(player)
		var partner: Player = _trade_partner(player) if hint == "" and not trade_window.visible else null
		if partner:
			hint = "Y — pedir troca a J%d" % partner.peer_id
	if not (player.state.get("canal", []) as Array).is_empty():
		hint = _gather_hint(player)  # coletando ou pescando: a barra e a fisgada vêm antes de tudo
	if _build_kind == "":  # com a prévia de construção, a dica é dela
		hud.set_hint(hint if not hud.dialog.visible else "")
	if not near_mestre and hud.dialog.visible:
		hud.close_dialog()


## Marcas de missão no chão, só deste jogador (o servidor manda em state["marcas"]).
func _update_quest_marks(player: Player) -> void:
	if quest_marks == null or not is_instance_valid(quest_marks):
		var w: World = World.find(player)
		if w == null:
			return
		quest_marks = QuestMarks.new()
		quest_marks.name = "QuestMarks"
		w.add_child(quest_marks)
	quest_marks.show_marks(player.state.get("marcas", []))


## Sinalização visual (! / ?) sobre a cabeça de cada aldeão visível.
func _update_villager_badges(player: Player) -> void:
	if world == null:
		return
	var badges: Dictionary = player.state.get("missao_badges", {})
	for v: Node in world.villagers.get_children():
		if v is Villager:
			(v as Villager).set_quest_badge(String(badges.get((v as Villager).kind, "")))


## O pet deste jogador está caído ao alcance do socorro?
func _pet_down_near(player: Player) -> bool:
	for pet: Node in get_tree().get_nodes_in_group("pets"):
		if pet is Pet and (pet as Pet).owner_peer == player.peer_id and (pet as Pet).is_down() \
				and (pet as Pet).position.distance_to(player.position) <= Pets.RESCUE_RANGE:
			return true
	return false


## Rendido de um povo ao alcance do G, ou null.
func _kneeler_near(player: Player) -> Node3D:
	for f: Node in get_tree().get_nodes_in_group("folk"):
		if bool(f.get("kneeling")) and (f as Node3D).position.distance_to(player.position) <= 2.5:
			return f
	return null


## Marca que pede G ao alcance (pista ou alvo de "usar_em"), ou {}.
func _mark_near(player: Player) -> Dictionary:
	var here := Vector2(player.position.x, player.position.z)
	for m: Dictionary in player.state.get("marcas", []):
		if bool(m.get("g", false)) and Vector2(float(m["p"][0]), float(m["p"][1])).distance_to(here) <= WorldLayout.INTERACT_RADIUS + 0.5:
			return m
	return {}


## Coleta em andamento ("Coletando: Madeira 40%") ou o ponto ao alcance ("G — pescar").
var _bite_seen: bool = false


func _gather_hint(player: Player) -> String:
	var canal: Array = player.state.get("canal", [])
	var bite: bool = bool(player.state.get("fisgada", false))
	if bite and not _bite_seen:  # a boia afundou: som uma vez (oficios §3.2 item 4)
		Sfx.play(&"ui_notificacao")
	_bite_seen = bite
	if bite:
		return "A boia afundou! G — fisgar"
	if not canal.is_empty():
		return "%s %d%%" % [canal[0], roundi(float(canal[1]) * 100)]
	var tile: Vector2i = Gathering.find_target(player.position)
	if tile.x < 0:
		return ""
	var src: Dictionary = Gathering.source_at(tile)
	if src["craft"] == Crafts.PESCA:
		return "G — pescar %s" % Items.display_name(Gathering.item_at(tile)).to_lower()
	return "G — coletar %s (%s)" % [Items.display_name(Gathering.item_at(tile)).to_lower(), src["name"]]


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_window_focused = false
		_clear_movement_input()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		_window_focused = true
		_clear_movement_input()


func _clear_movement_input() -> void:
	_last_dir = Vector2.ZERO
	_resend_left = 0.0
	if _bound_player != null:
		_bound_player.rpc_input.rpc_id(1, Vector2.ZERO)


func _physics_process(delta: float) -> void:
	if _bound_player == null:
		return
	var dir: Vector2 = Controls.move_vector() if (_window_focused and not hud.dialog.visible) else Vector2.ZERO
	_resend_left -= delta
	if dir != _last_dir or (_resend_left <= 0.0 and dir != Vector2.ZERO):
		_last_dir = dir
		_resend_left = INPUT_RESEND
		_bound_player.rpc_input.rpc_id(1, dir)


func _unhandled_input(event: InputEvent) -> void:
	if _bound_player == null or event.is_echo():
		return
	if hud.dialog.visible:
		if event.is_action_pressed(&"ui_cancel"):
			hud.close_dialog()
		return
	if options_window.visible and event.is_action_pressed(&"ui_cancel"):
		options_window.close_window()
		return
	if speech_log.visible and event.is_action_pressed(&"ui_cancel"):
		speech_log.close_window()
		return
	if repair_window.visible and event.is_action_pressed(&"ui_cancel"):
		repair_window.close_window()
		return
	if shop_window.visible and event.is_action_pressed(&"ui_cancel"):
		shop_window.close_window()
		return
	if npc_dialog.visible and event.is_action_pressed(&"ui_cancel"):
		npc_dialog.close_dialog()
		return
	if board_window.visible and event.is_action_pressed(&"ui_cancel"):
		board_window.close_window()
		return
	if craft_window.visible and event.is_action_pressed(&"ui_cancel"):
		craft_window.close_window()
		return
	if pet_panel.visible and event.is_action_pressed(&"ui_cancel"):
		pet_panel.close_window()
		return
	if (build_window.visible or _build_kind != "") and event.is_action_pressed(&"ui_cancel"):
		build_window.close_window()
		_build_kind = ""
		return
	if _build_kind != "" and event.is_action_pressed(&"interact"):
		if _build_ok:
			var o: Vector2i = BuildWindow.origin_ahead(_bound_player.position, _bound_player.facing)
			_bound_player.rpc_build.rpc_id(1, "montar", _build_kind, o.x, o.y)
			_build_kind = ""
		else:
			Sfx.play(&"ui_erro")
		return
	if chest_window.visible and event.is_action_pressed(&"ui_cancel"):
		chest_window.close_window()
		return
	if trade_window.visible and event.is_action_pressed(&"ui_cancel"):
		_bound_player.rpc_trade.rpc_id(1, "cancelar", 0, [], 0)
		return
	if journal_window.visible and event.is_action_pressed(&"ui_cancel"):
		journal_window.close_window()
		return
	if world_map_window.visible and event.is_action_pressed(&"ui_cancel"):
		world_map_window.close_window()
		return
	if pet_wheel.visible and event.is_action_pressed(&"ui_cancel"):
		pet_wheel.visible = false
		return
	if skill_book.visible and event.is_action_pressed(&"ui_cancel"):
		skill_book.toggle()
		return
	if inventory_window.visible and event.is_action_pressed(&"ui_cancel"):
		inventory_window.toggle()
		return
	if event.is_action_pressed(&"ui_cancel"):
		options_window.open_window()
		return
	if event.is_action_pressed(&"attack"):
		# Clique: mira na direção do cursor (D7). Tecla: mira assistida no alvo mais próximo.
		var aim: Vector2 = _cursor_dir() if event is InputEventMouseButton else Vector2.ZERO
		var cs: int = _bound_player.predict_action(Skills.CODE_BASIC, aim)
		_bound_player.rpc_attack.rpc_id(1, aim, cs, _view_tick())
	elif event.is_action_pressed(&"interact"):
		if world.nearest_ground_item(_bound_player.position, GroundItem.PICKUP_RADIUS, multiplayer.get_unique_id()):
			_bound_player.rpc_pick_up.rpc_id(1)
		else:
			_interact()
	elif event.is_action_pressed(&"build"):
		if build_window.visible:
			build_window.close_window()
		else:
			build_window.open(int(_bound_player.state.get("construcao", 1)))
	elif event.is_action_pressed(&"trade"):
		var other: Player = _trade_partner(_bound_player)
		if other:
			Sfx.play(&"ui_notificacao")
			_bound_player.rpc_trade.rpc_id(1, "pedir", other.peer_id, [], 0)
	elif event.is_action_pressed(&"journal") and _bound_player.state.has("diario"):
		if journal_window.visible:
			journal_window.close_window()
		else:
			journal_window.show_journal(_bound_player.state["diario"])
	elif event.is_action_pressed(&"world_map"):
		world_map_window.toggle()
	elif event.is_action_pressed(&"speech_log"):
		speech_log.toggle()
	elif event.is_action_pressed(&"pet_panel") and _bound_player.state.has("pet_painel"):
		if pet_panel.visible:
			pet_panel.visible = false
		else:
			pet_panel.show_pet(_bound_player.state["pet_painel"])
	elif event.is_action_pressed(&"pet_wheel") and _bound_player.state.has("pet_modo"):
		if pet_wheel.visible:
			pet_wheel.visible = false
		else:
			_wheel_target = _target_under_cursor()
			pet_wheel.open(String(_bound_player.state["pet_modo"]), bool(_bound_player.state.get("pet_loot", true)))
	elif pet_wheel.visible and event is InputEventKey and event.pressed and event.keycode >= KEY_1 and event.keycode <= KEY_4:
		pet_wheel.pick(event.keycode - KEY_1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"inventory"):
		inventory_window.toggle()
	elif event.is_action_pressed(&"skill_book"):
		skill_book.toggle()
	elif event.is_action_pressed(&"debug_xp") and OS.is_debug_build():
		_bound_player.rpc_debug_xp.rpc_id(1)
	else:
		for action: StringName in Controls.SKILL_ACTIONS:
			if event.is_action_pressed(action):
				var slot: int = Controls.SKILL_ACTIONS[action] + (4 if Input.is_key_pressed(KEY_SHIFT) else 0)
				_cast(slot, _cursor_dir())
				return
		for action: StringName in Controls.POTION_ACTIONS:
			if event.is_action_pressed(action):
				_use_potion(Controls.POTION_ACTIONS[action])


## Direção (x, z) do jogador até o ponto do chão sob o cursor, na altura dos pés.
## Usa a skill do slot: prevê a animação (só a animação) e manda ao servidor.
func _cast(slot: int, dir: Vector2) -> void:
	var view: Array = _bound_player.state.get("bar", [])
	var id: String = String(view[slot]) if slot < view.size() else ""
	var cs: int = 0
	if Skills.DEFS.has(id) and not _bound_player.state.get("skill_cd", {}).has(id):
		cs = _bound_player.predict_action(Skills.code(id), dir)
	_bound_player.rpc_cast.rpc_id(1, slot, dir, cs, _view_tick())


## Tick do servidor que este cliente está vendo (ADR-0004 decisão 6): último server_tick
## recebido mais os ticks locais desde então.
func _view_tick() -> int:
	return world.combat_feed.view_tick() if world and world.combat_feed else 0


func _cursor_dir() -> Vector2:
	var mouse: Vector2 = get_viewport().get_mouse_position()
	var origin: Vector3 = camera.project_ray_origin(mouse)
	var normal: Vector3 = camera.project_ray_normal(mouse)
	var hit: Variant = Plane(Vector3.UP, _bound_player.position.y).intersects_ray(origin, normal)
	if hit == null:
		return Vector2.ZERO
	var d: Vector3 = (hit as Vector3) - _bound_player.position
	return Vector2(d.x, d.z)


## Alvo vivo mais perto do ponto do chão sob o cursor (até 1,5 m), como id de entidade.
func _target_under_cursor() -> Dictionary:
	if world == null or _bound_player == null:
		return {}
	var d: Vector2 = _cursor_dir()
	var t: Node3D = world.nearest_target(_bound_player.position + Vector3(d.x, 0, d.y), 1.5)
	return world.entity_id(t) if t else {}


func _use_potion(kind: int) -> void:
	if _bound_player:
		_bound_player.rpc_use_potion.rpc_id(1, kind)


func _apply_ui_scale() -> void:
	if get_window() == null:
		return
	var h: float = maxf(720.0, float(get_window().size.y))
	get_window().content_scale_factor = UiPrefs.effective_scale(h)


func _near_villager(p: Node3D) -> Villager:
	var world: World = World.find(self)
	return world.nearest_villager(p.position, WorldLayout.VILLAGER_TALK_RADIUS) if world else null


func _interact() -> void:
	var p: Player = _bound_player
	if not (p.state.get("canal", []) as Array).is_empty():  # pescando: G é a fisgada (oficios §3.2)
		p.rpc_gather.rpc_id(1)
		return
	if _pet_down_near(p):  # pet caído ao lado: socorro (pets §3.5)
		Sfx.play(&"ui_notificacao")
		p.rpc_rescue_pet.rpc_id(1)
		return
	var kneeler: Node3D = _kneeler_near(p)
	if kneeler:  # rendido de um povo: caixa Poupar/Executar (bestiário §3.8)
		Sfx.play(&"ui_abrir")
		p.rpc_surrender_view.rpc_id(1, world.entity_id(kneeler))
		return
	if not _mark_near(p).is_empty():  # pista ou alvo de missão (missoes §3.3)
		Sfx.play(&"ui_notificacao")
		p.rpc_quest_mark.rpc_id(1)
		return
	if p.near_board() and p.position.distance_to(WorldLayout.mestre_position()) > WorldLayout.INTERACT_RADIUS:
		Sfx.play(&"ui_abrir")
		p.rpc_board.rpc_id(1, "ver", "")  # quadro de avisos (missoes §3.5)
		return
	var camp: Placed = world.placed_near(p.position, WorldLayout.INTERACT_RADIUS + 1.0) if world else null
	if camp and camp.kind == "bau":  # baú de acampamento (construcoes §3.6); o servidor confere o dono
		Sfx.play(&"ui_abrir")
		p.rpc_chest.rpc_id(1, "ver", -1)
		return
	if p.position.distance_to(WorldLayout.mestre_position()) > WorldLayout.INTERACT_RADIUS:
		var villager: Villager = _near_villager(p)
		if villager:  # o servidor decide balão ou caixa e escolhe a fala (npcs §3.3)
			Sfx.play(&"ui_notificacao")
			p.rpc_talk_villager.rpc_id(1, String(villager.name))
		elif Recipes.station_near(p.position) != "":  # estação de ofício (oficios §3.3)
			Sfx.play(&"ui_abrir")
			p.rpc_station.rpc_id(1, "ver", "", 0, [])
		else:
			p.rpc_gather.rpc_id(1)
		return
	Sfx.play(&"ui_notificacao")
	p.rpc_master_talk.rpc_id(1)  # o servidor decide: Coração, fala ou janela de evolução (historia §3.7)


## Outro jogador a quem dá para pedir troca: na Vila, a ≤ 5 m (economia §3.8), ou null.
func _trade_partner(p: Player) -> Player:
	if WorldLayout.zone(floori(p.position.x), floori(p.position.z)) != int(Trade.cfg().get("zona_segura", 1)):
		return null
	var best: Player = null
	var best_d: float = float(Trade.cfg().get("pedir_m", 5.0))
	for q: Node in get_tree().get_nodes_in_group("players"):
		if q != p and q is Player and (q as Player).position.distance_to(p.position) <= best_d:
			best_d = (q as Player).position.distance_to(p.position)
			best = q
	return best


## Resposta do G: sem opções vira balão sobre o NPC (4,5 s, só este jogador); com opções,
## caixa com retrato (npcs §3.3).
func _on_npc_talked(villager_name: String, line: String, offers: Array) -> void:
	var v: Node = world.villagers.get_node_or_null(villager_name) if world else null
	if not v is Villager:
		return
	var station: String = Recipes.station_near(_bound_player.position) if _bound_player else ""
	if station != "":  # treinador ao lado da estação: a caixa também abre a estação (oficios §3.3)
		offers = offers.duplicate()
		offers.append(["estacao", "Usar a %s" % String(Recipes.stations_cfg()["estacoes"][station]["nome"]), false])
	if offers.is_empty():
		(v as Villager).show_bark(line.substr(0, 120), 4.5)
		return
	Sfx.play(&"ui_abrir")
	npc_dialog.open((v as Villager).kind, (v as Villager).display_name(), line, offers)


## Caixa da missão vinda do servidor (oferta, entrega, escolhas).
## Caixa da rendição (missoes §3.9): retrato do povo, "Vá embora." e "Não." (segurado).
var _surrender_entity: Dictionary = {}


func _on_surrender_dialog(entity: Dictionary, povo: String, text: String, options: Array) -> void:
	_surrender_entity = entity
	Sfx.play(&"ui_abrir")
	npc_dialog.open("rendido:" + povo, povo.capitalize(), text, options)


func _on_quest_dialog(kind: String, text: String, options: Array) -> void:
	var who: String = Villager.KINDS.get(kind, ["", kind])[1]
	Sfx.play(&"ui_abrir")
	npc_dialog.open(kind, who, text, options)


## Opção escolhida na caixa: abre o serviço ou fala da missão.
func _on_npc_option(kind: String, option: String) -> void:
	var p: Player = _bound_player
	if p == null:
		return
	if option == "estacao":
		p.rpc_station.rpc_id(1, "ver", "", 0, [])
		return
	if option.begins_with("ramo:"):  # escolha do ramo no 50 com o treinador (oficios §3.1)
		p.rpc_choose_branch.rpc_id(1, option.get_slice(":", 1), option.get_slice(":", 2))
		return
	if kind.begins_with("rendido:"):
		p.rpc_surrender_answer.rpc_id(1, _surrender_entity, option)
		return
	match option:
		"conserto":
			_on_inventory_changed()
			repair_window.open()
		"tratamento":
			p.rpc_treat_exposure.rpc_id(1)
		"loja":
			shop_window.open()
		"visual":
			creation_window.open(p.state.get("aparencia", {}), true, p.gold)
		"missao":
			p.rpc_quest_view.rpc_id(1, kind)  # caixa da missão (missoes §3.4)
		_:
			if option.begins_with("aceitar") or option == "recusar" or option == "entregar" \
					or option.begins_with("escolha") or option.begins_with("sabor"):
				p.rpc_quest_answer.rpc_id(1, kind, option)


func _bind(player: Player) -> void:
	if _bound_player and is_instance_valid(_bound_player):
		_bound_player.notified.disconnect(hud.show_message)
		_bound_player.npc_talked.disconnect(_on_npc_talked)
		_bound_player.board_viewed.disconnect(board_window.show_view)
		_bound_player.station_viewed.disconnect(craft_window.show_view)
		_bound_player.quest_dialog.disconnect(_on_quest_dialog)
		_bound_player.surrender_dialog.disconnect(_on_surrender_dialog)
		_bound_player.inventory_changed.disconnect(_on_inventory_changed)
	_bound_player = player
	hud.set_minimap_focus(player)
	if world_map_window:
		world_map_window.focus = player
	if world and world.streamer:
		world.streamer.focus = player
	if player == null:
		return
	player.notified.connect(hud.show_message)
	player.trade_viewed.connect(trade_window.show_view)
	player.chest_viewed.connect(chest_window.show_chest)
	player.dreamed.connect(hud.show_dream)
	player.master_dialog_opened.connect(hud.open_dialog)
	player.npc_talked.connect(_on_npc_talked)
	player.board_viewed.connect(board_window.show_view)
	player.station_viewed.connect(craft_window.show_view)
	player.quest_dialog.connect(_on_quest_dialog)
	player.surrender_dialog.connect(_on_surrender_dialog)
	player.inventory_changed.connect(_on_inventory_changed)
	_on_inventory_changed()
	camera.position = player.position + Iso.camera_offset()


func _on_inventory_changed() -> void:
	if _bound_player == null:
		return
	trade_window.set_inventory(_bound_player.inventory_view, _bound_player.gold)
	chest_window.set_inventory(_bound_player.inventory_view)
	hud.update_inventory(_bound_player.inventory_view)
	InventoryWindow.viewer_has_grace = bool(_bound_player.state.get("graca", false))  # feitios inertes (itens §3.3)
	inventory_window.update(_bound_player.inventory_view, _bound_player.carry, _bound_player.equipment_view,
		int(_bound_player.state.get("attack", 0)), int(_bound_player.state.get("defense", 0)), _bound_player.gold)
	repair_window.update(_bound_player.inventory_view, _bound_player.equipment_view, _bound_player.gold)


## Fumaça: 0) personagem, lobos e inventário chegam; 1) larga o 1º item no chão e espera
## ele aparecer replicado; 2) pega de volta e espera o inventário voltar ao que era.
func _smoke_check(delta: float) -> void:
	_smoke_left -= delta
	if _smoke_left <= 0.0:
		print("[smoke] falhou: timeout na fase %d" % _smoke_phase)
		get_tree().quit(1)
		return
	if _bound_player == null:
		return
	match _smoke_phase:
		0:
			var ok: bool = not _bound_player.state.is_empty() and not _bound_player.inventory_view.is_empty() \
				and not _bound_player.equipment_view.is_empty() and _bound_player.state.get("arma", "") != "" \
				and get_tree().get_nodes_in_group("wolves").size() == WorldLayout.wolf_dens().size()
			if ok:
				print("[smoke] ok: peer %d com estado %s, %d lobos, %d itens" % [multiplayer.get_unique_id(), _bound_player.state["level"], WorldLayout.wolf_dens().size(), _bound_player.inventory_view.filter(func(it: Variant) -> bool: return it != null).size()])
				var first: int = _bound_player.inventory_view.find_custom(func(it: Variant) -> bool: return it != null)
				_smoke_item = _bound_player.inventory_view[first]
				_bound_player.rpc_discard_item.rpc_id(1, first)
				_bound_player.rpc_attack.rpc_id(1, Vector2(1, 0), 0, _view_tick())  # golpe com mira pela rede
				_bound_player.rpc_skill_up.rpc_id(1, "golpe_firme")
				_bound_player.rpc_cast.rpc_id(1, 0, Vector2(1, 0), 0, _view_tick())  # skill pela rede
				_smoke_phase = 1
		1:
			if world.nearest_ground_item(_bound_player.position, GroundItem.PICKUP_RADIUS, multiplayer.get_unique_id()):
				print("[smoke] ok: %s ×%d no chão" % _smoke_item)
				_bound_player.rpc_pick_up.rpc_id(1)
				_smoke_phase = 2
		2:
			var n: int = 0
			for it: Variant in _bound_player.inventory_view:
				if it != null and it[0] == _smoke_item[0]:
					n += int(it[1])
			if n == int(_smoke_item[1]) and world.loot.get_child_count() == 0:
				print("[smoke] ok: pegou de volta")
				get_tree().quit(0)


## Ferramenta de desenvolvimento: --screenshot=arquivo.png salva a tela após 3 s e sai.
## Em build de debug, --spawn-at=x,z coloca o jogador local nesse ponto antes;
## --evolve-demo [--classe-demo=N] [--graca-demo] sobe ao nível de evolução (e evolui para a
## classe N; com Graça, ou se N for classe com Graça, nasce Vagante com Graça antes);
## --inventory-demo abre o inventário com alguns materiais; --loot-demo põe itens no chão;
## --repair-demo abre o conserto do ferreiro com equipamento gasto; --equip-demo=<item> equipa;
## --look-demo=sexo,cabelo,cor_cabelo,pele,olhos aplica uma aparência;
## --exposicao-demo=N soma a Exposição de N mortes; --coleta-demo dá as ferramentas e começa
## a coletar no ponto mais perto (use com --spawn-at=); --circuito-demo encaixa um circuito;
## --pet-demo=lobo|javali já começa com o pet; --missao-demo mostra o rastreador de missões;
## --fauna-demo=corvo,coruja,raposa põe esses bichos em volta do jogador (prévia da arte).
var _shot_setup: bool = false
var _fauna_spawned: bool = false


func _screenshot_check(delta: float) -> void:
	var path: String = _arg_value("--screenshot=")
	if path.is_empty():
		return
	if OS.is_debug_build() and multiplayer.is_server() and _bound_player and not _shot_setup:
		_shot_setup = true
		var at: String = _arg_value("--spawn-at=")
		if not at.is_empty():
			_bound_player.position = Vector3(at.get_slice(",", 0).to_float(), 0, at.get_slice(",", 1).to_float())
			camera.position = _bound_player.position + Iso.camera_offset()
		if Network.has_flag("--inventory-demo"):  # janela aberta com alguns materiais
			for pair: Array in [["pele_lobo", 4], ["carne", 13], ["couro", 2], ["pena", 6]]:
				_bound_player.server_give_item(pair[0], pair[1])
			_bound_player.server_give_item("gibao_couro", 1, {"dur": 150, "bonus": {"defense": 2}})
			_bound_player.server_give_item("espada_aco", 1, {"dur": 0})
			inventory_window.visible = true
		if Network.has_flag("--repair-demo"):  # perto do ferreiro, arma gasta e algum ouro
			for v: Villager in get_tree().get_nodes_in_group("villagers"):
				if v.kind == "ferreiro":
					_bound_player.position = v.position + Vector3(0.6, 0, 0.3)
					camera.position = _bound_player.position + Iso.camera_offset()
			_bound_player.wear(Items.Slot.ARMA, 120)
			_bound_player.server_give_item("gibao_couro", 1, {"dur": 40})
			_bound_player.stats.add_gold(35)
			_bound_player.send_inventory()
			repair_window.open()
		if Network.has_flag("--skills-demo"):  # nível 6 com as três básicas e o livro aberto
			_bound_player.server_grant_xp(Progression.total_xp_for_level(6))
			for id: String in ["golpe_firme", "golpe_firme", "rolamento", "folego"]:
				_bound_player.server_skill_up(id)
			_bound_player.server_cast(_bound_player.stats.skill_bar.find("folego"), Vector2.ZERO)
			skill_book.toggle()
		if Network.has_flag("--loot-demo"):  # itens no chão: meu, de outro (cinza), livre, ouro e Relíquia
			var here: Vector3 = _bound_player.position + Vector3(1.2, 0, 0.6)
			world.drop_item(Items.new_instance("pocao_vida", 1), here, PackedInt32Array([1]))
			world.drop_item(Items.new_instance("pele_lobo", 2), here + Vector3(0.6, 0, 0.5), PackedInt32Array([99]))
			world.drop_item(Items.new_instance("carne", 3), here + Vector3(-0.5, 0, 0.7))
			world.drop_item(Items.new_instance(Items.GOLD, 25), here + Vector3(-0.9, 0, 0.2), PackedInt32Array([1]))
			world.drop_item(Items.new_relic("baioneta_3o_batalhao"), here + Vector3(0.2, 0, -0.5), PackedInt32Array([1]))
		if Network.has_flag("--evolve-demo"):
			var demo_class: String = _arg_value("--classe-demo=")
			var demo_id: int = demo_class.to_int() if demo_class.is_valid_int() else -1
			if Network.has_flag("--graca-demo") or (GameClasses.DEFS.has(demo_id) and GameClasses.has_grace(demo_id)):
				_bound_player.stats.choose_birth(true)  # nasce com Graça antes de subir
				_bound_player.server_give_class_kit()
			_bound_player.server_grant_xp(Progression.total_xp_for_level(Progression.EVOLUTION_LEVEL))
			if demo_class.is_empty():
				hud.open_dialog(_bound_player.class_id())
			else:  # já evolui para a classe pedida (prévia da arte de cada classe)
				var back: Vector3 = _bound_player.position
				_bound_player.position = WorldLayout.mestre_position() + Vector3(0, 0, 1)
				_bound_player.stats.add_gold(Progression.EVOLUTION_PRICE)  # a evolução custa ouro (classes §3.5)
				_bound_player.server_evolve(demo_class.to_int())
				_bound_player.position = back
		var demo_look: PackedStringArray = _arg_value("--look-demo=").split(",")  # sexo,cabelo,cor,pele,olhos
		if demo_look.size() == 5:
			_bound_player.server_customize({"sexo": demo_look[0], "cabelo": demo_look[1],
				"cor_cabelo": demo_look[2], "cor_pele": demo_look[3], "cor_olhos": demo_look[4]})
			creation_window.visible = false
			_creation_offered = true
		if Network.has_flag("--class-skills-demo"):  # nível 26 com as 4 skills da classe e o livro aberto
			_bound_player.server_grant_xp(Progression.total_xp_for_level(26))
			for id: String in Skills.for_class(_bound_player.stats.class_id):
				if not Skills.is_basic(id):
					_bound_player.server_skill_up(id)
			_bound_player.server_cast(3, Vector2(2, 0))
			skill_book.toggle()
		var demo_deaths: String = _arg_value("--exposicao-demo=")  # morre N vezes (Exposição)
		if demo_deaths.is_valid_int():
			for i: int in demo_deaths.to_int():
				_bound_player.stats.on_death()
			_bound_player.stats.refill()
		if Network.has_flag("--missao-demo"):  # duas missões ativas, uma quase pronta
			_bound_player.stats.level = 2
			_bound_player.stats.quests = {"lenha_forja": {"state": Quests.ACTIVE, "count": 0},
				"galinheiro_marta": {"state": Quests.ACTIVE, "count": 1}}
			_bound_player.server_give_item("madeira", 3)
		var demo_pet: String = _arg_value("--pet-demo=")  # já com pet (lobo ou javali)
		if Pets.DEFS.has(demo_pet):
			_bound_player.stats.pet = Pets.new_pet(demo_pet)
			_bound_player.server_spawn_pet()
		if Network.has_flag("--circuito-demo"):  # encaixa a Lâmina carregada e enche 60 de Carga
			_bound_player.server_give_item("circuito_lamina", 1)
			for i: int in _bound_player.inventory.slots.size():
				var it: Variant = _bound_player.inventory.slots[i]
				if it != null and it["def"] == "circuito_lamina":
					_bound_player.server_use_item(i)
			_bound_player.stats.add_charge(60.0)
			skill_book.toggle()
		if Network.has_flag("--coleta-demo"):  # ferramentas e coleta no ponto mais perto
			for tool: String in Gathering.TOOLS:
				_bound_player.server_give_item(tool, 1)
			_bound_player.server_start_gather()
		var demo_gear: String = _arg_value("--equip-demo=")  # equipa um item (ex.: machado_ferro)
		if Items.is_gear(demo_gear):
			_bound_player.server_give_item(demo_gear, 1, Items.new_gear(demo_gear)["data"])
			_bound_player.server_equip(_bound_player.inventory.slots.find_custom(
				func(it: Variant) -> bool: return it != null and it["def"] == demo_gear))
	if _bound_player == null:
		return  # só conta o tempo depois que o jogador existe
	_shot_left -= delta
	# bichos da prévia nascem perto do fim: ainda não tiveram tempo de fugir da foto
	var demo_fauna: String = _arg_value("--fauna-demo=")
	if not demo_fauna.is_empty() and not _fauna_spawned and _shot_left <= 0.5 and multiplayer.is_server():
		_fauna_spawned = true
		world.spawn_demo_animals(demo_fauna.split(","), _bound_player.position)
	if _shot_left <= 0.0:
		get_viewport().get_texture().get_image().save_png(path)
		print("[client] screenshot salvo em %s" % path)
		get_tree().quit(0)


func _arg_value(prefix: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(prefix):
			return arg.substr(prefix.length())
	return ""


## Prévia da pegada no chão (construcoes §3.6): verde se as regras do local passam, vermelha se
## não. O cliente não sabe os limites por dono nem o nível exato: o servidor confere de novo.
func _update_build_ghost(p: Player) -> void:
	if _build_kind == "":
		if _build_ghost:
			_build_ghost.queue_free()
			_build_ghost = null
		return
	var o: Vector2i = BuildWindow.origin_ahead(p.position, p.facing)
	var others: Array = []
	for n: Node in world.placed.get_children():
		if n is Placed:
			others.append({"kind": (n as Placed).kind, "origin": (n as Placed).origin, "owner": (n as Placed).owner_name})
	var ok: bool = PlacedRules.check(_build_kind, o, PlacedRules.ctx("", p.position, false, 999, others)) == ""
	if _build_ghost == null or ok != _build_ok:
		if _build_ghost:
			_build_ghost.queue_free()
		_build_ghost = BuildWindow.preview_mesh(_build_kind, ok)
		world.add_child(_build_ghost)
	_build_ok = ok
	_build_ghost.position = Vector3(o.x, WorldLayout.height_at(Vector3(o.x + 0.5, 0, o.y + 0.5)), o.y)
	hud.set_hint("G — montar %s aqui" % String(PlacedRules.def_of(_build_kind).get("nome", "")) if ok else "Aqui não dá para montar")


# --- Música (som §3.2) ------------------------------------------------------------------

var _music_hp: int = -1
var _music_zone: int = -1
var _music_zone_from: Vector3 = Vector3.ZERO


## Entradas do diretor de música: zona (com o quanto andou desde que mudou), período, algum
## inimigo em aggro por perto, dano recebido e o Cinzento por perto.
func _update_music(p: Player, delta: float) -> void:
	var z: int = WorldLayout.zone(floori(p.position.x), floori(p.position.z))
	if z != _music_zone:
		_music_zone = z
		_music_zone_from = p.position
	var aggro: bool = false
	var boss: bool = false
	for n: Node in get_tree().get_nodes_in_group("targets"):
		var n3: Node3D = n as Node3D
		if n3 == null or n3.position.distance_to(p.position) > 14.0:
			continue
		if bool(n3.get("aggro")) or bool(n3.get("warning")):
			aggro = true
		if n3 is Wolf and (n3 as Wolf).variant == "cinzento" and not (n3 as Wolf).is_dead():
			boss = true
	var hp: int = int(p.state.get("hp", 0))
	var hurt: bool = _music_hp >= 0 and hp < _music_hp
	_music_hp = hp
	Musica.update(delta, {"zone": z, "moved_m": p.position.distance_to(_music_zone_from),
		"period": WorldClock.period(WorldClock.day_phase()), "aggro": aggro, "hurt": hurt, "boss": boss})


# --- Ambiência (som §3.3) -----------------------------------------------------------------

var _amb_zone: int = -1
var _amb_cand: int = -1
var _amb_cand_t: float = 0.0
var _amb_period: StringName = &""
var _amb_event_in: float = 3.0
var _amb_last_event: StringName = &""
var _amb_rng := RandomNumberGenerator.new()


## Cama da zona e do período (histerese de 1,5 s na troca de zona; crossfade de 3 s na zona e
## 20 s no período), eventos soltos a 8–20 m a cada U(6, 18) s e a camada de guerra.
func _update_ambience(p: Player, zone: int, delta: float) -> void:
	if zone != _amb_zone:
		if zone != _amb_cand:
			_amb_cand = zone
			_amb_cand_t = 0.0
		_amb_cand_t += delta
		if _amb_zone < 0 or _amb_cand_t >= MusicDirector.ZONE_HOLD_S:
			var first: bool = _amb_zone < 0
			_amb_zone = zone
			_amb_period = WorldClock.period(WorldClock.day_phase())
			Sfx.set_ambience(Ambience.bed(_amb_zone, _amb_period), 0.5 if first else Ambience.FADE_ZONE_S)
	else:
		_amb_cand = -1
		var per: StringName = WorldClock.period(WorldClock.day_phase())
		if per != _amb_period:
			_amb_period = per
			Sfx.set_ambience(Ambience.bed(_amb_zone, per), Ambience.FADE_PERIOD_S)
	_amb_event_in -= delta
	if _amb_event_in <= 0.0:
		_amb_event_in = Ambience.next_gap(_amb_rng)
		_amb_last_event = Ambience.pick_event(_amb_zone, _amb_last_event, _amb_rng)
		if _amb_last_event != &"":
			Sfx.play(_amb_last_event, Ambience.event_position(p.position, _amb_rng), 0.0, {"priority": 4})
	var scar: float = WorldLayout.data().scar_at(floori(p.position.x), floori(p.position.z))
	Sfx.set_war_layer(Ambience.war_db(_amb_zone, scar))


# --- Clima no som (som §3.11) -------------------------------------------------------------

var _weather_warned: int = -1


func _update_weather_sound(p: Player, zone: int, delta: float) -> void:
	var now: float = WorldClock.now()
	Sfx.update_weather(Weather.felt_state(p.position, now), p.position, delta)
	var w: StringName = WeatherSound.warning(zone, now, _weather_warned)
	if w != &"":
		_weather_warned = Weather.window_of(Weather.next_change(now) + 1.0)
		Sfx.play(w, p.position + Vector3(25, 0, -25), 0.0, {"priority": 2})  # distante, diegético
