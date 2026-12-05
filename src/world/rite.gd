class_name Rite
extends RefCounted
## O rito da Pedra do Uivo, rota B do desfecho do Cinzento (historia-e-progressao §3.5): numa
## instância leve (só o dono e quem estava perto veem), 90 s para acender 3 pedras de vigília
## (4 s parado em cada) sob investidas de aviso. Qualquer dano no Cinzento ou num lobo do rito
## quebra; sucesso dá `cinzento_acalmado` a quem cumpre os 4 requisitos. Servidor apenas.

const DATA: String = "res://data/historia/rito.json"

var owner: Player
## Participantes (peer ids): o dono e quem estava a `grupo_tiles` dele ao abrir.
var group: PackedInt32Array = []
var pedra: Vector3
var stones: Array[Vector3] = []
var lit: Array[bool] = []
var left: float
var boss: Wolf
var wolves: Array[Wolf] = []
## peer -> {i, left, hp}: pedra sendo acesa por esse jogador.
var channels: Dictionary = {}
var _charge_in: float
var _rng := RandomNumberGenerator.new()


static func cfg() -> Dictionary:
	return Catalog.load_json(DATA)


## Ponto da Pedra do Uivo (lugar nomeado), no chão.
static func pedra_point() -> Vector3:
	var pts: Array = Quests._place_points("pedra_do_uivo")
	if pts.is_empty():
		return Vector3.ZERO
	return WorldLayout.cell_center(floori(pts[0].x), floori(pts[0].y))


## O que falta para `p` receber o desfecho pelo rito (historia §3.5, requisitos 1–3), ou "".
static func missing_story(p: Player) -> String:
	var st: Dictionary = p.stats.story
	if not Story.ending(st).is_empty():
		return "Seu desfecho com o Cinzento já foi escrito."
	if int(st.get("chapter", 0)) < 4 or not "rito_preparado" in st.get("flags", []):
		return "Prepare o rito com a bruxa primeiro."
	if not Story.has_layer_4(st):
		return "Falta ouvir o que há dentro dele: os sonhos ou a bruxa."
	if not "amuleto_bruxa" in st.get("flags", []) and int(st.get("rep", {}).get("raizes", 0)) < int(cfg().get("raizes_min", 100)):
		return "As raízes ainda não confiam em você: devolva o amuleto à bruxa ou chegue a Raízes %d." % int(cfg().get("raizes_min", 100))
	return ""


## Tudo o que falta para `p` abrir o rito agora (requisitos 1–4), ou "".
static func missing(p: Player) -> String:
	var why: String = missing_story(p)
	if why != "":
		return why
	if p.inventory.count("amuleto_seiva") <= 0:
		return "Precisa do Amuleto de seiva."
	if not WorldClock.is_rule_night(WorldClock.day_phase()):
		return "O rito só se abre de noite."
	if p.position.distance_to(pedra_point()) > float(cfg().get("raio_tiles", 6.0)):
		return "Chegue mais perto da Pedra do Uivo."
	return ""


func _init(p: Player, players: Array) -> void:
	_rng.randomize()
	owner = p
	var d: Dictionary = cfg()
	pedra = pedra_point()
	left = float(d.get("duracao_s", 90.0))
	for q: Player in players:
		if q == p or q.position.distance_to(p.position) <= float(d.get("grupo_tiles", 12.0)):
			group.append(q.peer_id)
	for off: Array in d.get("pedras", []):
		var at: Vector3 = WorldLayout.cell_center(floori(pedra.x + float(off[0])), floori(pedra.z + float(off[1])))
		stones.append(at if WorldLayout.is_walkable(at) else pedra)
		lit.append(false)
	_charge_in = _next_charge()


func _next_charge() -> float:
	var r: Array = cfg().get("investida_s", [6.0, 8.0])
	return _rng.randf_range(float(r[0]), float(r[1]))


## Cria o Cinzento do rito e os lobos que rondam, visíveis só para o grupo.
func spawn(world: World) -> void:
	var d: Dictionary = cfg()
	boss = _wolf(world, "RitoCinzento_%d" % owner.peer_id, pedra, String(d.get("variante", "cinzento")))
	for i: int in int(d.get("lobos", 2)):
		var ang: float = TAU * float(i) / maxf(1.0, float(d.get("lobos", 2)))
		wolves.append(_wolf(world, "RitoLobo_%d_%d" % [owner.peer_id, i], pedra + Vector3(cos(ang), 0, sin(ang)) * 3.0, "lobo"))


func _wolf(world: World, n: String, at: Vector3, variant_id: String) -> Wolf:
	var w: Wolf = World.WolfScene.instantiate()
	w.name = n
	w.position = at if WorldLayout.is_walkable(at) else pedra
	w.home = w.position
	w.respawns = false
	w.rite_calm = true
	w.only_peers = group
	world.monsters.add_child(w, true)
	if variant_id != "lobo":
		w.set_variant(variant_id)
	w.set_level(int(Fauna.variant(variant_id).get("nivel", [owner.stats.level])[0]) if variant_id != "lobo" else owner.stats.level)
	return w


## Alguém do grupo feriu o Cinzento ou um lobo do rito?
func broken() -> bool:
	for w: Wolf in [boss] + wolves:
		if is_instance_valid(w) and (not w.hitters.is_empty() or w.hp < w.max_hp):
			return true
	return false


## Pedra de vigília ao alcance de `p` ainda apagada (índice) ou -1.
func stone_near(p: Player) -> int:
	for i: int in stones.size():
		if not lit[i] and Vector2(p.position.x - stones[i].x, p.position.z - stones[i].z).length() <= WorldLayout.INTERACT_RADIUS + 0.5:
			return i
	return -1


## G numa pedra: começa a acender (4 s parado). Devolve "" ou o motivo.
func start_stone(p: Player) -> String:
	var i: int = stone_near(p)
	if i < 0:
		return "longe"
	channels[p.peer_id] = {"i": i, "left": float(cfg().get("pedra_s", 4.0)), "hp": p.stats.hp}
	p.notify("Você firma o pé na pedra de vigília e canta baixo.")
	return ""


## Um passo do rito. Devolve "ok", "sucesso", "quebrado" ou "fim".
func tick(dt: float, players: Dictionary) -> String:
	if broken():
		return "quebrado"
	left -= dt
	if left <= 0.0:
		return "fim"
	for peer: int in channels.keys():
		var p: Player = players.get(peer)
		var c: Dictionary = channels[peer]
		if p == null or p.stats.is_dead() or p.moving or lit[int(c["i"])]:
			channels.erase(peer)  # andou, caiu ou alguém já acendeu: solta
			continue
		if p.stats.hp < float(c["hp"]):  # atingido: os 4 s recomeçam
			c["left"] = float(cfg().get("pedra_s", 4.0))
			c["hp"] = p.stats.hp
			continue
		c["left"] = float(c["left"]) - dt
		if float(c["left"]) <= 0.0:
			lit[int(c["i"])] = true
			channels.erase(peer)
			for q: int in group:
				if players.has(q):
					(players[q] as Player).notify("Uma pedra de vigília acende (%d/%d)." % [lit.count(true), lit.size()])
	if not false in lit:
		return "sucesso"
	_charge_in -= dt
	if _charge_in <= 0.0:
		_charge_in = _next_charge()
		var alive: Array = []
		for q: int in group:
			if players.has(q) and not (players[q] as Player).stats.is_dead():
				alive.append(players[q])
		if not alive.is_empty() and is_instance_valid(boss):
			var d: Dictionary = cfg()
			boss.rite_charge(alive[_rng.randi() % alive.size()], float(d.get("investida_preparo_s", 1.0)),
				float(d.get("investida_tiles", 4.0)), float(d.get("investida_dano", 12)))
	return "ok"


## Tira o Cinzento e os lobos do rito.
func clear() -> void:
	for w: Wolf in [boss] + wolves:
		if is_instance_valid(w):
			w.queue_free()
	wolves.clear()
	boss = null


## Marcas do rito para `peer`: as pedras apagadas (G).
func marks() -> Array:
	var out: Array = []
	for i: int in stones.size():
		if not lit[i]:
			out.append({"p": [stones[i].x, stones[i].z], "t": "usar_em", "g": true, "n": "Pedra de vigília"})
	return out
