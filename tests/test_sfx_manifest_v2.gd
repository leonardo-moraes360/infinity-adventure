extends TestCase
## Manifesto de som v2 (story som/001; som §3.4, §4, §8.1, §8.2, §8.10).

## Stingers: os únicos ids de efeito que podem ter pitch_var 0 (além da UI).
const STINGERS: Array[StringName] = [&"morte_jogador", &"retorno_vila", &"level_up", &"classe_escolhida"]
## Ids de alta frequência do slice: pelo menos 4 arquivos.
const HIGH_FREQ: Array[StringName] = [&"ataque_contundente", &"acerto_pelo", &"acerto_carne", &"dano_jogador"]


func before_each() -> void:
	World.force_visuals = true


func after_each() -> void:
	World.force_visuals = false
	Sfx.stop_all()
	await frames(1)


func test_campos_novos_com_padrao() -> void:
	var d: Dictionary = Sfx.def_of(&"acerto_pelo")
	for k: String in ["vol_var", "sem_repetir", "prioridade", "max_instancias", "min_gap"]:
		check(d.has(k), "campo %s" % k)
	eq(d["prioridade"], 1)
	eq(Sfx.def_of(&"lobo_uivo")["min_gap"], 6.0, "min_gap do manifesto substitui MIN_GAP_BY_ID")
	eq(Sfx.def_of(&"item_drop")["max_instancias"], 4, "padrão")


func test_saco_nunca_repete_em_200() -> void:
	Sfx.rng.seed = 42
	for id: StringName in HIGH_FREQ + [&"golpe_espada", &"lobo_aviso"]:
		var last: int = -1
		for i: int in 200:
			var f: int = Sfx.next_file(id)
			check(f != last, "%s repetiu no disparo %d" % [id, i])
			last = f


func test_variacao_nas_faixas() -> void:
	Sfx.rng.seed = 7
	var d: Dictionary = Sfx.def_of(&"acerto_carne")
	for i: int in 300:
		var v: Vector2 = Sfx.variation(&"acerto_carne")
		check(v.x >= 1.0 - d["pitch_var"] and v.x <= 1.0 + d["pitch_var"], "pitch %.3f" % v.x)
		check(absf(v.y - d["volume_db"]) <= d["vol_var"] + 0.0001, "volume %.2f" % v.y)


func test_checagem_do_manifesto() -> void:
	for id: StringName in Sfx.ids():
		var d: Dictionary = Sfx.def_of(id)
		if d["bus"] != &"UI" and not id in STINGERS:
			check(float(d["pitch_var"]) > 0.0, "%s sem variação de altura" % id)
	for id: StringName in HIGH_FREQ:
		check((Sfx.def_of(id)["streams"] as Array).size() >= 4, "%s com ≥ 4 arquivos" % id)


func test_min_gap_por_fonte() -> void:
	var a := Node.new()
	var b := Node.new()
	check(Sfx.play(&"acerto_pelo", Vector3.ZERO, 0.0, {"source": a}) != null, "fonte A toca")
	check(Sfx.play(&"acerto_pelo", Vector3.ZERO, 0.0, {"source": b}) != null, "fonte B no mesmo instante também")
	check(Sfx.play(&"acerto_pelo", Vector3.ZERO, 0.0, {"source": a}) == null, "A de novo dentro do min_gap: não")
	a.free()
	b.free()


func test_headless_sem_players() -> void:
	World.force_visuals = false
	eq(Sfx.play(&"acerto_pelo", Vector3.ZERO), null, "servidor/headless não toca")
