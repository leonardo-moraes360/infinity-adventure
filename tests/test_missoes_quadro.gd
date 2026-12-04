extends TestCase
## Quadro de avisos (story missoes/005; missoes §3.5).


func _have_zero(_d: String) -> int:
	return 0


func test_tres_avisos_da_faixa_e_troca_as_6() -> void:
	var story: Dictionary = {}
	var c: Dictionary = Contracts.state(story, "ana", 3, "2026-12-04")
	eq(c["oferta"].size(), 3)
	for id: String in c["oferta"]:
		var t: Dictionary = Contracts.template(id)
		check(3 >= int(t["nivel"][0]) and 3 <= int(t["nivel"][1]), "%s na faixa do nível 3" % id)
	eq(Contracts.state(story, "ana", 3, "2026-12-04")["oferta"], c["oferta"], "mesmo dia, mesmo quadro")
	var unix_0559: float = Time.get_unix_time_from_datetime_string("2026-12-05T05:59:00") - Time.get_time_zone_from_system()["bias"] * 60
	var unix_0601: float = unix_0559 + 120.0
	eq(Contracts.board_day(unix_0559), "2026-12-04", "antes das 06:00 ainda é o dia anterior")
	eq(Contracts.board_day(unix_0601), "2026-12-05", "às 06:00 vira")


func test_quarta_entrega_no_dia_e_recusada() -> void:
	var c: Dictionary = {"dia": "d", "oferta": ["a", "b", "c", "d"], "ativos": {}, "feitos": [], "entregas": 3, "trocas": 0}
	check(not Contracts.can_turn_in(c), "3 entregas: a 4ª é recusada")
	c["entregas"] = 2
	check(Contracts.can_turn_in(c))


func test_caca_conta_abate_na_zona_e_paga_a_recompensa() -> void:
	var c: Dictionary = {"dia": "d", "oferta": ["caca_lobos_jovens"], "ativos": {}, "feitos": [], "entregas": 0, "trocas": 0}
	eq(Contracts.accept(c, "caca_lobos_jovens"), "")
	Contracts.on_kill(c, "lobo", 3)
	eq(int(c["ativos"]["caca_lobos_jovens"]), 0, "fora da zona 2 não conta")
	for i: int in 3:
		Contracts.on_kill(c, "lobo", 2)
	check(Contracts.ready(c, "caca_lobos_jovens", _have_zero), "3 lobos na Orla: pronto")
	var r: Dictionary = Contracts.reward("caca_lobos_jovens", 3)
	eq(r["xp"], roundi(0.1 * Progression.xp_to_next(3)))
	eq(r["gold"], 15, "5 × L")
	eq(r["vila"], 10)
	check(3 * int(r["gold"]) <= 15 * 3, "dentro do orçamento de ouro do dia (≤ 15 × L)")


func test_troca_gratis_e_depois_paga() -> void:
	var story: Dictionary = {}
	var c: Dictionary = Contracts.state(story, "bia", 8, "2026-12-04")
	eq(Contracts.swap_cost(c), 0, "1ª troca grátis")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var old: String = c["oferta"][0]
	var new_id: String = Contracts.swap(c, old, 8, rng)
	check(new_id != "" and new_id != old and not old in c["oferta"], "trocou")
	eq(Contracts.swap_cost(c), int(Contracts.cfg()["troca_ouro"]), "a 2ª custa ouro")


func test_estado_do_quadro_salvo() -> void:
	var story: Dictionary = Quests.fresh_story()
	var c: Dictionary = Contracts.state(story, "ana", 3, "2026-12-04")
	Contracts.accept(c, c["oferta"][0])
	var back: Dictionary = Quests.sanitize_state(Quests.pack_state({}, story))["story"]
	eq(back["contratos"]["dia"], "2026-12-04")
	check(back["contratos"]["ativos"].has(c["oferta"][0]), "aceito fica salvo")
