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
## Sobe a cada reação: o cliente toca a animação de `react_kind` (saudacao, luz, eriça,
## fareja, sacode, espirra).
@export var react_seq: int = 0
@export var react_kind: String = ""
## Deitado de descanso (contente parado 20 s, 10 s à noite; ou encostado no dono Queimado).
@export var resting: bool = false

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
## Habilidades (pets §3.4): recarga da ativa, preparo da Investida e varredura da passiva.
var _active_cd: float = 0.0
var _charge_left: float = 0.0
var _charge_target: Node3D
var _scan_left: float = 0.0
## Replicados: animais que o Faro marca (nomes de nó) e o aviso da Sentinela.
@export var faro: PackedStringArray = []
@export var alert_dir: Vector2 = Vector2.ZERO
@export var alert_seq: int = 0
## Item na boca (pets §3.7): replicado como ícone; e o aviso de mochila cheia.
@export var carry_def: String = ""
@export var bag_full: bool = false
## Servidor: o que carrega ({item, owners, reserve_left}) e o item do chão que foi buscar.
var _carrying: Dictionary = {}
var _loot_goal: GroundItem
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
	if _release_left >= 0.0:
		_tick_release(delta)
		return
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
	_active_cd = maxf(0.0, _active_cd - delta)
	_regen(delta, pet)
	_scan_left -= delta
	if _scan_left <= 0.0 and not master.stats.is_dead():
		_scan_left = 1.0
		_tick_passives(pet)
	if _charge_left > 0.0:  # Investida: preparo parado, golpe no fim
		_charge_left -= delta
		moving = false
		if _charge_left <= 0.0:
			_charge_hit(pet)
		return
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
		greet()  # o dono voltou de longe
		if not _carrying.is_empty():  # teleporte: entrega na hora, nunca perde (pets §5)
			_deliver()
		return
	_tick_mood(delta, pet)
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
	if target != null and target.get("automato") == true and mode != "ataca":
		target = null  # com medo: não ataca autômato sozinho (pets §3.3)
	if target != null and not _carrying.is_empty():
		drop_carried(position)  # o combate recomeçou: larga no lugar
	var goal: Vector3 = _stay_at if mode == "fica" else master.position
	var stop: float = 0.2 if mode == "fica" else FOLLOW_DIST
	var loot_speed: float = 1.0
	if target == null and mode == "segue" and _tick_loot(pet):
		goal = _loot_goal.position if _carrying.is_empty() and _loot_goal != null else master.position
		stop = Pets.LOOT_BITE if _carrying.is_empty() else Pets.LOOT_DELIVER
		loot_speed = Pets.LOOT_HUNGRY_SPEED if float(pet["hunger"]) < Pets.HUNGRY_BELOW else 1.0
	if target:
		goal = target.position
		stop = float(def["range"])
	elif mode == "segue" and _carrying.is_empty():
		if mood == "medo" and _fear_from != null:  # atrás do dono, do lado oposto ao autômato
			var away: Vector3 = master.position - _fear_from.position
			away.y = 0
			goal = master.position + away.normalized() * 0.6
			stop = 0.2
		elif mood == "faminto":
			stop = FOLLOW_DIST + Pets.HUNGRY_FOLLOW_EXTRA
		elif not master.stats.has_grace() and float(master.stats.charge) >= Pets.CHARGE_UNEASY:
			stop = FOLLOW_DIST + Pets.CHARGE_KEEP_AWAY  # Carga alta: fica um pouco mais longe
	var to: Vector3 = Vector3(goal.x - position.x, 0, goal.z - position.z)
	moving = to.length() > stop
	if moving:
		var speed: float = float(def["speed"]) * (Pets.LIMP_SPEED if _conv_left > 0.0 else 1.0) * loot_speed
		var step: Vector3 = to.normalized() * speed * delta
		position = WorldLayout.slide(position, step, RADIUS)
		facing = Dir8.from_world(to)
	elif target and _attack_cd <= 0.0:
		_attack_cd = float(def["cooldown"])
		facing = Dir8.from_world(to)
		_bit[target] = _now()  # quem o pet morde pode passar a mirá-lo (pets §3.5)
		if _can_use_active(pet) and species == "javali":
			_charge_left = float(Pets.ability(species)["ativa"]["preparo_s"])  # pose de preparo
			_charge_target = target
			_active_cd = float(Pets.ability(species)["ativa"]["recarga"])
			return
		attack_seq += 1
		var fx: Dictionary = {"summon": true}
		if _can_use_active(pet) and species == "lobo":  # Bote no tendão: Lento 0,3 por 2 s
			var a: Dictionary = Pets.ability(species)["ativa"]
			fx["slow"] = [float(a["lento_forca"]), float(a["lento_s"])]
			_active_cd = float(a["recarga"])
		master.server_apply_hit(target, Pets.damage(pet), fx)


# --- Habilidades por espécie (pets §3.4, F8) ----------------------------------------------

## A ativa vale agora: nível 8, recarga pronta, com fome e sem convalescença.
func _can_use_active(pet: Dictionary) -> bool:
	return Pets.active_unlocked(int(pet["level"])) and _active_cd <= 0.0 and float(pet["hunger"]) > 0.0 and _conv_left <= 0.0


## Fim do preparo da Investida: empurra 1,5 m e deixa Desequilibrado 1,5 s (Brecha ao dono).
func _charge_hit(pet: Dictionary) -> void:
	var t: Node3D = _charge_target
	_charge_target = null
	if t == null or not is_instance_valid(t) or t.is_dead():
		return
	var a: Dictionary = Pets.ability(species)["ativa"]
	attack_seq += 1
	master.server_apply_hit(t, Pets.damage(pet), {"summon": true, "knockback": float(a["empurrao"]),
		"from": position, "unbalance": float(a["desequilibrado_s"])})


## Passivas que olham o mundo (1 vez por segundo): Faro do lobo e Sentinela do veado.
func _tick_passives(pet: Dictionary) -> void:
	var fog: float = Weather.perception_factor(position)  # neblina ×0,75 (habilidades F6)
	if species == "lobo":
		var r: float = float(Pets.ability(species)["passiva"]["faro_raio"]) * fog
		var seen: PackedStringArray = []
		for n: Node in get_tree().get_nodes_in_group("targets"):
			if n is Animal and not (n as Animal).is_dead() and (n as Animal).position.distance_to(position) <= r:
				var m: Dictionary = (n as Animal).get("_mood")
				if bool(m.get("asleep", false)) or bool(m.get("sheltered", false)):
					seen.append(String(n.name))
		faro = seen
	elif species == "veado" and _can_use_active(pet):
		var a: Dictionary = Pets.ability(species)["ativa"]
		var foe: Node3D = _sentinel_foe(float(a["raio"]) * fog, float(a["tela"]))
		if foe:
			var d: Vector3 = foe.position - master.position
			alert_dir = Vector2(d.x, d.z).normalized()
			alert_seq += 1
			_active_cd = float(a["recarga"])
			if master.has_method("on_pet_alert"):
				master.on_pet_alert(alert_dir)


## Hostil acordado a até `r` do dono, fora da tela (além de `screen`) ou atrás dele.
func _sentinel_foe(r: float, screen: float) -> Node3D:
	var face: Vector3 = master.get("_facing_vec") if master.get("_facing_vec") != null else Vector3.ZERO
	for n: Node in get_tree().get_nodes_in_group("targets"):
		var t: Node3D = n as Node3D
		if t == null or t.is_dead():
			continue
		var hostile: bool = t is Wolf or (t is Animal and int((t as Animal).get("_def").get("temperament", 0)) != Fauna.Temperament.FOGE)
		var asleep: bool = t is Animal and bool((t as Animal).get("_mood").get("asleep", false))
		var d: Vector3 = t.position - master.position
		d.y = 0
		if not hostile or asleep or d.length() > r:
			continue
		if d.length() > screen or (face != Vector3.ZERO and face.dot(d.normalized()) < 0.0):
			return t
	return null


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
	drop_carried(position)  # desmaiou: larga o item com a reserva restante (pets §3.7)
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


# --- Recolher loot (pets §3.7, F7) ---------------------------------------------------------

## Uma passada do recolher. Devolve true se o pet está numa viagem (indo buscar ou entregar).
func _tick_loot(pet: Dictionary) -> bool:
	if not _carrying.is_empty():
		if position.distance_to(master.position) <= Pets.LOOT_DELIVER:
			_deliver()
			return false
		return true
	if not bool(pet.get("loot_on", true)) or float(pet["hunger"]) <= 0.0 or int(pet.get("bond", 0)) < Pets.SHY_BOND:
		return false
	if master._now() - float(master.get("_last_combat")) < Pets.LOOT_CALM_S:
		return false  # o dono bateu ou apanhou há pouco
	if bag_full:
		if master.inventory.room_for(_bag_full_def) <= 0:
			return false  # espera o dono abrir espaço
		bag_full = false
	if _loot_goal == null or not is_instance_valid(_loot_goal) or not _loot_goal.can_take(owner_peer) \
			or not _loot_goal.reserved:
		_loot_goal = _find_loot()
	if _loot_goal == null:
		return false
	if position.distance_to(_loot_goal.position) <= Pets.LOOT_BITE:
		_bite_loot(_loot_goal)
		_loot_goal = null
	return true


## Item reservado ao dono mais perto dele, a até 6 m. Livres e de outros jogadores ficam.
func _find_loot() -> GroundItem:
	var best: GroundItem = null
	var best_d: float = Pets.LOOT_RADIUS
	for n: Node in get_tree().get_nodes_in_group("ground_items"):
		var g: GroundItem = n as GroundItem
		if g == null or g.taken or not g.reserved or not owner_peer in g.owners:
			continue
		var d: float = g.position.distance_to(master.position)
		if d <= best_d:
			best_d = d
			best = g
	return best


## Morde: a posse se valida agora, com a mesma remoção atômica do pegar (D3).
func _bite_loot(g: GroundItem) -> void:
	if g.taken or not g.can_take(owner_peer):
		return  # outro chegou antes
	g.taken = true
	_carrying = {"item": g.item.duplicate(true), "owners": g.owners, "reserve_left": maxf(0.0, GroundItem.RESERVE_TIME - g._age)}
	carry_def = String(g.def)
	g.queue_free()


## Entrega ao dono: no inventário se couber; senão larga aos pés com a reserva restante e
## para de recolher até abrir espaço.
func _deliver() -> void:
	var item: Dictionary = _carrying["item"]
	var left: int = master.pet_deliver(item)
	if left > 0:
		var rest: Dictionary = item.duplicate(true)
		rest["qty"] = left
		_carrying["item"] = rest
		drop_carried(master.position)
		bag_full = true
		_bag_full_def = String(item["def"])
	_carrying = {}
	carry_def = ""


var _bag_full_def: String = ""
## Humor (servidor): pulso de alegria, recarga da saudação, relógios de fareja/espirro e
## tempo parado.
var _happy_left: float = 0.0
var _greet_cd: float = 0.0
var _sniff_left: float = Pets.SNIFF_EVERY_S
var _sneeze_left: float = Pets.SNEEZE_EVERY_S
var _still_s: float = 0.0
var _fear_from: Node3D


## Larga o item da boca em `at`, com a reserva que restava (nunca se perde).
func drop_carried(at: Vector3) -> void:
	if _carrying.is_empty():
		return
	var world: World = World.find(self)
	if world:
		var g: GroundItem = world.drop_item(_carrying["item"], at, _carrying["owners"])
		g._age = GroundItem.RESERVE_TIME - float(_carrying["reserve_left"])
	_carrying = {}
	carry_def = ""


func _exit_tree() -> void:
	if multiplayer.is_server():
		drop_carried(position)  # o dono saiu: o item volta ao chão


# --- Humor e reações (pets §3.2, §3.10, §3.11) ----------------------------------------------

# --- Soltar (pets §3.9) --------------------------------------------------------------------

var _release_left: float = -1.0
var _release_to: Vector3


## Solto pelo dono: anda 6 m para longe, para, olha para trás 1 s e some. Não vira bicho selvagem.
func release() -> void:
	drop_carried(position)
	var away: Vector3 = position - master.position
	away.y = 0
	if away.length() < 0.1:
		away = Vector3(1, 0, 0)
	_release_to = position + away.normalized() * Pets.RELEASE_WALK
	_release_left = Pets.RELEASE_WALK / float(Pets.DEFS[species]["speed"]) + Pets.RELEASE_LOOK_S
	master = null


func _tick_release(delta: float) -> void:
	_release_left -= delta
	var to: Vector3 = _release_to - position
	to.y = 0
	moving = to.length() > 0.2
	if moving:
		position = WorldLayout.slide(position, to.normalized() * float(Pets.DEFS[species]["speed"]) * delta, RADIUS)
		facing = Dir8.from_world(to)
	else:
		facing = Dir8.from_world(-to if to.length() > 0.01 else Vector3(-1, 0, 0))  # olha para trás
	if _release_left <= 0.0:
		queue_free()


## Saudação: no máximo 1 a cada 60 s (entrar, voltar de longe, levantar da morte, comida).
func greet() -> void:
	if _greet_cd > 0.0:
		return
	_greet_cd = Pets.GREET_CD
	_happy_left = Pets.HAPPY_S
	react("saudacao")


## Reação curta que o cliente desenha (e toca o som da espécie).
func react(kind: String) -> void:
	react_kind = kind
	react_seq += 1


## Atualiza o humor e as reações de leitura (servidor). Chamado com o pet de pé.
func _tick_mood(delta: float, pet: Dictionary) -> void:
	_greet_cd = maxf(0.0, _greet_cd - delta)
	_happy_left = maxf(0.0, _happy_left - delta)
	_fear_from = _nearest_flagged("automato", Pets.FEAR_RADIUS, true)
	var sad: bool = _nearest_flagged("marcado", Pets.SAD_RADIUS, false) != null
	mood = Pets.mood_of(pet, {"fear": _fear_from != null, "sad": sad, "happy": _happy_left > 0.0})
	if mood == "com_fome":
		_sniff_left -= delta
		if _sniff_left <= 0.0:  # para e fareja a mochila do dono
			_sniff_left = Pets.SNIFF_EVERY_S
			facing = Dir8.from_world(master.position - position)
			react("fareja")
	var weather: StringName = Weather.state_at_pos(position, WorldClock.now())
	if weather == &"cinza":
		_sneeze_left -= delta
		if _sneeze_left <= 0.0:
			_sneeze_left = Pets.SNEEZE_EVERY_S
			react("espirra")
	var was_still: float = _still_s
	_still_s = 0.0 if (moving or bool(master.get("moving"))) else _still_s + delta
	if was_still <= 0.0 and _still_s > 0.0 and (weather == &"garoa" or weather == &"chuva"):
		react("sacode")  # ao parar na chuva, se sacode
	var night: bool = WorldClock.is_rule_night(WorldClock.day_phase())
	var burned_still: bool = not master.stats.has_grace() and bool(master.stats.burned) and not bool(master.get("moving"))
	resting = mood == "" and (burned_still or _still_s >= (Pets.REST_AFTER_NIGHT_S if night else Pets.REST_AFTER_S))


## Dono usou Graça ou circuito (pets §3.10): só leitura, sem número.
func on_owner_power(circuit: bool) -> void:
	react("eriça" if circuit else "luz")


## Alvo mais perto com a marca `flag` (autômato acordado, Marcado) a até `r` do pet.
func _nearest_flagged(flag: String, r: float, awake: bool) -> Node3D:
	for n: Node in get_tree().get_nodes_in_group("targets"):
		var t: Node3D = n as Node3D
		if t == null or t.is_dead() or t.get(flag) != true or t.position.distance_to(position) > r:
			continue
		if awake and t.get("_mood") is Dictionary and bool((t.get("_mood") as Dictionary).get("asleep", false)):
			continue
		return t
	return null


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


## Cliente: marcas do Faro sobre os animais dormindo ou abrigados (pets §3.4).
var _faro_marks: Dictionary = {}


func _show_faro() -> void:
	var world: World = World.find(self)
	if world == null or owner_peer != multiplayer.get_unique_id():
		return
	for k: String in _faro_marks.keys():
		if not k in faro:
			if is_instance_valid(_faro_marks[k]):
				(_faro_marks[k] as Node).queue_free()
			_faro_marks.erase(k)
	for k: String in faro:
		if _faro_marks.has(k):
			continue
		var a: Node = world.monsters.get_node_or_null(k)
		if a == null:
			continue
		var mark := Label3D.new()
		mark.text = "Zz"
		mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		mark.position = Vector3(0, 1.4, 0)
		mark.pixel_size = 0.008
		mark.font_size = 28
		mark.outline_size = 8
		mark.no_depth_test = true
		mark.modulate = Color(0.75, 1.0, 0.75)
		a.add_child(mark)
		_faro_marks[k] = mark


## Cliente: gestos de motor do humor e das reações (pets §3.2; limites de squash/stretch de
## personagens-e-animacao §3.1: sustentado 3%, ação 8%).
const REACT_S: Dictionary = {"saudacao": 0.6, "sacode": 0.4, "espirra": 0.3, "luz": 0.5, "eriça": 0.5, "fareja": 1.0}
## Reação -> som do pet (som §3.4): `pet_<espécie>_alegre|alerta|dor`.
const SOUNDS: Dictionary = {"saudacao": "alegre", "eriça": "alerta"}
var _last_alert_seq: int = 0
var _react_t: float = -1.0
var _react_k: String = ""
var _last_react_seq: int = 0
var _sprite_base: Vector3 = Vector3.ZERO
var _last_mood: String = ""
var _whine_left: float = 0.0


## Pose do gesto: [escala x, escala y, desvio x (m), desvio y (m)] para o humor, o descanso e
## a reação `kind` no instante `t` (s; < 0 = sem reação). Pura, para testar os limites.
static func pose_of(mood_now: String, rest: bool, kind: String, t: float) -> Array:
	var sx: float = 1.0
	var sy: float = 1.0
	var ox: float = 0.0
	var oy: float = 0.0
	match mood_now:
		"medo":
			sy = 0.97  # encolhido
			sx = 1.015
		"triste", "com_fome":
			sy = 0.98  # cabeça baixa
		"caido", "luto":
			sy = 0.97
			sx = 1.02
			oy = -0.06  # deitado (o quadro "tomba/caído" vem da arte, V27)
	if rest and mood_now == "":
		sy = 0.97
		sx = 1.02
		oy = -0.05
	if t >= 0.0:
		match kind:
			"saudacao":
				if t < 0.1:
					sy = 0.92  # antecipação
					sx = 1.04
				elif t < 0.35:
					var u: float = (t - 0.1) / 0.25
					sy = 1.08 - 0.08 * u  # estica no salto
					sx = 0.96 + 0.04 * u
					oy = sin(u * PI) * 0.16
				else:
					var v: float = (t - 0.35) / 0.25  # assenta com um rebote
					sy = 1.0 - 0.04 * sin(v * PI)
					sx = 1.0 + 0.02 * sin(v * PI)
			"sacode":
				ox = sin(t * TAU * 12.0) * 2.0 / 32.0  # tremor de 2 px
			"espirra":
				sy = 1.0 - 0.06 * sin(t / 0.3 * PI)
				sx = 1.0 + 0.03 * sin(t / 0.3 * PI)
			"luz":
				sy = 1.0 + 0.03 * sin(t / 0.5 * PI)  # cabeça para a luz, orelhas em pé
			"eriça":
				sx = 1.0 + 0.04 * sin(t / 0.5 * PI)  # pelo eriçado
			"fareja":
				sy = 0.97
	return [sx, sy, ox, oy]


func _pose(delta: float) -> void:
	if _sprite_base == Vector3.ZERO:
		_sprite_base = _sprite.position + Vector3(0, 0.0001, 0)
	if react_seq != _last_react_seq:
		_last_react_seq = react_seq
		_react_k = react_kind
		_react_t = 0.0
		if SOUNDS.has(_react_k):
			_play_species(String(SOUNDS[_react_k]))
	if alert_seq != _last_alert_seq:  # Sentinela avisou
		_last_alert_seq = alert_seq
		_play_species("alerta")
	if mood != _last_mood:
		if mood == "medo":
			_play_species("alerta")
		_last_mood = mood
	if mood == "luto":
		_whine_left -= delta
		if _whine_left <= 0.0:
			_whine_left = 6.0
			_play_species("dor")
	if _react_t >= 0.0:
		_react_t += delta
		if _react_t > float(REACT_S.get(_react_k, 0.5)):
			_react_t = -1.0
	var p: Array = pose_of(mood, resting, _react_k, _react_t)
	_sprite.scale = Vector3(float(p[0]), float(p[1]), 1.0)
	_sprite.position = _sprite_base + Vector3(float(p[2]), float(p[3]), 0.0)


## Som da espécie (`pet_<espécie>_<som>`); sem ele, o rosnado do lobo para o alerta.
func _play_species(what: String) -> void:
	var id := StringName("pet_%s_%s" % [species, what])
	var mine: bool = owner_peer == multiplayer.get_unique_id()
	if Sfx.has_sound(id):  # prioridade 1 para o dono, 3 para os outros (som §3.8)
		Sfx.play(id, position, 0.0, {"priority": 1 if mine else 3, "others": not mine, "source": self})
	elif what == "alerta" and Sfx.has_sound(&"lobo_rosnado"):
		Sfx.play(&"lobo_rosnado", position)


var _carry_icon: Sprite3D
var _carry_shown: String = ""


## Cliente: o item na boca vira um ícone sobre o pet (pets §3.7).
func _show_carry() -> void:
	if carry_def == _carry_shown:
		return
	_carry_shown = carry_def
	if _carry_icon == null:
		_carry_icon = Sprite3D.new()
		_carry_icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_carry_icon.pixel_size = 0.012
		_carry_icon.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_carry_icon.no_depth_test = true
		_carry_icon.position = Vector3(0, 0.9, 0)
		add_child(_carry_icon)
	_carry_icon.texture = Items.icon(carry_def) if carry_def != "" else null
	_carry_icon.visible = carry_def != ""


func _update_visuals() -> void:
	_show_faro()
	_show_carry()
	_label.text = Pets.label(pet_name if pet_name != "" else String(Pets.DEFS.get(species, {}).get("name", "Pet")), level) \
		+ (" (caído)" if mood == "caido" else "") + (" · mochila cheia" if bag_full else "") + (" · com medo" if mood == "medo" else "")
	_sprite.modulate = Color(0.62, 0.62, 0.62) if mood == "caido" else Color.WHITE
	_pose(get_physics_process_delta_time())
	if attack_seq != _last_attack_seq:
		_last_attack_seq = attack_seq
		_attack_anim_left = 0.4
		Sfx.play(&"lobo_mordida", position)
	_attack_anim_left -= get_physics_process_delta_time()
	var attacking: bool = _attack_anim_left > 0.0
	var act: String = "andar"
	if mood == "caido" and _sprite.sprite_frames.has_animation("caido_" + Dir8.NAMES[facing]):
		act = "caido"
	elif resting and not moving and not attacking and _sprite.sprite_frames.has_animation("dormir_" + Dir8.NAMES[facing]):
		act = "dormir"
	elif attacking:
		act = "atacar"
	var pick: Array = DirAnim.resolve(_sprite.sprite_frames, act, facing, LEGACY_ANIMS)
	_sprite.flip_h = pick[1]
	DirAnim.switch(_sprite, pick[0])
	if moving or attacking or act == "dormir":
		if not _sprite.is_playing():
			_sprite.play(pick[0])
	else:
		_sprite.pause()
		_sprite.frame = 0
