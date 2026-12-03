class_name Player
extends Node3D
## Personagem de um jogador. O servidor simula; o cliente só envia intenções por RPC
## e desenha o estado replicado pelo MultiplayerSynchronizer.

signal notified(text: String)
signal state_changed

## Visual em camadas (corpo da classe por sexo, arma, cabeça), compostas no cliente.
const LAYER_DIR: String = "res://assets/art/personagens/"
const SHEET: String = LAYER_DIR + "corpo/vagante_m.png"
## Visual padrão de cada classe: [cabeça m, cabeça f, arma]. Equipamento futuro troca estes ids.
const CLASS_LOOK: Dictionary = {
	GameClasses.Id.VAGANTE: ["cabelo_curto", "cabelo_longo", "porrete"],
	GameClasses.Id.GUERREIRO: ["elmo", "elmo", "espada_escudo"],
	GameClasses.Id.MAGO: ["chapeu_mago", "chapeu_mago", "cajado"],
	GameClasses.Id.ARQUEIRO: ["capuz_verde", "capuz_verde", "arco"],
	GameClasses.Id.CURADOR: ["cabelo_curto", "cabelo_longo", "cajado_folha"],
	GameClasses.Id.INVOCADOR: ["capuz_roxo", "capuz_roxo", "livro"],
}
const RESPAWN_TIME: float = 3.0
## Intervalo entre passos (som) enquanto anda.
const STEP_INTERVAL: float = 0.34
## Som de ataque por classe (assets/audio/README.md).
const ATTACK_SOUNDS: Dictionary = {
	GameClasses.Id.VAGANTE: &"golpe_espada",
	GameClasses.Id.GUERREIRO: &"golpe_espada",
	GameClasses.Id.ARQUEIRO: &"disparo_flecha",
	GameClasses.Id.MAGO: &"magia_fogo",
	GameClasses.Id.CURADOR: &"magia_luz",
	GameClasses.Id.INVOCADOR: &"magia_sombra",
}
## Tags dos placeholders antigos (4 direções, lado espelhado).
const LEGACY_ANIMS: Dictionary = {
	"andar": {"s": "walk_down", "so": "walk_down", "sl": "walk_down", "n": "walk_up",
		"no": "walk_up", "nl": "walk_up", "l": "walk_side", "o": "walk_side", "flip_left": true},
}

## Replicados (ver scenes/entities/player.tscn).
@export var facing: int = Dir8.S  ## Dir8, relativo à tela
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
var _attack_anim_left: float = 0.0
var _step_left: float = 0.0
var _last_sound_state: Dictionary = {}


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


## Som que só o dono do personagem ouve (ação recusada, ataque sem alvo...).
@rpc("authority", "call_local", "reliable")
func rpc_cue(id: StringName) -> void:
	Sfx.play(id)


func _from_owner() -> bool:
	return multiplayer.is_server() and multiplayer.get_remote_sender_id() == peer_id


func notify(text: String) -> void:
	if not multiplayer.is_server():
		return
	if peer_id == multiplayer.get_unique_id():
		notified.emit(text)
	elif multiplayer.get_peers().has(peer_id):
		rpc_notify.rpc_id(peer_id, text)


func cue(id: StringName) -> void:
	if not multiplayer.is_server():
		return
	if peer_id == multiplayer.get_unique_id():
		rpc_cue(id)
	elif multiplayer.get_peers().has(peer_id):
		rpc_cue.rpc_id(peer_id, id)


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
	if dir.length_squared() > 0.0001:
		facing = Dir8.from_world(dir)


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
			cue(&"ui_erro")
		return reason
	var def: Dictionary = GameClasses.get_def(stats.class_id)
	var target: Node3D = World.find(self).nearest_target(position, def["range"])
	if target == null:
		cue(&"ataque_erro")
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


## Recompensa por abater um lobo ou animal (qualquer nó do grupo "targets").
func server_on_kill(target: Node3D) -> void:
	server_grant_xp(target.xp_reward)
	if randf() < float(target.potion_drop_chance):
		var kind: int = Items.POTIONS.keys().pick_random()
		stats.add_potion(kind)
		notify("%s deixou cair: %s." % [target.display_name(), Items.potion_name(kind)])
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
		cue(&"pocao_vazia")
	_publish_state()
	return reason


func server_evolve(target_class: int) -> String:
	if position.distance_to(WorldLayout.mestre_position()) > WorldLayout.INTERACT_RADIUS + 0.5:
		notify("Chegue mais perto do Mestre de Classes.")
		cue(&"ui_erro")
		return "longe"
	var reason: String = stats.evolve(target_class)
	if reason != "":
		notify(reason)
		cue(&"ui_erro")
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

## Camadas do visual: corpo, arma e cabeça (nessa ordem de empilhamento).
static func layers_for(id: int, sex: String = "m") -> Array:
	var cls: String = String(GameClasses.Id.keys()[id]).to_lower()
	var look: Array = CLASS_LOOK.get(id, CLASS_LOOK[GameClasses.Id.VAGANTE])
	return [
		LAYER_DIR + "corpo/%s_%s.png" % [cls, sex],
		LAYER_DIR + "arma/%s_%s.png" % [look[2], sex],
		LAYER_DIR + "cabeca/%s_%s.png" % [look[0] if sex == "m" else look[1], sex],
	]


var _sprite_look: String = ""


## Recompõe as camadas quando a classe (ou o sexo) muda.
func _apply_class_sprite() -> void:
	var sex: String = str(state.get("sexo", "m"))
	var look: String = "%d_%s" % [class_id(), sex]
	if look == _sprite_look:
		return
	_sprite_look = look
	var paths: Array = layers_for(class_id(), sex)
	if not SpriteSheet.exists(paths[0]):
		paths[0] = SHEET
	SpriteSheet.apply_layers(_sprite, paths)


func _build_visuals() -> void:
	_sprite = SpriteSheet.make_animated(SHEET)
	add_child(_sprite)
	_apply_class_sprite()
	var size: Vector2 = SpriteSheet.frame_size(SHEET)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position = Vector3(0, size.y * Iso.PIXEL_SIZE * Iso.BILLBOARD_Y_SCALE + 0.15, 0)
	_label.pixel_size = 0.007
	_label.font_size = 28
	_label.outline_size = 8
	_label.no_depth_test = true
	_label.modulate = Color(1, 0.95, 0.8) if is_local() else Color(0.85, 0.9, 1)
	add_child(_label)
	add_child(SpriteSheet.make_shadow(0.75))


func _update_visuals() -> void:
	_apply_class_sprite()
	_attack_anim_left -= get_physics_process_delta_time()
	var attacking: bool = _attack_anim_left > 0.0
	var pick: Array = DirAnim.resolve(_sprite.sprite_frames, "atacar" if attacking else "andar", facing, LEGACY_ANIMS)
	var anim: StringName = pick[0]
	if _sprite.animation != anim:
		_sprite.play(anim)
	_sprite.flip_h = pick[1]
	if moving or attacking:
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
	_update_sounds()


# --- Som (cliente) ------------------------------------------------------------

func _update_sounds() -> void:
	if moving and not is_dead():
		_step_left -= get_physics_process_delta_time()
		if _step_left <= 0.0:
			_step_left = STEP_INTERVAL
			Sfx.play(_step_sound(), position, 0.0 if is_local() else -4.0)
	else:
		_step_left = STEP_INTERVAL * 0.5
	if state.is_empty():
		return
	var before: Dictionary = _last_sound_state
	_last_sound_state = state.duplicate(true)
	if before.is_empty():
		return
	var hp: int = int(state.get("hp", 0))
	var hp_before: int = int(before.get("hp", 0))
	if hp < hp_before:
		Sfx.play(&"morte_jogador" if hp <= 0 else &"dano_jogador", position)
	if not is_local():
		return
	# Daqui para baixo, só o próprio jogador ouve (progressão e inventário).
	if hp > 0 and hp_before <= 0:
		Sfx.play(&"retorno_vila")
	if int(state.get("class_id", 0)) != int(before.get("class_id", 0)):
		Sfx.play(&"classe_escolhida")
	elif int(state.get("level", 1)) > int(before.get("level", 1)):
		Sfx.play(&"level_up")
	elif int(state.get("xp", 0)) > int(before.get("xp", 0)):
		Sfx.play(&"xp_ganho")
	var potions: Dictionary = state.get("potions", {})
	var potions_before: Dictionary = before.get("potions", {})
	for kind: Variant in potions:
		var n: int = int(potions[kind])
		var n_before: int = int(potions_before.get(kind, n))
		if n < n_before:
			Sfx.play(&"pocao_beber")
		elif n > n_before:
			Sfx.play(&"item_drop")


func _step_sound() -> StringName:
	var ch: String = WorldLayout.cell(floori(position.x), floori(position.z))
	match WorldLayout.ground(ch):
		WorldLayout.Ground.GRAMA, WorldLayout.Ground.FLORESTA:
			return &"passo_grama"
	return &"passo_trilha"


func _play_attack_fx() -> void:
	var attack_anim := StringName("atacar_%s" % Dir8.name_of(facing))
	if _sprite.sprite_frames.has_animation(attack_anim):
		var frames: SpriteFrames = _sprite.sprite_frames
		_attack_anim_left = frames.get_frame_count(attack_anim) / frames.get_animation_speed(attack_anim)
		_sprite.play(attack_anim)
	var tween: Tween = create_tween()
	var dir: Vector3 = (attack_target - position)
	dir.y = 0
	var lunge: Vector3 = dir.normalized() * 0.2 if dir.length() > 0.01 else Vector3.ZERO
	tween.tween_property(_sprite, "position", lunge, 0.06)
	tween.tween_property(_sprite, "position", Vector3.ZERO, 0.1)
	var def: Dictionary = GameClasses.get_def(class_id())
	Sfx.play(ATTACK_SOUNDS.get(class_id(), &"golpe_espada"), position)
	var hit_delay: float = 0.06
	if def["range"] > 3.0:
		var from: Vector3 = position + Vector3(0, 0.6, 0)
		var to: Vector3 = attack_target + Vector3(0, 0.4, 0)
		Projectile.spawn(get_parent(), from, to, class_id())
		hit_delay = Projectile.flight_time(from, to)
	var hit_at: Vector3 = attack_target
	get_tree().create_timer(hit_delay).timeout.connect(func() -> void: Sfx.play(&"ataque_acerto", hit_at))
