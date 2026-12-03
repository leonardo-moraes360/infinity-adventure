extends TestCase
## Circuitos e Carga dos sem Graça (D24): Carga por abate e cristal, encaixe limitado,
## circuito gasta Carga e soma Exposição, quem tem Graça não usa.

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


func test_carga_so_para_sem_graca() -> void:
	var s := CharacterStats.new()
	eq(s.max_charge(), int(Circuits.MAX_CHARGE))
	eq(s.add_charge(500.0), Circuits.MAX_CHARGE, "não passa do máximo")
	var g := CharacterStats.new()
	g.choose_birth(true)
	eq(g.max_charge(), 0)
	eq(g.add_charge(10.0), 0.0, "com Graça não absorve")


func test_carga_grava_e_volta() -> void:
	var s := CharacterStats.new()
	s.add_charge(42.0)
	var t := CharacterStats.new()
	t.apply_save(s.to_save())
	eq(t.charge, 42.0)
	eq(t.to_dict()["carga"], 42)


func test_encaixar_e_usar_circuito() -> void:
	var slot: int = _give("circuito_lamina")
	eq(player.server_use_item(slot), "", "encaixou")
	eq(int(player.stats.skills.get("circuito_lamina", 0)), 1)
	var bar: int = player.stats.skill_bar.find("circuito_lamina")
	check(bar >= 0, "foi para a barra")
	var wolf: Wolf = tree.get_nodes_in_group("wolves")[0]
	wolf.position = player.position + Vector3(1.0, 0, 0)
	eq(player.server_cast(bar, Vector2(1, 0)), "Carga insuficiente. Abata criaturas ou use um cristal.")
	player.stats.add_charge(30.0)
	var stamina: float = player.stats.stamina
	eq(player.server_cast(bar, Vector2(1, 0)), "")
	act(player)
	eq(player.stats.charge, 10.0, "gastou 20 de Carga")
	eq(player.stats.stamina, stamina, "não gastou estamina")
	eq(player.stats.exposure, Circuits.EXPOSURE_PER_USE, "conduzir sem teia soma Exposição")
	check(wolf.hp < Wolf.MAX_HP, "acertou")


func test_encaixes_limitados_pelo_nivel() -> void:
	eq(player.server_use_item(_give("circuito_lamina")), "")
	var second: int = _give("circuito_vaso")
	eq(player.server_use_item(second), "Sem encaixe livre (1). O segundo abre no nível 15.")
	player.server_grant_xp(Progression.total_xp_for_level(Circuits.SECOND_SLOT_LEVEL))
	eq(player.server_use_item(second), "")
	eq(Circuits.fitted(player.stats.skills).size(), 2)


func test_refazer_pontos_mantem_o_circuito() -> void:
	eq(player.server_use_item(_give("circuito_lamina")), "")
	player.stats.reset_skills()
	eq(int(player.stats.skills.get("circuito_lamina", 0)), 1, "continua encaixado")
	check(player.stats.skill_bar.has("circuito_lamina"), "volta para a barra")


func test_cristal_recarrega() -> void:
	var slot: int = _give(Circuits.CRYSTAL)
	eq(player.server_use_item(slot), "")
	eq(player.stats.charge, Circuits.CRYSTAL_CHARGE)
	eq(player.inventory.count(Circuits.CRYSTAL), 0, "cristal consumido")


func test_abate_da_carga() -> void:
	var wolf: Wolf = tree.get_nodes_in_group("wolves")[0]
	player.server_on_kill(wolf)
	eq(player.stats.charge, Circuits.KILL_CHARGE)


func test_com_graca_nao_encaixa() -> void:
	player.stats.choose_birth(true)
	var slot: int = _give("circuito_lamina")
	check(player.server_use_item(slot).begins_with("Quem nasceu com Graça"), "recusou")
	eq(player.inventory.count("circuito_lamina"), 1, "item ficou")


func _give(def: String) -> int:
	player.server_give_item(def, 1)
	for i: int in player.inventory.slots.size():
		var it: Variant = player.inventory.slots[i]
		if it != null and it["def"] == def:
			return i
	return -1
