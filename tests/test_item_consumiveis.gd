extends TestCase
## Consumíveis novos (story itens/007; itens §3.9, §3.5).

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
	player.position = WorldLayout.spawn_point()
	player._last_combat = -1000.0


func after_each() -> void:
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _give(def: String, data: Dictionary = {}) -> int:
	player.inventory.add(def, 1, data)
	for i: int in player.inventory.slots.size():
		var it: Variant = player.inventory.slots[i]
		if it != null and it["def"] == def:
			return i
	return -1


func _tick(seconds: float) -> void:
	for i: int in roundi(seconds * 20.0):
		player._server_tick(0.05)


func test_dados_e_itens_existem() -> void:
	for def: String in ["unguento_resina", "carne_assada", "peixe_brasa", "atadura_couro"]:
		check(Items.exists(def), "%s no catálogo" % def)
		check(not Items.consumable(def).is_empty(), "%s tem efeito em dados" % def)
		check(Items.icon(def) != null, "%s tem ícone" % def)


func test_carne_assada_cura_fora_de_combate() -> void:
	var regen: float = GameClasses.HP_REGEN  # regeneração natural, à parte
	player.stats.hp = 10
	eq(player.server_use_item(_give("carne_assada")), "")
	_tick(5.0)
	check(absf(player.stats.hp - (10.0 + 5.0 * (2.0 + regen))) < 0.6, "≈ +2 vida/s além da natural (%.1f)" % player.stats.hp)
	player._last_combat = player._now()  # entrou em combate
	var hp: float = player.stats.hp
	_tick(2.0)
	check(absf(player.stats.hp - (hp + 2.0 * regen)) < 0.3, "parou ao entrar em combate")


func test_atadura_canaliza_e_cura_so_no_fim() -> void:
	var regen: float = GameClasses.HP_REGEN
	player.stats.hp = 10
	var slot: int = _give("atadura_couro")
	eq(player.server_use_item(slot), "")
	_tick(1.5)
	check(absf(player.stats.hp - (10.0 + 1.5 * regen)) < 0.2, "ainda canalizando: só a natural")
	eq(player.inventory.count("atadura_couro"), 1, "não gastou ainda")
	_tick(1.6)
	check(absf(player.stats.hp - (40.0 + 3.1 * regen)) < 0.2, "curou 30 (%.1f)" % player.stats.hp)
	eq(player.inventory.count("atadura_couro"), 0, "gastou no fim")


func test_atadura_interrompida_por_dano_nao_gasta() -> void:
	player.stats.hp = 50
	eq(player.server_use_item(_give("atadura_couro")), "")
	_tick(1.0)
	player.server_take_damage(5.0)
	_tick(3.0)
	eq(player.inventory.count("atadura_couro"), 1, "dano interrompe sem gastar")
	check(player.stats.hp < 50.0, "não curou")


func test_unguento_segura_30_por_cento_da_exposicao() -> void:
	player.stats.class_id = GameClasses.Id.VAGANTE
	eq(player.server_use_item(_give("unguento_resina")), "")
	var before: float = player.stats.exposure
	player.stats.spend_charge(0.0)
	var raw: float = player.stats.exposure - before
	player.stats._set_exposure(before)
	player._unguento_refund(before) # nada a devolver
	player.stats.spend_charge(0.0)
	player._unguento_refund(before)
	check(is_equal_approx(player.stats.exposure - before, raw * 0.7), "−30% de Exposição ganha")
	_tick(1.0)
	check(player._unguento_left > 590.0, "dura 10 min")


func test_grau_multiplica_a_pocao() -> void:
	player.stats.hp = 10
	player.stats.potion_cooldown = 0.0
	var slot: int = _give("pocao_vida", {"q": 70})  # Bom
	while player.inventory.slots[slot]["data"].get("q", -1) != 70:
		slot += 1
	eq(player.server_use_item(slot), "")
	eq(player.stats.hp, 10.0 + 55.0, "poção Boa cura 55")
