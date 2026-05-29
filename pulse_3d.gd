extends Node3D

@onready var mesh: MeshInstance3D = $MeshInstance3D

var start_pos: Vector3
var end_pos: Vector3
var speed: float = 1.5
var progress: float = 0.0
var feedback: float = 0.0

func setup_pulse(from_pos: Vector3, to_pos: Vector3, feedback_value: float) -> void:
	start_pos = from_pos
	end_pos = to_pos
	feedback = clamp(feedback_value, -1.0, 1.0)
	progress = 0.0

	update_material()

func _process(delta: float) -> void:
	progress += delta * speed

	position = start_pos.lerp(end_pos, progress)

	if progress >= 1.0:
		queue_free()

func update_material() -> void:
	var material := StandardMaterial3D.new()
	material.emission_enabled = true

	var neutral_color := Color(0.45, 0.45, 0.45)
	var good_color := Color(0.0, 1.0, 0.25)
	var bad_color := Color(1.0, 0.05, 0.05)

	var final_color: Color

	if feedback > 0.0:
		final_color = neutral_color.lerp(good_color, feedback)
	elif feedback < 0.0:
		final_color = neutral_color.lerp(bad_color, abs(feedback))
	else:
		final_color = neutral_color

	material.albedo_color = final_color
	material.emission = final_color
	material.emission_energy_multiplier = 0.5 + abs(feedback) * 3.0

	mesh.material_override = material
