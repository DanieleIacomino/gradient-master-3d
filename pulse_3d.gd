extends Node3D

@onready var mesh: MeshInstance3D = $MeshInstance3D

var start_position: Vector3
var end_position: Vector3
var feedback_value: float = 0.0
var speed: float = 1.85
var progress: float = 0.0
var pulse_material: StandardMaterial3D
var pulse_color: Color


func setup_pulse(from_pos: Vector3, to_pos: Vector3, feedback: float) -> void:
	start_position = from_pos
	end_position = to_pos
	feedback_value = clamp(feedback, -1.0, 1.0)

	position = start_position

	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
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

	pulse_color = final_color
	material.albedo_color = Color(final_color.r, final_color.g, final_color.b, 0.46)
	material.emission = final_color
	material.emission_energy_multiplier = 1.15
	pulse_material = material

	mesh.material_override = material
	scale = Vector3(1.1, 1.1, 1.1)


func _process(delta: float) -> void:
	progress += delta * speed

	position = start_position.lerp(end_position, progress)

	if pulse_material != null:
		var fade: float = sin(clamp(progress, 0.0, 1.0) * PI)
		pulse_material.albedo_color = Color(pulse_color.r, pulse_color.g, pulse_color.b, 0.18 + fade * 0.34)
		pulse_material.emission_energy_multiplier = 0.35 + fade * 0.9

	if progress >= 1.0:
		queue_free()
