extends TestCase
## Vista da janela de ofício e oferta do ramo (story oficios/007; oficios §3.1, §3.3).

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
	player.stats.gold = 50


func after_each() -> void:
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _at(station: String) -> void:
	var p: Vector2 = Recipes.station_point(station)
	player.position = Vector3(p.x, 0.0, p.y)


func _row(view: Dictionary, id: String) -> Dictionary:
	for r: Dictionary in view["receitas"]:
		if r["id"] == id:
			return r
	return {}


func test_vista_da_forja_com_cinza_e_motivo() -> void:
	eq(player.server_station_view(), {}, "longe de estação: nada")
	_at("forja")
	player.inventory.add("sucata_trincheira", 3)
	var v: Dictionary = player.server_station_view()
	eq(v["estacao"], "forja")
	eq(v["taxa"], 3)
	var bar: Dictionary = _row(v, "barra_ferro")
	check(bool(bar["pode"]) and not bool(bar["cinza"]), "barra: pode fazer")
	eq(bar["insumos"], [["sucata_trincheira", 3, 3]], "tem/precisa")
	var elmo: Dictionary = _row(v, "elmo_ferro")
	check(bool(elmo["cinza"]), "elmo acima do nível: cinza")
	eq(elmo["motivo"], "Precisa de Forja 10.")
	check(not bool(_row(v, "machado_lenhador")["pode"]), "sem barra: não pode")
	var circ: Dictionary = _row(v, "circuito_vaso")
	check(circ.is_empty(), "circuito é da Oficina, não da forja")


func test_nucleo_mostra_so_as_plantas_que_servem() -> void:
	_at("estufa")
	player.inventory.add("erva", 2)
	player.inventory.add("resina_pinheiro", 2)
	var r: Dictionary = _row(player.server_station_view(), "pocao_vida")
	eq(r["nucleo"]["qualidade"], "ardor")
	eq(r["nucleo"]["opcoes"], [["erva", 2]], "resina (Fixidez) não aparece")


func test_forja_lista_o_que_da_para_desmontar() -> void:
	_at("forja")
	player.inventory.add("elmo_ferro", 1, Items.new_gear("elmo_ferro")["data"])
	var parts: Array = player.server_station_view()["desmontar"]
	eq(parts.size(), 1)
	eq(parts[0][2], ["2 × Barra de ferro"])


func test_treinador_oferece_o_ramo_no_50() -> void:
	var bruno: Villager = World.VillagerScene.instantiate()
	bruno.kind = "ferreiro"
	world.villagers.add_child(bruno)
	check(player.npc_offers(bruno).filter(func(o: Variant) -> bool: return o is Array).is_empty(), "antes do 50, nada")
	player.stats.crafts["forja"] = [50, 0]
	var opts: Array = player.npc_offers(bruno).filter(func(o: Variant) -> bool: return o is Array)
	eq(opts.map(func(o: Array) -> String: return o[0]), ["ramo:forja:armeiro", "ramo:forja:ferreiro_de_armas"])
	check(bool(opts[0][2]), "avisa que não tem volta")
	player._publish_state()
	eq(player.state["trava"], ["Forja 50: Escolha o ramo com Ferreiro Bruno."], "o HUD mostra a trava")
