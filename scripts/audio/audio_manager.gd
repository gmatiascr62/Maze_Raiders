extends Node
## Música por capas, ambiente, efectos y vibración, según las preferencias.
## Las tres capas de una ambientación suenan siempre a la vez y solo cambia su
## volumen, así la música acompaña la partida sin cortes.

enum Mood { EXPLORE, CHASE, HOME }

const MUSIC := "res://assets/audio/music/%s.ogg"
const LAYERS: Array[String] = ["base", "chase", "home"]
## Volumen de cada capa según el momento de la partida.
const MIX := {
	Mood.EXPLORE: [1.0, 0.0, 0.0],
	Mood.CHASE: [0.6, 1.0, 0.0],
	Mood.HOME: [0.7, 0.35, 1.0],
}
const VOLUMES: Array[float] = [0.0, 0.3, 0.6, 1.0]
const VOICES := 8
const FADE_SPEED := 1.6

var mood: Mood = Mood.EXPLORE
## Baja la música mientras el jugador está aturdido o en pausa.
var muffled: bool = false

var _music := AudioStreamPlayer.new()
var _ambience := AudioStreamPlayer.new()
var _voices: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _playing: String = ""
var _layered: AudioStreamSynchronized
var _levels: Array[float] = [1.0, 0.0, 0.0]
var _loudness: float = 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus: String in ["Music", "Effects"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	_music.bus = &"Music"
	_ambience.bus = &"Effects"
	add_child(_music)
	add_child(_ambience)
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"Effects"
		add_child(voice)
		_voices.append(voice)
	apply_preferences()


func _process(delta: float) -> void:
	_loudness = move_toward(_loudness, 0.3 if muffled else 1.0, delta * 3.0)
	_music.volume_db = linear_to_db(_loudness)
	if _layered:
		for i in LAYERS.size():
			_levels[i] = move_toward(_levels[i], MIX[mood][i], delta * FADE_SPEED)
			_layered.set_sync_stream_volume(i, linear_to_db(maxf(_levels[i], 0.0001)))


func apply_preferences() -> void:
	_set_bus("Music", GameManager.preferences.music)
	_set_bus("Effects", GameManager.preferences.effects)


## Tema de menú o de ceremonia. Si ya está sonando, sigue sin reiniciarse.
func play_theme(theme: String) -> void:
	muffled = false
	if _playing == theme:
		return
	_ambience.stop()
	_layered = null
	_start(theme, _loop(MUSIC % theme))


## Música y sonido ambiente de una partida, desde el comienzo.
func play_environment(id: StringName) -> void:
	muffled = false
	mood = Mood.EXPLORE
	_levels = [1.0, 0.0, 0.0]
	_layered = AudioStreamSynchronized.new()
	_layered.stream_count = LAYERS.size()
	for i in LAYERS.size():
		_layered.set_sync_stream(i, _loop(MUSIC % ("%s_%s" % [id, LAYERS[i]])))
		_layered.set_sync_stream_volume(i, linear_to_db(maxf(_levels[i], 0.0001)))
	_start(id, _layered)
	_ambience.stream = _loop("res://assets/audio/ambience/%s.ogg" % id)
	_ambience.play()


## Corta el bucle y toca una sola vez la melodía de victoria o derrota.
func play_ending(victory: bool) -> void:
	muffled = false
	_layered = null
	_start("ending", load(MUSIC % ("victory" if victory else "defeat")))


func play_effect(effect: String, volume: float = 1.0, pitch: float = 1.0) -> void:
	var voice := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % VOICES
	voice.stream = load("res://assets/audio/effects/%s.wav" % effect)
	voice.volume_db = linear_to_db(volume)
	voice.pitch_scale = pitch
	voice.play()


func vibrate(milliseconds: int) -> void:
	if GameManager.preferences.vibration:
		Input.vibrate_handheld(milliseconds)


func _start(key: String, stream: AudioStream) -> void:
	_playing = key
	_music.stream = stream
	_music.play()


func _loop(path: String) -> AudioStream:
	var stream: AudioStreamOggVorbis = load(path)
	stream.loop = true
	return stream


func _set_bus(bus: String, level: int) -> void:
	var index := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_mute(index, level == 0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(VOLUMES[level], 0.0001)))
