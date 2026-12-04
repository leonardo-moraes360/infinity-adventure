class_name CombatResolver
extends RefCounted
## Ponto único do dano (ADR-0004 decisão 4): todo dano aplicado gera exatamente um
## HitEvent e vai para o CombatFeed. A regra de dano em si não muda nesta etapa.


## Mordida de lobo ou animal num jogador. Devolve o dano aplicado (0 se não pegou).
## `checked_at_e`: a invulnerabilidade já foi testada no tick do fim do preparo (esquiva
## compensada); o i-frame de agora não conta.
static func mob_hits_player(mob: Node3D, player: Player, amount: float, checked_at_e: bool = false) -> int:
	var applied: int = player.server_take_damage(amount, checked_at_e, mob.position)
	if applied > 0:
		emit(mob, player, applied, HitEvent.Kind.INIMIGO, &"leve", player.stats.is_dead(),
			1.0, 1.0, {}, material_of(mob))
	return applied


## Monta e entrega o evento de um dano já aplicado.
static func emit(attacker: Node3D, target: Node3D, damage: int, kind: int,
		weight: StringName = &"leve", killed: bool = false, m: float = 1.0, e: float = 1.0,
		push: Dictionary = {}, material: int = -1, extra_flags: int = 0) -> Dictionary:
	var world: World = World.find(target)
	if world == null:
		return {}
	var evt: Dictionary = {
		"tick": Ticks.now(),
		"attacker": world.entity_id(attacker),
		"target": world.entity_id(target),
		"action_seq": action_seq_of(attacker),
		"damage": damage,
		"kind": kind,
		"material": material if material >= 0 else material_of(target),
		"pos": target.position,
		"knockback": push.get("vec", Vector2.ZERO),
		"hitstop_ms": Combat.hitstop_ms(m, e, weight),
		"flags": (HitEvent.FLAG_ABATE if killed else 0) | (HitEvent.FLAG_PAREDE if push.get("wall", false) else 0) | extra_flags,
	}
	world.combat_feed.server_emit(evt, attacker, target)
	return evt


## Empurra o alvo (F3): `k` já com k_skill × k_arma; divide pela massa, metade se atordoado
## ou preso, e anda ao longo de KNOCKBACK_S no servidor. Bater na parede soma
## Desequilibrado. Devolve {vec: Vector2 (m no chão), wall: bool}; vazio se não empurra.
static func push(target: Node3D, direction: Vector3, k: float) -> Dictionary:
	var motion: Motion = target.get("motion")
	if motion == null or k <= 0.0:
		return {}
	if target is Player and (target as Player)._push_resist_left > 0.0:  # Grito de guerra
		return {}
	var st: StatusEffects = target.get("status")
	var controlled: bool = st != null and (st.has(StatusEffects.Kind.ATORDOADO) or st.has(StatusEffects.Kind.PRESO))
	var species: String = "lobo" if target is Wolf else str(target.get("species"))
	var dist: float = Combat.knockback(k, 1.0, Combat.mass_of(species), controlled)
	var dir := Vector3(direction.x, 0, direction.z)
	if dir.length_squared() < 0.0001:
		return {}
	motion.start(target.position, dir, dist, Ticks.from_s(Combat.KNOCKBACK_S))
	if motion.hit_wall and st != null:
		st.apply(StatusEffects.Kind.DESEQUILIBRADO, Combat.WALL_UNBALANCE_S)
	var n: Vector3 = dir.normalized() * dist
	return {"vec": Vector2(n.x, n.z), "wall": motion.hit_wall}


## Sequência da ação do atacante: campo `action` (ADR-0004) ou, para quem ainda não tem,
## o contador de ataques.
static func action_seq_of(attacker: Node) -> int:
	if attacker == null or not is_instance_valid(attacker):
		return 0
	var a: Variant = attacker.get("action")
	if a is PackedInt32Array and not (a as PackedInt32Array).is_empty():
		return (a as PackedInt32Array)[0]
	var s: Variant = attacker.get("attack_seq")
	return int(s) if s != null else 0


## Material do alvo para o som do acerto (por espécie/classe: story de som por material).
static func material_of(target: Node) -> int:
	var m: Variant = target.get("hit_material")
	if m != null:
		return int(m)
	return HitEvent.Mat.CARNE


## Servidor: pulso de Em brasa (F5) no alvo. O dano vai a crédito de quem acendeu (XP e
## abate); sem autor vivo, só tira vida. Sai como HitEvent DANO_NO_TEMPO, sem hit-stop.
static func burn(target: Node3D, amount: int) -> void:
	if amount <= 0 or target == null or not target.has_method("server_take_damage"):
		return
	var st: StatusEffects = target.get("status")
	var author: Node = st.burn_author if st else null
	if author is Player and is_instance_valid(author):
		(author as Player).server_dot_hit(target, amount)
	elif target is Player:
		(target as Player).server_take_damage(amount, true)
	else:
		target.server_take_damage(amount, null)
