extends Node2D
## ОБЛАЧКО С ТЕКСТОМ над головой — «нарисовано в Paint»: белая клякса, кривой чёрный контур,
## лёгкий наклон, хвостик вниз. Появляется, висит life секунд и растворяется.
##
## СОЗДАЁТ не сама себя: см. ui/hint_director.gd (автолоад Hints). Живёт в мире (Node2D),
## поэтому едет вместе с камерой и не отрывается от головы.
##
## ПОЧЕМУ Control внутри Node2D: PanelContainer сам считает размер под текст, а нам остаётся
## поставить его над точкой. Так не надо вручную мерить шрифт.

const FONT_SIZE := 26
const MAX_TEXT_WIDTH := 430.0
## Высота хвостика от низа облачка до точки привязки, px.
const TAIL_HEIGHT := 34.0
## Отступ текста внутри облачка, px.
const PAD := 20.0

var _panel: PanelContainer
var _label: Label
var _tail_back: Polygon2D
var _tail_front: Polygon2D
var _life := 4.5
var _age := 0.0


## Показать текст над точкой world_anchor. life — сколько секунд висит.
func setup(text: String, world_anchor: Vector2, life: float = 4.5) -> void:
	_life = life
	_age = 0.0
	global_position = world_anchor
	z_index = 1000
	_build(text)


func _build(text: String) -> void:
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _make_style())
	_panel.rotation_degrees = randf_range(-2.0, 2.0)   # кривизна «от руки»
	add_child(_panel)

	_label = Label.new()
	_label.text = text
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size = Vector2(minf(MAX_TEXT_WIDTH, 60.0 + text.length() * 13.0), 0.0)
	_label.add_theme_font_size_override("font_size", FONT_SIZE)
	_label.add_theme_color_override("font_color", Color(0.06, 0.05, 0.05, 1.0))
	_panel.add_child(_label)

	# Хвостик: сзади чёрный (контур), спереди белый (заливка) — так он выглядит «обведённым».
	_tail_back = Polygon2D.new()
	_tail_back.color = Color(0.05, 0.05, 0.05, 1.0)
	add_child(_tail_back)
	_tail_front = Polygon2D.new()
	_tail_front.color = Color(1.0, 1.0, 1.0, 1.0)
	add_child(_tail_front)


func _make_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1.0, 1.0, 1.0, 1.0)
	style.border_color = Color(0.05, 0.05, 0.05, 1.0)
	style.set_border_width_all(4)
	# Углы нарочно разные: облачко должно быть кривым.
	style.corner_radius_top_left = 24
	style.corner_radius_top_right = 18
	style.corner_radius_bottom_left = 20
	style.corner_radius_bottom_right = 26
	style.content_margin_left = PAD
	style.content_margin_right = PAD
	style.content_margin_top = PAD * 0.6
	style.content_margin_bottom = PAD * 0.6
	return style


func _process(delta: float) -> void:
	_age += delta
	_layout()
	var fade := 1.0
	if _age > _life - 0.35:
		fade = clampf((_life - _age) / 0.35, 0.0, 1.0)
	if _age < 0.12:
		fade = minf(fade, _age / 0.12)   # мягкое появление
	modulate.a = fade
	if _age >= _life:
		queue_free()


## Поставить облачко так, чтобы хвостик смотрел в точку привязки (она = position узла).
func _layout() -> void:
	if _panel == null:
		return
	var size := _panel.size
	_panel.position = Vector2(-size.x * 0.5, -size.y - TAIL_HEIGHT)
	var bottom := -TAIL_HEIGHT + 2.0
	# Чёрный контур хвостика чуть шире белого.
	_tail_back.polygon = PackedVector2Array([
		Vector2(-17.0, bottom), Vector2(19.0, bottom), Vector2(-4.0, 2.0)])
	_tail_front.polygon = PackedVector2Array([
		Vector2(-11.0, bottom - 1.0), Vector2(13.0, bottom - 1.0), Vector2(-3.0, 8.0)])
