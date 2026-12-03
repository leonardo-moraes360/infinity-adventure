extends TestCase
## Prioridade, barramentos e limite de vozes (story som/002; som §3.8, §8.6).


func _busy_all(_i: int) -> bool:
	return true


func test_rouba_a_de_menor_prioridade_e_nunca_a_zero() -> void:
	var pool := VoicePool.new(3)
	var free: Callable = func(_i: int) -> bool: return false
	eq(pool.pick(&"a", 0, 0.0, free), 0)
	var busy: Callable = func(_i: int) -> bool: return true
	eq(pool.pick(&"b", 3, 1.0, busy), 1)
	eq(pool.pick(&"c", 3, 2.0, busy), 2)
	eq(pool.pick(&"d", 1, 3.0, busy), 1, "empate na menor prioridade: rouba a mais velha")
	eq(pool.pick(&"e", 4, 4.0, busy), -1, "prioridade 4 não rouba ninguém mais importante")
	var p0 := VoicePool.new(1)
	p0.pick(&"dano", 0, 0.0, free)
	eq(p0.pick(&"golpe", 1, 1.0, busy), -1, "prioridade 0 nunca é roubada")


func test_teto_de_3_por_id_nas_prioridades_baixas() -> void:
	var pool := VoicePool.new(10)
	var busy: Callable = func(i: int) -> bool: return i < pool.count()
	for i: int in 3:
		pool.pick(&"passo", 4, float(i), busy)
	eq(pool.count(), 3)
	eq(pool.pick(&"passo", 4, 5.0, busy), 0, "4º passo reusa o mais velho do mesmo id")
	eq(pool.count(), 3, "não abre voz nova")


func test_carga_de_8_jogadores_dano_local_sempre_toca() -> void:
	var pool := VoicePool.new(32)
	var busy: Callable = func(i: int) -> bool: return i < pool.count()
	var ok: int = 0
	var t: float = 0.0
	for round: int in 200:
		for p: int in 8:  # 7 outros brigando + o seu golpe
			t += 0.001
			pool.pick(StringName("golpe_%d" % p), 3 if p > 0 else 1, t, busy)
			pool.pick(StringName("acerto_%d" % p), 3 if p > 0 else 1, t, busy)
		t += 0.001
		if pool.pick(&"dano_jogador", 0, t, busy) >= 0:
			ok += 1
	eq(ok, 200, "dano no jogador local toca 100% das vezes")


func test_barramentos_e_ducking() -> void:
	World.force_visuals = true
	Sfx.def_of(&"dano_jogador")  # carrega e cria os barramentos
	for pair: Array in [[&"SFX_Local", &"SFX"], [&"SFX_Outros", &"SFX"], [&"Musica", &"Master"], [&"Ambiente", &"Master"], [&"UI", &"Master"]]:
		var i: int = AudioServer.get_bus_index(pair[0])
		check(i >= 0, "barramento %s" % pair[0])
		if i >= 0:
			eq(AudioServer.get_bus_send(i), pair[1], "%s → %s" % pair)
	Sfx.play(&"dano_jogador", null, 0.0, {"priority": 0})
	eq(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Musica")), -4.0, "prioridade 0 abaixa a música")
	eq(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"SFX_Outros")), -4.0, "e os outros")
	World.force_visuals = false
	Sfx.stop_all()
	await frames(1)
