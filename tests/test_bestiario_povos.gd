extends TestCase
## Povos: acampamento, rendição e execução (story bestiario/005; bestiário §3.8 V5, §4, §5,
## §8 #9, #12).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")
const FolkScene: PackedScene = preload("res://scenes/entities/folk.tscn")

var world: World
var player: Player
var _n: int = 0


func before_each() -> void:
	Session.start_server(":memory:")
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	player = world.get_player(1)
	player.set_physics_process(false)
	Folk.camps.clear()
	player.position += Vector3(40, 0, 0)  # longe dos aldeões (sem testemunha da vila)
	for m: Node in world.monsters.get_children():
		m.set_physics_process(false)


func after_each() -> void:
	Folk.camps.clear()
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _goblin(camp: String = "covil") -> Folk:
	var f: Folk = FolkScene.instantiate()
	_n += 1
	f.name = "Goblin%d" % _n
	f.camp = camp
	f.position = player.position + Vector3(1, 0, 0)
	f.home = player.position + Vector3(8, 0, 0)
	world.monsters.add_child(f, true)
	f.set_physics_process(false)
	return f


func _down(f: Folk) -> bool:
	return f.server_take_damage(9999, player)


func test_povos_fora_das_tabelas_de_spawn() -> void:
	for sp: String in ["bruxa", "goblin", "orc", "goblins", "orcs", "espinho"]:
		check(not SpawnTables.SPECIES_CAT.has(sp), "%s não é espécie de spawn" % sp)


func test_rende_ajoelha_imune_e_sai_dos_alvos() -> void:
	var f: Folk = _goblin()
	var xp: int = player.stats.xp
	check(not _down(f), "não morre: se rende")
	check(f.kneeling)
	check(not f.is_in_group("targets"), "saiu de targets")
	check(player.stats.xp > xp or player.stats.level > 1, "a XP sai na derrota")
	var hp: int = f.hp
	check(not f.server_take_damage(9999, player), "golpe comum ou pesado não executa")
	eq(f.hp, hp)
	eq(player.server_surrender_view(f)["opcoes"].size(), 2, "a caixa abre para quem feriu")


func test_sem_escolha_em_20_s_poupa_com_tributo_e_alerta() -> void:
	var f: Folk = _goblin()
	_down(f)
	for i: int in 199:
		f.server_tick(0.1)
	check(f.kneeling, "ainda esperando")
	f.server_tick(0.2)
	await frames(1)
	eq(f.surrender.outcome, Surrender.OMIT, "omissão = poupar")
	check(Folk.camps["covil"]["alert"], "o acampamento fica em alerta")
	var gold: GroundItem = null
	for n: Node in tree.get_nodes_in_group("ground_items"):
		if (n as GroundItem).def == Items.GOLD or (n as GroundItem).def == "couro":
			gold = n
	check(gold != null, "tributo no chão")


func test_quem_feriu_longe_poupa() -> void:
	var f: Folk = _goblin()
	_down(f)
	player.position += Vector3(14, 0, 0)
	f.server_tick(0.1)
	eq(f.surrender.outcome, Surrender.OMIT, "a mais de 12 tiles: conta como poupar")


func test_executar_solta_corpo_e_objeto_e_tira_reputacao() -> void:
	player.stats.story["rep"]["goblins"] = 100
	var vila: int = int(player.stats.story["rep"]["vila"])
	var f: Folk = _goblin()
	_down(f)
	eq(player.server_surrender_answer(f, Surrender.EXECUTE), "")
	await frames(1)
	eq(int(player.stats.story["rep"]["goblins"]), 70)
	eq(int(player.stats.story["rep"]["vila"]), vila, "sem testemunha da vila, a vila não muda")
	var obj: bool = false
	for n: Node in tree.get_nodes_in_group("ground_items"):
		obj = obj or (n as GroundItem).def == "presa_rendido"
	check(obj, "objeto pessoal")
	eq(int(Folk.camps["covil"]["executions"]), 1)


func test_tres_execucoes_e_o_quarto_luta_ate_a_morte() -> void:
	for i: int in 3:
		var f: Folk = _goblin()
		_down(f)
		player.server_surrender_answer(f, Surrender.EXECUTE)
	var last: Folk = _goblin()
	check(not last.surrenders(), "o acampamento parou de se render")
	check(_down(last), "morre lutando")
