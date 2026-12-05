class_name SpawnDirector
extends Node
## Diretor de spawn por chunk (ADR 0003, doc "Spawn e densidade de mobs"). Só no servidor.
##
## Cada chunk com jogador no 3 × 3 em volta fica ativo e tenta manter o seu orçamento de
## mobs vivos: orçamento = soma, nos tiles do chunk, de (orçamento da zona × densidade),
## dividida por 32 × 32, × fator de jogadores. Faltando mob, nasce no máximo um (ou um
## bando) a cada SPAWN_GAP s, numa âncora fora de cooldown, longe dos jogadores e fora da
## tela deles. A espécie sai da tabela da zona da âncora (com o peso da noite), só entre as
## da categoria da âncora.
##
## A âncora usada entra em cooldown (× jitter, × pressão de caça, ÷ fator de jogadores).
## Cada abate soma 1 de pressão ao chunk, que decai 10%/min. Chunk sem jogador no 3 × 3 por
## SLEEP_AFTER s dorme: os mobs saem do mundo e fica só a lista (espécie, âncora), que volta
## inteira quando um jogador se aproxima.
##
## Os mobs do diretor não renascem sozinhos (respawns = false): morto, sai do mundo após
## CORPSE_TIME e o chunk volta a ter déficit.

const CORPSE_TIME: float = 2.0

## (espécie: String, posição: Vector3, casa: Vector3) -> Node3D já no mundo. Padrão: cena
## do lobo ou do Animal, filha de `monsters`. Testes trocam por nós simples.
var spawn_fn: Callable
## Fase do dia fixa (testes); < 0 usa SpawnTables.current_phase().
var phase_override: float = -1.0
var rng := RandomNumberGenerator.new()
var _pack_seq: int = 0

var _players: Node
var _monsters: Node
const AutomatonScene: PackedScene = preload("res://scenes/entities/automaton.tscn")
var _map: MapData
var _time: float = 0.0
var _acc: float = 0.0
var _seq: int = 0
## Vector2i -> estado do chunk (só chunks com âncora).
var _chunks: Dictionary = {}
## índice da âncora -> instante em que sai do cooldown
var _anchor_ready: PackedFloat64Array = PackedFloat64Array()


## `map`: null = mapa em uso (WorldLayout).
func setup(players_root: Node, monsters_root: Node, map: MapData = null) -> void:
	name = "SpawnDirector"
	_players = players_root
	_monsters = monsters_root
	_map = map if map != null else WorldLayout.data()
	if not spawn_fn.is_valid():
		spawn_fn = _spawn_default
	_build_chunks()
	set_physics_process(not _chunks.is_empty())


func _build_chunks() -> void:
	_chunks.clear()
	_anchor_ready.resize(_map.anchor_count())
	_anchor_ready.fill(0.0)
	for i: int in _map.anchor_count():
		var c: Vector2i = _chunk_of_tile(_map.anchor_tile(i))
		if not _chunks.has(c):
			_chunks[c] = {"anchors": [], "budget": _base_budget(c), "mobs": [], "sleeping": [],
				"last_spawn": -INF, "last_seen": -INF, "pressure": 0.0}
		_chunks[c]["anchors"].append(i)


## Orçamento do chunk com 1 jogador: média ponderada pela densidade dos orçamentos das zonas.
func _base_budget(c: Vector2i) -> float:
	var total: float = 0.0
	var r := Rect2i(c * WorldLayout.CHUNK, Vector2i(WorldLayout.CHUNK, WorldLayout.CHUNK))
	r = r.intersection(Rect2i(Vector2i.ZERO, _map.size))
	for z: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			var i: int = _map.index(x, z)
			var zone: Dictionary = SpawnTables.ZONES.get(int(_map.zones[i]), {})
			if not zone.is_empty():
				total += zone["budget"] * _map.density[i] / 255.0
	return total / float(WorldLayout.CHUNK * WorldLayout.CHUNK)


func _physics_process(delta: float) -> void:
	_acc += delta
	if _acc >= 1.0 / SpawnTables.TICK_HZ:
		tick(_acc)
		_acc = 0.0


## Avança `dt` segundos e roda uma rodada do diretor (público para testes).
func tick(dt: float) -> void:
	_time += dt
	var phase: float = phase_override if phase_override >= 0.0 else SpawnTables.current_phase()
	var players: Array[Vector3] = []
	for p: Node in _players.get_children():
		if p is Node3D and not p.is_queued_for_deletion():
			players.append((p as Node3D).position)
	# jogadores no 3 × 3 de cada chunk
	var near: Dictionary = {}
	for pos: Vector3 in players:
		var pc: Vector2i = WorldLayout.chunk_of(pos)
		for dz: int in range(-1, 2):
			for dx: int in range(-1, 2):
				var c: Vector2i = pc + Vector2i(dx, dz)
				if _chunks.has(c):
					near[c] = int(near.get(c, 0)) + 1
	var decay: float = pow(1.0 - SpawnTables.PRESSURE_DECAY_PER_MIN, dt / 60.0)
	for c: Vector2i in _chunks:
		var st: Dictionary = _chunks[c]
		st["pressure"] *= decay
		_prune(st)
		if near.has(c):
			st["last_seen"] = _time
			if not st["sleeping"].is_empty():
				_wake(st)
			_try_spawn(c, st, int(near[c]), players, phase)
		elif _time - st["last_seen"] >= SpawnTables.SLEEP_AFTER and not st["mobs"].is_empty():
			_sleep(st)


func _try_spawn(c: Vector2i, st: Dictionary, n_players: int, players: Array[Vector3], phase: float) -> void:
	if _time - st["last_spawn"] < SpawnTables.SPAWN_GAP:
		return
	var budget: int = roundi(st["budget"] * SpawnTables.budget_factor(n_players))
	var free: int = budget - st["mobs"].size()
	if free <= 0:
		return
	var order: Array = st["anchors"].duplicate()
	_shuffle(order)
	for ai: int in order:
		if _anchor_ready[ai] > _time:
			continue
		var tile: Vector2i = _map.anchor_tile(ai)
		if not _out_of_sight(tile, players):
			continue
		var sp: String = _pick_species(st, ai, phase)
		if sp == "":
			continue
		var pack: Array = SpawnTables.ZONES[int(_map.zones[_map.index(tile.x, tile.y)])]["packs"].get(sp, [1, 1])
		var count: int = clampi(rng.randi_range(pack[0], pack[1]), 1, free)
		var vr: Dictionary = Fauna.variant(sp)
		if vr.has("por_ancora"):  # lobo jovem: no máximo 2 vivos por âncora
			count = mini(count, int(vr["por_ancora"]) - _count_at(st, sp, ai))
		_pack_seq += 1
		for k: int in count:
			var mob: Node3D = _spawn(st, sp, ai, tile if k == 0 else _near_tile(tile))
			if mob and count > 1 and not vr.get("sem_matilha", false):  # bando/matilha (bestiário §3.1): mesmo id; o 1º é o alfa
				mob.set_meta("pack", _pack_seq)
				mob.set_meta("pack_size", count)
				if k == 0:
					mob.set_meta("alfa", true)
					if mob is Wolf:  # alfa da matilha: +30% de vida
						(mob as Wolf).max_hp = roundi((mob as Wolf).max_hp * float(FaunaTraits.cfg().get("matilha_alfa_vida", 1.3)))
						(mob as Wolf).hp = (mob as Wolf).max_hp
		var cd: Array = SpawnTables.CATEGORIES[_map.anchor_cat(ai)]["cooldown"]
		var secs: float = rng.randf_range(cd[0], cd[1]) * rng.randf_range(1.0 - SpawnTables.JITTER, 1.0 + SpawnTables.JITTER)
		secs *= SpawnTables.pressure_factor(st["pressure"]) / SpawnTables.cooldown_divisor(n_players)
		_anchor_ready[ai] = _time + secs
		st["last_spawn"] = _time
		return


## Espécie para a âncora: tabela da zona com o peso da hora, só a categoria da âncora,
## respeitando o limite por chunk (ex.: um urso).
func _pick_species(st: Dictionary, ai: int, phase: float) -> String:
	var tile: Vector2i = _map.anchor_tile(ai)
	var zid: int = _map.zones[_map.index(tile.x, tile.y)]
	if not SpawnTables.ZONES.has(zid):
		return ""
	var limits: Dictionary = SpawnTables.ZONES[zid].get("max_per_chunk", {})
	var w: Dictionary = {}
	var all: Dictionary = SpawnTables.weights(zid, phase, _map.scar_at(tile.x, tile.y))
	for sp: String in all:
		if SpawnTables.SPECIES_CAT[sp] != _map.anchor_cat(ai):
			continue
		if limits.has(sp) and _count(st, sp) >= int(limits[sp]):
			continue
		var vr: Dictionary = Fauna.variant(sp)
		if vr.has("por_ancora") and _count_at(st, sp, ai) >= int(vr["por_ancora"]):
			continue
		if vr.has("borda") and not _near_zone(tile, int(vr["borda"]["zona"]), int(vr["borda"]["raio"])):
			continue
		w[sp] = all[sp]
	return SpawnTables.pick(w, rng)


## Vivos da espécie nascidos da âncora `ai`.
func _count_at(st: Dictionary, sp: String, ai: int) -> int:
	var n: int = 0
	for m: Dictionary in st["mobs"]:
		if m["species"] == sp and m["anchor"] == ai:
			n += 1
	for s: Array in st["sleeping"]:
		if s[0] == sp and s[1] == ai:
			n += 1
	return n


## Tem tile da zona `zone` a até `r` tiles (âncora de borda; bestiário §3.5, lobo jovem).
func _near_zone(tile: Vector2i, zone: int, r: int) -> bool:
	for dz: int in range(-r, r + 1):
		for dx: int in range(-r, r + 1):
			var x: int = tile.x + dx
			var z: int = tile.y + dz
			if _map.in_bounds(x, z) and int(_map.zones[_map.index(x, z)]) == zone:
				return true
	return false


## Longe de todo jogador e fora do retângulo de visão de cada um.
func _out_of_sight(tile: Vector2i, players: Array[Vector3]) -> bool:
	var at := Vector2(tile.x + 0.5, tile.y + 0.5)
	for p: Vector3 in players:
		var d := Vector2(p.x, p.z) - at
		if d.length() < SpawnTables.MIN_PLAYER_DIST:
			return false
		if absf(d.x) <= SpawnTables.VIEW_HALF.x and absf(d.y) <= SpawnTables.VIEW_HALF.y:
			return false
	return true


func _near_tile(tile: Vector2i) -> Vector2i:
	for _t: int in 8:
		var s: int = SpawnTables.PACK_SPREAD
		var t: Vector2i = tile + Vector2i(rng.randi_range(-s, s), rng.randi_range(-s, s))
		if _map.in_bounds(t.x, t.y) and not WorldLayout.BLOCKING.contains(String.chr(_map.cells[_map.index(t.x, t.y)])):
			return t
	return tile


func _spawn(st: Dictionary, sp: String, ai: int, tile: Vector2i) -> Node3D:
	var home: Vector3 = WorldLayout.cell_center(tile.x, tile.y)
	var mob: Node3D = spawn_fn.call(sp, home, home)
	if mob == null:
		return null
	if mob is Wolf and sp == "lobo":  # Marcado pela Corrente: chance da zona e cicatriz ≥ 0,55 (§4)
		var mk: Dictionary = Fauna.variant("lobo_marcado")
		var chance: float = float(mk.get("chance_zona", {}).get(str(WorldLayout.zone(tile.x, tile.y)), 0.0))
		if chance > 0.0 and _map.scar_at(tile.x, tile.y) >= float(mk.get("cicatriz_min", 0.55)) and rng.randf() < chance:
			(mob as Wolf).set_variant("lobo_marcado")
	if mob.has_method("set_level"):  # nível pela faixa da zona (bestiário §3.4, §4)
		mob.set_level(Fauna.roll_level(sp, WorldLayout.zone(tile.x, tile.y), rng))
	if mob.has_signal("died"):
		mob.connect("died", _on_died.bind(mob))
	st["mobs"].append({"node": mob, "species": sp, "anchor": ai, "tile": tile})
	return mob


func _on_died(mob: Node3D) -> void:
	for c: Vector2i in _chunks:
		var st: Dictionary = _chunks[c]
		for i: int in st["mobs"].size():
			if st["mobs"][i]["node"] == mob:
				st["mobs"].remove_at(i)
				st["pressure"] += 1.0
				# ligado ao próprio mob: se ele sair antes (chunk dormiu), a conexão some junto
				if mob.is_inside_tree():
					mob.get_tree().create_timer(CORPSE_TIME).timeout.connect(mob.queue_free)
				return


func _prune(st: Dictionary) -> void:
	var mobs: Array = st["mobs"]
	for i: int in range(mobs.size() - 1, -1, -1):
		var n: Variant = mobs[i]["node"]
		if not is_instance_valid(n) or (n as Node).is_queued_for_deletion():
			mobs.remove_at(i)


func _sleep(st: Dictionary) -> void:
	for m: Dictionary in st["mobs"]:
		st["sleeping"].append([m["species"], m["anchor"], m["tile"]])
		(m["node"] as Node).queue_free()
	st["mobs"].clear()


func _wake(st: Dictionary) -> void:
	for s: Array in st["sleeping"]:
		_spawn(st, s[0], s[1], s[2])
	st["sleeping"].clear()


func _count(st: Dictionary, sp: String) -> int:
	var n: int = 0
	for m: Dictionary in st["mobs"]:
		if m["species"] == sp:
			n += 1
	for s: Array in st["sleeping"]:
		if s[0] == sp:
			n += 1
	return n


func _shuffle(a: Array) -> void:
	for i: int in range(a.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Variant = a[i]
		a[i] = a[j]
		a[j] = tmp


func _chunk_of_tile(t: Vector2i) -> Vector2i:
	return Vector2i(floori(float(t.x) / WorldLayout.CHUNK), floori(float(t.y) / WorldLayout.CHUNK))


func _spawn_default(sp: String, pos: Vector3, home: Vector3) -> Node3D:
	_seq += 1
	var mob: Node3D
	if not Automata.def(sp).is_empty():  # restos da guerra (bestiário §3.6)
		mob = AutomatonScene.instantiate()
		mob.name = "Auto%d" % _seq
		mob.kind = sp
	elif Fauna.base_of(sp) == "lobo":
		mob = World.WolfScene.instantiate()
		mob.name = "LoboD%d" % _seq
		if sp != "lobo":
			(mob as Wolf).set_variant(sp)
	else:
		mob = World.AnimalScene.instantiate()
		mob.name = "AnimalD%d" % _seq
		mob.species = sp
	mob.position = Vector3(pos.x, WorldLayout.height_at(pos), pos.z)
	mob.home = home
	mob.respawns = false
	_monsters.add_child(mob, true)
	return mob


# --- Consulta (testes e depuração) ---------------------------------------------

func chunk_mobs(c: Vector2i) -> Array:
	return _chunks[c]["mobs"].map(func(m: Dictionary) -> Node3D: return m["node"]) if _chunks.has(c) else []


func chunk_sleeping(c: Vector2i) -> int:
	return _chunks[c]["sleeping"].size() if _chunks.has(c) else 0


func chunk_budget(c: Vector2i) -> float:
	return _chunks[c]["budget"] if _chunks.has(c) else 0.0


func chunk_pressure(c: Vector2i) -> float:
	return _chunks[c]["pressure"] if _chunks.has(c) else 0.0


func anchor_ready_at(ai: int) -> float:
	return _anchor_ready[ai]


func now() -> float:
	return _time


func active_chunks() -> Array:
	return _chunks.keys()
