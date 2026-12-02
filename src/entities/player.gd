class_name Player
extends Node3D
## Personagem de um jogador. O servidor simula; o cliente só envia intenções por RPC
## e desenha o estado replicado pelo MultiplayerSynchronizer.

signal notified(text: String)
signal state_changed

enum Facing { DOWN, UP, RIGHT, LEFT }

const SHEET: String = "res://assets/art/personagens/vagante.png"
const RESPAWN_TIME: float = 3.0
const SPRITE_HEIGHT_PX: float = 32.0

## Replicados (ver scenes/entities/player.tscn).
@export var facing: int = Facing.DOWN
@export var moving: bool = false
@export var state: Dictionary = {}
@export var attack_seq: int = 0
@export var attack_target: Vector3 = Vector3.ZERO

var peer_id: int = 1
var stats: CharacterStats  ## só existe no servidor

var _input_dir: Vector3 = Vector3.ZERO
var _respawn_left: float = 0.0
var _sprite: AnimatedSprite3D
var _label: Label3D
var _last_attack_seq: int = 0
var _last_hp: int = -1


func _enter_tree() -> void:
	peer_id = str(name).to_int()


func _ready() -> void:
	add_to_group("players")
	if multiplayer.is_server():
		stats = CharacterStats.new()
		stats.leveled_up.connect(_on_leveled_up)
		_publish_state()
	if World.visuals_enabled():
		_build_visuals()


func is_local() -> bool:
	return peer_id == multiplayer.get_unique_id()


func is_dead() -> bool:
	return int(state.get("hp", 1)) <= 0


func class_id() -> int:
	return int(state.get("class_id", GameClasses.Id.VAGANTE))


# --- RPCs: cliente → servidor -------------------------------------------------

@rpc("any_peer", "call_local", "unreliable_ordered")
func rpc_input(dir: Vector2) -> void:
	if not _from_owner():
		return
	_input_dir = Iso.screen_to_world(dir.limit_length(1.0))


@rpc("any_peer", "call_local", "reliable")
func rpc_attack() -> void:
	if _from_owner():
		server_attack()


@rpc("any_peer", "call_local", "reliable")
func rpc_use_potion(kind: int) -> void:
	if _from_owner():
		server_use_potion(kind)


@rpc("any_peer", "call_local", "reliable")
func rpc_evolve(target_class: int) -> void:
	if _from_owner():
		server_evolve(target_class)


## Atalho de teste: só funciona quando o servidor roda em build de debug.
@rpc("any_peer", "call_local", "reliable")
func rpc_debug_xp() -> void:
	if _from_owner() and OS.is_debug_build():
		server_grant_xp(500)


# --- RPCs: servidor → dono ----------------------------------------------------

@rpc("authority", "call_local", "reliable")
func rpc_notify(text: String) -> void:
	notified.emit(text)


func _from_owner() -> bool:
	return multiplayer.is_server() and multiplayer.get_remote_sender_id() == peer_id


func notify(text: String) -> void:
	if not multiplayer.is_server():
		return
	if peer_id == multiplayer.get_unique_id():
		notified.emit(text)
	elif multiplayer.get_peers().has(peer_id):
		rpc_notify.rpc_id(peer_id, text)


# --- Regras (servidor) --------------------------------------------------------

func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		_server_tick(delta)
	if _sprite:
		_update_visuals()


func _server_tick(delta: float) -> void:
	stats.tick(delta)
	if stats.is_dead():
		moving = false
		_respawn_left -= delta
		if _respawn_left <= 0.0:
			stats.refill()
			position = WorldLayout.spawn_point()
			notify("Você despertou na vila.")
	else:
		var speed: float = GameClasses.get_def(stats.class_id)["speed"]
		moving = _input_dir.length() > 0.05
		if moving:
			position = WorldLayout.slide(position, _input_dir * speed * delta)
			_face(_input_dir)
	_publish_state()


func _face(dir: Vector3) -> void:
	var s: Vector2 = Iso.world_to_screen(dir)
	if absf(s.x) > absf(s.y):
		facing = Facing.RIGHT if s.x > 0.0 else Facing.LEFT
	else:
		facing = Facing.DOWN if s.y > 0.0 else Facing.UP


func _publish_state() -> void:
	var d: Dictionary = stats.to_dict()
	if d != state:
		state = d
		state_changed.emit()


func server_attack() -> String:
	var reason: String = stats.attack_block_reason()
	if reason != "":
		if reason != "cooldown":
			notify(reason)
		return reason
	var def: Dictionary = GameClasses.get_def(stats.class_id)
	var target: Wolf = World.find(self).nearest_wolf(position, def["range"])
	if target == null:
		return "Nenhum alvo ao alcance."
	stats.spend_attack()
	_face(target.position - position)
	attack_target = target.position
	attack_seq += 1
	if def.has("heal_on_attack"):
		stats.heal(def["heal_on_attack"])
	var killed: bool = target.server_take_damage(GameClasses.attack(stats.class_id, stats.level), self)
	if killed:
		server_on_kill(target)
	_publish_state()
	return ""


func server_on_kill(wolf: Wolf) -> void:
	server_grant_xp(wolf.xp_reward)
	if randf() < Wolf.POTION_DROP_CHANCE:
		var kind: int = Items.POTIONS.keys().pick_random()
		stats.add_potion(kind)
		notify("O lobo deixou cair: %s." % Items.potion_name(kind))
	_publish_state()


func server_grant_xp(amount: int) -> void:
	var before: int = stats.level
	stats.add_xp(amount)
	if stats.level == before:
		notify("+%d XP" % amount)
	_publish_state()


func _on_leveled_up(new_level: int) -> void:
	notify("Nível %d!" % new_level)
	if new_level == Progression.EVOLUTION_LEVEL and stats.class_id == GameClasses.Id.VAGANTE:
		notify("Você pode escolher uma classe. Fale com o Mestre de Classes na praça.")


func server_use_potion(kind: int) -> String:
	var reason: String = stats.use_potion(kind)
	if reason != "":
		notify(reason)
	_publish_state()
	return reason


func server_evolve(target_class: int) -> String:
	if position.distance_to(WorldLayout.mestre_position()) > WorldLayout.INTERACT_RADIUS + 0.5:
		notify("Chegue mais perto do Mestre de Classes.")
		return "longe"
	var reason: String = stats.evolve(target_class)
	if reason != "":
		notify(reason)
	else:
		notify("Você agora é %s!" % GameClasses.display_name(target_class))
	_publish_state()
	return reason


func server_take_damage(amount: float) -> void:
	if stats.is_dead():
		return
	stats.take_damage(amount)
	if stats.is_dead():
		_respawn_left = RESPAWN_TIME
		notify("Você caiu! Voltando à vila...")
	_publish_state()


# --- Visual (cliente) ---------------------------------------------------------

func _build_visuals() -> void:
	_sprite = AnimatedSprite3D.new()
	_sprite.sprite_frames = SpriteSheet.load_frames(SHEET)
	SpriteSheet.configure(_sprite)
	SpriteSheet.feet_pivot(_sprite, SPRITE_HEIGHT_PX)
	add_child(_sprite)
	_sprite.play(&"walk_down")
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position = Vector3(0, 1.5, 0)
	_label.pixel_size = 0.007
	_label.font_size = 28
	_label.outline_size = 8
	_label.no_depth_test = true
	_label.modulate = Color(1, 0.95, 0.8) if is_local() else Color(0.85, 0.9, 1)
	add_child(_label)
	add_child(_make_blob_shadow())


func _make_blob_shadow() -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.7, 0.45)
	quad.orientation = PlaneMesh.FACE_Y
	mesh.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0, 0, 0, 0.3)
	mesh.material_override = mat
	mesh.position.y = 0.01
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh


func _update_visuals() -> void:
	var anim: StringName = &"walk_down"
	match facing:
		Facing.UP:
			anim = &"walk_up"
		Facing.RIGHT, Facing.LEFT:
			anim = &"walk_side"
	if _sprite.animation != anim:
		_sprite.play(anim)
	_sprite.flip_h = facing == Facing.LEFT
	if moving:
		if not _sprite.is_playing():
			_sprite.play(anim)
	else:
		_sprite.pause()
		_sprite.frame = 0
	_sprite.visible = not is_dead()
	_label.text = "J%d · %s Nv %d" % [peer_id, GameClasses.display_name(class_id()), int(state.get("level", 1))]
	var hp: int = int(state.get("hp", 0))
	if _last_hp >= 0 and hp < _last_hp:
		FloatingText.spawn(self, "-%d" % (_last_hp - hp), Color(1, 0.4, 0.35))
	_last_hp = hp
	if attack_seq != _last_attack_seq:
		_last_attack_seq = attack_seq
		_play_attack_fx()


func _play_attack_fx() -> void:
	var tween: Tween = create_tween()
	var dir: Vector3 = (attack_target - position)
	dir.y = 0
	var lunge: Vector3 = dir.normalized() * 0.2 if dir.length() > 0.01 else Vector3.ZERO
	tween.tween_property(_sprite, "position", lunge, 0.06)
	tween.tween_property(_sprite, "position", Vector3.ZERO, 0.1)
	var def: Dictionary = GameClasses.get_def(class_id())
	if def["range"] > 3.0:
		Projectile.spawn(get_parent(), position + Vector3(0, 0.6, 0), attack_target + Vector3(0, 0.4, 0), class_id())
