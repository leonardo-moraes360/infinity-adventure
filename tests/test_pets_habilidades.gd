extends TestCase
## Passiva e ativa por espécie (story pets/004; pets §3.4, F8, §8 #12).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")

var world: World
var player: Player
var pet: Pet


func before_each() -> void:
	Session.start_server(":memory:")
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
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _pet(species: String, level: int) -> void:
	player.stats.pet = Pets.sanitize({"species": species, "level": level, "bond": 60})
	player.server_spawn_pet()
	pet = player.pet_node
	pet.set_physics_process(false)


func _tick(seconds: float) -> void:
	for i: int in roundi(seconds * 10.0):
		pet._server_tick(0.1)


func _wolf_at(offset: Vector3) -> Wolf:
	var w: Wolf = World.WolfScene.instantiate()
	w.position = player.position + offset
	w.respawns = false
	world.monsters.add_child(w)
	w.set_physics_process(false)
	w.set_level(15)  # aguenta as mordidas do teste
	return w


func test_bote_no_tendao_so_no_nivel_8() -> void:
	_pet("lobo", 7)
	var w: Wolf = _wolf_at(Vector3(1.0, 0, 0))
	pet.position = w.position + Vector3(-0.8, 0, 0)
	pet.command("ataca", w)
	_tick(0.2)
	check(not w.status.has(StatusEffects.Kind.LENTO), "nível 7: mordida comum")
	player.pet_node.queue_free()
	await frames(1)
	player.pet_node = null
	_pet("lobo", 8)
	pet.position = w.position + Vector3(-0.8, 0, 0)
	pet.command("ataca", w)
	_tick(0.2)
	check(w.status.has(StatusEffects.Kind.LENTO), "nível 8: Lento")
	check(pet._active_cd > 11.0, "recarga de 12 s")


func test_investida_do_javali_desequilibra_e_da_brecha() -> void:
	_pet("javali", 8)
	var w: Wolf = _wolf_at(Vector3(1.0, 0, 0))
	pet.position = w.position + Vector3(-0.8, 0, 0)
	var start: Vector3 = w.position
	pet.command("ataca", w)
	_tick(0.1)
	check(pet._charge_left > 0.0, "preparo de 0,6 s")
	check(not w.status.has(StatusEffects.Kind.DESEQUILIBRADO), "ainda no preparo")
	_tick(0.7)
	check(w.status.has(StatusEffects.Kind.DESEQUILIBRADO), "Desequilibrado 1,5 s")
	check(w.motion.active() or w.position.distance_to(start) > 0.1, "empurrado")
	check(pet._active_cd > 8.0, "recarga de 10 s")
	var a: Dictionary = Pets.ability("javali")["ativa"]
	eq([float(a["preparo_s"]), float(a["empurrao"]), float(a["desequilibrado_s"]), float(a["recarga"])], [0.6, 1.5, 1.5, 10.0])


func test_couro_grosso_e_lombo_de_carga() -> void:
	eq(Pets.max_hp("javali", 1), 56, "vida ×1,4")
	eq(Pets.damage_taken("javali", 10.0), 8, "dano ×0,8")
	var base: float = player.max_carry()
	player.stats.pet = Pets.new_pet("veado")
	eq(player.max_carry(), base + 10.0, "veado: +5 de D25 e +5 do Lombo")
	player.stats.pet = Pets.new_pet("lobo")
	eq(player.max_carry(), base + 5.0)


func test_faro_marca_animal_dormindo_a_10_m() -> void:
	_pet("lobo", 1)
	var a: Animal = World.AnimalScene.instantiate()
	a.species = "coelho"
	a.position = pet.position + Vector3(6, 0, 0)
	world.monsters.add_child(a)
	a.set_physics_process(false)
	a._mood["asleep"] = true
	var far: Animal = World.AnimalScene.instantiate()
	far.species = "coelho"
	far.position = pet.position + Vector3(14, 0, 0)
	world.monsters.add_child(far)
	far.set_physics_process(false)
	far._mood["asleep"] = true
	_tick(1.1)
	check(String(a.name) in pet.faro, "dormindo a 6 m: marcado")
	check(not String(far.name) in pet.faro, "a 14 m: não")


func test_sentinela_avisa_hostil_atras_do_dono() -> void:
	_pet("veado", 8)
	player._facing_vec = Vector3(1, 0, 0)
	var said: Array = []
	player.notified.connect(func(t: String) -> void: said.append(t))
	_wolf_at(Vector3(-6, 0, 0))
	var seq: int = pet.alert_seq
	_tick(1.1)
	eq(pet.alert_seq, seq + 1, "bufou")
	check(pet.alert_dir.x < -0.9, "seta para oeste")
	check(said.any(func(t: String) -> bool: return t.contains("perigo a oeste")), str(said))
	_tick(2.0)
	eq(pet.alert_seq, seq + 1, "recarga de 15 s")


func test_com_fome_zero_nao_usa_ativa() -> void:
	_pet("lobo", 8)
	player.stats.pet["hunger"] = 0.0
	var w: Wolf = _wolf_at(Vector3(1.0, 0, 0))
	pet.position = w.position + Vector3(-0.8, 0, 0)
	pet.command("ataca", w)
	_tick(0.2)
	check(not w.status.has(StatusEffects.Kind.LENTO), "faminto: sem Bote")
