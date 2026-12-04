extends TestCase
## Procedência, nomes do mundo e Relíquias (story itens/003; itens §3.1, §3.7).


func test_nomes_sobrios_sem_palavras_proibidas() -> void:
	for id: String in Items.DEFS:
		var n: String = String(Items.DEFS[id]["name"]).to_lower()
		for bad: String in ["arcano", "engenharia", "física", "ciência"]:
			check(not n.contains(bad), "%s: '%s' sem '%s'" % [id, n, bad])
	eq(Items.display_name("machado_ferro"), "Machado de sapa")
	eq(Items.display_name("cajado_carvalho"), "Cajado rúnico de carvalho")
	eq(Items.display_name("orbe_arcano"), "Orbe selado")
	check(Items.description("espada_ferro").contains("fuzil"), "o mundo vai na descrição")


func test_procedencia_de_toda_peca() -> void:
	for id: String in Items.GEAR:
		check(Items.procedencia(id) in ["trincheira", "academia"], "%s tem procedência" % id)
	eq(Items.procedencia("grimorio"), "academia")
	eq(Items.procedencia("besta_leve"), "trincheira")


func test_reliquias_em_dados() -> void:
	for id: String in ["baioneta_3o_batalhao", "lanterna_patrulha", "couraca_quem_voltou"]:
		var it: Dictionary = Items.new_relic(id)
		eq(int(Items.gear(it["def"])["tier"]), 2, "%s: base tier 2" % id)
		eq(it["data"]["feitios"].size(), 2, "%s: 2 feitios fixos" % id)
		eq(it["data"]["rar"], "reliquia")
		eq(Items.instance_name(it["def"], it["data"]), Items.relic_def(id)["nome"], "nome próprio")
		var back: Dictionary = Items.sanitize_data(it["data"])
		eq(back.get("reliquia"), id, "sobrevive ao banco")


func test_reliquia_so_de_urso() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	var urso: int = 0
	for i: int in 6000:
		if Items.roll_rare_gear(rng, "urso", 1).get("data", {}).has("reliquia"):
			urso += 1
	check(urso > 0, "urso solta Relíquia (%d)" % urso)
	for sp: String in ["lobo", "javali"]:
		var n: int = 0
		for i: int in 6000:
			n += int(Items.roll_rare_gear(rng, sp, 1).get("data", {}).has("reliquia"))
		eq(n, 0, "%s nunca solta Relíquia" % sp)


func test_tracos() -> void:
	var slots: Array = [Items.new_relic("baioneta_3o_batalhao"), null, Items.new_relic("couraca_quem_voltou")]
	eq(Items.relic_trait(slots, "abate_estamina"), 5.0)
	eq(Items.relic_trait(slots, "morte_desgaste"), 0.05)
	eq(Items.relic_trait(slots, "noite_magia"), 0.0, "sem a Lanterna")
	slots[0]["data"]["dur"] = 0
	eq(Items.relic_trait(slots, "abate_estamina"), 0.0, "quebrada não vale")
