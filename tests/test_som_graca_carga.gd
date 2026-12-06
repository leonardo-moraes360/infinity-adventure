extends TestCase
## Graça limpa, Carga suja: ganchos de som (story som/004; som §3.6, §4 Carga).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")

var world: World
var player: Player
var cues: Array = []


func before_each() -> void:
	Session.start_server(":memory:")
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	player = world.get_player(1)
	player.set_physics_process(false)
	cues.clear()
	Sfx.played.connect(_on_played)


func after_each() -> void:
	Sfx.played.disconnect(_on_played)
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _on_played(id: StringName, opts: Dictionary) -> void:
	cues.append([id, float(opts.get("pitch", 0.0))])


func _ids() -> Array:
	return cues.map(func(c: Array) -> StringName: return c[0])


func test_ids_existem_no_manifesto() -> void:
	for id: StringName in [&"graca_centelha", &"graca_alento", &"graca_fogo", &"graca_luz", &"graca_sombra",
			&"carga_ganho", &"carga_pronta", &"circuito_encaixe", &"circuito_lamina", &"circuito_descarga",
			&"circuito_vaso", &"cristal_absorver", &"exposicao_pulso", &"exposicao_pulso_exposto",
			&"queima_zumbido", &"exposicao_tratar"]:
		check(Sfx.has_sound(id), String(id))


func test_magias_com_graca_soam_graca() -> void:
	for cls: int in [GameClasses.Id.MAGO, GameClasses.Id.CURADOR, GameClasses.Id.INVOCADOR, GameClasses.Id.VAGANTE_GRACA]:
		check(String(Player.ATTACK_SOUNDS[cls]).begins_with("graca_"), "classe %d" % cls)


func test_carga_ganho_sobe_de_altura_e_avisa_nos_limiares() -> void:
	player.stats.charge = 10.0
	player._cue_charge(0.0)
	eq(_ids(), [&"carga_ganho"])
	check(absf(cues[0][1] - (0.8 + 0.4 * 0.1 - 1.0)) < 0.001, "pitch 0,8 + 0,4 · carga/100")
	cues.clear()
	player.stats.charge = 21.0
	player._cue_charge(18.0)
	eq(_ids(), [&"carga_ganho", &"carga_pronta"], "cruzou 20")
	cues.clear()
	player.stats.charge = 30.0
	player._cue_charge(25.0)
	eq(_ids(), [&"carga_ganho"], "entre 20 e 35, só o estalo")


func test_ilsa_trata_com_som_proprio() -> void:
	check(not player.stats.has_grace())
	player.stats.exposure = 30.0
	player.stats.gold = 1000
	var ilsa: Villager = World.VillagerScene.instantiate()  # o mapa de teste não tem a Ilsa
	ilsa.kind = "curandeira"
	world.villagers.add_child(ilsa, true)
	for v: Villager in world.villagers.get_children():
		if v.kind == "curandeira":
			player.position = v.position + Vector3(0.5, 0, 0)
			v.position = player.position + Vector3(0.5, 0, 0)
			v.set_physics_process(false)
	eq(player.server_treat_exposure(), "")
	check(&"exposicao_tratar" in _ids())
	check(not &"pocao_beber" in _ids(), "nunca a poção")


func test_queimado_levando_dano_ouve_o_zumbido() -> void:
	player.stats.burned = true
	player.server_take_damage(5.0)
	check(&"queima_zumbido" in _ids())
