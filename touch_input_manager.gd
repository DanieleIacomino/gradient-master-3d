extends Node

@export var neural_network_path: NodePath
@export var camera_path: NodePath
@export var ar_manager_path: NodePath
@export var enable_mouse_selection_fallback: bool = true
@export var ray_length: float = 100.0

var neural_network: Node
var camera: Camera3D
var ar_manager: Node


func _ready() -> void:
	neural_network = get_node_or_null(neural_network_path)
	camera = get_node_or_null(camera_path) as Camera3D
	ar_manager = get_node_or_null(ar_manager_path)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		var selection_position: Vector2 = event.position
		if is_center_aim_mode():
			selection_position = get_viewport().get_visible_rect().size * 0.5

		if select_from_screen_position(selection_position):
			get_viewport().set_input_as_handled()
		return

	if not enable_mouse_selection_fallback:
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			return

		if select_from_screen_position(event.position):
			get_viewport().set_input_as_handled()


func select_from_screen_position(screen_position: Vector2) -> bool:
	var active_camera: Camera3D = get_active_camera()
	if active_camera == null or neural_network == null:
		return false

	if neural_network.has_method("is_game_active") and not bool(neural_network.is_game_active()):
		return false

	var from: Vector3 = active_camera.project_ray_origin(screen_position)
	var direction: Vector3 = active_camera.project_ray_normal(screen_position)
	var to: Vector3 = from + direction * ray_length

	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to)
	query.collide_with_areas = true
	query.collide_with_bodies = true

	var result: Dictionary = active_camera.get_world_3d().direct_space_state.intersect_ray(query)
	if not result.has("collider"):
		return false

	var collider: Object = result["collider"] as Object
	if not (collider is Area3D):
		return false

	var area: Area3D = collider as Area3D
	var candidate: Node = area.get_parent()
	if candidate == null or not candidate.has_method("increase_weight"):
		return false

	if neural_network.has_method("select_interactive_node"):
		return bool(neural_network.select_interactive_node(candidate))

	return false


func get_active_camera() -> Camera3D:
	if ar_manager != null and ar_manager.has_method("get_active_camera"):
		var ar_camera: Camera3D = ar_manager.get_active_camera() as Camera3D
		if ar_camera != null:
			return ar_camera

	return camera


func is_center_aim_mode() -> bool:
	if camera == null:
		return false

	var controller: Node = camera.get_parent()
	return controller != null and "gyro_active" in controller and bool(controller.gyro_active)
