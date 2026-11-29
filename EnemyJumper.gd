extends "res://Enemy.gd"
## ПРЫГУН («Кузя») — моб, который не идёт, а СКАЧЕТ.
##
## ЧЕМ ОТЛИЧАЕТСЯ: раз в jump_interval секунд отталкивается от земли в сторону героя. Пока летит —
## его не остановить, зато между прыжками он почти стоит. Игрок читает ритм и расстреливает его
## в паузе. Живёт в воздухе больше остальных, поэтому и бьёт «с неба».
##
## ЧТО НАСЛЕДУЕТ: удар касанием, урон, смерть, труп (Enemy.gd) — переопределено только движение.

## Пауза между прыжками, с.
@export var jump_interval: float = 1.35
## Горизонтальная скорость прыжка, px/с.
@export var jump_speed: float = 300.0
## Сила толчка вверх, px/с.
@export var jump_force: float = 620.0
## Прыгать ли в сторону героя (иначе просто подпрыгивает на месте).
@export var jump_to_player: bool = true

var _jump_timer: float = 0.0


## Хрупкий и шустрый: одно попадание камнем, но бегает быстрее жёлтого.
func _apply_level_scaling() -> void:
	super._apply_level_scaling()
	max_hp *= 0.5
	speed *= 1.15


func _move(delta: float) -> void:
	if not is_on_floor():
		velocity.y = minf(velocity.y + gravity * delta, 2000.0)
	_jump_timer = maxf(_jump_timer - delta, 0.0)

	if is_on_floor() and _jump_timer <= 0.0:
		_jump_timer = jump_interval
		var goal := get_tree().get_first_node_in_group(target_group) as Node2D
		var dir := 1.0
		if jump_to_player and goal != null:
			dir = signf(goal.global_position.x - global_position.x)
			if absf(goal.global_position.x - global_position.x) > TURN_DEAD_ZONE:
				_look = 1 if dir > 0.0 else -1
				_apply_enemy_scale()
		velocity.x = dir * jump_speed
		velocity.y = -jump_force
	elif is_on_floor():
		# Приземлился и ждёт следующего прыжка: гасим инерцию, чтобы не «катился».
		velocity.x = move_toward(velocity.x, 0.0, speed * 6.0 * delta)

	move_and_slide()
