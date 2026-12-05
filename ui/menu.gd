extends Control
## ГЛАВНОЕ МЕНЮ — первый экран игры.
##
## Зачем отдельная сцена: в браузере звук стартует ТОЛЬКО после клика, поэтому первым экраном
## должно быть меню с кнопкой «Играть» (правило из задания). Здесь же «Продолжить» — прогресс
## читается из user://progress.cfg через автолоад Game.
##
## Стиль: та же клякса, что у облачков — белые кнопки с толстым чёрным контуром.

const DON_FACE := "res://Sprites/menu/don.png"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	var music := get_node_or_null(^"/root/Music")
	if music != null:
		music.call(&"play_menu")


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.07, 0.13, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 8)
	add_child(column)

	# Морда Дона — вместо логотипа.
	var face := TextureRect.new()
	face.texture = load(DON_FACE)
	face.custom_minimum_size = Vector2(150, 165)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	column.add_child(face)

	var title := Label.new()
	title.text = "ЗА КОНФЕТОЧКУ!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.35, 1.0))
	column.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "пять уровней, трупы и один очень голодный Повар"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 19)
	subtitle.add_theme_color_override("font_color", Color(0.86, 0.82, 0.9, 1.0))
	column.add_child(subtitle)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 6)
	column.add_child(spacer)

	var game := get_node_or_null(^"/root/Game")
	var best := -1
	if game != null:
		best = int(game.get(&"best_level"))

	if best > 0:
		_add_button(column, "ПРОДОЛЖИТЬ — УРОВЕНЬ %d" % (best + 1), func() -> void: _start(best))
		_add_button(column, "НАЧАТЬ С НАЧАЛА", func() -> void: _start(0))
	else:
		_add_button(column, "ИГРАТЬ", func() -> void: _start(0))

	_add_mute_button(column)

	if not OS.has_feature("web"):
		_add_button(column, "ВЫХОД", func() -> void: get_tree().quit())

	var hint := Label.new()
	hint.text = "A/D — ходьба   ·   ЛКМ — камень / бросок   ·   E — взять / положить   ·   Пробел — копьё   ·   R — заново   ·   Esc — пауза"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(900, 0)
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color(0.7, 0.66, 0.74, 1.0))
	column.add_child(hint)


func _start(from_level: int) -> void:
	var game := get_node_or_null(^"/root/Game")
	if game != null:
		game.call(&"start_campaign", from_level)


func _add_button(parent: Node, text: String, action: Callable) -> void:
	var button := _make_button(text)
	button.pressed.connect(func() -> void: Sfx.play(&"click"))
	button.pressed.connect(action)
	parent.add_child(button)


## Кнопка в стиле меню (белая клякса с чёрным контуром), без действия — его вешают снаружи.
func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(500, 54)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 25)
	button.add_theme_color_override("font_color", Color(0.06, 0.05, 0.05, 1.0))
	button.add_theme_color_override("font_hover_color", Color(0.06, 0.05, 0.05, 1.0))
	button.add_theme_color_override("font_pressed_color", Color(0.06, 0.05, 0.05, 1.0))
	button.add_theme_stylebox_override("normal", _style(Color(1, 1, 1, 1)))
	button.add_theme_stylebox_override("hover", _style(Color(1.0, 0.94, 0.72, 1.0)))
	button.add_theme_stylebox_override("pressed", _style(Color(0.92, 0.88, 0.78, 1.0)))
	button.add_theme_stylebox_override("focus", _style(Color(1, 1, 1, 1)))
	return button


func _style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color(0.05, 0.05, 0.05, 1.0)
	style.set_border_width_all(4)
	style.corner_radius_top_left = 20
	style.corner_radius_top_right = 16
	style.corner_radius_bottom_left = 18
	style.corner_radius_bottom_right = 22
	return style


## КНОПКА ЗВУКА. Надпись всегда показывает ТЕКУЩЕЕ состояние («ЗВУК: ВКЛ» / «ЗВУК: ВЫКЛ»),
## само переключение делает автолоад Settings (он же глушит шину Master и пишет settings.cfg).
## Клик играем ПОСЛЕ переключения: когда звук включают, щелчок уже слышно.
## Подписка — на МЕТОД сцены, а не на лямбду: при смене сцены Godot сам отключит сигнал и не
## будет держать ссылку на уже удалённую кнопку.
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
