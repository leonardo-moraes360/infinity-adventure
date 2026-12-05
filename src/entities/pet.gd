class_name Pet
extends Node3D
## Pet de um jogador (D17). O servidor simula: segue o dono e ataca o que o dono acertou
## ou o que o está atacando; o dano conta para o dono (XP e reserva de loot). O cliente só
## desenha. Nesta versão o pet não leva dano.

## Longe do dono além disto, reaparece ao lado dele.
const TELEPORT_DIST: float = 14.0
## Distância em que fica parado perto do dono.
const FOLLOW_DIST: float = 1.8
## Só caça alvos até tantos metros do dono.
const HUNT_RADIUS: float = 7.0
const RADIUS: float = 0.25
const LEGACY_ANIMS: Dictionary = {"andar": "walk", "atacar": "attack"}

## Replicados.
@export var species: String = "lobo"
@export var owner_peer: int = 0
@export var level: int = 1
## Nome dado pelo dono (pets §3.1).
@export var pet_name: String = ""
@export var facing: int = Dir8.S
@export var moving: bool = false
@export var attack_seq: int = 0

## Servidor: dono (Player).
var master: Node3D
var _attack_cd: float = 0.0
var _sprite: AnimatedSprite3D
var _label: Label3D
var _last_attack_seq: int = 0
var _attack_anim_left: float = 0.0


func _ready() -> void:
	add_to_group("pets")
	if World.visuals_enabled():
		_build_visuals()


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		_server_tick(delta)
	if _sprite:
		_update_visuals()


func _server_tick(delta: float) -> void:
	if master == null or not is_instance_valid(master):
		return
	_attack_cd = maxf(0.0, _attack_cd - delta)
	var pet: Dictionary = master.stats.pet
	level = int(pet.get("level", 1))
	if position.distance_to(master.position) > TELEPORT_DIST or master.stats.is_dead():
		position = master.position + Vector3(0.6, 0, 0.6)
		moving = false
		return
	var def: Dictionary = Pets.DEFS[species]
	var target: Node3D = _pick_target()
	var goal: Vector3 = master.position
	var stop: float = FOLLOW_DIST
	if target:
		goal = target.position
		stop = float(def["range"])
	var to: Vector3 = Vector3(goal.x - position.x, 0, goal.z - position.z)
	moving = to.length() > stop
	if moving:
		var step: Vector3 = to.normalized() * float(def["speed"]) * delta
		position = WorldLayout.slide(position, step, RADIUS)
		facing = Dir8.from_world(to)
	elif target and _attack_cd <= 0.0:
		_attack_cd = float(def["cooldown"])
		attack_seq += 1
		facing = Dir8.from_world(to)
		master.server_apply_hit(target, Pets.damage(pet), {"summon": true})


## Alvo: o último que o dono acertou, senão quem está atacando o dono, perto dele.
func _pick_target() -> Node3D:
	var last: Variant = master.get("last_hit_target")
	if last is Node3D and is_instance_valid(last) and not last.is_dead() \
			and last.position.distance_to(master.position) <= HUNT_RADIUS:
		return last
	var best: Node3D = null
	var best_d: float = HUNT_RADIUS
	for t: Node in get_tree().get_nodes_in_group("targets"):
		var n: Node3D = t as Node3D
		if n == null or n.is_dead() or n.get("_target") != master:
			continue
		var d: float = n.position.distance_to(master.position)
		if d <= best_d:
			best = n
			best_d = d
	return best


func _build_visuals() -> void:
	var art: String = Pets.DEFS.get(species, Pets.DEFS["lobo"])["art"]
	_sprite = SpriteSheet.make_animated(art)
	add_child(_sprite)
	add_child(SpriteSheet.make_shadow(0.9))
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position = Vector3(0, SpriteSheet.frame_size(art).y * Iso.PIXEL_SIZE * Iso.BILLBOARD_Y_SCALE + 0.2, 0)
	_label.pixel_size = 0.006
	_label.font_size = 24
	_label.outline_size = 8
	_label.no_depth_test = true
	_label.modulate = Color(0.75, 1.0, 0.75)
	add_child(_label)


func _update_visuals() -> void:
	_label.text = Pets.label(pet_name if pet_name != "" else String(Pets.DEFS.get(species, {}).get("name", "Pet")), level)
	if attack_seq != _last_attack_seq:
		_last_attack_seq = attack_seq
		_attack_anim_left = 0.4
		Sfx.play(&"lobo_mordida", position)
	_attack_anim_left -= get_physics_process_delta_time()
	var attacking: bool = _attack_anim_left > 0.0
	var pick: Array = DirAnim.resolve(_sprite.sprite_frames, "atacar" if attacking else "andar", facing, LEGACY_ANIMS)
	_sprite.flip_h = pick[1]
	DirAnim.switch(_sprite, pick[0])
	if moving or attacking:
		if not _sprite.is_playing():
			_sprite.play(pick[0])
	else:
		_sprite.pause()
		_sprite.frame = 0
