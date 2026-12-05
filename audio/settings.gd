extends Node
## НАСТРОЙКИ ЗВУКА — единственное место, где включается и выключается звук игры.
##
## Зачем автолоад: переключатель стоит и в главном меню, и в паузе, а сама настройка должна
## жить дольше любой сцены. Все, кто хочет знать состояние, слушают сигнал mute_changed.
##
## ЧТО ДЕЛАЕТ:
##   * глушит/включает шину "Master" через AudioServer.set_bus_mute(...) — то есть глушится
##     ВСЁ сразу: эффекты, музыка, звуки интерфейса;
##   * хранит состояние в user://settings.cfg (ConfigFile, секция [audio], ключ muted) и
##     применяет его на старте, поэтому настройка переживает перезапуск и в браузере (в вебе
##     user:// живёт в IndexedDB).
##
## class_name намеренно не ставим — как у остальных автолоадов (Bot, Hints): тип не нужен,
## обращение идёт по имени узла Settings.

## Файл настроек. Отдельный от прогресса (user://progress.cfg у Game): звук — не прогресс.
const SETTINGS_PATH := "user://settings.cfg"
const SECTION := "audio"
const KEY_MUTE := "muted"
## Имя шины, которую глушим. В проекте одна шина — Master.
const MASTER_BUS := "Master"

## Настройка изменилась: true — звук выключен. Слушают кнопки меню и паузы.
signal mute_changed(muted: bool)

## Звук выключен? Значение читают кнопки, чтобы подписать себя правильно.
var is_muted: bool = false


func _ready() -> void:
	load_settings()
	_apply_to_bus()
	# Настройку могли поменять в другой сессии — 
	print("[SETTINGS] звук %s (user://settings.cfg)" % ("ВЫКЛ" if is_muted else "ВКЛ"))


## Переключить: включён → выключен и наоборот. Главная точка входа для кнопок.
func toggle() -> void:
	set_muted(not is_muted)


## Поставить конкретное состояние. Сохраняет на диск и сообщает подписчикам.
func set_muted(muted: bool) -> void:
	is_muted = muted
	_apply_to_bus()
	save_settings()
	mute_changed.emit(is_muted)
	print("[SETTINGS] звук %s" % ("ВЫКЛ" if is_muted else "ВКЛ"))


## Прочитать user://settings.cfg. Нет файла или он битый — остаётся «звук включён».
func load_settings() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(SETTINGS_PATH)
	if err != OK:
		is_muted = false
		return
	is_muted = bool(cfg.get_value(SECTION, KEY_MUTE, false))


## Записать user://settings.cfg. Ошибку только печатаем: играть это не мешает.
func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION, KEY_MUTE, is_muted)
	var err := cfg.save(SETTINGS_PATH)
	if err != OK:
		push_warning("Settings: не смог сохранить %s (код %d)" % [SETTINGS_PATH, err])


## Текст для кнопки: «ЗВУК: ВКЛ» / «ЗВУК: ВЫКЛ».
func mute_button_text() -> String:
	return "ЗВУК: ВЫКЛ" if is_muted else "ЗВУК: ВКЛ"


## Глушение шины Master. Индекс может быть -1, если шину переименовали — тогда ничего не делаем.
func _apply_to_bus() -> void:
	var index := AudioServer.get_bus_index(MASTER_BUS)
	if index < 0:
		push_warning("Settings: шина %s не найдена" % MASTER_BUS)
		return
	AudioServer.set_bus_mute(index, is_muted)
