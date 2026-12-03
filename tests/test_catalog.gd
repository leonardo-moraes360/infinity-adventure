extends TestCase
## Dados de conteúdo (ADR-0006) e nível dos bichos (stories fauna/002–003; bestiário §3.1,
## §3.4, §3.5, §4).


func test_especies_validas_no_catalogo() -> void:
	eq(Catalog.errors.get(Fauna.DATA, []), [], "sem erro de esquema")
	for sp: String in ["esquilo", "coelho", "passaro", "veado", "cobra", "javali", "urso"]:
		check(Fauna.SPECIES.has(sp), "espécie %s" % sp)
	eq(Fauna.WOLF["name"], "Lobo")
	eq(typeof(Fauna.SPECIES["coelho"]["hp"]), TYPE_INT, "inteiro volta a int")
	eq(Fauna.SPECIES["cobra"]["material"], HitEvent.Mat.CARNE)
	eq(Fauna.SPECIES["urso"]["temperament"], Fauna.Temperament.AGRESSIVO)


func test_esquema_recusa_registro_quebrado() -> void:
	var ok: Dictionary = Catalog.validated("teste", {"a": {"hp": 3}, "b": {"hp": "x"}, "c": 5}, {"hp": TYPE_INT})
	eq(ok.keys(), ["a"], "só o válido fica")
	eq(Catalog.errors["teste"].size(), 2)


func test_escala_por_nivel_exemplos_do_gdd() -> void:
	var l10: Dictionary = Fauna.scaled("lobo", 10)
	eq(l10["hp"], 72, "lobo nível 10: 30 × 1,5 × 1,6")
	eq(l10["damage"], 15, "7 × 1,5 × 1,4 ≈ 15")
	eq(l10["xp"], 4, "round(40 × 1,4 × 0,075)")
	var l2: Dictionary = Fauna.scaled("lobo", 2)
	eq(l2["hp"], 29, "lobo jovem nível 2")
	eq(l2["damage"], 8)
	eq(l2["xp"], 2)
	eq(Fauna.scaled("coelho", 1)["xp"], 1, "mínimo de 1 XP")
	eq(Fauna.scaled("coelho", 1)["hp"], 8, "quem só foge não ganha ×1,5")


func test_nivel_pela_zona() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var count: Dictionary = {}
	for i: int in 3000:
		var l: int = Fauna.roll_level("lobo", 3, rng)  # lobo 5–12 na Floresta 4–10 → 5–10
		check(l >= 5 and l <= 10, "nível %d na faixa" % l)
		count[l] = int(count.get(l, 0)) + 1
	check(float(count.get(5, 0)) > 1.5 * float(count.get(10, 1)), "dois terços de baixo pesam 2×")
	eq(Fauna.roll_level("lobo", 99, rng) >= 5, true, "zona sem faixa: a da espécie")
