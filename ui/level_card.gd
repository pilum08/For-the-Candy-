extends CanvasLayer
## КАРТОЧКА УРОВНЯ — полноэкранная заставка «УРОВЕНЬ N из 5 · название · что нового».
##
## Зачем: пять уровней выглядят одинаково (одна сцена), и игрок должен понимать, что сменилось.
## Показывается на старте уровня, сама гаснет. Ввод не перехватывает (мышь проходит насквозь),
## чтобы не мешать первым секундам.
##
## Создаёт и зовёт Game (levels/game.gd), живёт как ребёнок сцены уровня.

const CARD_FADE := 0.45
const KICKER_SIZE := 44
const BODY_SIZE := 26
const INK := Color(1.0, 0.96, 0.86, 1.0)
const ACCENT := Color(1.0, 0.86, 0.35, 1.0)

var _root: Control
var _life := 2.8
var _age := 0.0


## Показать карточку. kicker — верхняя строка, body — многострочное пояснение.
func show_card(kicker: String, body: String, seconds: float) -> void:
	_life = maxf(seconds, 0.6)
	layer = 200
	_build(kicker, body)


func _build(kicker: String, body: String) -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.03, 0.08, 0.86)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)

	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 18)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(column)

	var title := Label.new()
	title.text = kicker
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", KICKER_SIZE)
	title.add_theme_color_override("font_color", ACCENT)
	column.add_child(title)

	var text := Label.new()
	text.text = body
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_font_size_override("font_size", BODY_SIZE)
	text.add_theme_color_override("font_color", INK)
	text.custom_minimum_size = Vector2(760.0, 0.0)
	column.add_child(text)

	# Лёгкое «дыхание» всей карточки — тоже стоп-моушен, без плавных кривых.
	_root.rotation_degrees = randf_range(-0.6, 0.6)


func _process(delta: float) -> void:
	_age += delta
	if _root == null:
		return
	var alpha := 1.0
	if _age < CARD_FADE:
		alpha = _age / CARD_FADE
	elif _age > _life - CARD_FADE:
		alpha = clampf((_life - _age) / CARD_FADE, 0.0, 1.0)
	_root.modulate.a = alpha
	if _age >= _life:
		queue_free()
