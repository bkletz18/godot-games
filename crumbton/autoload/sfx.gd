extends Node
## Tiny sounds made in code. Off until you press M.

var enabled := false

var _players: Array[AudioStreamPlayer] = []
var _sounds: Dictionary[String, AudioStreamWAV] = {}
var _next := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.volume_db = -14.0
		add_child(p)
		_players.append(p)
	_sounds = {
		"pick": _tone([520.0, 700.0], 0.05), "drop": _tone([300.0, 220.0], 0.06),
		"coin": _tone([990.0, 1320.0], 0.06), "buy": _tone([523.0, 659.0, 784.0], 0.08),
		"goal": _tone([523.0, 659.0, 784.0, 1046.0], 0.1), "no": _tone([180.0], 0.1),
	}


func play(sound: String) -> void:
	if not enabled:
		return
	_players[_next].stream = _sounds[sound]
	_players[_next].play()
	_next = (_next + 1) % _players.size()


func _tone(notes: Array, length: float) -> AudioStreamWAV:
	var rate := 22050
	var data := PackedByteArray()
	var phase := 0.0
	for n: float in notes:
		var count := int(rate * length)
		for i in count:
			phase += n / rate
			var fade := 1.0 - float(i) / count
			var v := (absf(fmod(phase, 1.0) * 4.0 - 2.0) - 1.0) * fade * 0.7
			var s := int(v * 32767.0)
			data.append(s & 0xff)
			data.append((s >> 8) & 0xff)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav
