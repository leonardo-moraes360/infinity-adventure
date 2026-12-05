extends TestCase
## Recompensa por nascimento e rendição (story missoes/007; missoes §3.7, §3.9; npcs §4).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")

var world: World
var player: Player
var _fakes: Array[String] = []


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
	for id: String in _fakes:
		Quests.DEFS.erase(id)
	_fakes.clear()
	world.queue_free()
	await frames(1)
	Session.stop_server()


# --- Recompensa por nascimento ----------------------------------------------------------

func test_cristal_vira_pocao_de_mana_do_mesmo_valor_com_graca() -> void:
	var r: Dictionary = {"xp": 300, "gold": 60, "items": [["cristal_corrente", 2]]}
	eq(Quests.birth_reward(r, false)["items"], [["cristal_corrente", 2]], "sem Graça: cristal")
	var want: int = maxi(1, roundi(2.0 * Economy.value("cristal_corrente") / Economy.shop_value("pocao_mana")))
	eq(Quests.birth_reward(r, true)["items"], [["pocao_mana", want]], "com Graça: mana do mesmo valor")
	eq(Quests.birth_reward(r, true)["gold"], 60, "o ouro não muda")


func test_exposicao_vira_ouro_com_graca() -> void:
	var r: Dictionary = {"xp": 80, "gold": 25, "exposure": 10}
	eq(Quests.birth_reward(r, false), r, "sem Graça: igual")
	var g: Dictionary = Quests.birth_reward(r, true)
	eq(g["gold"], 25 + 10 * 5, "+N × 5 de ouro (o preço da Ilsa)")
	check(not g.has("exposure"))


func test_missao_com_graca_entrega_pocao_de_mana() -> void:
	player.stats.class_id = GameClasses.Id.VAGANTE_GRACA
	player.stats.quests["rastros_cinzento"] = {"state": Quests.ACTIVE, "passo": 0, "count": 8, "escolhas": {}}
	eq(player._finish_quest("rastros_cinzento"), "")
	eq(player.inventory.count("cristal_corrente"), 0, "nada de cristal com Graça")
	check(player.inventory.count("pocao_mana") >= 2, "poção de mana no lugar")


# --- Rendição ---------------------------------------------------------------------------

## Rendido de teste: o povo ainda não existe no jogo, então um nó mínimo faz o papel.
class Rendido extends Node3D:
	var surrender: Surrender
	var species: String = "goblin"
	var done: String = ""

	func display_name() -> String:
		return "Goblin"

	func on_surrender_done(outcome: String) -> void:
		done = outcome


func _rendido(hitters: Array) -> Rendido:
	var r := Rendido.new()
	r.surrender = Surrender.new("goblins", PackedInt32Array(hitters))
	world.add_child(r)
	return r


func _hunt(who: Player) -> void:
	Quests.DEFS["t_goblin"] = Quests.parse_def({"id": "t_goblin", "nome": "Teste", "doador": "guarda", "nivel": 1,
		"passos": [{"objetivo": "matar", "alvo": "goblin", "quantidade": 3}], "textos": {"oferta": "o", "entrega": "e"}})
	if not "t_goblin" in _fakes:
		_fakes.append("t_goblin")
	who.stats.quests["t_goblin"] = {"state": Quests.ACTIVE, "passo": 0, "count": 0, "escolhas": {}}


func test_caixa_tem_va_embora_e_nao_segurado() -> void:
	var r: Rendido = _rendido([1])
	var view: Dictionary = player.server_surrender_view(r)
	eq(view["opcoes"].map(func(o: Array) -> String: return o[1]), ["Vá embora.", "Não."])
	check(not bool(view["opcoes"][0][3]) and bool(view["opcoes"][1][3]), "poupar num toque, executar segurando")
	check(bool(view["opcoes"][1][2]), "executar avisa que não tem volta")
	eq(player.server_surrender_view(_rendido([7])), {}, "quem não lutou não vê a caixa")


func test_decide_o_primeiro_e_reputacao_so_dele() -> void:
	var other: Player = world.spawn_player(2)
	other.set_physics_process(false)
	var r: Rendido = _rendido([1, 2])
	player.stats.story["rep"]["goblins"] = 0
	other.stats.story["rep"]["goblins"] = 0
	eq(player.server_surrender_answer(r, Surrender.SPARE), "")
	eq(other.server_surrender_answer(r, Surrender.EXECUTE), "Já decidido.", "o segundo não decide")
	eq(int(player.stats.story["rep"]["goblins"]), 15, "poupar: +15 para quem decidiu (npcs §4)")
	eq(int(other.stats.story["rep"]["goblins"]), 0, "o outro não muda")
	eq(r.done, Surrender.SPARE)


func test_executar_tira_do_povo_e_da_vila_ganha() -> void:
	var r: Rendido = _rendido([1])
	player.stats.story["rep"]["goblins"] = 100
	var vila: int = int(player.stats.story["rep"]["vila"])
	eq(player.server_surrender_answer(r, Surrender.EXECUTE), "")
	eq(int(player.stats.story["rep"]["goblins"]), 70)
	eq(int(player.stats.story["rep"]["vila"]), vila + 5)


func test_sem_resposta_conta_como_poupar() -> void:
	var s := Surrender.new("goblins", PackedInt32Array([1]), 20.0)
	check(not s.tick(19.5))
	check(s.tick(0.6), "a janela acabou")
	eq(s.outcome, Surrender.OMIT)
	eq(s.decide(1, Surrender.EXECUTE, player.stats.story, "d"), "Já decidido.", "depois da janela não se executa")


func test_matar_contra_povo_se_cumpre_com_qualquer_fim() -> void:
	var other: Player = world.spawn_player(2)
	other.set_physics_process(false)
	_hunt(player)
	_hunt(other)
	var a: Rendido = _rendido([1, 2])
	player.server_surrender_answer(a, Surrender.SPARE)
	var b: Rendido = _rendido([1])
	player.server_surrender_answer(b, Surrender.EXECUTE)
	var c: Rendido = _rendido([1])
	c.surrender.tick(999.0)
	player.server_finish_surrender(c)
	eq(int(player.stats.quests["t_goblin"]["count"]), 3, "poupar, executar e omissão contam")
	eq(int(other.stats.quests["t_goblin"]["count"]), 1, "quem feriu o primeiro também conta")
	_hunt(player)
	var d: Rendido = _rendido([1])
	d.surrender.flee()
	player.server_finish_surrender(d)
	eq(int(player.stats.quests["t_goblin"]["count"]), 1, "a fuga também conta")
