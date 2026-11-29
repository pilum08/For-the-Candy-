extends ParallaxBackground
## ФОН УРОВНЯ (этап 6): у каждого уровня своё небо и свой оттенок гор.
##
## Небо — отдельная картинка res://Sprites/background/sky_L<id>.png (пять штук, сгенерированы
## в том же плоском стиле). Горы — тот же рисунок, что и раньше, но тонированный под уровень
## (LevelData.mount_tint): так пять фонов выглядят по-разному без пяти наборов параллакса.
##
## Сцена параллакса живёт внутри main.tscn, поэтому скрипт просто читает текущий уровень.

func _ready() -> void:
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
