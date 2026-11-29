extends CanvasLayer
## ЭКРАН ФИНАЛА — после пятого уровня: «конец» и титры, кнопка возврата в меню.
##
## Зачем отдельно от карточки уровня: финал должен быть один раз и с кнопкой, а не «ещё один
## уровень по кругу». Создаёт Game._show_victory().

const CREDITS := [
	"Спасибо, что дотащили Конфеточку.",
	"",
	"Игра: Sir_DON",
	"Код и баланс: Godot 4.7, GDScript",
	"Арт: Paint-стиль, частично сгенерирован и докручен руками",
	"Босс: Повар. Кормить трупами.",
	"",
	"Ни один труп не пострадал. Кроме всех.",
]


func _ready() -> void:
	layer = 400
	_build()


func _build() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.03, 0.08, 0.94)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)

	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 10)
	root.add_child(column)

	var title := Label.new()
	title.text = "КОНЕЦ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 72)
	title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.35, 1.0))
	column.add_child(title)

	for line in CREDITS:
		var label := Label.new()
		label.text = line
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 22)
		label.add_theme_color_override("font_color", Color(0.92, 0.9, 0.86, 1.0))
		column.add_child(label)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 16)
	column.add_child(spacer)

	var button := Button.new()
	button.text = "В МЕНЮ"
	button.custom_minimum_size = Vector2(320, 58)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 26)
	button.add_theme_color_override("font_color", Color(0.06, 0.05, 0.05, 1.0))
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 1)
	style.border_color = Color(0.05, 0.05, 0.05, 1.0)
	style.set_border_width_all(4)
	style.set_corner_radius_all(20)
	button.add_theme_stylebox_override("normal", style)
	button.add_theme_stylebox_override("hover", style)
	button.add_theme_stylebox_override("pressed", style)
	button.pressed.connect(_to_menu)
	column.add_child(button)


func _to_menu() -> void:
	var game := get_node_or_null(^"/root/Game")
	if game != null:
		game.call(&"go_to_menu")
	else:
		get_tree().change_scene_to_file("res://Menu.tscn")
