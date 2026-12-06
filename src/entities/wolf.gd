class_name Wolf
extends Node3D
## Lobo da Floresta das Bruxas e do Pinheiral das Cinzas. IA e combate rodam no servidor; o cliente desenha.

const SHEET: String = "res://assets/art/monstros/lobo.png"
const MONSTER_ART: String = "res://assets/art/monstros/%s.png"
## Mapeia variantes legadas para a arte definitiva 8-dir (72 ppu).
const VARIANT_SHEET_ALIAS: Dictionary = {"lobo_marcado": "lobo_quebrado"}


## Resolve a spritesheet definitiva para a variante / contaminação do lobo.
static func sheet_for(variant_id: String, is_marcado: bool = false, is_estilhacado: bool = false) -> String:
	var key: String = String(VARIANT_SHEET_ALIAS.get(variant_id, variant_id))
	if key != "":
		var dedicated: String = MONSTER_ART % key
		if SpriteSheet.exists(dedicated):
			return dedicated
	if is_estilhacado:
		var est: String = MONSTER_ART % "lobo_estilhacado"
		if SpriteSheet.exists(est):
			return est
	if is_marcado:
		var qbr: String = MONSTER_ART % "lobo_quebrado"
		if SpriteSheet.exists(qbr):
			return qbr
	return SHEET
## Números do lobo vêm de data/fauna/especies.json (ADR-0006). MAX_HP/DAMAGE = no nível base.
static var MAX_HP: int = Fauna.scaled("lobo", int(Fauna.WOLF["nivel"][0]))["hp"]
static var DAMAGE: int = Fauna.scaled("lobo", int(Fauna.WOLF["nivel"][0]))["damage"]
static var ATTACK_RANGE: float = float(Fauna.WOLF["attack_range"])
static var ATTACK_COOLDOWN: float = float(Fauna.WOLF["attack_cooldown"])
static var AGGRO_RADIUS: float = float(Fauna.WOLF["aggro_radius"])
const LEASH_RADIUS: float = 10.0
static var CHASE_SPEED: float = float(Fauna.WOLF["chase_speed"])
static var WANDER_SPEED: float = float(Fauna.WOLF["speed"])
const RESPAWN_TIME: float = 15.0
## Só percebe quem consegue alcançar andando em até tantos tiles (o paredão entre a
## mata e a vila esconde quem está embaixo).
const AGGRO_PATH: int = 8
## Desiste da perseguição se o caminho passar disso.
const CHASE_PATH: int = 16
## Tempo barrado sem sair do lugar até desistir do alvo.
const GIVE_UP_TIME: float = 1.0
## Depois de desistir, ignora jogadores por esse tempo.
const IGNORE_TIME: float = 3.0
const RADIUS: float = 0.3
## Preparação da mordida (s; bestiário §4, enxame: lobo 0,45).
static var WINDUP: float = float(Fauna.WOLF["windup"])
## Material do acerto no lobo (som por material).
const MATERIAL: int = HitEvent.Mat.PELO
## Tags dos placeholders antigos (só de lado, olhando à direita).
const LEGACY_ANIMS: Dictionary = {"andar": "walk", "atacar": "attack"}

## Replicados.
@export var hp: int = MAX_HP
@export var facing: int = Dir8.SL  ## Dir8, relativo à tela
@export var moving: bool = false
## Golpe corrente com preparo (ADR-0004 decisão 3); windup_until = start + windup.
@export var action: PackedInt32Array = PackedInt32Array()
@export var aggro: bool = false  ## tem alvo (som de rosnado no cliente)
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
## Quem feriu o lobo desde que nasceu (peer ids): crédito em grupo (missoes §3.3).
var hitters: PackedInt32Array = []

## Servidor: morreu (para o diretor de spawn contar a pressão de caça).
signal died

var xp_reward: int = Fauna.scaled("lobo", int(Fauna.WOLF["nivel"][0]))["xp"]
## Nível do bicho (bestiário §3.4): o diretor de spawn sorteia pela zona; padrão = nível base.
@export var level: int = int(Fauna.WOLF["nivel"][0])
var max_hp: int = MAX_HP
## Variante (bestiário §3.5): "" = lobo; "lobo_jovem" = sozinho ou em dupla, sem matilha, foge
## com pouca vida. Vai ao cliente no spawn (nome na tela).
@export var variant: String = ""
## Marcado pela Corrente (bestiário §3.4, V4): atraído pela Carga, para entre golpes e, ferido,
## deita em vez de fugir. Replicado (o pet fica triste perto; o cliente tinge).
@export var marcado: bool = false
## Prostrado (Marcado abaixo de 25% de vida): parado até levar golpe ou 10 s passarem.
@export var prostrado: bool = false
## Estilhaçado (§3.4): ao morrer estoura com aviso de 0,8 s e dano em área (replicado: aviso).
@export var estilhacado: bool = false
@export var bursting: bool = false
var _burst_left: float = -1.0
## Mistério (§3.7): à noite, alguns Marcados andam em fila para leste sem atacar.
var pilgrim: bool = false
var _pause_left: float = 0.0
var _prostrate_left: float = 0.0
var _prostrated_once: bool = false
## Alvo de passo (missoes §3.6): só estes peers veem e acertam. Vazio = todos.
var only_peers: PackedInt32Array = []
## Quem está num rito da Pedra não vê nem acerta o Cinzento de mundo (historia §3.5).
var hidden_from: PackedInt32Array = []
## Lobo do rito (historia §3.5): não caça; o rito comanda as investidas de aviso.
var rite_calm: bool = false
## Último golpe recebido (s, relógio do processo): o alvo de passo some sem combate.
var last_hit_at: float = 0.0
var _flee_below: float = 0.0
var damage: int = DAMAGE

var _attack_cd: float = 0.0
var _respawn_left: float = 0.0
var _wander_target: Vector3 = Vector3.ZERO
var _wander_wait: float = 0.0
var _target: Player
var _blocked_for: float = 0.0
var _ignore_left: float = 0.0
var _sprite: AnimatedSprite3D
var _bar: Node3D
var _bar_fill: MeshInstance3D
var _last_hp: int = MAX_HP
var _view: ActionView = ActionView.new()
## Cliente: animação cartum no motor.
var anim: SpriteMotion
var _anim_last_pos: Vector3 = Vector3.ZERO
var _anim_speed: float = 0.0
var _was_dead: bool = false
var _bite_in: float = -1.0  # cliente: s até a mordida (fim do preparo)
var _warn: Node  # cliente: voz do aviso de ataque
## Servidor: golpe com preparo.
var attack: MobAttack = MobAttack.new(Engine.get_physics_frames())
var hit_material: int = MATERIAL
var _attack_anim_left: float = 0.0
var _last_aggro: bool = false
var _howl_left: float = randf_range(8.0, 40.0)


func _ready() -> void:
	add_to_group("wolves")
	add_to_group("targets")
	if multiplayer.is_server():
		if home == Vector3.ZERO:
			home = position
		_wander_target = position
	if World.visuals_enabled():
		_build_visuals()


var potion_drop_chance: float = Items.potion_chance("lobo")


func display_name() -> String:
	return String(Fauna.variant(variant).get("nome", "Lobo")) if variant != "" else "Lobo"


## Servidor: vira a variante `id` (dados em `variantes` de especies.json).
func set_variant(id: String) -> void:
	variant = id
	_flee_below = float(Fauna.variant(id).get("foge_vida", 0.0))
	marcado = bool(Fauna.variant(id).get("marcado", false))
	estilhacado = bool(Fauna.variant(id).get("estilhacado", false))
	pilgrim = marcado and randf() < float(Fauna.variant(id).get("peregrino_noite", 0.0))
	if marcado:
		_flee_below = 0.0  # Marcado não foge (V4)


## Alvo de passo: só o dono (e o grupo) vê e acerta (missoes §3.6).
func can_be_seen_by(peer: int) -> bool:
	return (only_peers.is_empty() or peer in only_peers) and not peer in hidden_from


## Investida de aviso do rito: preparo com a telegrafia da mordida, depois arranca `tiles` na
## direção de `target` e morde se ele não saiu do caminho (historia §3.5; dano provisório).
func rite_charge(target: Player, windup_s: float, tiles: float, dmg: float) -> void:
	if is_dead() or attack.busy():
		return
	var to: Vector3 = target.position - position
	to.y = 0
	if to.length() < 0.01:
		return
	facing = Dir8.from_world(to)
	attack.start(windup_s, Vector2(to.x, to.z).normalized(), Callable(),
		func() -> void:
			if not is_instance_valid(target) or is_dead():
				return
			var dir: Vector3 = to.normalized()
			motion.start(position, dir, tiles, Ticks.from_s(0.3))
			var end: Vector3 = position + dir * tiles
			var seg: Vector3 = end - position
			var rel: Vector3 = target.position - position
			var tproj: float = clampf(rel.dot(seg) / maxf(seg.length_squared(), 0.0001), 0.0, 1.0)
			if (position + seg * tproj).distance_to(target.position) <= ATTACK_RANGE:
				target.server_incoming_bite(self, dmg, ATTACK_RANGE))
	action = attack.packed()


## Raio em que este lobo percebe `p` antes do dia e do clima: o Marcado é atraído pela Carga
## de quem não tem Graça, +Carga/25 tiles até +4 (bestiário §4).
func perception_of(p: Player) -> float:
	var r: float = AGGRO_RADIUS
	if marcado and not p.stats.has_grace():
		r += minf(4.0, float(p.stats.charge) / 25.0)
	return r


## Estouro do Estilhaçado: dano em área de 1,5 tiles em quem ficou perto.
func _burst() -> void:
	bursting = false
	var b: Dictionary = Fauna.variant(variant).get("estouro", {})
	for p: Node in get_tree().get_nodes_in_group("players"):
		var pl: Player = p as Player
		if pl != null and pl.stats != null and not pl.stats.is_dead() \
				and Vector2(pl.position.x - position.x, pl.position.z - position.z).length() <= float(b.get("raio", 1.5)):
			pl.server_take_damage(float(b.get("dano", 18)), false, position)


## Pausa entre golpes e prostração do Marcado (V4). Devolve true enquanto ele está parado.
func _tick_marked(delta: float) -> bool:
	var vr: Dictionary = Fauna.variant(variant)
	if pilgrim and _target == null and WorldClock.is_rule_night(WorldClock.day_phase()):
		for p: Node in get_tree().get_nodes_in_group("players"):  # só reage a quem bloqueia o caminho
			var to: Vector3 = (p as Node3D).position - position
			if to.x > 0.0 and to.length() <= 1.5:
				return false
		_target = null
		aggro = false
		moving = true
		_move(Vector3(1, 0, 0) * 0.8 * delta)  # em fila para leste, puxados pelos sonhos da cria
		facing = Dir8.from_world(Vector3(1, 0, 0))
		return true
	if prostrado:
		_prostrate_left -= delta
		moving = false
		if _prostrate_left <= 0.0:
			prostrado = false  # 10 s sem golpe: volta a lutar
		return prostrado
	if not _prostrated_once and float(hp) / maxf(1.0, float(max_hp)) < float(vr.get("prostrado_vida", 0.25)):
		_prostrated_once = true
		prostrado = true
		_prostrate_left = float(vr.get("prostrado_s", 10.0))
		moving = false
		return true
	if _pause_left > 0.0:
		_pause_left -= delta
		moving = false
		return true
	return false


## Chave de drop e ouro (bestiário §3.11): a variante tem a própria linha.
func loot_key() -> String:
	return variant if variant != "" else "lobo"


func is_dead() -> bool:
	return hp <= 0


## Aplica dano. Retorna true se este golpe matou o lobo.
func server_take_damage(amount: int, attacker: Player) -> bool:
	if is_dead():
		return false
	last_hit_at = Time.get_ticks_msec() / 1000.0
	if attacker and not attacker.peer_id in hitters:  # crédito em grupo (missoes §3.3)
		hitters.append(attacker.peer_id)
	hp = maxi(0, hp - amount)
	if prostrado:
		prostrado = false  # golpe tira o Marcado do chão: volta a lutar
	if attacker and not attacker.stats.is_dead():
		_target = attacker
	if is_dead():
		_respawn_left = RESPAWN_TIME
		if estilhacado:  # estoura depois do aviso (§3.4)
			_burst_left = float(Fauna.variant(variant).get("estouro", {}).get("aviso_s", 0.8))
			bursting = true
		died.emit()
		moving = false
		_target = null
		aggro = false
		return true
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
		attack.abort()  # morte ou atordoado no preparo: não morde
		action = attack.packed()
	attack.advance()
	if attack.busy() and not motion.active():
		moving = false  # parado no preparo, virado para onde mirou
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
		if _burst_left >= 0.0:
			_burst_left -= delta
			if _burst_left < 0.0:
				_burst()
		if not respawns:
			return
		_respawn_left -= delta
		if _respawn_left <= 0.0:
			hp = max_hp
			hitters = PackedInt32Array()
			_prostrated_once = false
			prostrado = false
			position = home
			_wander_target = home
		return
	_ignore_left = maxf(0.0, _ignore_left - delta)
	if rite_calm:  # ronda parado e rosna; o rito decide as investidas
		moving = false
		return
	if marcado and _tick_marked(delta):
		return
	if _retreating(delta):
		return
	if _eating_left > 0.0:  # comendo a presa: só reage a quem chega bem perto (bestiário §3.1)
		_eating_left -= delta
		moving = false
		var near: float = float(FaunaTraits.cfg().get("comer_reage_raio", 2.0))
		for p: Player in get_tree().get_nodes_in_group("players"):
			if p.stats != null and not p.stats.is_dead() and p.position.distance_to(position) <= near:
				_eating_left = 0.0
				_target = p
		if _eating_left > 0.0:
			return
	_pick_target()
	if _target == null and _hunt(delta):
		return
	aggro = _target != null
	if _target:
		var to_target: Vector3 = _target.position - position
		to_target.y = 0
		if to_target.length() > ATTACK_RANGE:
			_chase(delta)
		else:
			moving = false
			facing = Dir8.from_world(to_target)
			if _attack_cd <= 0.0:
				_start_bite(to_target)
	else:
		_wander(delta)


## Para, vira para o alvo e prepara a mordida; no fim do preparo morde se o alvo ainda
## estiver a ≤ ATTACK_RANGE × 1,15 (bestiário §3.3, §4).
func _start_bite(to_target: Vector3) -> void:
	var target: Player = _target
	attack.start(WINDUP, Vector2(to_target.x, to_target.z).normalized(),
		func() -> void: _attack_cd = ATTACK_COOLDOWN,
		func() -> void:
			if marcado:  # depois do golpe para e olha em volta (V4): a janela de ataque
				_pause_left = float(Fauna.variant(variant).get("pausa_s", 0.6))
			if is_instance_valid(target) and not is_dead():
				target.server_incoming_bite(self, damage, ATTACK_RANGE))
	action = attack.packed()


## Aviso mirando o jogador deste cliente = prioridade 0; senão criatura em aggro (2).
func _warn_priority(aim: Vector2) -> int:
	for p: Node in get_tree().get_nodes_in_group("players"):
		if p.has_method("is_local") and p.is_local():
			var to := Vector2(p.position.x - position.x, p.position.z - position.z)
			if to.length() <= ATTACK_RANGE * 2.0 and (aim.length() < 0.01 or to.normalized().dot(aim.normalized()) > 0.6):
				return 0
	return 2


func _pick_target() -> void:
	if _target and (not is_instance_valid(_target) or _target.stats.is_dead() or _target.position.distance_to(home) > LEASH_RADIUS):
		_target = null
	if _target or _ignore_left > 0.0:
		return
	for m: Node3D in FaunaTraits.mates(self, get_tree()):  # matilha divide o alvo
		var t: Variant = m.get("_target")
		if t is Player and is_instance_valid(t) and not (t as Player).stats.is_dead() \
				and (t as Player).position.distance_to(position) <= float(FaunaTraits.cfg().get("matilha_raio", 10.0)):
			_target = t
			return
	var bold: float = float(Fauna.behaviour(Fauna.WOLF, WorldClock.day_phase(), &"limpo")["alert"])  # mais ousado à noite
	var mods: float = bold * Weather.perception_factor(position)  # clima (habilidades §3.8)
	if (marcado or estilhacado) and Weather.state_at_pos(position, WorldClock.now()) == &"cinza":
		mods *= 1.2  # Marcados e Estilhaçados sentem mais na cinza (§4)
	var best: float = INF
	for p: Player in get_tree().get_nodes_in_group("players"):
		if p.stats == null or p.stats.is_dead() or not can_be_seen_by(p.peer_id):
			continue
		var d: float = p.position.distance_to(position)
		if d < best and d < perception_of(p) * mods and p.position.distance_to(home) <= LEASH_RADIUS \
				and not WorldLayout.find_path(position, p.position, AGGRO_PATH).is_empty():
			best = d
			_target = p


## Persegue pelo caminho (desce pela escada em vez de forçar o paredão). Se não há
## caminho ou fica barrado, desiste em vez de andar no lugar.
func _chase(delta: float) -> void:
	# Matilha cerca: cada membro mira um ângulo em volta do alvo (bestiário §3.1).
	var aim_at: Vector3 = FaunaTraits.encircle_point(self, _target, ATTACK_RANGE, get_tree())
	if not WorldLayout.is_walkable(aim_at):
		aim_at = _target.position
	var goal: Variant = WorldLayout.next_waypoint(position, aim_at, CHASE_PATH, RADIUS)
	if goal == null:
		_give_up()
		return
	var to_goal: Vector3 = (goal as Vector3) - position
	to_goal.y = 0
	if _move(to_goal.normalized() * minf(CHASE_SPEED * delta, to_goal.length())):
		_blocked_for = 0.0
	else:
		_blocked_for += delta
		if _blocked_for >= GIVE_UP_TIME:
			_give_up()


func _give_up() -> void:
	_target = null
	aggro = false
	moving = false
	_blocked_for = 0.0
	_ignore_left = IGNORE_TIME
	_wander_target = position


func _wander(delta: float) -> void:
	_avoid_check()
	var to: Vector3 = _wander_target - position
	to.y = 0
	if to.length() < 0.1:
		moving = false
		_wander_wait -= delta
		if _wander_wait <= 0.0:
			_wander_wait = randf_range(2.0, 4.5)
			_wander_target = home + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
		return
	if not _move(to.normalized() * minf(WANDER_SPEED * delta, to.length())):
		_wander_target = position  # bloqueado: escolhe outro destino depois


## Move com colisão. Vira para onde de fato andou (deslizando na parede, olha para o
## lado do deslize). Retorna false se ficou barrado (andou menos da metade): aí fica
## parado em vez de andar no lugar.
func _move(motion: Vector3) -> bool:
	var factor: float = status.speed_factor()
	if factor <= 0.0:  # preso: fica parado, mas não conta como barrado
		moving = false
		return true
	motion *= factor
	var result: Vector3 = WorldLayout.slide(position, motion, RADIUS)
	var moved := Vector3(result.x - position.x, 0.0, result.z - position.z)
	if moved.length() < Vector2(motion.x, motion.z).length() * 0.5:
		moving = false
		return false
	position = result
	moving = true
	facing = Dir8.from_world(moved)
	return true


# --- Visual (cliente) ---------------------------------------------------------

var _sheet_path: String = SHEET


func _build_visuals() -> void:
	_sheet_path = sheet_for(variant, marcado, estilhacado)
	_sprite = SpriteSheet.make_animated(_sheet_path)
	add_child(_sprite)
	add_child(SpriteSheet.make_shadow(1.0))
	_bar = Node3D.new()
	_bar.position = Vector3(0, SpriteSheet.world_height(_sheet_path) + 0.35, 0)
	add_child(_bar)
	_bar.add_child(_bar_quad(Color(0.1, 0.08, 0.12), 0.0))
	_bar_fill = _bar_quad(Color(0.85, 0.2, 0.2), 0.001)
	_bar.add_child(_bar_fill)
	anim = SpriteMotion.new()
	anim.profile = MotionProfile.for_kind("lobo")
	_sprite.add_child(anim)
	_status_view = StatusView.new()
	add_child(_status_view)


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


var _styled: String = ""
var _shown_prostrado: bool = false


## Cor da variante: sheets dedicadas já trazem cor e porte pintados a 72 ppu; só aplica
## "tom" legado se cair na sheet base `lobo.png`.
func _variant_tint() -> Color:
	var c: Color = Color.WHITE
	if _sheet_path == SHEET and variant != "":
		c = Color(String(Fauna.variant(variant).get("tom", "#ffffff")))
	return c.darkened(0.35) if prostrado else c  # prostrado: deitado, apagado (V4)


func _apply_variant_visuals() -> void:
	var target: String = sheet_for(variant, marcado, estilhacado)
	if target != _sheet_path:
		_sheet_path = target
		_sprite.sprite_frames = SpriteSheet.load_frames(_sheet_path)
		SpriteSheet.configure(_sprite, _sheet_path)
		if _bar:
			_bar.position = Vector3(0, SpriteSheet.world_height(_sheet_path) + 0.35, 0)
	var sc: float = 1.0 if _sheet_path != SHEET else float(Fauna.variant(variant).get("escala", 1.0))
	_sprite.scale = Vector3(sc, Iso.BILLBOARD_Y_SCALE * sc, sc)
	if anim:
		anim._base_scale = _sprite.scale  # a animação respira em cima do porte
	_shown_mask = -1  # reaplica a cor com o tom da variante


func _update_visuals() -> void:
	visible = not is_dead() or (anim != null and anim.dying())
	_update_anim_motion()
	if prostrado != _shown_prostrado:
		_shown_prostrado = prostrado
		_shown_mask = -1
	var style_key: String = "%s|%d|%d" % [variant, int(marcado), int(estilhacado)]
	if style_key != _styled:
		_styled = style_key
		_apply_variant_visuals()
	if status_mask != _shown_mask:  # cor e ícones do estado (habilidades §3.5)
		_shown_mask = status_mask
		if _status_view:
			_status_view.show_mask(status_mask, SpriteSheet.world_height(_sheet_path) * 0.75)
		_sprite.modulate = status_tint(status_mask) * _variant_tint()
		if anim:
			anim.rest_modulate = status_tint(status_mask) * _variant_tint()
	var seen: Dictionary = _view.on_action(action)
	if seen.get("event") == "start":
		_bite_in = float(seen["fire_in"])  # segura o preparo: agacha até o bote
		if anim:
			anim.windup(_bite_in)
		_warn = Sfx.play(&"lobo_aviso", position, 0.0, {"priority": _warn_priority(seen["aim"]), "source": self})
	elif seen.get("event") == "cancel":
		_bite_in = -1.0
		if anim:
			anim.cancel()
		if _warn and is_instance_valid(_warn) and _warn.has_method("stop"):
			_warn.call("stop")  # aviso cortado no cancelamento (som §3.5)
	if _bite_in >= 0.0:
		_bite_in -= get_physics_process_delta_time()
		if _bite_in < 0.0:
			_attack_anim_left = 0.4
			if anim:
				anim.strike(Vector3(float(action[ActionView.AIM_X]), 0, float(action[ActionView.AIM_Z])) / 100.0)
			Sfx.play(&"lobo_mordida", position)
	_attack_anim_left -= get_physics_process_delta_time()
	var attacking: bool = _attack_anim_left > 0.0
	var wact: String = "andar"
	if prostrado and _sprite.sprite_frames.has_animation("caido_" + Dir8.NAMES[facing]):
		wact = "caido"
	elif attacking:
		wact = "atacar"
	elif moving and aggro and _sprite.sprite_frames.has_animation("galope_" + Dir8.NAMES[facing]):
		wact = "galope"
	var pick: Array = DirAnim.resolve(_sprite.sprite_frames, wact, facing, LEGACY_ANIMS)
	var anim: StringName = pick[0]
	_sprite.flip_h = pick[1]
	DirAnim.switch(_sprite, anim)
	if moving or attacking:
		if not _sprite.is_playing():
			_sprite.play(anim)
	else:
		_sprite.pause()
		_sprite.frame = 0  # parado: pose em pé, não congelado no meio do passo
	if hp < _last_hp:
		Sfx.play(&"lobo_morte" if hp <= 0 else &"lobo_dano", position)
		if hp <= 0 and variant == "cinzento":
			Musica.stinger("vitoria")  # o Cinzento caiu (som §3.2)
	_last_hp = hp
	if aggro and not _last_aggro and not is_dead():
		Sfx.play(&"lobo_rosnado", position)
	_last_aggro = aggro
	if not aggro and not is_dead():
		_howl_left -= get_physics_process_delta_time()
		if _howl_left <= 0.0:
			_howl_left = randf_range(30.0, 75.0)
			Sfx.play(&"lobo_uivo", position)
	if not multiplayer.is_server() and level > 0:
		max_hp = Fauna.scaled("lobo", level)["hp"]  # cliente: deriva do nível replicado
	var ratio: float = float(hp) / maxf(float(max_hp), 1.0)
	_bar.visible = ratio < 1.0 and not is_dead() and _seen_through_weather()
	_bar_fill.scale.x = maxf(0.001, ratio)

## Cliente: sob neblina a barra só aparece até 8 m do jogador local (habilidades §3.8).
func _seen_through_weather() -> bool:
	var world: World = World.find(self)
	var me: Player = world.get_player(multiplayer.get_unique_id()) if world else null
	return me == null or Weather.names_visible(me.position, position)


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
	anim.walk_factor = _anim_speed / maxf((WANDER_SPEED + CHASE_SPEED) * 0.5, 0.1) if moving else 1.0
	var dead: bool = is_dead()
	if dead and not _was_dead:
		anim.die()
	elif not dead and _was_dead:
		anim.reset_alive()
	_was_dead = dead


## Servidor: põe o bicho no nível (bestiário §4): vida, dano e XP escalados.
func set_level(l: int) -> void:
	level = l
	var sc: Dictionary = Fauna.scaled("lobo", l)
	var vr: Dictionary = Fauna.variant(variant) if variant != "" else {}
	max_hp = roundi(float(sc["hp"]) * float(vr.get("vida_k", 1.0)))  # Marcado: vida ×1,5, dano ×1,2, XP ×2 (§4)
	hp = max_hp
	damage = roundi(float(sc["damage"]) * float(vr.get("dano_k", 1.0)))
	xp_reward = roundi(float(sc["xp"]) * float(vr.get("xp_k", 1.0)))


# --- Traços (bestiário §3.1, §4) ---------------------------------------------------

var _eating_left: float = 0.0
var _hunger_left: float = randf_range(120.0, 240.0)
var _hunt_left: float = 0.0
var _prey: Node3D
var _retreat: bool = false


## Moral da matilha: recua para casa e ignora jogadores até chegar.
func _retreating(delta: float) -> bool:
	var ratio: float = float(hp) / maxf(float(max_hp), 1.0)
	if not _retreat and not marcado and (FaunaTraits.pack_breaks(self, ratio, get_tree()) or (_flee_below > 0.0 and ratio < _flee_below)):
		_retreat = true
		_target = null
		_prey = null
		aggro = false
	if not _retreat:
		return false
	var to: Vector3 = home - position
	to.y = 0
	if to.length() < 0.5:
		_retreat = false
		_ignore_left = IGNORE_TIME
		moving = false
		return true
	_move(to.normalized() * minf(CHASE_SPEED * delta, to.length()))
	return true


## Predador com fome caça presas (bestiário §3.1; fome em §4). Devolve true se está caçando.
func _hunt(delta: float) -> bool:
	var c: Dictionary = FaunaTraits.cfg()
	_hunger_left -= delta
	if _hunger_left > 0.0 and _prey == null:
		return false
	if _prey == null or not is_instance_valid(_prey) or _prey.is_dead():
		if _hunt_left <= 0.0:
			_hunt_left = float(c.get("fome_busca_s", 30.0))
		_hunt_left -= delta
		_prey = FaunaTraits.nearest_prey(position, float(c.get("caca_raio", 10.0)), get_tree())
		if _prey == null:
			if _hunt_left <= 0.0:  # não achou: volta ao normal até a próxima fome
				var iv: Array = c.get("fome_intervalo", [120, 240])
				_hunger_left = randf_range(float(iv[0]), float(iv[1]))
			return false
	var to: Vector3 = _prey.position - position
	to.y = 0
	if to.length() > ATTACK_RANGE:
		_move(to.normalized() * minf(CHASE_SPEED * delta, to.length()))
		return true
	moving = false
	facing = Dir8.from_world(to)
	if _attack_cd <= 0.0 and not attack.busy():
		var prey: Node3D = _prey
		attack.start(WINDUP, Vector2(to.x, to.z).normalized(), func() -> void: _attack_cd = ATTACK_COOLDOWN,
			func() -> void:
				if is_instance_valid(prey) and not prey.is_dead() and prey.position.distance_to(position) <= ATTACK_RANGE * Fauna.HIT_RANGE_FACTOR:
					if prey.server_take_damage(damage, null):
						_prey = null
						_eating_left = float(c.get("comer_s", 20.0))
						var iv: Array = c.get("fome_intervalo", [120, 240])
						_hunger_left = randf_range(float(iv[0]), float(iv[1]))
		)
		action = attack.packed()
	return true


## evita:urso — mantém distância, a não ser que a matilha tenha 4 ou mais.
func _avoid_check() -> void:
	var other: String = FaunaTraits.avoids(Fauna.WOLF)
	if other == "":
		return
	var c: Dictionary = FaunaTraits.cfg()
	if FaunaTraits.mates(self, get_tree()).size() + 1 >= int(c.get("evita_matilha_min", 4)):
		return
	var r: float = float(c.get("evita_raio", 8.0))
	for a: Node in get_tree().get_nodes_in_group("animals"):
		if a.get("species") == other and not a.is_dead() and (a as Node3D).position.distance_to(position) < r:
			var away: Vector3 = position - (a as Node3D).position
			away.y = 0
			_wander_target = position + away.normalized() * r
			return
