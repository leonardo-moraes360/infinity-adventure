extends TestCase
## Reação e reputação (story npcs/004; npcs §3.5, §4).


func test_comeco_pelo_nascimento() -> void:
	var sem: Dictionary = Quests.fresh_story()
	Reputation.start(sem, false)
	eq(sem["rep"]["vila"], 100, "sem Graça começa Conhecido")
	var com: Dictionary = Quests.fresh_story()
	Reputation.start(com, true)
	eq(com["rep"]["vila"], 0, "com Graça começa Estranho")
	eq(com["rep"]["goblins"], 0)


func test_faixas() -> void:
	eq([Reputation.band("vila", 0), Reputation.band("vila", 100), Reputation.band("vila", 300), Reputation.band("vila", 600)],
		["estranho", "conhecido", "de_casa", "um_dos_nossos"])
	eq([Reputation.band("goblins", 50), Reputation.band("goblins", 150), Reputation.band("goblins", 300)],
		["hostil", "tolerado", "tregua"])


func test_poupar_5_goblins_num_dia_e_executar_2() -> void:
	var st: Dictionary = Quests.fresh_story()
	for i: int in 5:
		Reputation.spare(st, "goblins", "d1")
	eq(st["rep"]["goblins"], 60, "o 5º não conta (teto 60)")
	Reputation.spare(st, "goblins", "d2")
	eq(st["rep"]["goblins"], 75, "outro dia, conta de novo")
	var vila: int = int(st["rep"].get("vila", 0))
	Reputation.execute(st, "goblins", "d2")
	Reputation.execute(st, "goblins", "d2")
	eq(st["rep"]["goblins"], 15, "−30 cada")
	eq(st["rep"]["vila"], vila + 10, "Vila +5 cada")


func test_teto_da_vila_e_clamp() -> void:
	var st: Dictionary = Quests.fresh_story()
	for i: int in 10:
		Reputation.execute(st, "orcs", "d1")
	eq(st["rep"]["vila"], 20, "teto diário de 20")
	eq(st["rep"]["orcs"], 0, "não fica negativo")


func test_espinho_poupado_da_raizes() -> void:
	var st: Dictionary = Quests.fresh_story()
	Reputation.spare(st, "espinho", "d1")
	eq(st["rep"]["raizes"], 5)


func test_tres_circuitos_perto_do_guarda() -> void:
	var st: Dictionary = Quests.fresh_story()
	st["rep"]["vila"] = 100
	check(not Reputation.circuit_near_guard(st, "7"))
	check(not Reputation.circuit_near_guard(st, "7"))
	check(Reputation.circuit_near_guard(st, "7"), "na 3ª a Vila perde 20")
	eq(st["rep"]["vila"], 80)
	check(not Reputation.circuit_near_guard(st, "8"), "outro dia de jogo zera")


func test_reputacao_salva() -> void:
	var st: Dictionary = Quests.fresh_story()
	Reputation.spare(st, "goblins", "d1")
	var back: Dictionary = Quests.sanitize_state(Quests.pack_state({}, st))["story"]
	eq(back["rep"]["goblins"], 15)
	eq(back["rep_dia"]["goblins"], 15, "teto do dia fica salvo")
