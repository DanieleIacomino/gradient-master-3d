extends Label

func _ready() -> void:
	text = "+\nLOCK"
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	size = Vector2(80, 48)
	add_theme_font_size_override("font_size", 18)
	add_theme_color_override("font_color", Color(0.2, 0.9, 1.0))

func _process(delta: float) -> void:
	var viewport_size := get_viewport_rect().size
	position = viewport_size * 0.5 - size * 0.5
