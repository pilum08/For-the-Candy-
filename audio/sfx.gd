extends Node
## АВТОЛОАД Sfx — короткие звуки игры (этап 7).
##
## ЧТО ЛЕЖИТ: звуки-заглушки в res://audio/*.wav. Чтобы поставить свой звук, просто замените
## файл с тем же именем — код трогать не нужно. Список ниже — это и есть «имена событий»:
##
##   shoot       выстрел камнем (ЛКМ)
##   throw       бросок трупа или копья
##   enemy_die   смерть моба
##   death       смерть Дона
##   explosion   взрыв башни
##   boss_hit    попадание по Повару в окно
##   spear       удар копьём (пробел)
##   click       кнопка в меню/паузе
##   win         уровень пройден
##
## КАК ИГРАЕТ: пул из нескольких AudioStreamPlayer — один и тот же звук может звучать внахлёст
## (например, два моба умерли в одном кадре). Каждый раз чуть-чуть другой тон (±5 %), чтобы
## серия выстрелов не звучала как одна зацикленная нота.

const SOUNDS := {
	&"shoot": "res://audio/shoot.wav",
	&"throw": "res://audio/throw.wav",
	&"enemy_die": "res://audio/enemy_die.wav",
	&"death": "res://audio/death.wav",
	&"explosion": "res://audio/explosion.wav",
	&"boss_hit": "res://audio/boss_hit.wav",
	&"spear": "res://audio/spear.wav",
	&"click": "res://audio/click.wav",
	&"win": "res://audio/win.wav",
}

## Сколько плееров в пуле: столько звуков могут звучать одновременно.
const POOL := 10

var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
var _cache: Dictionary = {}
## --sfx-log: печатать каждое событие звука (отладка, по умолчанию выключено).
var _debug: bool = false


func _ready() -> void:
	_debug = OS.get_cmdline_user_args().has("--sfx-log")
	for i in POOL:
		var player := AudioStreamPlayer.new()
		player.bus = &"Master"
		add_child(player)
		_players.append(player)


## Проиграть звук по имени события. Нет файла — молча ничего (игра не должна падать без звука).
func play(id: StringName, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if _players.is_empty():
		return
	var path: String = String(SOUNDS.get(id, ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	var stream: AudioStream = _cache.get(path, null)
	if stream == null:
		stream = load(path)
		_cache[path] = stream
	if _debug:
		print("[SFX] ", id)
	var player := _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = clampf(pitch * randf_range(0.96, 1.05), 0.3, 3.0)
	player.play()
