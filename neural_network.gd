extends Node3D

@export var neural_node_scene: PackedScene
@export var connection_scene: PackedScene
@export var pulse_scene: PackedScene

@export var target_value: float = 0.75
@export var tolerance: float = 0.05
@export var max_moves: int = 14
@export var min_initial_error: float = 0.18

@export var min_input_value: float = -2.0
@export var max_input_value: float = 2.0
@export var connection_weight_min_abs: float = 0.25
@export var connection_weight_max_abs: float = 0.85

@onready var ui_root: Control = $"../CanvasLayer/Control"
@onready var target_label: Label = $"../CanvasLayer/Control/TargetLabel"
@onready var output_label: Label = $"../CanvasLayer/Control/OutputLabel"
@onready var moves_label: Label = $"../CanvasLayer/Control/MovesLabel"
@onready var status_label: Label = $"../CanvasLayer/Control/StatusLabel"

var end_panel: Control
var end_title: Label
var end_text: Label
var restart_button: Control

var tutorial_panel: Panel
var tutorial_title: Label
var tutorial_text: Label
var easy_button: Button
var medium_button: Button
var hard_button: Button
var input_suggestions: Array[float] = []
var connection_feedbacks: Array[float] = []
var game_started: bool = false

var input_nodes: Array[Node3D] = []
var hidden_nodes: Array[Node3D] = []
var output_node: Node3D
var connections: Array = []

var input_hidden_weights: Array = []
var hidden_output_weights: Array = []

var current_output: float = 0.0
var previous_error: float = 999.0
var global_feedback: float = 0.0
var moves_used: int = 0
var game_finished: bool = false
var combo: int = 0
var best_error: float = 999.0
var pulse_timer: float = 0.0
var pulse_interval: float = 0.28


func _ready() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	if neural_node_scene == null:
		push_error("Manca Neural Node Scene nell'Inspector")
		return

	if connection_scene == null:
		push_error("Manca Connection Scene nell'Inspector")
		return

	end_panel = get_node_or_null("../CanvasLayer/Control/EndPanel")
	end_title = get_node_or_null("../CanvasLayer/Control/EndPanel/EndTitle")
	end_text = get_node_or_null("../CanvasLayer/Control/EndPanel/EndText")
	restart_button = get_node_or_null("../CanvasLayer/Control/EndPanel/RestartButton")

	if restart_button != null and restart_button is Button:
		restart_button.pressed.connect(reset_level)

	setup_end_panel_ui()

	randomize()
	create_network()
	create_tutorial_menu()
	show_tutorial_menu()


func _process(delta: float) -> void:
	if not game_started:
		return

	pulse_timer += delta

	if pulse_timer >= pulse_interval:
		pulse_timer = 0.0
		spawn_pulses()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_R:
			reset_level()

		if event.keycode == KEY_ESCAPE:
			show_tutorial_menu()


func create_network() -> void:
	var input_positions: Array[Vector3] = [
		Vector3(-4, 1.7, 0),
		Vector3(-4, 0, 0),
		Vector3(-4, -1.7, 0)
	]

	var hidden_positions: Array[Vector3] = [
		Vector3(0, 1.1, 0),
		Vector3(0, -1.1, 0)
	]

	for i in range(input_positions.size()):
		var node: Node3D = neural_node_scene.instantiate()
		add_child(node)

		node.position = input_positions[i]
		node.node_name = "INPUT " + str(i + 1)
		node.is_interactive = true
		node.node_type = "input"
		node.weight = 0.0
		node.secret_bias = 0.0

		if "weight_step" in node:
			node.weight_step = 0.75
		if "min_weight" in node:
			node.min_weight = min_input_value
		if "max_weight" in node:
			node.max_weight = max_input_value

		node.weight_changed.connect(update_output)
		node.update_visual()

		input_nodes.append(node)

	for i in range(hidden_positions.size()):
		var node: Node3D = neural_node_scene.instantiate()
		add_child(node)

		node.position = hidden_positions[i]
		node.node_name = "HIDDEN " + str(i + 1)
		node.is_interactive = false
		node.node_type = "hidden"
		node.weight = 0.0
		node.secret_bias = randf_range(-0.25, 0.25)
		node.update_visual()

		hidden_nodes.append(node)

	output_node = neural_node_scene.instantiate()
	add_child(output_node)

	output_node.position = Vector3(4, 0, 0)
	output_node.node_name = "OUTPUT"
	output_node.is_interactive = false
	output_node.node_type = "output"
	output_node.weight = 0.0
	output_node.secret_bias = randf_range(-0.25, 0.25)
	output_node.update_visual()

	create_connections()


func create_connections() -> void:
	for input_node in input_nodes:
		for hidden_node in hidden_nodes:
			add_connection(input_node, hidden_node)

	for hidden_node in hidden_nodes:
		add_connection(hidden_node, output_node)


func add_connection(from_node: Node3D, to_node: Node3D) -> void:
	var connection: Node3D = connection_scene.instantiate()
	add_child(connection)
	connection.setup_connection(from_node.position, to_node.position)

	connections.append({
		"from": from_node,
		"to": to_node,
		"connection": connection
	})


func setup_new_level() -> void:
	moves_used = 0
	game_finished = false
	global_feedback = 0.0
	previous_error = 999.0
	best_error = 999.0
	combo = 0
	pulse_timer = 0.0

	if end_panel != null:
		end_panel.visible = false

	for node in input_nodes:
		node.weight = randf_range(-0.5, 0.5)
		node.secret_bias = 0.0
		node.update_visual()

	for node in hidden_nodes:
		node.secret_bias = randf_range(-0.25, 0.25)

	if output_node != null:
		output_node.secret_bias = randf_range(-0.25, 0.25)

	randomize_network_weights()

	current_output = calculate_network_output()
	generate_reachable_target()
	calculate_output_without_move()


func random_connection_weight() -> float:
	var sign_value: float = 1.0

	if randf() < 0.5:
		sign_value = -1.0

	var magnitude: float = randf_range(connection_weight_min_abs, connection_weight_max_abs)

	return sign_value * magnitude


func randomize_network_weights() -> void:
	input_hidden_weights.clear()
	hidden_output_weights.clear()

	for i in range(input_nodes.size()):
		var row: Array[float] = []

		for h in range(hidden_nodes.size()):
			row.append(random_connection_weight())

		input_hidden_weights.append(row)

	for h in range(hidden_nodes.size()):
		hidden_output_weights.append(random_connection_weight())


func calculate_network_output() -> float:
	var hidden_outputs: Array[float] = []

	if input_hidden_weights.size() != input_nodes.size():
		randomize_network_weights()

	for h in range(hidden_nodes.size()):
		var hidden_node: Node3D = hidden_nodes[h]
		var hidden_sum: float = float(hidden_node.secret_bias)

		for i in range(input_nodes.size()):
			var input_node: Node3D = input_nodes[i]
			var input_value: float = float(input_node.get_effective_value())
			var connection_weight: float = float(input_hidden_weights[i][h])

			hidden_sum += input_value * connection_weight

		var hidden_output: float = sigmoid(hidden_sum)

		hidden_node.weight = hidden_output
		hidden_node.update_visual()
		hidden_outputs.append(hidden_output)

	var output_sum: float = float(output_node.secret_bias)

	for h in range(hidden_outputs.size()):
		var hidden_value: float = hidden_outputs[h]
		var connection_weight: float = float(hidden_output_weights[h])

		output_sum += hidden_value * connection_weight

	return sigmoid(output_sum)


func generate_reachable_target() -> void:
	var original_weights: Array[float] = []

	for node in input_nodes:
		original_weights.append(node.weight)

	var possible_targets: Array[float] = []

	for attempt in range(120):
		for node in input_nodes:
			node.weight = randf_range(min_input_value, max_input_value)

		var possible_output: float = calculate_network_output()

		if abs(possible_output - current_output) >= min_initial_error:
			possible_targets.append(possible_output)

	for i in range(input_nodes.size()):
		input_nodes[i].weight = original_weights[i]
		input_nodes[i].update_visual()

	current_output = calculate_network_output()

	if possible_targets.size() > 0:
		target_value = possible_targets.pick_random()
	else:
		target_value = clamp(current_output + randf_range(-0.22, 0.22), 0.1, 0.9)


func calculate_output_without_move() -> void:
	current_output = calculate_network_output()
	previous_error = abs(target_value - current_output)
	best_error = previous_error

	output_node.weight = current_output
	output_node.update_visual()

	update_connections_feedback()
	update_ui()

	status_label.text = "ADJUST THE NETWORK"


func update_output() -> void:
	if not game_started:
		return

	if game_finished:
		return

	moves_used += 1
	current_output = calculate_network_output()

	var current_error: float = abs(target_value - current_output)
	var delta_error: float = previous_error - current_error

	if delta_error > 0.0:
		combo += 1
	else:
		combo = 0

	best_error = min(best_error, current_error)
	global_feedback = clamp(delta_error * 24.0, -1.0, 1.0)
	previous_error = current_error

	output_node.weight = current_output
	output_node.update_visual()

	update_connections_feedback()
	update_ui()
	check_game_state()


func update_connections_feedback() -> void:
	calculate_individual_connection_feedbacks()

	for i in range(connections.size()):
		var connection: Node3D = connections[i]["connection"]
		var feedback: float = 0.0

		if i < connection_feedbacks.size():
			feedback = connection_feedbacks[i]

		connection.set_feedback(feedback)

func spawn_pulses() -> void:
	if pulse_scene == null:
		return

	for data in connections:
		var pulse: Node3D = pulse_scene.instantiate()
		add_child(pulse)

		pulse.setup_pulse(
			data["from"].position,
			data["to"].position,
			global_feedback
		)


func update_ui() -> void:
	var error: float = abs(target_value - current_output)

	target_label.text = "TARGET  " + str(snapped(target_value, 0.01))

	output_label.text = (
		"OUTPUT  "
		+ str(snapped(current_output, 0.01))
		+ "   ERROR  "
		+ str(snapped(error, 0.01))
	)

	moves_label.text = (
		"MOVES  "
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


func check_game_state() -> void:
	var error: float = abs(target_value - current_output)

	if error <= tolerance:
		game_finished = true
		status_label.text = "HAI VINTO!"

		var stars: String = get_star_rating()

		if end_title != null:
			end_title.text = "HAI VINTO!"

		if end_text != null:
			end_text.text = "Sistema sincronizzato.\n" + stars + "\nMosse usate: " + str(moves_used)

		show_end_panel()

		global_feedback = 1.0
		update_connections_feedback()

	elif moves_used >= max_moves:
		game_finished = true
		status_label.text = "HAI PERSO"

		if end_title != null:
			end_title.text = "HAI PERSO"

		if end_text != null:
			end_text.text = "La rete non è sincronizzata.\nRitenta e trova il segnale giusto."

		show_end_panel()

		global_feedback = -1.0
		update_connections_feedback()


func get_star_rating() -> String:
	if moves_used <= 7:
		return "★★★"
	elif moves_used <= 11:
		return "★★"
	else:
		return "★"


func setup_end_panel_ui() -> void:
	if end_panel == null:
		return

	var screen_size: Vector2 = get_viewport().get_visible_rect().size

	end_panel.visible = false
	end_panel.size = Vector2(620, 330)
	end_panel.position = screen_size * 0.5 - end_panel.size * 0.5
	end_panel.scale = Vector2.ONE
	end_panel.modulate = Color(0.12, 0.02, 0.35, 0.92)

	if end_title != null:
		end_title.position = Vector2(0, 35)
		end_title.size = Vector2(620, 75)
		end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		end_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		end_title.add_theme_font_size_override("font_size", 56)
		end_title.add_theme_color_override("font_color", Color(0.2, 1.0, 0.8))

	if end_text != null:
		end_text.position = Vector2(35, 120)
		end_text.size = Vector2(550, 100)
		end_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		end_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		end_text.add_theme_font_size_override("font_size", 26)
		end_text.add_theme_color_override("font_color", Color.WHITE)

	if restart_button != null:
		restart_button.position = Vector2(200, 245)
		restart_button.size = Vector2(220, 58)
		restart_button.visible = true

		if restart_button is Button:
			restart_button.text = "RICOMINCIA"
			restart_button.add_theme_font_size_override("font_size", 24)


func show_end_panel() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	if end_panel == null:
		return

	var screen_size: Vector2 = get_viewport().get_visible_rect().size

	end_panel.size = Vector2(620, 330)
	end_panel.position = screen_size * 0.5 - end_panel.size * 0.5
	end_panel.visible = true
	end_panel.scale = Vector2(0.75, 0.75)
	end_panel.modulate = Color(0.12, 0.02, 0.35, 0.0)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(end_panel, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(end_panel, "modulate:a", 0.92, 0.25)


func create_tutorial_menu() -> void:
	if ui_root == null:
		return

	tutorial_panel = Panel.new()
	tutorial_panel.name = "TutorialPanel"
	ui_root.add_child(tutorial_panel)

	tutorial_panel.size = Vector2(900, 650)
	tutorial_panel.position = get_viewport().get_visible_rect().size * 0.5 - tutorial_panel.size * 0.5
	tutorial_panel.modulate = Color(1, 1, 1, 0.97)

	tutorial_title = Label.new()
	tutorial_panel.add_child(tutorial_title)
	tutorial_title.text = "GRADIENT MASTER"
	tutorial_title.position = Vector2(0, 25)
	tutorial_title.size = Vector2(900, 70)
	tutorial_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tutorial_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tutorial_title.add_theme_font_size_override("font_size", 48)
	tutorial_title.add_theme_color_override("font_color", Color.BLACK)

	tutorial_text = Label.new()
	tutorial_panel.add_child(tutorial_text)
	tutorial_text.position = Vector2(80, 110)
	tutorial_text.size = Vector2(760, 390)
	tutorial_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tutorial_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	tutorial_text.add_theme_font_size_override("font_size", 22)
	tutorial_text.add_theme_color_override("font_color", Color(0.95, 0.95, 1.0))

	tutorial_text.text = (
		"OBIETTIVO:\n"
		+ "Porta OUTPUT il più vicino possibile al TARGET.\n\n"
		+ "CONTROLLI:\n"
		+ "Click Sinistro = aumenta il nodo\n"
		+ "Click Destro = diminuisce il nodo\n"
		+ "R = ricomincia\n"
		+ "ESC = torna al menu\n\n"
		+ "PALLINI E SEGNALI:\n"
		+ "● Verde  = mossa buona, errore diminuito\n"
		+ "● Rosso  = mossa cattiva, errore aumentato\n"
		+ "● Blu    = segnale neutro\n"
		+ "● Viola  = nodo nascosto della rete\n\n"
		+ "Scegli una difficoltà per iniziare."
	)

	easy_button = create_difficulty_button("FACILE", Vector2(95, 735))
	medium_button = create_difficulty_button("INTERMEDIO", Vector2(355, 735))
	hard_button = create_difficulty_button("DIFFICILE", Vector2(615, 735))

	tutorial_panel.add_child(easy_button)
	tutorial_panel.add_child(medium_button)
	tutorial_panel.add_child(hard_button)

	easy_button.pressed.connect(start_easy_level)
	medium_button.pressed.connect(start_medium_level)
	hard_button.pressed.connect(start_hard_level)


func create_difficulty_button(button_text: String, button_position: Vector2) -> Button:
	var button := Button.new()
	button.text = button_text
	button.position = button_position
	button.size = Vector2(190, 70)
	button.add_theme_font_size_override("font_size", 22)
	button.modulate = Color.WHITE
	button.add_theme_color_override("font_color", Color.BLACK)
	return button


func set_main_hud_visible(value: bool) -> void:
	target_label.visible = value
	output_label.visible = value
	moves_label.visible = value
	status_label.visible = value

	if end_panel != null:
		end_panel.visible = false


func show_tutorial_menu() -> void:
	game_started = false
	game_finished = true

	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	set_main_hud_visible(false)

	if tutorial_panel != null:
		tutorial_panel.visible = true
		tutorial_panel.position = get_viewport().get_visible_rect().size * 0.5 - tutorial_panel.size * 0.5


func start_easy_level() -> void:
	max_moves = 18
	tolerance = 0.07
	min_initial_error = 0.15
	start_game_after_difficulty()



func start_medium_level() -> void:
	max_moves = 14
	tolerance = 0.05
	min_initial_error = 0.18
	start_game_after_difficulty()


func start_hard_level() -> void:
	max_moves = 10
	tolerance = 0.04
	min_initial_error = 0.22
	start_game_after_difficulty()


func start_game_after_difficulty() -> void:
	game_started = true
	game_finished = false

	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	set_main_hud_visible(true)

	if tutorial_panel != null:
		tutorial_panel.visible = false

	setup_new_level()


func reset_level() -> void:
	if not game_started:
		show_tutorial_menu()
		return

	setup_new_level()


func sigmoid(x: float) -> float:
	
	return 1.0 / (1.0 + exp(-x))
func calculate_individual_connection_feedbacks() -> void:
	connection_feedbacks.clear()

	var error_direction: float = sign(target_value - current_output)

	if abs(target_value - current_output) < 0.001:
		error_direction = 0.0

	var raw_values: Array[float] = []

	for data in connections:
		var from_node: Node3D = data["from"]
		var to_node: Node3D = data["to"]

		var raw_feedback: float = 0.0

		var input_index: int = input_nodes.find(from_node)
		var hidden_from_index: int = hidden_nodes.find(from_node)
		var hidden_to_index: int = hidden_nodes.find(to_node)

		if input_index != -1 and hidden_to_index != -1:
			var input_value: float = float(from_node.get_effective_value())
			var connection_weight: float = float(input_hidden_weights[input_index][hidden_to_index])
			var downstream_weight: float = float(hidden_output_weights[hidden_to_index])

			var contribution_to_output: float = input_value * connection_weight * downstream_weight

			raw_feedback = error_direction * contribution_to_output

		elif hidden_from_index != -1 and to_node == output_node:
			var hidden_value: float = float(from_node.weight)
			var connection_weight: float = float(hidden_output_weights[hidden_from_index])

			var contribution_to_output: float = hidden_value * connection_weight

			raw_feedback = error_direction * contribution_to_output

		raw_values.append(raw_feedback)

	var max_abs: float = 0.001

	for value in raw_values:
		max_abs = max(max_abs, abs(value))

	for value in raw_values:
		var normalized_value: float = clamp(value / max_abs, -1.0, 1.0)
		connection_feedbacks.append(normalized_value)
