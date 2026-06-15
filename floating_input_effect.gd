extends Node3D

@onready var label: Label3D = $Label3D

var target_node: Node3D
var direction: int = 1


func setup(from_global_position: Vector3, target: Node3D, change_direction: int) -> void:
	target_node = target
	direction = 1 if change_direction >= 0 else -1
	global_position = from_global_position

	label.text = "+" if direction > 0 else "-"
	label.modulate = Color(0.1, 1.0, 0.55) if direction > 0 else Color(1.0, 0.35, 0.25)
	label.outline_modulate = Color(0.02, 0.03, 0.05, 0.95)

	var destination := target_node.global_position if is_instance_valid(target_node) else global_position
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "global_position", destination, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "scale", Vector3(0.45, 0.45, 0.45), 0.36)
	tween.tween_property(label, "modulate:a", 0.15, 0.36)
	tween.finished.connect(_on_arrived)


func _on_arrived() -> void:
	if is_instance_valid(target_node) and target_node.has_method("play_input_arrival_feedback"):
		target_node.play_input_arrival_feedback(direction)
	queue_free()
