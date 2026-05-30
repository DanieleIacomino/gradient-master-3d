extends Node3D

@onready var mesh: MeshInstance3D = $MeshInstance3D

var start_position: Vector3
var end_position: Vector3
var feedback_value: float = 0.0
var speed: float = 2.8
var progress: float = 0.0


func setup_pulse(from_pos: Vector3, to_pos: Vector3, feedback: float) -> void:
	start_position = from_pos
	end_position = to_pos
	feedback_value = clamp(feedback, -1.0, 1.0)

	position = start_position

	var material := StandardMaterial3D.new()
	material.emission_enabled = true

	var neutral_color := Color(0.2, 0.6, 1.0)
	var good_color := Color(0.0, 1.0, 0.55)
	var bad_color := Color(1.0, 0.1, 0.1)

	var final_color: Color

	if feedback_value > 0.08:
		final_color = neutral_color.lerp(good_color, abs(feedback_value))
	elif feedback_value < -0.08:
		final_color = neutral_color.lerp(bad_color, abs(feedback_value))
	else:
		final_color = neutral_color

	material.albedo_color = final_color
	material.emission = final_color
	material.emission_energy_multiplier = 5.0

	mesh.material_override = material
	scale = Vector3(1.8, 1.8, 1.8)


func _process(delta: float) -> void:
	progress += delta * speed

	position = start_position.lerp(end_position, progress)

	if progress >= 1.0:
		queue_free()
