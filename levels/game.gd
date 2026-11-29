extends Node
## АВТОЛОАД Game — кампания из пяти уровней + прогресс (этапы 3 и 6).
##
## ИДЕЯ: сцена уровня одна (main.tscn), а уровни — это данные (levels/level_1…5.tres).
## Game держит номер текущего уровня, раздаёт его всем, кто спросит, и помнит, до куда дошёл
## игрок: `best_level` пишется в user://progress.cfg и показывается в меню как «Продолжить».
##
## ЧТО ЗДЕСЬ ЕЩЁ:
##   * карточка «УРОВЕНЬ N» на старте уровня (один раз на уровень, не на смерть);
##   * переход на следующий уровень после победы и экран финала после пятого;
##   * меню (Menu.tscn) — точка входа, если не передан отладочный аргумент.
##
## ОТЛАДКА: --level=N запускает сразу уровень N, минуя меню (так работают прогоны бота).

const LevelCard := preload("res://ui/level_card.gd")
const VictoryScreen := preload("res://ui/victory.gd")

const MENU_SCENE := "res://Menu.tscn"
const LEVEL_SCENE := "res://main.tscn"
const PROGRESS_PATH := "user://progress.cfg"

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
## Самый дальний ОТКРЫТЫЙ уровень с нуля (сохраняется). -1 — ещё ничего не открыто.
var best_level: int = -1
## Громкость (0..1), сохраняется вместе с прогрессом.
var volume: float = 0.8

var _intro_shown: int = -1
var _advancing: bool = false
var intro_active: bool = false
## Копьё уже добыто: на старте уровня LevelController кладёт его Дону в руки.
var has_spear: bool = false


func _ready() -> void:
	load_progress()
	_apply_volume()
	var wants_debug_start := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--level="):
			index = clampi(int(arg.get_slice("=", 1)) - 1, 0, LEVELS.size() - 1)
			wants_debug_start = true
		if arg == "--bot" or arg == "--spawn-test" or arg == "--boss-test" or arg == "--no-menu":
			wants_debug_start = true
	if wants_debug_start:
		# Отладочный прогон: сразу в уровень, меню не нужно.
		# Отложенно: в _ready автолоада дерево ещё «занято», сцену так не подменить.
		go_to_level.call_deferred(index)
	_sync_telemetry()
	print("[GAME] уровень %d/%d «%s»: секций %d, волн %d, босс %s" % [
		index + 1, level_count(), current().title,
		current().pit_sections, current().wave_count, str(current().has_boss),
	])


# ============================================================================
# УРОВНИ
# ============================================================================
func current() -> LevelData:
	return LEVELS[clampi(index, 0, LEVELS.size() - 1)] as LevelData


func level_count() -> int:
	return LEVELS.size()


func is_last() -> bool:
	return index >= LEVELS.size() - 1


## Начать кампанию с уровня from_level (0 — с начала). Зовёт меню.
func start_campaign(from_level: int = 0) -> void:
	index = clampi(from_level, 0, LEVELS.size() - 1)
	_intro_shown = -1
	if from_level == 0:
		has_spear = false   # новая игра — без копья
	_sync_telemetry()
	go_to_level(index)


## Перейти на уровень (индекс с нуля) — загрузка сцены уровня.
func go_to_level(level_index: int) -> void:
	index = clampi(level_index, 0, LEVELS.size() - 1)
	# В уровне музыка меню не играет.
	var music := get_node_or_null(^"/root/Music")
	if music != null:
		music.call(&"stop")
	if get_tree().current_scene != null and get_tree().current_scene.scene_file_path == LEVEL_SCENE:
		get_tree().reload_current_scene()
	else:
		get_tree().change_scene_to_file(LEVEL_SCENE)


## В меню (из паузы или с экрана финала).
func go_to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)


## Перезапустить текущий уровень (R, смерть, провал — все идут сюда).
func restart_level() -> void:
	if get_tree().current_scene == null:
		return
	get_tree().reload_current_scene()


# ============================================================================
# КАРТОЧКА УРОВНЯ
# ============================================================================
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


# ============================================================================
# ПОБЕДА
# ============================================================================
func on_level_won() -> void:
	if _advancing:
		return
	_advancing = true
	# Уровень пройден — открываем следующий и запоминаем.
	best_level = maxi(best_level, mini(index + 1, LEVELS.size() - 1))
	Sfx.play(&"win")
	save_progress()
	await get_tree().create_timer(ADVANCE_DELAY).timeout
	_advancing = false
	if is_last():
		_show_victory()
		return
	index += 1
	_sync_telemetry()
	go_to_level(index)


func _show_victory() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var screen := VictoryScreen.new()
	scene.add_child(screen)


# ============================================================================
# ПРОГРЕСС И ЗВУК
# ============================================================================
func load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PROGRESS_PATH) != OK:
		return
	best_level = int(cfg.get_value("progress", "best_level", -1))
	# Копьё — часть прогресса: без него «Продолжить» начинало бы уровень без награды.
	has_spear = bool(cfg.get_value("progress", "has_spear", false))
	volume = clampf(float(cfg.get_value("audio", "master", 0.8)), 0.0, 1.0)


func save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "best_level", best_level)
	cfg.set_value("progress", "has_spear", has_spear)
	cfg.set_value("audio", "master", volume)
	cfg.save(PROGRESS_PATH)


func set_volume(value: float) -> void:
	volume = clampf(value, 0.0, 1.0)
	_apply_volume()
	save_progress()


func _apply_volume() -> void:
	var bus := AudioServer.get_bus_index("Master")
	if bus < 0:
		return
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume, 0.0001)))
	AudioServer.set_bus_mute(bus, volume <= 0.001)


# ============================================================================
# СЛУЖЕБНОЕ
# ============================================================================
func _sync_telemetry() -> void:
	var telemetry := get_node_or_null(^"/root/Telemetry")
	if telemetry == null:
		return
	telemetry.call(&"begin_level", index + 1, current().title)
