extends Node

signal status_changed(message: String)

@export var neural_network_path: NodePath
@export var player_path: NodePath
@export var standard_camera_path: NodePath
@export var xr_origin_path: NodePath
@export var xr_camera_path: NodePath
@export var ar_network_root_path: NodePath
@export var world_environment_path: NodePath
@export var fallback_distance: float = 1.5
@export var network_scale: float = 0.34
@export var simulated_network_scale: float = 0.46
@export var keep_network_centered: bool = false
@export var sensor_fallback_enabled: bool = true
@export var sensor_rotation_sensitivity: float = 1.15
@export var sensor_pitch_limit_degrees: float = 62.0

var neural_network: Node3D
var player: Node3D
var standard_camera: Camera3D
var xr_origin: XROrigin3D
var xr_camera: XRCamera3D
var ar_network_root: Node3D
var network_active: bool = false
var simulated_mode: bool = true
var plane_detection_available: bool = false
var xr_interface: XRInterface
var world_environment: WorldEnvironment
var previous_vsync_mode: int = DisplayServer.VSYNC_ENABLED
var original_network_transform: Transform3D
var original_network_scale: Vector3 = Vector3.ONE
var has_original_network_transform: bool = false
var original_network_parent: Node
var original_network_index: int = -1
var sensor_yaw: float = 0.0
var sensor_pitch: float = 0.0
var sensor_has_motion: bool = false


func _ready() -> void:
	neural_network = get_node_or_null(neural_network_path) as Node3D
	player = get_node_or_null(player_path) as Node3D
	standard_camera = get_node_or_null(standard_camera_path) as Camera3D
	xr_origin = get_node_or_null(xr_origin_path) as XROrigin3D
	xr_camera = get_node_or_null(xr_camera_path) as XRCamera3D
	ar_network_root = get_node_or_null(ar_network_root_path) as Node3D
	world_environment = get_node_or_null(world_environment_path) as WorldEnvironment

	if standard_camera == null and player != null:
		standard_camera = player.get_node_or_null("Camera3D") as Camera3D

	if xr_origin != null:
		xr_origin.visible = false

	call_deferred("request_android_camera_permission")
	set_process(false)


func activate_network() -> String:
	if neural_network == null:
		return "Rete non disponibile"

	request_android_camera_permission()
	if network_active:
		if not simulated_mode and plane_detection_available and position_network_on_detected_plane():
			status_changed.emit("Rete riposizionata sulla superficie")
			return "Rete riposizionata sulla superficie"
		position_network_in_front_of_active_camera()
		var reposition_message := "Rete riposizionata davanti alla camera"
		status_changed.emit(reposition_message)
		return reposition_message

	if neural_network.has_method("ensure_game_started_for_mobile"):
		neural_network.ensure_game_started_for_mobile()

	store_original_network_transform()
	simulated_mode = not try_initialize_ar()
	enable_camera_background_if_available()
	request_plane_detection_if_available()
	plane_detection_available = detect_plane_support()
	network_active = true
	neural_network.visible = true
	move_network_to_ar_root()
	set_process(true)

	if not simulated_mode and plane_detection_available and position_network_on_detected_plane():
		status_changed.emit("Rete posizionata su superficie rilevata")
		return "Rete posizionata su superficie rilevata"

	position_network_in_front_of_active_camera()
	calibrate_sensor_fallback()

	var message: String = "AR attiva"
	if simulated_mode:
		if sensor_fallback_enabled:
			message = "AR non disponibile: modalita simulata con sensori attiva"
		else:
			message = "AR non disponibile: modalita simulata attiva"
	elif not plane_detection_available:
		message = "AR attiva: nessun piano rilevato, rete davanti alla camera"
	else:
		message = "AR attiva: attendo superficie, fallback davanti alla camera"

	status_changed.emit(message)
	return message


func deactivate_network() -> void:
	network_active = false
	set_process(false)

	if xr_interface != null and xr_interface.is_initialized():
		get_viewport().use_xr = false
		get_viewport().transparent_bg = false
		DisplayServer.window_set_vsync_mode(previous_vsync_mode)

	if xr_origin != null:
		xr_origin.visible = false

	if xr_camera != null:
		xr_camera.current = false
	if standard_camera != null:
		standard_camera.current = true

	restore_original_network_transform()
	status_changed.emit("Rete AR disattivata")


func toggle_network() -> String:
	if network_active:
		deactivate_network()
		return "Rete AR disattivata"

	return activate_network()


func _process(_delta: float) -> void:
	if not network_active:
		return

	if not simulated_mode and plane_detection_available:
		if position_network_on_detected_plane():
			return

	if simulated_mode and keep_network_centered:
		position_network_in_front_of_active_camera()

	if simulated_mode and sensor_fallback_enabled:
		update_sensor_fallback(_delta)


func try_initialize_ar() -> bool:
	if OS.get_name() != "Android":
		if standard_camera != null:
			standard_camera.current = true
		return false

	xr_interface = XRServer.find_interface("OpenXR")
	if xr_interface == null:
		if standard_camera != null:
			standard_camera.current = true
		return false

	if not xr_interface.is_initialized():
		if not xr_interface.initialize():
			if standard_camera != null:
				standard_camera.current = true
			return false

	previous_vsync_mode = DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	get_viewport().use_xr = true
	if xr_origin != null:
		xr_origin.visible = true

	if standard_camera != null:
		standard_camera.current = false
	if xr_camera != null:
		xr_camera.current = true

	return true


func request_android_camera_permission() -> void:
	if OS.get_name() != "Android":
		return

	if has_android_camera_permission():
		return

	if OS.has_method("request_permission"):
		OS.call("request_permission", "android.permission.CAMERA")

	if OS.has_method("request_permissions"):
		OS.call("request_permissions")


func has_android_camera_permission() -> bool:
	if OS.get_name() != "Android":
		return true

	if not OS.has_method("get_granted_permissions"):
		return false

	var raw_permissions: Variant = OS.call("get_granted_permissions")
	if raw_permissions is PackedStringArray:
		var packed_permissions: PackedStringArray = raw_permissions
		return packed_permissions.has("android.permission.CAMERA")

	if raw_permissions is Array:
		var permission_array: Array = raw_permissions
		return permission_array.has("android.permission.CAMERA")

	return false


func enable_camera_background_if_available() -> void:
	if xr_interface == null or simulated_mode:
		return

	var supported_modes := xr_interface.get_supported_environment_blend_modes()
	var selected_mode: int = XRInterface.XR_ENV_BLEND_MODE_OPAQUE

	if XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND in supported_modes:
		selected_mode = XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND
		get_viewport().transparent_bg = true
	elif XRInterface.XR_ENV_BLEND_MODE_ADDITIVE in supported_modes:
		selected_mode = XRInterface.XR_ENV_BLEND_MODE_ADDITIVE
		get_viewport().transparent_bg = false
	else:
		get_viewport().transparent_bg = false

	xr_interface.set_environment_blend_mode(selected_mode)
	configure_environment_for_blend_mode(selected_mode)


func configure_environment_for_blend_mode(blend_mode: int) -> void:
	if world_environment == null or world_environment.environment == null:
		return

	var environment := world_environment.environment
	if blend_mode == XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND:
		environment.background_mode = Environment.BG_COLOR
		environment.background_color = Color(0.0, 0.0, 0.0, 0.0)
	elif blend_mode == XRInterface.XR_ENV_BLEND_MODE_ADDITIVE:
		environment.background_mode = Environment.BG_COLOR
		environment.background_color = Color.BLACK


func request_plane_detection_if_available() -> void:
	if xr_interface == null or simulated_mode:
		return

	if xr_interface.has_method("set_plane_detection_enabled"):
		xr_interface.call("set_plane_detection_enabled", true)
	elif xr_interface.has_method("request_plane_detection"):
		xr_interface.call("request_plane_detection")


func detect_plane_support() -> bool:
	return find_detected_plane() != null


func position_network_on_detected_plane() -> bool:
	var plane_node: Node3D = find_detected_plane()
	if plane_node == null:
		return false

	if neural_network == null:
		return false

	neural_network.global_position = plane_node.global_position
	neural_network.global_rotation = Vector3(0.0, get_active_camera_yaw(), 0.0)
	neural_network.scale = Vector3.ONE * network_scale
	return true


func find_detected_plane() -> Node3D:
	var plane_groups: Array[String] = [
		"ar_plane",
		"ar_planes",
		"xr_plane",
		"xr_planes",
		"detected_plane",
		"detected_planes"
	]

	for group_name in plane_groups:
		var nodes: Array[Node] = get_tree().get_nodes_in_group(group_name)
		for node in nodes:
			var node_3d: Node3D = node as Node3D
			if node_3d != null and is_horizontal_plane_candidate(node_3d):
				return node_3d

	return null


func is_horizontal_plane_candidate(node_3d: Node3D) -> bool:
	var up_dot: float = abs(node_3d.global_transform.basis.y.normalized().dot(Vector3.UP))
	return up_dot >= 0.82


func position_network_in_front_of_active_camera() -> void:
	if neural_network == null:
		return

	var active_camera: Camera3D = get_active_camera()
	var scale_value: float = network_scale
	if simulated_mode:
		scale_value = simulated_network_scale

	if active_camera == null:
		neural_network.position = Vector3.ZERO
		neural_network.scale = Vector3.ONE * scale_value
		return

	var camera_transform: Transform3D = active_camera.global_transform
	var forward: Vector3 = -camera_transform.basis.z.normalized()
	var target_position: Vector3 = camera_transform.origin + forward * fallback_distance
	target_position.y -= 0.15

	neural_network.global_position = target_position
	neural_network.scale = Vector3.ONE * scale_value
	neural_network.global_rotation = Vector3(0.0, get_active_camera_yaw(), 0.0)


func calibrate_sensor_fallback() -> void:
	if not sensor_fallback_enabled or not simulated_mode:
		return

	if player != null:
		sensor_yaw = player.rotation.y
	else:
		sensor_yaw = 0.0

	if standard_camera != null:
		sensor_pitch = standard_camera.rotation.x
	else:
		sensor_pitch = 0.0

	sensor_has_motion = false


func update_sensor_fallback(delta: float) -> void:
	if OS.get_name() != "Android":
		return

	var gyro: Vector3 = Input.get_gyroscope()
	var gyro_strength: float = gyro.length()
	if gyro_strength <= 0.0005:
		return

	sensor_has_motion = true
	sensor_yaw -= gyro.y * delta * sensor_rotation_sensitivity
	sensor_pitch -= gyro.x * delta * sensor_rotation_sensitivity
	sensor_pitch = clampf(
		sensor_pitch,
		deg_to_rad(-sensor_pitch_limit_degrees),
		deg_to_rad(sensor_pitch_limit_degrees)
	)

	if player != null:
		player.rotation.y = sensor_yaw

	if standard_camera != null:
		standard_camera.rotation.x = sensor_pitch


func get_active_camera() -> Camera3D:
	if not simulated_mode and xr_camera != null:
		return xr_camera

	return standard_camera


func get_active_camera_yaw() -> float:
	var active_camera: Camera3D = get_active_camera()
	if active_camera == null:
		return 0.0

	return active_camera.global_rotation.y


func move_network_to_ar_root() -> void:
	if neural_network == null or ar_network_root == null:
		return

	if neural_network.get_parent() == ar_network_root:
		return

	neural_network.reparent(ar_network_root, true)


func store_original_network_transform() -> void:
	if neural_network == null or has_original_network_transform:
		return

	original_network_transform = neural_network.global_transform
	original_network_scale = neural_network.scale
	original_network_parent = neural_network.get_parent()
	if original_network_parent != null:
		original_network_index = neural_network.get_index()
	has_original_network_transform = true


func restore_original_network_transform() -> void:
	if neural_network == null or not has_original_network_transform:
		return

	if original_network_parent != null and neural_network.get_parent() != original_network_parent:
		neural_network.reparent(original_network_parent, true)
		if original_network_index >= 0:
			original_network_parent.move_child(neural_network, original_network_index)

	neural_network.global_transform = original_network_transform
	neural_network.scale = original_network_scale
	has_original_network_transform = false
	original_network_parent = null
	original_network_index = -1
