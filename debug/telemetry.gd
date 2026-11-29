extends Node
## АВТОЛОАД Telemetry — метрики забега (этап 1).
##
## ЧТО СЧИТАЕТ:
##   * сколько длится забег (от появления сцены до победы/провала);
##   * сколько раз герой умер;
##   * сколько трупов появилось и сколько легло в ямы (расход трупов);
##   * сколько было выстрелов из пушки;
##   * где герой застрял (долго не двигался по X).
##
## КУДА ПИШЕТ:
##   * в консоль строкой "[TELEMETRY] ..." — её видно в логах Web-сборки и в терминале;
##   * в user://runs/run_<дата>.json — один файл на забег (в Web это IndexedDB, см. правило
##     «сохранения только через user://»).
##
## Автолоад живёт дольше сцены: смерть героя перезагружает уровень, а счётчики продолжаются —
## так и задумано, забег один, попыток внутри него несколько.

## Метрики текущего забега. Ключи — как в JSON-файле.
var stats: Dictionary = {}

## Итог забега: "" — ещё идёт, "win" — победа, "fail" — провал, "timeout" — бот сдался.
var result: String = ""

## Сигнал «забег закончен» — на него смотрит бот (debug/bot.gd), чтобы выйти из игры.
signal run_finished(result: String, stats: Dictionary)

const RUNS_DIR := "user://runs"

## Игровое время с запуска (сумма delta). Настенные часы не годятся: под --fixed-fps
## прогон идёт быстрее реального времени, и «5 минут» превращаются в 2 секунды.
var _game_time: float = 0.0
var _last_check: float = 0.0
var _last_x: float = 0.0
var _still_since: float = 0.0
var _stuck_logged: float = 0.0
## Сцена, к которой привязан текущий забег (перезагрузка = новая сцена).
var _scene: Node = null
var _attempt_started: float = 0.0


func _ready() -> void:
	_reset_stats()
	_attempt_started = 0.0
	get_tree().node_added.connect(_on_node_added)
	_last_check = 0.0
	# Первую сцену ловим вручную: node_added по корню сцены уже прошёл до нашей подписки.
	_hook_scene.call_deferred()


func _reset_stats() -> void:
	stats = {
		"level": "",
		"result": "",
		"attempts": 0,
		"deaths": 0,
		"reloads": 0,
		"corpses_spawned": 0,
		"corpses_buried": 0,
		"cannon_shots": 0,
		"stuck_events": [],
		"time_s": 0.0,
		"attempt_time_s": 0.0,
	}


# ============================================================================
# ПОДПИСКИ
# ============================================================================
## Новый узел в дереве: подписываемся на всё интересное один раз, по факту появления.
func _on_node_added(node: Node) -> void:
	if node.is_in_group(&"player"):
		if node.has_signal(&"died") and not node.is_connected(&"died", _on_player_died):
			node.connect(&"died", _on_player_died)
	if node.is_in_group(&"corpses"):
		stats["corpses_spawned"] = int(stats["corpses_spawned"]) + 1
	if node.is_in_group(&"pits"):
		if node.has_signal(&"section_filled") and not node.is_connected(&"section_filled", _on_section_filled):
			node.connect(&"section_filled", _on_section_filled)
	if node.has_signal(&"fire_started") and node.is_in_group(&"carryables"):
		# Пушка: её сигнал выстрела. Одна пушка — один выстрел, но считаем на всякий случай.
		if not node.is_connected(&"fire_started", _on_cannon_fired):
			node.connect(&"fire_started", _on_cannon_fired)
	if node.is_in_group(&"level_controller"):
		if node.has_signal(&"level_won") and not node.is_connected(&"level_won", _on_level_won):
			node.connect(&"level_won", _on_level_won)
		if node.has_signal(&"level_failed") and not node.is_connected(&"level_failed", _on_level_failed):
			node.connect(&"level_failed", _on_level_failed)


## Поймать уже существующую сцену после старта автолоада.
func _hook_scene() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	_scene = scene
	stats["level"] = scene.name
	stats["attempts"] = int(stats["attempts"]) + 1
	# Пройтись по уже живым узлам (node_added для них мы пропустили).
	for node in get_tree().get_nodes_in_group(&"player"):
		_on_node_added(node)
	for node in get_tree().get_nodes_in_group(&"corpses"):
		_on_node_added(node)
	for node in get_tree().get_nodes_in_group(&"pits"):
		_on_node_added(node)
	for node in get_tree().get_nodes_in_group(&"level_controller"):
		_on_node_added(node)


func _on_player_died(_who: Node) -> void:
	stats["deaths"] = int(stats["deaths"]) + 1
	var who := _who as Node2D
	var where := Vector2.ZERO if who == null else who.global_position
	_log("смерть №%d (t=%.1f c) на x=%.0f y=%.0f" % [int(stats["deaths"]), _elapsed(), where.x, where.y])


func _on_section_filled(_index: int) -> void:
	stats["corpses_buried"] = int(stats["corpses_buried"]) + 1


func _on_cannon_fired() -> void:
	stats["cannon_shots"] = int(stats["cannon_shots"]) + 1


func _on_level_won() -> void:
	_finish("win")


func _on_level_failed(reason: String) -> void:
	stats["fail_reason"] = reason
	# Провал не заканчивает забег: уровень перезагрузится и бот попробует снова.
	_log("провал: %s (t=%.1f c)" % [reason, _elapsed()])


# ============================================================================
# ТИК: перезагрузки и «застрял»
# ============================================================================
func _process(delta: float) -> void:
	_game_time += delta
	var scene := get_tree().current_scene
	if scene != null and scene != _scene:
		_scene = scene
		stats["reloads"] = int(stats["reloads"]) + 1
		stats["attempts"] = int(stats["attempts"]) + 1
		_attempt_started = _game_time
		_still_since = 0.0
		_log("новая попытка №%d" % int(stats["attempts"]))
	_watch_stuck()


## «Застрял»: герой жив, но X не меняется уже STUCK_SECONDS. Пишем один раз, потом молчим
## STUCK_COOLDOWN, чтобы лог не забили одинаковые строки.
const STUCK_SECONDS := 15.0
const STUCK_EPSILON := 40.0
const STUCK_COOLDOWN_MS := 20000

func _watch_stuck() -> void:
	var now := _game_time
	if now - _last_check < 1.0:
		return
	_last_check = now
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	if player == null or player.get(&"is_dead") == true:
		_still_since = 0.0
		return
	var x := player.global_position.x
	if absf(x - _last_x) > STUCK_EPSILON:
		_last_x = x
		_still_since = now
		return
	if _still_since <= 0.0:
		_still_since = now
		return
	var still_for := now - _still_since
	if still_for < STUCK_SECONDS:
		return
	if now - _stuck_logged < STUCK_COOLDOWN_MS / 1000.0:
		return
	_stuck_logged = now
	var event := {
		"at_s": snappedf(_elapsed(), 0.1),
		"x": snappedf(x, 1.0),
		"seconds_still": snappedf(still_for, 0.1),
		"carrying": str(_carrying_name(player)),
	}
	(stats["stuck_events"] as Array).append(event)
	_log("ЗАСТРЯЛ на x=%.0f уже %.0f c (в руках: %s)" % [x, still_for, event["carrying"]])


func _carrying_name(player: Node) -> String:
	if not player.has_method(&"carried_item"):
		return "?"
	var item: Node = player.call(&"carried_item")
	if item == null:
		return "пусто"
	return String(item.name)


# ============================================================================
# ИТОГ
# ============================================================================
## Забег закончен: досчитать время, записать файл, напечатать строку, отдать сигнал.
func _finish(kind: String) -> void:
	if result != "":
		return
	result = kind
	stats["result"] = kind
	stats["time_s"] = snappedf(_elapsed(), 0.1)
	stats["attempt_time_s"] = snappedf(_attempt_elapsed(), 0.1)
	if Balance.cfg != null and Balance.cfg.telemetry_write_files:
		_write_json()
	if Balance.cfg == null or Balance.cfg.telemetry_print:
		print("[TELEMETRY] RESULT ", JSON.stringify(stats, "", false))
	run_finished.emit(kind, stats)


## Новый уровень начинается: обнуляем итог и счётчики попыток. Без этого после победы
## result остаётся "win", и бот (он смотрит на result) замирает на следующем уровне.
func begin_level(level_id: int, title: String) -> void:
	result = ""
	stats["result"] = ""
	stats["deaths"] = 0
	stats["reloads"] = 0
	stats["corpses_spawned"] = 0
	stats["corpses_buried"] = 0
	stats["cannon_shots"] = 0
	stats["attempts"] = 0
	stats["time_s"] = 0.0
	(stats["stuck_events"] as Array).clear()
	stats["level_id"] = level_id
	stats["level_title"] = title
	_attempt_started = _game_time
	_still_since = 0.0
	_stuck_logged = 0.0
	_log("уровень %d «%s» — поехали" % [level_id, title])


## Забег сдан (бот не смог): фиксируем как есть — это тоже метрика.
func give_up(reason: String = "bot_gave_up") -> void:
	if result != "":
		return
	stats["fail_reason"] = reason
	_finish("timeout")


func _write_json() -> void:
	DirAccess.make_dir_recursive_absolute(RUNS_DIR)
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var path := "%s/run_%s.json" % [RUNS_DIR, stamp]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("Telemetry: не смог открыть %s" % path)
		return
	f.store_string(JSON.stringify(stats, "  ", false))
	f.close()
	_log("метрики записаны: %s" % path)


func _elapsed() -> float:
	return _game_time


func _attempt_elapsed() -> float:
	return _game_time - _attempt_started


func _log(text: String) -> void:
	print("[TELEMETRY] %s" % text)
