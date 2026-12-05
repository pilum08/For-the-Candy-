extends Node
## АВТОЛОАД Bot — автоплей для тестов баланса (этап 1).
##
## ЗАЧЕМ: проходить уровень без человека, чтобы мерить время, смерти и расход трупов.
## В обычной игре выключен: включается только аргументом командной строки --bot
## (после разделителя --) или из кода (Bot.enabled = true).
##
## ЧТО УМЕЕТ (v1, «тупой но живой»):
##   * драться: подходит на дистанцию и кидает камни с баллистической поправкой;
##   * таскать трупы к яме и швырять их в незаполненные секции;
##   * брать пушку и стрелять по башне ядром (одна попытка — пушка одноразовая);
##   * ходить вправо, чтобы дотриггерить волны, если трупов не хватает.
##
## ЧЕГО НЕ УМЕЕТ (честно, для отчёта): не прыгает через препятствия, не уклоняется,
## не переигрывает после промаха ядром (сдаётся и пишет об этом в метрики).
## Улучшать — этап 8 (баланс) и этап 2 (рестарт уровня).

## Включён ли бот. Ставится в _ready по аргументу командной строки.
var enabled: bool = false
## Печатать состояние раз в PING_INTERVAL секунд.
var verbose: bool = true

## Как часто бот «думает», с. Между думами только отпускает нажатия.
const THINK_INTERVAL := 0.1
## Тап действия (нажать и отпустить): сколько секунд держим кнопку.
const TAP_HOLD := 0.12
## Дистанция, с которой бот начинает драться.
const FIGHT_RANGE := 900.0
## Дистанция, которую бот старается держать от моба.
const KEEP_DISTANCE := 300.0
## Радиус, в котором бот жмёт E (зона подбора у героя ~190 px, берём с запасом).
const PICK_RANGE := 150.0
## Где бот стоит, чтобы бросать трупы в яму (чуть правее правого края ямы).
const DUMP_STAND_OFFSET := 90.0
## Откуда бот стреляет по башне: на столько левее башни он встаёт.
const TOWER_STAND_BACK := 830.0
## Сколько секунд ждать после выстрела ядром, прежде чем признать провал.
const AFTER_SHOT_WAIT := 12.0
## Общий лимит времени забега, с: дольше — сдаёмся и пишем метрику.
## Меняется аргументом --bot-timeout=<секунды> (удобно для коротких прогонов).
var max_run_seconds: float = 900.0
## Как часто печатать строку состояния, с.
const PING_INTERVAL := 5.0
## Гравитация трупа в полёте: RigidBody2D берёт гравитацию проекта (Godot по умолчанию 980).
const CORPSE_GRAVITY := 980.0

enum Mode { IDLE, FIGHT, FETCH_CORPSE, DUMP_CORPSE, FETCH_CANNON, FETCH_SPEAR, SHOOT_TOWER, ROAM }

var _mode: Mode = Mode.IDLE
var _think_timer: float = 0.0
## Действия, которые сейчас «зажаты» тапом: имя → сколько секунд ещё держать.
var _tap_left: Dictionary = {}
var _ping_timer: float = 0.0
## Скриншоты для проверки визуала без ручного тыканья: аргумент --shot=2,6 (секунды от старта).
## Пишет user://shots/shot_<n>.png. Нужен не боту, а мне/тебе для проверки картинки.
var _shot_times: Array = []
var _shot_t: float = 0.0
var _shot_next: int = 0
## Тест быстрого рестарта: --restart-at=3 — на указанной секунде нажать R по-настоящему
## (через InputEventKey, чтобы событие дошло до LevelController._unhandled_input).
var _restart_at: float = -1.0
var _restart_done: bool = false
## Тест перехода между уровнями: --win-at=3 — на этой секунде объявить победу.
var _win_at: float = -1.0
var _win_done: bool = false
## Тестовый спавн новых мобов рядом с героем (--spawn-test): посмотреть, как они выглядят.
var _spawn_test: bool = false
var _spawn_done: bool = false
## Тест босса: --boss-test по очереди делает его уязвимым и бьёт.
var _boss_test: bool = false
var _boss_step: int = 0
## Телепорт героя: --at=X ставит его в эту точку (посмотреть дальнюю часть уровня).
var _teleport_x: float = 0.0
var _teleport_done: bool = false
## --pit-full: сразу закинуть по трупу в каждую пустую секцию (замер финала уровня).
var _pit_full_test: bool = false
var _pit_full_done: bool = false
## Тесты кнопок: удар копьём и пауза.
var _poke_test: bool = false
var _poke_done: bool = false
var _pause_at: float = -1.0
var _pause_step: int = 0
## Тест броска копья: --throw-spear=N — на этой секунде швырнуть копьё вправо и
## проследить, куда оно упадёт (не проваливается ли сквозь землю).
## --spear: выдать копьё в руки (делается на первом кадре, а не в _ready:
## Game грузит прогресс позже, чем Bot._ready, и обнулял флаг).
var _want_spear: bool = false
## --mute-toggle: на этой секунде переключить звук (проверка settings.cfg).
var _mute_at: float = -1.0
## --corpse-test=N: на этой секунде бросить труп в моба (проверка разлёта).
var _corpse_test_at: float = -1.0
## --corpse-pit=N: бросить трупы сверху в яму (проверка заполнения).
var _corpse_pit_at: float = -1.0
var _throw_spear_at: float = -1.0
var _throw_spear_left: float = 0.0

## Время с момента выстрела ядром (ждём победу) и флаг «ядро уже улетело».
var _shot_wait: float = -1.0
## Кэш ссылок: сцена перезагружается, поэтому всё берём заново каждый дум.
var _player: Node2D = null
## Текущая сцена: сменилась — отпускаем все клавиши. Ввод переживает перезагрузку уровня,
## и зажатый из прошлого уровня "shoot" съедал первое нажатие (just_pressed не срабатывал).
var _scene_ref: Node = null
## До какого игрового времени не подбирать трупы (после «бросил, чтобы подраться»).
var _pickup_blocked_until: float = 0.0


func _ready() -> void:
	var user_args := OS.get_cmdline_user_args()
	enabled = user_args.has("--bot")
	verbose = enabled and not user_args.has("--bot-quiet")
	for arg in user_args:
		if arg.begins_with("--bot-timeout="):
			max_run_seconds = maxf(float(arg.get_slice("=", 1)), 10.0)
		if arg.begins_with("--shot="):
			for part in String(arg.get_slice("=", 1)).split(","):
				_shot_times.append(float(part))
		if arg.begins_with("--restart-at="):
			_restart_at = float(arg.get_slice("=", 1))
		if arg.begins_with("--win-at="):
			_win_at = float(arg.get_slice("=", 1))
		if arg == "--spawn-test":
			_spawn_test = true
		if arg == "--boss-test":
			_boss_test = true
		if arg == "--pit-full":
			_pit_full_test = true
		if arg.begins_with("--at="):
			_teleport_x = float(arg.get_slice("=", 1))
		if arg == "--spear":
			_want_spear = true
		if arg.begins_with("--corpse-pit="):
			_corpse_pit_at = float(arg.get_slice("=", 1))
		if arg.begins_with("--corpse-test="):
			_corpse_test_at = float(arg.get_slice("=", 1))
		if arg.begins_with("--mute-toggle="):
			_mute_at = float(arg.get_slice("=", 1))
		if arg == "--poke-test":
			_poke_test = true
		if arg.begins_with("--throw-spear="):
			_throw_spear_at = float(arg.get_slice("=", 1))
		if arg.begins_with("--pause-at="):
			_pause_at = float(arg.get_slice("=", 1))
	set_physics_process(true)
	# Скриншоты должны сниматься и на паузе (--shot вместе с --pause-at):
	# иначе таймер снимков замирает вместе с деревом.
	if not _shot_times.is_empty():
		process_mode = Node.PROCESS_MODE_ALWAYS
	if enabled:
		print("[BOT] автоплей включён (аргумент --bot), лимит %.0f c" % max_run_seconds)
		Telemetry.run_finished.connect(_on_run_finished)


func _physics_process(delta: float) -> void:
	var scene := get_tree().current_scene
	if scene != _scene_ref:
		_scene_ref = scene
		_release_all()   # новый уровень: не тащим зажатые клавиши с прошлого
	_tick_taps(delta)
	_tick_shots(delta)
	_tick_restart()
	_tick_win_test()
	_tick_spawn_test()
	_tick_boss_test()
	_tick_pit_full_test()
	_tick_teleport()
	_tick_poke_test()
	_tick_pause_test()
	_tick_want_spear()
	_tick_mute()
	_tick_corpse_test()
	_tick_corpse_pit()
	_tick_throw_spear(delta)
	if not enabled:
		return
	if _shot_wait >= 0.0:
		_shot_wait += delta
		if _shot_wait > AFTER_SHOT_WAIT:
			_give_up("ядро не свалило башню")
			return
	_think_timer -= delta
	if _think_timer > 0.0:
		return
	_think_timer = THINK_INTERVAL
	_think()
	if verbose:
		_ping_timer -= THINK_INTERVAL
		if _ping_timer <= 0.0:
			_ping_timer = PING_INTERVAL
			_ping()


## Строка состояния раз в PING_INTERVAL: по ней видно, где бот застрял и почему.
func _ping() -> void:
	var player := get_tree().get_first_node_in_group(&"player")
	if player == null:
		return
	var pit := get_tree().get_first_node_in_group(&"pits")
	var free_corpses := 0
	for c in get_tree().get_nodes_in_group(&"corpses"):
		if is_instance_valid(c) and c.get(&"_carrier") == null:
			free_corpses += 1
	var carried: Node = player.call(&"carried_item")
	print("[BOT] x=%d hp=%s режим=%s трупов=%d яма=%d/%d врагов=%d руки=%s" % [
		int(player.global_position.x),
		str(player.get(&"hp")),
		_mode_name(_mode),
		free_corpses,
		_filled_sections(pit),
		_sections(pit).size(),
		get_tree().get_nodes_in_group(&"enemies").size(),
		"пусто" if carried == null else String(carried.name),
	])


# ============================================================================
# ВВОД: тапы и удержания
# ============================================================================## Нажать действие на TAP_HOLD секунд (для just_pressed). Повторный вызов, пока кнопка зажата,
## ничего не делает — иначе is_action_just_pressed не сработает.
func _tick_taps(delta: float) -> void:
	if _tap_left.is_empty():
		return
	for action in _tap_left.keys():
		_tap_left[action] = float(_tap_left[action]) - delta
		if float(_tap_left[action]) <= 0.0:
			Input.action_release(action)
			_tap_left.erase(action)


## Скриншоты по расписанию --shot=...: снимаем кадр и кладём в user://shots.
func _tick_shots(delta: float) -> void:
	if _shot_next >= _shot_times.size():
		return
	_shot_t += delta
	if _shot_t < float(_shot_times[_shot_next]):
		return
	var index := _shot_next
	_shot_next += 1
	_save_shot(index)


## Тест быстрого рестарта (--restart-at=N): шлём настоящее событие клавиши R.
func _tick_restart() -> void:
	if _restart_at < 0.0 or _restart_done:
		return
	if Telemetry._elapsed() < _restart_at:
		return
	_restart_done = true
	print("[TEST] жму R (restart есть в InputMap: %s)" % str(InputMap.has_action(&"restart")))
	var press := InputEventKey.new()
	press.physical_keycode = KEY_R
	press.pressed = true
	Input.parse_input_event(press)
	await get_tree().process_frame
	var release := InputEventKey.new()
	release.physical_keycode = KEY_R
	release.pressed = false
	Input.parse_input_event(release)


## Тест перехода между уровнями (--win-at=N): ломаем башню — она отдаёт копьё и запускает
## победу, Game должен перевести на следующий уровень. Так проверяется вся цепочка.
func _tick_win_test() -> void:
	if _win_at < 0.0 or _win_done:
		return
	if Telemetry._elapsed() < _win_at:
		return
	_win_done = true
	var tower := get_tree().get_first_node_in_group(&"tower")
	if tower != null and tower.has_method(&"apply_damage"):
		print("[TEST] ломаю башню")
		tower.call(&"apply_damage", 99999.0)
		return
	var controller := get_tree().get_first_node_in_group(&"level_controller")
	if controller != null:
		print("[TEST] принудительная победа")
		controller.call(&"win")


## Тестовый спавн: по одному мобу каждого нового вида рядом с героем.
func _tick_spawn_test() -> void:
	if not _spawn_test or _spawn_done:
		return
	if Telemetry._elapsed() < 2.0:
		return
	_spawn_done = true
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	if player == null:
		return
	var scenes := ["res://Enemy_jumper.tscn", "res://Enemy_spitter.tscn", "res://Enemy_tank.tscn", "res://Enemy_ranged.tscn"]
	for i in scenes.size():
		var mob := (load(scenes[i]) as PackedScene).instantiate() as Node2D
		get_tree().current_scene.add_child(mob)
		mob.global_position = player.global_position + Vector2(150.0 + i * 130.0, -200.0)
	print("[TEST] заспавнил тестовых мобов")


## Телепорт героя (--at=X): один раз, через секунду после старта.
func _tick_teleport() -> void:
	if _teleport_done or _teleport_x == 0.0:
		return
	if Telemetry._elapsed() < 1.0:
		return
	_teleport_done = true
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	if player != null:
		player.global_position.x = _teleport_x
		print("[TEST] герой телепортирован на x=%.0f" % _teleport_x)


## Тест босса: 3 цикла «сделать уязвимым → ударить». Проверяет всю цепочку до смерти и победы.
func _tick_boss_test() -> void:
	if not _boss_test or _boss_step >= 6:
		return
	var t := Telemetry._elapsed()
	if t < 2.5 + float(_boss_step) * 0.7:
		return
	var boss := get_tree().get_first_node_in_group(&"boss")
	if boss == null:
		_boss_step = 6
		return
	if _boss_step % 2 == 0:
		# Настоящий путь: кидаем труп в миску, босс сам должен начать жевать.
		var corpse := (load("res://Corpse.tscn") as PackedScene).instantiate() as Node2D
		get_tree().current_scene.add_child(corpse)
		corpse.global_position = (boss as Node2D).global_position + Vector2(-109.0, -320.0)
		print("[TEST] труп брошен в миску (шаг %d)" % _boss_step)
	else:
		boss.call(&"take_hit", 1.0, Vector2.RIGHT)
		print("[TEST] удар по боссу, hp=%s" % str(boss.get(&"hp")))
	_boss_step += 1


## Удар копьём: ждём копьё в руках и бьём по ближайшему мобу.
func _tick_poke_test() -> void:
	if not _poke_test or _poke_done:
		return
	if Telemetry._elapsed() < 3.2:
		return
	var player := get_tree().get_first_node_in_group(&"player")
	if player == null:
		return
	var item: Node = player.call(&"carried_item")
	if item == null or not item.has_method(&"poke"):
		return
	_poke_done = true
	var nearest: Node2D = null
	var best := INF
	for e in get_tree().get_nodes_in_group(&"enemies"):
		if not is_instance_valid(e):
			continue
		var d: float = (e as Node2D).global_position.distance_to((player as Node2D).global_position)
		if d < best:
			best = d
			nearest = e
	print("[TEST] бью копьём: мобов %d, ближайший на %.0f px" % [
		get_tree().get_nodes_in_group(&"enemies").size(), best])
	if nearest != null:
		(player as Node2D).set(&"aim_override", nearest.global_position)
	item.call(&"poke")


## Пауза по Esc: нажать, проверить, отпустить.
## Выдать копьё в руки, когда мир уже точно готов (см. _want_spear).
func _tick_want_spear() -> void:
	if not _want_spear:
		return
	var player: Node = get_tree().get_first_node_in_group(&"player")
	if player == null:
		return
	_want_spear = false
	var game := get_node_or_null(^"/root/Game")
	if game != null:
		game.set(&"has_spear", true)
	if player.call(&"carried_item") != null:
		print("[TEST] копьё уже в руках")
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	var spear := (preload("res://Spear.tscn") as PackedScene).instantiate()
	scene.add_child(spear)
	if spear is Node2D:
		(spear as Node2D).global_position = (player as Node2D).global_position
	var taken: bool = bool(player.call(&"take_item", spear))
	print("[TEST] копьё выдано: %s" % taken)


## Переключить звук на заданной секунде (проверка настроек, см. --mute-toggle=N).
## Бросить труп в моба (см. --corpse-test=N): проверка смертельного броска и разлёта на части.
## Бросить трупы сверху в яму (см. --corpse-pit=N): проверка, что они падают внутрь,
## а не разлетаются на части в воздухе.
func _tick_corpse_pit() -> void:
	if _corpse_pit_at < 0.0 or Telemetry._elapsed() < _corpse_pit_at:
		return
	_corpse_pit_at = -1.0
	var scene := get_tree().current_scene
	var pit := get_tree().get_first_node_in_group(&"pits") as Node2D
	if scene == null or pit == null:
		return
	var half := float(pit.get(&"pit_width")) * 0.5
	var count := int(pit.get(&"section_count"))
	for i in count + 1:
		var corpse := (load("res://Corpse.tscn") as PackedScene).instantiate() as RigidBody2D
		scene.add_child(corpse)
		var x := pit.global_position.x - half + half * 2.0 * (float(i) + 0.5) / float(count)
		corpse.global_position = Vector2(x, -320.0)
		corpse.call(&"launch", Vector2(0.0, 1.0), 520.0)
		corpse.rotation = 0.0
	print("[TEST] в яму брошено %d трупов сверху" % (count + 1))


func _tick_corpse_test() -> void:
	if _corpse_test_at < 0.0 or Telemetry._elapsed() < _corpse_test_at:
		return
	_corpse_test_at = -1.0
	var scene := get_tree().current_scene
	var player: Node2D = get_tree().get_first_node_in_group(&"player") as Node2D
	if scene == null or player == null:
		return
	var enemy := (load("res://Enemy.tscn") as PackedScene).instantiate() as Node2D
	scene.add_child(enemy)
	enemy.global_position = player.global_position + Vector2(560.0, -100.0)
	var corpse := (load("res://Corpse.tscn") as PackedScene).instantiate() as RigidBody2D
	scene.add_child(corpse)
	corpse.global_position = player.global_position + Vector2(140.0, -90.0)
	corpse.call(&"launch", Vector2.RIGHT, 1200.0)
	print("[TEST] труп брошен в моба на x=%.0f" % (player.global_position.x + 140.0))


func _tick_mute() -> void:
	if _mute_at < 0.0 or Telemetry._elapsed() < _mute_at:
		return
	_mute_at = -1.0
	var settings := get_node_or_null(^"/root/Settings")
	if settings == null:
		print("[TEST] автолоада Settings нет")
		return
	settings.call(&"toggle")
	print("[TEST] звук переключён, теперь %s" % ("ВЫКЛ" if bool(settings.get(&"is_muted")) else "ВКЛ"))


func _tick_throw_spear(delta: float) -> void:
	if _throw_spear_at >= 0.0 and Telemetry._elapsed() >= _throw_spear_at:
		_throw_spear_at = -1.0
		var player := get_tree().get_first_node_in_group(&"player")
		if player == null:
			return
		var item: Node = player.call(&"carried_item")
		if item == null:
			print("[TEST] копья в руках нет")
			return
		print("[TEST] бросаю копьё справа от героя")
		player.call(&"_use_item")
		_throw_spear_left = 4.0
		return
	if _throw_spear_left > 0.0:
		_throw_spear_left -= delta
		var spear: Node = get_tree().current_scene.get_node_or_null(^"Spear") if get_tree().current_scene != null else null
		if spear is RigidBody2D:
			var body := spear as RigidBody2D
			print("[TEST] копьё: pos=%.0f,%.0f скор=%.0f,%.0f слой=%d маска=%d" % [
				body.global_position.x, body.global_position.y,
				body.linear_velocity.x, body.linear_velocity.y,
				body.collision_layer, body.collision_mask])
		if _throw_spear_left <= 0.0:
			print("[TEST] конец наблюдения за копьём, пробую подобрать")
			var p2: Node = get_tree().get_first_node_in_group(&"player")
			if p2 != null and spear != null:
				var back: bool = bool(p2.call(&"take_item", spear))
				print("[TEST] подобрал копьё обратно: %s" % back)


func _tick_pause_test() -> void:
	if _pause_at < 0.0 or _pause_step >= 2:
		return
	if Telemetry._elapsed() < _pause_at + float(_pause_step) * 0.4:
		return
	print("[TEST] pause в InputMap: %s" % str(InputMap.has_action(&"pause")))
	var press := InputEventKey.new()
	press.physical_keycode = KEY_ESCAPE
	press.pressed = true
	Input.parse_input_event(press)
	_pause_step += 1
	await get_tree().create_timer(0.25).timeout
	print("[TEST] Esc → paused=%s" % str(get_tree().paused))
	var release := InputEventKey.new()
	release.physical_keycode = KEY_ESCAPE
	release.pressed = false
	Input.parse_input_event(release)


## --pit-full: в каждую ПУСТУЮ секцию падает труп. Дальше бот играет обычным путём:
## яма полная → пушка → выстрел по башне. Так проверяется финал без фарма.
func _tick_pit_full_test() -> void:
	if not _pit_full_test or _pit_full_done:
		return
	if Telemetry._elapsed() < 2.0:
		return
	_pit_full_done = true
	var pit := get_tree().get_first_node_in_group(&"pits")
	if pit == null:
		return
	var corpse_scene := load("res://Corpse.tscn") as PackedScene
	for s in _sections(pit):
		if not is_instance_valid(s) or int(s.get(&"state")) != 0:
			continue
		var width := float(s.get(&"section_width"))
		var corpse := corpse_scene.instantiate() as Node2D
		get_tree().current_scene.add_child(corpse)
		corpse.global_position = Vector2(
			(s as Node2D).global_position.x + width * 0.5,
			(s as Node2D).global_position.y - 320.0)
	print("[TEST] трупы сброшены во все пустые секции")


func _save_shot(index: int) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null:
		return
	DirAccess.make_dir_recursive_absolute("user://shots")
	var path := "user://shots/shot_%d.png" % index
	image.save_png(path)
	print("[SHOT] %s" % path)


func _tap(action: StringName) -> void:
	if _tap_left.has(action):
		return
	Input.action_press(action)
	_tap_left[action] = TAP_HOLD


func _hold(action: StringName) -> void:
	if not _tap_left.has(action):
		Input.action_press(action)


func _release(action: StringName) -> void:
	if _tap_left.has(action):
		_tap_left.erase(action)
	Input.action_release(action)


func _release_all() -> void:
	for action in [&"move_left", &"move_right", &"shoot", &"interact"]:
		_release(action)


## Идти к X: жмём одно направление, другое отпускаем.
## Пока яма не заполнена, левее её правого края не идём — там смерть.
func _move_to_x(target_x: float, dead_zone: float = 16.0) -> void:
	var pit: Node = get_tree().get_first_node_in_group(&"pits")
	if pit != null and not _is_pit_full(pit):
		target_x = maxf(target_x, _walk_left_limit(pit))
	var dx := target_x - _player.global_position.x
	if absf(dx) <= dead_zone:
		_release(&"move_left")
		_release(&"move_right")
		return
	if dx > 0.0:
		_release(&"move_left")
		_hold(&"move_right")
	else:
		_release(&"move_right")
		_hold(&"move_left")


## Целимся: говорим герою точку прицела (курсор мыши в headless недоступен).
func _aim_at(point: Vector2) -> void:
	_player.set("aim_override", point)


# ============================================================================
# ДУМА
# ============================================================================
func _think() -> void:
	if Telemetry.result != "":
		return
	_player = get_tree().get_first_node_in_group(&"player")
	if _player == null:
		return
	if _player.global_position.y > 34.0:
		print("[BOT] ПАДАЮ в яму: x=%.0f режим=%s" % [_player.global_position.x, _mode_name(_mode)])
	if _player.get(&"is_dead") == true:
		_release_all()
		return
	if Telemetry._elapsed() > max_run_seconds:
		_give_up("лимит времени забега")
		return

	var carried: Node = _player.call(&"carried_item")
	# ЖИВУЧЕСТЬ: с трупом в руках нельзя стрелять, а моб догоняет — кладём труп и дерёмся.
	# Без этого бот умирал ровно на бросании трупа в яму: стоит на месте, ловит два удара.
	if carried != null and not _is_script(carried, "Spear.gd") and not _is_cannon(carried):
		var threat := _nearest_enemy()
		if threat != null and _dist_to(threat) < 240.0:
			_release(&"shoot")
			_pickup_blocked_until = Telemetry._elapsed() + 5.0
			_tap(&"interact")
			return
	if carried != null and _is_script(carried, "Spear.gd"):
		_throw_spear()
		return
	if carried != null and _is_cannon(carried):
		_shoot_tower(carried)
		return
	if carried != null:
		_dump_corpse(carried)
		return

	var pit: Node = get_tree().get_first_node_in_group(&"pits")
	var pit_full := pit == null or _is_pit_full(pit)
	var enemy := _nearest_enemy()
	var corpse := _nearest_free_corpse(pit)

	# 0) Свободные руки и моб рядом — сначала драка. Иначе бот уходил за пушкой через пол-уровня
	#    и получал в спину: мобы идут с той же скоростью, что и он с грузом.
	if enemy != null and _dist_to(enemy) < (900.0 if pit_full else 420.0):
		_fight(enemy)
		return

	# 1) Пушка уже взята и лежит где-то? Нет — сначала трупы в яму.
	if pit_full:
		var cannon := _find_cannon()
		_fetch_cannon(cannon)
		return

	# 2) Есть труп под ногами — тащим в яму (если не прижали враги вплотную).
	if corpse != null and Telemetry._elapsed() >= _pickup_blocked_until \
			and (enemy == null or _dist_to(enemy) > FIGHT_RANGE * 0.55):
		_fetch(corpse, Mode.FETCH_CORPSE)
		return

	# 2.5) Лежит своё копьё — подберём: это оружие, а не мусор.
	var spear := _find_spear()
	if spear != null and (enemy == null or _dist_to(enemy) > FIGHT_RANGE * 0.6):
		_fetch(spear, Mode.FETCH_SPEAR)
		return

	# 3) Есть враг — дерёмся.
	if enemy != null and _dist_to(enemy) <= FIGHT_RANGE:
		_fight(enemy)
		return

	# 4) Пусто: идём к башне будить спавн, но не вплотную.
	var x: float = _player.global_position.x
	if x < 1350.0:
		_set_mode(Mode.ROAM)
		_move_to_x(1350.0, 40.0)
		_release(&"shoot")
		return
	_set_mode(Mode.IDLE)
	_release_all()


# ============================================================================
# РЕЖИМЫ
# ============================================================================
func _fight(enemy: Node2D) -> void:
	_set_mode(Mode.FIGHT)
	var dist := _dist_to(enemy)
	# Держим дистанцию: подошли близко — отходим, далеко — подходим.
	var ex: float = enemy.global_position.x
	var px: float = _player.global_position.x
	var want := ex - px
	if dist < KEEP_DISTANCE:
		var away := px - signf(want) * 120.0
		# У края ямы отход упирается в предел — отходим в другую сторону, иначе зажимают.
		var pit: Node = get_tree().get_first_node_in_group(&"pits")
		if pit != null and not _is_pit_full(pit) and away < _walk_left_limit(pit):
			away = px + 160.0
		_move_to_x(away, 20.0)
	elif dist > KEEP_DISTANCE * 1.8:
		_move_to_x(ex, 60.0)
	else:
		_release(&"move_left")
		_release(&"move_right")
	# Баллистическая поправка: камень летит по дуге, целимся по решению уравнения.
	var from: Vector2 = _player.global_position + Vector2(0, -160)
	var to: Vector2 = enemy.global_position + Vector2(0, -90)
	var dir := _ballistic_dir(from, to, 900.0, 1400.0)
	_aim_at(from + dir * 800.0)
	_hold(&"shoot")


## Копьё в руках: бросаем в ближайшего моба (это оружие, а не груз). Нет цели — идём вправо.
func _throw_spear() -> void:
	_set_mode(Mode.FIGHT)
	var enemy := _nearest_enemy()
	if enemy == null:
		_move_to_x(_player.global_position.x + 240.0)
		return
	print("[BOT] кидаю копьё в %s" % String(enemy.name))
	_aim_at(enemy.global_position + Vector2(0, -90))
	_tap(&"shoot")


func _is_script(node: Node, script_file: String) -> bool:
	var script := node.get_script() as Script
	return script != null and String(script.resource_path).ends_with(script_file)


func _fetch(item: Node, mode: Mode) -> void:
	_set_mode(mode)
	var target: Vector2 = item.global_position
	if _dist_to(item) <= PICK_RANGE:
		_move_to_x(target.x, 12.0)
		_aim_at(target)
		_tap(&"interact")
		return
	_move_to_x(target.x, 30.0)


func _dump_corpse(corpse: Node) -> void:
	_set_mode(Mode.DUMP_CORPSE)
	var pit: Node = get_tree().get_first_node_in_group(&"pits")
	var section := _rightmost_empty_section(pit)
	if section == null:
		# Яма заполнена, а труп в руках — просто кладём его.
		_tap(&"interact")
		return
	# Встаём НА ЗАПОЛНЕННУЮ секцию рядом с целью: над пустой секцией пола нет, там смерть.
	var stand_x := maxf(_stand_for_section(pit, section), _walk_left_limit(pit))
	if absf(_player.global_position.x - stand_x) > 30.0:
		_move_to_x(stand_x, 20.0)
		_release(&"shoot")
		return
	_release(&"move_left")
	_release(&"move_right")
	# Труп летит по дуге (RigidBody2D, гравитация проекта), поэтому целимся с баллистической
	# поправкой и заведомо далеко (distance >= throw_full_distance → скорость броска максимальная).
	var from: Vector2 = corpse.global_position
	var width := float(section.get(&"section_width"))
	var to := Vector2(section.global_position.x + width * 0.5, section.global_position.y + 10.0)
	var dir := _ballistic_dir(from, to, 1200.0, CORPSE_GRAVITY)
	_aim_at(from + dir * 1200.0)
	_tap(&"shoot")


func _shoot_tower(cannon: Node) -> void:
	_set_mode(Mode.SHOOT_TOWER)
	var tower: Node2D = get_tree().get_first_node_in_group(&"tower")
	if tower == null:
		_give_up("башни нет")
		return
	var stand_x: float = tower.global_position.x - TOWER_STAND_BACK
	var dx: float = _player.global_position.x - stand_x
	if absf(dx) > 40.0:
		_move_to_x(stand_x, 30.0)
		_release(&"shoot")
		return
	_release(&"move_left")
	_release(&"move_right")
	# Целимся в середину корпуса башни (её хитбокс: от земли до -536 px).
	var from: Vector2 = cannon.global_position
	var to: Vector2 = tower.global_position + Vector2(0, -260)
	var dir := _ballistic_dir(from, to, 1450.0, 1400.0)
	_aim_at(from + dir * 1200.0)
	# Ждём, пока дуло довернётся (aim_speed_deg 360), и только потом жмём ЛКМ.
	if _shot_wait < 0.0:
		_shot_wait = 0.0
		await get_tree().create_timer(0.35).timeout
		_tap(&"shoot")


func _fetch_cannon(cannon: Node) -> void:
	if cannon == null:
		_give_up("пушка пропала, яма заполнена")
		return
	_fetch(cannon, Mode.FETCH_CANNON)


# ============================================================================
# ПОИСК ЦЕЛЕЙ
# ============================================================================
func _nearest_enemy() -> Node2D:
	var best: Node2D = null
	var best_d := INF
	for e in get_tree().get_nodes_in_group(&"enemies"):
		if not is_instance_valid(e):
			continue
		var d := _dist_to(e)
		if d < best_d:
			best_d = d
			best = e
	return best


## Свободный труп на земле (не в руках, не в яме).
func _nearest_free_corpse(pit: Node) -> Node2D:
	var best: Node2D = null
	var best_d := INF
	for c in get_tree().get_nodes_in_group(&"corpses"):
		if not is_instance_valid(c):
			continue
		if c.get(&"_carrier") != null:
			continue
		var p: Vector2 = c.global_position
		if pit != null and _inside_pit(pit, p) and p.y > 20.0:
			continue   # уже в яме — его не достать
		if pit != null and p.x < _walk_left_limit(pit) and not _is_pit_full(pit):
			continue   # за ямой, а яма ещё не заполнена — не дойдём (см. _move_to_x)
		var d := _dist_to(c)
		if d < best_d:
			best_d = d
			best = c
	return best


## Копьё, лежащее на земле (не в руках и не в полёте).
func _find_spear() -> Node2D:
	for item in get_tree().get_nodes_in_group(&"carryables"):
		if not is_instance_valid(item):
			continue
		if not _is_script(item, "Spear.gd"):
			continue
		if item.get(&"_carrier") != null:
			continue
		return item
	return null


func _find_cannon() -> Node2D:
	for item in get_tree().get_nodes_in_group(&"carryables"):
		if is_instance_valid(item) and _is_cannon(item) and item.get(&"_carrier") == null:
			return item
	return null


func _is_cannon(node: Node) -> bool:
	var script: Script = node.get_script()
	return script != null and String(script.resource_path).ends_with("Cannon.gd")


## Где встать, чтобы бросить труп в пустую секцию: на соседней ЗАПОЛНЕННОЙ секции
## (над пустой пола нет — туда падают). Нет соседей — с края ямы.
## ВАЖНО: у секции origin — её ЛЕВЫЙ край (Pit ставит их подряд от -pit_width/2), поэтому
## «центр» считается как x + width/2, а края — x и x + width. Раньше здесь считали x центром
## и точка «встать» уезжала на полсекции внутрь пустой дырки — бот падал в яму.
func _stand_for_section(pit: Node, section: Node2D) -> float:
	var width := float(section.get(&"section_width"))
	for s in _sections(pit):
		if not is_instance_valid(s) or s == section:
			continue
		if int(s.get(&"state")) == 0:
			continue   # пустая — не пол
		var dx: float = s.global_position.x - section.global_position.x
		if absf(dx) < 0.5 * width or absf(dx) > 1.5 * width:
			continue   # не соседняя
		if dx > 0.0:
			return s.global_position.x + 32.0            # соседка справа — встаём у её левого края
		return s.global_position.x + width - 32.0        # соседка слева — у её правого края
	return _pit_right_edge(pit) + DUMP_STAND_OFFSET


## Самое левое место, где ЕСТЬ ПОЛ. Считаем от правого края: идём влево, пока секции
## заполнены, и упираемся в первую ПУСТУЮ. Раньше здесь брался край самой левой заполненной
## секции — и бот спокойно шёл по пустым дыркам между ними и падал в яму (x=-900, y=93).
func _walk_left_limit(pit: Node) -> float:
	var sections := _sections(pit)
	if sections.is_empty():
		return _pit_right_edge(pit) + 40.0
	var sorted: Array = sections.duplicate()
	sorted.sort_custom(func(a, b): return (a as Node2D).global_position.x > (b as Node2D).global_position.x)
	for s in sorted:
		if not is_instance_valid(s):
			continue
		var width := float(s.get(&"section_width"))
		if int(s.get(&"state")) == 0:
			# Пол кончается на ПРАВОМ краю этой пустой секции — дальше не идём.
			return (s as Node2D).global_position.x + width + 25.0
	# Все заполнены — можно до левого края самой левой.
	var leftmost := sorted[sorted.size() - 1] as Node2D
	return leftmost.global_position.x + 25.0


## Самая правая ПУСТАЯ секция: яму заполняем справа налево, чтобы пол всегда был под ногами.
func _rightmost_empty_section(pit: Node) -> Node2D:
	var best: Node2D = null
	for s in _sections(pit):
		if not is_instance_valid(s):
			continue
		if int(s.get(&"state")) != 0:
			continue
		if best == null or (s as Node2D).global_position.x > best.global_position.x:
			best = s
	return best


func _nearest_empty_section(pit: Node) -> Node2D:
	if pit == null:
		return null
	var best: Node2D = null
	var best_d := INF
	var ref_x: float = _player.global_position.x if _player != null else 0.0
	for s in _sections(pit):
		if not is_instance_valid(s):
			continue
		if int(s.get(&"state")) != 0:   # PitSection.State.EMPTY == 0
			continue
		var center: float = s.global_position.x + float(s.get(&"section_width")) * 0.5
		var d := absf(center - ref_x)
		if d < best_d:
			best_d = d
			best = s
	return best


## Секции ямы (их создаёт Pit в рантайме; список — приватный, но читать его можно).
func _sections(pit: Node) -> Array:
	if pit == null or not is_instance_valid(pit):
		return []
	return pit.get(&"_sections")


## Сколько секций уже заполнено (для лога состояния).
func _filled_sections(pit: Node) -> int:
	var filled := 0
	for s in _sections(pit):
		if is_instance_valid(s) and int(s.get(&"state")) != 0:
			filled += 1
	return filled


func _is_pit_full(pit: Node) -> bool:
	if pit == null:
		return true
	return _nearest_empty_section(pit) == null


func _pit_right_edge(pit: Node) -> float:
	if pit == null:
		return 0.0
	return pit.global_position.x + float(pit.get(&"pit_width")) * 0.5


func _inside_pit(pit: Node, p: Vector2) -> bool:
	var half: float = float(pit.get(&"pit_width")) * 0.5
	return p.x > pit.global_position.x - half and p.x < pit.global_position.x + half


func _dist_to(node: Node2D) -> float:
	if _player == null or not is_instance_valid(node):
		return INF
	return _player.global_position.distance_to(node.global_position)


# ============================================================================
# БАЛЛИСТИКА
# ============================================================================
## Направление броска с поправкой на гравитацию: низкая дуга, чтобы попасть в точку to
## из точки from при начальной скорости v и гравитации g. Вне досягаемости — прямая линия.
func _ballistic_dir(from: Vector2, to: Vector2, v: float, g: float) -> Vector2:
	var dx := to.x - from.x
	var dy_up := -(to.y - from.y)   # вверх положительно
	var adx := absf(dx)
	if adx < 1.0:
		return Vector2(0.0, -1.0)
	var v2 := v * v
	var disc := v2 * v2 - g * (g * adx * adx + 2.0 * dy_up * v2)
	if disc < 0.0:
		return (to - from).normalized()
	var tan := (v2 - sqrt(disc)) / (g * adx)
	var dir := Vector2(signf(dx), -tan).normalized()
	return dir


# ============================================================================
# СЛУЖЕБНОЕ
# ============================================================================
func _set_mode(mode: Mode) -> void:
	if mode == _mode:
		return
	_mode = mode
	if verbose:
		print("[BOT] режим: %s" % _mode_name(mode))


func _mode_name(mode: Mode) -> String:
	match mode:
		Mode.IDLE: return "покой"
		Mode.FIGHT: return "бой"
		Mode.FETCH_CORPSE: return "несу труп"
		Mode.DUMP_CORPSE: return "бросаю труп в яму"
		Mode.FETCH_CANNON: return "иду за пушкой"
		Mode.FETCH_SPEAR: return "подбираю копьё"
		Mode.SHOOT_TOWER: return "стреляю по башне"
		Mode.ROAM: return "иду вправо за волнами"
	return "?"


func _on_run_finished(_result: String, _stats: Dictionary) -> void:
	_release_all()
	if not enabled:
		return
	if _win_at >= 0.0:
		return   # тестовый режим (--win-at): даём перейти на следующий уровень, а не выходим
	# Даём метрикам дописаться в файл и выходим — так заканчивается прогон в консоли/CI.
	await get_tree().create_timer(1.5).timeout
	get_tree().quit()


func _give_up(reason: String) -> void:
	if not enabled:
		return
	print("[BOT] сдаюсь: %s" % reason)
	_release_all()
	Telemetry.give_up(reason)
