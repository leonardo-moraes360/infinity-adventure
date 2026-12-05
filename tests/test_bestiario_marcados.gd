extends TestCase
## Marcados pela Corrente (story bestiario/001; bestiário §3.4, §3.5, §4, §8 #8, #15).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")

var world: World
var player: Player


func before_each() -> void:
	Session.start_server(":memory:")
	Weather.forced = &"limpo"
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	player = world.get_player(1)
	player.set_physics_process(false)
	for m: Node in world.monsters.get_children():
		m.set_physics_process(false)


func after_each() -> void:
	Weather.forced = &""
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _marked(offset: Vector3, level: int = 10) -> Wolf:
	var w: Wolf = World.WolfScene.instantiate()
	w.position = player.position + offset
	w.home = w.position
	w.respawns = false
	world.monsters.add_child(w)
	w.set_physics_process(false)
	w.set_variant("lobo_marcado")
	w.set_level(level)
	return w


func test_marcado_nivel_10_pela_formula() -> void:
	var w: Wolf = _marked(Vector3(20, 0, 0))
	eq([w.max_hp, w.damage, w.xp_reward], [108, 18, 8], "vida ×1,5, dano ×1,2, XP ×2 (exemplo do GDD)")
	check(w.marcado)
	eq(w.display_name(), "Lobo Marcado")


func test_atracao_pela_carga_so_sem_graca() -> void:
	var w: Wolf = _marked(Vector3(20, 0, 0))
	player.stats.class_id = GameClasses.Id.VAGANTE
	player.stats.charge = 100.0
	eq(w.perception_of(player), Wolf.AGGRO_RADIUS + 4.0, "sem Graça com Carga 100: aggro_base + 4")
	player.stats.charge = 50.0
	eq(w.perception_of(player), Wolf.AGGRO_RADIUS + 2.0, "Carga 50: +2")
	player.stats.class_id = GameClasses.Id.VAGANTE_GRACA
	eq(w.perception_of(player), Wolf.AGGRO_RADIUS, "com Graça: só aggro_base")
	var plain: Wolf = World.WolfScene.instantiate()
	world.monsters.add_child(plain)
	plain.set_physics_process(false)
	player.stats.class_id = GameClasses.Id.VAGANTE
	eq(plain.perception_of(player), Wolf.AGGRO_RADIUS, "lobo comum não sente a Carga")


func test_para_entre_golpes_e_deita_ferido() -> void:
	var w: Wolf = _marked(Vector3(20, 0, 0))
	w._pause_left = 0.6
	check(w._tick_marked(0.3), "parado na pausa")
	check(w._tick_marked(0.3) or w._pause_left <= 0.0, "pausa de 0,6 s")
	check(not w._tick_marked(0.05), "acabou a pausa")
	w.hp = roundi(w.max_hp * 0.2)
	check(w._tick_marked(0.1), "abaixo de 25%: prostrado")
	check(w.prostrado)
	for i: int in 99:
		w._tick_marked(0.1)
	check(w.prostrado, "ainda deitado antes de 10 s")
	w._tick_marked(0.2)
	check(not w.prostrado, "10 s sem golpe: volta a lutar")
	check(not w._tick_marked(0.1), "não deita de novo na mesma vida")


func test_golpe_tira_do_chao_e_nao_foge() -> void:
	var w: Wolf = _marked(Vector3(20, 0, 0))
	w.hp = roundi(w.max_hp * 0.2)
	w._tick_marked(0.1)
	check(w.prostrado)
	w.server_take_damage(1, player)
	check(not w.prostrado, "golpe: levanta")
	check(not w._retreating(0.1), "Marcado não foge")


func test_nao_se_doma() -> void:
	var w: Wolf = _marked(Vector3(1, 0, 0))
	eq(Pets.species_of(w), "", "Marcado não é domável")


func test_drops_trocam_a_veia_por_cristal() -> void:
	var drops: Array = Items.DROPS["lobo_marcado"]
	var crystal: float = 0.0
	for d: Array in drops:
		if d[0] == "cristal_corrente":
			crystal += float(d[2])
	check(is_equal_approx(crystal, 0.15 + 0.40 + 0.20), "cristal do lobo + 40% + 20% (corte do slice)")
	check(not drops.any(func(d: Array) -> bool: return d[0] == "veia_corrente"), "sem veia no slice")


func test_nasce_so_na_zona_4_com_cicatriz() -> void:
	var mk: Dictionary = Fauna.variant("lobo_marcado")
	eq(float(mk["chance_zona"].get("4", 0.0)), 0.12)
	eq(float(mk["chance_zona"].get("3", 0.0)), 0.0, "zona 3 só como alvo de passo")
	eq(float(mk["cicatriz_min"]), 0.55)
