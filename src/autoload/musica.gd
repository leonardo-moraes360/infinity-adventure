extends Node
## Tocador de música (som §3.2): executa o que o `MusicDirector` decide, com dois players
## para o crossfade, no barramento `Musica`. Só no cliente com visual (som §8 critério 10).
## Lê `assets/audio/musica_manifest.json` (gerado por tools/audio/musica.py); faixa ausente =
## silêncio, sem erro.

const MANIFEST: String = "res://assets/audio/musica_manifest.json"
const BASE_DB: float = 0.0
const MUTED_DB: float = -60.0

var director: MusicDirector = MusicDirector.new()
var _tracks: Dictionary = {}  ## id -> {stream, loop}
var _players: Array[AudioStreamPlayer] = []
var _active: int = 0
var _loaded: bool = false
var _duck_tween: Tween


func enabled() -> bool:
	return World.visuals_enabled()


func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var m: Dictionary = Catalog.load_json(MANIFEST) if FileAccess.file_exists(MANIFEST) else {}
	for id: String in m.get("musica", {}):
		var path: String = String(m["musica"][id]["arquivo"])
		if ResourceLoader.exists(path):
			_tracks[id] = {"stream": load(path), "loop": bool(m["musica"][id].get("loop", true))}
			director.available[id] = true
	for i: int in 2:
		var p := AudioStreamPlayer.new()
		p.bus = &"Musica"
		p.volume_db = MUTED_DB
		p.finished.connect(_on_finished.bind(i))
		add_child(p)
		_players.append(p)


## Cliente, a cada quadro: as entradas do diretor (zona, período, aggro, dano, chefe).
func update(dt: float, inp: Dictionary) -> void:
	if not enabled():
		return
	_ensure_loaded()
	for a: Dictionary in director.tick(dt, Time.get_ticks_msec() / 1000.0, inp):
		if a.has("play"):
			_play(String(a["play"]), float(a["fade"]), bool(a["loop"]))


func _play(id: String, fade: float, loop: bool) -> void:
	var old: AudioStreamPlayer = _players[_active]
	_fade(old, MUTED_DB, fade, true)
	if not _tracks.has(id):
		return  # sem a faixa no projeto: fica o silêncio
	_active = 1 - _active
	var p: AudioStreamPlayer = _players[_active]
	var stream: AudioStream = _tracks[id]["stream"]
	if "loop" in stream:
		stream.set("loop", loop)
	p.stream = stream
	p.volume_db = MUTED_DB
	p.play()
	_fade(p, BASE_DB, fade, false)


func _fade(p: AudioStreamPlayer, to_db: float, sec: float, stop_after: bool) -> void:
	var t: Tween = create_tween()
	t.tween_property(p, "volume_db", to_db, maxf(0.05, sec))
	if stop_after:
		t.tween_callback(p.stop)


func _on_finished(i: int) -> void:
	if i == _active:
		director.on_track_ended(Time.get_ticks_msec() / 1000.0)


## Stinger (vitória, derrota, evolução): toca por cima e abaixa a música −8 dB enquanto soa.
func stinger(id: String) -> void:
	if not enabled():
		return
	_ensure_loaded()
	if not _tracks.has(id):
		return
	var s := AudioStreamPlayer.new()
	s.bus = &"Musica"
	s.stream = _tracks[id]["stream"]
	add_child(s)
	s.finished.connect(s.queue_free)
	s.play()
	var idx: int = AudioServer.get_bus_index(&"Musica")
	if idx < 0:
		return
	for p: AudioStreamPlayer in _players:
		p.volume_db = minf(p.volume_db, BASE_DB + MusicDirector.STINGER_DUCK_DB)
	if _duck_tween and _duck_tween.is_valid():
		_duck_tween.kill()
	_duck_tween = create_tween()
	_duck_tween.tween_interval(s.stream.get_length() if s.stream else 3.0)
	_duck_tween.tween_property(_players[_active], "volume_db", BASE_DB, 1.0)
