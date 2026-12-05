extends TestCase
## Rota A: Coração de Cinza e a escolha (story arco/005; historia-e-progressao §3.5, §5;
## critério 10).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")

var world: World
var player: Player
var _saved_fixed: float


func before_each() -> void:
	_saved_fixed = WorldClock._fixed
	WorldClock._fixed = 0.7
	Session.start_server(":memory:")
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	player = world.get_player(1)
	player.set_physics_process(false)
	player._last_combat = -1000.0
	for v: Villager in world.villagers.get_children():
		v._column = ""
		v._server_tick(0.1)


func after_each() -> void:
	WorldClock._fixed = _saved_fixed
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _fell_boss(hitters: Array) -> void:
	var w: Wolf = World.WolfScene.instantiate()
	w.name = "CinzentoTeste"
	w.respawns = false
	world.monsters.add_child(w, true)
	w.set_variant("cinzento")
	w.set_physics_process(false)
	w.hitters = PackedInt32Array(hitters)
	world.area_events._boss_fell(w)
	w.queue_free()


func _near_witch() -> void:
	for v: Villager in world.villagers.get_children():
		if v.kind == "bruxa":
			player.position = v.position + Vector3(0.5, 0, 0)
			v.position = player.position + Vector3(0.5, 0, 0)
			v.hold(60.0)


func test_coracao_so_para_quem_feriu_e_nao_tem_desfecho() -> void:
	var helper: Player = world.spawn_player(2)
	helper.set_physics_process(false)
	Story.resolve_ending(helper.stats.story, "coracao_raizes")
	var watcher: Player = world.spawn_player(3)
	watcher.set_physics_process(false)
	_fell_boss([1, 2])
	eq(player.inventory.count("coracao_cinza"), 1, "feriu e sem desfecho")
	eq(helper.inventory.count("coracao_cinza"), 0, "já tem desfecho: sem segundo Coração (critério 10)")
	eq(Story.ending(helper.stats.story), "coracao_raizes", "mantém o desfecho")
	eq(watcher.inventory.count("coracao_cinza"), 0, "só olhou")
	_fell_boss([1])
	eq(player.inventory.count("coracao_cinza"), 1, "um coração por vez")


func test_levar_ao_mestre() -> void:
	player.inventory.add("coracao_cinza", 1)
	player.position = WorldLayout.mestre_position()
	eq(player.server_master_talk(), "coracao")
	eq(Story.ending(player.stats.story), "coracao_mestre")
	check("Caçador do Cinzento" in Story.titles(player.stats.story))
	eq(int(player.stats.story["rep"]["vila"]), 150)
	eq(player.inventory.count("coracao_cinza"), 0)


func test_devolver_as_raizes() -> void:
	player.inventory.add("coracao_cinza", 1)
	var got: Array = []
	player.dreamed.connect(func(t: String, _s: float) -> void: got.append(t))
	_near_witch()
	eq(player.server_quest_talk("bruxa"), "")
	eq(Story.ending(player.stats.story), "coracao_raizes")
	check("Quem devolveu à terra" in Story.titles(player.stats.story))
	eq(int(player.stats.story["rep"]["raizes"]), 150)
	eq(player.inventory.count("amuleto_bruxa"), 1, "a bruxa ensina o amuleto")
	eq(got.size(), 1, "o último sonho: dorme de novo")


func test_acalmar_antes_de_escolher_apaga_o_coracao() -> void:
	player.inventory.add("coracao_cinza", 1)
	check(player.server_close_arc("cinzento_acalmado"))
	eq(player.inventory.count("coracao_cinza"), 0)
	eq(player.inventory.count("coracao_apagado"), 1, "vira Coração apagado")
	check(Economy.sellable("coracao_apagado"), "vende ao mercador")
	player.inventory.add("coracao_cinza", 1)
	player.position = WorldLayout.mestre_position()
	check(player.server_master_talk() != "coracao", "com desfecho, o Mestre não aceita")
	eq(Story.ending(player.stats.story), "cinzento_acalmado")


func test_quem_acalmou_e_luta_ouve_a_bruxa_sem_perder_reputacao() -> void:
	player.server_close_arc("cinzento_acalmado")
	var rep: int = int(player.stats.story["rep"]["raizes"])
	var lines: Array = []
	player.notified.connect(func(t: String) -> void: lines.append(t))
	_fell_boss([1])
	check(lines.has(String(Story.endings()["bark_acordou"])), "o bark da bruxa")
	eq(int(player.stats.story["rep"]["raizes"]), rep)
	eq(player.inventory.count("coracao_cinza"), 0)


func test_mestre_sem_coracao_fala_como_antes() -> void:
	player.position = WorldLayout.mestre_position()
	eq(player.server_master_talk(), "volte", "nível 1")
