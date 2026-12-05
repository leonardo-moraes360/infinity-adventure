class_name AreaEvents
extends Node
## Eventos de área, alvos de passo e o Cinzento (missoes §3.6), no servidor.
##
## - Evento de área: começa sozinho num marco a cada 2–3 ciclos de dia, no começo da noite;
##   todo jogador no raio entra; ao fim, cada um ganha pela contribuição (segundos no raio e
##   abates de bichos do evento), com f e g do tipo "evento" (missoes §4).
## - Alvo de passo: variante de lobo que nasce perto de quem tem um passo
##   "matar_alvo_de_passo"; só ele vê e acerta (Wolf.only_peers); some em 3 min sem combate e
##   volta em 30 s.
## - O Cinzento: chefe de mundo na Pedra do Uivo; nasce quando alguém se aproxima e renasce
##   30 min depois de cair. A luta é do bestiário.
## Tudo em data/missoes/eventos.json.

const DATA: String = "res://data/missoes/eventos.json"

signal event_started(id: String)
signal event_ended(id: String, rewards: Dictionary)

var world: World
## Evento em andamento: {id, def, center: Vector2, radius, elapsed, wave, mobs, contrib{peer: s}}.
var active: Dictionary = {}
## Quando começa o próximo evento (s, relógio do mundo). < 0 = ainda não marcado.
var next_start: float = -1.0
var rng := RandomNumberGenerator.new()
var _turn: int = 0
## "peer:id" -> {node: Wolf, back_at: float, born_at: float}
var _step_targets: Dictionary = {}
var boss: Wolf
var _boss_back_at: float = 0.0
## Ritos da Pedra em andamento: peer do dono -> Rite (historia §3.5, rota B).
var rites: Dictionary = {}
## peer -> relógio em que pode abrir o rito de novo (depois de quebrar).
var rite_wait: Dictionary = {}


static func data() -> Dictionary:
	return Catalog.load_json(DATA)


## Começo do próximo evento: `cycles` dias de jogo depois de `now`, puxado para o começo da
## noite seguinte (preferindo a noite, missoes §3.6).
static func next_start_after(now: float, cycles: int) -> float:
	var d: Dictionary = data()
	var night: float = float(d.get("noite_comeca", 0.55))
	var t: float = now + cycles * WorldClock.DAY_LENGTH
	var phase: float = WorldClock.day_phase(t)
	if phase < night:
		t += (night - phase) * WorldClock.DAY_LENGTH
	elif phase >= float(d.get("noite_termina", 0.95)):
		t += (1.0 + night - phase) * WorldClock.DAY_LENGTH
	return t + 1.0  # 1 s depois da virada: já é noite mesmo com arredondamento


## Recompensa por contribuição (missoes §4, tipo "evento"): parte = c / c_max com piso;
## XP = round(f × xp_to_next(L) × parte), ouro = round(g × L × parte). {peer: {xp, gold}}.
static func rewards(contrib: Dictionary, level: int) -> Dictionary:
	var d: Dictionary = data()
	var top: float = 0.0
	for p: Variant in contrib:
		top = maxf(top, float(contrib[p]))
	var out: Dictionary = {}
	if top <= 0.0:
		return out
	for p: Variant in contrib:
		if float(contrib[p]) <= 0.0:
			continue
		var part: float = clampf(float(contrib[p]) / top, float(d.get("parte_piso", 0.25)), 1.0)
		out[p] = {"xp": roundi(float(d.get("f", 0.15)) * Progression.xp_to_next(level) * part),
			"gold": roundi(float(d.get("g", 4)) * level * part)}
	return out


func _ready() -> void:
	rng.randomize()


func _physics_process(delta: float) -> void:
	if multiplayer.is_server() and world:
		tick(delta, WorldClock.now())


## Um passo do servidor (`dt` s; `now` relógio do mundo).
func tick(dt: float, now: float) -> void:
	_tick_schedule(dt, now)
	_tick_step_targets(now)
	_tick_boss(now)
	_tick_rites(dt, now)


# --- Evento de área ---------------------------------------------------------------------

func _tick_schedule(dt: float, now: float) -> void:
	if active.is_empty():
		if next_start < 0.0:
			var c: Array = data().get("ciclos", [2, 3])
			next_start = next_start_after(now, rng.randi_range(int(c[0]), int(c[1])))
		elif now >= next_start:
			var evs: Array = data().get("eventos", [])
			if not evs.is_empty():
				start_event(evs[_turn % evs.size()])
				_turn += 1
		return
	_tick_event(dt)


## Começa um evento agora (o agendador chama; testes também).
func start_event(def: Dictionary) -> void:
	var center: Vector2 = _point(def)
	active = {"id": String(def["id"]), "def": def, "center": center, "radius": float(def.get("raio", 6)),
		"elapsed": 0.0, "wave": 0, "mobs": [], "contrib": {}}
	for p: Player in _players():
		p.notify("Evento: %s. Quem estiver lá entra." % String(def["nome"]))
	event_started.emit(active["id"])


func _tick_event(dt: float) -> void:
	var def: Dictionary = active["def"]
	active["elapsed"] = float(active["elapsed"]) + dt
	for p: Player in _players():  # quem está na área entra sozinho
		if not p.stats.is_dead() and _inside(p.position, active["center"], active["radius"]):
			var peer: int = p.peer_id
			if not (active["contrib"] as Dictionary).has(peer):
				p.notify("Você entrou no evento: %s." % String(def["nome"]))
			active["contrib"][peer] = float(active["contrib"].get(peer, 0.0)) + dt
	var done: bool = false
	if int(def.get("ondas", 0)) > 0:
		done = _tick_waves(def)
	else:
		done = float(active["elapsed"]) >= float(def.get("segundos", 60))
	if done:
		end_event(true)
	elif float(active["elapsed"]) >= float(data().get("duracao_max_s", 300)):
		end_event(false)


func _tick_waves(def: Dictionary) -> bool:
	var alive: bool = false
	for m: Variant in active["mobs"]:
		if is_instance_valid(m) and not (m as Node3D).is_dead():
			alive = true
		elif is_instance_valid(m):
			_credit_kill(m)
			(m as Node).queue_free()  # bicho de evento não renasce
	active["mobs"] = (active["mobs"] as Array).filter(func(m: Variant) -> bool:
		return is_instance_valid(m) and not (m as Node3D).is_dead())
	if alive:
		return false
	if int(active["wave"]) >= int(def["ondas"]):
		return true
	if (active["contrib"] as Dictionary).is_empty():
		return false  # ninguém na área: a onda espera alguém chegar
	active["wave"] = int(active["wave"]) + 1
	for i: int in int(def.get("por_onda", 2)):
		active["mobs"].append(_spawn_mob(String(def["alvo"]), active["center"], int(def.get("nivel", 1))))
	return false


## Abate de bicho do evento: cada um que feriu ganha segundos de contribuição.
func _credit_kill(m: Node) -> void:
	var hit: Variant = m.get("hitters")
	if not hit is PackedInt32Array:
		return
	for peer: int in hit:
		active["contrib"][peer] = float(active["contrib"].get(peer, 0.0)) + float(data().get("abate_contribuicao_s", 5))


## Fim do evento: paga cada participante pela contribuição (se venceu).
func end_event(won: bool) -> Dictionary:
	var def: Dictionary = active["def"]
	var pay: Dictionary = rewards(active["contrib"], int(def.get("nivel", 1))) if won else {}
	for peer: Variant in pay:
		var p: Player = world.get_player(int(peer))
		if p == null:
			continue
		p.stats.add_gold(int(pay[peer]["gold"]), "evento")
		p.server_grant_xp(int(pay[peer]["xp"]))
		p.notify("%s: +%d XP, +%d de ouro." % [String(def["nome"]), int(pay[peer]["xp"]), int(pay[peer]["gold"])])
		p.stats.progressed.emit()
		p.send_inventory()
	if not won:
		for p: Player in _players():
			if (active["contrib"] as Dictionary).has(p.peer_id):
				p.notify("%s terminou sem vencedores." % String(def["nome"]))
	var id: String = active["id"]
	active = {}
	var c: Array = data().get("ciclos", [2, 3])
	next_start = next_start_after(WorldClock.now(), rng.randi_range(int(c[0]), int(c[1])))
	event_ended.emit(id, pay)
	return pay


# --- Alvo de passo ----------------------------------------------------------------------

func _tick_step_targets(now: float) -> void:
	var cfg: Dictionary = data().get("alvo_de_passo", {})
	var wanted: Dictionary = {}
	for p: Player in _players():
		for id: String in p.stats.quests:
			if Quests.state_of(p.stats.quests, id) != Quests.ACTIVE or not Quests.DEFS.has(id):
				continue
			var goal: Dictionary = Quests.goal_of(p.stats.quests, id)
			if goal["type"] == "matar_alvo_de_passo":
				wanted["%d:%s" % [p.peer_id, id]] = [p, String(goal["what"])]
	for key: String in _step_targets.keys():
		if not wanted.has(key):  # o passo acabou ou o jogador saiu
			_free_target(key)
			_step_targets.erase(key)
	var clock: float = Time.get_ticks_msec() / 1000.0
	for key: String in wanted:
		var e: Dictionary = _step_targets.get_or_add(key, {"node": null, "back_at": 0.0, "born_at": 0.0})
		var w: Wolf = e["node"] if is_instance_valid(e["node"]) else null
		if w != null and w.is_dead():
			e["node"] = null
			e["back_at"] = now + float(cfg.get("volta_s", 30))
			continue
		if w != null:
			if clock - maxf(float(e["born_at"]), w.last_hit_at) >= float(cfg.get("some_s", 180)):
				_free_target(key)  # sem combate: some e volta depois
				e["back_at"] = now + float(cfg.get("volta_s", 30))
			continue
		if now >= float(e["back_at"]):
			var p: Player = wanted[key][0]
			e["node"] = _spawn_step_target(p, String(wanted[key][1]), cfg)
			e["born_at"] = clock


func _spawn_step_target(p: Player, variant_id: String, cfg: Dictionary) -> Wolf:
	var r: Array = cfg.get("nasce_tiles", [6, 9])
	var at: Vector3 = p.position
	for _try: int in 12:
		var ang: float = rng.randf() * TAU
		var dist: float = rng.randf_range(float(r[0]), float(r[1]))
		var cand: Vector3 = p.position + Vector3(cos(ang), 0, sin(ang)) * dist
		if WorldLayout.is_walkable(cand):
			at = cand
			break
	var w: Wolf = World.WolfScene.instantiate()
	w.name = "AlvoDePasso_%d_%s" % [p.peer_id, variant_id]
	w.position = at
	w.home = at
	w.respawns = false
	w.only_peers = PackedInt32Array([p.peer_id])
	world.monsters.add_child(w, true)
	w.set_variant(variant_id)
	w.set_level(int(Fauna.variant(variant_id).get("nivel", [1])[0]))
	p.notify("%s aparece por perto." % w.display_name())
	return w


func _free_target(key: String) -> void:
	var e: Dictionary = _step_targets.get(key, {})
	if is_instance_valid(e.get("node")):
		(e["node"] as Node).queue_free()
	e["node"] = null


## Alvo de passo vivo de um jogador numa missão (testes e depuração).
func step_target_of(peer: int, id: String) -> Wolf:
	var e: Dictionary = _step_targets.get("%d:%s" % [peer, id], {})
	return e.get("node") if is_instance_valid(e.get("node")) else null


# --- O Cinzento -------------------------------------------------------------------------

func _tick_boss(now: float) -> void:
	var cfg: Dictionary = data().get("cinzento", {})
	if cfg.is_empty():
		return
	if boss != null and is_instance_valid(boss):
		if boss.is_dead():
			_boss_fell(boss)
			boss.queue_free()
			boss = null
			_boss_back_at = now + float(cfg.get("renasce_s", 1800))
		return
	if now < _boss_back_at:
		return
	var t: Array = cfg.get("pontos", [0, 0])
	var at: Vector3 = WorldLayout.cell_center(int(t[0]), int(t[1]))
	var near: bool = false  # como o resto da fauna, só nasce com alguém por perto
	for p: Player in _players():
		near = near or p.position.distance_to(at) <= float(cfg.get("perto_tiles", 40))
	if not near:
		return
	var w: Wolf = World.WolfScene.instantiate()
	w.name = "Cinzento"
	w.position = at
	w.home = w.position
	w.respawns = false
	world.monsters.add_child(w, true)
	w.set_variant(String(cfg.get("variante", "cinzento")))
	w.set_level(int(Fauna.variant(w.variant).get("nivel", [15])[0]))
	boss = w


## O Cinzento caiu (historia §3.5): um Coração de Cinza para cada um que feriu e ainda não tem
## desfecho nem coração; quem acalmou e voltou com ferro ouve a bruxa. O espólio comum é do
## bestiário (sai pelo abate normal).
func _boss_fell(w: Wolf) -> void:
	var d: Dictionary = Story.endings()
	for peer: int in w.hitters:
		var p: Player = world.get_player(peer)
		if p == null or p.stats == null:
			continue
		var ended: String = Story.ending(p.stats.story)
		if ended == "cinzento_acalmado":
			p.notify(String(d.get("bark_acordou", "")))
		if ended.is_empty() and p.inventory.count("coracao_cinza") == 0:
			p.server_give_item("coracao_cinza", 1)
			p.notify(String(d.get("coracao_cai", "")))


# --- O rito da Pedra (historia §3.5, rota B) ----------------------------------------------

## Rito em que `peer` está (dono ou do grupo), ou null.
func rite_of(peer: int) -> Rite:
	for r: Rite in rites.values():
		if peer in r.group:
			return r
	return null


## G de `p` perto da Pedra ou de uma pedra de vigília. Devolve "" (tratou), "nada" (não é com o
## rito) ou o motivo da recusa.
func rite_g(p: Player, now: float) -> String:
	var r: Rite = rite_of(p.peer_id)
	if r != null:
		return r.start_stone(p) if r.stone_near(p) >= 0 else "nada"
	if p.position.distance_to(Rite.pedra_point()) > WorldLayout.INTERACT_RADIUS + 0.5 or p.inventory.count("amuleto_seiva") <= 0:
		return "nada"
	var why: String = Rite.missing(p)
	if why == "" and now < float(rite_wait.get(p.peer_id, 0.0)):
		why = "O rito foi quebrado há pouco. Espere %d s." % ceili(float(rite_wait[p.peer_id]) - now)
	if why != "":
		p.notify(why)
		return why
	var free: Array = _players().filter(func(q: Player) -> bool: return rite_of(q.peer_id) == null)
	r = Rite.new(p, free)
	rites[p.peer_id] = r
	r.spawn(world)
	_hide_boss_from(r.group, true)
	for q: Player in _players():
		if q.peer_id in r.group:
			q.notify("O amuleto esquenta. O Cinzento sai da sombra da Pedra, mas não ataca. Acenda as 3 pedras de vigília sem feri-lo.")
	return ""


func _hide_boss_from(peers: PackedInt32Array, hide: bool) -> void:
	if boss == null or not is_instance_valid(boss):
		return
	for peer: int in peers:
		if hide and not peer in boss.hidden_from:
			boss.hidden_from.append(peer)
		elif not hide and peer in boss.hidden_from:
			boss.hidden_from.remove_at(boss.hidden_from.find(peer))


func _tick_rites(dt: float, now: float) -> void:
	if rites.is_empty():
		return
	var by_peer: Dictionary = {}
	for p: Player in _players():
		by_peer[p.peer_id] = p
	for owner_peer: int in rites.keys():
		var r: Rite = rites[owner_peer]
		_hide_boss_from(r.group, true)  # o Cinzento de mundo pode ter renascido no meio
		var res: String = r.tick(dt, by_peer)
		if res == "ok":
			continue
		r.clear()
		rites.erase(owner_peer)
		_hide_boss_from(r.group, false)
		for peer: int in r.group:
			var p: Player = by_peer.get(peer)
			if p == null:
				continue
			match res:
				"sucesso":
					if Rite.missing_story(p) == "":  # só quem cumpre os requisitos recebe o desfecho
						p.server_close_arc("cinzento_acalmado")
					else:
						p.notify("O Cinzento dorme. Você ajudou, mas o desfecho não é seu.")
				"quebrado":
					rite_wait[peer] = now + float(Rite.cfg().get("espera_s", 180.0))
					p.notify("Ferro no rito: o Cinzento some na sombra da Pedra. Dá para tentar de novo em %d min." % roundi(float(Rite.cfg().get("espera_s", 180.0)) / 60.0))
				"fim":
					p.notify("O tempo do rito passou. O Cinzento volta para a sombra; tente de novo.")


# --- Apoio ------------------------------------------------------------------------------

func _spawn_mob(id: String, center: Vector2, level: int) -> Node3D:
	var spread: float = 3.0
	var ang: float = rng.randf() * TAU
	var at := Vector3(center.x + cos(ang) * spread, 0.0, center.y + sin(ang) * spread)
	if not WorldLayout.is_walkable(at):
		at = Vector3(center.x, 0.0, center.y)
	if Fauna.base_of(id) == "lobo":
		var w: Wolf = World.WolfScene.instantiate()
		w.name = "Evento_%s_%d" % [id, rng.randi()]
		w.position = at
		w.home = at
		w.respawns = false
		world.monsters.add_child(w, true)
		if id != "lobo":
			w.set_variant(id)
		w.set_level(maxi(1, level))
		return w
	var a: Animal = World.AnimalScene.instantiate()
	a.name = "Evento_%s_%d" % [id, rng.randi()]
	a.species = id
	a.position = at
	a.home = at
	a.respawns = false
	world.monsters.add_child(a, true)
	return a


func _point(def: Dictionary) -> Vector2:
	if def.has("pontos"):
		return Vector2(float(def["pontos"][0]) + 0.5, float(def["pontos"][1]) + 0.5)
	var pts: Array = Quests._place_points(String(def.get("lugar", "")))
	return pts[0] if not pts.is_empty() else Vector2.ZERO


func _players() -> Array:
	return world.players.get_children().filter(func(n: Node) -> bool: return n is Player and (n as Player).stats != null)


static func _inside(pos: Vector3, center: Vector2, r: float) -> bool:
	return Vector2(pos.x, pos.z).distance_to(center) <= r
