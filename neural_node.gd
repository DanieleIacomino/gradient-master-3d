extends Node3D

signal weight_changed(changed_node, direction)

@export var weight: float = 0.0
@export var secret_bias: float = 0.0
@export var node_name: String = "Node"
@export var is_interactive: bool = true
@export var node_type: String = "input"

@export var weight_step: float = 0.75
@export var min_weight: float = -2.0
@export var max_weight: float = 2.0

@onready var mesh: MeshInstance3D = $MeshInstance3D
@onready var label: Label3D = $Label3D
@onready var area: Area3D = $Area3D


func _ready() -> void:
	update_visual()

	if area != null:
		area.input_event.connect(_on_input_event)


func get_effective_value() -> float:
	return weight + secret_bias


func increase_weight() -> bool:
	if not is_interactive:
		return false

	weight = clamp(weight + weight_step, min_weight, max_weight)
	update_visual()
	weight_changed.emit(self, 1)
	return true


func decrease_weight() -> bool:
	if not is_interactive:
		return false

	weight = clamp(weight - weight_step, min_weight, max_weight)
	update_visual()
	weight_changed.emit(self, -1)
	return true


func play_input_arrival_feedback(direction: int) -> void:
	if mesh == null:
		return

	var flash_color := Color(0.1, 1.0, 0.55) if direction > 0 else Color(1.0, 0.35, 0.25)
	var flash := OmniLight3D.new()
	flash.light_color = flash_color
	flash.light_energy = 1.8
	flash.omni_range = 1.4
	add_child(flash)

	mesh.scale = Vector3.ONE
	var tween := create_tween()
	tween.tween_property(mesh, "scale", Vector3(1.18, 1.18, 1.18), 0.09).set_trans(Tween.TRANS_SINE)
	tween.tween_property(mesh, "scale", Vector3.ONE, 0.14).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(flash, "light_energy", 0.0, 0.23)
	tween.finished.connect(flash.queue_free)


func play_success_feedback() -> void:
	var effect := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.38
	sphere.height = 0.76
	effect.mesh = sphere
	effect.scale = Vector3(0.2, 0.2, 0.2)
	add_child(effect)

	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.0, 1.0, 0.45, 0.55)
	material.emission_enabled = true
	material.emission = Color(0.0, 1.0, 0.35)
	material.emission_energy_multiplier = 1.1
	effect.material_override = material

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(effect, "scale", Vector3(1.55, 1.55, 1.55), 0.46).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.56)
	tween.finished.connect(effect.queue_free)


func play_error_feedback() -> void:
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(1.0, 0.05, 0.0, 0.78)
	material.emission_enabled = true
	material.emission = Color(1.0, 0.08, 0.0)
	material.emission_energy_multiplier = 1.1

	for i in range(3):
		var spark := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.06, 0.06, 0.55)
		spark.mesh = box
		spark.material_override = material
		spark.position = Vector3(
			randf_range(-0.32, 0.32),
			randf_range(-0.32, 0.32),
			randf_range(-0.32, 0.32)
		)
		spark.rotation = Vector3(
			randf_range(-PI, PI),
			randf_range(-PI, PI),
			randf_range(-PI, PI)
		)
		add_child(spark)

		var tween := create_tween()
		tween.set_parallel(true)
		tween.tween_property(spark, "position", spark.position * 1.75, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.tween_property(spark, "scale", Vector3(0.2, 0.2, 0.2), 0.36)
		tween.finished.connect(spark.queue_free)


func update_visual() -> void:
	if label != null:
		label.text = node_name + "\n" + str(snapped(weight, 0.01))

	if mesh == null:
		return

	var material := StandardMaterial3D.new()
	material.emission_enabled = true

	if node_type == "input":
		var intensity: float = clamp(abs(weight) / max(abs(max_weight), 0.01), 0.0, 1.0)

		if weight >= 0.0:
			material.albedo_color = Color(0.1, 0.35 + intensity * 0.45, 1.0)
			material.emission = Color(0.0, 0.15 + intensity * 0.45, 0.9)
		else:
			material.albedo_color = Color(1.0, 0.15, 0.15)
			material.emission = Color(0.9, 0.0, 0.0)

	elif node_type == "hidden":
		material.albedo_color = Color(0.55, 0.15, 0.9)
		material.emission = Color(0.35, 0.05, 0.7)

	elif node_type == "output":
		if weight >= 0.7:
			material.albedo_color = Color(0.1, 1.0, 0.3)
			material.emission = Color(0.0, 0.8, 0.2)
		elif weight >= 0.4:
			material.albedo_color = Color(0.9, 0.9, 0.2)
			material.emission = Color(0.6, 0.6, 0.0)
		else:
			material.albedo_color = Color(1.0, 0.15, 0.1)
			material.emission = Color(0.8, 0.0, 0.0)

	material.emission_energy_multiplier = 0.92
	mesh.material_override = material


func _on_input_event(
	camera: Node,
	event: InputEvent,
	event_position: Vector3,
	normal: Vector3,
	shape_idx: int
) -> void:
	if not is_interactive:
		return

	if event is InputEventMouseButton and event.pressed:
		# Con il mouse catturato l'interazione passa dal mirino del player.
		# Con il cursore visibile resta attivo il click diretto sull'Area3D.
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			increase_weight()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			decrease_weight()
