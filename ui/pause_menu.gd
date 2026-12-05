extends CanvasLayer
## ПАУЗА НА ESC + ГРОМКОСТЬ (автолоад Pause).
##
## Зачем отдельным узлом: пауза должна работать поверх любой сцены и переживать перезагрузку
## уровня. Когда `get_tree().paused = true`, обычные узлы (герой, мобы, физика) замирают, а этот
## узел живёт: у него process_mode = ALWAYS, иначе он не увидит ни клавиш, ни ползунка.
##
## ЧТО УМЕЕТ: Esc — пауза/продолжить, R — начать уровень заново, ползунок громкости,
## кнопка «В меню». Громкость хранит и применяет Game (user://progress.cfg).

const FONT_TITLE := 56
const FONT_HINT := 24

var _root: Control
var _volume: HSlider


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 300
	set_process_unhandled_input(true)   # без этого CanvasLayer не ловит клавиши
	_build()
	visible = false


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.03, 0.08, 0.78)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)

	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 12)
	_root.add_child(column)

	var title := Label.new()
	title.text = "ПАУЗА"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", FONT_TITLE)
	title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.35, 1.0))
	column.add_child(title)

	var volume_label := Label.new()
	volume_label.text = "Громкость"
	volume_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	volume_label.add_theme_font_size_override("font_size", FONT_HINT)
	volume_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.86, 1.0))
	column.add_child(volume_label)

	_volume = HSlider.new()
	_volume.min_value = 0.0
	_volume.max_value = 1.0
	_volume.step = 0.05
	_volume.custom_minimum_size = Vector2(320, 28)
	_volume.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var game := get_node_or_null(^"/root/Game")
	_volume.value = float(game.get(&"volume")) if game != null else 0.8
	_volume.value_changed.connect(_on_volume_changed)
	column.add_child(_volume)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	column.add_child(spacer)

	_add_mute_button(column)
	_add_button(column, "В МЕНЮ", _to_menu)
	_add_button(column, "ЗАНОВО (R)", _restart)

	var hint := Label.new()
	hint.text = "Esc — продолжить"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", FONT_HINT)
	hint.add_theme_color_override("font_color", Color(0.78, 0.74, 0.8, 1.0))
	column.add_child(hint)


func _add_button(parent: Node, text: String, action: Callable) -> void:
	var button := _make_button(text)
	button.pressed.connect(func() -> void: Sfx.play(&"click"))
	button.pressed.connect(action)
	parent.add_child(button)


## Кнопка в стиле игры: белая клякса с толстым чёрным контуром (StyleBoxFlat).
func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(320, 52)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 24)
	button.add_theme_color_override("font_color", Color(0.06, 0.05, 0.05, 1.0))
	button.add_theme_color_override("font_hover_color", Color(0.06, 0.05, 0.05, 1.0))
	button.add_theme_color_override("font_pressed_color", Color(0.06, 0.05, 0.05, 1.0))
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 1)
	style.border_color = Color(0.05, 0.05, 0.05, 1.0)
	style.set_border_width_all(4)
	style.set_corner_radius_all(18)
	button.add_theme_stylebox_override("normal", style)
	button.add_theme_stylebox_override("hover", style)
	button.add_theme_stylebox_override("pressed", style)
	return button


## КНОПКА ЗВУКА — та же, что в главном меню: надпись показывает ТЕКУЩЕЕ состояние,
## переключение делает автолоад Settings (глушит шину Master и пишет user://settings.cfg).
var _mute_button: Button = null


func _add_mute_button(parent: Node) -> void:
	_mute_button = _make_button("ЗВУК: ВКЛ")
	_sync_mute_button()
	var settings := get_node_or_null(^"/root/Settings")
	if settings != null:
		settings.connect(&"mute_changed", _on_mute_changed)
	_mute_button.pressed.connect(_on_mute_pressed)
	parent.add_child(_mute_button)


func _on_mute_pressed() -> void:
	var settings := get_node_or_null(^"/root/Settings")
	if settings != null:
		settings.call(&"toggle")
	_sync_mute_button()
	Sfx.play(&"click")


func _on_mute_changed(_muted: bool) -> void:
	_sync_mute_button()


func _sync_mute_button() -> void:
	if _mute_button == null or not is_instance_valid(_mute_button):
		return
	var settings := get_node_or_null(^"/root/Settings")
	_mute_button.text = String(settings.call(&"mute_button_text")) if settings != null else "ЗВУК: ВКЛ"


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		_toggle()
		get_viewport().set_input_as_handled()
		return
	if not get_tree().paused:
		return
	if event.is_action_pressed(&"restart"):
		_restart()
		get_viewport().set_input_as_handled()


func _toggle() -> void:
	var paused := not get_tree().paused
	get_tree().paused = paused
	visible = paused


func _restart() -> void:
	get_tree().paused = false
	visible = false
	var game := get_node_or_null(^"/root/Game")
	if game != null:
		game.call(&"restart_level")
	elif get_tree().current_scene != null:
		get_tree().reload_current_scene()


func _to_menu() -> void:
	get_tree().paused = false
	visible = false
	var game := get_node_or_null(^"/root/Game")
	if game != null:
		game.call(&"go_to_menu")


func _on_volume_changed(value: float) -> void:
	var game := get_node_or_null(^"/root/Game")
	if game != null:
		game.call(&"set_volume", value)
