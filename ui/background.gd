extends ParallaxBackground
## ФОН УРОВНЯ: небо по уровню, руины на горизонте, дым и «ядерные грибы».
##
## ПОРЯДОК СЛОЁВ (от дальнего к ближнему) — он же порядок детей, поэтому руины и дым
## ПЕРЕСТАВЛЯЮТСЯ в начало, а не просто добавляются:
##   SkyLayer    — небо уровня (у каждого своя картинка sky_L<id>.png);
##   RuinsLayer  — силуэты разрушенных средневековых зданий (motion 0.08);
##   SmokeLayer  — дым над руинами (motion 0.12);
##   MountLayer  — «ядерные грибы» (motion 0.15).
##
## ПО ВЕРТИКАЛИ ВСЕ СЛОИ, КРОМЕ НЕБА, ИДУТ С МИРОМ (motion_scale.y = 1): иначе в высоком окне
## земля уезжает вниз быстрее фона и грибы/руины отрываются от горизонта.

const RUINS := "res://Sprites/background/ruins.png"
const SMOKE_PATTERN := "res://Sprites/background/smoke_%d.png"
const SMOKE_FRAMES := 6
const RUINS_W := 2048.0
const RUINS_H := 420.0
## Руины — дальний слой, поэтому мельче: 0.55 от исходника.
const RUINS_SCALE := 0.7
## Насколько низ руин уходит под землю (чтобы не было щели на стыке).
const RUINS_SINK := 6.0

## Столбы дыма: координаты уже в масштабе руин (x башен * RUINS_SCALE), y — над их верхушками.
const SMOKE_SPOTS := [
	Vector2(154.0, -300.0),
	Vector2(483.0, -260.0),
	Vector2(868.0, -316.0),
]


func _ready() -> void:
	_apply_level_sky()
	_add_ruins()
	_add_smoke()


## Небо и оттенок гор — по паспорту текущего уровня.
func _apply_level_sky() -> void:
	var game := get_node_or_null(^"/root/Game")
	if game == null:
		return
	var data: LevelData = game.call(&"current")
	if data == null:
		return

	var sky := get_node_or_null(^"SkyLayer/SkySprite") as Sprite2D
	var path := "res://Sprites/background/sky_L%d.png" % data.id
	if sky != null and ResourceLoader.exists(path):
		sky.texture = load(path)

	var mount := get_node_or_null(^"MountLayer/MountSprite") as Sprite2D
	if mount != null:
		mount.modulate = data.mount_tint


## Дальний слой: силуэты разрушенных зданий. Уменьшены, стоят на линии земли, низ в грунте.
func _add_ruins() -> void:
	if not ResourceLoader.exists(RUINS):
		return
	var layer := ParallaxLayer.new()
	layer.name = "RuinsLayer"
	var w := RUINS_W * RUINS_SCALE
	var h := RUINS_H * RUINS_SCALE
	# 0.42 — руины едут быстрее грибов (0.15), то есть стоят БЛИЖЕ к игроку.
	layer.motion_scale = Vector2(0.42, 1.0)
	layer.motion_mirroring = Vector2(w, 0.0)
	add_child(layer)
	move_child(layer, 1)   # сразу после неба: грибы должны быть ПЕРЕД руинами

	var sprite := Sprite2D.new()
	sprite.name = "Ruins"
	sprite.texture = load(RUINS)
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2(RUINS_SCALE, RUINS_SCALE)
	sprite.position = Vector2(0.0, RUINS_SINK - h)
	sprite.z_index = -4   # ближе грибов (-5): руины теперь передний план фона
	var material := ShaderMaterial.new()
	material.shader = load("res://ui/ruins_fade.gdshader")
	sprite.material = material
	layer.add_child(sprite)


## Дым: три столба, у каждого свой темп — кадры не совпадают и фон «дышит».
func _add_smoke() -> void:
	var frames := SpriteFrames.new()
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")
	frames.add_animation(&"smoke")
	frames.set_animation_speed(&"smoke", 7.0)
	frames.set_animation_loop(&"smoke", true)
	for i in SMOKE_FRAMES:
		var path := SMOKE_PATTERN % i
		if not ResourceLoader.exists(path):
			return
		frames.add_frame(&"smoke", load(path))

	var layer := ParallaxLayer.new()
	layer.name = "SmokeLayer"
	layer.motion_scale = Vector2(0.42, 1.0)   # как у руин: столбы должны стоять на башнях

	layer.motion_mirroring = Vector2(RUINS_W * RUINS_SCALE, 0.0)
	add_child(layer)

	for i in SMOKE_SPOTS.size():
		var smoke := AnimatedSprite2D.new()
		smoke.name = "Smoke%d" % i
		smoke.sprite_frames = frames
		smoke.animation = &"smoke"
		smoke.centered = true
		smoke.scale = Vector2(2.6, 2.6)
		smoke.modulate = Color(1.0, 1.0, 1.0, 0.45)   # прозрачнее
		smoke.z_index = -6   # между руинами и грибами
		smoke.position = SMOKE_SPOTS[i]
		# В 5 раз медленнее, чем было (0.75 / 0.97 / 1.19 → 0.15 / 0.194 / 0.238).
		smoke.speed_scale = (0.75 + float(i) * 0.22) / 5.0
		smoke.frame = i * 2   # чтобы столбы не мигали в такт
		layer.add_child(smoke)
		smoke.play(&"smoke")
