extends Node
## АВТОЛОАД Hints — подсказки облачками по ходу уровня (этап 2).
##
## ЗАЧЕМ: игрок не читает README. Учит игра, по одному действию за раз, в тот момент, когда
## действие стало актуальным: движение → камень → труп → бросок в яму → заполненная яма → пушка.
##
## КАК РАБОТАЕТ: раз в кадр смотрим на состояние уровня (герой, мобы, трупы, яма, пушка) и
## показываем облачко, если его ещё не показывали. Показ НЕ повторяется после смерти — иначе
## на быстрых рестартах обучение превратится в спам. Исключение — «R — ещё разок»: оно полезно
## каждый раз.
##
## ГДЕ ЖИВЁТ: автолоад (project.godot), поэтому не требует правок сцен. На сценах без героя
## (меню, титры) просто молчит.
##
## Этап 3 сделает список подсказок данными (свой набор на уровень); пока набор один — уровень 1.

const SpeechBubble := preload("res://ui/speech_bubble.gd")

## Выключатель на случай отладки/скриншотов.
var enabled: bool = true

## Показанные подсказки: id → true. Живёт дольше сцены (перезагрузка не сбрасывает).
var _shown: Dictionary = {}
## Текущее облачко (может быть уже освобождено — проверяем is_instance_valid).
var _bubble: Node2D = null
var _scene: Node = null
## Сколько секунд прошло с появления текущей сцены.
var _since_scene := 0.0
## Когда показали подсказку про пушку (мс) — по ней ловим промах.
var _cannon_hint_ms := 0
var _player: Node2D = null


func _process(delta: float) -> void:
	if not enabled:
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	if scene != _scene:
		_scene = scene
		_since_scene = 0.0
	_since_scene += delta
	_player = get_tree().get_first_node_in_group(&"player") as Node2D
	if _player == null:
		return
	_watch()


# ============================================================================
# ПРАВИЛА ПОКАЗА
# ============================================================================
func _watch() -> void:
	# Смерть: одна и та же подсказка уместна каждый раз.
	if _player.get(&"is_dead") == true:
		_say_once("dead", "Ой. R — ещё разок", _head(), 3.0, true)
		return
	# Пока на экране карточка уровня — молчим: два облака разом читаются плохо.
	var game := get_node_or_null(^"/root/Game")
	if game != null and bool(game.get(&"intro_active")):
		return
	# Копьё в руках: главное управление из прототипа — удар на пробел. Показываем на любом
	# уровне, поэтому ДО проверки «обучающий ли это уровень».
	var held: Node = _player.call(&"carried_item")
	if held != null and _is_script(held, "Spear.gd"):
		_say_once("spear", "Пробел — удар копьём", _head(), 5.0)

	# Босс: один раз объясняем, что его нельзя просто расстрелять — его кормят.
	if get_tree().get_first_node_in_group(&"boss") != null:
		_say_once("boss_food", "Повар не подставится. Брось труп в миску!", _head(), 5.0)

	# Обучающий набор — только на уровнях, где он просит его показать (сейчас это 1-й).
	var data := _level_data()
	if data != null and not data.hints_enabled:
		return

	# 1. Движение — сразу после старта.
	if _since_scene > 1.0:
		_say_once("move", "Дон! Шевелись: A или D", _head(), 5.0)

	var carried: Node = _player.call(&"carried_item")

	# 2. Первый моб: учим стрелять.
	var enemy := get_tree().get_first_node_in_group(&"enemies") as Node2D
	if enemy != null and _dist(enemy) < 900.0:
		_say_once("enemy", "Моб! ЛКМ — бросок камня", _head(), 4.5)

	# 3. Первый свободный труп: учим подбирать.
	var corpse := _first_free_corpse()
	if corpse != null:
		_say_once("corpse", "Труп не пропадать же! E — подобрать", corpse.global_position + Vector2(0, -140), 4.5)

	# 4. Труп в руках: учим бросать.
	if carried != null and _is_script(carried, "Corpse.gd"):
		_say_once("throw", "ЛКМ — швырнуть в яму", _head(), 4.5)

	# 5-6. Яма: сначала «есть одна», потом «всё, хватит».
	var pit := get_tree().get_first_node_in_group(&"pits")
	if pit != null:
		var total := _sections(pit).size()
		var filled := _filled(pit)
		if filled >= 1 and filled < total:
			_say_once("filled", "Одна секция есть! Надо все %d" % total, pit.global_position + Vector2(0, -170), 4.5)
		if total > 0 and filled >= total:
			_say_once("pitfull", "Яма полная. Пушка слева — тащи её сюда!", _head(), 5.0)

	# 7. Пушка в руках: учим стрелять по башне.
	if carried != null and _is_script(carried, "Cannon.gd"):
		if not _shown.has("cannon"):
			_cannon_hint_ms = Time.get_ticks_msec()
		_say_once("cannon", "Целься выше и жми ЛКМ. Выстрел ОДИН!", _head(), 6.0)

	# 8. Промах ядром — маленькая шутка вместо экрана поражения.
	if _shown.has("cannon") and carried == null and Time.get_ticks_msec() - _cannon_hint_ms > 1500:
		if get_tree().get_first_node_in_group(&"tower") != null:
			_say_once("miss", "ну почти...", _head(), 3.0)


# ============================================================================
# ПОКАЗ
# ============================================================================
## Показать подсказку id ровно один раз (repeat = можно повторять).
func _say_once(id: String, text: String, anchor: Vector2, life: float, repeat: bool = false) -> void:
	if _shown.has(id):
		if not repeat:
			return
		if _bubble_alive():
			return   # повторную не спамим, пока висит предыдущая
	_shown[id] = true
	_say(text, anchor, life)


func _say(text: String, anchor: Vector2, life: float) -> void:
	if _bubble_alive():
		_bubble.queue_free()
	var scene := get_tree().current_scene
	if scene == null:
		return
	var bubble := SpeechBubble.new()
	scene.add_child(bubble)
	bubble.setup(text, anchor, life)
	_bubble = bubble


func _bubble_alive() -> bool:
	return _bubble != null and is_instance_valid(_bubble)


# ============================================================================
# ЧТЕНИЕ СОСТОЯНИЯ
# ============================================================================
## Паспорт текущего уровня (автолоад Game). Нет Game — показываем как раньше.
func _level_data() -> LevelData:
	var game := get_node_or_null(^"/root/Game")
	if game == null:
		return null
	return game.call(&"current") as LevelData


func _head() -> Vector2:
	return _player.global_position + Vector2(0.0, -250.0)


func _dist(node: Node2D) -> float:
	if _player == null or not is_instance_valid(node):
		return INF
	return _player.global_position.distance_to(node.global_position)


func _is_script(node: Node, script_file: String) -> bool:
	var script := node.get_script() as Script
	return script != null and String(script.resource_path).ends_with(script_file)


func _first_free_corpse() -> Node2D:
	var pit := get_tree().get_first_node_in_group(&"pits")
	for c in get_tree().get_nodes_in_group(&"corpses"):
		if not is_instance_valid(c):
			continue
		if c.get(&"_carrier") != null:
			continue
		if pit != null:
			var half: float = float(pit.get(&"pit_width")) * 0.5
			var p: Vector2 = c.global_position
			var in_pit: bool = p.x > pit.global_position.x - half and p.x < pit.global_position.x + half
			if in_pit and p.y > 20.0:
				continue   # уже лежит в яме
		return c
	return null


func _sections(pit: Node) -> Array:
	return pit.get(&"_sections") if pit != null else []


func _filled(pit: Node) -> int:
	var n := 0
	for s in _sections(pit):
		if is_instance_valid(s) and int(s.get(&"state")) != 0:
			n += 1
	return n
