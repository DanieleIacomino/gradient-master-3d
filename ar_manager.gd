extends Node

signal status_changed(message: String)

@export var neural_network_path: NodePath
@export var player_path: NodePath
@export var fallback_distance: float = 3.2
@export var network_scale: float = 0.58
@export var keep_network_centered: bool = true

var neural_network: Node3D
var player: Node3D
var camera: Camera3D
var network_active: bool = false
var simulated_mode: bool = true
var xr_interface: XRInterface
var original_network_transform: Transform3D
var original_network_scale: Vector3 = Vector3.ONE
var has_original_network_transform: bool = false


func _ready() -> void:
	neural_network = get_node_or_null(neural_network_path) as Node3D
	player = get_node_or_null(player_path) as Node3D

	if player != null:
		camera = player.get_node_or_null("Camera3D") as Camera3D

	set_process(false)


func activate_network() -> String:
	if neural_network == null:
		return "Rete non disponibile"

	if neural_network.has_method("ensure_game_started_for_mobile"):
		neural_network.ensure_game_started_for_mobile()

	store_original_network_transform()
	simulated_mode = not try_initialize_ar()
	network_active = true
	neural_network.visible = true
	set_process(true)
	position_network_in_front_of_camera()

	var message: String = "AR attiva"
	if simulated_mode:
		message = "AR non disponibile: modalita simulata attiva"

	status_changed.emit(message)
	return message


func deactivate_network() -> void:
	network_active = false
	set_process(false)

	if xr_interface != null and xr_interface.is_initialized():
		get_viewport().use_xr = false

	restore_original_network_transform()
	status_changed.emit("Rete AR disattivata")


func toggle_network() -> String:
	if network_active:
		deactivate_network()
		return "Rete AR disattivata"

	return activate_network()


func _process(_delta: float) -> void:
	if network_active and simulated_mode and keep_network_centered:
		position_network_in_front_of_camera()


func try_initialize_ar() -> bool:
	if OS.get_name() != "Android":
		return false

	xr_interface = XRServer.find_interface("OpenXR")
	if xr_interface == null:
		return false

	if not xr_interface.is_initialized():
		if not xr_interface.initialize():
			return false

	get_viewport().use_xr = true
	return true


func position_network_in_front_of_camera() -> void:
	if neural_network == null:
		return

	if camera == null:
		neural_network.position = Vector3.ZERO
		neural_network.scale = Vector3.ONE * network_scale
		return

	var camera_transform: Transform3D = camera.global_transform
	var forward: Vector3 = -camera_transform.basis.z.normalized()
	var target_position: Vector3 = camera_transform.origin + forward * fallback_distance
	target_position.y -= 0.15

	neural_network.global_position = target_position
	neural_network.scale = Vector3.ONE * network_scale

	neural_network.global_rotation = Vector3(0.0, camera.global_rotation.y, 0.0)


func store_original_network_transform() -> void:
	if neural_network == null or has_original_network_transform:
		return

	original_network_transform = neural_network.global_transform
	original_network_scale = neural_network.scale
	has_original_network_transform = true


func restore_original_network_transform() -> void:
	if neural_network == null or not has_original_network_transform:
		return

	neural_network.global_transform = original_network_transform
	neural_network.scale = original_network_scale
	has_original_network_transform = false
