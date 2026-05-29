extends Node3D

signal weight_changed

@export var weight: float = 0.5
@export var secret_bias: float = 0.0
@export var node_name: String = "Node"
@export var is_interactive: bool = true
@export var node_type: String = "input"

@onready var mesh: MeshInstance3D = $MeshInstance3D
@onready var label: Label3D = $Label3D
@onready var area: Area3D = $Area3D

func _ready() -> void:
	update_visual()
	area.input_event.connect(_on_input_event)

func get_effective_value() -> float:
	return weight + secret_bias

func increase_weight() -> void:
	if not is_interactive:
		return

	weight = clamp(weight + 0.1, -1.0, 1.0)
	update_visual()
	emit_signal("weight_changed")

func decrease_weight() -> void:
	if not is_interactive:
		return

	weight = clamp(weight - 0.1, -1.0, 1.0)
	update_visual()
	emit_signal("weight_changed")

func update_visual() -> void:
	label.text = node_name + "\n" + str(snapped(weight, 0.01))

	var material := StandardMaterial3D.new()
	material.emission_enabled = true

	if node_type == "input":
		if weight >= 0:
			material.albedo_color = Color(0.1, 0.4 + weight * 0.5, 1.0)
			material.emission = Color(0.0, 0.2 + weight * 0.4, 0.8)
		else:
			material.albedo_color = Color(0.8, 0.1, 0.1)
			material.emission = Color(0.8, 0.0, 0.0)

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

	material.emission_energy_multiplier = 1.7
	mesh.material_override = material

func _on_input_event(camera, event, event_position, normal, shape_idx) -> void:
	if not is_interactive:
		return

	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			increase_weight()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			decrease_weight()
