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
const BUSES: Array[StringName] = [&"SFX", &"Ambiente", &"UI"]
const MAX_VOICES_3D: int = 24
const AMBIENCE_FADE: float = 2.0
const MUTED_DB: float = -60.0
## Intervalo mínimo entre dois toques do mesmo id (evita empilhar o mesmo som).
const MIN_GAP: float = 0.04
const MIN_GAP_BY_ID: Dictionary = {&"lobo_uivo": 6.0, &"lobo_rosnado": 0.6, &"xp_ganho": 0.1}
## Alcance dos sons posicionais (unidades de mundo; 1 tile = 1 unidade).
const UNIT_SIZE: float = 5.0
const MAX_DISTANCE: float = 22.0

var _sfx: Dictionary = {}  ## id -> {streams: Array[AudioStream], volume_db, pitch_var, bus}
var _amb: Dictionary = {}  ## id -> {stream, volume_db}
var _loaded: bool = false
var _last_play: Dictionary = {}  ## id -> segundos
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
## Devolve o player usado, ou null se não tocou.
func play(id: StringName, at: Variant = null, volume_offset_db: float = 0.0) -> Node:
	if not enabled():
		return null
	_ensure_loaded()
	var def: Dictionary = _sfx.get(id, {})
	if def.is_empty():
		_warn_once("Sfx: id desconhecido '%s'" % id)
		return null
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - float(_last_play.get(id, -100.0)) < float(MIN_GAP_BY_ID.get(id, MIN_GAP)):
		return null
	_last_play[id] = now
	var streams: Array = def["streams"]
	var stream: AudioStream = streams.pick_random()
	var pitch: float = 1.0 + randf_range(-def["pitch_var"], def["pitch_var"])
	var volume: float = def["volume_db"] + volume_offset_db
	if at is Vector3:
		var p: AudioStreamPlayer3D = _free_voice()
		p.stream = stream
		p.bus = def["bus"]
		p.volume_db = volume
		p.pitch_scale = pitch
		p.global_position = at
		p.play()
		return p
	var p2 := AudioStreamPlayer.new()
	p2.stream = stream
	p2.bus = def["bus"]
	p2.volume_db = volume
	p2.pitch_scale = pitch
	p2.finished.connect(p2.queue_free)
	add_child(p2)
	p2.play()
	return p2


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
func set_ambience(id: StringName) -> void:
	if not enabled() or id == _amb_current:
		return
	_ensure_loaded()
	if id != &"" and not _amb.has(id):
		_warn_once("Sfx: ambiente desconhecido '%s'" % id)
		return
	if _amb_players.has(_amb_current):
		var old: AudioStreamPlayer = _amb_players[_amb_current]
		var out: Tween = old.create_tween()
		out.tween_property(old, "volume_db", MUTED_DB, AMBIENCE_FADE)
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
	fade_in.tween_property(p, "volume_db", float(_amb[id]["volume_db"]), AMBIENCE_FADE)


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
			"pitch_var": float(d["pitch_var"]), "bus": bus}
	for id: String in data["amb"]:
		var d: Dictionary = data["amb"][id]
		var s: AudioStream = load(d["arquivo"])
		if s:
			_amb[StringName(id)] = {"stream": s, "volume_db": float(d["volume_db"])}


func _ensure_buses() -> void:
	for bus: StringName in BUSES:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			var i: int = AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, &"Master")


func _free_voice() -> AudioStreamPlayer3D:
	for v: AudioStreamPlayer3D in _voices:
		if not v.playing:
			return v
	if _voices.size() < MAX_VOICES_3D:
		var v := AudioStreamPlayer3D.new()
		v.unit_size = UNIT_SIZE
		v.max_distance = MAX_DISTANCE
		v.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(v)
		_voices.append(v)
		return v
	# Todas ocupadas: reaproveita a que está tocando há mais tempo.
	var oldest: AudioStreamPlayer3D = _voices[0]
	for v: AudioStreamPlayer3D in _voices:
		if v.get_playback_position() > oldest.get_playback_position():
			oldest = v
	return oldest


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
