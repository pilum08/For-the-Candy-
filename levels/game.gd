extends Node
## АВТОЛОАД Game — кампания из пяти уровней (этап 3).
##
## ИДЕЯ: сцена уровня одна (main.tscn), а уровни — это данные (levels/level_1…5.tres).
## Game держит номер текущего уровня и раздаёт его всем, кто спросит: Pit берёт число секций,
## Tower — прочность, WaveManager — волны, Enemy — множители. Переход на следующий уровень =
## сменить номер и перезагрузить ту же сцену.
##
## ЧТО ЕЩЁ ЗДЕСЬ: карточка «УРОВЕНЬ N» в начале уровня (один раз на уровень, не на каждую
## смерть) и переход после победы. После пятого уровня финала пока нет — крутим пятый.
##
## ЧЕГО ЗДЕСЬ НЕТ (по этапам): меню и сохранение прогресса — этап 6; босс — этап 5.

const LevelCard := preload("res://ui/level_card.gd")

## Уровни по порядку. Правь .tres — правка подхватится при следующем запуске.
const LEVELS: Array = [
	preload("res://levels/level_1.tres"),
	preload("res://levels/level_2.tres"),
	preload("res://levels/level_3.tres"),
	preload("res://levels/level_4.tres"),
	preload("res://levels/level_5.tres"),
]

## Сколько ждать перед переходом на следующий уровень после победы, с.
const ADVANCE_DELAY := 1.8

## Номер текущего уровня с нуля.
var index: int = 0
## Для какого номера карточку уже показали (карточка — раз на уровень, не на смерть).
var _intro_shown: int = -1
## Переход уже запущен (защита от двойного win()).
var _advancing: bool = false
## Карточка уровня сейчас на экране: подсказки в это время молчат (см. ui/hint_director.gd).
var intro_active: bool = false

## Копьё уже добыто (башня на любом уровне разлетелась): на старте следующего уровня
## LevelController кладёт его Дону в руки. Живёт до конца сессии, как и остальной прогресс.
var has_spear: bool = false


func _ready() -> void:
	# Отладка: --level=N запускает сразу нужный уровень (нужно, чтобы проверять 3-5 уровни,
	# не проходя первые). Без аргумента — первый.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--level="):
			index = clampi(int(arg.get_slice("=", 1)) - 1, 0, LEVELS.size() - 1)
	_sync_telemetry()
	print("[GAME] уровень %d/%d «%s»: секций %d, волн %d" % [
		index + 1, level_count(), current().title,
		current().pit_sections, current().wave_count,
	])


## Паспорт текущего уровня. Никогда не null: номер зажимается в диапазон.
func current() -> LevelData:
	return LEVELS[clampi(index, 0, LEVELS.size() - 1)] as LevelData


func level_count() -> int:
	return LEVELS.size()


func is_last() -> bool:
	return index >= LEVELS.size() - 1


## Начать кампанию с первого уровня (позовёт меню на этапе 6).
func start_campaign() -> void:
	index = 0
	_intro_shown = -1
	_sync_telemetry()
	_restart_scene()


## Перезапустить текущий уровень (R, смерть, провал — все идут сюда).
func restart_level() -> void:
	_restart_scene()


## Показать карточку уровня, если на этом уровне её ещё не показывали.
## Зовёт LevelController._ready — то есть на каждом старте сцены, но карточка выйдет раз.
func show_intro_if_needed() -> void:
	if _intro_shown == index:
		return
	_intro_shown = index
	var data := current()
	var scene := get_tree().current_scene
	if scene == null:
		return
	var card := LevelCard.new()
	scene.add_child(card)
	intro_active = true
	card.show_card(
		"УРОВЕНЬ %d из %d" % [index + 1, level_count()],
		"%s\n\n%s" % [data.title, data.new_thing],
		2.8)
	await get_tree().create_timer(3.0).timeout
	intro_active = false


## Победа на уровне: пауза, потом следующий. Последний — снова он же (финала пока нет).
func on_level_won() -> void:
	if _advancing:
		return
	_advancing = true
	await get_tree().create_timer(ADVANCE_DELAY).timeout
	_advancing = false
	if is_last():
		_show_final_placeholder()
		_restart_scene()
		return
	index += 1
	_sync_telemetry()
	_restart_scene()


func _show_final_placeholder() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var card := LevelCard.new()
	scene.add_child(card)
	card.show_card("ЭТО ВСЁ, ЧТО ЕСТЬ", "Пятый уровень пройден.\nБосс и титры — на этапе 5 и 6.", 3.0)


func _restart_scene() -> void:
	if not is_inside_tree():
		return
	if get_tree().current_scene == null:
		return
	get_tree().reload_current_scene()


## Отметить номер уровня в метриках (по ним этап 8 смотрит, где бот застревает).
func _sync_telemetry() -> void:
	var telemetry := get_node_or_null(^"/root/Telemetry")
	if telemetry == null:
		return
	telemetry.call(&"begin_level", index + 1, current().title)
