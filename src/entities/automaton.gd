class_name Automaton
extends Node3D
## Resto da guerra do front (bestiário §3.6): máquina de circuito que segue ordens velhas e caça
## quem tem Graça (V6). Esta versão traz a Sentinela de trincheira: fixa, acorda quando percebe
## alguém, mira pela regra de Automata, acende as runas para o alvo com Graça e atira um arpão
## em linha com aviso de 1 s; é fraca pelas costas. O servidor simula; o cliente desenha.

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
	hp = maxi(0, hp - amount)
	awake = true
	_mood["asleep"] = false
	if is_dead():
		rune_on = false
		windup_left = 0.0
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
		return
	_cd = maxf(0.0, _cd - delta)
	if windup_left > 0.0:  # preparo: a mira não troca (o aviso lido continua valendo)
		windup_left -= delta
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
	if _cd <= 0.0:
		_start_windup()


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
	var id: int = Automata.pick_target(kind, cands, taken, is_control(), Weather.perception_factor(position))
	return by_id.get(id) if id >= 0 else null


func _start_windup() -> void:
	var d: Dictionary = Automata.def(kind)
	var extra: float = float(Automata.rules().get("preparo_clima", {}).get(String(Weather.state_at_pos(position, WorldClock.now())), 0.0))
	windup_left = float(d.get("preparo", 1.0)) + extra
	rune_on = _target is Player and (_target as Player).stats.has_grace()  # runas voltadas para quem tem Graça
	_cd = float(d.get("recarga", 2.5)) + windup_left


## Fim do preparo: arpão em linha; acerta se o alvo ainda está ao alcance.
func _fire() -> void:
	rune_on = false
	if _target is Player and is_instance_valid(_target):
		(_target as Player).server_incoming_bite(self, float(damage), float(Automata.def(kind).get("alcance", 7.0)))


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


func _update_visuals() -> void:
	visible = not is_dead()
	_visual.rotation.y = atan2(aim_dir.x, aim_dir.y)
	var glow: StandardMaterial3D = _runes.material_override
	glow.albedo_color = Color("#7fe6f2") if rune_on else (Color("#3f8790") if awake else Color("#3a5a60"))
