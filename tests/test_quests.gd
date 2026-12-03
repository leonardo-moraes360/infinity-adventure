extends TestCase
## Missões (D26): aceitar com G no aldeão, contar abates, entregar itens, recompensa,
## cadeia (missão anterior) e gravação.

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


func after_each() -> void:
	world.queue_free()
	await frames(1)
	Session.stop_server()


func test_disponiveis_respeitam_nivel_e_cadeia() -> void:
	var q: Dictionary = {}
	eq(Quests.available(q, "ferreiro", 1), ["lenha_forja"])
	eq(Quests.available(q, "camponesa", 1), [], "galinheiro pede nível 2")
	eq(Quests.available(q, "guarda", 9), [], "Cinzento pede o galinheiro antes")
	q["galinheiro_marta"] = {"state": Quests.DONE, "count": 3}
	eq(Quests.available(q, "guarda", 5), ["rastros_cinzento"])


func test_textos_sem_termos_modernos() -> void:
	for id: String in Quests.DEFS:
		var t: String = (Quests.DEFS[id]["text"] + Quests.DEFS[id]["done_text"]).to_lower()
		for bad: String in ["engenharia", "física", "ciência"]:
			check(not t.contains(bad), "%s sem '%s'" % [id, bad])


func test_entregar_madeira_ao_ferreiro() -> void:
	_near("ferreiro")
	eq(player.server_quest_talk("ferreiro"), "", "aceitou")
	eq(Quests.state_of(player.stats.quests, "lenha_forja"), Quests.ACTIVE)
	player._publish_state()
	eq(player.state["missoes"], ["Lenha para a forja: Madeira 0/5"])
	player.server_give_item("madeira", 5)
	player._publish_state()
	check("ferreiro" in player.state["missao_npc"], "pronta para entregar")
	var gold: int = player.stats.gold
	eq(player.server_quest_talk("ferreiro"), "")
	eq(Quests.state_of(player.stats.quests, "lenha_forja"), Quests.DONE)
	eq(player.inventory.count("madeira"), 0, "entregou a madeira")
	eq(player.stats.gold, gold + 20)
	eq(player.server_quest_talk("ferreiro"), "nada", "não repete")


func test_matar_lobos_para_a_marta() -> void:
	player.stats.level = 2
	_near("camponesa")
	eq(player.server_quest_talk("camponesa"), "")
	var wolf: Wolf = tree.get_nodes_in_group("wolves")[0]
	for i: int in 3:
		player.server_on_kill(wolf)
	eq(player.stats.quests["galinheiro_marta"]["count"], 3)
	player.server_on_kill(wolf)
	eq(player.stats.quests["galinheiro_marta"]["count"], 3, "não passa do pedido")
	var potions: int = player.inventory.count("pocao_vida")
	eq(player.server_quest_talk("camponesa"), "")
	eq(player.inventory.count("pocao_vida"), potions + 2)


func test_missoes_gravam() -> void:
	var s := CharacterStats.new()
	s.quests = {"lenha_forja": {"state": Quests.ACTIVE, "count": 0}, "inventada": {"state": Quests.DONE}}
	var t := CharacterStats.new()
	t.apply_save(s.to_save())
	eq(t.quests, {"lenha_forja": {"state": Quests.ACTIVE, "count": 0}})


func _near(kind: String) -> void:
	for v: Villager in tree.get_nodes_in_group("villagers"):
		if v.kind == kind:
			player.position = v.position + Vector3(0.5, 0, 0)
			v.position = player.position + Vector3(0.5, 0, 0)
