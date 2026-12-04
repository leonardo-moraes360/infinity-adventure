extends TestCase
## Animações de Drop, Idle no chão e Coleta de item (cartum de trincheira §3.1 + UX V17).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")
const GroundItemScene: PackedScene = preload("res://scenes/entities/ground_item.tscn")
const DT: float = 1.0 / 60.0


func test_vfx_spritesheets_carregam_com_dimensoes_e_duracoes_assimetricas() -> void:
	var expected: Dictionary = {
		LootFx.FX_POEIRA: Vector2i(192, 24),
		LootFx.FX_BRILHO: Vector2i(120, 24),
		LootFx.FX_BRILHO_NOTAVEL: Vector2i(120, 24),
		LootFx.FX_BRILHO_RARO: Vector2i(120, 24),
		LootFx.FX_COLETA: Vector2i(200, 40),
		LootFx.FX_COLETA_OURO: Vector2i(200, 40),
		LootFx.FX_MARCADOR: Vector2i(48, 16),
	}
	for path: String in expected:
		check(ResourceLoader.exists(path), "VFX existe: %s" % path)
		if ResourceLoader.exists(path):
			var tex: Texture2D = load(path) as Texture2D
			check(tex != null, "VFX carregável: %s" % path)
			if tex != null:
				eq(Vector2i(tex.get_size()), expected[path], "tamanho de %s" % path)
	for pair: Array in [
		[LootFx.FX_POEIRA, LootFx.POEIRA_DUR_MS],
		[LootFx.FX_BRILHO, LootFx.BRILHO_DUR_MS],
		[LootFx.FX_COLETA, LootFx.COLETA_DUR_MS],
	]:
		var durs: Array[int] = LootFx.sheet_durations(String(pair[0]), pair[1])
		check(durs.size() >= 4, "durações carregadas para %s" % pair[0])
		for i: int in range(1, durs.size()):
			check(durs[i] != durs[i - 1], "%s sem duas durações iguais seguidas (%d)" % [pair[0], durs[i]])
	check(LootFx.rarity_marker_atlas("simples") == null, "simples não tem marcador")
	for r: String in ["notavel", "raro", "reliquia"]:
		var atl: AtlasTexture = LootFx.rarity_marker_atlas(r)
		check(atl != null and Vector2i(atl.region.size) == Vector2i(16, 16), "marcador 16×16 para %s" % r)


func test_drop_respeita_limites_cartum_poeira_e_um_rebote() -> void:
	var g: GroundItem = GroundItemScene.instantiate()
	var relic: Dictionary = Items.new_relic("baioneta_3o_batalhao")
	g.setup(relic, PackedInt32Array([1]), Vector3(1.0, 0.0, 1.0))
	g.position = Vector3(1.4, 0.0, 1.2)
	tree.root.add_child(g)
	if g._icon == null:
		g._build_visuals()
	eq(g._anim_state, GroundItem.AnimState.DROP, "começa em DROP")
	check(not g._label.visible, "rótulo escondido durante o arco")
	check(g._marker != null and not g._marker.visible, "selo de Relíquia espera o pouso")
	var ps: float = g._pixel_size
	var saw_land_dust: bool = false
	for i: int in 40:  # ~0,67 s
		g.step_visuals(DT)
		eq(g._icon.rotation, Vector3.ZERO, "sem rotação de pixel art")
		for c: float in [g._icon.position.x, g._icon.position.y, g._icon.position.z]:
			check(absf(c / ps - roundf(c / ps)) < 0.002, "posição em px inteiro: %f" % c)
		if g.dust_spawned:
			saw_land_dust = true
	check(saw_land_dust, "disparou poeira de pouso")
	eq(g._anim_state, GroundItem.AnimState.IDLE, "transita para IDLE após 520 ms")
	check(g._label.visible and g._marker.visible, "rótulo e selo visíveis após pouso")
	check(g._label.modulate != UiKit.RAR_RELIQUIA, "nameplate de Relíquia nunca usa cor rar_reliquia (UX V17)")
	check(g.max_squash_seen <= 0.1505 and g.max_squash_seen >= 0.12, "squash de pouso ~15%% (%.3f)" % g.max_squash_seen)
	check(g.max_stretch_seen <= 0.1005, "stretch dentro do teto de 10%% (%.3f)" % g.max_stretch_seen)
	g.queue_free()
	await frames(1)
	# Limpa qualquer SheetBurst criado em tree.root durante o teste
	for child: Node in tree.root.get_children():
		if child is LootFx.SheetBurst:
			child.queue_free()
	await frames(1)


func test_idle_dessincronizado_sombra_viva_brilho_e_pre_expiracao() -> void:
	var a: GroundItem = GroundItemScene.instantiate()
	var b: GroundItem = GroundItemScene.instantiate()
	a.setup(Items.new_instance("pocao_vida", 1, {"rar": "notavel"}), PackedInt32Array())
	b.setup(Items.new_instance("espada_ferro", 1, {"rar": "raro"}), PackedInt32Array())
	tree.root.add_child(a)
	tree.root.add_child(b)
	if a._icon == null:
		a._build_visuals()
	if b._icon == null:
		b._build_visuals()
	a._anim_state = GroundItem.AnimState.IDLE
	b._anim_state = GroundItem.AnimState.IDLE
	a.max_squash_seen = 0.0
	a.max_stretch_seen = 0.0
	a._phase = 0.0
	b._phase = PI * 0.5
	a._speed_jitter = 1.0
	b._speed_jitter = 1.0
	var ys: Dictionary = {}
	var saw_glint: bool = false
	var min_sh: float = 9.0
	var max_sh: float = 0.0
	for i: int in 150:  # 2,5 s (ciclo inteiro de idle)
		a.step_visuals(DT)
		b.step_visuals(DT)
		ys[snappedf(a._icon.position.y, 0.0001)] = true
		min_sh = minf(min_sh, a._shadow.scale.x)
		max_sh = maxf(max_sh, a._shadow.scale.x)
		if a._glint and a._glint.visible:
			saw_glint = true
	check(ys.size() >= 3, "flutuação em px inteiro no idle (%d níveis)" % ys.size())
	check(max_sh - min_sh >= 0.10, "sombra viva acompanha flutuação (%.2f..%.2f)" % [min_sh, max_sh])
	check(saw_glint, "cintilação pixel art dispara no ciclo de idle")
	check(a.max_squash_seen <= 0.0305 and a.max_stretch_seen <= 0.0305, "respiração na faixa sustentada <=3%%")
	# Pré-expiração (últimos 10 s): pisca em alfa binário (visible alternando)
	a._client_age = GroundItem.LIFETIME - 4.0
	var vis_states: Dictionary = {}
	for i: int in 20:
		a.step_visuals(DT)
		vis_states[a._icon.visible] = true
	eq(vis_states.size(), 2, "pisca visibilidade binária nos últimos 10 s")
	a.queue_free()
	b.queue_free()
	await frames(1)


func test_coleta_dispara_fantasma_fora_de_loot_e_estalo_corrente_ou_ouro() -> void:
	var prev_vis: bool = World.force_visuals
	World.force_visuals = true
	Session.start_server(":memory:")
	var world: World = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	var player: Player = world.get_player(1)
	var g: GroundItem = world.drop_item(Items.new_relic("baioneta_3o_batalhao"), player.position, PackedInt32Array([1]))
	check(g.drop_origin.distance_to(player.position) < 0.05, "drop_item grava drop_origin na origem")
	eq(player.server_pick_up(), "")
	await frames(1)
	eq(world.loot.get_child_count(), 0, "world.loot esvazia na hora (servidor atômico)")
	var ghost: LootFx.PickupGhost = null
	for c: Node in world.get_children():
		if c is LootFx.PickupGhost:
			ghost = c as LootFx.PickupGhost
			break
	check(ghost != null, "fantasma de coleta nasce em world (fora de world.loot)")
	if ghost != null:
		for i: int in 25:  # avança além de PICKUP_TOTAL_S (265 ms)
			if is_instance_valid(ghost) and not ghost.finished:
				ghost.step(DT)
		check(ghost.finished, "fantasma completou o arco magnético e agendou remoção")
	var burst_found: bool = false
	for c: Node in world.get_children():
		if c is LootFx.SheetBurst:
			burst_found = true
			break
	check(burst_found, "estalo de coleta (loot_coleta) disparou na absorção")
	world.queue_free()
	await frames(1)
	Session.stop_server()
	World.force_visuals = prev_vis


func test_coleta_parcial_faz_recuo_no_restante() -> void:
	Session.start_server(":memory:")
	var world: World = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	var player: Player = world.get_player(1)
	for i: int in player.inventory.size():
		if player.inventory.slots[i] == null:
			player.inventory.slots[i] = Items.new_instance("pele_urso", 5)
	player.inventory.slots[29] = Items.new_instance("carne", 8)
	var g: GroundItem = world.drop_item(Items.new_instance("carne", 5), player.position)
	if g._icon == null:
		g._build_visuals()
	g._anim_state = GroundItem.AnimState.IDLE
	eq(g.partial_seq, 0)
	eq(player.server_pick_up(), "")
	eq(g.qty, 3, "sobrou 3 no chão")
	eq(g.partial_seq, 1, "coleta parcial incrementa partial_seq")
	g.max_squash_seen = 0.0
	for i: int in 12:
		g.step_visuals(DT)
	check(g.max_squash_seen >= 0.07 and g.max_squash_seen <= 0.105, "recuo parcial faz squash ~10%% (%.3f)" % g.max_squash_seen)
	world.queue_free()
	await frames(1)
	Session.stop_server()
