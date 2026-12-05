extends CanvasLayer
## ЭКРАННЫЕ КНОПКИ ДЛЯ ТЕЛЕФОНА — автолоад TouchHUD.
##
## Зачем автолоад: кнопки нужны и в уровне, и после перезагрузки сцены (рестарт/смерть), а
## собирать их в main.tscn пришлось бы заново на каждой сцене. Здесь они живут сами.
##
## ЧТО ПОКАЗЫВАЕТ: внизу слева — ходьба, внизу справа — «взять/положить» (E) и удар копьём
## (Пробел), в правом верхнем углу — «заново» (R). Все полупрозрачные (modulate.a = 0.5) и
## крупные: палец должен попадать без прицела.
##
## ГДЕ ВКЛЮЧАЕТСЯ: только на мобильном вебе и в мобильной сборке (OS.has_feature). На ПК слой
## скрыт; для отладки на ПК есть аргумент --touch.
##
## ПОЧЕМУ НЕ РЕАГИРУЕТ НА «НАЖАТИЕ ЭКРАНА»: с включённой эмуляцией мыши касание кнопки выглядит
## для игры как нажатие ЛКМ, то есть как бросок. Player._tick_combat спрашивает у этого слоя
## is_pointer_on_controls() и не стреляет/не бросает, пока палец на кнопке.

## Размер картинки кнопки, px (файлы 128×128, но на экране чуть меньше).
const ICON_SIZE := 128.0
## Отступ от краёв экрана.
const MARGIN := 24.0
## Расстояние между кнопками в ряду.
const SPACING := 16.0
## Радиус зоны нажатия и зоны «палец на кнопке».
const TOUCH_RADIUS := 62.0

var _left: TouchScreenButton
var _right: TouchScreenButton
var _action: TouchScreenButton
var _spear: TouchScreenButton
var _restart: TouchScreenButton
var _buttons: Array[TouchScreenButton] = []


func _ready() -> void:
	layer = 90                      # ниже паузы (300) и меню, выше самого мира
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	visible = false


func _process(_delta: float) -> void:
	# Кнопки нужны только на телефоне и только там, где есть герой: в меню они мешают.
	visible = _is_touch_device() and get_tree().get_first_node_in_group(&"player") != null
	if visible:
		_update_layout()


## Палец (или курсор) сейчас на одной из кнопок? Спрашивает Player перед выстрелом/броском.
func is_pointer_on_controls() -> bool:
	if not visible:
		return false
	var point := get_viewport().get_mouse_position()
	for button in _buttons:
		if not is_instance_valid(button):
			continue
		var center := button.position + Vector2(ICON_SIZE * 0.5, ICON_SIZE * 0.5)
		if point.distance_to(center) <= TOUCH_RADIUS:
			return true
	return false


## Мобильное устройство или отладка на ПК (--touch).
func _is_touch_device() -> bool:
	if OS.get_cmdline_user_args().has("--touch"):
		return true
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


func _build() -> void:
	_left = _make_button("left", &"move_left")
	_right = _make_button("right", &"move_right")
	_action = _make_button("action", &"interact")
	_spear = _make_button("spear", &"spear")
	_restart = _make_button("restart", &"restart")


## Кнопка: картинка с чёрной обводкой, привязка к действию из InputMap, полупрозрачность.
func _make_button(icon: String, action: StringName) -> TouchScreenButton:
	var button := TouchScreenButton.new()
	button.name = "Touch_%s" % icon
	button.texture_normal = load("res://Sprites/ui/touch_%s.png" % icon)
	button.texture_pressed = load("res://Sprites/ui/touch_%s_pressed.png" % icon)
	button.action = action
	button.modulate = Color(1.0, 1.0, 1.0, 0.5)   # полупрозрачные: не заслоняют игру
	button.z_index = 100
	var shape := CircleShape2D.new()
	shape.radius = TOUCH_RADIUS
	button.shape = shape
	add_child(button)
	_buttons.append(button)
	return button


## Раскладка по фактическому размеру экрана (телефон в браузере бывает любой).
## TouchScreenButton рисует картинку от ЛЕВОГО ВЕРХНЕГО угла, поэтому считаем от углов.
func _update_layout() -> void:
	var size := get_viewport().get_visible_rect().size
	var row_y := size.y - ICON_SIZE - MARGIN

	_left.position = Vector2(MARGIN, row_y)
	_right.position = Vector2(MARGIN + ICON_SIZE + SPACING, row_y)

	_spear.position = Vector2(size.x - ICON_SIZE - MARGIN, row_y)
	_action.position = Vector2(size.x - ICON_SIZE * 2.0 - MARGIN - SPACING, row_y)

	_restart.position = Vector2(size.x - ICON_SIZE - MARGIN, MARGIN)
