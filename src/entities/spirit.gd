class_name Spirit
extends Node3D
## Espírito lobo do Invocador: segue o dono e morde o alvo mais perto dele por um tempo.
## Não é alvo de nada. Servidor decide; o cliente desenha um lobo translúcido.

const FOLLOW_DIST: float = 1.2
const SPEED: float = 4.0
const AGGRO: float = 5.0
const BITE_RANGE: float = 1.0
const BITE_COOLDOWN: float = 1.1

## Replicados.
@export var facing: int = Dir8.S
@export var moving: bool = false

## Só no servidor.
var owner_player: Player
var damage: int = 5
var left: float = 15.0

var _bite_cd: float = 0.0
var _sprite: AnimatedSprite3D


func _ready() -> void:
	add_to_group("spirits")
	if World.visuals_enabled():
		_sprite = SpriteSheet.make_animated(Wolf.SHEET)
		_sprite.modulate = Color(0.7, 0.55, 1.0, 0.7)
		add_child(_sprite)


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		_server_tick(delta)
	if _sprite:
		var pick: Array = DirAnim.resolve(_sprite.sprite_frames, "andar", facing, Wolf.LEGACY_ANIMS)
		_sprite.flip_h = pick[1]
		DirAnim.switch(_sprite, pick[0])
		if moving:
			_sprite.play()
		else:
			_sprite.pause()


func _server_tick(delta: float) -> void:
	left -= delta
	_bite_cd = maxf(0.0, _bite_cd - delta)
	if left <= 0.0 or not is_instance_valid(owner_player) or owner_player.stats.is_dead():
		queue_free()
		return
	var target: Node3D = World.find(self).nearest_target(owner_player.position, AGGRO)
	var presa: Node3D = owner_player.signature.presa  # prioriza a Presa do Invocador (classes §3.3)
	if presa != null and is_instance_valid(presa) and owner_player.signature.is_presa(presa) and not presa.is_dead() \
			and presa.position.distance_to(owner_player.position) <= AGGRO:
		target = presa
	var goal: Vector3 = target.position if target else owner_player.position
	var to: Vector3 = goal - position
	to.y = 0
	var stop: float = BITE_RANGE if target else FOLLOW_DIST
	if to.length() > stop:
		var step: Vector3 = to.normalized() * minf(SPEED * delta, to.length() - stop)
		position = WorldLayout.slide(position, step, 0.25)
		facing = Dir8.from_world(step)
		moving = true
	else:
		moving = false
		if target and _bite_cd <= 0.0:
			_bite_cd = BITE_COOLDOWN
			facing = Dir8.from_world(to)
			owner_player.server_apply_hit(target, damage, {"summon": true,
				"knockback": float(Skills.DEFS["espirito_lobo"].get("knockback", 0.0))})
