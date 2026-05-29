extends Node3D

@export var neural_node_scene: PackedScene
@export var connection_scene: PackedScene
@export var pulse_scene: PackedScene

@export var target_value: float = 0.75
@export var tolerance: float = 0.03
@export var max_moves: int = 12
@export var min_initial_error: float = 0.22

@onready var target_label: Label = $"../CanvasLayer/Control/TargetLabel"
@onready var output_label: Label = $"../CanvasLayer/Control/OutputLabel"
@onready var moves_label: Label = $"../CanvasLayer/Control/MovesLabel"
@onready var status_label: Label = $"../CanvasLayer/Control/StatusLabel"

var input_nodes: Array[Node3D] = []
var hidden_nodes: Array[Node3D] = []
var output_node: Node3D

var connections: Array = []

var current_output: float = 0.0

var pulse_timer: float = 0.0
var pulse_interval: float = 0.35

var previous_error: float = 999.0
var global_feedback: float = 0.0

var moves_used: int = 0
var game_finished: bool = false


func _ready() -> void:
	randomize()
	create_network()
	setup_new_level()


func _process(delta: float) -> void:
	pulse_timer += delta

	if pulse_timer >= pulse_interval:
		pulse_timer = 0.0
		spawn_pulses()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		reset_level()


func create_network() -> void:
	var input_positions := [
		Vector3(-4, 1.5, 0),
		Vector3(-4, 0, 0),
		Vector3(-4, -1.5, 0)
	]

	var hidden_positions := [
		Vector3(0, 1, 0),
		Vector3(0, -1, 0)
	]

	for i in range(input_positions.size()):
		var node = neural_node_scene.instantiate()
		add_child(node)

		node.position = input_positions[i]
		node.node_name = "Input " + str(i + 1)
		node.is_interactive = true
		node.node_type = "input"
		node.weight = 0.0
		node.secret_bias = randf_range(-0.4, 0.4)
		node.update_visual()

		node.weight_changed.connect(update_output)

		input_nodes.append(node)

	for i in range(hidden_positions.size()):
		var node = neural_node_scene.instantiate()
		add_child(node)

		node.position = hidden_positions[i]
		node.node_name = "Hidden " + str(i + 1)
		node.is_interactive = false
		node.node_type = "hidden"
		node.weight = 0.0
		node.secret_bias = randf_range(-0.5, 0.5)
		node.update_visual()

		hidden_nodes.append(node)

	output_node = neural_node_scene.instantiate()
	add_child(output_node)

	output_node.position = Vector3(4, 0, 0)
	output_node.node_name = "Output"
	output_node.is_interactive = false
	output_node.node_type = "output"
	output_node.weight = 0.0
	output_node.secret_bias = randf_range(-0.5, 0.5)
	output_node.update_visual()

	create_connections()


func create_connections() -> void:
	for input_node in input_nodes:
		for hidden_node in hidden_nodes:
			var connection = connection_scene.instantiate()
			add_child(connection)

			connection.setup_connection(input_node.position, hidden_node.position)

			connections.append({
				"from": input_node,
				"to": hidden_node,
				"connection": connection
			})

	for hidden_node in hidden_nodes:
		var connection = connection_scene.instantiate()
		add_child(connection)

		connection.setup_connection(hidden_node.position, output_node.position)

		connections.append({
			"from": hidden_node,
			"to": output_node,
			"connection": connection
		})


func setup_new_level() -> void:
	moves_used = 0
	game_finished = false
	global_feedback = 0.0
	previous_error = 999.0

	for node in input_nodes:
		node.weight = 0.0
		node.secret_bias = randf_range(-0.4, 0.4)
		node.update_visual()

	for node in hidden_nodes:
		node.secret_bias = randf_range(-0.5, 0.5)

	output_node.secret_bias = randf_range(-0.5, 0.5)

	current_output = calculate_network_output()
	generate_distant_target()
	calculate_output_without_move()


func calculate_network_output() -> float:
	var hidden_outputs: Array[float] = []

	for hidden_node in hidden_nodes:
		var hidden_sum: float = hidden_node.secret_bias

		for input_node in input_nodes:
			hidden_sum += input_node.get_effective_value()

		var hidden_output: float = sigmoid(hidden_sum)

		hidden_node.weight = hidden_output
		hidden_node.update_visual()

		hidden_outputs.append(hidden_output)

	var output_sum: float = output_node.secret_bias

	for value in hidden_outputs:
		output_sum += value

	return sigmoid(output_sum)


func calculate_output_without_move() -> void:
	current_output = calculate_network_output()

	previous_error = abs(target_value - current_output)

	output_node.weight = current_output
	output_node.update_visual()

	update_connections_feedback()
	update_ui()

	status_label.text = "Adjust weights"


func update_output() -> void:
	if game_finished:
		return

	moves_used += 1

	current_output = calculate_network_output()

	var current_error: float = abs(target_value - current_output)
	var delta_error: float = previous_error - current_error

	global_feedback = clamp(delta_error * 20.0, -1.0, 1.0)

	previous_error = current_error

	output_node.weight = current_output
	output_node.update_visual()

	update_connections_feedback()
	update_ui()
	check_game_state()


func update_connections_feedback() -> void:
	for data in connections:
		var connection = data["connection"]
		connection.set_feedback(global_feedback)


func spawn_pulses() -> void:
	if pulse_scene == null:
		return

	for data in connections:
		var pulse = pulse_scene.instantiate()
		add_child(pulse)

		pulse.setup_pulse(
			data["from"].position,
			data["to"].position,
			global_feedback
		)


func update_ui() -> void:
	var error: float = abs(target_value - current_output)

	target_label.text = "TARGET: " + str(snapped(target_value, 0.01))

	output_label.text = (
		"OUTPUT: "
		+ str(snapped(current_output, 0.01))
		+ " | ERROR: "
		+ str(snapped(error, 0.01))
	)

	moves_label.text = (
		"MOVES: "
		+ str(moves_used)
		+ " / "
		+ str(max_moves)
	)

	if game_finished:
		return

	status_label.text = "Adjust weights"


func check_game_state() -> void:
	var error: float = abs(target_value - current_output)

	if error <= tolerance:
		game_finished = true
		status_label.text = "SUCCESS"
	elif moves_used >= max_moves:
		game_finished = true
		status_label.text = "GAME OVER"


func generate_distant_target() -> void:
	target_value = randf_range(0.15, 0.9)

	var attempts: int = 0

	while abs(target_value - current_output) < min_initial_error and attempts < 50:
		target_value = randf_range(0.15, 0.9)
		attempts += 1


func reset_level() -> void:
	setup_new_level()


func sigmoid(x: float) -> float:
	return 1.0 / (1.0 + exp(-x))
