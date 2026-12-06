class_name Animal
extends Node3D
## Animal da floresta. IA no servidor conforme o temperamento (Fauna); o cliente desenha.
## Entra no mesmo grupo "targets" do lobo: pode ser atacado e dá XP.

const ART: String = "res://assets/art/animais/%s.png"
const MONSTER_ART: String = "res://assets/art/monstros/%s.png"


## Resolve a spritesheet definitiva para a espécie ou variante do Estilhaço (72 ppu).
static func sheet_for(sp: String, variant_id: String = "") -> String:
	if variant_id != "":
		var dedicated: String = MONSTER_ART % variant_id
		if SpriteSheet.exists(dedicated):
			return dedicated
	return ART % sp
const RADIUS: float = 0.25
## Agressivo só percebe quem alcança andando em até tantos tiles.
const AGGRO_PATH: int = 8
## Desiste da perseguição se o caminho passar disso.
const CHASE_PATH: int = 16
## Tempo barrado sem sair do lugar até desistir do alvo.
const GIVE_UP_TIME: float = 1.0
## Depois de desistir, não escolhe alvo por esse tempo.
const IGNORE_TIME: float = 3.0
## Desvios tentados na fuga quando a direção reta está barrada (graus).
const FLEE_DETOURS: Array[float] = [0.0, 45.0, -45.0, 90.0, -90.0, 135.0, -135.0]

## Replicados.
@export var species: String = "coelho"
## Variante da espécie (ex.: javali_quebrado, javali_estilhacado, javali_cindido, corvo_*).
@export var variant: String = ""
@export var hp: int = 1
@export var facing: int = Dir8.SL
@export var moving: bool = false
@export var flying: bool = false
## Avisando quem entrou no território (rosna/bufa; bestiário §3.1).
@export var warning: bool = false
var _last_warning: bool = false
var _warn_left: float = 0.0
## Golpe corrente com preparo (ADR-0004 decisão 3).
@export var action: PackedInt32Array = PackedInt32Array()
## Efeitos de skills (atordoado, preso, lento); mask replicada para a cor no cliente.
@export var status_mask: int = 0
var status: StatusEffects = StatusEffects.new()
## Servidor: empurrão em andamento (ADR-0004 decisão 8).
var motion: Motion = Motion.new()
var _shown_mask: int = 0
var _status_view: StatusView

var home: Vector3 = Vector3.ZERO
## false = nasceu pelo diretor de spawn: morto, fica morto (o diretor o remove).
var respawns: bool = true
## Quem feriu o bicho desde que nasceu (peer ids): o abate conta para todos com o passo
## (crédito em grupo, missoes §3.3; dano de pet e espírito chega como do dono).
var hitters: PackedInt32Array = []
## Jogador que o atrai com isca da dieta (passo "guiar", missoes §3.3): segue sem domar.
var lured_by: Node3D

## Servidor: morreu (para o diretor de spawn contar a pressão de caça).
signal died

var xp_reward: int = 0
## Nível (bestiário §3.4) e atributos escalados nele.
@export var level: int = 0
var _max_hp: int = 0
var damage: int = 0
var potion_drop_chance: float = Items.potion_chance("")

var _def: Dictionary
var _target: Node3D  ## perseguido (revida/agressivo) ou de quem foge
var _attack_cd: float = 0.0
var _respawn_left: float = 0.0
var _wander_target: Vector3 = Vector3.ZERO
var _wander_wait: float = 0.0
var _sprite: AnimatedSprite3D
var _shadow: Node3D
var _last_hp: int = -1
var _view: ActionView = ActionView.new()
## Servidor: estado da hora e do clima (Fauna.behaviour) do último tick.
var _mood: Dictionary = {"asleep": false, "sheltered": false, "fear": 1.0, "alert": 1.0, "alarm": 1.0, "sneak": 1.0}
## Cliente: animação cartum no motor.
var anim: SpriteMotion
var _anim_last_pos: Vector3 = Vector3.ZERO
var _anim_speed: float = 0.0
var _was_dead: bool = false
var _bite_in: float = -1.0  # cliente: s até o golpe (fim do preparo)
## Servidor: golpe com preparo.
var attack: MobAttack = MobAttack.new(Engine.get_physics_frames())
## Material do acerto (som por material).
var hit_material: int:
	get:
		return int(_def.get("material", Fauna.DEFAULT_MATERIAL)) if not _def.is_empty() else Fauna.DEFAULT_MATERIAL
var _attack_anim_left: float = 0.0
var _blocked_for: float = 0.0
var _ignore_left: float = 0.0


func _ready() -> void:
	_def = Fauna.get_def(species)
	add_to_group("animals")
	add_to_group("targets")
	if level <= 0:
		level = int(_def["nivel"][0])
	_apply_level()
	if multiplayer.is_server():
		hp = _max_hp
		if home == Vector3.ZERO:
			home = position
		_wander_target = position
		_wander_wait = randf_range(0.0, 3.0)
	if World.visuals_enabled():
		_build_visuals()


func display_name() -> String:
	if variant != "":
		return String(Fauna.variant(variant).get("nome", _def["name"]))
	return _def["name"]


func is_dead() -> bool:
	return hp <= 0


func max_hp() -> int:
	if _def.is_empty():
		return _max_hp
	return Fauna.scaled(species, level)["hp"] if level > 0 else _max_hp


## Servidor: põe o bicho no nível (bestiário §4).
func set_level(l: int) -> void:
	level = l
	if not _def.is_empty():
		_apply_level()
		hp = _max_hp


func _apply_level() -> void:
	var sc: Dictionary = Fauna.scaled(species, level)
	_max_hp = sc["hp"]
	damage = sc["damage"]
	xp_reward = sc["xp"]


## Aplica dano. Retorna true se este golpe matou o animal.
func server_take_damage(amount: int, attacker: Node3D) -> bool:
	if is_dead():
		return false
	if _mood["asleep"] and _target == null:  # golpe furtivo em quem dorme (bestiário §3.2)
		amount = roundi(amount * float(_mood["sneak"]))
		_mood["asleep"] = false
	if attacker is Player and not (attacker as Player).peer_id in hitters:
		hitters.append((attacker as Player).peer_id)
	hp = maxi(0, hp - amount)
	if is_dead():
		lured_by = null
		_respawn_left = Fauna.RESPAWN_TIME
		died.emit()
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
	CombatResolver.burn(self, status.tick(delta))
	status_mask = status.mask()
	if attack.busy() and (is_dead() or status.has(StatusEffects.Kind.ATORDOADO)):
		attack.abort()  # morte ou atordoado no preparo: não ataca
		action = attack.packed()
	attack.advance()
	if attack.busy() and not motion.active():
		moving = false  # parado no preparo
		return
	if motion.active():  # empurrão em andamento: o corpo vai junto, a IA espera
		if is_dead():
			motion.stop()
		else:
			position = motion.step(position)
			moving = false
			return
	if status.has(StatusEffects.Kind.ATORDOADO) and not is_dead():
		moving = false
		return
	if is_dead():
		if not respawns:
			return
		_respawn_left -= delta
		if _respawn_left <= 0.0:
			hp = _max_hp
			hitters = PackedInt32Array()
			position = home
			_wander_target = home
		return
	_ignore_left = maxf(0.0, _ignore_left - delta)
	_forget_target()
	_mood = Fauna.behaviour(_def, WorldClock.day_phase(), Weather.state_at_pos(position, WorldClock.now()))
	if (_mood["asleep"] or _mood["sheltered"]) and _target == null:
		# dorme/abriga perto de casa: não vaga; só reage a quem chega muito perto (medo ×0,4)
		moving = false
		flying = false
		if int(_def["temperament"]) == Fauna.Temperament.FOGE and _nearest_player(float(_def["fear_radius"]) * float(_mood["fear"])) != null:
			_mood["asleep"] = false
			_tick_flee(delta)
		return
	if lured_by != null:
		if is_instance_valid(lured_by):
			_tick_lured(delta)
			return
		lured_by = null
	match int(_def["temperament"]):
		Fauna.Temperament.FOGE:
			_tick_flee(delta)
		Fauna.Temperament.REVIDA:
			if _target == null and FaunaTraits.has(_def, "territorial"):
				_target = _territory_check(delta)
			if _target:
				_tick_chase(delta)
			else:
				_wander(delta)
		Fauna.Temperament.AGRESSIVO:
			if _target == null and _ignore_left <= 0.0:
				if FaunaTraits.has(_def, "territorial"):
					_target = _territory_check(delta, float(_def["aggro_radius"]) * float(_mood["alert"]))
				else:
					_target = _nearest_player(float(_def["aggro_radius"]) * float(_mood["alert"]), AGGRO_PATH)
			if _target:
				_tick_chase(delta)
			else:
				_wander(delta)


## Território (bestiário §3.1): quem entra é avisado (rosna/bufa) por 1,5 s; se continuar
## dentro, vira alvo. Devolve o alvo quando o aviso venceu.
func _territory_check(delta: float, radius: float = -1.0) -> Node3D:
	var c: Dictionary = FaunaTraits.cfg()
	var r: float = radius if radius > 0.0 else float(_def.get("territorio_raio", c.get("territorio_raio", 3.0)))
	var intruder: Node3D = _nearest_player(r)
	if intruder == null:
		warning = false
		_warn_left = 0.0
		return null
	if not warning:
		warning = true
		_warn_left = float(c.get("territorio_aviso_s", 1.5))
		facing = Dir8.from_world(intruder.position - position)
		return null
	_warn_left -= delta
	if _warn_left > 0.0:
		return null
	warning = false
	return intruder


func _forget_target() -> void:
	if _target == null:
		return
	var gone: bool = not is_instance_valid(_target) or (_target is Player and (_target as Player).stats.is_dead())
	if gone or _target.position.distance_to(home) > Fauna.LEASH_RADIUS:
		_target = null


## Jogador vivo mais perto dentro de `radius`. Com `path_limit` > 0, só conta quem
## dá para alcançar andando em até tantos tiles.
func _nearest_player(radius: float, path_limit: int = 0) -> Node3D:
	var best: Node3D = null
	var best_d: float = radius * Weather.perception_factor(position)  # clima (habilidades §3.8)
	for p: Player in get_tree().get_nodes_in_group("players"):
		if p.stats == null or p.stats.is_dead():
			continue
		var d: float = p.position.distance_to(position)
		if d < best_d and p.position.distance_to(home) <= Fauna.LEASH_RADIUS \
				and (path_limit <= 0 or not WorldLayout.find_path(position, p.position, path_limit).is_empty()):
			best_d = d
			best = p
	return best


func _tick_flee(delta: float) -> void:
	var fear_r: float = float(_def["fear_radius"]) * float(_mood["fear"])
	var threat: Node3D = _target if _target else _nearest_player(fear_r)
	if threat == null and FaunaTraits.has(_def, "presa"):  # presa foge também de predador
		threat = FaunaTraits.nearest_predator(position, fear_r, get_tree(), species)
	if threat and threat.position.distance_to(position) < fear_r * 2.0:
		if _target == null:  # começou a fugir: alarme e manada (bestiário §3.1)
			FaunaTraits.alarm(self, threat, float(_mood["alarm"]), get_tree())
		var away: Vector3 = position - threat.position
		away.y = 0
		if away.length_squared() < 0.0001:
			away = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
		var dir: Vector3 = away.normalized()
		# não foge para longe de casa: puxa de volta quando passa da coleira
		var to_home: Vector3 = home - position
		if to_home.length() > Fauna.LEASH_RADIUS * 0.7:
			dir = (dir + to_home.normalized()).normalized()
		# Guarda quem assusta: continua fugindo até ficar a 2× o raio de medo. Sem isso
		# o bicho para e volta a fugir a cada quadro na borda do raio (treme e vira).
		_target = threat
		flying = _def.get("voa", false)
		var step: float = _def["flee_speed"] * delta
		for deg: float in FLEE_DETOURS:
			if _move(dir.rotated(Vector3.UP, deg_to_rad(deg)) * step, flying):
				return
		return
	if _target:
		# acabou de escapar: respira um pouco antes de voltar a passear
		_target = null
		_wander_target = position
		_wander_wait = randf_range(2.0, 4.0)
	if flying and not _can_land():
		# pássaro sobre árvore, água ou paredão: segue voando para casa antes de pousar
		var to_home: Vector3 = home - position
		to_home.y = 0
		_move(to_home.normalized() * _def["speed"] * 2.0 * delta, true)
		return
	flying = false
	_wander(delta)


func _can_land() -> bool:
	var h: float = WorldLayout.height_at(position)
	for off: Vector3 in [Vector3(-RADIUS, 0, -RADIUS), Vector3(RADIUS, 0, -RADIUS), Vector3(-RADIUS, 0, RADIUS), Vector3(RADIUS, 0, RADIUS)]:
		var p: Vector3 = position + off
		if not WorldLayout.is_walkable(p) or absf(WorldLayout.height_at(p) - h) > WorldLayout.MAX_STEP:
			return false
	return true


func _tick_chase(delta: float) -> void:
	var to_target: Vector3 = _target.position - position
	to_target.y = 0
	if to_target.length() > _def["attack_range"]:
		_chase_step(delta)
		return
	moving = false
	facing = Dir8.from_world(to_target)
	if _attack_cd <= 0.0 and _target is Player:
		var target: Player = _target
		attack.start(float(_def.get("windup", Fauna.DEFAULT_WINDUP)), Vector2(to_target.x, to_target.z).normalized(),
			func() -> void: _attack_cd = _def["attack_cooldown"],
			func() -> void:
				if is_instance_valid(target) and not is_dead():
					target.server_incoming_bite(self, damage, float(_def["attack_range"])))
		action = attack.packed()


func _wander(delta: float) -> void:
	var to: Vector3 = _wander_target - position
	to.y = 0
	if to.length() < 0.1:
		moving = false
		_wander_wait -= delta
		if _wander_wait <= 0.0:
			_wander_wait = randf_range(1.5, 5.0)
			_wander_target = _pick_wander_target()
		return
	if not _move(to.normalized() * minf(_def["speed"] * delta, to.length())):
		_wander_target = position  # bloqueado: escolhe outro destino depois


## Atraído pela isca (passo "guiar"): segue quem a leva, parando a um passo dele.
func _tick_lured(delta: float) -> void:
	var to: Vector3 = lured_by.position - position
	to.y = 0
	var stop: float = float(Quests.live_rules("guiar").get("segue_tiles", 1.5))
	if to.length() <= stop:
		moving = false
		facing = Dir8.from_world(to)
		return
	_move(to.normalized() * minf(float(_def["speed"]) * delta, to.length() - stop))


## Destino de passeio perto de casa. Bicho medroso evita pontos perto de jogador
## (senão volta direto para quem o assustou e foge de novo, sem parar).
func _pick_wander_target() -> Vector3:
	var r: float = Fauna.WANDER_RADIUS
	var pick: Vector3 = home
	for _try: int in 6:
		pick = home + Vector3(randf_range(-r, r), 0, randf_range(-r, r))
		if int(_def["temperament"]) != Fauna.Temperament.FOGE or not _player_near(pick, _def["fear_radius"] * 1.5):
			return pick
	return position  # tudo perto de alguém: fica onde está


func _player_near(at: Vector3, radius: float) -> bool:
	for p: Player in get_tree().get_nodes_in_group("players"):
		if p.stats != null and not p.stats.is_dead() and p.position.distance_to(at) < radius:
			return true
	return false


## Persegue pelo caminho (contorna paredão pela escada). Sem caminho ou barrado,
## desiste em vez de andar no lugar.
func _chase_step(delta: float) -> void:
	var goal: Variant = WorldLayout.next_waypoint(position, _target.position, CHASE_PATH, RADIUS)
	if goal == null:
		_give_up()
		return
	var to_goal: Vector3 = (goal as Vector3) - position
	to_goal.y = 0
	if _move(to_goal.normalized() * minf(_def["chase_speed"] * delta, to_goal.length())):
		_blocked_for = 0.0
	else:
		_blocked_for += delta
		if _blocked_for >= GIVE_UP_TIME:
			_give_up()


func _give_up() -> void:
	_target = null
	moving = false
	_blocked_for = 0.0
	_ignore_left = IGNORE_TIME
	_wander_target = position


## Move com colisão (voando, só limita à borda do mapa). Vira para onde de fato andou.
## Retorna false se ficou barrado (andou menos da metade): aí fica parado em vez de
## andar no lugar.
func _move(motion: Vector3, fly: bool = false) -> bool:
	var factor: float = status.speed_factor()
	if factor <= 0.0:  # preso: fica parado, mas não conta como barrado
		moving = false
		return true
	motion *= factor
	var result: Vector3
	if fly:
		result = position + motion
		result.x = clampf(result.x, 0.5, WorldLayout.width() - 0.5)
		result.z = clampf(result.z, 0.5, WorldLayout.height() - 0.5)
		result.y = WorldLayout.height_at(result)
	else:
		result = WorldLayout.slide(position, motion, RADIUS)
	var moved := Vector3(result.x - position.x, 0.0, result.z - position.z)
	if moved.length() < Vector2(motion.x, motion.z).length() * 0.5:
		moving = false
		return false
	position = result
	moving = true
	facing = Dir8.from_world(moved)
	return true


# --- Visual (cliente) ---------------------------------------------------------

var _sheet_path: String = ""
var _styled_variant: String = ""


func _build_visuals() -> void:
	_sheet_path = sheet_for(species, variant)
	_styled_variant = variant
	if not SpriteSheet.exists(_sheet_path):
		return
	_sprite = SpriteSheet.make_animated(_sheet_path)
	add_child(_sprite)
	_shadow = SpriteSheet.make_shadow(_def["shadow"])
	add_child(_shadow)
	anim = SpriteMotion.new()
	anim.profile = MotionProfile.for_kind("animal")
	_sprite.add_child(anim)
	_status_view = StatusView.new()
	add_child(_status_view)


## Voz da espécie (som §3.4): dano e morte quando a vida cai, aviso quando começa a avisar.
func _update_visuals_sound_only() -> void:
	if hp < _last_hp:
		Sfx.play(StringName("%s_%s" % [species, "morte" if hp <= 0 else "dano"]), position, 0.0, {"source": self})
	if warning and not _last_warning and hp > 0:
		Sfx.play(StringName("%s_aviso" % species), position, 0.0, {"source": self})
	_last_warning = warning
	_last_hp = hp


func _update_visuals() -> void:
	visible = not is_dead() or (anim != null and anim.dying())
	_update_anim_motion()
	if variant != _styled_variant:
		_styled_variant = variant
		var target: String = sheet_for(species, variant)
		if target != _sheet_path and SpriteSheet.exists(target):
			_sheet_path = target
			_sprite.sprite_frames = SpriteSheet.load_frames(_sheet_path)
			SpriteSheet.configure(_sprite, _sheet_path)
			if anim:
				anim._base_scale = _sprite.scale
			_shown_mask = -1
	if status_mask != _shown_mask:  # cor e ícones do estado (habilidades §3.5)
		_shown_mask = status_mask
		if _status_view:
			_status_view.show_mask(status_mask, SpriteSheet.world_height(_sheet_path) * 0.75)
		_sprite.modulate = status_tint(status_mask)
		if anim:
			anim.rest_modulate = status_tint(status_mask)
	_update_visuals_sound_only()
	var seen: Dictionary = _view.on_action(action)
	if seen.get("event") == "start":
		_bite_in = float(seen["fire_in"])
		if anim:
			anim.windup(_bite_in)
	elif seen.get("event") == "cancel":
		_bite_in = -1.0
		if anim:
			anim.cancel()
	if _bite_in >= 0.0:
		_bite_in -= get_physics_process_delta_time()
		if _bite_in < 0.0:
			_attack_anim_left = 0.45
			if anim:
				anim.strike(Vector3(float(action[ActionView.AIM_X]), 0, float(action[ActionView.AIM_Z])) / 100.0)
	_attack_anim_left -= get_physics_process_delta_time()
	var action: String = "andar"
	if _attack_anim_left > 0.0:
		action = "atacar"
	elif flying:
		action = "voar"
	var pick: Array = DirAnim.resolve(_sprite.sprite_frames, action, facing, {})
	var anim: StringName = pick[0]
	DirAnim.switch(_sprite, anim)
	if moving or flying or _attack_anim_left > 0.0:
		if not _sprite.is_playing():
			_sprite.play(anim)
	else:
		_sprite.pause()
		_sprite.frame = 0
	_shadow.visible = not is_dead()

## Cor do efeito mais forte (cliente): atordoado amarelo, preso roxo, lento azul.
static func status_tint(mask: int) -> Color:
	return StatusView.tint(mask)


## Ritmo do passo pela velocidade real e morte/renascer no motor (cliente).
func _update_anim_motion() -> void:
	if anim == null:
		return
	var dt: float = maxf(get_physics_process_delta_time(), 0.0001)
	var measured: float = Vector2(position.x - _anim_last_pos.x, position.z - _anim_last_pos.z).length() / dt
	_anim_last_pos = position
	_anim_speed += (measured - _anim_speed) * (1.0 - exp(-12.0 * dt))
	anim.walk_factor = _anim_speed / maxf(float(_def.get("chase_speed", _def["speed"])), 0.1) if moving else 1.0
	var dead: bool = is_dead()
	if dead and not _was_dead:
		anim.die()
	elif not dead and _was_dead:
		anim.reset_alive()
	_was_dead = dead
