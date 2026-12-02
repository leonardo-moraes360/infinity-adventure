class_name FloatingText
extends Label3D
## Número de dano/cura que sobe e some acima de uma entidade.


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
