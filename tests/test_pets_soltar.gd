extends TestCase
## Painel do pet e soltar (story pets/007; pets §3.1, §3.8, §3.9, §8 #13).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")

var world: World
var player: Player


func before_each() -> void:
	Session.start_server(":memory:")
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	player = world.get_player(1)
	player.set_physics_process(false)
	player.stats.pet = Pets.sanitize({"species": "lobo", "level": 3, "bond": 30, "name": "Trinca"})
	player.server_spawn_pet()
	player.pet_node.set_physics_process(false)


func after_each() -> void:
	world.queue_free()
	await frames(1)
	Session.stop_server()


func test_estado_do_painel() -> void:
	player._publish_state()
	var p: Dictionary = player.state["pet_painel"]
	eq(p["nome"], "Trinca")
	eq(p["nivel"], 3)
	eq(p["vida_max"], Pets.max_hp("lobo", 3))
	eq(p["vinculo"], "Manso", "faixa como palavra")
	check(p.has("fome") and p.has("dieta"), "fome visível")


func test_soltar_apaga_o_pet_e_ele_some_na_mata() -> void:
	var node: Pet = player.pet_node
	var start: Vector3 = node.position
	eq(player.server_release_pet(), "")
	check(player.stats.pet.is_empty(), "pet_json apagado")
	check(player.pet_node == null, "sem nó de pet no dono (%s)" % str(player.pet_node))
	for i: int in 20:
		node._server_tick(0.1)
	check(node.position.distance_to(start) > 5.0, "andou ~6 m para longe")
	for i: int in 20:
		if is_instance_valid(node):
			node._server_tick(0.1)
	await frames(1)
	check(not is_instance_valid(node), "sumiu (não vira bicho selvagem)")
	player._publish_state()
	check(not player.state.has("pet_painel"))


func test_mesma_especie_so_depois_de_5_min() -> void:
	player.server_release_pet()
	var solto: Dictionary = player.stats.story["pet_solto"]
	var now: float = float(solto["at"])
	check(Pets.tame_wait("lobo", solto, now + 10.0).begins_with("Você soltou um lobo há pouco"), "lobo antes de 5 min: falha")
	eq(Pets.tame_wait("javali", solto, now + 10.0), "", "outra espécie: na hora")
	eq(Pets.tame_wait("lobo", solto, now + 301.0), "", "depois de 5 min, vale")
	var back: Dictionary = Quests.sanitize_state(JSON.parse_string(JSON.stringify(Quests.pack_state(player.stats.quests, player.stats.story))))
	eq(back["story"]["pet_solto"]["species"], "lobo", "a espera grava")
