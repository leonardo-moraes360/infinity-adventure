class_name Animal
extends Node3D
## Animal da floresta. IA no servidor conforme o temperamento (Fauna); o cliente desenha.
## Entra no mesmo grupo "targets" do lobo: pode ser atacado e dá XP.

const ART: String = "res://assets/art/animais/%s.png"

## Replicados.
@export var species: String = "coelho"
@export var hp: int = 1
@export var facing: int = Dir8.SL
@export var moving: bool = false
@export var flying: bool = false
@export var attack_seq: int = 0

var home: Vector3 = Vector3.ZERO
var xp_reward: int = 0
var potion_drop_chance: float = Fauna.POTION_DROP_CHANCE

var _def: Dictionary
var _target: Node3D  ## perseguido (revida/agressivo) ou de quem foge
var _attack_cd: float = 0.0
var _respawn_left: float = 0.0
var _wander_target: Vector3 = Vector3.ZERO
var _wander_wait: float = 0.0
var _sprite: AnimatedSprite3D
var _shadow: Node3D
var _last_hp: int = -1
var _last_attack_seq: int = 0
var _attack_anim_left: float = 0.0


func _ready() -> void:
	_def = Fauna.get_def(species)
	add_to_group("animals")
	add_to_group("targets")
	xp_reward = _def["xp"]
	if multiplayer.is_server():
		hp = _def["hp"]
		if home == Vector3.ZERO:
			home = position
		_wander_target = position
		_wander_wait = randf_range(0.0, 3.0)
	if World.visuals_enabled():
		_build_visuals()


func display_name() -> String:
	return _def["name"]


func is_dead() -> bool:
	return hp <= 0


func max_hp() -> int:
	return _def["hp"]


## Aplica dano. Retorna true se este golpe matou o animal.
func server_take_damage(amount: int, attacker: Node3D) -> bool:
	if is_dead():
		return false
	hp = maxi(0, hp - amount)
	if is_dead():
		_respawn_left = Fauna.RESPAWN_TIME
		moving = false
		flying = false
		_target = null
		return true
	if attacker:
		_target = attacker  # foge dele ou revida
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
			hp = _def["hp"]
			position = home
			_wander_target = home
		return
	_forget_target()
	match int(_def["temperament"]):
		Fauna.Temperament.FOGE:
			_tick_flee(delta)
		Fauna.Temperament.REVIDA:
			if _target:
				_tick_chase(delta)
			else:
				_wander(delta)
		Fauna.Temperament.AGRESSIVO:
			if _target == null:
				_target = _nearest_player(_def["aggro_radius"])
			if _target:
				_tick_chase(delta)
			else:
				_wander(delta)


func _forget_target() -> void:
	if _target == null:
		return
	var gone: bool = not is_instance_valid(_target) or (_target is Player and (_target as Player).stats.is_dead())
	if gone or _target.position.distance_to(home) > Fauna.LEASH_RADIUS:
		_target = null


func _nearest_player(radius: float) -> Node3D:
	var best: Node3D = null
	var best_d: float = radius
	for p: Player in get_tree().get_nodes_in_group("players"):
		if p.stats == null or p.stats.is_dead():
			continue
		var d: float = p.position.distance_to(position)
		if d < best_d and p.position.distance_to(home) <= Fauna.LEASH_RADIUS:
			best_d = d
			best = p
	return best


func _tick_flee(delta: float) -> void:
	var threat: Node3D = _target if _target else _nearest_player(_def["fear_radius"])
	if threat and threat.position.distance_to(position) < _def["fear_radius"] * 2.0:
		var away: Vector3 = position - threat.position
		away.y = 0
		if away.length_squared() < 0.0001:
			away = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
		var dir: Vector3 = away.normalized()
		# não foge para longe de casa: puxa de volta quando passa da coleira
		var to_home: Vector3 = home - position
		if to_home.length() > Fauna.LEASH_RADIUS * 0.7:
			dir = (dir + to_home.normalized()).normalized()
		flying = _def.get("voa", false)
		_move(dir * _def["flee_speed"] * delta, flying)
		return
	_target = null
	flying = false
	_wander(delta)


func _tick_chase(delta: float) -> void:
	var to_target: Vector3 = _target.position - position
	to_target.y = 0
	if to_target.length() > _def["attack_range"]:
		_move(to_target.normalized() * _def["chase_speed"] * delta)
		return
	moving = false
	facing = Dir8.from_world(to_target)
	if _attack_cd <= 0.0:
		_attack_cd = _def["attack_cooldown"]
		attack_seq += 1
		if _target.has_method("server_take_damage"):
			_target.server_take_damage(_def["damage"])


func _wander(delta: float) -> void:
	var to: Vector3 = _wander_target - position
	to.y = 0
	if to.length() < 0.1:
		moving = false
		_wander_wait -= delta
		if _wander_wait <= 0.0:
			_wander_wait = randf_range(1.5, 5.0)
			var r: float = Fauna.WANDER_RADIUS
			_wander_target = home + Vector3(randf_range(-r, r), 0, randf_range(-r, r))
		return
	var before: Vector3 = position
	_move(to.normalized() * minf(_def["speed"] * delta, to.length()))
	if position.is_equal_approx(before):
		_wander_target = position


func _move(motion: Vector3, fly: bool = false) -> void:
	if fly:
		var next: Vector3 = position + motion
		next.x = clampf(next.x, 0.5, WorldLayout.width() - 0.5)
		next.z = clampf(next.z, 0.5, WorldLayout.height() - 0.5)
		position = next
	else:
		position = WorldLayout.slide(position, motion, 0.25)
	moving = true
	if motion.length_squared() > 0.000001:
		facing = Dir8.from_world(motion)


# --- Visual (cliente) ---------------------------------------------------------

func _build_visuals() -> void:
	var png: String = ART % species
	if not SpriteSheet.exists(png):
		return
	_sprite = SpriteSheet.make_animated(png)
	add_child(_sprite)
	_shadow = SpriteSheet.make_shadow(_def["shadow"])
	add_child(_shadow)


func _update_visuals() -> void:
	visible = not is_dead()
	if _last_hp >= 0 and hp < _last_hp:
		FloatingText.spawn(self, "-%d" % (_last_hp - hp), Color(1, 0.9, 0.4))
		var tween: Tween = create_tween()
		_sprite.modulate = Color(1, 0.45, 0.45)
		tween.tween_property(_sprite, "modulate", Color.WHITE, 0.2)
	_last_hp = hp
	if attack_seq != _last_attack_seq:
		_last_attack_seq = attack_seq
		_attack_anim_left = 0.45
	_attack_anim_left -= get_physics_process_delta_time()
	var action: String = "andar"
	if _attack_anim_left > 0.0:
		action = "atacar"
	elif flying:
		action = "voar"
	var pick: Array = DirAnim.resolve(_sprite.sprite_frames, action, facing, {})
	var anim: StringName = pick[0]
	if _sprite.animation != anim:
		_sprite.play(anim)
	if moving or flying or _attack_anim_left > 0.0:
		if not _sprite.is_playing():
			_sprite.play(anim)
	else:
		_sprite.pause()
		_sprite.frame = 0
	_shadow.visible = not is_dead()
