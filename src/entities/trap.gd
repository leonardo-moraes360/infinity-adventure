class_name Trap
extends Node3D
## Armadilha do Arqueiro: fica no chão; o primeiro bicho que pisar leva dano e fica preso.
## Servidor decide; o cliente só desenha um aro no chão.

const RADIUS: float = 0.8

## Só no servidor.
var owner_player: Player
var damage: int = 0
var root_time: float = 2.5
## Desequilibrado ao prender (s; §3.7, abre Brecha para o grupo).
var unbalance: float = 0.0
var left: float = 30.0

const TRAP_SPRITE: String = "res://assets/art/fx/armadilha.png"

var _mesh: MeshInstance3D
var _sprite: AnimatedSprite3D


func _ready() -> void:
	add_to_group("traps")
	if World.visuals_enabled():
		if SpriteSheet.exists(TRAP_SPRITE):
			_sprite = SpriteSheet.make_animated(TRAP_SPRITE)
			_sprite.play(&"armada")
			_sprite.position.y = 0.02
			add_child(_sprite)
		else:
			_mesh = MeshInstance3D.new()
			var torus := TorusMesh.new()
			torus.inner_radius = RADIUS * 0.75
			torus.outer_radius = RADIUS
			_mesh.mesh = torus
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = Color(0.75, 0.55, 0.3, 0.8)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_mesh.material_override = mat
			_mesh.position.y = 0.05
			_mesh.scale = Vector3(1, 0.2, 1)
			add_child(_mesh)


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	left -= delta
	if left <= 0.0 or not is_instance_valid(owner_player):
		queue_free()
		return
	for t: Node3D in get_tree().get_nodes_in_group("targets"):
		if t.is_dead():
			continue
		if Vector2(t.position.x - position.x, t.position.z - position.z).length() <= RADIUS + Combat.TARGET_RADIUS:
			owner_player.server_apply_hit(t, damage, {"root": root_time, "unbalance": unbalance} if unbalance > 0.0 else {"root": root_time})
			queue_free()
			return
