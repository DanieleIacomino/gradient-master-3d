extends Node3D

@export var mouse_sensitivity: float = 0.003
@export var max_pitch_degrees: float = 70.0
@export var ray_length: float = 100.0

@onready var camera: Camera3D = $Camera3D

var pitch: float = 0.0
var yaw: float = 0.0
var looked_node: Node = null

func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		yaw -= event.relative.x * mouse_sensitivity
		pitch -= event.relative.y * mouse_sensitivity

		pitch = clamp(
			pitch,
			deg_to_rad(-max_pitch_degrees),
			deg_to_rad(max_pitch_degrees)
		)

		rotation.y = yaw
		camera.rotation.x = pitch

	if event is InputEventMouseButton and event.pressed:
		print("Mouse click detected")

		if looked_node != null:
			print("Clicked node: ", looked_node.node_name)

			if event.button_index == MOUSE_BUTTON_LEFT:
				looked_node.increase_weight()

			elif event.button_index == MOUSE_BUTTON_RIGHT:
				looked_node.decrease_weight()

		else:
			print("No node under crosshair")

	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_ESCAPE:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

		if event.keycode == KEY_ENTER:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

		if looked_node != null:
			if event.keycode == KEY_E:
				looked_node.increase_weight()

			elif event.keycode == KEY_Q:
				looked_node.decrease_weight()

func _process(delta: float) -> void:
	update_gaze_target()

func update_gaze_target() -> void:
	var viewport := get_viewport()
	var screen_center := viewport.get_visible_rect().size * 0.5

	var from := camera.project_ray_origin(screen_center)
	var direction := camera.project_ray_normal(screen_center)
	var to := from + direction * ray_length

	var space_state := get_world_3d().direct_space_state

	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collide_with_areas = true
	query.collide_with_bodies = true

	var result := space_state.intersect_ray(query)

	looked_node = null

	if result.has("collider"):
		var collider = result["collider"]

		if collider is Area3D:
			var parent = collider.get_parent()

			if parent.has_method("increase_weight") and parent.get("is_interactive") == true:
				looked_node = parent
