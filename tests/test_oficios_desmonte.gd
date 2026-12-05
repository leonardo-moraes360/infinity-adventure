extends TestCase
## Desmonte, refundir e produção na economia (story oficios/005; oficios §3.8, §4.8, §5, §8 #13, #14).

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
	player._last_combat = -1000.0
	player.stats.gold = 100
	var p: Vector2 = Recipes.station_point("forja")
	player.position = Vector3(p.x, 0.0, p.y)


func after_each() -> void:
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _tick(seconds: float) -> void:
	for i: int in roundi(seconds * 20.0):
		player._tick_gather(0.05)


## Elmo com a durabilidade na fração `ratio` da máxima, no inventário; devolve o slot.
func _helm(ratio: float, extra: Dictionary = {}) -> int:
	var data: Dictionary = Items.new_gear("elmo_ferro")["data"]
	data.merge(extra, true)
	data["dur"] = roundi(Items.max_durability_of({"def": "elmo_ferro", "data": data}) * ratio)
	player.inventory.add("elmo_ferro", 1, data)
	for i: int in player.inventory.slots.size():
		var it: Variant = player.inventory.slots[i]
		if it != null and it["def"] == "elmo_ferro":
			return i
	return -1


func test_elmo_gasto_devolve_2_e_avariado_1() -> void:
	var gasto: Dictionary = {"def": "elmo_ferro", "data": {"dur": 0}}
	gasto["data"]["dur"] = roundi(Items.max_durability_of(gasto) * 0.6)
	eq(Recipes.dismantle_return(gasto), [["barra_ferro", 2]], "Gasto: 2, começando pelas barras (maior V)")
	var avariado: Dictionary = {"def": "elmo_ferro", "data": {"dur": 0}}
	avariado["data"]["dur"] = roundi(Items.max_durability_of(avariado) * 0.2)
	eq(Recipes.dismantle_return(avariado), [["barra_ferro", 1]], "Avariado: 1")


func test_drop_sem_receita_vira_sucata_por_slot() -> void:
	var sword: Dictionary = {"def": "espada_ferro", "data": {"dur": Items.max_durability("espada_ferro")}}
	eq(Recipes.dismantle_return(sword), [["sucata_trincheira", 1]], "arma tier 1: 3 sucatas × 0,5")
	var mail: Dictionary = {"def": "porrete_cravejado", "data": {"dur": Items.max_durability("porrete_cravejado")}}
	eq(Recipes.dismantle_return(mail), [["sucata_trincheira", 3]], "arma tier 2: 6 × 0,5")


func test_desmontar_na_forja_canaliza_e_cobra() -> void:
	var slot: int = _helm(1.0, {"feitios": [{"id": "robusta", "v": 8}]})
	eq(player.server_dismantle(slot), "")
	_tick(2.9)
	eq(player.inventory.count("elmo_ferro"), 1, "só sai ao concluir")
	_tick(0.2)
	eq(player.inventory.count("elmo_ferro"), 0)
	eq(player.inventory.count("barra_ferro"), 2, "Novo: 2 de 4 insumos")
	eq(player.stats.gold, 97, "taxa da estação")
	check(player.stats.crafts["forja"][1] > 0, "XP de desmonte")


func test_desmontar_cancela_ao_andar() -> void:
	var slot: int = _helm(1.0)
	eq(player.server_dismantle(slot), "")
	player.moving = true
	_tick(0.1)
	player.moving = false
	_tick(3.0)
	eq(player.inventory.count("elmo_ferro"), 1, "andou: a peça fica")


func test_reliquia_pede_confirmacao_e_vale_material_especial() -> void:
	var slot: int = _helm(1.0, {"reliquia": "baioneta_3o_batalhao"})
	eq(player.server_dismantle(slot), "Relíquia: confirme de novo para desmontar (a peça some).")
	eq(player.server_dismantle(slot, true), "")
	_tick(3.1)
	check(player._relic_bonus, "o próximo equipamento feito ganha +15 de material")


func test_so_na_forja_e_so_equipamento() -> void:
	var slot: int = _helm(1.0)
	player.position += Vector3(30, 0, 0)
	eq(player.server_dismantle(slot), "Desmonte na forja.")
	var p: Vector2 = Recipes.station_point("forja")
	player.position = Vector3(p.x, 0.0, p.y)
	player.inventory.add("madeira", 1)
	for i: int in player.inventory.slots.size():
		var it: Variant = player.inventory.slots[i]
		if it != null and it["def"] == "madeira":
			eq(player.server_dismantle(i), "Só equipamento se desmonta.")


func test_refundir_nunca_rende_ouro() -> void:
	eq(Economy.sale({"barra_ferro": 1}, {})["gold"], 3, "1 barra (V 12): 3")
	eq(Economy.sale({"sucata_trincheira": 1}, {})["gold"], 1, "1 sucata (V 4): 1")
	for n: int in [1, 4, 10]:
		eq(Economy.sale({"barra_ferro": n}, {})["gold"], Economy.sale({"sucata_trincheira": 3 * n}, {})["gold"], "N = %d" % n)
	eq([Economy.sale({"barra_ferro": 1}, {})["gold"], Economy.sale({"barra_ferro": 4}, {})["gold"],
		Economy.sale({"barra_ferro": 10}, {})["gold"]], [3, 12, 30])


func test_item_feito_nao_se_vende_ao_otavio() -> void:
	for def: String in ["elmo_ferro", "foice", "pocao_vida"]:
		check(not Economy.sellable(def), "%s não se vende" % def)
