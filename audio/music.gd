extends Node
## АВТОЛОАД Music — музыка меню (этап 7).
##
## ПОЧЕМУ ОТДЕЛЬНО ОТ Sfx: музыка длинная, ей нужен свой плеер с зацикливанием, а не пул
## одноразовых. Пока играет только меню; музыка уровня — следующий шаг, файл кладётся сюда же.
##
## ЗАМЕНА: положите свой файл res://audio/menu_music.wav (или поправьте путь ниже).
## В WAV зацикливание включается в рантайме: начало совпадает с концом по построению.

const MENU_MUSIC := "res://audio/menu_music.wav"
const VOLUME_DB := -9.0

var _player: AudioStreamPlayer
var _stream: AudioStream


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.bus = &"Master"
	_player.volume_db = VOLUME_DB
	add_child(_player)


## Музыка меню. Повторный вызов не перезапускает трек.
func play_menu() -> void:
	if _stream == null:
		_stream = _load_looped(MENU_MUSIC)
	if _stream == null:
		return
	if _player.playing and _player.stream == _stream:
		return
	_player.stream = _stream
	_player.play()


func stop() -> void:
	_player.stop()


## Загрузить WAV и включить зацикливание (для WAV loop_end считается в кадрах).
func _load_looped(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var stream := load(path)
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = wav.data.size() / 2   # 16 бит моно: кадр = 2 байта
		return wav
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	return stream
