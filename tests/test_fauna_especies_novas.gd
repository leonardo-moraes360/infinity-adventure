extends TestCase
## Espécies novas da região e regras de drop (story fauna/006; bestiário §3.5, §3.11).

const NOVAS: Array[String] = ["corvo", "coruja", "raposa"]
const WolfScene: PackedScene = preload("res://scenes/entities/wolf.tscn")


func test_especies_novas_nos_dados_com_arte() -> void:
	for sp: String in NOVAS:
		check(Fauna.SPECIES.has(sp), "espécie %s nos dados" % sp)
		check(SpriteSheet.exists(Animal.ART % sp), "sprite de %s" % sp)
	check(Fauna.SPECIES["corvo"]["voa"], "corvo voa")
	check("necrofago" in Fauna.SPECIES["corvo"]["tracos"], "corvo necrófago")
	eq(Fauna.SPECIES["coruja"]["diel"], "noturno", "coruja noturna")
	eq(Fauna.SPECIES["raposa"]["diel"], "crepuscular", "raposa crepuscular")
	eq(Fauna.SPECIES["raposa"]["temperament"], Fauna.Temperament.FOGE, "raposa foge do jogador")


func test_lobo_jovem_e_variante_do_lobo_com_escala_do_gdd() -> void:
	var v: Dictionary = Fauna.variant("lobo_jovem")
	eq(v.get("de"), "lobo", "deriva do lobo")
	eq(Fauna.base_of("lobo_jovem"), "lobo")
	eq(Fauna.base_of("coelho"), "coelho")
	# bestiário §4, exemplo: lobo jovem nível 2 tem ≈29 de vida, 8 de dano e 2 de XP
	var sc: Dictionary = Fauna.scaled("lobo_jovem", 2)
	eq(sc["hp"], 29, "vida")
	eq(sc["damage"], 8, "dano")
	eq(sc["xp"], 2, "xp")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i: int in 50:
		var l: int = Fauna.roll_level("lobo_jovem", 2, rng)
		check(l >= 2 and l <= 3, "nível %d na faixa 2–3" % l)


func test_tabelas_de_spawn_so_tem_especies_conhecidas() -> void:
	for z: int in SpawnTables.ZONES:
		for sp: String in SpawnTables.ZONES[z]["weights"]:
			check(SpawnTables.SPECIES_CAT.has(sp), "categoria de %s" % sp)
			var base: String = Fauna.base_of(sp)
			check(base == "lobo" or Fauna.SPECIES.has(base) or not Automata.def(sp).is_empty(), "dados de %s" % sp)  # restos da guerra: automatos.json
			check(Items.DROPS.has(sp), "drops de %s" % sp)
	check(SpawnTables.ZONES[2]["weights"].has("lobo_jovem"), "lobo jovem na zona 2")
	check(SpawnTables.ZONES[2]["weights"].has("raposa") and SpawnTables.ZONES[3]["weights"].has("raposa"), "raposa 2 e 3")
	check(SpawnTables.ZONES[3]["weights"].has("coruja"), "coruja na 3")
	check(SpawnTables.ZONES[4]["weights"].has("corvo"), "corvo na 4")
	var w2: Dictionary = SpawnTables.ZONES[2]["weights"]
	var total: float = 0.0
	for sp: String in w2:
		total += float(w2[sp])
	eq(roundi(100.0 * float(w2["lobo_jovem"]) / total), 5, "lobo jovem com peso 5% na zona 2")


func test_drops_em_dados_soltam_so_itens_do_catalogo() -> void:
	for sp: String in Items.DROPS:
		for d: Array in Items.DROPS[sp]:
			check(Items.exists(String(d[0])), "%s solta %s, que existe" % [sp, d[0]])
			check(float(d[2]) > 0.0 and float(d[2]) <= 1.0, "chance de %s em (0, 1]" % d[0])
	eq(Items.DROPS["raposa"], [["pele_raposa", 1, 0.45]], "raposa: pele 45%")
	eq(Items.GOLD_DROP["lobo_jovem"], [2, 5], "ouro do lobo jovem")
	eq(Items.DROPS["lobo_jovem"], Items.DROPS["lobo"], "lobo jovem solta o do lobo")


func test_pocao_so_no_lobo_ate_a_alquimia() -> void:
	for sp: String in Fauna.SPECIES:
		eq(Items.potion_chance(sp), 0.0, "%s não solta poção" % sp)
	eq(Items.potion_chance("lobo"), 0.06, "lobo 6%")
	eq(Items.potion_chance("lobo_jovem"), 0.05, "lobo jovem 5%")


func test_gradiente_da_guerra_nos_pesos() -> void:
	var limpo: Dictionary = SpawnTables.weights(2, 0.25, 0.0)
	var marcado: Dictionary = SpawnTables.weights(2, 0.25, 0.5)
	check(is_equal_approx(marcado["coelho"] / limpo["coelho"], 0.7), "presa ×0,7 com c = 0,5")
	eq(marcado["raposa"], limpo["raposa"], "quem não é presa nem necrófago não muda")
	var z4: Dictionary = SpawnTables.weights(4, 0.25, 0.5)
	check(is_equal_approx(z4["corvo"] / SpawnTables.weights(4, 0.25, 0.0)["corvo"], 1.5), "necrófago ×1,5")


func test_raposa_so_assusta_coelho() -> void:
	var raposa: Dictionary = Fauna.SPECIES["raposa"]
	check(FaunaTraits.hunts(raposa, "coelho"), "caça coelho")
	check(not FaunaTraits.hunts(raposa, "esquilo"), "não caça esquilo")
	check(FaunaTraits.hunts(Fauna.WOLF, "esquilo"), "lobo caça qualquer presa")


func test_lobo_jovem_nome_drop_e_fuga() -> void:
	var w: Wolf = WolfScene.instantiate()
	w.set_variant("lobo_jovem")
	tree.root.add_child(w)
	w.set_physics_process(false)
	w.home = w.position + Vector3(5, 0, 0)
	w.set_level(2)
	eq(w.display_name(), "Lobo jovem")
	eq(w.loot_key(), "lobo_jovem")
	w.hp = int(w.max_hp * 0.5)
	check(not w._retreating(0.016), "com metade da vida ainda luta")
	w.hp = int(w.max_hp * 0.2)
	check(w._retreating(0.016), "com < 30% foge para casa")
	var adulto: Wolf = WolfScene.instantiate()
	eq(adulto.loot_key(), "lobo", "lobo comum")
	adulto.free()
	w.queue_free()
	await frames(1)


func test_diretor_lobo_jovem_so_na_borda_e_ate_dois_por_ancora() -> void:
	var size: int = 96
	var m := MapData.new()
	m.size = Vector2i(size, size)
	for arr: PackedByteArray in [m.cells, m.heights, m.zones, m.density]:
		arr.resize(size * size)
	m.cells.fill(",".unicode_at(0))
	m.zones.fill(2)
	m.density.fill(255)
	for z: int in size:  # faixa da zona 3 na borda leste
		for x: int in range(size - 8, size):
			m.zones[m.index(x, z)] = 3
	m.anchors = MapCompiler.generate_anchors(m, {})
	WorldLayout.use(m)
	var d := SpawnDirector.new()
	d.rng.seed = 11
	d._map = m
	var perto: int = -1
	var longe: int = -1
	for ai: int in m.anchor_count():
		if m.anchor_cat(ai) != SpawnTables.Cat.MEDIO or m.zones[m.index(m.anchor_tile(ai).x, m.anchor_tile(ai).y)] != 2:
			continue
		var x: int = m.anchor_tile(ai).x
		if x >= size - 8 - 4 and perto < 0:
			perto = ai
		elif x < size - 8 - 10 and longe < 0:
			longe = ai
	check(perto >= 0 and longe >= 0, "achou âncoras médias perto e longe da borda")
	if perto < 0 or longe < 0:
		WorldLayout.use(null)
		d.free()
		return
	var st: Dictionary = {"mobs": [], "sleeping": []}
	var n_perto: int = 0
	var n_longe: int = 0
	for i: int in 400:
		n_perto += int(d._pick_species(st, perto, 0.25) == "lobo_jovem")
		n_longe += int(d._pick_species(st, longe, 0.25) == "lobo_jovem")
	check(n_perto > 0, "nasce na borda com a zona 3 (%d)" % n_perto)
	eq(n_longe, 0, "não nasce longe da borda")
	st["mobs"] = [{"node": null, "species": "lobo_jovem", "anchor": perto, "tile": Vector2i.ZERO},
		{"node": null, "species": "lobo_jovem", "anchor": perto, "tile": Vector2i.ZERO}]
	var mais: int = 0
	for i: int in 200:
		mais += int(d._pick_species(st, perto, 0.25) == "lobo_jovem")
	eq(mais, 0, "no máximo 2 vivos por âncora")
	WorldLayout.use(null)
	d.free()
