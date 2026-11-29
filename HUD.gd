extends CanvasLayer
## HUD героя: сердечки HP в левом нижнем углу. Пока рисуются программно (без картинок):
## текстура сердечка строится один раз через Image и раздаётся спрайтам.
##
## Связь: Player сам находит этот узел по группе "hud" и вешает его метод on_hp_changed
## на свой сигнал hp_changed (см. Player._connect_hud) — HUD никого не ищет сам.

## Сторона картинки сердечка (квадрат, px), отступ от левого низа экрана и шаг сердечек.
const HEART_PX: int = 24
const SCREEN_MARGIN: float = 50.0
const HEART_STEP: float = 30.0

@onready var hearts: Node2D = $Hearts

var _heart_texture: Texture2D = null


func _ready() -> void:
	_heart_texture = _make_heart_texture()
	_layout()
	get_viewport().size_changed.connect(_layout)


## Принять новое HP и перерисовать сердечки (зовёт Player через сигнал hp_changed).
func on_hp_changed(new_hp: int) -> void:
	_update_hearts(new_hp)


## Перерисовать ряд: снести прежние сердечки и поставить new_hp штук с шагом HEART_STEP.
func _update_hearts(new_hp: int) -> void:
	for child in hearts.get_children():
		child.queue_free()
	for i in maxi(new_hp, 0):
		var heart := Sprite2D.new()
		heart.texture = _heart_texture
		heart.centered = true
		heart.position = Vector2(i * HEART_STEP, 0.0)
		hearts.add_child(heart)


## Поставить ряд в левый нижний угол: позиция зависит от размера окна (высота вьюпорта).
func _layout() -> void:
	hearts.position = Vector2(SCREEN_MARGIN, get_viewport().get_visible_rect().size.y - SCREEN_MARGIN)


## Программное сердечко: пиксели внутри неявной кривой (x2+y2-1) в кубе минус x2*y3 <= 0.
## Ось Y картинки смотрит вниз, поэтому у формулы переворачиваем y.
func _make_heart_texture() -> Texture2D:
	var img := Image.create_empty(HEART_PX, HEART_PX, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var r := HEART_PX / 2.0
	var col := Color(0.85, 0.1, 0.12)
	for y in HEART_PX:
		for x in HEART_PX:
			var px := (x + 0.5 - r) / r
			var py := (r - (y + 0.5)) / r
			var a := px * px + py * py - 1.0
			if a * a * a - px * px * py * py * py <= 0.0:
				img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)