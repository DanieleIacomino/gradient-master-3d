extends Node3D

@export var neural_node_scene: PackedScene
@export var connection_scene: PackedScene
@export var pulse_scene: PackedScene

@export var debug_network := true

@export var min_input_value: float = -2.0
@export var max_input_value: float = 2.0

@onready var ui_root: Control = $"../CanvasLayer/Control"
@onready var target_label: Label = $"../CanvasLayer/Control/TargetLabel"
@onready var output_label: Label = $"../CanvasLayer/Control/OutputLabel"
@onready var moves_label: Label = $"../CanvasLayer/Control/MovesLabel"
@onready var status_label: Label = $"../CanvasLayer/Control/StatusLabel"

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

var tutorial_panel: Panel
var tutorial_title: Label
var tutorial_text: Label
var level_buttons: Array[Button] = []

var game_started: bool = false
var game_finished: bool = false
var current_level_index: int = 0
var current_level: Dictionary = {}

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
var global_feedback: float = 0.0
var moves_used: int = 0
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

	setup_main_hud_ui()
	setup_end_panel_ui()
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
		elif event.keycode == KEY_ESCAPE:
			show_tutorial_menu()
		elif event.keycode == KEY_N and game_finished:
			go_to_next_level()


func create_network() -> void:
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
		add_child(node)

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
	add_child(connection)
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
	max_moves = int(current_level["max_moves"])
	layer_weights = duplicate_nested_array(current_level["weights"])
	layer_biases = duplicate_nested_array(current_level["biases"])

	moves_used = 0
	game_finished = false
	global_feedback = 0.0
	previous_error = 999.0
	best_error = 999.0
	combo = 0
	pulse_timer = 0.0

	if end_panel != null:
		end_panel.visible = false

	create_network()
	apply_initial_input_values()
	calculate_output_without_move()
	print_network_debug("START LEVEL")


func duplicate_nested_array(value: Variant) -> Array:
	var result: Array = []

	for item in value:
		if item is Array:
			result.append(duplicate_nested_array(item))
		else:
			result.append(item)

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
	best_error = previous_error

	if output_node != null:
		output_node.weight = current_output
		output_node.update_visual()

	update_connections_feedback()
	update_ui()

	status_label.text = current_level["name"] + " - ADJUST THE NETWORK"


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
	global_feedback = clamp(delta_error * 12.0, -1.0, 1.0)
	previous_error = current_error

	if output_node != null:
		output_node.weight = current_output
		output_node.update_visual()

	update_connections_feedback()
	update_ui()
	print_network_debug("MOVE")
	check_game_state()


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

	target_label.text = current_level["name"] + "   TARGET  " + str(snapped(target_value, 0.01))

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
		finish_level(true)
	elif moves_used >= max_moves:
		finish_level(false)


func finish_level(won: bool) -> void:
	game_finished = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	var rating: String = get_rating_text()
	var error: float = abs(target_value - current_output)

	if won:
		status_label.text = "HAI VINTO!"
		end_title.text = "HAI VINTO!"
		if is_last_level():
			end_text.text = (
				"Fine gioco: tutti i livelli completati.\n"
				+ rating
				+ "\nErrore finale: "
				+ str(snapped(error, 0.01))
			)
			next_button.text = "MENU"
		else:
			end_text.text = (
				"Sistema sincronizzato.\n"
				+ rating
				+ "\nMosse usate: "
				+ str(moves_used)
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
	var error: float = abs(target_value - current_output)

	if error <= tolerance:
		if moves_used <= max(2, int(max_moves * 0.45)):
			return "Rating: 3/3"
		if moves_used <= int(max_moves * 0.75):
			return "Rating: 2/3"
		return "Rating: 1/3"

	if error <= tolerance * 2.0:
		return "Rating: 2/3"
	if error <= tolerance * 4.0:
		return "Rating: 1/3"
	return "Rating: 0/3"


func is_last_level() -> bool:
	return current_level_index >= level_configs.size() - 1


func setup_main_hud_ui() -> void:
	var hud_labels: Array[Label] = [target_label, output_label, moves_label, status_label]
	var positions: Array[Vector2] = [
		Vector2(20, 20),
		Vector2(20, 55),
		Vector2(20, 90),
		Vector2(20, 130)
	]

	for i in range(hud_labels.size()):
		var label: Label = hud_labels[i]
		label.position = positions[i]
		label.size = Vector2(760, 32)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 22)
		label.add_theme_color_override("font_color", Color.WHITE)


func setup_end_panel_ui() -> void:
	end_panel = get_node_or_null("../CanvasLayer/Control/EndPanel") as Panel

	if end_panel == null:
		end_panel = Panel.new()
		end_panel.name = "EndPanel"
		ui_root.add_child(end_panel)

	end_panel.z_index = 20
	end_panel.visible = false
	end_panel.size = Vector2(620, 360)
	end_panel.modulate = Color(0.12, 0.02, 0.35, 0.94)

	end_title = get_or_create_label(end_panel, "EndTitle")
	end_text = get_or_create_label(end_panel, "EndText")
	retry_button = get_or_create_button(end_panel, "RetryButton")
	next_button = get_or_create_button(end_panel, "NextButton")

	end_title.position = Vector2(0, 35)
	end_title.size = Vector2(620, 75)
	end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	end_title.add_theme_font_size_override("font_size", 56)
	end_title.add_theme_color_override("font_color", Color(0.2, 1.0, 0.8))

	end_text.position = Vector2(35, 120)
	end_text.size = Vector2(550, 110)
	end_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	end_text.add_theme_font_size_override("font_size", 25)
	end_text.add_theme_color_override("font_color", Color.WHITE)

	retry_button.position = Vector2(90, 265)
	retry_button.size = Vector2(200, 58)
	retry_button.add_theme_font_size_override("font_size", 23)
	retry_button.pressed.connect(reset_level)

	next_button.position = Vector2(330, 265)
	next_button.size = Vector2(200, 58)
	next_button.add_theme_font_size_override("font_size", 23)
	next_button.pressed.connect(go_to_next_level)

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
	end_panel.position = screen_size * 0.5 - end_panel.size * 0.5


func show_end_panel() -> void:
	center_end_panel()
	end_panel.visible = true
	end_panel.scale = Vector2(0.75, 0.75)
	end_panel.modulate = Color(0.12, 0.02, 0.35, 0.0)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(end_panel, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(end_panel, "modulate:a", 0.94, 0.25)


func create_tutorial_menu() -> void:
	if ui_root == null:
		return

	tutorial_panel = Panel.new()
	tutorial_panel.name = "TutorialPanel"
	ui_root.add_child(tutorial_panel)

	tutorial_panel.z_index = 10
	tutorial_panel.size = Vector2(900, 650)
	tutorial_panel.modulate = Color(1.0, 1.0, 1.0, 0.97)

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
	tutorial_text.size = Vector2(760, 360)
	tutorial_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tutorial_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	tutorial_text.add_theme_font_size_override("font_size", 21)
	tutorial_text.add_theme_color_override("font_color", Color(0.95, 0.95, 1.0))

	tutorial_text.text = (
		"OBIETTIVO:\n"
		+ "Porta OUTPUT il piu vicino possibile al TARGET.\n\n"
		+ "CONTROLLI:\n"
		+ "Click Sinistro = aumenta il nodo di input\n"
		+ "Click Destro = diminuisce il nodo di input\n"
		+ "R = riprova il livello\n"
		+ "N = livello successivo dopo una vittoria\n"
		+ "ESC = torna al menu\n\n"
		+ "I livelli usano pesi e bias fissi. I segnali verdi indicano\n"
		+ "connessioni che spingono nella direzione del target."
	)

	create_level_buttons()
	center_tutorial_panel()


func create_level_buttons() -> void:
	var labels: Array[String] = ["LIVELLO 1", "LIVELLO 2", "LIVELLO 3"]
	var positions: Array[Vector2] = [Vector2(95, 520), Vector2(355, 520), Vector2(615, 520)]

	for i in range(labels.size()):
		var button := create_level_button(labels[i], positions[i])
		tutorial_panel.add_child(button)
		level_buttons.append(button)
		button.pressed.connect(start_level.bind(i))


func create_level_button(button_text: String, button_position: Vector2) -> Button:
	var button := Button.new()
	button.text = button_text
	button.position = button_position
	button.size = Vector2(190, 70)
	button.add_theme_font_size_override("font_size", 22)
	button.modulate = Color.WHITE
	button.add_theme_color_override("font_color", Color.BLACK)
	return button


func center_tutorial_panel() -> void:
	if tutorial_panel == null:
		return

	tutorial_panel.position = get_viewport().get_visible_rect().size * 0.5 - tutorial_panel.size * 0.5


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
	clear_network()

	if tutorial_panel != null:
		tutorial_panel.visible = true
		center_tutorial_panel()


func start_level(level_index: int) -> void:
	current_level_index = clamp(level_index, 0, level_configs.size() - 1)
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

	start_level(current_level_index)


func go_to_next_level() -> void:
	if not game_started:
		return

	if is_last_level():
		show_tutorial_menu()
		return

	start_level(current_level_index + 1)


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
