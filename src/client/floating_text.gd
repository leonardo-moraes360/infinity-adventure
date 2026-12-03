class_name FloatingText
extends Label3D
## Número de dano/cura que sobe e some acima de uma entidade.


## Número solto num ponto do mundo (acerto confirmado de entidade que este cliente não
## tem). `parent` recebe o rótulo; `at` é a posição dos pés.
static func spawn_at(parent: Node, at: Vector3, text: String, color: Color) -> void:
	var anchor := Node3D.new()
	anchor.position = at
	parent.add_child(anchor)
	spawn(anchor, text, color)
	anchor.get_tree().create_timer(1.0).timeout.connect(anchor.queue_free)


static func spawn(owner_node: Node3D, text: String, color: Color) -> void:
	var label := FloatingText.new()
	label.text = text
	label.modulate = color
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.pixel_size = 0.008
	label.font_size = 36
	label.outline_size = 10
	label.position = owner_node.position + Vector3(randf_range(-0.2, 0.2), 1.4, 0)
	owner_node.get_parent().add_child(label)
	var tween: Tween = label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y + 0.8, 0.7)
	tween.tween_property(label, "modulate:a", 0.0, 0.7).set_delay(0.25)
	tween.chain().tween_callback(label.queue_free)
