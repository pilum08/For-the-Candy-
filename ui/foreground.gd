extends Node
## ЗЕМЛЯ НА ПЕРВОМ ПЛАНЕ — вариант 2: быстрый слой с маской под яму.
##
## Что это: полоса травы и земли, которая едет ПОВЕРХ мира и БЫСТРЕЕ его (motion_scale.x = 1.35),
## поэтому кажется ближе к камере. По вертикали слой идёт вместе с миром (motion_scale.y = 1),
## иначе трава отрывается от линии земли.
##
## ГЛАВНОЕ: слой проходит и над ямой — а яму игрок обязан видеть. Поэтому у материала шейдер
## ui/foreground_mask.gdshader, которому каждый кадр передаются ЭКРАННЫЕ координаты ямы; там,
## где яма, полоса вырезается с мягкими краями.
##
## ГДЕ ЖИВЁТ: LevelController создаёт этот узел на старте уровня (main.tscn не трогаем).

const STRIP := "res://Sprites/background/foreground.png"
const MASK_SHADER := "res://ui/foreground_mask.gdshader"
const STRIP_W := 2048.0
## Насколько быстрее мира едет передний план.
const SPEED := 1.35
## Линия травы в картинке полосы (сверху 46 px прозрачные).
const GRASS_LINE := 46.0

var _sprite: Sprite2D
var _material: ShaderMaterial
var _pit_half: float = 0.0
var _pit_x: float = 0.0


func _ready() -> void:
	var bg := ParallaxBackground.new()
	bg.name = "Foreground"
	bg.layer = 0
	add_child(bg)

	var layer := ParallaxLayer.new()
	layer.name = "FrontLayer"
	# По X быстрее мира, по Y — как мир: трава стоит на линии земли.
	layer.motion_scale = Vector2(SPEED, 1.0)
	layer.motion_mirroring = Vector2(STRIP_W, 0.0)
	bg.add_child(layer)

	_sprite = Sprite2D.new()
	_sprite.name = "Grass"
	_sprite.texture = load(STRIP)
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Ставим так, чтобы линия травы (46 px от верха картинки) легла на мировую y = 0.
	_sprite.position = Vector2(0.0, -GRASS_LINE)
	_material = ShaderMaterial.new()
	_material.shader = load(MASK_SHADER)
	_sprite.material = _material
	layer.add_child(_sprite)


func _process(_delta: float) -> void:
	_update_mask()


## Передать шейдеру, где на экране яма. Яма одна (группа "pits"), её ширина — pit_width.
func _update_mask() -> void:
	if _material == null:
		return
	var pit := get_tree().get_first_node_in_group(&"pits") as Node2D
	if pit == null:
		_material.set_shader_parameter("pit_left", -10000.0)
		_material.set_shader_parameter("pit_right", -10000.0)
		return
	var half := float(pit.get(&"pit_width")) * 0.5
	var xform := get_viewport().get_canvas_transform()
	var left: float = (xform * (pit.global_position + Vector2(-half, 0.0))).x
	var right: float = (xform * (pit.global_position + Vector2(half, 0.0))).x
	_material.set_shader_parameter("pit_left", left)
	_material.set_shader_parameter("pit_right", right)
