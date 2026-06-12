extends Node3D

@export var mouse_sensitivity: float = 0.003
@export var max_pitch_degrees: float = 70.0
@export var ray_length: float = 100.0
@export var camera_input_enabled: bool = false
@export var neural_network_path: NodePath

@export_category("Mobile Gyroscope")
@export var use_mobile_gyro: bool = false
@export var auto_enable_gyro_on_android: bool = true
@export var gyro_sensitivity: float = 1.0
@export var gyro_smoothing: float = 10.0
@export var invert_gyro_x: bool = false
@export var invert_gyro_y: bool = false
@export var gyro_deadzone: float = 0.01
@export var show_recenter_button: bool = true
@export var show_gyro_debug: bool = false

@onready var camera: Camera3D = $Camera3D
@onready var neural_network: Node = get_node_or_null(neural_network_path)

var pitch: float = 0.0
var yaw: float = 0.0
var target_pitch: float = 0.0
var target_yaw: float = 0.0
var looked_node: Node = null
var ui_input_blocked: bool = true
var gyro_active: bool = false
var last_gyro: Vector3 = Vector3.ZERO
var gyro_receiving_data: bool = false

var mobile_ui_layer: CanvasLayer
var recenter_button: Button
var gyro_debug_label: Label


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	gyro_active = use_mobile_gyro or (auto_enable_gyro_on_android and OS.has_feature("android"))
	setup_mobile_gyro_ui()
	apply_look_rotation()


func _input(event: InputEvent) -> void:
	if ui_input_blocked:
		return

	if event is InputEventMouseMotion and not gyro_active:
		if not camera_input_enabled:
			return

		target_yaw -= event.relative.x * mouse_sensitivity
		target_pitch -= event.relative.y * mouse_sensitivity
		target_pitch = clamp_pitch(target_pitch)
		yaw = target_yaw
		pitch = target_pitch
		apply_look_rotation()

	if event is InputEventMouseButton and event.pressed:
		if not camera_input_enabled or gyro_active:
			return

		interact_with_looked_node(event.button_index)

func _unhandled_input(event: InputEvent) -> void:
	if ui_input_blocked or not gyro_active:
		return

	# Su mobile il dito non seleziona la posizione toccata: il riferimento e
	# sempre il mirino centrale. I controlli UI consumano prima il proprio tap.
	if event is InputEventScreenTouch and event.pressed:
		interact_with_looked_node(MOUSE_BUTTON_LEFT)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if gyro_active and not ui_input_blocked:
		update_gyro_look(delta)

	update_gaze_target()
	update_gyro_debug_ui()


func update_gyro_look(delta: float) -> void:
	last_gyro = Input.get_gyroscope()
	gyro_receiving_data = last_gyro.length() > gyro_deadzone

	if not gyro_receiving_data:
		return

	# Il giroscopio restituisce velocita angolare: integriamo gli assi nel tempo.
	var yaw_axis: float = last_gyro.y
	var pitch_axis: float = last_gyro.x

	if invert_gyro_y:
		yaw_axis *= -1.0
	if invert_gyro_x:
		pitch_axis *= -1.0

	target_yaw += yaw_axis * delta * gyro_sensitivity
	target_pitch += pitch_axis * delta * gyro_sensitivity
	target_pitch = clamp_pitch(target_pitch)

	var smoothing_factor: float = 1.0 - exp(-max(gyro_smoothing, 0.01) * delta)
	yaw = lerp_angle(yaw, target_yaw, smoothing_factor)
	pitch = lerp_angle(pitch, target_pitch, smoothing_factor)
	apply_look_rotation()


func apply_look_rotation() -> void:
	rotation = Vector3(0.0, yaw, 0.0)
	camera.rotation = Vector3(pitch, 0.0, 0.0)


func clamp_pitch(value: float) -> float:
	var max_pitch: float = deg_to_rad(max_pitch_degrees)
	return clamp(value, -max_pitch, max_pitch)


func recenter_view() -> void:
	# Con un giroscopio a velocita, azzerare l'integrazione rende la posa attuale
	# del telefono il nuovo centro per i movimenti successivi.
	yaw = 0.0
	pitch = 0.0
	target_yaw = 0.0
	target_pitch = 0.0
	apply_look_rotation()


func set_ui_mode(enabled: bool) -> void:
	ui_input_blocked = enabled
	if enabled:
		gyro_receiving_data = false

	update_mobile_ui_visibility()


func set_mobile_gyro_enabled(enabled: bool) -> void:
	gyro_active = enabled
	recenter_view()
	update_mobile_ui_visibility()


func get_control_mode() -> String:
	if gyro_active:
		return "Gyroscope"
	return "Mouse"


func interact_with_looked_node(button_index: int) -> void:
	if button_index == MOUSE_BUTTON_LEFT:
		request_looked_node_change(1)
	elif button_index == MOUSE_BUTTON_RIGHT:
		request_looked_node_change(-1)


func request_looked_node_change(direction: int) -> bool:
	if neural_network != null and neural_network.has_method("request_node_change"):
		return bool(neural_network.request_node_change(looked_node, direction))

	if looked_node == null:
		return false
	if direction >= 0:
		return bool(looked_node.increase_weight())
	return bool(looked_node.decrease_weight())


func request_center_aim_change(direction: int) -> bool:
	# Refresh the raycast at button-press time so mobile controls always use
	# the node currently under the center reticle, without a prior screen tap.
	update_gaze_target()
	return request_looked_node_change(direction)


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
		var collider: Object = result["collider"] as Object
		if collider is Area3D:
			var area: Area3D = collider as Area3D
			var parent := area.get_parent()
			if parent.has_method("increase_weight") and parent.get("is_interactive") == true:
				looked_node = parent


func setup_mobile_gyro_ui() -> void:
	mobile_ui_layer = CanvasLayer.new()
	mobile_ui_layer.name = "MobileGyroUI"
	mobile_ui_layer.layer = 50
	add_child(mobile_ui_layer)

	recenter_button = Button.new()
	recenter_button.name = "RecenterButton"
	recenter_button.text = "RECENTER"
	recenter_button.size = Vector2(156, 58)
	recenter_button.add_theme_font_size_override("font_size", 20)
	recenter_button.add_theme_color_override("font_color", Color(0.03, 0.05, 0.08))
	recenter_button.add_theme_color_override("font_hover_color", Color(0.03, 0.05, 0.08))
	recenter_button.add_theme_color_override("font_pressed_color", Color(0.03, 0.05, 0.08))
	var recenter_style := StyleBoxFlat.new()
	recenter_style.bg_color = Color(0.98, 0.99, 1.0, 0.97)
	recenter_style.border_color = Color(0.0, 0.48, 0.62, 0.9)
	recenter_style.set_border_width_all(2)
	recenter_style.corner_radius_top_left = 14
	recenter_style.corner_radius_top_right = 14
	recenter_style.corner_radius_bottom_left = 14
	recenter_style.corner_radius_bottom_right = 14
	recenter_style.shadow_color = Color(0.0, 0.0, 0.0, 0.22)
	recenter_style.shadow_size = 6
	recenter_button.add_theme_stylebox_override("normal", recenter_style)
	recenter_button.add_theme_stylebox_override("hover", recenter_style)
	recenter_button.add_theme_stylebox_override("pressed", recenter_style)
	recenter_button.pressed.connect(recenter_view)
	mobile_ui_layer.add_child(recenter_button)
	recenter_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	recenter_button.position = Vector2(-176, 18)

	gyro_debug_label = Label.new()
	gyro_debug_label.name = "GyroDebugLabel"
	gyro_debug_label.position = Vector2(16, 180)
	gyro_debug_label.size = Vector2(420, 100)
	gyro_debug_label.add_theme_font_size_override("font_size", 16)
	gyro_debug_label.add_theme_color_override("font_color", Color.WHITE)
	mobile_ui_layer.add_child(gyro_debug_label)

	update_mobile_ui_visibility()


func update_mobile_ui_visibility() -> void:
	if recenter_button != null:
		recenter_button.visible = gyro_active and show_recenter_button and not ui_input_blocked
	if gyro_debug_label != null:
		gyro_debug_label.visible = show_gyro_debug


func update_gyro_debug_ui() -> void:
	if gyro_debug_label == null or not show_gyro_debug:
		return

	gyro_debug_label.text = (
		"Mode: " + get_control_mode()
		+ "\nGyro data: " + ("YES" if gyro_receiving_data else "NO")
		+ "\nGyro: " + str(last_gyro)
	)
