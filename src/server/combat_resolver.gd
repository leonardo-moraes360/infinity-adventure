class_name CombatResolver
extends RefCounted
## Ponto único do dano (ADR-0004 decisão 4): todo dano aplicado gera exatamente um
## HitEvent e vai para o CombatFeed. A regra de dano em si não muda nesta etapa.


## Mordida de lobo ou animal num jogador. Devolve o dano aplicado (0 se não pegou).
static func mob_hits_player(mob: Node3D, player: Player, amount: float) -> int:
	var applied: int = player.server_take_damage(amount)
	if applied > 0:
		emit(mob, player, applied, HitEvent.Kind.INIMIGO, &"leve", player.stats.is_dead())
	return applied


## Monta e entrega o evento de um dano já aplicado.
static func emit(attacker: Node3D, target: Node3D, damage: int, kind: int,
		weight: StringName = &"leve", killed: bool = false, m: float = 1.0, e: float = 1.0) -> Dictionary:
	var world: World = World.find(target)
	if world == null:
		return {}
	var evt: Dictionary = {
		"tick": Ticks.now(),
		"attacker": world.entity_id(attacker),
		"target": world.entity_id(target),
		"action_seq": int(attacker.get("attack_seq")) if attacker and attacker.get("attack_seq") != null else 0,
		"damage": damage,
		"kind": kind,
		"material": material_of(target),
		"pos": target.position,
		"knockback": Vector2.ZERO,  # empurrão: story-003
		"hitstop_ms": Combat.hitstop_ms(m, e, weight),
		"flags": HitEvent.FLAG_ABATE if killed else 0,
	}
	world.combat_feed.server_emit(evt, attacker, target)
	return evt


## Material do alvo para o som do acerto (por espécie/classe: story de som por material).
static func material_of(target: Node) -> int:
	var m: Variant = target.get("hit_material")
	if m != null:
		return int(m)
	return HitEvent.Mat.CARNE
