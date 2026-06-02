extends Node3D

@onready var mesh: MeshInstance3D = $MeshInstance3D

var base_radius: float = 0.025


func setup_connection(start_pos: Vector3, end_pos: Vector3) -> void:
	var direction := end_pos - start_pos
	var distance := direction.length()

	position = start_pos + direction * 0.5

	mesh.mesh.height = distance
	mesh.mesh.top_radius = base_radius
	mesh.mesh.bottom_radius = base_radius

	look_at(end_pos, Vector3.UP)
	rotate_object_local(Vector3.RIGHT, deg_to_rad(90))

	set_feedback(0.0)


func set_feedback(value: float) -> void:
	value = clamp(value, -1.0, 1.0)

	var material := StandardMaterial3D.new()
	material.emission_enabled = true

	var neutral_color := Color(0.28, 0.28, 0.32)
	var good_color := Color(0.0, 0.85, 0.55)
	var bad_color := Color(1.0, 0.18, 0.08)

	var final_color: Color
	var intensity: float = abs(value)

	if value > 0.08:
		final_color = neutral_color.lerp(good_color, intensity * 0.65)
	elif value < -0.08:
		final_color = neutral_color.lerp(bad_color, intensity * 0.65)
	else:
		final_color = neutral_color
		intensity = 0.0

	material.albedo_color = final_color
	material.emission = final_color
	material.emission_energy_multiplier = 0.08 + intensity * 0.35

	mesh.material_override = material

	mesh.mesh.top_radius = base_radius
	mesh.mesh.bottom_radius = base_radius
