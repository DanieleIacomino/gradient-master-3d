extends Node3D

const FLOATING_INPUT_EFFECT_SCENE := preload("res://floating_input_effect.tscn")

@export var neural_node_scene: PackedScene
@export var connection_scene: PackedScene
@export var pulse_scene: PackedScene

@export var debug_network := true
@export var solver_search_max_depth: int = 30
@export var gameplay_camera_input_enabled: bool = true
@export var network_intro_enabled: bool = true
@export var network_intro_duration: float = 1.2
@export var network_intro_start_offset: Vector3 = Vector3(0, -3.0, 0)
@export var network_intro_rotation_degrees: float = 18.0
@export var network_float_enabled: bool = true
@export var network_float_amplitude: float = 0.18
@export var network_float_speed: float = 1.55

@export var min_input_value: float = -2.0
@export var max_input_value: float = 2.0

const PRESETS_SAVE_PATH := "user://gradient_master_presets.json"

@onready var ui_root: Control = $"../CanvasLayer/Control"
@onready var target_label: Label = $"../CanvasLayer/Control/TargetLabel"
@onready var output_label: Label = $"../CanvasLayer/Control/OutputLabel"
@onready var moves_label: Label = $"../CanvasLayer/Control/MovesLabel"
@onready var status_label: Label = $"../CanvasLayer/Control/StatusLabel"
@onready var crosshair_label: Label = $"../CanvasLayer/Control/CrosshairLabel"
@onready var player_node: Node = $"../Player"

var level_configs: Array = [
	{
		"name": "LIVELLO 1 - TUTORIAL",
		"input_count": 1,
		"hidden_layers": [],
		"output_count": 1,
		"target_value": 0.60,
		"max_moves": 6,
		"tolerance": 0.06,
		"input_values": [0.0],
		"weights": [
			[[1.0]]
		],
		"biases": [
			[0.10]
		]
	},
	{
		"name": "LIVELLO 2",
		"input_count": 2,
		"hidden_layers": [],
		"output_count": 1,
		"target_value": 0.40,
		"max_moves": 10,
		"tolerance": 0.06,
		"input_values": [0.0, 0.0],
		"weights": [
			[[0.8], [-0.5]]
		],
		"biases": [
			[0.0]
		]
	},
	{
		"name": "LIVELLO 3",
		"input_count": 3,
		"hidden_layers": [2, 2],
		"output_count": 1,
		"target_value": 0.50,
		"max_moves": 14,
		"tolerance": 0.06,
		"input_values": [0.0, 0.0, 0.0],
		"weights": [
			[[0.6, -0.4], [0.3, 0.5], [-0.5, 0.2]],
			[[0.7, -0.3], [-0.2, 0.6]],
			[[0.8], [-0.4]]
		],
		"biases": [
			[0.10, -0.10],
			[0.0, 0.05],
			[0.0]
		]
	}
]

var end_panel: Panel
var end_title: Label
var end_text: Label
var retry_button: Button
var next_button: Button

var top_hud_panel: Panel
var loss_panel: Panel
var loss_fill: ColorRect
var loss_value_label: Label
var instability_panel: Panel
var instability_fill: ColorRect
var instability_value_label: Label

var tutorial_panel: Panel
var modal_overlay: ColorRect
var tutorial_title: Label
var tutorial_text: Label
var level_buttons: Array[Button] = []
var tutorial_difficulty_buttons: Array[Button] = []
var guided_tutorial_panel: Panel
var guided_tutorial_title: Label
var guided_tutorial_text: Label
var guided_tutorial_footer: Label
var guided_tutorial_back_button: Button
var guided_tutorial_next_button: Button
var guided_tutorial_skip_button: Button
var guided_tutorial_close_button: Button
var guided_tutorial_active: bool = false
var guided_tutorial_step: int = 0
var guided_tutorial_marker: MeshInstance3D

var edit_button: Button
var solver_overlay: ColorRect
var edit_panel: Panel
var edit_scroll: ScrollContainer
var edit_fields_container: VBoxContainer
var edit_columns: HBoxContainer
var edit_left_column: VBoxContainer
var edit_middle_column: VBoxContainer
var edit_right_column: VBoxContainer
var edit_active_container: VBoxContainer
var network_mockup_label: Label
var solver_report_label: Label
var solver_next_move_label: Label
var edit_target_field: SpinBox
var edit_tolerance_field: SpinBox
var preset_name_field: LineEdit
var preset_select: OptionButton
var preset_status_label: Label
var edit_input_fields: Array = []
var edit_weight_fields: Array = []
var edit_bias_fields: Array = []
var edit_difficulty_buttons: Array[Button] = []
var edit_value_change_locked: bool = false
var level_presets: Dictionary = {}

var game_started: bool = false
var game_finished: bool = false
var current_level_index: int = 0
var current_level: Dictionary = {}
var original_level_configs: Array = []
var current_difficulty: String = "MEDIO"
var minimum_solver_moves: int = -1
var last_solver_result: Dictionary = {}
var ui_mode: bool = true
var mobile_hud_enabled: bool = false

var ui_dark_bg := Color(0.05, 0.06, 0.10, 0.94)
var ui_panel_bg := Color(0.10, 0.11, 0.18, 0.96)
var ui_text := Color.WHITE
var ui_text_secondary := Color(0.78, 0.82, 0.90)
var ui_accent := Color(0.20, 0.90, 1.00)
var ui_warning := Color(1.00, 0.70, 0.25)

var input_nodes: Array[Node3D] = []
var hidden_layers: Array = []
var output_nodes: Array[Node3D] = []
var output_node: Node3D
var connections: Array = []
var layer_weights: Array = []
var layer_biases: Array = []
var last_layer_values: Array = []
var connection_feedbacks: Array[float] = []

var target_value: float = 0.75
var tolerance: float = 0.05
var max_moves: int = 14
var current_output: float = 0.0
var previous_error: float = 999.0
var initial_level_error: float = 1.0
var global_feedback: float = 0.0
var moves_used: int = 0
var combo: int = 0
var best_error: float = 999.0
var pulse_timer: float = 0.0
var pulse_interval: float = 0.68
var pulse_connection_cursor: int = 0
var pulse_batch_size: int = 3
var network_root: Node3D
var network_base_position: Vector3 = Vector3.ZERO
var network_float_time: float = 0.0
var network_intro_finished: bool = false
var network_intro_tween: Tween
var selected_input_node: Node3D


func _ready() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	setup_input_actions()

	if neural_node_scene == null:
		push_error("Manca Neural Node Scene nell'Inspector")
		return

	if connection_scene == null:
		push_error("Manca Connection Scene nell'Inspector")
		return

	original_level_configs = duplicate_nested_array(level_configs)
	load_presets_from_disk()
	setup_network_root()
	setup_main_hud_ui()
	setup_modal_overlay()
	setup_end_panel_ui()
	setup_edit_ui()
	create_tutorial_menu()
	create_guided_tutorial_ui()
	set_ui_mode(true)
	show_tutorial_menu()


func _process(delta: float) -> void:
	update_modal_overlay_layout()
	update_crosshair_lock()

	if network_float_enabled and network_intro_finished and game_started and not game_finished and network_root != null:
		network_float_time += delta
		network_root.position.y = (
			network_base_position.y
			+ sin(network_float_time * network_float_speed) * network_float_amplitude
		)

	update_guided_tutorial_marker(delta)

	if not game_started:
		return

	pulse_timer += delta

	if pulse_timer >= pulse_interval:
		pulse_timer = 0.0
		spawn_pulses()


func update_crosshair_lock() -> void:
	if crosshair_label == null or ui_mode or not game_started or game_finished:
		return

	if player_node != null and "looked_node" in player_node and player_node.looked_node != null:
		crosshair_label.text = "+\nLOCK"
		crosshair_label.modulate = ui_accent
	else:
		crosshair_label.text = "+\nAIM"
		crosshair_label.modulate = ui_text_secondary


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if guided_tutorial_active and handle_guided_tutorial_key(event.keycode):
			return

		if should_ignore_gameplay_shortcuts():
			return

		if event.is_action_pressed("increase_node") and game_started and not game_finished:
			increase_selected_node()
		elif event.is_action_pressed("decrease_node") and game_started and not game_finished:
			decrease_selected_node()
		elif event.keycode == KEY_R:
			reset_level()
		elif event.keycode == KEY_ESCAPE:
			show_tutorial_menu()
		elif event.keycode == KEY_N and game_finished:
			go_to_next_level()
		elif event.keycode == KEY_F1:
			print_level_solver_report()
		elif event.keycode == KEY_M and game_started and not game_finished:
			if edit_panel != null and edit_panel.visible:
				hide_edit_panel()
			else:
				show_edit_panel()


func should_ignore_gameplay_shortcuts() -> bool:
	var focus_owner: Control = get_viewport().gui_get_focus_owner()

	if focus_owner != null:
		return true

	if tutorial_panel != null and tutorial_panel.visible:
		return true

	if edit_panel != null and edit_panel.visible:
		return true

	if end_panel != null and end_panel.visible:
		return true

	return false


func set_ui_mode(enabled: bool) -> void:
	ui_mode = enabled
	if player_node != null and player_node.has_method("set_ui_mode"):
		player_node.set_ui_mode(enabled)

	if enabled:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	else:
		get_viewport().gui_release_focus()

		if gameplay_camera_input_enabled:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		else:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	if player_node != null and "camera_input_enabled" in player_node:
		player_node.camera_input_enabled = (
			(not enabled)
			and gameplay_camera_input_enabled
		)

	if crosshair_label != null:
		crosshair_label.visible = (
			game_started
			and not enabled
			and not game_finished
		)
		crosshair_label.text = "+\nLOCK"
		crosshair_label.modulate = ui_accent


func set_mobile_hud_enabled(enabled: bool) -> void:
	mobile_hud_enabled = enabled

	if mobile_hud_enabled:
		apply_mobile_modal_styles()
		center_tutorial_panel()
		center_end_panel()

		# The same HUD is used on desktop, but only Android uses touch/gyro input.
		if OS.has_feature("android"):
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		if OS.has_feature("android") and player_node != null and "camera_input_enabled" in player_node:
			player_node.camera_input_enabled = false

	set_main_hud_visible(game_started and not game_finished)
	update_tutorial_instruction_text()


func setup_modal_overlay() -> void:
	modal_overlay = ColorRect.new()
	modal_overlay.name = "ModalOverlay"
	modal_overlay.color = Color(0.0, 0.0, 0.0, 0.48)
	# L'overlay e solo visivo. Il blocco del gameplay e gia gestito da ui_mode;
	# intercettare il mouse qui renderebbe non cliccabili i menu desktop.
	modal_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal_overlay.z_index = 18
	modal_overlay.visible = false
	ui_root.add_child(modal_overlay)
	update_modal_overlay_layout()


func update_modal_overlay_layout() -> void:
	if modal_overlay == null:
		return
	modal_overlay.position = Vector2.ZERO
	modal_overlay.size = get_viewport().get_visible_rect().size


func setup_input_actions() -> void:
	ensure_key_input_action("increase_node", KEY_E)
	ensure_key_input_action("decrease_node", KEY_Q)
	ensure_key_input_action("tutorial_next", KEY_SPACE)
	ensure_key_input_action("open_menu", KEY_ESCAPE)
	if not InputMap.has_action("activate_network"):
		InputMap.add_action("activate_network")


func ensure_key_input_action(action_name: StringName, keycode: Key) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)

	for existing_event in InputMap.action_get_events(action_name):
		if existing_event is InputEventKey and existing_event.keycode == keycode:
			return

	var key_event := InputEventKey.new()
	key_event.keycode = keycode
	InputMap.action_add_event(action_name, key_event)


func is_blocking_mobile_modal_open() -> bool:
	return modal_overlay != null and modal_overlay.visible


func set_modal_overlay_visible(value: bool) -> void:
	if modal_overlay != null:
		modal_overlay.visible = value


func ensure_game_started_for_mobile() -> void:
	if not game_started:
		start_level(0)
	elif game_finished:
		reset_level()


func is_game_active() -> bool:
	return game_started and not game_finished


func select_interactive_node(node: Node) -> bool:
	if node == null or not is_instance_valid(node):
		return false

	if not input_nodes.has(node):
		return false

	if "is_interactive" in node and not bool(node.is_interactive):
		return false

	selected_input_node = node as Node3D

	if status_label != null and not game_finished:
		status_label.text = str(node.node_name) + " SELECTED"

	return true


func clear_selected_input_node() -> void:
	selected_input_node = null


func get_active_input_node() -> Node3D:
	if selected_input_node != null and is_instance_valid(selected_input_node):
		return selected_input_node

	if player_node != null and "looked_node" in player_node:
		var looked_node: Node = player_node.looked_node
		if looked_node != null and is_instance_valid(looked_node) and input_nodes.has(looked_node):
			return looked_node as Node3D

	if input_nodes.size() == 1:
		return input_nodes[0]

	return null


func increase_selected_node() -> bool:
	return request_node_change(get_active_input_node(), 1)


func decrease_selected_node() -> bool:
	return request_node_change(get_active_input_node(), -1)


func change_aimed_node(direction: int) -> bool:
	if player_node == null or not player_node.has_method("request_center_aim_change"):
		return false
	return bool(player_node.request_center_aim_change(direction))


func request_node_change(node: Node3D, direction: int) -> bool:
	if node == null or not is_instance_valid(node) or not input_nodes.has(node):
		set_mobile_status_message("Nessun nodo INPUT mirato")
		play_invalid_input_feedback()
		return false

	selected_input_node = node
	if direction >= 0:
		return bool(node.increase_weight())
	return bool(node.decrease_weight())


func set_mobile_status_message(message: String) -> void:
	if status_label != null and not game_finished:
		status_label.text = message


func get_mobile_hud_snapshot() -> Dictionary:
	var level_name := "MENU"
	if not current_level.is_empty() and current_level.has("name"):
		level_name = str(current_level["name"])

	var selected_name := "nessun input"
	var active_node := get_active_input_node()
	if active_node != null and is_instance_valid(active_node):
		selected_name = str(active_node.node_name)

	return {
		"level": level_name,
		"difficulty": current_difficulty,
		"target": snapped(target_value, 0.01),
		"output": snapped(current_output, 0.01),
		"error": snapped(abs(target_value - current_output), 0.01),
		"moves": moves_used,
		"max_moves": max_moves,
		"status": status_label.text if status_label != null else "",
		"selected": selected_name,
		"game_started": game_started,
		"game_finished": game_finished,
		"debug": debug_network
	}


func get_level_count() -> int:
	return level_configs.size()


func set_debug_enabled(enabled: bool) -> void:
	debug_network = enabled


func toggle_debug_network() -> bool:
	debug_network = not debug_network
	return debug_network


func toggle_edit_panel() -> void:
	if edit_panel != null and edit_panel.visible:
		hide_edit_panel()
	else:
		show_edit_panel()


func style_panel_dark(panel: Panel) -> void:
	panel.modulate = Color.WHITE
	panel.self_modulate = ui_panel_bg


func style_label_primary(label: Label, font_size: int = 22) -> void:
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ui_text)


func style_label_secondary(label: Label, font_size: int = 18) -> void:
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ui_text_secondary)


func style_label_title(label: Label, font_size: int = 36) -> void:
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ui_accent)


func style_button(button: Button, font_size: int = 20) -> void:
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.modulate = Color(0.16, 0.20, 0.30, 0.98)


func make_mobile_surface_style(radius: int = 18, border_width: int = 2) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.98, 0.99, 1.0, 0.98)
	style.border_color = Color(0.0, 0.48, 0.62, 0.9)
	style.set_border_width_all(border_width)
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_left = radius
	style.corner_radius_bottom_right = radius
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.25)
	style.shadow_size = 8
	return style


func apply_mobile_style_recursive(root: Control) -> void:
	for child in root.get_children():
		if child is Panel:
			var child_panel := child as Panel
			child_panel.self_modulate = Color.WHITE
			child_panel.add_theme_stylebox_override("panel", make_mobile_surface_style())
		elif child is Button:
			var child_button := child as Button
			child_button.modulate = Color.WHITE
			child_button.add_theme_color_override("font_color", Color(0.03, 0.05, 0.08))
			child_button.add_theme_color_override("font_hover_color", Color(0.03, 0.05, 0.08))
			child_button.add_theme_color_override("font_pressed_color", Color(0.03, 0.05, 0.08))
			child_button.add_theme_stylebox_override("normal", make_mobile_surface_style(14, 2))
			var pressed_style := make_mobile_surface_style(14, 3)
			pressed_style.bg_color = Color(0.80, 0.95, 0.98, 1.0)
			child_button.add_theme_stylebox_override("pressed", pressed_style)
			child_button.add_theme_stylebox_override("hover", pressed_style)
		elif child is Label:
			var child_label := child as Label
			var is_title: bool = "title" in str(child_label.name).to_lower()
			child_label.add_theme_color_override(
				"font_color",
				Color(0.0, 0.48, 0.62) if is_title else Color(0.03, 0.05, 0.08)
			)

		if child is Control:
			apply_mobile_style_recursive(child as Control)


func apply_mobile_modal_styles() -> void:
	if not mobile_hud_enabled:
		return

	for panel in [tutorial_panel, end_panel, guided_tutorial_panel]:
		if panel == null:
			continue
		panel.self_modulate = Color.WHITE
		panel.add_theme_stylebox_override("panel", make_mobile_surface_style(22, 2))
		apply_mobile_style_recursive(panel)


func style_input_field(control: Control, font_size: int = 18) -> void:
	control.add_theme_font_size_override("font_size", font_size)
	control.modulate = Color.WHITE


func create_network() -> void:
	setup_network_root()
	clear_network()

	var input_count: int = int(current_level["input_count"])
	var hidden_counts: Array = current_level["hidden_layers"]
	var output_count: int = int(current_level["output_count"])
	var all_layers: Array = []

	input_nodes = create_node_layer(input_count, -4.0, "INPUT ", "input", true)
	all_layers.append(input_nodes)

	hidden_layers.clear()
	for layer_index in range(hidden_counts.size()):
		var x_position: float = get_hidden_layer_x(layer_index, hidden_counts.size())
		var layer_nodes: Array[Node3D] = create_node_layer(
			int(hidden_counts[layer_index]),
			x_position,
			"HIDDEN " + str(layer_index + 1) + ".",
			"hidden",
			false
		)
		hidden_layers.append(layer_nodes)
		all_layers.append(layer_nodes)

	output_nodes = create_node_layer(output_count, 4.0, "OUTPUT", "output", false)
	output_node = output_nodes[0]
	all_layers.append(output_nodes)

	create_connections_for_layers(all_layers)
	play_network_intro_animation()


func clear_network() -> void:
	for data in connections:
		var connection: Node = data["connection"]
		if is_instance_valid(connection):
			connection.queue_free()

	for node in input_nodes:
		if is_instance_valid(node):
			node.queue_free()

	for layer in hidden_layers:
		for node in layer:
			if is_instance_valid(node):
				node.queue_free()

	for node in output_nodes:
		if is_instance_valid(node):
			node.queue_free()

	input_nodes.clear()
	hidden_layers.clear()
	output_nodes.clear()
	connections.clear()
	output_node = null
	clear_selected_input_node()

	if network_root != null:
		for child in network_root.get_children():
			if not child.is_queued_for_deletion():
				child.queue_free()
		network_root.position = network_base_position
		network_root.rotation_degrees = Vector3.ZERO
		network_intro_finished = false


func setup_network_root() -> void:
	if network_root != null and is_instance_valid(network_root):
		return

	network_root = get_node_or_null("NetworkRoot") as Node3D

	if network_root == null:
		network_root = Node3D.new()
		network_root.name = "NetworkRoot"
		add_child(network_root)

	network_base_position = network_root.position


func play_network_intro_animation() -> void:
	if network_root == null:
		return

	if network_intro_tween != null and network_intro_tween.is_valid():
		network_intro_tween.kill()

	network_float_time = 0.0
	network_intro_finished = false
	network_root.visible = true
	network_root.position = network_base_position
	network_root.rotation_degrees = Vector3.ZERO

	if not network_intro_enabled:
		network_intro_finished = true
		return

	network_root.position = network_base_position + network_intro_start_offset
	network_root.rotation_degrees = Vector3(0.0, network_intro_rotation_degrees, 0.0)

	network_intro_tween = create_tween()
	network_intro_tween.set_parallel(true)
	network_intro_tween.tween_property(
		network_root,
		"position",
		network_base_position,
		network_intro_duration
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	network_intro_tween.tween_property(
		network_root,
		"rotation_degrees",
		Vector3.ZERO,
		network_intro_duration
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	network_intro_tween.finished.connect(func() -> void:
		network_intro_finished = true
	)


func create_node_layer(
	count: int,
	x_position: float,
	name_prefix: String,
	node_type: String,
	is_interactive: bool
) -> Array[Node3D]:
	var nodes: Array[Node3D] = []
	var spacing: float = 1.7
	var start_y: float = (float(count - 1) * spacing) * 0.5

	for i in range(count):
		var node: Node3D = neural_node_scene.instantiate()
		network_root.add_child(node)

		node.position = Vector3(x_position, start_y - float(i) * spacing, 0.0)
		node.node_name = name_prefix + str(i + 1)
		if node_type == "output":
			node.node_name = "OUTPUT"

		node.is_interactive = is_interactive
		node.node_type = node_type
		node.weight = 0.0
		node.secret_bias = 0.0

		if "weight_step" in node:
			node.weight_step = 0.5
		if "min_weight" in node:
			node.min_weight = min_input_value
		if "max_weight" in node:
			node.max_weight = max_input_value

		if is_interactive:
			node.weight_changed.connect(update_output)

		node.update_visual()
		nodes.append(node)

	return nodes


func get_hidden_layer_x(layer_index: int, total_hidden_layers: int) -> float:
	if total_hidden_layers <= 1:
		return 0.0

	var first_x: float = -1.3
	var last_x: float = 1.3
	var t: float = float(layer_index) / float(total_hidden_layers - 1)
	return lerp(first_x, last_x, t)


func create_connections_for_layers(all_layers: Array) -> void:
	for layer_index in range(all_layers.size() - 1):
		var from_layer: Array = all_layers[layer_index]
		var to_layer: Array = all_layers[layer_index + 1]

		for from_index in range(from_layer.size()):
			for to_index in range(to_layer.size()):
				add_connection(from_layer[from_index], to_layer[to_index], layer_index, from_index, to_index)


func add_connection(
	from_node: Node3D,
	to_node: Node3D,
	layer_index: int,
	from_index: int,
	to_index: int
) -> void:
	var connection: Node3D = connection_scene.instantiate()
	network_root.add_child(connection)
	connection.setup_connection(from_node.position, to_node.position)

	connections.append({
		"from": from_node,
		"to": to_node,
		"connection": connection,
		"layer_index": layer_index,
		"from_index": from_index,
		"to_index": to_index
	})


func setup_new_level() -> void:
	current_level = level_configs[current_level_index]
	target_value = float(current_level["target_value"])
	tolerance = float(current_level["tolerance"])
	layer_weights = duplicate_nested_array(current_level["weights"])
	layer_biases = duplicate_nested_array(current_level["biases"])

	moves_used = 0
	game_finished = false
	global_feedback = 0.0
	previous_error = 999.0
	best_error = 999.0
	combo = 0
	pulse_timer = 0.0
	pulse_connection_cursor = 0

	if end_panel != null:
		end_panel.visible = false

	create_network()
	apply_initial_input_values()
	calculate_output_without_move()
	apply_difficulty_from_solver()
	update_ui()
	print_network_debug("START LEVEL")

	if debug_network:
		print_level_solver_report()


func duplicate_nested_array(value: Variant) -> Array:
	var result: Array = []

	for item in value:
		if item is Array:
			result.append(duplicate_nested_array(item))
		elif item is Dictionary:
			result.append(duplicate_nested_dictionary(item))
		else:
			result.append(item)

	return result


func duplicate_nested_dictionary(value: Dictionary) -> Dictionary:
	var result := {}

	for key in value.keys():
		var item: Variant = value[key]

		if item is Array:
			result[key] = duplicate_nested_array(item)
		elif item is Dictionary:
			result[key] = duplicate_nested_dictionary(item)
		else:
			result[key] = item

	return result


func apply_initial_input_values() -> void:
	var input_values: Array = current_level["input_values"]

	for i in range(input_nodes.size()):
		input_nodes[i].weight = float(input_values[i])
		input_nodes[i].secret_bias = 0.0
		input_nodes[i].update_visual()


func calculate_output_without_move() -> void:
	current_output = calculate_network_output()
	previous_error = abs(target_value - current_output)
	initial_level_error = max(previous_error, tolerance, 0.001)
	best_error = previous_error

	if output_node != null:
		output_node.weight = current_output
		output_node.update_visual()

	update_connections_feedback()
	update_ui()

	status_label.text = current_level["name"] + " - ADJUST THE NETWORK"


func update_output(changed_node: Node3D = null, direction: int = 0) -> void:
	if not game_started:
		return

	if game_finished:
		return

	moves_used += 1
	current_output = calculate_network_output()

	var current_error: float = abs(target_value - current_output)
	var delta_error: float = previous_error - current_error
	play_input_direction_feedback(changed_node, direction)

	if delta_error > 0.0:
		combo += 1
		play_node_move_feedback(changed_node, true)
	else:
		combo = 0
		play_node_move_feedback(changed_node, false)

	best_error = min(best_error, current_error)
	global_feedback = clamp(delta_error * 12.0, -1.0, 1.0)
	previous_error = current_error

	if output_node != null:
		output_node.weight = current_output
		output_node.update_visual()

	update_connections_feedback()
	update_ui()
	print_network_debug("MOVE")

	if guided_tutorial_active and guided_tutorial_step == 2 and changed_node != null:
		if input_nodes.has(changed_node):
			show_guided_tutorial_step(3)
			return

	check_game_state()


func play_node_move_feedback(changed_node: Node3D, is_good_move: bool) -> void:
	if changed_node == null:
		return

	if is_good_move and changed_node.has_method("play_success_feedback"):
		changed_node.play_success_feedback()
	elif not is_good_move and changed_node.has_method("play_error_feedback"):
		changed_node.play_error_feedback()


func play_input_direction_feedback(changed_node: Node3D, direction: int) -> void:
	if changed_node == null or direction == 0:
		return

	var camera := get_feedback_camera()
	if camera == null:
		if changed_node.has_method("play_input_arrival_feedback"):
			changed_node.play_input_arrival_feedback(direction)
		return

	var effect := FLOATING_INPUT_EFFECT_SCENE.instantiate() as Node3D
	get_tree().current_scene.add_child(effect)
	var start_position := camera.global_position - camera.global_transform.basis.z.normalized() * 0.55
	start_position += camera.global_transform.basis.y.normalized() * -0.08
	effect.setup(start_position, changed_node, direction)


func get_feedback_camera() -> Camera3D:
	var ar_manager := get_node_or_null("../ARManager")
	if ar_manager != null and ar_manager.has_method("get_active_camera"):
		var active_camera := ar_manager.get_active_camera() as Camera3D
		if active_camera != null:
			return active_camera

	return player_node.get_node_or_null("Camera3D") as Camera3D if player_node != null else null


func play_invalid_input_feedback() -> void:
	if crosshair_label == null:
		return

	var original_modulate := crosshair_label.modulate
	crosshair_label.modulate = Color(1.0, 0.2, 0.16)
	var tween := create_tween()
	tween.tween_property(crosshair_label, "position:x", crosshair_label.position.x + 8.0, 0.05)
	tween.tween_property(crosshair_label, "position:x", crosshair_label.position.x - 8.0, 0.05)
	tween.tween_property(crosshair_label, "position:x", crosshair_label.position.x, 0.05)
	tween.tween_property(crosshair_label, "modulate", original_modulate, 0.12)


func calculate_network_output() -> float:
	var values: Array[float] = []
	last_layer_values.clear()

	for node in input_nodes:
		values.append(float(node.get_effective_value()))

	last_layer_values.append(values.duplicate())

	for layer_index in range(layer_weights.size()):
		var next_values: Array[float] = []
		var weights: Array = layer_weights[layer_index]
		var biases: Array = layer_biases[layer_index]
		var output_count: int = biases.size()

		for to_index in range(output_count):
			var sum_value: float = float(biases[to_index])

			for from_index in range(values.size()):
				sum_value += float(values[from_index]) * float(weights[from_index][to_index])

			next_values.append(activation(sum_value))

		values = next_values
		last_layer_values.append(values.duplicate())
		update_calculated_layer_visuals(layer_index, values)

	return float(values[0])


func calculate_network_output_for_inputs(input_values: Array[float]) -> float:
	# Versione pura del calcolo rete: non legge o modifica nodi della scena.
	var values: Array[float] = typed_float_array(input_values)

	for layer_index in range(layer_weights.size()):
		var next_values: Array[float] = []
		var weights: Array = layer_weights[layer_index]
		var biases: Array = layer_biases[layer_index]
		var output_count: int = biases.size()

		for to_index in range(output_count):
			var sum_value: float = float(biases[to_index])

			for from_index in range(values.size()):
				sum_value += float(values[from_index]) * float(weights[from_index][to_index])

			next_values.append(activation(sum_value))

		values = next_values

	if values.is_empty():
		return 0.0

	return float(values[0])


func update_calculated_layer_visuals(layer_index: int, values: Array[float]) -> void:
	var visual_layers: Array = hidden_layers.duplicate()
	visual_layers.append(output_nodes)

	if layer_index >= visual_layers.size():
		return

	var nodes: Array = visual_layers[layer_index]

	for i in range(min(nodes.size(), values.size())):
		nodes[i].weight = values[i]
		nodes[i].update_visual()


func activation(value: float) -> float:
	# Activation lineare prevedibile: limita ogni output tra 0 e 1.
	return clamp(value, 0.0, 1.0)


func update_connections_feedback() -> void:
	calculate_individual_connection_feedbacks()

	for i in range(connections.size()):
		var connection: Node3D = connections[i]["connection"]
		var feedback: float = 0.0

		if i < connection_feedbacks.size():
			feedback = connection_feedbacks[i]

		connection.set_feedback(feedback)


func calculate_individual_connection_feedbacks() -> void:
	connection_feedbacks.clear()

	var error_direction: float = sign(target_value - current_output)
	if abs(target_value - current_output) < 0.001:
		error_direction = 0.0

	var raw_values: Array[float] = []

	for data in connections:
		var layer_index: int = int(data["layer_index"])
		var from_index: int = int(data["from_index"])
		var to_index: int = int(data["to_index"])
		var from_value: float = 0.0
		var connection_weight: float = float(layer_weights[layer_index][from_index][to_index])

		if layer_index < last_layer_values.size():
			from_value = float(last_layer_values[layer_index][from_index])

		raw_values.append(error_direction * from_value * connection_weight)

	var max_abs: float = 0.001

	for value in raw_values:
		max_abs = max(max_abs, abs(value))

	for value in raw_values:
		connection_feedbacks.append(clamp(value / max_abs, -1.0, 1.0))


func spawn_pulses() -> void:
	if pulse_scene == null or connections.is_empty():
		return

	var batch_count: int = min(pulse_batch_size, connections.size())
	for offset in range(batch_count):
		var connection_index: int = (pulse_connection_cursor + offset) % connections.size()
		var data: Dictionary = connections[connection_index]
		var pulse: Node3D = pulse_scene.instantiate()
		network_root.add_child(pulse)

		pulse.setup_pulse(
			data["from"].position,
			data["to"].position,
			global_feedback
		)

	pulse_connection_cursor = (pulse_connection_cursor + batch_count) % connections.size()


func update_ui() -> void:
	var error: float = abs(target_value - current_output)
	update_hud_bars(error)

	target_label.text = current_level["name"] + "   DIFFICULTY " + current_difficulty

	output_label.text = (
		"OUTPUT  "
		+ str(snapped(current_output, 0.01))
		+ "   ERROR  "
		+ str(snapped(error, 0.01))
	)

	moves_label.text = (
		"MOVES "
		+ str(moves_used)
		+ "/"
		+ str(max_moves)
		+ "   COMBO x"
		+ str(combo)
	)

	if game_finished:
		return

	if global_feedback > 0.15:
		status_label.text = "GOOD SIGNAL"
	elif global_feedback < -0.15:
		status_label.text = "BAD SIGNAL"
	else:
		status_label.text = "SEARCHING..."


func update_hud_bars(error: float) -> void:
	if loss_fill == null or instability_fill == null:
		return

	var screen_size: Vector2 = get_viewport().get_visible_rect().size

	if top_hud_panel != null:
		top_hud_panel.position = Vector2(screen_size.x * 0.5 - 520.0, 12.0)
	if loss_panel != null:
		loss_panel.position = Vector2(screen_size.x * 0.5 - 520.0, 78.0)
	if instability_panel != null:
		instability_panel.position = Vector2(screen_size.x - 92.0, 92.0)

	var loss_ratio: float = clamp(error / max(initial_level_error, tolerance, 0.001), 0.0, 1.0)
	var loss_color: Color = Color(0.0, 0.95, 0.45).lerp(Color(1.0, 0.1, 0.15), loss_ratio)
	loss_fill.color = loss_color
	loss_fill.size = Vector2(210.0 * loss_ratio, 12.0)

	if loss_value_label != null:
		loss_value_label.text = "LOSS " + str(snapped(error, 0.001))

	var remaining_ratio: float = 1.0
	if max_moves > 0:
		remaining_ratio = clamp(float(max_moves - moves_used) / float(max_moves), 0.0, 1.0)

	instability_fill.size = Vector2(16.0, 105.0 * remaining_ratio)
	instability_fill.position = Vector2(26.0, 145.0 - instability_fill.size.y)

	if instability_value_label != null:
		instability_value_label.text = str(max(0, max_moves - moves_used)) + "/" + str(max_moves)


func check_game_state() -> void:
	var error: float = abs(target_value - current_output)

	if error <= tolerance:
		finish_level(true)
	elif moves_used >= max_moves:
		finish_level(false)


func finish_level(won: bool) -> void:
	game_finished = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	hide_edit_panel()
	if edit_button != null:
		edit_button.visible = false

	var rating: String = get_rating_text()
	var error: float = abs(target_value - current_output)
	var minimum_text: String = get_minimum_solver_text()

	if won:
		status_label.text = "HAI VINTO!"
		end_title.text = "HAI VINTO!"
		if is_last_level():
			end_text.text = (
				"Fine gioco: tutti i livelli completati.\n"
				+ rating
				+ "\nMosse usate: "
				+ str(moves_used)
				+ "\nMinimo teorico: "
				+ minimum_text
				+ "\nDifficolta: "
				+ current_difficulty
				+ "\nMax mosse: "
				+ str(max_moves)
			)
			next_button.text = "MENU"
		else:
			end_text.text = (
				"Sistema sincronizzato.\n"
				+ rating
				+ "\nMosse usate: "
				+ str(moves_used)
				+ "\nMinimo teorico: "
				+ minimum_text
				+ "\nDifficolta: "
				+ current_difficulty
				+ "\nMax mosse: "
				+ str(max_moves)
			)
			next_button.text = "PROSSIMO"

		next_button.visible = true
		global_feedback = 1.0
	else:
		status_label.text = "HAI PERSO"
		end_title.text = "HAI PERSO"
		end_text.text = (
			"Riprova lo stesso livello.\n"
			+ rating
			+ "\nMosse usate: "
			+ str(moves_used)
			+ "/"
			+ str(max_moves)
			+ "\nMinimo teorico: "
			+ minimum_text
			+ "\nDifficolta: "
			+ current_difficulty
			+ "\nErrore finale: "
			+ str(snapped(error, 0.01))
		)
		next_button.visible = false
		global_feedback = -1.0

	retry_button.text = "RIPROVA"
	retry_button.visible = true
	update_connections_feedback()
	show_end_panel()
	print_network_debug("END LEVEL")


func get_rating_text() -> String:
	var stars: int = get_star_rating()
	if minimum_solver_moves < 0:
		return "Rating: " + str(stars) + "/3 stelle (minimo non disponibile)"

	return "Rating: " + str(stars) + "/3 stelle"


func get_star_rating() -> int:
	var current_error: float = abs(target_value - current_output)

	if current_error > tolerance:
		return 0

	var minimum_moves: int = minimum_solver_moves

	if minimum_moves < 0:
		if moves_used <= max(1, int(max_moves * 0.45)):
			return 3
		if moves_used <= max(2, int(max_moves * 0.75)):
			return 2
		return 1

	if moves_used <= minimum_moves:
		return 3

	if moves_used <= minimum_moves + 2:
		return 2

	return 1


func get_minimum_solver_moves() -> int:
	if minimum_solver_moves >= 0:
		return minimum_solver_moves

	var solution: Dictionary = find_best_solution_for_current_level()

	if bool(solution["found"]):
		minimum_solver_moves = int(solution["moves"])
		last_solver_result = solution
		return minimum_solver_moves

	return -1


func get_minimum_solver_text() -> String:
	if minimum_solver_moves < 0:
		return "non disponibile"

	return str(minimum_solver_moves)


func is_last_level() -> bool:
	return current_level_index >= level_configs.size() - 1


func setup_main_hud_ui() -> void:
	top_hud_panel = Panel.new()
	top_hud_panel.name = "TopHudPanel"
	top_hud_panel.size = Vector2(1040, 58)
	top_hud_panel.z_index = 8
	style_panel_dark(top_hud_panel)
	ui_root.add_child(top_hud_panel)

	target_label.reparent(top_hud_panel)
	output_label.reparent(top_hud_panel)
	moves_label.reparent(top_hud_panel)
	status_label.reparent(top_hud_panel)

	target_label.position = Vector2(18, 8)
	target_label.size = Vector2(330, 22)
	output_label.position = Vector2(18, 31)
	output_label.size = Vector2(330, 22)
	moves_label.position = Vector2(370, 8)
	moves_label.size = Vector2(300, 44)
	status_label.position = Vector2(700, 8)
	status_label.size = Vector2(320, 44)

	for label in [target_label, output_label, moves_label, status_label]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		style_label_primary(label, 15)

	loss_panel = Panel.new()
	loss_panel.name = "LossPanel"
	loss_panel.size = Vector2(315, 42)
	loss_panel.z_index = 8
	style_panel_dark(loss_panel)
	ui_root.add_child(loss_panel)

	loss_value_label = Label.new()
	loss_value_label.position = Vector2(14, 10)
	loss_value_label.size = Vector2(82, 22)
	loss_value_label.text = "LOSS"
	style_label_primary(loss_value_label, 14)
	loss_panel.add_child(loss_value_label)

	var loss_track := ColorRect.new()
	loss_track.position = Vector2(92, 16)
	loss_track.size = Vector2(210, 12)
	loss_track.color = Color(0.22, 0.28, 0.48, 1.0)
	loss_panel.add_child(loss_track)

	loss_fill = ColorRect.new()
	loss_fill.position = Vector2(92, 16)
	loss_fill.size = Vector2(1, 12)
	loss_fill.color = Color(0.0, 0.95, 0.45, 1.0)
	loss_panel.add_child(loss_fill)

	instability_panel = Panel.new()
	instability_panel.name = "InstabilityPanel"
	instability_panel.size = Vector2(68, 170)
	instability_panel.z_index = 8
	style_panel_dark(instability_panel)
	ui_root.add_child(instability_panel)

	var instability_title := Label.new()
	instability_title.text = "INSTAB."
	instability_title.position = Vector2(4, 10)
	instability_title.size = Vector2(60, 20)
	instability_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	style_label_primary(instability_title, 10)
	instability_panel.add_child(instability_title)

	var instability_track := ColorRect.new()
	instability_track.position = Vector2(26, 40)
	instability_track.size = Vector2(16, 105)
	instability_track.color = Color(0.22, 0.28, 0.48, 1.0)
	instability_panel.add_child(instability_track)

	instability_fill = ColorRect.new()
	instability_fill.position = Vector2(26, 40)
	instability_fill.size = Vector2(16, 105)
	instability_fill.color = Color(1.0, 0.82, 0.24, 1.0)
	instability_panel.add_child(instability_fill)

	instability_value_label = Label.new()
	instability_value_label.position = Vector2(4, 145)
	instability_value_label.size = Vector2(60, 22)
	instability_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	style_label_primary(instability_value_label, 12)
	instability_panel.add_child(instability_value_label)


func setup_end_panel_ui() -> void:
	end_panel = get_node_or_null("../CanvasLayer/Control/EndPanel") as Panel

	if end_panel == null:
		end_panel = Panel.new()
		end_panel.name = "EndPanel"
		ui_root.add_child(end_panel)

	end_panel.z_index = 20
	end_panel.visible = false
	end_panel.size = Vector2(700, 500)
	style_panel_dark(end_panel)

	end_title = get_or_create_label(end_panel, "EndTitle")
	end_text = get_or_create_label(end_panel, "EndText")
	retry_button = get_or_create_button(end_panel, "RetryButton")
	next_button = get_or_create_button(end_panel, "NextButton")
	var quit_button := get_or_create_button(end_panel, "QuitButton")

	end_title.position = Vector2(0, 35)
	end_title.size = Vector2(700, 75)
	end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	style_label_title(end_title, 56)

	end_text.position = Vector2(55, 120)
	end_text.size = Vector2(590, 240)
	end_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	style_label_primary(end_text, 25)

	retry_button.position = Vector2(55, 400)
	retry_button.size = Vector2(180, 64)
	style_button(retry_button, 23)
	retry_button.pressed.connect(reset_level)

	next_button.position = Vector2(260, 400)
	next_button.size = Vector2(180, 64)
	style_button(next_button, 23)
	next_button.pressed.connect(go_to_next_level)

	quit_button.text = "ESCI"
	quit_button.position = Vector2(465, 400)
	quit_button.size = Vector2(180, 64)
	style_button(quit_button, 23)
	quit_button.pressed.connect(quit_game)

	center_end_panel()


func get_or_create_label(parent: Control, node_name: String) -> Label:
	var label: Label = parent.get_node_or_null(node_name) as Label

	if label == null:
		label = Label.new()
		label.name = node_name
		parent.add_child(label)

	return label


func get_or_create_button(parent: Control, node_name: String) -> Button:
	var button: Button = parent.get_node_or_null(node_name) as Button

	if button == null:
		button = Button.new()
		button.name = node_name
		parent.add_child(button)

	return button


func center_end_panel() -> void:
	if end_panel == null:
		return

	var screen_size: Vector2 = get_viewport().get_visible_rect().size
	var max_size := screen_size - Vector2(40.0, 40.0)
	var scale_factor: float = min(
		1.0,
		min(max_size.x / max(end_panel.size.x, 1.0), max_size.y / max(end_panel.size.y, 1.0))
	)
	end_panel.scale = Vector2.ONE * scale_factor
	end_panel.pivot_offset = end_panel.size * 0.5
	end_panel.position = screen_size * 0.5 - end_panel.size * 0.5


func show_end_panel() -> void:
	set_ui_mode(true)
	set_modal_overlay_visible(true)
	center_end_panel()
	end_panel.visible = true
	var final_scale := end_panel.scale
	end_panel.scale = final_scale * 0.82
	end_panel.modulate = Color.WHITE
	var panel_color := Color.WHITE if mobile_hud_enabled else ui_panel_bg
	end_panel.self_modulate = Color(panel_color.r, panel_color.g, panel_color.b, 0.0)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(end_panel, "scale", final_scale, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(end_panel, "self_modulate:a", panel_color.a, 0.25)


func setup_edit_ui() -> void:
	edit_button = Button.new()
	edit_button.name = "EditButton"
	edit_button.text = "MODIFICA"
	edit_button.position = Vector2(1060, 20)
	edit_button.size = Vector2(180, 52)
	edit_button.z_index = 15
	edit_button.visible = false
	style_button(edit_button, 20)
	edit_button.pressed.connect(show_edit_panel)
	ui_root.add_child(edit_button)

	solver_overlay = ColorRect.new()
	solver_overlay.name = "SolverOverlay"
	solver_overlay.color = Color(0.0, 0.0, 0.0, 0.55)
	solver_overlay.z_index = 29
	solver_overlay.visible = false
	solver_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_root.add_child(solver_overlay)

	edit_panel = Panel.new()
	edit_panel.name = "EditSolverPanel"
	edit_panel.z_index = 30
	edit_panel.visible = false
	style_panel_dark(edit_panel)
	ui_root.add_child(edit_panel)

	var title := Label.new()
	title.name = "EditTitle"
	title.text = "MODIFICA PESI E BIAS"
	title.position = Vector2(0, 16)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	style_label_title(title, 30)
	edit_panel.add_child(title)

	edit_scroll = ScrollContainer.new()
	edit_panel.add_child(edit_scroll)

	edit_columns = HBoxContainer.new()
	edit_columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit_columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	edit_scroll.add_child(edit_columns)

	edit_left_column = VBoxContainer.new()
	edit_middle_column = VBoxContainer.new()
	edit_right_column = VBoxContainer.new()

	for column in [edit_left_column, edit_middle_column, edit_right_column]:
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.size_flags_vertical = Control.SIZE_EXPAND_FILL
		edit_columns.add_child(column)

	edit_fields_container = edit_left_column

	var apply_button := Button.new()
	apply_button.name = "ApplyButton"
	apply_button.text = "APPLICA"
	style_button(apply_button, 20)
	apply_button.pressed.connect(apply_edit_values)
	edit_panel.add_child(apply_button)

	var reset_button := Button.new()
	reset_button.name = "ResetButton"
	reset_button.text = "RESET CONFIG LIVELLO"
	style_button(reset_button, 20)
	reset_button.pressed.connect(reset_current_level_config_to_original)
	edit_panel.add_child(reset_button)

	var close_button := Button.new()
	close_button.name = "CloseButton"
	close_button.text = "CHIUDI"
	style_button(close_button, 20)
	close_button.pressed.connect(hide_edit_panel)
	edit_panel.add_child(close_button)

	var menu_button := Button.new()
	menu_button.name = "MenuButton"
	menu_button.text = "MENU"
	style_button(menu_button, 20)
	menu_button.pressed.connect(show_tutorial_menu)
	edit_panel.add_child(menu_button)

	var quit_button := Button.new()
	quit_button.name = "QuitButton"
	quit_button.text = "ESCI GIOCO"
	style_button(quit_button, 20)
	quit_button.pressed.connect(quit_game)
	edit_panel.add_child(quit_button)

	center_edit_panel()


func setup_fullscreen_solver_ui() -> void:
	if edit_panel == null:
		setup_edit_ui()


func center_edit_panel() -> void:
	if edit_panel == null:
		return

	var screen_size: Vector2 = get_viewport().get_visible_rect().size
	if solver_overlay != null:
		solver_overlay.position = Vector2.ZERO
		solver_overlay.size = screen_size

	edit_panel.size = Vector2(screen_size.x * 0.92, screen_size.y * 0.88)
	edit_panel.position = screen_size * 0.5 - edit_panel.size * 0.5

	var title: Label = edit_panel.get_node_or_null("EditTitle") as Label
	if title != null:
		title.size = Vector2(edit_panel.size.x, 48)

	edit_scroll.position = Vector2(24, 78)
	edit_scroll.size = Vector2(edit_panel.size.x - 48, edit_panel.size.y - 150)
	edit_columns.custom_minimum_size = Vector2(edit_scroll.size.x - 20, edit_scroll.size.y)

	var apply_button: Button = edit_panel.get_node_or_null("ApplyButton") as Button
	var reset_button: Button = edit_panel.get_node_or_null("ResetButton") as Button
	var close_button: Button = edit_panel.get_node_or_null("CloseButton") as Button
	var menu_button: Button = edit_panel.get_node_or_null("MenuButton") as Button
	var quit_button: Button = edit_panel.get_node_or_null("QuitButton") as Button
	var bottom_y: float = edit_panel.size.y - 60

	if apply_button != null:
		apply_button.position = Vector2(24, bottom_y)
		apply_button.size = Vector2(170, 46)
	if reset_button != null:
		reset_button.position = Vector2(220, bottom_y)
		reset_button.size = Vector2(260, 46)
	if close_button != null:
		close_button.position = Vector2(edit_panel.size.x - 554, bottom_y)
		close_button.size = Vector2(150, 46)
	if menu_button != null:
		menu_button.position = Vector2(edit_panel.size.x - 382, bottom_y)
		menu_button.size = Vector2(150, 46)
	if quit_button != null:
		quit_button.position = Vector2(edit_panel.size.x - 194, bottom_y)
		quit_button.size = Vector2(170, 46)


func show_edit_panel() -> void:
	if not game_started:
		return

	set_ui_mode(true)
	if solver_overlay != null:
		solver_overlay.visible = true
	rebuild_edit_fields()
	update_solver_panel()
	center_edit_panel()
	edit_panel.visible = true


func hide_edit_panel() -> void:
	if solver_overlay != null:
		solver_overlay.visible = false

	if edit_panel != null:
		edit_panel.visible = false

	if game_started and not game_finished:
		set_ui_mode(false)


func rebuild_edit_fields() -> void:
	if edit_columns == null or current_level.is_empty():
		return

	for column in [edit_left_column, edit_middle_column, edit_right_column]:
		for child in column.get_children():
			child.queue_free()

	edit_input_fields.clear()
	edit_weight_fields.clear()
	edit_bias_fields.clear()
	edit_difficulty_buttons.clear()
	preset_name_field = null
	preset_select = null
	preset_status_label = null
	network_mockup_label = null
	solver_report_label = null
	solver_next_move_label = null

	edit_active_container = edit_left_column
	add_edit_label("Livello: " + str(current_level["name"]))
	add_edit_label("Difficolta: " + current_difficulty)
	add_edit_label("Max moves: " + str(max_moves))
	add_edit_label("Minimo solver: " + get_minimum_solver_text())

	add_edit_label("DIFFICOLTA")
	var difficulty_row := HBoxContainer.new()
	edit_fields_container.add_child(difficulty_row)
	for difficulty in ["FACILE", "MEDIO", "DIFFICILE"]:
		var button := Button.new()
		button.text = str(difficulty)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.disabled = str(difficulty) == current_difficulty
		style_button(button, 18)
		button.pressed.connect(set_difficulty.bind(str(difficulty)))
		difficulty_row.add_child(button)
		edit_difficulty_buttons.append(button)

	add_edit_label("PARAMETRI")
	edit_target_field = add_spin_field("Target", target_value, 0.0, 1.0, 0.01)
	edit_tolerance_field = add_spin_field("Tolerance", tolerance, 0.0, 1.0, 0.01)

	add_preset_controls()

	add_edit_label("INPUT INIZIALI")
	var input_values: Array = current_level["input_values"]
	for i in range(input_values.size()):
		var input_field := add_spin_field("Input x" + str(i + 1), float(input_values[i]), min_input_value, max_input_value, 0.5)
		edit_input_fields.append(input_field)

	edit_active_container = edit_middle_column
	add_edit_label("MOCK-UP RETE")
	network_mockup_label = Label.new()
	network_mockup_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	network_mockup_label.custom_minimum_size = Vector2(360, 120)
	style_label_primary(network_mockup_label, 17)
	edit_active_container.add_child(network_mockup_label)

	add_edit_label("SLIDER PESI")
	for layer_index in range(layer_weights.size()):
		var weights: Array = layer_weights[layer_index]
		for from_index in range(weights.size()):
			var row: Array = weights[from_index]
			for to_index in range(row.size()):
				var label_text := get_weight_label(layer_index, from_index, to_index)
				var field := add_slider_field(label_text, float(row[to_index]), -2.0, 2.0, 0.05)
				edit_weight_fields.append({
					"field": field,
					"layer": layer_index,
					"from": from_index,
					"to": to_index
				})

	add_edit_label("SLIDER BIAS")
	for layer_index in range(layer_biases.size()):
		var biases: Array = layer_biases[layer_index]
		for node_index in range(biases.size()):
			var field := add_slider_field(
				get_bias_label(layer_index, node_index),
				float(biases[node_index]),
				-2.0,
				2.0,
				0.05
			)
			edit_bias_fields.append({
				"field": field,
				"layer": layer_index,
				"node": node_index
			})

	edit_active_container = edit_right_column
	add_edit_label("COSA FARE ORA")
	solver_next_move_label = Label.new()
	solver_next_move_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	solver_next_move_label.custom_minimum_size = Vector2(360, 72)
	style_label_title(solver_next_move_label, 24)
	edit_active_container.add_child(solver_next_move_label)

	add_edit_label("SOLVER")
	solver_report_label = Label.new()
	solver_report_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	solver_report_label.custom_minimum_size = Vector2(360, 420)
	style_label_primary(solver_report_label, 18)
	edit_active_container.add_child(solver_report_label)


func rebuild_fullscreen_solver_layout() -> void:
	rebuild_edit_fields()


func update_fullscreen_solver_values() -> void:
	read_edit_values_into_current_level()
	apply_difficulty_from_solver()
	update_ui()
	update_solver_panel()


func add_edit_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	style_label_primary(label, 18)
	label.custom_minimum_size = Vector2(330, 30)
	get_edit_container().add_child(label)
	return label


func add_spin_field(label_text: String, value: float, min_value: float, max_value: float, step: float) -> SpinBox:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(330, 38)
	get_edit_container().add_child(row)

	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(210, 32)
	style_label_secondary(label, 16)
	row.add_child(label)

	var spin := SpinBox.new()
	spin.min_value = min_value
	spin.max_value = max_value
	spin.step = step
	spin.value = value
	spin.custom_minimum_size = Vector2(120, 32)
	spin.allow_greater = true
	spin.allow_lesser = true
	style_input_field(spin, 16)
	spin.value_changed.connect(_on_edit_field_value_changed)
	row.add_child(spin)

	return spin


func add_preset_controls() -> void:
	add_edit_label("PRESET")

	preset_name_field = LineEdit.new()
	preset_name_field.placeholder_text = "Nome preset, es. preset 1"
	preset_name_field.custom_minimum_size = Vector2(330, 34)
	style_input_field(preset_name_field, 16)
	get_edit_container().add_child(preset_name_field)

	var save_button := Button.new()
	save_button.text = "SALVA PRESET"
	save_button.custom_minimum_size = Vector2(330, 38)
	style_button(save_button, 18)
	save_button.pressed.connect(save_current_preset)
	get_edit_container().add_child(save_button)

	preset_select = OptionButton.new()
	preset_select.custom_minimum_size = Vector2(330, 38)
	style_button(preset_select, 17)
	get_edit_container().add_child(preset_select)

	var load_button := Button.new()
	load_button.text = "USA PRESET"
	load_button.custom_minimum_size = Vector2(330, 38)
	style_button(load_button, 18)
	load_button.pressed.connect(load_selected_preset)
	get_edit_container().add_child(load_button)

	preset_status_label = Label.new()
	preset_status_label.custom_minimum_size = Vector2(330, 42)
	preset_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	style_label_secondary(preset_status_label, 15)
	get_edit_container().add_child(preset_status_label)

	refresh_preset_selector()


func add_slider_field(label_text: String, value: float, min_value: float, max_value: float, step: float) -> HSlider:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(360, 58)
	get_edit_container().add_child(box)

	var label := Label.new()
	label.text = label_text + " = " + str(snapped(value, 0.01))
	label.custom_minimum_size = Vector2(340, 24)
	style_label_secondary(label, 15)
	box.add_child(label)

	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.value = value
	slider.custom_minimum_size = Vector2(340, 28)
	box.add_child(slider)

	slider.value_changed.connect(func(new_value: float) -> void:
		label.text = label_text + " = " + str(snapped(new_value, 0.01))
		_on_edit_field_value_changed(new_value)
	)

	return slider


func get_edit_container() -> VBoxContainer:
	if edit_active_container != null:
		return edit_active_container

	return edit_fields_container


func get_weight_label(layer_index: int, from_index: int, to_index: int) -> String:
	var from_name := "x" + str(from_index + 1)
	var to_name := "output"

	if layer_index > 0:
		from_name = "h" + str(layer_index) + "." + str(from_index + 1)
	if layer_index < layer_weights.size() - 1:
		to_name = "h" + str(layer_index + 1) + "." + str(to_index + 1)

	return "Layer " + str(layer_index + 1) + " weight " + from_name + " -> " + to_name


func get_bias_label(layer_index: int, node_index: int) -> String:
	if layer_index == layer_biases.size() - 1:
		return "Bias output"

	return "Bias layer " + str(layer_index + 1) + " node " + str(node_index + 1)


func create_tutorial_menu() -> void:
	if ui_root == null:
		return

	tutorial_panel = Panel.new()
	tutorial_panel.name = "TutorialPanel"
	ui_root.add_child(tutorial_panel)

	tutorial_panel.z_index = 40
	tutorial_panel.size = Vector2(1000, 650)
	style_panel_dark(tutorial_panel)

	tutorial_title = Label.new()
	tutorial_panel.add_child(tutorial_title)
	tutorial_title.text = "GRADIENT MASTER"
	tutorial_title.position = Vector2(0, 25)
	tutorial_title.size = Vector2(1000, 70)
	tutorial_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tutorial_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	style_label_title(tutorial_title, 48)

	tutorial_text = Label.new()
	tutorial_panel.add_child(tutorial_text)
	tutorial_text.position = Vector2(80, 100)
	tutorial_text.size = Vector2(840, 265)
	tutorial_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tutorial_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	style_label_primary(tutorial_text, 21)

	tutorial_text.text = (
		"Il gioco ti mette dentro una piccola rete neurale nello spazio.\n"
		+ "Il tutorial guidato ti accompagna nei primi passi: leggere target\n"
		+ "e output, orientarti nella struttura e modificare un input.\n\n"
		+ "Dopo il tutorial puoi affrontare i livelli liberamente.\n\n"
		+ "CONTROLLI BASE:\n"
		+ "Click sinistro / E = aumenta il nodo guardato\n"
		+ "Click destro / Q = diminuisce il nodo guardato\n"
		+ "R = riprova   M = editor/solver   ESC = menu"
	)

	create_tutorial_difficulty_buttons()
	create_level_buttons()
	create_tutorial_exit_button()
	center_tutorial_panel()


func create_tutorial_difficulty_buttons() -> void:
	add_tutorial_label("DIFFICOLTA", Vector2(120, 520), Vector2(760, 32), 22)

	var labels: Array[String] = ["FACILE", "MEDIO", "DIFFICILE"]
	var positions: Array[Vector2] = [Vector2(110, 555), Vector2(390, 555), Vector2(670, 555)]

	for i in range(labels.size()):
		var button := create_level_button(labels[i], positions[i])
		tutorial_panel.add_child(button)
		tutorial_difficulty_buttons.append(button)
		button.pressed.connect(set_difficulty.bind(labels[i]))

	update_tutorial_difficulty_buttons()


func create_guided_tutorial_ui() -> void:
	if ui_root == null:
		return

	guided_tutorial_panel = Panel.new()
	guided_tutorial_panel.name = "GuidedTutorialPanel"
	guided_tutorial_panel.size = Vector2(700, 300)
	guided_tutorial_panel.position = Vector2(24, 230)
	guided_tutorial_panel.z_index = 14
	guided_tutorial_panel.visible = false
	style_panel_dark(guided_tutorial_panel)
	ui_root.add_child(guided_tutorial_panel)

	guided_tutorial_title = Label.new()
	guided_tutorial_title.position = Vector2(24, 18)
	guided_tutorial_title.size = Vector2(652, 38)
	guided_tutorial_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	guided_tutorial_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	style_label_title(guided_tutorial_title, 25)
	guided_tutorial_panel.add_child(guided_tutorial_title)

	guided_tutorial_text = Label.new()
	guided_tutorial_text.position = Vector2(24, 62)
	guided_tutorial_text.size = Vector2(652, 118)
	guided_tutorial_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guided_tutorial_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	guided_tutorial_text.mouse_filter = Control.MOUSE_FILTER_STOP
	style_label_primary(guided_tutorial_text, 18)
	guided_tutorial_panel.add_child(guided_tutorial_text)
	guided_tutorial_text.gui_input.connect(_on_guided_tutorial_text_input)

	guided_tutorial_footer = Label.new()
	guided_tutorial_footer.position = Vector2(24, 182)
	guided_tutorial_footer.size = Vector2(652, 26)
	guided_tutorial_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	guided_tutorial_footer.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	style_label_secondary(guided_tutorial_footer, 15)
	guided_tutorial_panel.add_child(guided_tutorial_footer)

	guided_tutorial_back_button = create_guided_tutorial_button("INDIETRO", Vector2(24, 224))
	guided_tutorial_back_button.pressed.connect(previous_guided_tutorial_step)
	guided_tutorial_panel.add_child(guided_tutorial_back_button)

	guided_tutorial_next_button = create_guided_tutorial_button("AVANTI", Vector2(190, 224))
	guided_tutorial_next_button.pressed.connect(advance_guided_tutorial)
	guided_tutorial_panel.add_child(guided_tutorial_next_button)

	guided_tutorial_skip_button = create_guided_tutorial_button("SALTA", Vector2(356, 224))
	guided_tutorial_skip_button.pressed.connect(skip_guided_tutorial)
	guided_tutorial_panel.add_child(guided_tutorial_skip_button)

	guided_tutorial_close_button = create_guided_tutorial_button("CHIUDI", Vector2(522, 224))
	guided_tutorial_close_button.pressed.connect(end_guided_tutorial)
	guided_tutorial_panel.add_child(guided_tutorial_close_button)


func create_guided_tutorial_button(text: String, position_value: Vector2) -> Button:
	var button := Button.new()
	button.text = text
	button.position = position_value
	button.size = Vector2(154, 54)
	style_button(button, 18)
	return button


func _on_guided_tutorial_text_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		advance_guided_tutorial()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		advance_guided_tutorial()
		get_viewport().set_input_as_handled()


func start_guided_tutorial() -> void:
	guided_tutorial_active = true
	guided_tutorial_step = 0
	start_level(0)
	show_guided_tutorial_step(0)


func handle_guided_tutorial_key(keycode: int) -> bool:
	if keycode == KEY_SPACE or keycode == KEY_ENTER:
		if guided_tutorial_step == 2:
			return true

		advance_guided_tutorial()
		return true

	return false


func advance_guided_tutorial() -> void:
	if not guided_tutorial_active:
		return

	if guided_tutorial_step >= 3:
		end_guided_tutorial()
		check_game_state()
		return

	show_guided_tutorial_step(guided_tutorial_step + 1)


func previous_guided_tutorial_step() -> void:
	if not guided_tutorial_active:
		return

	show_guided_tutorial_step(maxi(0, guided_tutorial_step - 1))


func skip_guided_tutorial() -> void:
	end_guided_tutorial()
	check_game_state()


func show_guided_tutorial_step(step: int) -> void:
	guided_tutorial_active = true
	guided_tutorial_step = step

	if guided_tutorial_panel == null:
		return

	guided_tutorial_panel.visible = true
	center_guided_tutorial_panel()
	remove_guided_tutorial_marker()
	guided_tutorial_back_button.disabled = step <= 0
	guided_tutorial_next_button.text = "CHIUDI" if step >= 3 else "AVANTI"
	var continue_text := "tocca AVANTI o il testo" if mobile_hud_enabled else "SPAZIO o AVANTI = continua"

	if step == 0:
		guided_tutorial_title.text = "1/4 ORIENTATI NELLO SPAZIO"
		guided_tutorial_text.text = (
			"La rete e organizzata in layer: input a sinistra, eventuali "
			+ "nodi hidden al centro e output a destra. Muovi lo sguardo "
			+ "per distinguere nodi, connessioni e valori."
		)
		guided_tutorial_footer.text = continue_text
	elif step == 1:
		guided_tutorial_title.text = "2/4 LEGGI L'OBIETTIVO"
		guided_tutorial_text.text = (
			"In alto trovi TARGET, OUTPUT, errore e mosse rimaste. "
			+ "Vinci quando OUTPUT si avvicina al TARGET entro la tolleranza."
		)
		guided_tutorial_footer.text = continue_text
	elif step == 2:
		guided_tutorial_title.text = "3/4 MODIFICA UN INPUT"
		if mobile_hud_enabled:
			guided_tutorial_text.text = (
				"Punta INPUT 1 con il mirino. Usa + per aumentare il nodo mirato "
				+ "e - per diminuirlo. Il segnale cambia colore in base all'effetto della mossa."
			)
		else:
			guided_tutorial_text.text = (
				"Punta INPUT 1. Usa click sinistro o E per aumentare, "
				+ "click destro o Q per diminuire. Il segnale cambia colore "
				+ "in base all'effetto della mossa."
			)
		guided_tutorial_footer.text = "modifica il nodo evidenziato oppure tocca AVANTI"
		if not input_nodes.is_empty():
			attach_guided_tutorial_marker(input_nodes[0])
	else:
		guided_tutorial_title.text = "4/4 FEEDBACK E COMPLETAMENTO"
		guided_tutorial_text.text = (
			"I segnali verdi indicano una direzione utile, quelli rossi "
			+ "una direzione meno efficace. Ora puoi completare il livello "
			+ "o tornare al menu con ESC."
		)
		guided_tutorial_footer.text = "tocca CHIUDI per terminare" if mobile_hud_enabled else "SPAZIO o CHIUDI = termina"


func end_guided_tutorial() -> void:
	guided_tutorial_active = false
	remove_guided_tutorial_marker()

	if guided_tutorial_panel != null:
		guided_tutorial_panel.visible = false


func center_guided_tutorial_panel() -> void:
	if guided_tutorial_panel == null:
		return

	var screen_size := get_viewport().get_visible_rect().size
	var max_size := screen_size - Vector2(32.0, 160.0)
	var scale_factor: float = min(
		1.0,
		min(
			max_size.x / max(guided_tutorial_panel.size.x, 1.0),
			max_size.y / max(guided_tutorial_panel.size.y, 1.0)
		)
	)
	guided_tutorial_panel.scale = Vector2.ONE * scale_factor
	guided_tutorial_panel.position = Vector2(
		(screen_size.x - guided_tutorial_panel.size.x * scale_factor) * 0.5,
		maxf(100.0, screen_size.y - guided_tutorial_panel.size.y * scale_factor - 145.0)
	)


func update_tutorial_instruction_text() -> void:
	if tutorial_text == null:
		return

	var controls_text := (
		"MOBILE: mira un nodo, + aumenta e - diminuisce. MENU apre i comandi."
		if mobile_hud_enabled
		else
		"Click sinistro / E = aumenta il nodo guardato\n"
		+ "Click destro / Q = diminuisce il nodo guardato\n"
		+ "R = riprova   M = editor/solver   ESC = menu"
	)
	tutorial_text.text = (
		"Il gioco ti mette dentro una piccola rete neurale nello spazio.\n"
		+ "Il tutorial guidato ti accompagna nei primi passi: leggere target\n"
		+ "e output, orientarti nella struttura e modificare un input.\n\n"
		+ "Dopo il tutorial puoi affrontare i livelli liberamente.\n\n"
		+ "CONTROLLI BASE:\n"
		+ controls_text
	)


func attach_guided_tutorial_marker(target_node: Node3D) -> void:
	remove_guided_tutorial_marker()

	guided_tutorial_marker = MeshInstance3D.new()
	guided_tutorial_marker.name = "TutorialMarker"
	var sphere := SphereMesh.new()
	sphere.radius = 0.55
	sphere.height = 1.1
	guided_tutorial_marker.mesh = sphere
	guided_tutorial_marker.scale = Vector3(1.0, 1.0, 1.0)

	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.20, 0.90, 1.00, 0.18)
	material.emission_enabled = true
	material.emission = Color(0.15, 0.75, 0.95)
	material.emission_energy_multiplier = 0.65
	guided_tutorial_marker.material_override = material

	target_node.add_child(guided_tutorial_marker)


func remove_guided_tutorial_marker() -> void:
	if guided_tutorial_marker != null and is_instance_valid(guided_tutorial_marker):
		guided_tutorial_marker.queue_free()

	guided_tutorial_marker = null


func update_guided_tutorial_marker(delta: float) -> void:
	if guided_tutorial_marker == null or not is_instance_valid(guided_tutorial_marker):
		return

	guided_tutorial_marker.rotate_y(delta * 1.2)
	var pulse_scale: float = 1.0 + sin(Time.get_ticks_msec() * 0.004) * 0.06
	guided_tutorial_marker.scale = Vector3(pulse_scale, pulse_scale, pulse_scale)


func add_tutorial_label(text: String, position_value: Vector2, size_value: Vector2, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.position = position_value
	label.size = size_value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	style_label_primary(label, font_size)
	tutorial_panel.add_child(label)
	return label


func create_level_buttons() -> void:
	add_tutorial_label("AVVIO", Vector2(120, 405), Vector2(760, 32), 22)

	var labels: Array[String] = ["TUTORIAL", "LIVELLO 2", "LIVELLO 3"]
	var positions: Array[Vector2] = [Vector2(110, 440), Vector2(390, 440), Vector2(670, 440)]

	for i in range(labels.size()):
		var button := create_level_button(labels[i], positions[i])
		tutorial_panel.add_child(button)
		level_buttons.append(button)
		if i == 0:
			button.pressed.connect(start_guided_tutorial)
		else:
			button.pressed.connect(start_level.bind(i))


func create_tutorial_exit_button() -> void:
	var quit_button := create_level_button("ESCI GIOCO", Vector2(805, 24))
	quit_button.size = Vector2(165, 54)
	tutorial_panel.add_child(quit_button)
	quit_button.pressed.connect(quit_game)


func create_level_button(button_text: String, button_position: Vector2) -> Button:
	var button := Button.new()
	button.text = button_text
	button.position = button_position
	button.size = Vector2(220, 64)
	style_button(button, 24)
	return button


func center_tutorial_panel() -> void:
	if tutorial_panel == null:
		return

	var screen_size := get_viewport().get_visible_rect().size
	var max_size := screen_size - Vector2(32.0, 32.0)
	var width_scale: float = max_size.x / max(tutorial_panel.size.x, 1.0)
	var height_scale: float = max_size.y / max(tutorial_panel.size.y, 1.0)
	var scale_factor: float = min(1.0, min(width_scale, height_scale))

	tutorial_panel.scale = Vector2.ONE * scale_factor
	tutorial_panel.position = screen_size * 0.5 - tutorial_panel.size * scale_factor * 0.5


func set_main_hud_visible(value: bool) -> void:
	var desktop_hud_visible: bool = value and not mobile_hud_enabled

	target_label.visible = desktop_hud_visible
	output_label.visible = desktop_hud_visible
	moves_label.visible = desktop_hud_visible
	status_label.visible = desktop_hud_visible

	if top_hud_panel != null:
		top_hud_panel.visible = desktop_hud_visible
	if loss_panel != null:
		loss_panel.visible = desktop_hud_visible
	if instability_panel != null:
		instability_panel.visible = desktop_hud_visible

	if end_panel != null:
		end_panel.visible = false

	if edit_button != null:
		edit_button.visible = false

	if crosshair_label != null:
		crosshair_label.visible = value and not ui_mode


func show_tutorial_menu() -> void:
	game_started = false
	game_finished = true

	end_guided_tutorial()
	set_ui_mode(true)
	set_main_hud_visible(false)
	hide_edit_panel()
	clear_network()
	set_modal_overlay_visible(true)

	if tutorial_panel != null:
		tutorial_panel.visible = true
		center_tutorial_panel()


func start_level(level_index: int) -> void:
	current_level_index = clamp(level_index, 0, level_configs.size() - 1)
	game_started = true
	game_finished = false

	if current_level_index != 0 or not guided_tutorial_active:
		end_guided_tutorial()

	set_main_hud_visible(true)

	if tutorial_panel != null:
		tutorial_panel.visible = false
	set_modal_overlay_visible(false)

	hide_edit_panel()
	set_ui_mode(false)
	setup_new_level()


func reset_level() -> void:
	if not game_started:
		show_tutorial_menu()
		return

	if guided_tutorial_active and current_level_index == 0:
		start_guided_tutorial()
		return

	start_level(current_level_index)


func go_to_next_level() -> void:
	if not game_started:
		return

	if is_last_level():
		show_tutorial_menu()
		return

	start_level(current_level_index + 1)


func quit_game() -> void:
	get_tree().quit()


func apply_edit_values() -> void:
	if current_level.is_empty():
		return

	read_edit_values_into_current_level()
	setup_new_level()
	show_edit_panel()


func read_edit_values_into_current_level() -> void:
	if current_level.is_empty() or edit_target_field == null or edit_tolerance_field == null:
		return

	target_value = float(edit_target_field.value)
	tolerance = float(edit_tolerance_field.value)
	current_level["target_value"] = target_value
	current_level["tolerance"] = tolerance

	var new_input_values: Array[float] = []
	for field in edit_input_fields:
		var input_field: SpinBox = field as SpinBox
		new_input_values.append(float(input_field.value))

	current_level["input_values"] = new_input_values

	for entry in edit_weight_fields:
		var field: Range = entry["field"] as Range
		var layer_index: int = int(entry["layer"])
		var from_index: int = int(entry["from"])
		var to_index: int = int(entry["to"])
		layer_weights[layer_index][from_index][to_index] = float(field.value)

	for entry in edit_bias_fields:
		var field: Range = entry["field"] as Range
		var layer_index: int = int(entry["layer"])
		var node_index: int = int(entry["node"])
		layer_biases[layer_index][node_index] = float(field.value)

	current_level["weights"] = duplicate_nested_array(layer_weights)
	current_level["biases"] = duplicate_nested_array(layer_biases)
	current_level["max_moves"] = max_moves
	level_configs[current_level_index] = current_level


func _on_edit_field_value_changed(_value: float) -> void:
	if edit_value_change_locked:
		return

	if edit_panel == null or not edit_panel.visible:
		return

	read_edit_values_into_current_level()
	apply_initial_input_values()
	current_output = calculate_network_output()
	previous_error = abs(target_value - current_output)
	best_error = previous_error

	if output_node != null:
		output_node.weight = current_output
		output_node.update_visual()

	apply_difficulty_from_solver()
	update_connections_feedback()
	update_ui()
	update_solver_panel()


func reset_current_level_config_to_original() -> void:
	if current_level_index < 0 or current_level_index >= original_level_configs.size():
		return

	var original_config: Dictionary = original_level_configs[current_level_index] as Dictionary
	level_configs[current_level_index] = duplicate_nested_dictionary(original_config)
	setup_new_level()
	show_edit_panel()


func update_solver_panel() -> void:
	if solver_report_label == null or current_level.is_empty():
		return

	last_solver_result = find_best_solution_for_current_level()
	if bool(last_solver_result["found"]):
		minimum_solver_moves = int(last_solver_result["moves"])
	else:
		minimum_solver_moves = -1

	var initial_inputs: Array[float] = get_level_initial_inputs()
	var initial_output: float = calculate_network_output_for_inputs(initial_inputs)
	var initial_error: float = abs(target_value - initial_output)
	var actions: Array[String] = typed_string_array(last_solver_result["actions"])
	var action_text := ""

	if network_mockup_label != null:
		network_mockup_label.text = build_network_mockup_text()

	if actions.is_empty():
		action_text = "1. nessuna modifica necessaria"
	else:
		for i in range(actions.size()):
			action_text += str(i + 1) + ". " + actions[i] + "\n"

	if solver_next_move_label != null:
		if bool(last_solver_result["found"]) and not actions.is_empty():
			solver_next_move_label.text = "PROSSIMA MOSSA CONSIGLIATA:\n" + actions[0].to_upper()
		elif bool(last_solver_result["found"]):
			solver_next_move_label.text = "PROSSIMA MOSSA CONSIGLIATA:\nNESSUNA, SEI GIA VICINO AL TARGET"
		else:
			solver_next_move_label.text = "SOLUZIONE ESATTA NON TROVATA\nMostro la migliore configurazione."

	var theoretical_rating := 0
	if bool(last_solver_result["found"]):
		theoretical_rating = 3

	solver_report_label.text = (
		"Output iniziale previsto: "
		+ str(snapped(initial_output, 0.001))
		+ "\nTarget: "
		+ str(target_value)
		+ "\nErrore iniziale: "
		+ str(snapped(initial_error, 0.001))
		+ "\nSoluzione trovata: "
		+ str(last_solver_result["found"])
		+ "\nNumero minimo di mosse: "
		+ get_minimum_solver_text()
		+ "\nMax moves difficolta: "
		+ str(max_moves)
		+ "\nInput finali consigliati: "
		+ str(last_solver_result["inputs"])
		+ "\nOutput finale previsto: "
		+ str(snapped(float(last_solver_result["output"]), 0.001))
		+ "\nErrore finale previsto: "
		+ str(snapped(float(last_solver_result["error"]), 0.001))
		+ "\nRating teorico seguendo la sequenza: "
		+ str(theoretical_rating)
		+ "/3 stelle\n"
		+ "Minimo teorico: "
		+ get_minimum_solver_text()
		+ " mosse\nCon la difficolta "
		+ current_difficulty
		+ " hai "
		+ str(max_moves)
		+ " mosse\nSequenza consigliata:\n"
		+ action_text
	)


func build_network_mockup_text() -> String:
	var input_count: int = int(current_level["input_count"])
	var hidden_counts: Array = current_level["hidden_layers"]
	var lines: Array[String] = []
	var input_names: Array[String] = []

	for i in range(input_count):
		input_names.append("x" + str(i + 1))

	lines.append("INPUT  " + "  ".join(input_names))

	for layer_index in range(hidden_counts.size()):
		var hidden_names: Array[String] = []
		for node_index in range(int(hidden_counts[layer_index])):
			hidden_names.append("h" + str(layer_index + 1) + "." + str(node_index + 1))
		lines.append("       ->  " + "  ".join(hidden_names))

	lines.append("       ->  OUTPUT")
	lines.append("")
	lines.append("Usa gli slider per modificare le connessioni e i bias.")
	lines.append("Il riquadro a destra aggiorna subito la prossima mossa.")

	return "\n".join(lines)


func load_presets_from_disk() -> void:
	level_presets.clear()

	if not FileAccess.file_exists(PRESETS_SAVE_PATH):
		return

	var file := FileAccess.open(PRESETS_SAVE_PATH, FileAccess.READ)
	if file == null:
		push_warning("Impossibile leggere i preset salvati.")
		return

	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		level_presets = parsed as Dictionary
	else:
		push_warning("File preset non valido, ignoro i preset salvati.")


func save_presets_to_disk() -> void:
	var file := FileAccess.open(PRESETS_SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Impossibile salvare i preset.")
		return

	file.store_string(JSON.stringify(level_presets, "\t"))


func save_current_preset() -> void:
	if current_level.is_empty() or preset_name_field == null:
		return

	read_edit_values_into_current_level()

	var preset_name: String = preset_name_field.text.strip_edges()
	if preset_name.is_empty():
		preset_name = "preset " + str(get_level_presets().size() + 1)
		preset_name_field.text = preset_name

	var level_key: String = get_current_level_preset_key()
	if not level_presets.has(level_key):
		level_presets[level_key] = {}

	level_presets[level_key][preset_name] = make_preset_from_current_level()
	save_presets_to_disk()
	refresh_preset_selector()

	if preset_status_label != null:
		preset_status_label.text = "Preset salvato: " + preset_name


func load_selected_preset() -> void:
	if preset_select == null or preset_select.item_count <= 0:
		if preset_status_label != null:
			preset_status_label.text = "Nessun preset disponibile per questo livello."
		return

	var preset_name: String = preset_select.get_item_text(preset_select.selected)
	var presets: Dictionary = get_level_presets()

	if not presets.has(preset_name):
		return

	apply_preset_data(presets[preset_name])
	setup_new_level()
	show_edit_panel()

	if preset_name_field != null:
		preset_name_field.text = preset_name
	if preset_status_label != null:
		preset_status_label.text = "Preset applicato: " + preset_name


func refresh_preset_selector() -> void:
	if preset_select == null:
		return

	preset_select.clear()
	var presets: Dictionary = get_level_presets()

	for preset_name in presets.keys():
		preset_select.add_item(str(preset_name))

	if preset_select.item_count == 0:
		preset_select.add_item("Nessun preset salvato")
		preset_select.disabled = true
	else:
		preset_select.disabled = false


func get_level_presets() -> Dictionary:
	var level_key: String = get_current_level_preset_key()

	if not level_presets.has(level_key):
		return {}

	var presets: Variant = level_presets[level_key]
	if presets is Dictionary:
		return presets

	return {}


func get_current_level_preset_key() -> String:
	return "level_" + str(current_level_index + 1)


func make_preset_from_current_level() -> Dictionary:
	return {
		"name": str(current_level["name"]),
		"difficulty": current_difficulty,
		"target_value": target_value,
		"tolerance": tolerance,
		"input_values": duplicate_nested_array(current_level["input_values"]),
		"weights": duplicate_nested_array(layer_weights),
		"biases": duplicate_nested_array(layer_biases)
	}


func apply_preset_data(preset_data: Variant) -> void:
	if not (preset_data is Dictionary):
		return

	var data: Dictionary = preset_data as Dictionary

	if data.has("difficulty"):
		current_difficulty = str(data["difficulty"])
	if data.has("target_value"):
		current_level["target_value"] = float(data["target_value"])
	if data.has("tolerance"):
		current_level["tolerance"] = float(data["tolerance"])
	if data.has("input_values"):
		current_level["input_values"] = duplicate_nested_array(data["input_values"])
	if data.has("weights"):
		current_level["weights"] = duplicate_nested_array(data["weights"])
	if data.has("biases"):
		current_level["biases"] = duplicate_nested_array(data["biases"])

	level_configs[current_level_index] = current_level
	update_tutorial_difficulty_buttons()


func set_difficulty(difficulty_name: String) -> void:
	current_difficulty = difficulty_name

	if not current_level.is_empty():
		apply_difficulty_from_solver()
		update_ui()

	if edit_panel != null and edit_panel.visible:
		rebuild_edit_fields()
		update_solver_panel()

	update_tutorial_difficulty_buttons()


func update_tutorial_difficulty_buttons() -> void:
	for button in tutorial_difficulty_buttons:
		button.disabled = button.text == current_difficulty


func apply_difficulty_from_solver() -> void:
	last_solver_result = find_best_solution_for_current_level()

	if bool(last_solver_result["found"]):
		minimum_solver_moves = int(last_solver_result["moves"])

		if current_difficulty == "FACILE":
			max_moves = max(20, minimum_solver_moves * 4)
		elif current_difficulty == "DIFFICILE":
			max_moves = max(1, minimum_solver_moves + 9)
		else:
			max_moves = max(1, minimum_solver_moves * 2)
	else:
		minimum_solver_moves = -1

		if current_difficulty == "FACILE":
			max_moves = 30
		elif current_difficulty == "DIFFICILE":
			max_moves = 12
		else:
			max_moves = 20

	max_moves = max(1, max_moves)
	current_level["max_moves"] = max_moves
	level_configs[current_level_index] = current_level


func print_level_formula() -> void:
	if current_level.is_empty():
		print("Solver: nessun livello attivo.")
		return

	print("--- FORMULA LIVELLO ---")
	print("Livello: ", current_level_index + 1, " - ", current_level["name"])

	if layer_weights.size() == 1:
		var terms: Array[String] = []
		var output_weights: Array = layer_weights[0]
		var output_biases: Array = layer_biases[0]

		for input_index in range(output_weights.size()):
			terms.append(format_number(output_weights[input_index][0]) + "*x" + str(input_index + 1))

		terms.append(format_number(output_biases[0]))
		print("output = clamp(", " + ".join(terms), ", 0, 1)")
		return

	for layer_index in range(layer_weights.size()):
		var source_prefix := "x"
		var target_prefix := "h" + str(layer_index + 1)

		if layer_index > 0:
			source_prefix = "h" + str(layer_index)
		if layer_index == layer_weights.size() - 1:
			target_prefix = "output"

		var weights: Array = layer_weights[layer_index]
		var biases: Array = layer_biases[layer_index]

		for to_index in range(biases.size()):
			var terms: Array[String] = []

			for from_index in range(weights.size()):
				terms.append(
					format_number(weights[from_index][to_index])
					+ "*"
					+ source_prefix
					+ str(from_index + 1)
				)

			terms.append(format_number(biases[to_index]))

			var node_name := target_prefix
			if target_prefix != "output":
				node_name += str(to_index + 1)

			print(node_name, " = clamp(", " + ".join(terms), ", 0, 1)")


func find_best_solution_for_current_level() -> Dictionary:
	if current_level.is_empty():
		return {
			"found": false,
			"moves": 0,
			"inputs": [],
			"output": 0.0,
			"error": 999.0,
			"actions": []
		}

	var start_inputs: Array[float] = get_level_initial_inputs()
	var start_output: float = calculate_network_output_for_inputs(start_inputs)
	var start_error: float = abs(target_value - start_output)
	var no_actions: Array[String] = []
	var queue: Array[Dictionary] = [{
		"inputs": start_inputs,
		"moves": 0,
		"actions": no_actions
	}]
	var visited := {}
	visited[input_values_to_key(start_inputs)] = true
	var best_result := create_solver_result(false, 0, start_inputs, start_output, start_error, no_actions)
	var found_result: Dictionary = {}

	while not queue.is_empty():
		var state: Dictionary = queue.pop_front()
		var inputs: Array[float] = typed_float_array(state["inputs"])
		var moves: int = int(state["moves"])
		var actions: Array[String] = typed_string_array(state["actions"])
		var output: float = calculate_network_output_for_inputs(inputs)
		var error: float = abs(target_value - output)
		var result := create_solver_result(error <= tolerance, moves, inputs, output, error, actions)

		if error <= tolerance:
			if found_result.is_empty() or is_better_solver_result(result, found_result):
				found_result = result
		elif found_result.is_empty() and error < float(best_result["error"]):
			best_result = result

		if moves >= solver_search_max_depth:
			continue

		for input_index in range(inputs.size()):
			for direction in [-1.0, 1.0]:
				var next_inputs: Array[float] = typed_float_array(inputs)
				var step: float = get_solver_input_step(input_index)
				var next_value: float = clamp(
					float(next_inputs[input_index]) + direction * step,
					min_input_value,
					max_input_value
				)

				if is_equal_approx(next_value, float(next_inputs[input_index])):
					continue

				next_inputs[input_index] = next_value

				var key: String = input_values_to_key(next_inputs)
				if visited.has(key):
					continue

				visited[key] = true

				var next_actions: Array[String] = typed_string_array(actions)
				if direction > 0.0:
					next_actions.append("aumenta INPUT " + str(input_index + 1))
				else:
					next_actions.append("diminuisci INPUT " + str(input_index + 1))

				queue.append({
					"inputs": next_inputs,
					"moves": moves + 1,
					"actions": next_actions
				})

	if not found_result.is_empty():
		return found_result

	return best_result


func print_level_solver_report() -> void:
	if current_level.is_empty():
		print("Solver: nessun livello attivo. Avvia un livello prima di premere F1.")
		return

	var initial_inputs: Array[float] = get_level_initial_inputs()
	var initial_output: float = calculate_network_output_for_inputs(initial_inputs)
	var initial_error: float = abs(target_value - initial_output)
	var solution: Dictionary = find_best_solution_for_current_level()

	print_level_formula()
	print("--- SOLVER LIVELLO ---")
	print("Input iniziali: ", initial_inputs)
	print("Output iniziale: ", snapped(initial_output, 0.001))
	print("Target: ", target_value)
	print("Errore iniziale: ", snapped(initial_error, 0.001))
	print("Soluzione entro tolerance: ", solution["found"])
	print("Migliore soluzione trovata entro solver_search_max_depth: ", solution["inputs"])
	print("Numero minimo di mosse stimato: ", solution["moves"])
	print("Sequenza consigliata:")

	var actions: Array[String] = typed_string_array(solution["actions"])
	if actions.is_empty():
		print("- nessuna modifica necessaria")
	else:
		for action in actions:
			print("- ", action)

	print("Output finale previsto: ", snapped(float(solution["output"]), 0.001))
	print("Errore finale previsto: ", snapped(float(solution["error"]), 0.001))


func get_level_initial_inputs() -> Array[float]:
	var result: Array[float] = []
	var input_values: Array = current_level["input_values"]

	for value in input_values:
		result.append(float(value))

	return result


func get_solver_input_step(input_index: int) -> float:
	if input_index >= 0 and input_index < input_nodes.size() and "weight_step" in input_nodes[input_index]:
		return float(input_nodes[input_index].weight_step)

	return 0.5


func create_solver_result(
	found: bool,
	moves: int,
	inputs: Array[float],
	output: float,
	error: float,
	actions: Array[String]
) -> Dictionary:
	return {
		"found": found,
		"moves": moves,
		"inputs": inputs.duplicate(),
		"output": output,
		"error": error,
		"actions": actions.duplicate()
	}


func is_better_solver_result(candidate: Dictionary, current_best: Dictionary) -> bool:
	if int(candidate["moves"]) != int(current_best["moves"]):
		return int(candidate["moves"]) < int(current_best["moves"])

	return float(candidate["error"]) < float(current_best["error"])


func input_values_to_key(input_values: Array[float]) -> String:
	var parts: Array[String] = []

	for value in input_values:
		parts.append(str(snapped(float(value), 0.001)))

	return "|".join(parts)


func typed_float_array(values: Array) -> Array[float]:
	var result: Array[float] = []

	for value in values:
		result.append(float(value))

	return result


func typed_string_array(values: Array) -> Array[String]:
	var result: Array[String] = []

	for value in values:
		result.append(str(value))

	return result


func format_number(value: Variant) -> String:
	return str(snapped(float(value), 0.001))


func print_network_debug(context: String) -> void:
	if not debug_network:
		return

	var inputs: Array[float] = []
	for node in input_nodes:
		inputs.append(float(node.get_effective_value()))

	print("--- ", context, " ---")
	print("Livello: ", current_level_index + 1, " / ", level_configs.size(), " - ", current_level["name"])
	print("Input: ", inputs)
	print("Pesi: ", layer_weights)
	print("Bias: ", layer_biases)
	print("Output: ", snapped(current_output, 0.001))
	print("Target: ", target_value)
	print("Errore: ", snapped(abs(target_value - current_output), 0.001))
	print("Mosse: ", moves_used, "/", max_moves)
