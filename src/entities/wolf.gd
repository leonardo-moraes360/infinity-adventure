class_name Wolf
extends Node3D
## Lobo da Mata dos Lobos. IA e combate rodam no servidor; o cliente desenha.

const SHEET: String = "res://assets/art/monstros/lobo.png"
const MAX_HP: int = 30
const DAMAGE: int = 7
const ATTACK_RANGE: float = 1.1
const ATTACK_COOLDOWN: float = 1.4
const AGGRO_RADIUS: float = 5.5
const LEASH_RADIUS: float = 10.0
const CHASE_SPEED: float = 2.6
const WANDER_SPEED: float = 1.1
const RESPAWN_TIME: float = 15.0
const POTION_DROP_CHANCE: float = 0.35

## Replicados.
@export var hp: int = MAX_HP
@export var facing_left: bool = false
@export var moving: bool = false
@export var attack_seq: int = 0

var home: Vector3 = Vector3.ZERO
var xp_reward: int = 40

var _attack_cd: float = 0.0
var _respawn_left: float = 0.0
var _wander_target: Vector3 = Vector3.ZERO
var _wander_wait: float = 0.0
var _target: Player
var _sprite: AnimatedSprite3D
var _bar: Node3D
var _bar_fill: MeshInstance3D
var _last_hp: int = MAX_HP
var _last_attack_seq: int = 0


func _ready() -> void:
	add_to_group("wolves")
	if multiplayer.is_server():
		if home == Vector3.ZERO:
			home = position
		_wander_target = position
	if World.visuals_enabled():
		_build_visuals()


func is_dead() -> bool:
	return hp <= 0


## Aplica dano. Retorna true se este golpe matou o lobo.
func server_take_damage(amount: int, attacker: Player) -> bool:
	if is_dead():
		return false
	hp = maxi(0, hp - amount)
	if attacker and not attacker.stats.is_dead():
		_target = attacker
	if is_dead():
		_respawn_left = RESPAWN_TIME
		moving = false
		_target = null
		return true
	return false


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		_server_tick(delta)
	if _sprite:
		_update_visuals()


func _server_tick(delta: float) -> void:
	_attack_cd = maxf(0.0, _attack_cd - delta)
	if is_dead():
		_respawn_left -= delta
		if _respawn_left <= 0.0:
			hp = MAX_HP
			position = home
			_wander_target = home
		return
	_pick_target()
	if _target:
		var to_target: Vector3 = _target.position - position
		to_target.y = 0
		if to_target.length() > ATTACK_RANGE:
			_move(to_target.normalized() * CHASE_SPEED * delta)
		else:
			moving = false
			facing_left = Iso.world_to_screen(to_target).x < 0.0
			if _attack_cd <= 0.0:
				_attack_cd = ATTACK_COOLDOWN
				attack_seq += 1
				_target.server_take_damage(DAMAGE)
	else:
		_wander(delta)


func _pick_target() -> void:
	if _target and (not is_instance_valid(_target) or _target.stats.is_dead() or _target.position.distance_to(home) > LEASH_RADIUS):
		_target = null
	if _target:
		return
	var best: float = AGGRO_RADIUS
	for p: Player in get_tree().get_nodes_in_group("players"):
		if p.stats == null or p.stats.is_dead():
			continue
		var d: float = p.position.distance_to(position)
		if d < best and p.position.distance_to(home) <= LEASH_RADIUS:
			best = d
			_target = p


func _wander(delta: float) -> void:
	var to: Vector3 = _wander_target - position
	to.y = 0
	if to.length() < 0.1:
		moving = false
		_wander_wait -= delta
		if _wander_wait <= 0.0:
			_wander_wait = randf_range(2.0, 4.5)
			_wander_target = home + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
		return
	var before: Vector3 = position
	_move(to.normalized() * minf(WANDER_SPEED * delta, to.length()))
	if position.is_equal_approx(before):
		_wander_target = position  # bloqueado: escolhe outro destino depois


func _move(motion: Vector3) -> void:
	position = WorldLayout.slide(position, motion, 0.3)
	moving = true
	if absf(Iso.world_to_screen(motion).x) > 0.001:
		facing_left = Iso.world_to_screen(motion).x < 0.0


# --- Visual (cliente) ---------------------------------------------------------

func _build_visuals() -> void:
	_sprite = AnimatedSprite3D.new()
	_sprite.sprite_frames = SpriteSheet.load_frames(SHEET)
	SpriteSheet.configure(_sprite)
	SpriteSheet.feet_pivot(_sprite, 24.0)
	add_child(_sprite)
	_sprite.play(&"walk")
	_bar = Node3D.new()
	_bar.position = Vector3(0, 1.25, 0)
	add_child(_bar)
	_bar.add_child(_bar_quad(Color(0.1, 0.08, 0.12), 0.0))
	_bar_fill = _bar_quad(Color(0.85, 0.2, 0.2), 0.001)
	_bar.add_child(_bar_fill)


func _bar_quad(color: Color, z: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.8, 0.08)
	m.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.albedo_color = color
	mat.no_depth_test = true
	mat.render_priority = 1 if z > 0.0 else 0
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


func _update_visuals() -> void:
	visible = not is_dead()
	_sprite.flip_h = facing_left
	if attack_seq != _last_attack_seq:
		_last_attack_seq = attack_seq
		_sprite.play(&"attack")
		get_tree().create_timer(0.35).timeout.connect(func() -> void: _sprite.play(&"walk"))
	elif _sprite.animation == &"walk":
		if moving and not _sprite.is_playing():
			_sprite.play(&"walk")
		elif not moving:
			_sprite.pause()
	if hp < _last_hp:
		FloatingText.spawn(self, "-%d" % (_last_hp - hp), Color(1, 0.9, 0.4))
		var tween: Tween = create_tween()
		_sprite.modulate = Color(1, 0.45, 0.45)
		tween.tween_property(_sprite, "modulate", Color.WHITE, 0.2)
	_last_hp = hp
	var ratio: float = float(hp) / MAX_HP
	_bar.visible = ratio < 1.0 and not is_dead()
	_bar_fill.scale.x = maxf(0.001, ratio)
