extends TestCase
## Equipamento e armas (D1, D15, D16).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")
const DIR: String = "user://test_equipamento"
const DB: String = DIR + "/world.db"

var world: World
var player: Player


func before_each() -> void:
	_wipe()


func after_each() -> void:
	if world:
		world.queue_free()
		world = null
		await frames(1)
	Session.stop_server()
	_wipe()


func _wipe() -> void:
	for suffix: String in ["", "-wal", "-shm"]:
		if FileAccess.file_exists(DB + suffix):
			DirAccess.remove_absolute(DB + suffix)


func _start_world(db: String = ":memory:") -> void:
	Session.start_server(db)
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	player = world.get_player(1)


func _give(def: String, bonus: Dictionary = {}) -> int:
	var slot: int = player.inventory.first_empty()
	var snap: Array = player.inventory.snapshot()
	player.inventory.slots[slot] = Items.new_gear(def, bonus)
	Session.commit_inventory(player, PackedInt32Array([slot]), snap)
	return slot


func test_comeca_com_porrete_e_cabelo() -> void:
	await _start_world()
	eq(player.equipment.slots[Items.Slot.ARMA]["def"], "porrete")
	eq(player.state["arma"], "porrete", "visual replicado")
	eq(player.state["cabeca"], "", "sem nada na cabeça: cabelo")
	eq(player.attack_power(), GameClasses.attack(GameClasses.Id.VAGANTE, 1) + 2)
	eq(player.equipment_view[Items.Slot.ARMA][0], "porrete", "dono vê o equipamento")


func test_arma_de_outra_classe_e_recusada() -> void:
	await _start_world()
	var slot: int = _give("espada_ferro")
	eq(player.server_equip(slot), "Vagante não usa baioneta e escudo de chapa.")
	eq(player.equipment.slots[Items.Slot.ARMA]["def"], "porrete", "continua com o porrete")


func test_equipar_troca_com_o_que_estava() -> void:
	await _start_world()
	var slot: int = _give("porrete_cravejado")
	eq(player.server_use_item(slot), "", "botão direito equipa")
	eq(player.equipment.slots[Items.Slot.ARMA]["def"], "porrete_cravejado")
	eq(player.inventory.slots[slot]["def"], "porrete", "o antigo foi para o mesmo slot")
	var hat: int = _give("capuz_cacador")
	eq(player.server_equip(hat), "")
	eq(player.state["cabeca"], "capuz_verde", "cabeça visível mudou")
	eq(player.inventory.slots[hat], null, "slot ficou vazio")
	eq(player.defense(), 1)


func test_desequipar_vai_para_o_inventario() -> void:
	await _start_world()
	eq(player.server_unequip(Items.Slot.ARMA, 20), "")
	eq(player.equipment.slots[Items.Slot.ARMA], null)
	eq(player.inventory.slots[20]["def"], "porrete")
	eq(player.state["arma"], "", "sem arma no visual")
	eq(player.attack_power(), GameClasses.attack(GameClasses.Id.VAGANTE, 1))


func test_defesa_reduz_dano_e_gasta_durabilidade() -> void:
	await _start_world()
	player.server_equip(_give("gibao_couro", {"defense": 2}))
	eq(player.defense(), 4, "base 2 + bônus 2")
	var hp: float = player.stats.hp
	player.server_take_damage(7)
	eq(player.stats.hp, hp - 5.0, "7 - 4 × 0,5")
	eq(int(player.equipment.slots[Items.Slot.CORPO]["data"]["dur"]), Items.max_durability("gibao_couro") - 1)
	eq(Player.mitigate(3, 20), 1.0, "mínimo 1")


func test_arma_quebrada_perde_atributos() -> void:
	await _start_world()
	var base: int = player.attack_power()
	player.wear(Items.Slot.ARMA, 10_000)
	eq(int(player.equipment.slots[Items.Slot.ARMA]["data"]["dur"]), 0)
	eq(player.attack_power(), base - 2, "porrete sem atributos")
	check(player.equipment.slots[Items.Slot.ARMA] != null, "continua equipado (não some)")


func test_morrer_desgasta_o_equipamento() -> void:
	await _start_world()
	player.server_take_damage(10_000)
	check(player.stats.is_dead())
	var max_dur: int = Items.max_durability("porrete")
	eq(int(player.equipment.slots[Items.Slot.ARMA]["data"]["dur"]), max_dur - ceili(max_dur * Items.DEATH_WEAR))


func test_evoluir_troca_o_kit() -> void:
	await _start_world()
	player.position = WorldLayout.mestre_position()
	player.server_grant_xp(Progression.total_xp_for_level(Progression.EVOLUTION_LEVEL))
	player.stats.add_gold(Progression.EVOLUTION_PRICE)
	eq(player.server_evolve(GameClasses.Id.GUERREIRO), "")
	eq(player.equipment.slots[Items.Slot.ARMA]["def"], "espada_ferro")
	eq(player.equipment.slots[Items.Slot.CABECA]["def"], "elmo_ferro")
	eq(player.inventory.count("porrete"), 1, "porrete foi para o inventário")
	eq([player.state["arma"], player.state["cabeca"]], ["espada_escudo", "elmo"])


func test_equipamento_sobrevive_a_reiniciar_sem_perder_itens() -> void:
	await _start_world(DB)
	var slot: int = _give("porrete_cravejado", {"attack": 3})
	player.server_equip(slot)  # troca entre contêineres: o porrete volta ao inventário
	player.server_equip(_give("capuz_sombrio"))
	player.wear(Items.Slot.ARMA, 7)
	var inv: Array = player.inventory.to_view()
	var eq_view: Array = player.equipment.to_view()
	world.queue_free()
	world = null
	await frames(1)
	Session.stop_server()
	await _start_world(DB)
	eq(player.equipment.to_view(), eq_view, "equipamento igual")
	eq(player.inventory.to_view(), inv, "inventário igual (nada sumiu na troca)")
	eq(player.attack_power(), GameClasses.attack(GameClasses.Id.VAGANTE, 1) + 5 + 3)


func test_drop_raro_tem_raridade_e_feitios() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in 20:
		var it: Dictionary = Items.roll_rare_gear(rng)
		check(Items.is_gear(it["def"]), "é equipamento")
		eq(int(Items.gear(it["def"])["tier"]), 1, "tier 1")
		var rar: String = it["data"]["rar"]
		eq(it["data"].get("feitios", []).size(), int(Items.feitios_data()["raridade"]["feitios"][rar]), "feitios da raridade")
		check(not it["data"].has("bonus"), "sem bônus antigo (itens §3.3)")


func test_migracao_da_o_kit_a_quem_ja_existia() -> void:
	var s := Store.new()
	s.open(DB)
	var acc: int = s.create_account("antigo", PackedByteArray([1]), PackedByteArray([1]), 1)
	var data: Dictionary = {"class_id": GameClasses.Id.ARQUEIRO, "level": 12, "xp": 0, "hp": 100.0,
		"mana": 0.0, "stamina": 50.0, "pos_x": 10.0, "pos_z": 10.0}
	var char_id: int = s.create_character(acc, "antigo", data)
	s._db.query("DELETE FROM item")
	for col: String in ["gold", "appearance_json", "customized", "skills_json", "skill_bar_json", "exposure", "burned", "crafts_json", "charge", "pet_json", "quests_json"]:  # volta ao formato da versão 2
		s._db.query("ALTER TABLE character DROP COLUMN %s" % col)
	s._db.query("ALTER TABLE item DROP COLUMN expires_at")  # migração 13
	s._db.query("UPDATE schema_version SET version = 2")
	s.close()
	s = Store.new()
	eq(s.open(DB), OK)
	var eq_rows: Array = s.load_items(char_id, Store.EQUIPMENT)
	eq(eq_rows.map(func(r: Dictionary) -> String: return r["def"]), ["arco_curto", "capuz_cacador"])
	s.close()


func test_todo_tipo_de_arma_permitido_tem_camada_e_item() -> void:
	var types: Dictionary = {}
	for id: int in GameClasses.WEAPONS:
		for t: String in GameClasses.WEAPONS[id]:
			types[t] = true
	for t: String in types:
		for sex: String in ["m", "f"]:
			check(ResourceLoader.exists(Player.LAYER_DIR + "arma/%s_%s.png" % [t, sex]), "camada %s_%s" % [t, sex])
		var has_item: bool = false
		for def: String in Items.GEAR:
			has_item = has_item or Items.gear(def).get("weapon", "") == t
		check(has_item, "existe item do tipo %s" % t)


func test_itens_tem_icone() -> void:
	var missing: Array = []
	for def: String in Items.DEFS:
		if Items.icon(def) == null:
			missing.append(def)
	eq(missing, [], "todos os itens têm ícone (moedas inclusive)")


func test_guerreiro_equipa_machado() -> void:
	await _start_world()
	player.stats.class_id = GameClasses.Id.GUERREIRO
	eq(player.server_equip(_give("machado_ferro")), "")
	eq(player.state["arma"], "machado")
