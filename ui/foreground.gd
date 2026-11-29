extends Node
## ЗЕМЛЯ НА ПЕРВОМ ПЛАНЕ (этап 6, доп. правка).
##
## Что это: полоса земли с травой и камешками, которая едет ПОВЕРХ мира и БЫСТРЕЕ его —
## классический передний план. Она даёт глубину и закрывает нижнюю кромку экрана.
##
## Как сделано: ParallaxBackground в слое 0 (мир тоже 0, но слой рисуется последним), внутри
## ParallaxLayer с motion_scale = (1.35, 0): по X смещение в 1.35 раза больше камеры, по Y слой
## стоит на экране. motion_mirroring повторяет картинку вбок — стыка нет.
##
## ДВА БАГА, КОТОРЫЕ ЗДЕСЬ ПОЧИНЕНЫ:
##   1) полоса была привязана к фиксированной высоте 648 — в окне выше базового уезжала на
##      середину и закрывала героя с головой;
##   2) полоса закрывала ЯМУ, которую игрок обязан видеть (она ведь тоже ниже линии земли).
## Поэтому верх полосы считается от камеры: он всегда НИЖЕ дна ямы, а не «где-то на экране».
##
## ГДЕ ЖИВЁТ: LevelController создаёт этот узел на старте уровня (main.tscn не трогаем).

const STRIP := "res://Sprites/background/foreground.png"
const STRIP_W := 2048.0
## Высота картинки полосы, px (Sprites/background/foreground.png = 2048x250).
const STRIP_H := 250.0
## Насколько быстрее мира едет передний план (1.0 — как мир, 1.35 — заметно ближе).
const SPEED := 1.35
## Мировая Y, ниже которой полосе можно начинаться: дно ямы + запас (яма 110 глубиной).
const SAFE_WORLD_Y := 126.0
## Запас снизу, чтобы не было щели при ресайзе.
const BOTTOM_OVERLAP := 30.0

var _sprite: Sprite2D


func _ready() -> void:
	var bg := ParallaxBackground.new()
	bg.name = "Foreground"
	bg.layer = 0
	add_child(bg)

	var layer := ParallaxLayer.new()
	layer.name = "FrontLayer"
	layer.motion_scale = Vector2(SPEED, 0.0)
	layer.motion_mirroring = Vector2(STRIP_W, 0.0)
	bg.add_child(layer)

	_sprite = Sprite2D.new()
	_sprite.name = "Ground"
	_sprite.texture = load(STRIP)
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.add_child(_sprite)

	_update_y()
	get_viewport().size_changed.connect(_update_y)


func _process(_delta: float) -> void:
	_update_y()


## Верх полосы = экранная Y точки «дно ямы» (но не выше, чем нужно, чтобы закрыть низ экрана).
func _update_y() -> void:
	if _sprite == null:
		return
	var viewport := get_viewport()
	if viewport == null:
		return
	var height := viewport.get_visible_rect().size.y
	# Где на экране находится мировая точка ниже дна ямы.
	var screen_point: Vector2 = viewport.get_canvas_transform() * Vector2(0.0, SAFE_WORLD_Y)
	var by_bottom := height - STRIP_H + BOTTOM_OVERLAP
	_sprite.position.y = maxf(screen_point.y, by_bottom)
