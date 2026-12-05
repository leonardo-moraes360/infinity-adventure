class_name Automaton
extends Node3D
## Resto da guerra do front (bestiário §3.6): máquina de circuito que segue ordens velhas e caça
## quem tem Graça (V6). Tipos em data/fauna/automatos.json:
## - Sentinela de trincheira: fixa, arpão com aviso de 1 s, fraca pelas costas.
## - Rastejante de arame: enxame que corre e corta rápido, deixando Lento.
## - Andador de cerco: lento; investida em linha e, depois dela, núcleo exposto 3 s (dano ×2).
## - Mula de carga: neutra, anda numa rota; atacada, foge e larga a carga.
## - Caixa de suprimento: objeto quebrável.
## Ecos do Estilhaço (§3.7), na mesma entidade porque também seguem um padrão sem vontade:
## - Eco de trincheira: repete o último movimento num padrão fixo; dispersa e volta em 60 s.
## - Enxame de estilhaços: cristais que flutuam juntos, puxados forte pela Carga.
## O servidor simula; o cliente desenha.

signal died

## Replicados.
@export var kind: String = "sentinela"
@export var hp: int = 60
@export var facing: int = Dir8.S
@export var awake: bool = false
## Runas acesas para o alvo com Graça (aviso de mira) e o preparo do arpão em curso.
@export var rune_on: bool = false
@export var windup_left: float = 0.0
@export var level: int = 12
## Para onde aponta, no chão (x, z): costas e desenho.
@export var aim_dir: Vector2 = Vector2(0, 1)
## Núcleo do andador exposto depois da investida (dano ×2).
@export var core_exposed: bool = false
@export var moving: bool = false

## Marca lida pelo pet (medo) e pelas regras: é autômato.
var automato: bool = true
var species: String = "sentinela"
var max_hp: int = 60
var damage: int = 10
var xp_reward: int = 50
var potion_drop_chance: float = 0.0
var hit_material: int = HitEvent.Mat.PLACA
var status: StatusEffects = StatusEffects.new()
var home: Vector3 = Vector3.ZERO
var respawns: bool = false
## Para o pet: "dormindo" = desligada (medo só de autômato acordado).
var _mood: Dictionary = {"asleep": true}
var _target: Node3D
var _hit_by: Dictionary = {}  # peer -> s do último golpe dele
var _cd: float = 0.0
var _asleep_left: float = 0.0
var _t: float = 0.0
var _visual: Node3D
var _core_left: float = 0.0
var _route: Array[Vector3] = []
var _route_i: int = 0
var _fleeing: bool = false
var _cargo_dropped: bool = false
var motion: Motion = Motion.new()
var _respawn_left: float = 0.0
var _phase_t: float = 0.0
var _runes: MeshInstance3D


func _ready() -> void:
	add_to_group("targets")
	add_to_group("automata")
	if multiplayer.is_server():
		_apply_def()
		if home == Vector3.ZERO:
			home = position
	if World.visuals_enabled():
		_build_visuals()


func _apply_def() -> void:
	var d: Dictionary = Automata.def(kind)
	species = kind
	if bool(d.get("objeto", false)) or bool(d.get("nao_maquina", false)):
		automato = false  # caixa, eco e enxame não são máquinas do front
	if bool(d.get("fixa", false)):
		motion = null  # fixa: não é empurrada
	max_hp = int(d.get("hp", 60))
	hp = max_hp
	damage = int(d.get("damage", 10))
	xp_reward = int(d.get("xp", 50))


func display_name() -> String:
	return String(Automata.def(kind).get("nome", "Autômato"))


func is_dead() -> bool:
	return hp <= 0


## É de controle (conta no teto de 2 por alvo)?
func is_control() -> bool:
	return String(Automata.def(kind).get("papel", "")) == "controle"


## Alvo atual (para o teto de travamento).
func target() -> Node3D:
	return _target


## Dano. Pelas costas (fora do cone para onde olha) vale ×costas_mult. Devolve true se caiu.
func server_take_damage(amount: int, attacker: Node3D) -> bool:
	if is_dead():
		return false
	if attacker != null:
		var to: Vector3 = attacker.position - position
		to.y = 0
		if to.length() > 0.01 and Vector3(aim_dir.x, 0, aim_dir.y).dot(to.normalized()) < -0.2:
			amount = roundi(amount * float(Automata.def(kind).get("costas_mult", 1.5)))  # fraca pelas costas
		if attacker is Player:
			_hit_by[(attacker as Player).peer_id] = _t
	if core_exposed:
		amount = roundi(amount * float(Automata.def(kind).get("nucleo_mult", 2.0)))  # núcleo exposto
	if kind == "mula" and not _cargo_dropped:  # atacada: foge e larga a carga
		_drop_cargo(attacker)
	hp = maxi(0, hp - amount)
	awake = true
	_mood["asleep"] = false
	if is_dead():
		rune_on = false
		windup_left = 0.0
		if kind == "eco":
			_respawn_left = float(Automata.def(kind).get("volta_s", 60.0))
		died.emit()
		return true
	return false


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		server_tick(delta)
	if _visual:
		_update_visuals()


## Um passo do servidor.
func server_tick(delta: float) -> void:
	_t += delta
	if is_dead():
		if kind == "eco":  # dispersa e volta depois
			_respawn_left -= delta
			if _respawn_left <= 0.0:
				hp = max_hp
				position = home
				_phase_t = 0.0
		return
	_cd = maxf(0.0, _cd - delta)
	var d: Dictionary = Automata.def(kind)
	if bool(d.get("objeto", false)):
		return
	if kind == "mula":
		_tick_mule(delta)
		return
	if kind == "eco":
		_tick_echo(delta)
		return
	if core_exposed:
		_core_left -= delta
		core_exposed = _core_left > 0.0
		moving = false
		return
	if motion != null and motion.active():  # investida ou empurrão em curso
		position = motion.step(position)
		moving = true
		return
	if windup_left > 0.0:  # preparo: a mira não troca (o aviso lido continua valendo)
		windup_left -= delta
		moving = false
		if windup_left <= 0.0:
			_fire()
		return
	_target = _choose()
	if _target == null:
		_asleep_left += delta
		if _asleep_left >= float(Automata.def(kind).get("dormir_s", 6.0)):
			awake = false
			_mood["asleep"] = true
		rune_on = false
		return
	_asleep_left = 0.0
	awake = true
	_mood["asleep"] = false
	var to: Vector3 = _target.position - position
	to.y = 0
	facing = Dir8.from_world(to)
	if to.length() > 0.01:
		aim_dir = Vector2(to.x, to.z).normalized()
	var reach: float = float(d.get("alcance", 7.0))
	if not bool(d.get("fixa", false)) and to.length() > reach * (3.0 if kind == "andador" else 1.0):
		moving = true  # anda até o alcance (a investida do andador começa de mais longe)
		position = WorldLayout.slide(position, to.normalized() * float(d.get("velocidade", 1.0)) * delta, 0.3)
		return
	moving = false
	if _cd <= 0.0:
		_start_windup()


## Eco: vai e volta no mesmo trecho e golpeia à frente num ritmo fixo, sem escolher alvo.
func _tick_echo(delta: float) -> void:
	var d: Dictionary = Automata.def(kind)
	_phase_t += delta
	var cycle: float = float(d.get("ciclo_s", 2.4))
	var u: float = fposmod(_phase_t, cycle * 2.0) / cycle  # 0..2: ida e volta
	var along: float = (u if u < 1.0 else 2.0 - u) * float(d.get("padrao_m", 3.0))
	var before: Vector3 = position
	position = home + Vector3(along, 0, 0)
	moving = position.distance_to(before) > 0.001
	aim_dir = Vector2(1 if u < 1.0 else -1, 0)
	if windup_left > 0.0:
		windup_left -= delta
		if windup_left <= 0.0:
			for p: Node in get_tree().get_nodes_in_group("players"):
				var pl: Player = p as Player
				if pl != null and pl.stats != null and not pl.stats.is_dead():
					pl.server_incoming_bite(self, float(damage), float(d.get("alcance", 1.5)))
		return
	if fposmod(_phase_t, cycle) < delta:  # golpe no início de cada trecho
		windup_left = float(d.get("preparo", 0.5))


## Alvo pela regra de Automata (fim de ciclo): candidatos vivos com Graça/núcleo quente/golpe recente.
func _choose() -> Node3D:
	var cands: Array = []
	var by_id: Dictionary = {}
	for p: Node in get_tree().get_nodes_in_group("players"):
		var pl: Player = p as Player
		if pl == null or pl.stats == null or pl.stats.is_dead():
			continue
		var d: float = Vector2(pl.position.x - position.x, pl.position.z - position.z).length()
		var hot: bool = pl.stats.has_grace() and pl._now() - float(pl.last_grace_at) <= float(Automata.rules().get("nucleo_quente_s", 5.0))
		cands.append({"id": pl.peer_id, "dist": d, "grace": pl.stats.has_grace(), "hot": hot,
			"hit_ago": _t - float(_hit_by[pl.peer_id]) if _hit_by.has(pl.peer_id) else INF})
		by_id[pl.peer_id] = pl
	var taken: Dictionary = {}
	if is_control():
		for a: Node in get_tree().get_nodes_in_group("automata"):
			if a == self or not (a as Automaton).is_control() or (a as Automaton).is_dead():
				continue
			var t: Node3D = (a as Automaton).target()
			if t is Player and is_instance_valid(t):
				taken[(t as Player).peer_id] = int(taken.get((t as Player).peer_id, 0)) + 1
	if kind == "enxame":  # sem Graça e com Carga atraem forte (§3.7): o mais perto dentro do raio de cada um
		var best: Player = null
		var best_d: float = INF
		var dd: Dictionary = Automata.def(kind)
		for c: Dictionary in cands:
			var pl: Player = by_id[c["id"]]
			var r: float = float(dd.get("aggro_base", 5.0))
			if not bool(c["grace"]):
				r += minf(float(dd.get("carga_max", 8.0)), float(pl.stats.charge) / float(dd.get("carga_por_tile", 12.5)))
			if float(c["dist"]) <= r * Weather.perception_factor(position) and float(c["dist"]) < best_d:
				best_d = float(c["dist"])
				best = pl
		return best
	var id: int = Automata.pick_target(kind, cands, taken, is_control(), Weather.perception_factor(position))
	return by_id.get(id) if id >= 0 else null


func _start_windup() -> void:
	if String(Automata.def(kind).get("papel", "")) == "neutro":
		return
	var d: Dictionary = Automata.def(kind)
	var extra: float = float(Automata.rules().get("preparo_clima", {}).get(String(Weather.state_at_pos(position, WorldClock.now())), 0.0))
	windup_left = float(d.get("preparo", 1.0)) + extra
	rune_on = _target is Player and (_target as Player).stats.has_grace()  # runas voltadas para quem tem Graça
	_cd = float(d.get("recarga", 2.5)) + windup_left


## Fim do preparo: arpão (sentinela), corte (rastejante) ou investida em linha (andador).
func _fire() -> void:
	rune_on = false
	var d: Dictionary = Automata.def(kind)
	if not (_target is Player and is_instance_valid(_target)):
		return
	var pl: Player = _target
	if kind == "andador":  # investida: anda em linha e acerta quem estiver na frente no fim
		var dir := Vector3(aim_dir.x, 0, aim_dir.y)
		motion.start(position, dir, float(d.get("investida_m", 4.0)), Ticks.from_s(0.5), func() -> void:
			if is_instance_valid(pl):
				pl.server_incoming_bite(self, float(damage), float(d.get("alcance", 1.6)))
			core_exposed = true  # depois da investida o núcleo fica exposto
			_core_left = float(d.get("nucleo_s", 3.0)))
		return
	if pl.server_incoming_bite(self, float(damage), float(d.get("alcance", 7.0))) and d.has("lento_s"):
		pl.status.apply(StatusEffects.Kind.LENTO, float(d["lento_s"]), float(d.get("lento_forca", 0.3)))  # arame: Lento


# --- Mula de carga (neutra) -----------------------------------------------------------------

## Anda numa rota de ida e volta; atacada, foge para longe de quem bateu.
func _tick_mule(delta: float) -> void:
	var d: Dictionary = Automata.def(kind)
	if _route.is_empty():
		_route = [home, home + Vector3(float(d.get("rota_m", 10.0)), 0, 0)]
	var goal: Vector3 = _route[_route_i]
	if _fleeing and _target != null and is_instance_valid(_target):
		var away: Vector3 = position - _target.position
		away.y = 0
		if away.length() >= float(d.get("fuga_m", 6.0)):
			_fleeing = false
		goal = position + away.normalized()
	var to: Vector3 = goal - position
	to.y = 0
	moving = to.length() > 0.2
	if moving:
		position = WorldLayout.slide(position, to.normalized() * float(d.get("velocidade", 1.0)) * (2.0 if _fleeing else 1.0) * delta, 0.3)
		aim_dir = Vector2(to.x, to.z).normalized()
	elif not _fleeing:
		_route_i = (_route_i + 1) % _route.size()


func _drop_cargo(attacker: Node3D) -> void:
	_cargo_dropped = true
	_fleeing = true
	_target = attacker
	var world: World = World.find(self)
	if world == null:
		return
	var owners := PackedInt32Array([(attacker as Player).peer_id]) if attacker is Player else PackedInt32Array()
	for pair: Array in Automata.def(kind).get("carga", []):
		world.drop_item(Items.new_instance(String(pair[0]), int(pair[1])), position, owners)


# --- Cliente ------------------------------------------------------------------------------

func _build_visuals() -> void:
	_visual = Node3D.new()
	add_child(_visual)
	var body := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.9, 0.7, 0.9)
	body.mesh = box
	body.position = Vector3(0, 0.35, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#4a4a44")
	mat.roughness = 0.8
	body.material_override = mat
	_visual.add_child(body)
	var barrel := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.08
	cyl.bottom_radius = 0.1
	cyl.height = 0.8
	barrel.mesh = cyl
	barrel.rotation_degrees.x = 90
	barrel.position = Vector3(0, 0.55, 0.5)
	barrel.material_override = mat
	_visual.add_child(barrel)
	_runes = MeshInstance3D.new()
	var rune := BoxMesh.new()
	rune.size = Vector3(0.6, 0.08, 0.02)
	_runes.mesh = rune
	_runes.position = Vector3(0, 0.5, 0.46)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("#3a5a60")
	_runes.material_override = glow
	_visual.add_child(_runes)


## Escala e cor do visual provisório por tipo (até a arte própria).
const LOOK: Dictionary = {"sentinela": [1.0, "#4a4a44"], "rastejante": [0.45, "#5b4a3a"], "andador": [1.9, "#3e4a4a"],
	"mula": [0.9, "#6b5a40"], "caixa": [0.5, "#7a5a30"], "eco": [0.8, "#8fa3a8"], "enxame": [0.4, "#9fe8f0"]}
var _looked: String = ""


func _update_visuals() -> void:
	visible = not is_dead()
	if _looked != kind:  # o tipo chega no spawn
		_looked = kind
		var look: Array = LOOK.get(kind, LOOK["sentinela"])
		_visual.scale = Vector3.ONE * float(look[0])
		for c: Node in _visual.get_children():
			if c != _runes and c is MeshInstance3D:
				((c as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = Color(String(look[1]))
		_runes.visible = kind != "caixa" and kind != "mula"
	if core_exposed:
		(_runes.material_override as StandardMaterial3D).albedo_color = Color("#ffd27a")  # núcleo exposto
		return
	_visual.rotation.y = atan2(aim_dir.x, aim_dir.y)
	var glow: StandardMaterial3D = _runes.material_override
	glow.albedo_color = Color("#7fe6f2") if rune_on else (Color("#3f8790") if awake else Color("#3a5a60"))
