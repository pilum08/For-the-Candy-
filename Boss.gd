extends StaticBody2D
## БОСС «ПОВАР» — финальный враг пятого уровня.
##
## ГЛАВНОЕ: его НЕЛЬЗЯ просто расстрелять. Камни и даже ядро пушки отскакивают от туши, пока
## он не подставит спину. А подставляет он её только за ЕДУ — то есть за трупы:
##
##   ФАЗА 1 (3 HP): брось труп в миску → повар наклоняется жевать (4 с) → бей в спину.
##   ФАЗА 2 (2 HP): то же, но он злее: котелки летят чаще, мобы приходят чаще.
##   ФАЗА 3 (1 HP): в миску надо ДВА трупа сразу — по одному он их выхватывает и съедает.
##
## Плюс он швыряет котелки (урон 1) и подзывает мобов, так что трупы под ногами не переводятся.
##
## ЧЕМ НЕ ЯВЛЯЕТСЯ: не «мешок с HP». Урон проходит ТОЛЬКО в окно уязвимости, и всегда ровно 1.
## Промазал окно — ешь следующий труп.
##
## ГДЕ ЖИВЁТ: спавнит LevelController на уровне с has_boss (пятый), вместо башни. Смерть босса
## зовёт LevelController.win() — это и есть победа на уровне.

## Босс побеждён.
signal died

const ART_SCALE := 0.33
const BODY_SIZE := Vector2(720.0, 900.0)
const HEAD_SIZE := Vector2(420.0, 360.0)
const FACE_SIZE := Vector2(300.0, 240.0)
## Где стоит миска относительно ног повара (пиксели арта, влево = к герою).
const BOWL_POS := Vector2(-330.0, -30.0)

@export_group("Бой")
## Сколько попаданий в спину держит повар (это же число фаз).
@export var max_hp: int = 3
## Сколько секунд он жуёт и подставляется.
@export var vulnerable_time: float = 4.0
## Сколько трупов нужно в миске на третьей фазе (на первых двух — один).
@export var need_corpses_final: int = 2

@export_group("Атаки")
## Пауза между котелками на первой фазе, с (дальше быстрее).
@export var pot_interval: float = 4.5
## Скорость и гравитация котелка (те же числа, что в pot_projectile.tres).
@export var pot_speed: float = 520.0
@export var pot_gravity: float = 900.0
## Пауза между призванными мобами, с.
@export var summon_interval: float = 8.0
## Сцена котелка.
@export var pot_scene: PackedScene = preload("res://PotProjectile.tscn")

var hp: int = 0

var _dead: bool = false
var _vulnerable: bool = false
var _vuln_left: float = 0.0
var _pot_left: float = 0.0
var _summon_left: float = 0.0
var _bowl_count: int = 0
var _t: float = 0.0

var _visual: Node2D
var _body: Sprite2D
var _head: Sprite2D
var _face: Sprite2D
var _bowl_area: Area2D


func _ready() -> void:
	hp = maxi(max_hp, 1)
	_build_visual()
	_build_bowl()
	_pot_left = pot_interval * 0.6
	_summon_left = summon_interval * 0.5
	print("[BOSS] Повар на месте, HP %d" % hp)


# ============================================================================
# СБОРКА (как у мобов: пивот части ставится в attach-точку)
# ============================================================================
func _build_visual() -> void:
	_visual = Node2D.new()
	_visual.name = "Visual"
	_visual.scale = Vector2(ART_SCALE, ART_SCALE)
	add_child(_visual)

	# Тело: пивот — низ картинки по центру, значит ставим его в ноги (0,0).
	_body = _sprite("res://Sprites/boss/body.png", Vector2(BODY_SIZE.x * 0.5, BODY_SIZE.y - 14.0))
	_visual.add_child(_body)

	# Верх ЖИВОГО силуэта (у картинки есть поля): к нему цепляем голову.
	var body_top := -(BODY_SIZE.y - 14.0) + (BODY_SIZE.y * 0.5 + 40.0 - 300.0)
	_head = _sprite("res://Sprites/boss/head.png", Vector2(HEAD_SIZE.x * 0.5, HEAD_SIZE.y - 10.0))
	_head.position = Vector2(0.0, body_top + 70.0)
	_visual.add_child(_head)

	_face = _sprite("res://Sprites/boss/face_idle.png", Vector2(FACE_SIZE.x * 0.5, FACE_SIZE.y * 0.5))
	_face.position = Vector2(0.0, -140.0)
	_head.add_child(_face)


func _sprite(path: String, pivot: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = load(path)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = false
	sprite.offset = -pivot
	return sprite


## Миска: Area2D по трупам (слой 5 = бит 16) + картинка. Стоит слева — там, откуда приходит Дон.
func _build_bowl() -> void:
	_bowl_area = Area2D.new()
	_bowl_area.name = "Bowl"
	_bowl_area.position = BOWL_POS * ART_SCALE
	_bowl_area.collision_layer = 0
	_bowl_area.collision_mask = 16
	add_child(_bowl_area)

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(260.0 * ART_SCALE, 150.0 * ART_SCALE)
	shape.shape = rect
	shape.position = Vector2(0.0, -40.0 * ART_SCALE)
	_bowl_area.add_child(shape)

	var bowl := _sprite("res://Sprites/boss/bowl.png", Vector2(340.0 * 0.5, 190.0))
	bowl.scale = Vector2(ART_SCALE, ART_SCALE)
	bowl.position = BOWL_POS * ART_SCALE
	add_child(bowl)

	_bowl_area.body_entered.connect(_on_bowl_entered)


# ============================================================================
# ЖИЗНЬ
# ============================================================================
func _process(delta: float) -> void:
	if _dead:
		return
	_t += delta
	# Живой покачивается, уязвимый — трясётся (видно, что окно открыто).
	if _vulnerable:
		_visual.rotation = sin(_t * 22.0) * 0.06
	else:
		_visual.rotation = sin(_t * 2.2) * 0.02

	if _vulnerable:
		_vuln_left -= delta
		if _vuln_left <= 0.0:
			_end_vulnerable()

	_pot_left -= delta
	if _pot_left <= 0.0:
		_pot_left = _pot_interval()
		_throw_pot()

	_summon_left -= delta
	if _summon_left <= 0.0:
		_summon_left = summon_interval
		_summon_mob()


## Чем меньше HP, тем злее: котелки летят чаще.
func _pot_interval() -> float:
	return pot_interval * (0.6 + 0.2 * float(hp))


## Сколько трупов нужно в миске сейчас.
func _need_corpses() -> int:
	return need_corpses_final if hp <= 1 else 1


# ============================================================================
# ЕДА И УЯЗВИМОСТЬ
# ============================================================================
func _on_bowl_entered(body: Node) -> void:
	if _dead or _vulnerable:
		return
	if not body.is_in_group(&"corpses"):
		return
	if body.get(&"_carrier") != null:
		return
	body.queue_free()
	_bowl_count += 1
	print("[BOSS] труп в миске: %d/%d" % [_bowl_count, _need_corpses()])
	if _bowl_count >= _need_corpses():
		_become_vulnerable()


func _become_vulnerable() -> void:
	_vulnerable = true
	_vuln_left = vulnerable_time
	_bowl_count = 0
	_face.texture = load("res://Sprites/boss/face_hurt.png")
	_head.rotation = deg_to_rad(-16.0)   # наклонился жевать
	print("[BOSS] жуёт — бей в спину! (%.1f с)" % vulnerable_time)


func _end_vulnerable() -> void:
	_vulnerable = false
	_vuln_left = 0.0
	_head.rotation = 0.0
	_face.texture = load("res://Sprites/boss/face_angry.png")


# ============================================================================
# УРОН
# ============================================================================
## Урон проходит ТОЛЬКО в окно уязвимости и всегда ровно на 1 — никаких «залил HP».
func take_hit(_damage: float, _direction: Vector2, _force_burst: bool = false) -> void:
	if _dead:
		return
	if not _vulnerable:
		print("[BOSS] отскок: он не подставился")
		return
	hp -= 1
	Sfx.play(&"boss_hit")
	_end_vulnerable()
	print("[BOSS] попадание! осталось %d" % hp)
	if hp <= 0:
		_die()
	else:
		_face.texture = load("res://Sprites/boss/face_angry.png")


func _die() -> void:
	if _dead:
		return
	_dead = true
	print("[BOSS] Повар повержен")
	died.emit()
	# Заваливается набок и растворяется.
	var tween := create_tween()
	tween.tween_property(_visual, "rotation", 1.2, 0.9)
	tween.parallel().tween_property(_visual, "modulate:a", 0.0, 1.4)
	await get_tree().create_timer(1.5).timeout
	queue_free()
	var controller := get_tree().get_first_node_in_group(&"level_controller")
	if controller != null:
		controller.call(&"win")


# ============================================================================
# АТАКИ
# ============================================================================
func _player() -> Node2D:
	return get_tree().get_first_node_in_group(&"player") as Node2D


func _throw_pot() -> void:
	var goal := _player()
	if goal == null or pot_scene == null:
		return
	var from: Vector2 = global_position + Vector2(0.0, -160.0)
	var to: Vector2 = goal.global_position + Vector2(0.0, -90.0)
	var dir := _ballistic_dir(from, to, pot_speed, pot_gravity)
	if dir == Vector2.ZERO:
		return
	var pot := pot_scene.instantiate()
	get_tree().current_scene.add_child(pot)
	pot.global_position = from
	pot.call(&"launch", dir)


func _summon_mob() -> void:
	var spawner := get_tree().get_first_node_in_group(&"mob_spawner")
	if spawner == null:
		return
	if not spawner.has_method(&"spawn_mob"):
		return
	spawner.call(&"spawn_mob", null, global_position + Vector2(-520.0, 0.0))


## Низкая дуга до точки; далеко — прямая.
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
