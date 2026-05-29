extends Node3D

@onready var mesh: MeshInstance3D = $MeshInstance3D

func setup_connection(start_pos: Vector3, end_pos: Vector3) -> void:
	var direction := end_pos - start_pos
	var distance := direction.length()

	position = start_pos + direction * 0.5

	mesh.mesh.height = distance
	mesh.mesh.top_radius = 0.04
	mesh.mesh.bottom_radius = 0.04

	look_at(end_pos, Vector3.UP)
	rotate_object_local(Vector3.RIGHT, deg_to_rad(90))

func set_feedback(value: float) -> void:
	value = clamp(value, -1.0, 1.0)

	var material := StandardMaterial3D.new()
	material.emission_enabled = true

	var neutral_color := Color(0.45, 0.45, 0.45)
	var good_color := Color(0.0, 1.0, 0.25)
	var bad_color := Color(1.0, 0.05, 0.05)

	var final_color: Color

	if value > 0.0:
		final_color = neutral_color.lerp(good_color, value)
	elif value < 0.0:
		final_color = neutral_color.lerp(bad_color, abs(value))
	else:
		final_color = neutral_color

	material.albedo_color = final_color
	material.emission = final_color
	material.emission_energy_multiplier = 0.4 + abs(value) * 2.2

	mesh.material_override = material
