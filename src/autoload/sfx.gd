extends Node
## Toca os efeitos sonoros e ambientes do cliente a partir do catálogo gerado por
## tools/audio/sfx.py (res://assets/audio/sfx_manifest.json).
##
## Só faz algo onde há visual (World.visuals_enabled()): o servidor dedicado não
## carrega nem toca nada. Os ids e quando tocar cada um estão em assets/audio/README.md.
##
##   Sfx.play(&"golpe_espada", posicao)   # posicional, no mundo 3D
##   Sfx.play(&"level_up")                # sem posição: interface / só para o jogador local
##   Sfx.set_ambience(&"amb_floresta")    # troca o ambiente com crossfade
##   Sfx.attach_loop(no, &"lanterna_crepitar", posicao)

const MANIFEST: String = "res://assets/audio/sfx_manifest.json"
## Barramentos (som.md §3.8): nome -> barramento de destino.
const BUSES: Dictionary = {
	&"Musica": &"Master", &"Ambiente": &"Master", &"SFX": &"Master", &"UI": &"Master",
	&"SFX_Local": &"SFX", &"SFX_Outros": &"SFX", &"Clima": &"Ambiente",
}
const MAX_VOICES_3D: int = 32
const MAX_VOICES_2D: int = 8
## Ducking da prioridade 0: Musica e SFX_Outros abaixam isto por DUCK_TIME.
const DUCK_DB: float = -4.0
const DUCK_TIME: float = 0.5
## Padrões do manifesto v2 (som.md §3.4).
const DEFAULT_VOL_VAR: float = 1.5
const DEFAULT_PRIORITY: int = 2
const DEFAULT_MAX_INSTANCES: int = 4
const AMBIENCE_FADE: float = 2.0
const MUTED_DB: float = -60.0
## Intervalo mínimo padrão entre dois toques do mesmo id pela mesma fonte.
const MIN_GAP: float = 0.04
## Alcance dos sons posicionais (unidades de mundo; 1 tile = 1 unidade).
const UNIT_SIZE: float = 5.0
const MAX_DISTANCE: float = 22.0

## id -> {streams, volume_db, pitch_var, vol_var, bus, sem_repetir, prioridade, max_instancias, min_gap}
var _sfx: Dictionary = {}
## RNG das variações e do saco (os testes semeiam).
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _bags: Dictionary = {}  ## id -> índices restantes no saco
var _last_file: Dictionary = {}  ## id -> último índice tocado
var _pool3d: VoicePool = VoicePool.new(MAX_VOICES_3D)
var _pool2d: VoicePool = VoicePool.new(MAX_VOICES_2D)
var _voices2d: Array[AudioStreamPlayer] = []
var _duck_tween: Tween
var _amb: Dictionary = {}  ## id -> {stream, volume_db}
var _loaded: bool = false
var _last_play: Dictionary = {}  ## "id|fonte" -> segundos (min_gap por fonte)
var _voices: Array[AudioStreamPlayer3D] = []
var _listener: AudioListener3D
var _amb_players: Dictionary = {}  ## id -> AudioStreamPlayer
var _amb_current: StringName = &""
var _warned: Dictionary = {}  ## avisos já emitidos


func _ready() -> void:
	# Ao fechar a janela, para os sons e espera o AudioServer soltá-los antes de sair
	# (sair com som tocando deixa playbacks vazando no encerramento).
	if enabled():
		get_tree().auto_accept_quit = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not get_tree().auto_accept_quit:
		stop_all()
		await get_tree().create_timer(0.2).timeout
		get_tree().quit()


func enabled() -> bool:
	return World.visuals_enabled()


## Ids de efeito do catálogo (útil para testes).
func ids() -> Array:
	_ensure_loaded()
	return _sfx.keys()


func has_sound(id: StringName) -> bool:
	_ensure_loaded()
	return _sfx.has(id) or _amb.has(id)


## Toca um efeito. Com `at`, é posicional no mundo 3D; sem, toca "na cabeça" do jogador.
## `opts`: priority (0–4, sobrepõe o manifesto), source (Object: min_gap por fonte),
## others (true: vai para SFX_Outros), pitch (soma ao pitch sorteado).
## Devolve o player usado, ou null se não tocou.
## Todo pedido de som (antes de saber se toca): testes e telemetria leem os ganchos sem
## precisar de AudioServer (som §8 critério 10).
signal played(id: StringName, opts: Dictionary)


func play(id: StringName, at: Variant = null, volume_offset_db: float = 0.0, opts: Dictionary = {}) -> Node:
	played.emit(id, opts)
	if not enabled():
		return null
	_ensure_loaded()
	var def: Dictionary = _sfx.get(id, {})
	if def.is_empty():
		_warn_once("Sfx: id desconhecido '%s'" % id)
		return null
	var now: float = Time.get_ticks_msec() / 1000.0
	var src: Variant = opts.get("source")
	var gap_key: String = "%s|%d" % [id, (src as Object).get_instance_id() if src is Object else 0]
	if now - float(_last_play.get(gap_key, -100.0)) < float(def["min_gap"]):
		return null
	var priority: int = int(opts.get("priority", def["prioridade"]))
	if at is Vector3 and weather_state != &"" and priority > 2:  # o clima nunca mexe em prioridade 0–2
		var alert: bool = String(id).ends_with("_aviso")
		var adj: Vector2 = WeatherSound.mix_for(weather_state, bool(opts.get("others", false)), alert,
			(at as Vector3).distance_to(_listener_pos))
		volume_offset_db += adj.x
	elif at is Vector3 and weather_state == &"neblina" and String(id).ends_with("_aviso"):
		volume_offset_db += WeatherSound.FOG_ALERT_DB  # alerta de inimigo realçado na neblina
	var stream: AudioStream = def["streams"][next_file(id)]
	var vari: Vector2 = variation(id)
	var volume: float = vari.y + volume_offset_db
	var pitch: float = vari.x + float(opts.get("pitch", 0.0))
	var bus: StringName = def["bus"]
	if bus == &"SFX":
		bus = &"SFX_Outros" if opts.get("others", false) else &"SFX_Local"
	var player: Node = null
	if at is Vector3:
		var i: int = _pool3d.pick(id, priority, now, func(k: int) -> bool: return _voices[k].playing,
			int(def["max_instancias"]))
		if i < 0:
			return null
		while _voices.size() <= i:
			_voices.append(_new_voice3d())
		var p: AudioStreamPlayer3D = _voices[i]
		p.stop()
		p.stream = stream
		p.bus = bus
		p.volume_db = volume
		p.pitch_scale = pitch
		p.global_position = at
		var fog_alert: bool = weather_state == &"neblina" and String(id).ends_with("_aviso")
		p.max_distance = MAX_DISTANCE * (WeatherSound.FOG_RANGE_K if fog_alert else 1.0)  # na neblina o ouvido compensa
		p.play()
		player = p
	else:
		var i2: int = _pool2d.pick(id, priority, now, func(k: int) -> bool: return _voices2d[k].playing,
			int(def["max_instancias"]))
		if i2 < 0:
			return null
		while _voices2d.size() <= i2:
			var v := AudioStreamPlayer.new()
			add_child(v)
			_voices2d.append(v)
		var p2: AudioStreamPlayer = _voices2d[i2]
		p2.stop()
		p2.stream = stream
		p2.bus = bus
		p2.volume_db = volume
		p2.pitch_scale = pitch
		p2.play()
		player = p2
	_last_play[gap_key] = now
	if priority == 0:
		_duck()
	return player


## Próximo arquivo do id: saco embaralhado; com `sem_repetir`, nunca o mesmo duas vezes
## seguidas (som §8.1).
func next_file(id: StringName) -> int:
	_ensure_loaded()
	var n: int = (_sfx[id]["streams"] as Array).size()
	if n <= 1:
		return 0
	if not bool(_sfx[id]["sem_repetir"]):
		return rng.randi_range(0, n - 1)
	var bag: Array = _bags.get(id, [])
	if bag.is_empty():
		for k: int in n:
			bag.append(k)
		for k: int in range(n - 1, 0, -1):  # Fisher-Yates com o rng injetável
			var r: int = rng.randi_range(0, k)
			var t: Variant = bag[k]
			bag[k] = bag[r]
			bag[r] = t
		if bag[0] == _last_file.get(id, -1):  # a virada do saco também não repete
			bag.push_back(bag.pop_front())
	var pick: int = bag.pop_front()
	_bags[id] = bag
	_last_file[id] = pick
	return pick


## (pitch, volume_db) sorteados (som §4): pitch = 1 + U(±pitch_var); vol = base + U(±vol_var).
func variation(id: StringName) -> Vector2:
	_ensure_loaded()
	var d: Dictionary = _sfx[id]
	var pv: float = float(d["pitch_var"])
	var vv: float = float(d["vol_var"])
	return Vector2(1.0 + rng.randf_range(-pv, pv), float(d["volume_db"]) + rng.randf_range(-vv, vv))


## Definição carregada de um id (testes e checagens).
func def_of(id: StringName) -> Dictionary:
	_ensure_loaded()
	return _sfx.get(id, {})


## Abafa música e ambiente por `seconds` (sonho vazado, historia §3.6).
func muffle(seconds: float) -> void:
	for bus: StringName in [&"Musica", &"Ambiente"]:
		var idx: int = AudioServer.get_bus_index(bus)
		if idx >= 0:
			AudioServer.set_bus_volume_db(idx, MUFFLE_DB)
	var t: Tween = create_tween()
	t.tween_interval(seconds)
	t.tween_callback(func() -> void:
		for bus: StringName in [&"Musica", &"Ambiente"]:
			var idx: int = AudioServer.get_bus_index(bus)
			if idx >= 0:
				AudioServer.set_bus_volume_db(idx, 0.0))


## Quanto o sonho abafa (dB).
const MUFFLE_DB: float = -14.0


func _duck() -> void:
	var clima: int = AudioServer.get_bus_index(&"Clima")  # a camada de clima cede −6 dB por 0,3 s
	if clima >= 0:
		AudioServer.set_bus_volume_db(clima, WeatherSound.DUCK_DB)
		create_tween().tween_callback(func() -> void: AudioServer.set_bus_volume_db(clima, 0.0)).set_delay(WeatherSound.DUCK_S)
	for bus: StringName in [&"Musica", &"SFX_Outros"]:
		var idx: int = AudioServer.get_bus_index(bus)
		if idx >= 0:
			AudioServer.set_bus_volume_db(idx, DUCK_DB)
	if _duck_tween and _duck_tween.is_valid():
		_duck_tween.kill()
	_duck_tween = create_tween()
	_duck_tween.tween_interval(DUCK_TIME)
	_duck_tween.tween_callback(func() -> void:
		for bus: StringName in [&"Musica", &"SFX_Outros"]:
			var idx: int = AudioServer.get_bus_index(bus)
			if idx >= 0:
				AudioServer.set_bus_volume_db(idx, 0.0))


## Põe o "ouvido" no jogador local, virado como a câmera (esquerda/direita da tela).
func set_listener(at: Vector3, camera_basis: Basis) -> void:
	if not enabled():
		return
	if _listener == null:
		_listener = AudioListener3D.new()
		add_child(_listener)
		_listener.make_current()
	_listener.global_transform = Transform3D(camera_basis, at)


## Troca o ambiente de fundo com crossfade. &"" silencia.
func set_ambience(id: StringName, fade_s: float = AMBIENCE_FADE) -> void:
	if not enabled() or id == _amb_current:
		return
	_ensure_loaded()
	if id != &"" and not _amb.has(id):
		_warn_once("Sfx: ambiente desconhecido '%s'" % id)
		return
	if _amb_players.has(_amb_current):
		var old: AudioStreamPlayer = _amb_players[_amb_current]
		var out: Tween = old.create_tween()
		out.tween_property(old, "volume_db", MUTED_DB, fade_s)
		out.tween_callback(old.stop)
	_amb_current = id
	if id == &"":
		return
	var p: AudioStreamPlayer = _amb_players.get(id)
	if p == null:
		p = AudioStreamPlayer.new()
		p.stream = _amb[id]["stream"]
		p.bus = &"Ambiente"
		add_child(p)
		_amb_players[id] = p
	p.volume_db = MUTED_DB
	if not p.playing:
		p.play(randf() * p.stream.get_length())
	var fade_in: Tween = p.create_tween()
	fade_in.tween_property(p, "volume_db", float(_amb[id]["volume_db"]), fade_s)


## Camada de guerra (som §3.1, §4): loop `amb_guerra` sempre tocando por baixo, no volume
## que a cicatriz do tile pede.
func set_war_layer(volume_db: float) -> void:
	if not enabled():
		return
	_ensure_loaded()
	if not _amb.has(&"amb_guerra"):
		return
	if _war == null:
		_war = AudioStreamPlayer.new()
		_war.stream = _amb[&"amb_guerra"]["stream"]
		_war.bus = &"Ambiente"
		_war.volume_db = MUTED_DB
		add_child(_war)
		_war.play(randf() * _war.stream.get_length())
	_war.volume_db = lerpf(_war.volume_db, volume_db, 0.05)  # anda devagar, sem degrau


var _war: AudioStreamPlayer


func current_ambience() -> StringName:
	return _amb_current


## Loop posicional preso a um nó do cenário (lanterna, poço). Começa num ponto
## aleatório do loop para fontes iguais não soarem em fase.
func attach_loop(parent: Node3D, id: StringName, at: Vector3) -> AudioStreamPlayer3D:
	if not enabled():
		return null
	_ensure_loaded()
	if not _amb.has(id):
		_warn_once("Sfx: loop desconhecido '%s'" % id)
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = _amb[id]["stream"]
	p.bus = &"Ambiente"
	p.volume_db = _amb[id]["volume_db"]
	p.unit_size = 1.5
	p.max_distance = 9.0
	p.position = at
	p.tree_exiting.connect(p.stop)  # libera o playback no AudioServer junto com o cenário
	parent.add_child(p)
	var offset: float = randf() * p.stream.get_length()
	if p.is_inside_tree():
		p.play(offset)
	else:  # cenário montado fora da árvore (chunk do mapa): toca ao entrar
		p.tree_entered.connect(func() -> void: p.play(offset), CONNECT_ONE_SHOT)
	return p


# --- Interno -------------------------------------------------------------------

## set_ambience roda a cada frame: sem isto, um id ausente inunda o terminal.
func _warn_once(message: String) -> void:
	if not _warned.has(message):
		_warned[message] = true
		push_warning(message)


func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_ensure_buses()
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if not data is Dictionary:
		push_error("Sfx: não consegui ler %s" % MANIFEST)
		return
	for id: String in data["sfx"]:
		var d: Dictionary = data["sfx"][id]
		var streams: Array[AudioStream] = []
		for path: String in d["arquivos"]:
			var s: AudioStream = load(path)
			if s:
				streams.append(s)
		if streams.is_empty():
			continue
		var bus: StringName = &"UI" if d["categoria"] == "ui" else &"SFX"
		_sfx[StringName(id)] = {"streams": streams, "volume_db": float(d["volume_db"]),
			"pitch_var": float(d["pitch_var"]), "bus": bus,
			"vol_var": float(d.get("vol_var", DEFAULT_VOL_VAR)), "sem_repetir": bool(d.get("sem_repetir", true)),
			"prioridade": int(d.get("prioridade", DEFAULT_PRIORITY)),
			"max_instancias": int(d.get("max_instancias", DEFAULT_MAX_INSTANCES)),
			"min_gap": float(d.get("min_gap", MIN_GAP))}
	for id: String in data["amb"]:
		var d: Dictionary = data["amb"][id]
		var s: AudioStream = load(d["arquivo"])
		if s:
			_amb[StringName(id)] = {"stream": s, "volume_db": float(d["volume_db"])}


# --- Clima (som §3.11) ---------------------------------------------------------------

## Estado do clima onde o ouvinte está (o cliente atualiza).
var weather_state: StringName = &""
var _listener_pos: Vector3 = Vector3.ZERO
var _weather_layer: StringName = &""
var _weather_players: Dictionary = {}
var _thunder_in: float = 30.0


## Cliente, a cada quadro: o clima sentido pelo ouvinte. Troca a camada com crossfade de
## `fade_s` e solta trovão U(20, 60) s na chuva.
func update_weather(state: StringName, at: Vector3, delta: float, fade_s: float = 60.0) -> void:
	weather_state = state
	_listener_pos = at
	if state == &"chuva":  # trovão solto a cada U(20, 60) s
		_thunder_in -= delta
		if _thunder_in <= 0.0:
			_thunder_in = randf_range(WeatherSound.THUNDER_MIN_S, WeatherSound.THUNDER_MAX_S)
			play(&"trovao", at + Vector3(randf_range(-30, 30), 0, randf_range(-30, 30)), 0.0, {"priority": 4})
	if not enabled():
		return
	_ensure_loaded()
	var want: StringName = WeatherSound.LAYERS.get(state, &"")
	if want != _weather_layer:
		if _weather_players.has(_weather_layer):
			var old: AudioStreamPlayer = _weather_players[_weather_layer]
			var t: Tween = old.create_tween()
			t.tween_property(old, "volume_db", MUTED_DB, fade_s)
			t.tween_callback(old.stop)
		_weather_layer = want
		if want != &"" and _amb.has(want):
			var p: AudioStreamPlayer = _weather_players.get(want)
			if p == null:
				p = AudioStreamPlayer.new()
				p.stream = _amb[want]["stream"]
				p.bus = &"Clima"
				add_child(p)
				_weather_players[want] = p
			p.volume_db = MUTED_DB
			if not p.playing:
				p.play(randf() * p.stream.get_length())
			p.create_tween().tween_property(p, "volume_db", float(_amb[want]["volume_db"]), fade_s)
	var f: AudioEffectLowPassFilter = _low_pass(&"Musica")
	if f and not _low_active:
		f.cutoff_hz = WeatherSound.music_cutoff(state)


# --- Vida baixa (som §3.8, §4) --------------------------------------------------------

var _low_active: bool = false
var _low_pulse_left: float = 0.0
## Barramentos que ganham o passa-baixa da vida baixa.
const LOW_HEALTH_BUSES: Array[StringName] = [&"Ambiente", &"Musica"]


## Cliente: a fração de vida do jogador local, a cada quadro (`delta` s). Liga e desliga o
## passa-baixa com histerese e toca o batimento a cada 0,9 s. Devolve se está ativa.
func update_low_health(hp_ratio: float, delta: float) -> bool:
	var was: bool = _low_active
	_low_active = LowHealth.next_active(_low_active, hp_ratio)
	if _low_active and not was:
		_low_pulse_left = 0.0
	if enabled():
		_ensure_loaded()
		var hz: float = LowHealth.cutoff(hp_ratio) if _low_active else LowHealth.MAX_HZ
		for bus: StringName in LOW_HEALTH_BUSES:
			var f: AudioEffectLowPassFilter = _low_pass(bus)
			if f:
				f.cutoff_hz = hz
	if _low_active:
		_low_pulse_left -= delta
		if _low_pulse_left <= 0.0:
			_low_pulse_left = LowHealth.PULSE_S
			play(&"vida_baixa_pulso", null, 0.0, {"priority": 0})
	return _low_active


## O passa-baixa do barramento (cria na primeira vez).
func _low_pass(bus: StringName) -> AudioEffectLowPassFilter:
	var idx: int = AudioServer.get_bus_index(bus)
	if idx < 0:
		return null
	for i: int in AudioServer.get_bus_effect_count(idx):
		var e: AudioEffect = AudioServer.get_bus_effect(idx, i)
		if e is AudioEffectLowPassFilter:
			return e
	var f := AudioEffectLowPassFilter.new()
	f.cutoff_hz = LowHealth.MAX_HZ
	AudioServer.add_bus_effect(idx, f)
	return f


func _ensure_buses() -> void:
	for bus: StringName in [&"Musica", &"Ambiente", &"SFX", &"UI", &"SFX_Local", &"SFX_Outros", &"Clima"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			var i: int = AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
		AudioServer.set_bus_send(AudioServer.get_bus_index(bus), BUSES[bus])


func _new_voice3d() -> AudioStreamPlayer3D:
	var v := AudioStreamPlayer3D.new()
	v.unit_size = UNIT_SIZE
	v.max_distance = MAX_DISTANCE
	v.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	add_child(v)
	return v


## Para tudo antes de sair: playbacks ainda ativos no AudioServer viram vazamento
## no encerramento (aparece nos testes headless).
func stop_all() -> void:
	for node: Node in get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false):
		(node as AudioStreamPlayer3D).stop()
	for node: Node in find_children("*", "AudioStreamPlayer", true, false):
		(node as AudioStreamPlayer).stop()
	_amb_current = &""


func _exit_tree() -> void:
	stop_all()
	_sfx.clear()
	_amb.clear()
	_amb_players.clear()
	_voices.clear()
	_voices2d.clear()
