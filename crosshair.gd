extends Label

func _ready() -> void:
	text = "+"
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	size = Vector2(50, 30)

func _process(delta: float) -> void:
	var viewport_size := get_viewport_rect().size
	position = viewport_size * 0.5 - size * 0.5
