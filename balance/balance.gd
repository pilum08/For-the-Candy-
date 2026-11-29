extends Node
## АВТОЛОАД Balance — единственная точка доступа к таблице чисел баланса.
##
## КАК ПОЛЬЗОВАТЬСЯ:
##     var b := Balance.cfg          # GameBalance (Resource), может быть null
##     if b != null: speed = b.player_speed
##
## cfg == null — файла баланса нет или он не загрузился: все скрипты работают на своих
## экспортах, как до этапа 1. Это аварийный откат, а не норма.
##
## Автолоады грузятся ДО главной сцены, поэтому в _ready() любого узла уровня Balance.cfg
## уже готов.

## Путь к файлу баланса. Хочешь другой пресет (например, «сложный») — поменяй здесь.
const BALANCE_PATH := "res://balance/game_balance.tres"

## Таблица баланса. null — не загрузилась (см. шапку).
var cfg: Resource = null


func _ready() -> void:
	_load_cfg()
	if cfg == null:
		push_warning("Balance: не удалось загрузить %s — работают экспорты сцен." % BALANCE_PATH)
	else:
		print("[BALANCE] загружен %s" % BALANCE_PATH)


## Перезагрузить таблицу на ходу (отладка: правка .tres без перезапуска игры).
func reload() -> void:
	_load_cfg()


func _load_cfg() -> void:
	cfg = null
	if not ResourceLoader.exists(BALANCE_PATH):
		return
	var res: Resource = load(BALANCE_PATH)
	if res != null:
		cfg = res
