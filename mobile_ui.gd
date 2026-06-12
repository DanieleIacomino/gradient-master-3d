extends Control

@export var neural_network_path: NodePath
@export var ar_manager_path: NodePath
@export var force_mobile_ui: bool = false
@export var mobile_breakpoint: float = 900.0

var neural_network: Node
var ar_manager: Node

var top_bar: Panel
var menu_button: Button
var ar_button: Button
var hud_panel: Panel
var hud_label: Label
var side_menu: Panel
var menu_scroll: ScrollContainer
var menu_list: VBoxContainer
var minus_button: Button
var plus_button: Button
var status_toast: Label

var mobile_mode_enabled: bool = false
var menu_open: bool = false
var layout_timer: float = 0.0
var hud_timer: float = 0.0

const MOBILE_SURFACE := Color(0.98, 0.99, 1.0, 0.97)
const MOBILE_TEXT := Color(0.035, 0.055, 0.09, 1.0)
const MOBILE_ACCENT := Color(0.0, 0.58, 0.72, 1.0)
const MOBILE_BORDER := Color(0.0, 0.43, 0.58, 0.85)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

	neural_network = get_node_or_null(neural_network_path)
	ar_manager = get_node_or_null(ar_manager_path)

	if ar_manager != null and ar_manager.has_signal("status_changed"):
		ar_manager.status_changed.connect(_on_ar_status_changed)

	build_ui()
	update_mobile_mode()
	update_layout()
	update_hud()


func _process(delta: float) -> void:
	layout_timer += delta
	hud_timer += delta

	if layout_timer >= 0.25:
		layout_timer = 0.0
		update_mobile_mode()
		update_layout()

	if hud_timer >= 0.12:
		hud_timer = 0.0
		update_hud()


func build_ui() -> void:
	top_bar = Panel.new()
	var transparent_top_style := StyleBoxFlat.new()
	transparent_top_style.bg_color = Color.TRANSPARENT
	top_bar.add_theme_stylebox_override("panel", transparent_top_style)
	add_child(top_bar)

	menu_button = create_button("MENU", 20)
	menu_button.pressed.connect(toggle_menu)
	top_bar.add_child(menu_button)

	ar_button = create_button("ATTIVA RETE", 18)
	ar_button.pressed.connect(_on_activate_network_pressed)
	top_bar.add_child(ar_button)

	hud_panel = Panel.new()
	apply_panel_style(hud_panel, 18, 2)
	add_child(hud_panel)

	hud_label = Label.new()
	hud_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud_label.add_theme_font_size_override("font_size", 23)
	hud_label.add_theme_color_override("font_color", MOBILE_TEXT)
	hud_panel.add_child(hud_label)

	side_menu = Panel.new()
	apply_panel_style(side_menu, 0, 0)
	side_menu.visible = false
	add_child(side_menu)

	menu_scroll = ScrollContainer.new()
	menu_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	side_menu.add_child(menu_scroll)

	menu_list = VBoxContainer.new()
	menu_list.add_theme_constant_override("separation", 10)
	menu_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_scroll.add_child(menu_list)
	build_side_menu()

	minus_button = create_action_button("-")
	minus_button.pressed.connect(_on_decrease_pressed)
	minus_button.button_down.connect(_on_touch_button_down.bind(minus_button))
	minus_button.button_up.connect(_on_touch_button_up.bind(minus_button))
	add_child(minus_button)

	plus_button = create_action_button("+")
	plus_button.pressed.connect(_on_increase_pressed)
	plus_button.button_down.connect(_on_touch_button_down.bind(plus_button))
	plus_button.button_up.connect(_on_touch_button_up.bind(plus_button))
	add_child(plus_button)

	status_toast = Label.new()
	status_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_toast.add_theme_font_size_override("font_size", 20)
	status_toast.add_theme_color_override("font_color", MOBILE_TEXT)
	status_toast.add_theme_stylebox_override("normal", make_surface_style(14, 1))
	add_child(status_toast)


func make_surface_style(radius: int, border_width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = MOBILE_SURFACE
	style.border_color = MOBILE_BORDER
	style.set_border_width_all(border_width)
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_left = radius
	style.corner_radius_bottom_right = radius
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.22)
	style.shadow_size = 6
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	return style


func apply_panel_style(panel: Panel, radius: int, border_width: int) -> void:
	panel.self_modulate = Color.WHITE
	panel.add_theme_stylebox_override("panel", make_surface_style(radius, border_width))


func apply_button_style(button: Button, radius: int = 14) -> void:
	button.add_theme_color_override("font_color", MOBILE_TEXT)
	button.add_theme_color_override("font_hover_color", MOBILE_TEXT)
	button.add_theme_color_override("font_pressed_color", MOBILE_TEXT)
	button.add_theme_stylebox_override("normal", make_surface_style(radius, 2))
	var hover_style := make_surface_style(radius, 3)
	hover_style.bg_color = Color(0.90, 0.98, 1.0, 1.0)
	button.add_theme_stylebox_override("hover", hover_style)
	var pressed_style := make_surface_style(radius, 3)
	pressed_style.bg_color = Color(0.78, 0.94, 0.98, 1.0)
	button.add_theme_stylebox_override("pressed", pressed_style)


func build_side_menu() -> void:
	add_menu_title("GRADIENT MASTER")
	add_menu_button("Chiudi", toggle_menu)
	add_menu_button("Tutorial guidato", _on_tutorial_pressed)
	add_menu_button("Reset livello", _on_reset_pressed)

	var level_count: int = 3
	if neural_network != null and neural_network.has_method("get_level_count"):
		level_count = int(neural_network.get_level_count())

	for i in range(level_count):
		add_menu_button("Livello " + str(i + 1), _on_level_pressed.bind(i))

	add_menu_title("Difficolta")
	add_menu_button("Facile", _on_difficulty_pressed.bind("FACILE"))
	add_menu_button("Medio", _on_difficulty_pressed.bind("MEDIO"))
	add_menu_button("Difficile", _on_difficulty_pressed.bind("DIFFICILE"))

	add_menu_title("Strumenti")
	add_menu_button("Editor / Solver", _on_editor_pressed)
	add_menu_button("Debug ON/OFF", _on_debug_pressed)
	add_menu_button("Menu principale", _on_main_menu_pressed)


func add_menu_title(text: String) -> void:
	var label: Label = Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(280, 32)
	label.add_theme_font_size_override("font_size", 21)
	label.add_theme_color_override("font_color", MOBILE_ACCENT)
	menu_list.add_child(label)


func add_menu_button(text: String, callback: Callable) -> void:
	var button: Button = create_button(text, 20)
	button.custom_minimum_size = Vector2(280, 58)
	button.pressed.connect(callback)
	menu_list.add_child(button)


func create_button(text: String, font_size: int) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", font_size)
	apply_button_style(button)
	button.focus_mode = Control.FOCUS_NONE
	return button


func create_action_button(text: String) -> Button:
	var button: Button = create_button(text, 52)
	apply_button_style(button, 22)
	return button


func should_use_mobile_mode() -> bool:
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	return (
		force_mobile_ui
		or OS.get_name() == "Android"
		or viewport_size.y > viewport_size.x
		or viewport_size.x <= mobile_breakpoint
	)


func update_mobile_mode() -> void:
	var next_mobile_mode: bool = should_use_mobile_mode()
	var mode_changed: bool = next_mobile_mode != mobile_mode_enabled

	mobile_mode_enabled = next_mobile_mode
	var modal_open: bool = is_blocking_modal_open()
	top_bar.visible = mobile_mode_enabled and not modal_open
	hud_panel.visible = mobile_mode_enabled and not modal_open and not menu_open
	minus_button.visible = mobile_mode_enabled and not modal_open and not menu_open
	plus_button.visible = mobile_mode_enabled and not modal_open and not menu_open
	status_toast.visible = mobile_mode_enabled and not modal_open and not menu_open
	side_menu.visible = mobile_mode_enabled and menu_open and not modal_open

	if not mobile_mode_enabled:
		menu_open = false
		side_menu.visible = false

	if mode_changed and neural_network != null and neural_network.has_method("set_mobile_hud_enabled"):
		neural_network.set_mobile_hud_enabled(mobile_mode_enabled)


func update_layout() -> void:
	var size: Vector2 = get_viewport().get_visible_rect().size
	var margin: float = 20.0
	var top_height: float = 84.0
	var action_size: float = clampf(size.y * 0.15, 102.0, 126.0)
	var action_y: float = size.y - action_size - margin
	var menu_width: float = minf(size.x * 0.82, 380.0)

	top_bar.position = Vector2.ZERO
	top_bar.size = Vector2(size.x, top_height)

	menu_button.position = Vector2(margin, 12.0)
	menu_button.size = Vector2(142.0, 60.0)

	ar_button.size = Vector2(minf(230.0, size.x - 190.0), 60.0)
	ar_button.position = Vector2(size.x - ar_button.size.x - margin, 12.0)

	hud_panel.position = Vector2(margin, top_height + 12.0)
	hud_panel.size = Vector2(size.x - margin * 2.0, 124.0)
	hud_label.position = Vector2(20.0, 10.0)
	hud_label.size = hud_panel.size - Vector2(40.0, 20.0)

	var side_top: float = top_height + 8.0
	var side_bottom: float = action_y - 12.0
	side_menu.position = Vector2(margin, side_top)
	side_menu.size = Vector2(menu_width, maxf(180.0, side_bottom - side_top))
	menu_scroll.position = Vector2(14.0, 16.0)
	menu_scroll.size = side_menu.size - Vector2(28.0, 32.0)
	menu_list.custom_minimum_size = Vector2(menu_scroll.size.x - 18.0, 0.0)

	minus_button.position = Vector2(margin, action_y)
	minus_button.size = Vector2(action_size, action_size)

	plus_button.position = Vector2(size.x - action_size - margin, action_y)
	plus_button.size = Vector2(action_size, action_size)

	status_toast.position = Vector2(margin + action_size + 18.0, size.y - 82.0)
	status_toast.size = Vector2(size.x - (margin + action_size + 18.0) * 2.0, 56.0)


func update_hud() -> void:
	if neural_network == null or not neural_network.has_method("get_mobile_hud_snapshot"):
		hud_label.text = "Avvia un livello dal menu."
		return

	var data: Dictionary = neural_network.get_mobile_hud_snapshot()
	var first_line: String = str(data["level"]) + "  " + str(data["difficulty"])
	var second_line: String = (
		"Target "
		+ str(data["target"])
		+ "   Output "
		+ str(data["output"])
		+ "   Err "
		+ str(data["error"])
	)
	var third_line: String = (
		"Mosse "
		+ str(data["moves"])
		+ "/"
		+ str(data["max_moves"])
		+ "   Input: "
		+ str(data["selected"])
	)

	hud_label.text = first_line + "\n" + second_line + "\n" + third_line


func toggle_menu() -> void:
	menu_open = not menu_open
	side_menu.visible = mobile_mode_enabled and menu_open
	update_mobile_mode()


func close_menu() -> void:
	menu_open = false
	side_menu.visible = false
	update_mobile_mode()


func is_blocking_modal_open() -> bool:
	return (
		neural_network != null
		and neural_network.has_method("is_blocking_mobile_modal_open")
		and bool(neural_network.is_blocking_mobile_modal_open())
	)


func _on_activate_network_pressed() -> void:
	close_menu()

	if ar_manager != null and ar_manager.has_method("activate_network"):
		var message: String = ar_manager.activate_network()
		show_toast(message)
	else:
		show_toast("AR manager non disponibile")


func _on_tutorial_pressed() -> void:
	close_menu()
	if neural_network != null and neural_network.has_method("start_guided_tutorial"):
		neural_network.start_guided_tutorial()


func _on_reset_pressed() -> void:
	close_menu()
	if neural_network != null and neural_network.has_method("reset_level"):
		neural_network.reset_level()


func _on_level_pressed(level_index: int) -> void:
	close_menu()
	if neural_network != null and neural_network.has_method("start_level"):
		neural_network.start_level(level_index)


func _on_difficulty_pressed(difficulty_name: String) -> void:
	close_menu()
	if neural_network != null and neural_network.has_method("set_difficulty"):
		neural_network.set_difficulty(difficulty_name)


func _on_editor_pressed() -> void:
	close_menu()
	if neural_network != null and neural_network.has_method("toggle_edit_panel"):
		neural_network.toggle_edit_panel()


func _on_debug_pressed() -> void:
	if neural_network != null and neural_network.has_method("toggle_debug_network"):
		var enabled: bool = neural_network.toggle_debug_network()
		show_toast("Debug attivo" if enabled else "Debug disattivo")


func _on_main_menu_pressed() -> void:
	close_menu()
	if neural_network != null and neural_network.has_method("show_tutorial_menu"):
		neural_network.show_tutorial_menu()


func _on_increase_pressed() -> void:
	if neural_network != null and neural_network.has_method("increase_selected_node"):
		if not bool(neural_network.increase_selected_node()):
			show_toast("Tocca prima un nodo INPUT")


func _on_decrease_pressed() -> void:
	if neural_network != null and neural_network.has_method("decrease_selected_node"):
		if not bool(neural_network.decrease_selected_node()):
			show_toast("Tocca prima un nodo INPUT")


func _on_touch_button_down(button: Button) -> void:
	button.modulate = Color(0.86, 0.98, 1.0, 1.0)


func _on_touch_button_up(button: Button) -> void:
	button.modulate = Color.WHITE


func _on_ar_status_changed(message: String) -> void:
	show_toast(message)


func show_toast(message: String) -> void:
	status_toast.text = message
	status_toast.modulate = Color.WHITE

	var tween: Tween = create_tween()
	tween.tween_property(status_toast, "modulate:a", 0.0, 3.0).set_delay(1.3)
