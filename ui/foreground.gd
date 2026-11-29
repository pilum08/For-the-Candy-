extends Node
## ЗЕМЛЯ НА ПЕРВОМ ПЛАНЕ (этап 6, доп. правка).
##
## Что это: полоса земли с травой и камешками, которая едет ПОВЕРХ мира и БЫСТРЕЕ его —
## классический передний план. Она закрывает нижнюю кромку экрана и ноги героя, поэтому уровень
## читается «в глубину», а не как плоская картинка.
##
## Как сделано: ParallaxBackground в слое 0 (мир тоже 0, но слой рисуется последним), внутри
## ParallaxLayer с motion_scale.x = 1.35 — то есть смещение в 1.35 раза больше смещения камеры.
## motion_scale.y = 0 держит полосу на одном месте экрана, motion_mirroring повторяет её вбок.
##
## ГДЕ ЖИВЁТ: LevelController создаёт этот узел на старте уровня (main.tscn не трогаем).

const STRIP := "res://Sprites/background/foreground.png"
const STRIP_W := 2048.0
## Насколько быстрее мира едет передний план (1.0 — как мир, 1.35 — заметно ближе).
const SPEED := 1.35
## Где полоса стоит по вертикали (логические пиксели экрана 1152x648).
const TOP_Y := 438.0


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

	var sprite := Sprite2D.new()
	sprite.name = "Ground"
	sprite.texture = load(STRIP)
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position = Vector2(0.0, TOP_Y)
	layer.add_child(sprite)
