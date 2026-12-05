extends TestCase
## Ofícios de produção, XP de produção e trava do 50 (story oficios/002; oficios §3.1, §4.1, §5,
## §8 #1, #2, #3, #11).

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
	var nv: Villager = World.VillagerScene.instantiate()  # o mapa de teste não tem todos
	nv.kind = kind
	world.villagers.add_child(nv)
	nv.set_physics_process(false)
	nv.position = player.position + Vector3(0.5, 0, 0)


func test_cinco_oficios_com_a_curva_de_d23() -> void:
	var c: Dictionary = Crafts.fresh()
	for id: String in ["coleta", "pesca", "forja", "alquimia", "construcao"]:
		eq(Crafts.level_of(c, id), 1, id)
	eq(Crafts.xp_to_next(10), 500, "50 × nível")
	Crafts.add_xp(c, Crafts.COLETA, 999999)
	eq(Crafts.level_of(c, Crafts.COLETA), 100, "livre: sem trava")


func test_terceiro_oficio_mestre_nao_passa_do_50() -> void:
	var c: Dictionary = Crafts.fresh()
	c["forja"] = [60, 0]
	c["alquimia"] = [55, 0]
	Crafts.choose_branch(c, "construcao", "acampamento")
	c["construcao"] = [50, 0]
	eq(Crafts.add_xp(c, "construcao", 5000), 0)
	eq(c["construcao"], [50, 0], "nível e XP não mudam")
	eq(Crafts.lock_reason(c, "construcao"), Crafts.LOCK_MASTERS)
	eq(Crafts.lock_text("construcao", Crafts.LOCK_MASTERS), "Já tem dois ofícios mestres.")


func test_sem_ramo_forja_para_no_50_e_destrava_com_o_bruno() -> void:
	player.stats.crafts["forja"] = [49, 0]
	player.craft_xp("forja", 49 * 50 + 3000)
	eq(player.stats.crafts["forja"], [50, 0], "chega ao 50 e para, XP perdida")
	eq(Crafts.lock_reason(player.stats.crafts, "forja"), Crafts.LOCK_BRANCH)
	eq(player.server_choose_branch("forja", "armeiro"), "Procure Ferreiro Bruno.")
	_near("ferreiro")
	eq(player.server_choose_branch("forja", "armeiro"), "")
	eq(player.server_choose_branch("forja", "ferreiro_de_armas"), "O ramo de Forja já foi escolhido.", "definitivo")
	player.craft_xp("forja", 2500)
	eq(Crafts.level_of(player.stats.crafts, "forja"), 51, "passou do 50 sem XP retroativa")


func test_ramo_so_no_nivel_50() -> void:
	_near("ferreiro")
	player.stats.crafts["forja"] = [30, 0]
	eq(player.server_choose_branch("forja", "armeiro"), "O ramo se escolhe no nível 50 de Forja.")


func test_aviso_da_trava_no_maximo_um_por_minuto() -> void:
	player.stats.crafts["forja"] = [50, 0]
	var said: Array = []
	player.notified.connect(func(t: String) -> void: said.append(t))
	player.craft_xp("forja", 10)
	player.craft_xp("forja", 10)
	eq(said.filter(func(t: String) -> bool: return t.begins_with("Escolha o ramo")).size(), 1)


func test_receita_do_ramo_recusada_sem_ramo() -> void:
	var c: Dictionary = Crafts.fresh()
	c["forja"] = [60, 0]
	check(Crafts.can_make(c, "forja", 55).begins_with("Receita do ramo"), "L_rec 55 sem ramo: recusa")
	Crafts.choose_branch(c, "forja", "ferreiro_de_armas")
	eq(Crafts.can_make(c, "forja", 55), "")
	eq(Crafts.can_make(c, "forja", 70), "Precisa de Forja 70.")


func test_xp_de_producao_do_machado_de_sapa() -> void:
	eq(Crafts.production_xp(30, 12, 30), 22, "nível 30: f_dif 0,6")
	eq(Crafts.production_xp(30, 12, 42), 0, "30 acima da receita: 0")
	eq(Crafts.production_xp(30, 12, 22), 37, "até 10 acima: inteira")
