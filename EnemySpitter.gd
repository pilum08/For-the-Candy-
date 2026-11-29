extends "res://Enemy.gd"
## ХАРКУН — моб, который держит дистанцию и ПЛЮЁТ.
##
## ЧЕМ ОТЛИЧАЕТСЯ: не бежит вплотную. Держится на keep_distance, отходит, если герой подошёл,
## и раз в shoot_interval секунд кидает плевок по дуге (урон 1). Ближний бой у него тоже есть —
## но подходить к нему невыгодно, он отходит.
##
## ЦЕЛИТСЯ С ПОПРАВКОЙ НА ГРАВИТАЦИЮ: плевок летит по дуге, поэтому aim — решение
## баллистического уравнения, а не «прямо в героя».

## Пауза между плевками, с.
@export var shoot_interval: float = 2.2
## Дистанция, которую харкун старается держать, px.
@export var keep_distance: float = 380.0
## Сцена плевка.
@export var projectile_scene: PackedScene = preload("res://SpitProjectile.tscn")
## Скорость плевка и гравитация — те же числа, что в spit_projectile.tres (для прицела).
@export var projectile_speed: float = 620.0
@export var projectile_gravity: float = 900.0

var _shoot_timer: float = 0.0
var _face_timer: float = 0.0


## Чуть медленнее и не хрупче обычного: у него дальний бой.
func _apply_level_scaling() -> void:
	super._apply_level_scaling()
	speed *= 0.9


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_tick_face(delta)
	if _state == State.DEAD:
		return
	_shoot_timer = maxf(_shoot_timer - delta, 0.0)
	if _shoot_timer > 0.0:
		return
	var goal := get_tree().get_first_node_in_group(target_group) as Node2D
	if goal == null:
		return
	_shoot_timer = shoot_interval
	_shoot_at(goal)


## Замах лицом, потом плевок.
func _shoot_at(goal: Node2D) -> void:
	if projectile_scene == null:
		return
	visual.set_attack_face()
	_face_timer = attack_anim_time
	var from: Vector2 = global_position + Vector2(0.0, -90.0)
	var to: Vector2 = goal.global_position + Vector2(0.0, -100.0)
	var dir := _ballistic_dir(from, to, projectile_speed, projectile_gravity)
	if dir == Vector2.ZERO:
		return
	var shot := projectile_scene.instantiate()
	get_tree().current_scene.add_child(shot)
	shot.global_position = from
	shot.launch(dir)


func _tick_face(delta: float) -> void:
	if _face_timer <= 0.0:
		return
	_face_timer = maxf(_face_timer - delta, 0.0)
	if _face_timer <= 0.0:
		visual.reset_face()


## Низкая дуга до точки to. Нет решения (далеко) — прямая на цель.
func _ballistic_dir(from: Vector2, to: Vector2, v: float, g: float) -> Vector2:
	var dx := to.x - from.x
	var dy_up := -(to.y - from.y)
	var adx := absf(dx)
	if adx < 1.0:
		return (to - from).normalized()
	var v2 := v * v
	var disc := v2 * v2 - g * (g * adx * adx + 2.0 * dy_up * v2)
	if disc < 0.0:
		return (to - from).normalized()
	var tan := (v2 - sqrt(disc)) / (g * adx)
	return Vector2(signf(dx), -tan).normalized()
