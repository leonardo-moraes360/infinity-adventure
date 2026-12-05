class_name Pet
extends Node3D
## Pet de um jogador (D17). O servidor simula: segue o dono e ataca o que o dono acertou
## ou o que o está atacando; o dano conta para o dono (XP e reserva de loot). O cliente só
## desenha. Leva dano só de inimigos que ele mordeu (pets §3.5), desmaia e nunca morre.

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
## Humor replicado (pets §3.2): "" = contente; "caido" no desmaio; "luto" com o dono caído.
@export var mood: String = ""
## Sobe a cada reação (saudação etc.): o cliente toca a animação.
@export var react_seq: int = 0

## Servidor: dono (Player).
var master: Node3D
var _attack_cd: float = 0.0
## Servidor: inimigo -> instante (s) da última mordida do pet nele.
var _bit: Dictionary = {}
var _since_damage: float = 1000.0
var _down_left: float = 0.0
var _conv_left: float = 0.0
var _guard_left: float = 0.0
var _master_was_dead: bool = false
## Comandos (pets §3.3): alvo do Ataca, ponto do Fica, zona do dono ao mandar Ficar, comando
## que espera a hesitação, recarga entre comandos e quem bateu por último (Fica revida).
var _attack_target: Node3D
var _stay_at: Vector3
var _stay_set: bool = false
var _pending: Dictionary = {}
var _cmd_cd: float = 0.0
var _last_attacker: Node3D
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


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _server_tick(delta: float) -> void:
	if master == null or not is_instance_valid(master):
		return
	_attack_cd = maxf(0.0, _attack_cd - delta)
	var pet: Dictionary = master.stats.pet
	level = int(pet.get("level", 1))
	_cmd_cd = maxf(0.0, _cmd_cd - delta)
	if not _pending.is_empty():  # Arisco: o comando só vale depois da hesitação
		_pending["left"] = float(_pending["left"]) - delta
		if float(_pending["left"]) <= 0.0:
			var p: Dictionary = _pending
			_pending = {}
			_apply_command(String(p["cmd"]), p.get("target"))
	if _tick_down(delta, pet):
		return
	_conv_left = maxf(0.0, _conv_left - delta)
	_regen(delta, pet)
	if master.stats.is_dead():
		_tick_mourning(delta, pet)
		return
	if _master_was_dead:  # o dono levantou: volta a lutar, com saudação (pets §3.5)
		_master_was_dead = false
		mood = ""
		greet()
	var mode: String = String(pet.get("mode", "segue"))
	if mode == "fica" and (position.distance_to(master.position) > Pets.STAY_MAX or not _stay_set):
		mode = "segue"  # longe demais (ou Fica gravado de outra sessão): volta a seguir
		pet["mode"] = mode
	if mode == "ataca" and (_attack_target == null or not is_instance_valid(_attack_target) or _attack_target.is_dead() \
			or _attack_target.position.distance_to(master.position) > Pets.ATTACK_RANGE):
		mode = "segue"  # alvo morreu ou saiu de 12 m
		pet["mode"] = mode
		_attack_target = null
	if mode != "fica" and position.distance_to(master.position) > TELEPORT_DIST:
		position = master.position + Vector3(0.6, 0, 0.6)
		moving = false
		return
	var def: Dictionary = Pets.DEFS[species]
	var target: Node3D = null
	if _conv_left <= 0.0:  # convalescendo não ataca
		match mode:
			"ataca":
				target = _attack_target
			"fica":
				target = _last_attacker if _last_attacker != null and is_instance_valid(_last_attacker) and not _last_attacker.is_dead() \
					and _last_attacker.position.distance_to(position) <= float(def["range"]) * 1.5 else null
			_:
				target = _pick_target()
	var goal: Vector3 = _stay_at if mode == "fica" else master.position
	var stop: float = 0.2 if mode == "fica" else FOLLOW_DIST
	if target:
		goal = target.position
		stop = float(def["range"])
	var to: Vector3 = Vector3(goal.x - position.x, 0, goal.z - position.z)
	moving = to.length() > stop
	if moving:
		var speed: float = float(def["speed"]) * (Pets.LIMP_SPEED if _conv_left > 0.0 else 1.0)
		var step: Vector3 = to.normalized() * speed * delta
		position = WorldLayout.slide(position, step, RADIUS)
		facing = Dir8.from_world(to)
	elif target and _attack_cd <= 0.0:
		_attack_cd = float(def["cooldown"])
		attack_seq += 1
		facing = Dir8.from_world(to)
		_bit[target] = _now()  # quem o pet morde pode passar a mirá-lo (pets §3.5)
		master.server_apply_hit(target, Pets.damage(pet), {"summon": true})


# --- Vida, desmaio e luto (pets §3.5, F3, F4, F6) ------------------------------------------

## Caído (desmaiado)?
func is_down() -> bool:
	return mood == "caido"


## O inimigo `mob`, mordendo o dono, mira o pet: o pet o mordeu há até 4 s, está mais perto
## dele que o dono e ao alcance. (O pet não está em "targets": jogador nenhum o atinge.)
func takes_bite_from(mob: Node3D, attack_range: float) -> bool:
	if is_down() or master == null or not is_instance_valid(mob):
		return false
	if _now() - float(_bit.get(mob, -1000.0)) > Pets.AGGRO_S:
		return false
	var d_pet: float = Vector2(position.x - mob.position.x, position.z - mob.position.z).length()
	var d_owner: float = Vector2(master.position.x - mob.position.x, master.position.z - mob.position.z).length()
	return d_pet < d_owner and MobAttack.in_reach(d_pet, attack_range)


## Dano de inimigo (F3). Na vida 0, desmaia; nunca morre.
func server_take_damage(amount: float, attacker: Node3D = null) -> int:
	if is_down() or master == null:
		return 0
	if attacker != null:
		_last_attacker = attacker  # no Fica, revida quem bateu
	var pet: Dictionary = master.stats.pet
	var dmg: int = Pets.damage_taken(species, amount)
	var hp_max: int = Pets.max_hp(species, int(pet["level"]))
	pet["hp"] = clampi(int(pet.get("hp", hp_max)) - dmg, 0, hp_max)
	_since_damage = 0.0
	if int(pet["hp"]) <= 0:
		_faint(pet)
	return dmg


func _faint(pet: Dictionary) -> void:
	mood = "caido"
	moving = false
	_down_left = Pets.FAINT_S
	pet["hunger"] = maxf(0.0, float(pet["hunger"]) - Pets.FAINT_HUNGER)
	if master.has_method("on_pet_fainted"):
		master.on_pet_fainted()  # solta o que carregava, avisa (pets §3.7)
	master.stats.progressed.emit()


## Caído: conta o tempo e levanta mancando com 25% (F6). Devolve true enquanto caído.
func _tick_down(delta: float, pet: Dictionary) -> bool:
	if not is_down():
		return false
	moving = false
	_down_left -= delta
	if _down_left > 0.0:
		return true
	_rise(pet, Pets.FAINT_RISE_HP, Pets.CONVALESCENCE_S)
	return false


## Levanta com a fração `hp_frac` da vida e `conv` s de convalescença; longe do dono,
## reaparece ao lado dele (pets §5).
func _rise(pet: Dictionary, hp_frac: float, conv: float) -> void:
	mood = ""
	pet["hp"] = roundi(Pets.max_hp(species, int(pet["level"])) * hp_frac)
	_conv_left = conv
	_since_damage = 0.0
	if position.distance_to(master.position) > TELEPORT_DIST:
		position = master.position + Vector3(0.6, 0, 0.6)
	master.stats.progressed.emit()


## Socorro do dono (pets §3.5): levanta já, sem convalescença.
func rescue() -> void:
	var pet: Dictionary = master.stats.pet
	_rise(pet, Pets.RESCUE_HP_COMPANION if int(pet.get("bond", 0)) >= Pets.COMPANION_BOND else Pets.RESCUE_HP, 0.0)
	Pets.add_bond(pet, Pets.BOND_RESCUE)
	greet()


## Regenera 2% da vida por segundo depois de 8 s sem dano (F4).
func _regen(delta: float, pet: Dictionary) -> void:
	_since_damage += delta
	if _since_damage < Pets.REGEN_AFTER_S:
		return
	var hp_max: int = Pets.max_hp(species, int(pet["level"]))
	if int(pet.get("hp", hp_max)) < hp_max:
		pet["hp_f"] = float(pet.get("hp_f", float(pet.get("hp", hp_max)))) + Pets.REGEN_FRAC * hp_max * delta
		pet["hp"] = mini(hp_max, floori(float(pet["hp_f"])))
		if int(pet["hp"]) >= hp_max:
			pet.erase("hp_f")
	else:
		pet.erase("hp_f")


## Dono caído (pets §3.5): Companheiro defende o corpo por 10 s; depois (ou abaixo disso) vai
## até o corpo e deita, sem lutar e sem ser alvo.
func _tick_mourning(delta: float, pet: Dictionary) -> void:
	if not _master_was_dead:
		_master_was_dead = true
		_guard_left = Pets.GUARD_BODY_S if int(pet.get("bond", 0)) >= Pets.COMPANION_BOND else 0.0
	_guard_left -= delta
	if _guard_left > 0.0:
		var foe: Node3D = _pick_target()
		if foe:
			var to: Vector3 = Vector3(foe.position.x - position.x, 0, foe.position.z - position.z)
			moving = to.length() > float(Pets.DEFS[species]["range"])
			if moving:
				position = WorldLayout.slide(position, to.normalized() * float(Pets.DEFS[species]["speed"]) * delta, RADIUS)
			elif _attack_cd <= 0.0:
				_attack_cd = float(Pets.DEFS[species]["cooldown"])
				attack_seq += 1
				_bit[foe] = _now()
				master.server_apply_hit(foe, Pets.damage(pet), {"summon": true})
			return
	mood = "luto"
	var to_body: Vector3 = Vector3(master.position.x - position.x, 0, master.position.z - position.z)
	moving = to_body.length() > 0.8
	if moving:
		position = WorldLayout.slide(position, to_body.normalized() * float(Pets.DEFS[species]["speed"]) * delta, RADIUS)
		facing = Dir8.from_world(to_body)


# --- Comandos (pets §3.3) ------------------------------------------------------------------

## Comando do dono: "segue", "ataca" (com alvo), "fica" ou "recolhe" (liga/desliga). Um por
## 0,5 s; Arisco hesita 1 s. Devolve "" ou o motivo da recusa.
func command(cmd: String, target: Node3D = null) -> String:
	if not cmd in Pets.COMMANDS:
		return "?"
	if _cmd_cd > 0.0:
		return "Calma: um comando por vez."
	var pet: Dictionary = master.stats.pet
	if cmd == "ataca":
		if target == null:
			target = master.get("last_hit_target")
		var dist: float = target.position.distance_to(master.position) if target != null and is_instance_valid(target) else INF
		var why: String = Pets.attack_check(target, dist, int(pet.get("bond", 0)))
		if why != "":
			return why
	_cmd_cd = Pets.COMMAND_CD
	if int(pet.get("bond", 0)) < Pets.SHY_BOND:
		_pending = {"cmd": cmd, "target": target, "left": Pets.HESITATE_S}
		return ""
	_apply_command(cmd, target)
	return ""


func _apply_command(cmd: String, target: Variant) -> void:
	var pet: Dictionary = master.stats.pet
	match cmd:
		"recolhe":
			pet["loot_on"] = not bool(pet.get("loot_on", true))
		"ataca":
			if target is Node3D and is_instance_valid(target):
				_attack_target = target
				pet["mode"] = "ataca"
		"fica":
			pet["mode"] = "fica"
			_stay_at = position
			_stay_set = true
			_last_attacker = null
		_:
			pet["mode"] = "segue"
			_attack_target = null
	if cmd != "fica" and cmd != "recolhe":
		_stay_set = false
	master.stats.progressed.emit()


## Reação de saudação (o cliente desenha; pets §3.2 na story 006).
func greet() -> void:
	react_seq += 1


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
	_label.text = Pets.label(pet_name if pet_name != "" else String(Pets.DEFS.get(species, {}).get("name", "Pet")), level) \
		+ (" (caído)" if mood == "caido" else "")
	_sprite.modulate = Color(0.62, 0.62, 0.62) if mood == "caido" else Color.WHITE  # gesto completo na story 006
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
