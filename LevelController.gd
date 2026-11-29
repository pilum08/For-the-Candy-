class_name LevelController
extends Node
## КОНТРОЛЛЕР УРОВНЯ — единственное место, где объявляется исход забега: победа или поражение.
## Сам он уровень не трогает: печатает результат, глушит спавн башни и при поражении
## перезагружает сцену.
##
## КТО ЗОВЁТ:
##   * win()  — башня: Tower в _ready подписывает свой сигнал destroyed на win() того узла,
##              который найден в группе "level_controller";
##   * fail() — любой, кто знает причину провала. Сейчас это пушка: Cannon, оказавшаяся ниже
##              уровня старта, зовёт fail("пушка потеряна").
##   * can_spawn_corpse() — враг: если трупов уже лимит, моб вместо трупа разлетается на части
##              (см. Enemy._die / MobDeathBurst.gd).
##   * is_any_pit_full()  — враг: после заполнения хоть одной ямы моб с шансом decay_chance_when_pit_full
##              тоже разлетается на части (см. Enemy._die).
##
## ГДЕ ЖИВЁТ: узел LevelController в main.tscn (группа "level_controller"). Скрипты, которые
## контроллера не нашли, пишут предупреждение в консоль и дальше работают как обычно.
##
## ИСХОД ОДИН: после победы поражение не объявляется, после поражения победа — тоже.
## Повторный win()/fail() молчит (перезапуск и печать в консоль — по одному разу).

## Группа башни (Tower.tscn: groups = ["tower"]) — её спавн глушим при поражении.
const TOWER_GROUP: StringName = &"tower"
## Группа ям (Pit.tscn: groups = ["pits"]) — по их секциям считается ёмкость под трупы.
const PIT_GROUP: StringName = &"pits"
## Группа лежащих трупов (Corpse.tscn: groups = ["corpses"]) — по ней видно занятое место.
const CORPSE_GROUP: StringName = &"corpses"

@export_group("Поражение")
## Пауза перед перезагрузкой сцены после поражения, с: даём увидеть провал и прочитать консоль.
## 0 — перезагружаем сразу.
@export var fail_reload_delay: float = 2.0

@export_group("Трупы")
## Запас трупов сверх ёмкости ямы: сколько трупов уровень готов держать помимо тех, что лягут в
## заполненные секции ям. Лимит = section_count всех ям (группа "pits") + corpse_reserve; лимит
## исчерпан — новый моб вместо трупа разлетается на части (см. Enemy._die / MobDeathBurst.gd).
@export var corpse_reserve: int = 4
## Шанс (0–1), что полёгший моб РАЗЛЕТИТСЯ на части, а не оставит труп, если хотя бы одна яма уже
## заполнена (см. is_any_pit_full). Лимит трупов ниже работает независимо и всегда даёт разлёт.
## 0 — вероятность выключена (после заполнения ямы всё как обычно), 1 — после заполнения ямы
## разлетаются все.
@export_range(0.0, 1.0, 0.05) var decay_chance_when_pit_full: float = 0.5

## Победа объявлена (башня разрушена). Пока никто не слушает — под будущий экран победы.
signal level_won
## Поражение объявлено: reason — причина для консоли и будущего экрана («пушка потеряна»).
signal level_failed(reason: String)

## Исход уже объявлен: и win(), и fail() после этого молчат.
var _won: bool = false
var _failed: bool = false
## Хотя бы одна яма (группа "pits") заполнена целиком (её pit_completed). Поднимается один раз и
## больше не опускается: заполненную яму назад не отыграть (см. is_any_pit_full).
var _any_pit_full: bool = false


func _ready() -> void:
	_apply_balance()   # лимит трупов и задержки из balance/game_balance.tres
	_apply_level()     # поправки уровня (levels/level_N.tres)
	_connect_tower()
	_connect_pits()
	# R работает всегда, даже когда герой уже умер и сцена ждёт
	# перезагрузки: повторная попытка должна быть мгновенной (пушка одноразовая, умирать часто).
	set_process_unhandled_input(true)
	# Карточка «УРОВЕНЬ N» — один раз на уровень, на смерть не повторяется (см. Game).
	# Отложенно: в _ready сцена ещё «занята настройкой детей», add_child() из неё падает.
	var game := get_node_or_null(^"/root/Game")
	if game != null:
		game.call_deferred(&"show_intro_if_needed")
	# Копьё с прошлых уровней — в руки (тоже отложенно: сцена ещё собирается).
	_grant_kept_spear.call_deferred()
	_setup_boss.call_deferred()
	_add_foreground.call_deferred()


## Победа: печатает «Победа!» ровно один раз. После поражения победа не объявляется.
func win() -> void:
	if _won or _failed:
		return
	_won = true
	print("Победа!")
	level_won.emit()
	_notify_game_win()


## Поражение: печатает причину, останавливает спавн башни (её метод stop_spawning) и через
## fail_reload_delay перезагружает сцену. Повторный вызов (и вызов после победы) молчит.
func fail(reason: String) -> void:
	if _failed or _won:
		return
	_failed = true
	print("Поражение: %s" % reason)
	_stop_tower_spawning()
	level_failed.emit(reason)
	await get_tree().create_timer(maxf(fail_reload_delay, 0.0)).timeout
	# F6 (герой без уровня) — перезагружать нечего, молча выходим (как Player.die). Узел мог уже
	# покинуть дерево (сцену успел перезагрузить другой путь, напр. смерть героя) — тогда молчим.
	# is_inside_tree() проверяем ПЕРВЫМ: get_tree() вне дерева в отладочной сборке тоже ругается.
	if is_inside_tree() and get_tree().current_scene != null:
		get_tree().reload_current_scene()


## R — перезапуск уровня прямо сейчас, не дожидаясь паузы смерти или провала.
## Это главная кнопка игры: пушка одноразовая, промах = новая попытка за секунду.
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"restart"):
		return
	# Событие забираем ДО перезагрузки: после reload_current_scene узел уже вне дерева и
	# get_viewport() вернёт null (проверено на прогоне бота).
	var viewport := get_viewport()
	if viewport != null:
		viewport.set_input_as_handled()
	_restart_now()


## Перезагрузить сцену уровня немедленно. Зовёт R (см. _unhandled_input).
func _restart_now() -> void:
	# F6 (герой без уровня) — перезагружать нечего, молча выходим.
	if not is_inside_tree() or get_tree().current_scene == null:
		return
	print("[RESTART] R — заново")
	get_tree().reload_current_scene()


## Паспорт текущего уровня из автолоада Game. Нет Game (юнит-тест, отдельная сцена) — null,
## и узел живёт на своих экспортах.
func _level_data() -> LevelData:
	var game := get_node_or_null(^"/root/Game")
	if game == null:
		return null
	return game.call(&"current") as LevelData

## Земля на первом плане: полоса травы и земли, которая едет поверх мира и быстрее него.
## Отдельным узлом, чтобы main.tscn оставался сценой уровня, а не свалкой слоёв.
func _add_foreground() -> void:
	var scene := get_tree().current_scene
	if scene == null or scene.get_node_or_null(^"Foreground") != null:
		return
	var fg := (preload("res://ui/foreground.gd") as GDScript).new() as Node
	fg.name = "Foreground"
	scene.add_child(fg)


## Уровень с боссом: башню убираем, вместо неё ставим Повара. Победа придёт от него
## (Boss._die зовёт LevelController.win).
func _setup_boss() -> void:
	var data := _level_data()
	if data == null or not data.has_boss:
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	var at := Vector2(1833.0, 13.0)
	var tower := get_tree().get_first_node_in_group(TOWER_GROUP)
	if tower != null:
		at = (tower as Node2D).global_position
		tower.queue_free()   # на босс-уровне башня не нужна
	var boss := (preload("res://Boss.tscn") as PackedScene).instantiate() as Node2D
	scene.add_child(boss)
	boss.global_position = at + Vector2(-140.0, 0.0)
	print("[BOSS] уровень с боссом: башня убрана, Повар приехал")


## Копьё, добытое на прошлых уровнях, Дон приносит с собой: оно сразу у него в руках.
## Копьё не добыто — ничего не делаем (обычный старт уровня).
func _grant_kept_spear() -> void:
	var game := get_node_or_null(^"/root/Game")
	if game == null or not bool(game.get(&"has_spear")):
		return
	var player := get_tree().get_first_node_in_group(&"player")
	var scene := get_tree().current_scene
	if player == null or scene == null:
		return
	var spear := preload("res://Spear.tscn").instantiate()
	scene.add_child(spear)
	if spear is Node2D:
		(spear as Node2D).global_position = (player as Node2D).global_position
	var taken: bool = bool(player.call(&"take_item", spear))
	print("[SPEAR] копьё с прошлых уровней: %s" % ("в руках" if taken else "не взялось"))


## Числа уровня из levels/level_N.tres: запас трупов и шанс распада.
func _apply_level() -> void:
	var data := _level_data()
	if data == null:
		return
	corpse_reserve = data.corpse_reserve
	decay_chance_when_pit_full = data.decay_chance


## Сказать кампании (Game), что уровень пройден: она покажет паузу и перейдёт к следующему.
func _notify_game_win() -> void:
	var game := get_node_or_null(^"/root/Game")
	if game == null:
		return
	game.call(&"on_level_won")


# ============================================================================
# СВЯЗИ
# ============================================================================
## Подписка на башню: её destroyed зовёт win(). Башни в сцене нет или у неё нет сигнала —
## предупреждение в консоль, дальше ничего (уровень работает как обычно).
func _connect_tower() -> void:
	var tower := get_tree().get_first_node_in_group(TOWER_GROUP)
	if tower == null:
		var data := _level_data()
		if data != null and data.has_boss:
			return   # уровень с боссом: башни нет, победу объявит Boss._die
		push_warning("LevelController: в сцене нет узла в группе \"tower\" — о разрушении башни я не узнаю.")
		return
	if not tower.has_signal(&"destroyed"):
		push_warning("LevelController: у башни нет сигнала destroyed — победа по разрушению не сработает.")
		return
	# Tower в _ready уже подписывает свой destroyed на win() (см. Tower._connect_level_controller),
	# и в main.tscn он идёт раньше контроллера — повторное connect() даёт ошибку «already connected».
	if not tower.is_connected(&"destroyed", win):
		tower.connect(&"destroyed", win)


## Остановить спавн башни (мобов из её двери): у живой башни метод есть. Уже выпущенные мобы
## остаются на уровне — они просто добегают. Башни нет — останавливать нечего, молчим.
func _stop_tower_spawning() -> void:
	var tower := get_tree().get_first_node_in_group(TOWER_GROUP)
	if tower != null and tower.has_method(&"stop_spawning"):
		tower.call(&"stop_spawning")


## Подписка на ямы (группа "pits"): как только любая заполнится целиком (её сигнал pit_completed),
## у контроллера поднимается _any_pit_full, и полёгшие мобы начинают разлетаться на части с шансом
## decay_chance_when_pit_full (см. Enemy._die). Ям в сцене нет — подписываться не на что, молчим.
func _connect_pits() -> void:
	for pit in get_tree().get_nodes_in_group(PIT_GROUP):
		if pit.has_signal(&"pit_completed"):
			pit.connect(&"pit_completed", _on_pit_completed)


## Яма заполнена целиком (любая из группы "pits"): запоминаем — теперь работает вероятность разлёта
## (см. is_any_pit_full). Обратно флаг не опускается.
func _on_pit_completed() -> void:
	_any_pit_full = true


## Числа уровня из balance/game_balance.tres (лимит трупов сверх ям, шанс разлёта, пауза провала).
func _apply_balance() -> void:
	var b := Balance.cfg
	if b == null:
		return
	corpse_reserve = b.level_corpse_reserve
	decay_chance_when_pit_full = b.level_decay_chance
	fail_reload_delay = b.level_fail_reload_delay


# ============================================================================
# ЛИМИТ ТРУПОВ
# ============================================================================
## Сколько трупов уровень держит: ёмкость ям (сумма section_count всех узлов группы "pits")
## плюс corpse_reserve. Ям в сцене нет — только corpse_reserve.
func get_max_corpses() -> int:
	var total := maxi(corpse_reserve, 0)
	for pit in get_tree().get_nodes_in_group(PIT_GROUP):
		total += int(pit.get(&"section_count"))
	return total


## Есть ли ещё место под труп: лежащих трупов (группа "corpses") меньше лимита. Нет — враг вместо
## трупа разлетается на части (см. Enemy._die).
func can_spawn_corpse() -> bool:
	return get_tree().get_nodes_in_group(CORPSE_GROUP).size() < get_max_corpses()


## Заполнена ли целиком хотя бы одна яма (группа "pits"): true — любой полёгший моб может разлететься
## на части с шансом decay_chance_when_pit_full (см. Enemy._die). Ям в сцене нет или ни одна ещё
## не заполнена — false.
func is_any_pit_full() -> bool:
	return _any_pit_full
