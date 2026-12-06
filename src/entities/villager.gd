class_name Villager
extends Node3D
## Aldeão de Pedravale, vila da periferia do Império perto do antigo front (universo
## Magicless, docs/design/regiao-inicial.md seção 0). Anda pela vila no servidor (posição replicada) e conversa
## com o jogador que aperta E por perto (falas no cliente).

## Perfis em dados (ADR-0006; npcs §3.1): data/npcs/<kind>.json com nome, sheet, ficha de
## voz, falas e âncoras por período. KINDS mantém a forma antiga (kind -> [sheet, nome, falas]).
const DATA_DIR: String = "res://data/npcs/"
const PLACES: String = "res://data/npcs/lugares.json"
const KIND_IDS: Array[String] = ["ferreiro", "camponesa", "mercador", "barbeira", "guarda", "curandeira", "crianca",
	"herbolaria", "pescador", "carpinteiro", "viuva", "coveiro", "passante", "bruxa"]
static var KINDS: Dictionary = _load_kinds()
## Segura o NPC parado depois de um G (npcs §3.2).
const HOLD_S: float = 6.0


static func _load_kinds() -> Dictionary:
	var out: Dictionary = {}
	for k: String in KIND_IDS:
		var d: Dictionary = profile(k)
		if not d.is_empty():
			out[k] = [d["sheet"], d["nome"], d["falas"]]
	return out


## Perfil do NPC (vazio se não houver arquivo).
static func profile(k: String) -> Dictionary:
	var path: String = DATA_DIR + k + ".json"
	return Catalog.load_json(path) if FileAccess.file_exists(path) else {}


## Coluna de rotina (npcs §3.2): manhã, tarde, noite, madrugada; o crepúsculo do entardecer
## segue a noite e o do amanhecer a manhã.
static func routine_column(phase: float) -> String:
	var p: float = fposmod(phase, 1.0)
	var period: StringName = WorldClock.period(p)
	if period == &"crepusculo":
		return "noite" if p < 0.75 else "manha"
	return String(period)


const ART: String = "res://assets/art/personagens/%s.png"
const SPEED: float = 0.9
const RADIUS: float = 2.5
const STOP_NEAR_PLAYER: float = 1.4

## Replicados.
@export var kind: String = "camponesa"
@export var facing: int = Dir8.S
@export var moving: bool = false
## Fora do mundo neste período (âncora "ausente": a bruxa de dia, npcs §5). Não fala nem aparece.
@export var absent: bool = false

var home: Vector3 = Vector3.ZERO
## Patrulha (guarda): pontos visitados em ordem; vazio = passeio aleatório perto de home.
var route: Array[Vector3] = []

var _target: Vector3 = Vector3.ZERO
var _wait: float = 0.0
## Casa (tile do mapa) e âncora da coluna atual da rotina.
var house: Vector3 = Vector3.ZERO
var _column: String = ""
var _anchor_radius: float = RADIUS
var _hold_left: float = 0.0
var _route_i: int = 0
var _line: int = 0
var _sprite: AnimatedSprite3D


func _ready() -> void:
	add_to_group("villagers")
	if multiplayer.is_server():
		if home == Vector3.ZERO:
			home = position
		if house == Vector3.ZERO:
			house = home
		_target = position
		_wait = randf_range(0.5, 3.0)
	if World.visuals_enabled():
		_build_visuals()


func display_name() -> String:
	var v: Dictionary = passerby()
	return String(v["nome"]) if not v.is_empty() else KINDS.get(kind, KINDS["camponesa"])[1]


## Passante do momento (npcs §3.1): um de cada vez, troca a cada `rodizio_dias` dias reais.
## Vazio para quem não é passante.
func passerby(unix: float = -1.0) -> Dictionary:
	var vs: Array = profile(kind).get("variantes", [])
	if vs.is_empty():
		return {}
	var t: float = unix if unix >= 0.0 else Time.get_unix_time_from_system()
	var days: int = maxi(1, int(profile(kind).get("rodizio_dias", 2)))
	return vs[int(floor(t / (86400.0 * days))) % vs.size()]


## Próxima fala (cicla pelas falas do tipo).
func next_line() -> String:
	var lines: Array = passerby().get("falas", KINDS.get(kind, KINDS["camponesa"])[2])
	var text: String = lines[_line % lines.size()]
	_line += 1
	return text


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		_server_tick(delta)
	visible = not absent
	if _sprite:
		_update_visuals()


# --- Barks (npcs §3.3, §3.4, §4) ---------------------------------------------------

var _bark_tick: float = 0.0
var _bark_cd: float = randf_range(NpcLines.CD_NPC.x, NpcLines.CD_NPC.y)
## peer -> textos ouvidos deste NPC (os 3 últimos ficam de fora da próxima escolha).
var _heard: Dictionary = {}
var _rng := RandomNumberGenerator.new()


## Servidor: a 2 Hz, para cada jogador a ≤ 5 m respeitando cd_npc e cd_jog, escolhe um bark
## pelo contexto dele e manda só para ele. Devolve quantos barks saíram (testes).
func tick_barks(delta: float, now: float) -> int:
	_bark_cd -= delta
	_bark_tick += delta
	if _bark_tick < 1.0 / NpcLines.TICK_HZ:
		return 0
	_bark_tick = 0.0
	if _bark_cd > 0.0:
		return 0
	var lines: Array = profile(kind).get("barks", []) + news_lines(kind)
	if lines.is_empty():
		return 0
	for p: Node in get_tree().get_nodes_in_group("players"):
		if not p is Player or (p as Player).stats == null:
			continue
		var pl: Player = p
		if pl.position.distance_to(position) > NpcLines.BARK_RADIUS or now - pl.last_bark_at < NpcLines.CD_PLAYER:
			continue
		var heard: Array = _heard.get(pl.peer_id, [])
		var text: String = NpcLines.pick(lines, pl.npc_context(routine_column(WorldClock.day_phase())), heard, _rng)
		if text == "":
			continue
		heard.append(text)
		_heard[pl.peer_id] = heard.slice(maxi(0, heard.size() - NpcLines.RECENT))
		pl.last_bark_at = now
		pl.send_bark(String(name), text.substr(0, NpcLines.BARK_MAX))
		_bark_cd = randf_range(NpcLines.CD_NPC.x, NpcLines.CD_NPC.y)
		return 1
	return 0


## Notícias do servidor por tipo de aldeão (a primeira Obra-prima de uma receita, oficios §3.7):
## kind -> [[texto, até (unix)]]. Viram barks de peso alto até vencer.
static var news: Dictionary = {}


static func add_news(k: String, text: String, until_unix: float) -> void:
	if k == "":
		return
	var list: Array = news.get(k, [])
	list.append([text, until_unix])
	news[k] = list


## Barks de notícia ainda válidos deste tipo.
static func news_lines(k: String, now_unix: float = -1.0) -> Array:
	var now: float = now_unix if now_unix >= 0.0 else WorldClock.now()
	var out: Array = []
	for n: Array in news.get(k, []):
		if float(n[1]) > now:
			out.append({"texto": String(n[0]), "cond": {}, "peso": 5, "prio": 1})
	return out


## Servidor: fala de conversa para o jogador (npcs §3.4): genéricas do perfil (ou do passante)
## e conversas com condição, sem repetir as 3 últimas que esse jogador ouviu.
func talk_line(pl: Player) -> String:
	var lines: Array = []
	for t: Variant in passerby().get("falas", profile(kind).get("falas", [])):
		lines.append({"texto": String(t), "cond": {}, "peso": 1, "prio": 0})
	lines.append_array(profile(kind).get("conversa", []))
	var key: String = "g%d" % pl.peer_id
	var heard: Array = _heard.get(key, [])
	var text: String = NpcLines.pick(lines, pl.npc_context(routine_column(WorldClock.day_phase())), heard, _rng, next_line())
	heard.append(text)
	_heard[key] = heard.slice(maxi(0, heard.size() - NpcLines.RECENT))
	return text


## Cliente: balão do bark sobre o NPC por 3,5 s e marcador de missão (! / ?).
var _bubble: Label3D
var _bubble_left: float = 0.0
var _quest_badge: Label3D
var _quest_badge_state: String = ""


## Sinalização visual de missão sobre o NPC ("entrega" = ? dourado, "historia" = ! dourado,
## "secundaria" = ! azul-claro, "" = oculto). Só no cliente.
func set_quest_badge(status: String) -> void:
	if status == _quest_badge_state:
		return
	_quest_badge_state = status
	if not World.visuals_enabled():
		return
	if status == "":
		if _quest_badge:
			_quest_badge.visible = false
		return
	if _quest_badge == null:
		_quest_badge = Label3D.new()
		_quest_badge.name = "QuestBadge"
		_quest_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_quest_badge.position = Vector3(0, 2.05, 0)
		_quest_badge.pixel_size = 0.009
		_quest_badge.font_size = 34
		_quest_badge.outline_size = 10
		_quest_badge.no_depth_test = true
		add_child(_quest_badge)
	match status:
		"entrega":
			_quest_badge.text = "?"
			_quest_badge.modulate = Color("#f7d560")
		"historia":
			_quest_badge.text = "!"
			_quest_badge.modulate = Color("#f7d560")
		_:
			_quest_badge.text = "!"
			_quest_badge.modulate = Color("#8fd3ff")
	_quest_badge.visible = not absent


func show_bark(text: String, seconds: float = NpcLines.BARK_S) -> void:
	SpeechLog.record(display_name(), text)
	if not World.visuals_enabled():
		return
	if _bubble == null:
		_bubble = Label3D.new()
		_bubble.set_meta(&"speech_bubble", true)
		_bubble.set_meta(&"speaker", display_name())
		_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_bubble.position = Vector3(0, 2.3, 0)
		_bubble.pixel_size = 0.006
		_bubble.font_size = 26
		_bubble.outline_size = 8
		_bubble.no_depth_test = true
		_bubble.width = 360.0
		_bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_bubble.modulate = Color(1, 0.97, 0.88)
		add_child(_bubble)
	_bubble.text = text
	_bubble.visible = true
	_bubble_left = seconds if seconds > 0.0 else Nameplates.bubble_duration(text)


## Servidor: um jogador apertou G aqui; o NPC fica parado HOLD_S s (npcs §3.2).
func hold(seconds: float = HOLD_S) -> void:
	_hold_left = seconds
	moving = false


## Ponto da âncora da coluna (lugar nomeado, casa ou rota).
func anchor_point(column: String) -> Vector3:
	var a: Dictionary = profile(kind).get("ancoras", {}).get(column, {})
	var where: String = String(a.get("lugar", "casa"))
	if where == "casa" or where == "rota":
		return house
	var t: Variant = Catalog.load_json(PLACES).get("lugares", {}).get(where)
	if t is Array and int(t[0]) >= 0 and int(t[1]) >= 0 and int(t[0]) < WorldLayout.width() and int(t[1]) < WorldLayout.height():
		var p: Vector3 = WorldLayout.cell_center(int(t[0]), int(t[1]))
		if WorldLayout.is_walkable(p):
			return p
	return house


func _follow_routine() -> void:
	var col: String = routine_column(WorldClock.day_phase())
	if col == _column:
		return
	_column = col  # mudou o período: anda até a nova âncora (npcs §3.2)
	var a: Dictionary = profile(kind).get("ancoras", {}).get(col, {})
	_patrol = String(a.get("lugar", "")) == "rota" and not route.is_empty()
	absent = String(a.get("lugar", "")) == "ausente"
	_anchor_radius = float(a.get("raio", RADIUS))
	home = anchor_point(col)
	_target = home
	_wait = 0.0


var _patrol: bool = true

# --- Escolta (passo "escoltar", missoes §3.3) ------------------------------------------

## Vida de quem é escoltado; os demais aldeões não tomam dano.
const ESCORT_HP: int = 60

## Jogador escoltando; null = aldeão comum.
var escort_owner: Node3D
## Rota da escolta, em ordem (o último ponto é o destino).
var escort_route: Array[Vector3] = []
var escort_done: bool = false
## Fala ao partir (do passo, "fala_inicio").
var escort_line: String = ""
var escort_dead: bool = false
var hp: int = ESCORT_HP
var _escort_i: int = 0
var _escort_started: bool = false


## Dano no escoltado (feras, eventos). Retorna true se este golpe o derrubou.
func server_take_damage(amount: int, _attacker: Node3D = null) -> bool:
	if escort_owner == null or escort_dead:
		return false
	hp = maxi(0, hp - amount)
	escort_dead = hp <= 0
	return escort_dead


## Anda a rota da escolta: começa quando o dono chega perto e espera se ele fica para trás.
func _tick_escort(delta: float) -> void:
	moving = false
	if escort_done or escort_dead or not is_instance_valid(escort_owner):
		return
	var r: Dictionary = Quests.live_rules("escolta")
	var gap: float = escort_owner.position.distance_to(position)
	if not _escort_started:
		if gap > float(r.get("inicio_tiles", 4)):
			facing = Dir8.from_world(escort_owner.position - position)
			return
		_escort_started = true
		if escort_line != "":
			show_bark(escort_line, 3.0)
	if gap > float(r.get("espera_tiles", 6)):
		facing = Dir8.from_world(escort_owner.position - position)
		return
	if _escort_i >= escort_route.size():
		escort_done = true
		return
	var to: Vector3 = escort_route[_escort_i] - position
	to.y = 0
	if to.length() <= 0.2:
		_escort_i += 1
		escort_done = _escort_i >= escort_route.size()
		return
	var motion: Vector3 = to.normalized() * minf(SPEED * delta, to.length())
	position = WorldLayout.slide(position, motion, 0.25)
	moving = true
	facing = Dir8.from_world(motion)


func _server_tick(delta: float) -> void:
	if escort_owner != null:
		tick_barks(delta, Time.get_ticks_msec() / 1000.0)
		_tick_escort(delta)
		return
	_follow_routine()
	if absent:
		moving = false
		return
	tick_barks(delta, Time.get_ticks_msec() / 1000.0)
	if _hold_left > 0.0:  # alguém apertou G: fica parado olhando para ele
		_hold_left -= delta
		moving = false
		return
	var to: Vector3 = _target - position
	to.y = 0
	if to.length() < 0.1:
		moving = false
		var near: Node3D = _nearest_player(STOP_NEAR_PLAYER)
		if near:  # parado, vira o rosto para quem passa perto (não congela)
			facing = Dir8.from_world(near.position - position)
		_wait -= delta
		if _wait <= 0.0:
			_pick_target()
		return
	var before: Vector3 = position
	var motion: Vector3 = to.normalized() * minf(SPEED * delta, to.length())
	position = WorldLayout.slide(position, motion, 0.25)
	moving = true
	facing = Dir8.from_world(motion)
	if position.is_equal_approx(before):
		_target = position  # bloqueado: espera e escolhe outro destino


func _nearest_player(r: float) -> Node3D:
	for p: Node3D in get_tree().get_nodes_in_group("players"):
		var d: Vector3 = p.position - position
		d.y = 0
		if d.length() < r:
			return p
	return null


func _pick_target() -> void:
	if route.is_empty() or not _patrol:
		if _anchor_radius <= 0.0:
			_target = home
			_wait = 1.0
			return
		_wait = randf_range(2.0, 6.0)
		for _i: int in 8:
			var p: Vector3 = home + Vector3(randf_range(-_anchor_radius, _anchor_radius), 0, randf_range(-_anchor_radius, _anchor_radius))
			if WorldLayout.is_walkable(p):
				_target = p
				return
	else:
		_wait = randf_range(1.0, 2.5)
		_route_i = (_route_i + 1) % route.size()
		_target = route[_route_i]


# --- Visual (cliente) ---------------------------------------------------------

func _build_visuals() -> void:
	var png: String = ART % KINDS.get(kind, KINDS["camponesa"])[0]
	if not SpriteSheet.exists(png):  # sem arte própria ainda: usa a da camponesa
		png = ART % KINDS["camponesa"][0]
	if not SpriteSheet.exists(png):
		png = Player.SHEET
	_sprite = SpriteSheet.make_animated(png)
	add_child(_sprite)
	add_child(SpriteSheet.make_shadow(0.7 if kind != "crianca" else 0.5))
	var motion := SpriteMotion.new()  # respiração dessincronizada (personagens §3.2)
	motion.profile = MotionProfile.for_kind("aldeao")
	_sprite.add_child(motion)


func _update_visuals() -> void:
	if _quest_badge:
		_quest_badge.visible = _quest_badge_state != "" and not absent
	if _bubble and _bubble.visible:
		_bubble_left -= get_physics_process_delta_time()
		_bubble.visible = _bubble_left > 0.0
	var has_idle: bool = DirAnim.has_eight_directions(_sprite.sprite_frames, "parado")
	var action: String = "andar" if moving else ("parado" if has_idle else "andar")
	var pick: Array = DirAnim.resolve(_sprite.sprite_frames, action, facing, Player.LEGACY_ANIMS)
	var anim: StringName = pick[0]
	_sprite.flip_h = pick[1]
	DirAnim.switch(_sprite, anim)  # virar mantém o quadro do passo
	if moving or has_idle:
		if not _sprite.is_playing():
			_sprite.play(anim)
	else:
		_sprite.pause()
		_sprite.frame = 0
