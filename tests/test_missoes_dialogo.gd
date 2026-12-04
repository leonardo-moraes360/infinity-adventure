extends TestCase
## Oferta, recusa e escolha na caixa (story missoes/004; missoes §3.4).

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


func after_each() -> void:
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _near(kind: String) -> void:
	for v: Villager in world.villagers.get_children():
		if v.kind == kind:
			v.set_physics_process(false)
			player.position = v.position + Vector3(0.5, 0, 0)
			v.position = player.position + Vector3(0.5, 0, 0)
			return
	var nv: Villager = World.VillagerScene.instantiate()  # o mapa de teste não tem todos
	nv.kind = kind
	world.villagers.add_child(nv)
	nv.set_physics_process(false)
	nv.position = player.position + Vector3(0.5, 0, 0)


func test_oferta_tem_aceitar_e_agora_nao_e_recusar_mantem() -> void:
	_near("ferreiro")
	var view: Dictionary = player.server_quest_view("ferreiro")
	eq(view["opcoes"].map(func(o: Array) -> String: return o[1]), ["Aceitar", "Agora não"])
	player.server_quest_answer("ferreiro", "recusar")
	eq(player.server_quest_view("ferreiro")["opcoes"].size(), 2, "recusar mantém a oferta")
	player.server_quest_answer("ferreiro", view["opcoes"][0][0])
	eq(Quests.state_of(player.stats.quests, "lenha_forja"), Quests.ACTIVE, "aceitou")


func test_escolha_grava_flag_e_reputacao_e_sobrevive_ao_save() -> void:
	player.stats.quests["carta_filho_marta"] = {"state": Quests.ACTIVE, "passo": 2, "count": 0, "escolhas": {}}
	player.stats.story["rep"]["vila"] = 100
	_near("camponesa")
	var view: Dictionary = player.server_quest_view("camponesa")
	var opts: Array = view["opcoes"]
	eq(opts.size(), 3, "2 escolhas + 1 de sabor")
	check(bool(opts[0][2]) and not bool(opts[2][2]), "escolha avisa 'Isso não tem volta', sabor não")
	var sabor: Dictionary = player.server_quest_answer("camponesa", opts[2][0])
	check(String(sabor["texto"]).begins_with("Marta: Teimoso"), "sabor fala e volta")
	eq(Quests.state_of(player.stats.quests, "carta_filho_marta"), Quests.ACTIVE, "sabor não fecha")
	player.server_quest_answer("camponesa", opts[0][0])
	eq(Quests.state_of(player.stats.quests, "carta_filho_marta"), Quests.DONE, "escolha conclui")
	check("carta_verdade" in player.stats.story["flags"], "flag gravada")
	eq(player.stats.story["rep"]["vila"], 140, "Vila +40")
	var back := CharacterStats.new()
	back.apply_save(player.stats.to_save())
	check("carta_verdade" in back.story["flags"], "sobrevive a relogar")
	eq(back.quests["carta_filho_marta"]["escolhas"]["2"], 0, "escolha registrada")
