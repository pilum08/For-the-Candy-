extends CanvasLayer
## ПАУЗА НА ESC (автолоад Pause).
##
## Зачем отдельным узлом: пауза должна работать поверх любой сцены и переживать перезагрузку
## уровня. Когда `get_tree().paused = true`, обычные узлы (герой, мобы, физика) замирают, а этот
## узел живёт: у него process_mode = ALWAYS, иначе он не увидит нажатий.
##
## ЧТО УМЕЕТ: Esc — пауза/продолжить, R на паузе — начать уровень заново.
## Громкость и настройки — этап 6, сюда они просто допишутся.

const FONT_TITLE := 56
const FONT_HINT := 26

var _root: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process_unhandled_input(true)   # без этого CanvasLayer не ловит клавиши
	layer = 300
	_build()
	visible = false


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.03, 0.08, 0.72)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)

	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 16)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(column)

	var title := Label.new()
	title.text = "ПАУЗА"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", FONT_TITLE)
	title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.35, 1.0))
	column.add_child(title)

	for line in ["Esc — продолжить", "R — начать заново"]:
		var label := Label.new()
		label.text = line
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", FONT_HINT)
		label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.86, 1.0))
		column.add_child(label)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		_toggle()
		get_viewport().set_input_as_handled()
		return
	if not get_tree().paused:
		return
	if event.is_action_pressed(&"restart"):
		# На паузе R работает отсюда: LevelController в паузе не получает ввод.
		get_tree().paused = false
		visible = false
		if get_tree().current_scene != null:
			get_tree().reload_current_scene()
		get_viewport().set_input_as_handled()


func _toggle() -> void:
	var paused := not get_tree().paused
	get_tree().paused = paused
	visible = paused
