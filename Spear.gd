extends RigidBody2D
## КОПЬЁ (Spear) — награда за разрушенную башню и метательное оружие (правка после этапа 3).
##
## ЧТО ПРОИСХОДИТ В ИГРЕ:
##   1. Башня разлетается (Tower.destroy → TowerExplosion), за ней встаёт копьё
##      (Tower._spawn_spear), и Дон его ПОДХВАТЫВАЕТ — копьё оказывается у него в руках.
##   2. Дальше копьё остаётся с Доном и переходит на следующий уровень (Game.has_spear):
##      на старте уровня LevelController снова кладёт его в руки.
##   3. В руках ЛКМ = БРОСОК: копьё летит остриём вперёд, валит первого моба на пути
##      (урон throw_damage — с запасом больше любого HP) и падает на землю.
##   4. Упавшее копьё снова можно взять (E): оно лежит на слое 8 «предметы», герой его видит.
##
## ПОЧЕМУ ЭТО ОРУЖИЕ, А НЕ «ЕЩЁ ОДИН ТРУП»: пока копьё летит, руки у Дона СВОБОДНЫ — можно
## кидать камни. Это единственный предмет, который бьёт далеко и не занимает руки насовсем.
##
## РАЗМЕР: корень RigidBody2D всегда scale = ONE (иначе поедет физика), масштаб живёт на дочернем
## узле Visual — как у пушки и трупа. Мировой размер берётся из ЕДИНОГО МАСШТАБА АРТА (ArtScale,
## docs/SETUP.md раздел 16): native_mult 1.0 × size_mult 1.0 → 103 × 0.21 ≈ 22 px в ширину и
## 630 × 0.21 ≈ 132 px в высоту (примерно рост героя). Низ картинки — в начале координат узла.
##
## СЛОИ: слой 8 «предметы» (бит 128), маска 4 — только земля. Пока копьё в руках или летит,
## слои гасятся в 0/0: его не видит ни зона подбора, ни враги (попадание ловит отдельная Area2D,
## см. _build_hit_area).
##
## class_name намеренно НЕ ставим (как у CannonFire/TowerExplosion): тип берётся через preload.

## Куда предмет переезжает в руках: гнездо внутри Visual носильщика (как в Corpse.gd).
const CARRY_POINT := ^"Visual/Body/CarryPoint"
## ИСХОДНЫЙ рисунок копья (Sprites/spear.png) в пикселях 1:1, как нарисовано: от него считаются
## спрайт, коллизия и масштаб. Файл в проекте ровно такого размера, поэтому native_mult = 1.0.
const NATIVE_SIZE := Vector2(103.0, 630.0)
## Слой копья в мире: слой 8 «предметы» — теперь его видит зона подбора героя (маска 144).
const LAYER := 128
## Маска копья в мире: слой 3 «земля» — стоит на полу и больше ни с чем не сталкивается.
const MASK := 4
## Слой врагов: по нему летящее копьё ищет, кого убить.
const ENEMY_LAYER := 2
## Линия земли в мире: статическая земля лежит на y = 0 (main.tscn, StaticBody2D).
## По ней копьё и укладывается — не полагаемся на физику приземления.
const GROUND_Y := 0.0

@export_group("Размер")
## Во сколько раз ИСХОДНЫЙ рисунок копья больше файла в проекте (исходная ширина / ширина файла).
## Файл не уменьшали → 1.0. Уменьшишь картинку — поставь сюда 103 / ширину нового файла
## (ArtScale.mult_for_native(103, texture)).
@export_range(0.1, 4.0, 0.01) var native_mult: float = 1.0
## Подкрутка размера копья: 1.0 — как нарисовано (≈22×132 px в мире), больше — крупнее.
@export_range(0.1, 4.0, 0.01) var size_mult: float = 1.0

@export_group("Переноска")
## Сдвиг копья в руках носильщика, МИРОВЫЕ пиксели: Player делит его на масштаб героя
## (Player._apply_art_scale), поэтому 0 — копьё встаёт ровно в гнездо.
@export var carry_offset: Vector2 = Vector2.ZERO
## Размер копья в руках относительно обычного.
@export_range(0.05, 2.0, 0.01) var carried_scale_mult: float = 1.0
## Множитель скорости ходьбы носильщика, пока копьё в руках (тяжёлое — идёшь медленнее).
@export_range(0.05, 1.0, 0.05) var carry_speed_mult: float = 0.7

@export_group("Удар древком (пробел)")
## Урон удара вблизи: 3 валит обычного моба, толстяка (4 HP) приходится бить дважды.
@export var poke_damage: float = 3.0
## Дальность удара от носильщика, мировые пиксели.
@export var poke_reach: float = 210.0
## Пауза между ударами, с.
@export var poke_cooldown: float = 0.45

@export_group("Прицел в руках")
## Насколько можно отклонить копьё НАЗАД за вертикаль (градусы).
@export_range(0.0, 90.0, 1.0) var aim_up_limit_deg := 18.0
## Насколько можно увести вперёд от горизонтали (градусы): 0 — ровно горизонтально.
@export_range(0.0, 45.0, 1.0) var aim_forward_extra_deg := 14.0
## Скорость доворота за курсором, градусы в секунду (0 — мгновенно, как у пушки).
@export_range(0.0, 3000.0, 10.0) var aim_speed_deg: float = 900.0

@export_group("Бросок")
## Скорость полёта при броске, px/с.
@export var throw_speed: float = 1500.0
## Урон первому мобу на пути. У мобов HP 2 — 999 гарантированно валит любого.
@export var throw_damage: float = 999.0
## Сколько секунд копьё летит, прежде чем упасть (страховка, если ни в кого не попало).
@export var fly_timeout: float = 1.2

@onready var visual: Node2D = $Visual
@onready var sprite: Sprite2D = $Visual/Sprite
@onready var collider: CollisionShape2D = $Visual/Collider

## Носильщик, если копьё в руках (null — копьё в мире).
var _carrier: Node = null
## Куда вернуть копьё из рук: прежний родитель и его индекс в списке детей (порядок отрисовки).
var _home_parent: Node = null
var _home_index: int = -1
## Копьё летит: ловим попадание и не даём себя подобрать на лету.
var _flying: bool = false
## Сколько уже летим.
var _fly_timer: float = 0.0
## Зона попадания по мобам (создаётся кодом, см. _build_hit_area).
var _hit_area: Area2D
## Пауза до следующего удара древком.
## Полёт кончился, копьё падает и ждёт касания земли.
var _landing: bool = false
var _poke_left: float = 0.0


func _ready() -> void:
	_apply_size()
	_build_hit_area()
	set_physics_process(false)
	_apply_balance()


## Числа броска из balance/game_balance.tres (этап 1: все крутилки в одном файле).
func _apply_balance() -> void:
	var b := Balance.cfg
	if b == null:
		return
	throw_speed = b.spear_throw_speed
	throw_damage = b.spear_damage
	fly_timeout = b.spear_fly_timeout


# ============================================================================
# РАЗМЕР (масштаб живёт только у Visual — корень всегда scale = ONE)
# ============================================================================
## Размер из единого масштаба арта: Visual получает масштаб k = ArtScale.hero_scale() × native_mult
## × size_mult, а картинка и коллизия нарисованы в пикселях картинки — значит масштабируются одной
## и той же величиной.
## nest_scale — масштаб гнезда носильщика (в руках): на него делим, чтобы мировой размер копья
## остался тем же, а не унаследовал уменьшенный Visual героя (как в Cannon.pickup / Corpse.pickup).
## carried_mult — размер в руках (carried_scale_mult; в мире всегда 1).
func _apply_size(nest_scale: Vector2 = Vector2.ONE, carried_mult: float = 1.0) -> void:
	var k := ArtScale.scale_of(native_mult, size_mult) * maxf(carried_mult, 0.01)
	visual.scale = Vector2(
		k / maxf(absf(nest_scale.x), 0.0001),
		k / maxf(absf(nest_scale.y), 0.0001)
	)
	# Низ картинки = начало координат (точка опоры): offset в пикселях картинки, БЕЗ масштаба —
	# масштаб даёт сам Visual. Копьё стоит на земле, а не наполовину в ней.
	sprite.centered = true
	sprite.position = Vector2.ZERO
	sprite.offset = Vector2(0.0, -NATIVE_SIZE.y * 0.5)
	# Коллизия — прямоугольник по картинке (физика у предмета не масштабируется, форму собираем
	# кодом; так же сделано у трупа и пушки). Числа — в пикселях картинки: узел Collider лежит
	# внутри Visual и уменьшается вместе с ним.
	var rect := RectangleShape2D.new()
	rect.size = NATIVE_SIZE
	collider.shape = rect
	collider.position = Vector2(0.0, -NATIVE_SIZE.y * 0.5)


# ============================================================================
# ЗОНА ПОПАДАНИЯ (летящее копьё валит моба)
# ============================================================================
## Отдельная Area2D внутри Visual: сам RigidBody2D на врагов не реагирует (маска — только
## земля), поэтому «кого задел» считаем зоной. Форма — вытянутый прямоугольник по древку,
## в пикселях картинки, поэтому масштабируется вместе с копьём.
func _build_hit_area() -> void:
	_hit_area = Area2D.new()
	_hit_area.name = "HitArea"
	_hit_area.collision_layer = 0
	_hit_area.collision_mask = ENEMY_LAYER
	_hit_area.monitoring = false
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(NATIVE_SIZE.x * 1.8, NATIVE_SIZE.y * 0.92)
	shape.shape = rect
	shape.position = Vector2(0.0, -NATIVE_SIZE.y * 0.5)
	_hit_area.add_child(shape)
	visual.add_child(_hit_area)
	_hit_area.body_entered.connect(_on_hit_body)


func _on_hit_body(body: Node) -> void:
	if not _flying:
		return
	if body.has_method(&"take_hit"):
		var direction := linear_velocity.normalized()
		if direction == Vector2.ZERO:
			direction = Vector2.RIGHT
		body.call(&"take_hit", throw_damage, direction)
		print("[SPEAR] попадание в %s" % String(body.name))
	_stop_flight()


# ============================================================================
# ПЕРЕНОСКА (интерфейс группы "carryables")
# ============================================================================
## Взяли в руки (E): копьё замирает и переезжает в гнездо носильщика, слои физики гаснут — его
## больше никто не замечает (как труп и пушка в руках). Поворот, зеркало и позицию в руках даёт
## носильщик: гнездо лежит внутри его Visual, поэтому копьё разворачивается по взгляду само.
func pickup(carrier: Node) -> void:
	if _carrier != null or carrier == null or _flying:
		return
	_carrier = carrier
	_home_parent = get_parent()
	_home_index = get_index()
	freeze = true
	collision_layer = 0
	collision_mask = 0
	linear_velocity = Vector2.ZERO
	angular_velocity = 0.0
	var nest := carrier.get_node_or_null(CARRY_POINT) as Node2D
	if nest == null:
		nest = carrier as Node2D
	if nest != null:
		reparent(nest)
	# Встаём ровно в гнездо и без остатков физики: локально ничего не крутим.
	position = Vector2.ZERO
	rotation = 0.0
	scale = Vector2.ONE
	_apply_size(_node_scale(nest), carried_scale_mult)


## Положили на землю (E): возврат слоя и физики, постановка на мировую точку (точку по земле
## ищет Player лучом вниз). Толчок при укладке копьё не использует — параметр есть для
## совместимости с интерфейсом carryables (как Corpse.put_down).
func put_down(at: Vector2, _impulse: Vector2 = Vector2.ZERO) -> void:
	if _carrier == null:
		return
	_leave_hands()
	freeze = false
	collision_layer = LAYER
	collision_mask = MASK
	rotation = 0.0
	linear_velocity = Vector2.ZERO
	angular_velocity = 0.0
	global_position = at
	_apply_size()


## ПРОБЕЛ с копьём в руках: УДАР древком. Короткий выпад — бьёт всех мобов перед носильщиком
## в радиусе poke_reach. Копьё остаётся в руках (в отличие от броска), поэтому это «бесконечное»
## оружие ближнего боя с паузой. В прототипе эта кнопка была единственным применением копья.
func poke() -> void:
	if _carrier == null or _poke_left > 0.0:
		return
	_poke_left = poke_cooldown
	Sfx.play(&"spear")
	_lunge()
	var user: Node2D = _carrier as Node2D
	if user == null:
		return
	var direction := Vector2.RIGHT
	if user.has_method(&"aim_point"):
		var aim: Vector2 = user.call(&"aim_point")
		var to_aim := aim - user.global_position
		if to_aim.length() > 1.0:
			direction = to_aim.normalized()
	for enemy in get_tree().get_nodes_in_group(&"enemies"):
		if not is_instance_valid(enemy):
			continue
		var point: Vector2 = (enemy as Node2D).global_position + Vector2(0.0, -60.0)
		var offset := point - user.global_position
		if offset.length() > poke_reach:
			continue
		if offset.normalized().dot(direction) < 0.2:
			continue   # моб за спиной — не бьём
		if enemy.has_method(&"take_hit"):
			enemy.call(&"take_hit", poke_damage, direction)
			print("[SPEAR] удар древком по %s" % String(enemy.name))


## Выпад: копьё на миг ложится вперёд и возвращается (стоп-моушен, без плавных кривых).
func _lunge() -> void:
	if not is_inside_tree():
		return
	var tween := create_tween()
	tween.tween_property(self, "rotation", deg_to_rad(78.0), 0.07)
	tween.tween_property(self, "rotation", 0.0, 0.13)


## ЛКМ с копьём в руках: БРОСОК по направлению к точке прицела. Копьё уходит из рук, летит
## остриём вперёд и валит первого моба (см. _on_hit_body), потом падает и снова доступно.
func use_action(aim_point: Vector2) -> void:
	if _carrier == null:
		return
	var to_aim := aim_point - global_position
	var direction := to_aim.normalized()
	if to_aim.length() < 1.0:
		direction = Vector2.RIGHT
	_leave_hands()
	_apply_size()
	freeze = false
	collision_layer = 0          # пока летит — невидимо для зоны подбора и врагов
	collision_mask = MASK
	rotation = direction.angle() + PI * 0.5   # древко вдоль полёта (арт нарисован стоя)
	# Баллистика как у камня: копьё летит по дуге под гравитацией, а угол ведём по вектору
	# скорости (см. _physics_process) — острие всегда по траектории.
	gravity_scale = 1.0
	linear_velocity = direction * throw_speed
	angular_velocity = 0.0
	Sfx.play(&"throw")
	_flying = true
	_fly_timer = 0.0
	_hit_area.monitoring = true
	set_physics_process(true)


## Вернуть копьё из гнезда в мир, сохранив место в списке детей (порядок отрисовки).
func _leave_hands() -> void:
	_carrier = null
	if _home_parent != null and is_instance_valid(_home_parent):
		reparent(_home_parent)
		# reparent() добавляет узел в конец списка детей, а порядок списка — это порядок
		# отрисовки: возвращаем копьё на прежнее место среди детей.
		if _home_index >= 0:
			_home_parent.move_child(self, clampi(_home_index, 0, _home_parent.get_child_count() - 1))
	_home_parent = null
	scale = Vector2.ONE


# ============================================================================
# ПОЛЁТ
# ============================================================================
func _process(delta: float) -> void:
	_poke_left = maxf(_poke_left - delta, 0.0)
	_aim_at_mouse(delta)


## ПРИЦЕЛИВАНИЕ В РУКАХ — тем же приёмом, что у пушки (Cannon._update_aim).
## Угол считаем в ЛОКАЛЬНЫХ осях носильщика: зеркало героя живёт в scale.x его Visual,
## поэтому знак x берём у глобального масштаба самого копья — так же переводит курсор
## пушка. Дуга ОГРАНИЧЕНА: копьё всегда остаётся поднятым в руке и не ложится остриём
## в землю (именно из-за этого казалось, что оно лежит у ног). Пока идёт выпад древком,
## угол ведёт анимация — не вмешиваемся.
func _aim_at_mouse(delta: float) -> void:
	if _carrier == null or not is_instance_valid(_carrier) or _flying:
		return
	if _poke_left > poke_cooldown - 0.25:
		return   # идёт выпад: угол ведёт _lunge()
	var aim := get_global_mouse_position() - global_position
	if aim.length_squared() < 16.0:
		return
	var facing := signf(visual.global_scale.x)
	if is_zero_approx(facing):
		facing = 1.0
	var local_dir := Vector2(aim.x * facing, aim.y)
	# Угол нормализуем в (-180°, 180°]: angle() для «влево» даёт +180°, и без этого
	# clamp уводил копьё не в ту сторону.
	var raw := wrapf(local_dir.angle() + PI * 0.5, -PI, PI)
	var up := deg_to_rad(aim_up_limit_deg)
	var forward := PI * 0.5 + deg_to_rad(aim_forward_extra_deg)
	# Зеркало героя меняет знак дуги: при взгляде влево «вперёд» — это отрицательный угол.
	var lo := -up
	var hi := forward
	if facing < 0.0:
		lo = -forward
		hi = up
	var target := clampf(raw, lo, hi)
	if aim_speed_deg <= 0.0:
		rotation = target
	else:
		rotation = move_toward(rotation, target, deg_to_rad(aim_speed_deg) * delta)


func _physics_process(delta: float) -> void:
	if not _flying:
		if _landing and global_position.y >= GROUND_Y:
			_land_on_ground()
		return
	_fly_timer += delta
	# Летим остриём вперёд, не кувыркаясь: поворот подгоняем под скорость каждый кадр.
	if linear_velocity.length() > 10.0:
		rotation = linear_velocity.angle() + PI * 0.5
		angular_velocity = 0.0
	_check_hit_along_flight()
	# Дуга закончилась о землю: копьё ложится и снова становится подбираемым предметом.
	if _flying and global_position.y >= GROUND_Y:
		_land_on_ground()
		return
	if _flying and _fly_timer >= fly_timeout:
		_stop_flight()


## РУЧНОЙ ТЕСТ ПОПАДАНИЯ. Area2D у быстрого тела в физике срабатывает не всегда (и включать
## monitoring из физического кадра нельзя без set_deferred), поэтому попадание считаем сами:
## есть ли моб рядом с отрезком «хвост → острие» копья. Радиус с запасом — копьё толстое.
const HIT_REACH := 85.0
## Длина копья в мировых пикселях (630 × 0.21 ≈ 132) — от хвоста до острия.
const SPEAR_WORLD_LENGTH := 132.0


func _check_hit_along_flight() -> void:
	if not _flying:
		return
	var dir := linear_velocity.normalized()
	if dir == Vector2.ZERO:
		return
	var tail := global_position
	var tip := global_position + dir * SPEAR_WORLD_LENGTH
	for enemy in get_tree().get_nodes_in_group(&"enemies"):
		if not is_instance_valid(enemy):
			continue
		var point: Vector2 = (enemy as Node2D).global_position + Vector2(0.0, -60.0)
		var closest := Geometry2D.get_closest_point_to_segment(point, tail, tip)
		if closest.distance_to(point) > HIT_REACH:
			continue
		if enemy.has_method(&"take_hit"):
			enemy.call(&"take_hit", throw_damage, dir)
			print("[SPEAR] попадание в %s" % String(enemy.name))
		_stop_flight()
		return


## Копьё закончило полёт: гаснет зона попадания, возвращается слой предмета, скорость гасится —
## дальше обычная физика, копьё падает и лежит, пока его не подберут.
func _stop_flight() -> void:
	if not _flying:
		return
	_flying = false
	_landing = true        # физику не гасим: ждём касания земли
	_fly_timer = 0.0
	if _hit_area != null:
		_hit_area.monitoring = false
	collision_layer = LAYER
	collision_mask = MASK
	gravity_scale = 1.0   # полёт кончился — копьё снова обычный предмет и падает
	linear_velocity *= 0.15
	angular_velocity = 0.0


## Копьё коснулось земли: кладём его плашмя, гасим физику и возвращаем слой «предметы».
## С этого момента копьё лежит и его можно снова взять (E) — то же, что было бы после обычного
## падения, но не зависит от того, поймает ли физика статическую землю.
func _land_on_ground() -> void:
	_landing = false
	set_physics_process(false)
	global_position.y = GROUND_Y
	linear_velocity = Vector2.ZERO
	angular_velocity = 0.0
	rotation = deg_to_rad(90.0)   # лежит плашмя вдоль земли
	freeze = true
	collision_layer = LAYER       # слой 8 «предметы»: зона подбора героя его видит
	collision_mask = 0
	print("[SPEAR] приземлилось на x=%.0f" % global_position.x)


## Масштаб узла (у гнезда носильщика): |global_scale| — по нему делим, чтобы мировой размер остался.
func _node_scale(node: Node2D) -> Vector2:
	if node == null:
		return Vector2.ONE
	var s := node.global_scale
	return Vector2(maxf(absf(s.x), 0.0001), maxf(absf(s.y), 0.0001))
