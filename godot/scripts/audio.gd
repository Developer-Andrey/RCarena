extends Node
## Все звуки лежат в res://audio. Петли настраиваются здесь.

var cache := {}
func stream(id: String, loop := false) -> AudioStreamWAV:
	var key := id + str(loop)
	if not cache.has(key):
		var s: AudioStreamWAV = load("res://audio/%s.wav" % id).duplicate()
		if loop:
			s.loop_end = int(s.get_length() * s.mix_rate)
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		cache[key] = s
	return cache[key]

func play(id: String, volume := 0.0, pitch := 1.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream(id)
	p.bus = "SFX"
	p.volume_db = volume
	p.pitch_scale = pitch
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()

var _rev: AudioStreamPlayer

## Перегазовка в гараже: один проигрыватель, звуки не накладываются
func rev(index: int) -> void:
	if _rev == null:
		_rev = AudioStreamPlayer.new()
		_rev.bus = "SFX"
		_rev.volume_db = -7.0
		add_child(_rev)
	_rev.stream = stream("rev%d" % index)
	_rev.play()
