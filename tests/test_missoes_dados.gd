extends TestCase
## Missões em dados e cadeias de passos (story missoes/001; missoes §3.2, §3.3, §3.8, §4).


func _have(_def: String) -> int:
	return 0


func test_as_cinco_do_d26_migradas_para_dados() -> void:
	for id: String in ["lenha_forja", "ervas_feridos", "peixe_otavio", "galinheiro_marta", "rastros_cinzento"]:
		check(Quests.DEFS.has(id), "%s em data/missoes" % id)
	eq(Quests.DEFS["rastros_cinzento"]["after"], "pelo_chamuscado", "depois do pelo do cap. 1 (historia §3.4)")
	eq(Quests.DEFS["galinheiro_marta"]["reward"]["gold"], 30, "recompensa aprovada mantida")


func test_estado_antigo_continua_feito() -> void:
	var q: Dictionary = Quests.sanitize({"rastros_cinzento": {"state": Quests.DONE, "count": 8}})
	eq(Quests.state_of(q, "rastros_cinzento"), Quests.DONE, "quem já tinha feito continua com ela feita")
	eq(q["rastros_cinzento"]["passo"], 0)


func test_cadeia_de_3_passos_so_em_dados() -> void:
	var q: Dictionary = {"galinheiro_marta": {"state": Quests.DONE}}
	q = Quests.sanitize(q)
	check("carta_filho_marta" in Quests.available(q, "camponesa", 3, {}, false), "oferta depois do galinheiro")
	q["carta_filho_marta"] = {"state": Quests.ACTIVE, "passo": 0, "count": 0, "escolhas": {}}
	check(not Quests.is_complete(q, "carta_filho_marta", _have), "começa no passo 1")
	eq(Quests.on_talk(q, "coveiro"), ["carta_filho_marta"], "falar com o coveiro")
	eq(q["carta_filho_marta"]["passo"], 1)
	var portao: Array = Catalog.load_json(Villager.PLACES)["lugares"]["portao"]
	eq(Quests.on_reach(q, Vector3(30, 0, 30)), [], "longe do portão não conta")
	eq(Quests.on_reach(q, Vector3(float(portao[0]) + 1.0, 0, float(portao[1]))), ["carta_filho_marta"], "chegou aos marcos")
	eq(q["carta_filho_marta"]["passo"], 2)
	check(Quests.is_complete(q, "carta_filho_marta", _have), "último passo é voltar à Marta: entrega")


func test_passo_matar_do_meio_avanca_sozinho() -> void:
	var q: Dictionary = {"galinheiro_marta": {"state": Quests.ACTIVE, "passo": 0, "count": 2, "escolhas": {}}}
	eq(Quests.on_kill(q, "lobo"), ["galinheiro_marta"])
	check(Quests.is_complete(q, "galinheiro_marta", _have), "3/3 no último passo: pronta para entregar")


func test_recompensa_pela_formula_e_fora_de_faixa() -> void:
	var r: Dictionary = Quests.reward_for("carta_filho_marta", 3)
	eq(r["xp"], roundi(0.35 * Progression.xp_to_next(3)), "secundária: 0,35 × xp_to_next(L)")
	eq(r["gold"], 9, "secundária nível 3 → 9 de ouro")
	var high: Dictionary = Quests.reward_for("carta_filho_marta", 10)
	eq(high["xp"], roundi(r["xp"] * maxf(0.2, 1.0 - 0.15 * (10 - 3 - 4))), "fora de faixa: XP cai")


func test_nada_de_nivel_baixo_manda_para_zona_alta() -> void:
	for id: String in Quests.DEFS:
		var d: Dictionary = Quests.DEFS[id]
		if int(d["level"]) > 3:
			continue
		for st: Dictionary in d["steps"]:
			var z: int = int(st.get("onde", {}).get("zona", 0))
			if z > 0:
				var band: Array = Fauna.zone_band(z)
				check(band.is_empty() or int(band[0]) <= 4, "%s não manda à zona %d" % [id, z])
		check(not String(d["text"]).contains("Floresta das Bruxas") or id != "galinheiro_marta", "Marta manda à Orla")
