extends Node
## Basit ses yöneticisi: 2D/3D tek seferlik sesler ve döngülü ortam sesleri.
## Sesler assets/audio içinde. Sonniss GDC paketinden daha kaliteli seslerle
## aynı isimle değiştirmen yeterli (ör. gunshot.wav).

const DIR := "res://assets/audio/"
var _cache := {}
var _pool: Array[AudioStreamPlayer] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)

func stream(sound_name: String, loop := false) -> AudioStream:
	var key := sound_name + ("_loop" if loop else "")
	if _cache.has(key):
		return _cache[key]
	var path := DIR + sound_name + ".wav"
	if not ResourceLoader.exists(path):
		for ext in [".ogg", ".mp3"]:
			if ResourceLoader.exists(DIR + sound_name + ext):
				path = DIR + sound_name + ext
				break
	if not ResourceLoader.exists(path):
		_cache[key] = null
		return null
	var s: AudioStream = load(path)
	if loop:
		s = s.duplicate()
		if s is AudioStreamWAV:
			var w := s as AudioStreamWAV
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = int(w.get_length() * w.mix_rate)
		elif s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
		elif s is AudioStreamMP3:
			(s as AudioStreamMP3).loop = true
	_cache[key] = s
	return s

func play(sound_name: String, volume_db := 0.0, pitch := 1.0) -> void:
	var s := stream(sound_name)
	if s == null:
		return
	for p in _pool:
		if not p.playing:
			p.stream = s
			p.volume_db = volume_db
			p.pitch_scale = pitch * randf_range(0.95, 1.05)
			p.play()
			return

func play_3d(sound_name: String, pos: Vector3, volume_db := 0.0, max_dist := 120.0, pitch := 1.0) -> void:
	var s := stream(sound_name)
	if s == null or not is_inside_tree():
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = volume_db
	p.max_distance = max_dist
	p.unit_size = 8.0
	p.pitch_scale = pitch * randf_range(0.92, 1.08)
	get_tree().current_scene.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()

## Döngülü 3D ses kaynağı (ateş, nehir ...)
func make_loop_3d(sound_name: String, volume_db := 0.0, max_dist := 40.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream(sound_name, true)
	p.volume_db = volume_db
	p.max_distance = max_dist
	p.unit_size = 6.0
	p.autoplay = true
	return p

func make_loop_2d(sound_name: String, volume_db := 0.0) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream(sound_name, true)
	p.volume_db = volume_db
	p.autoplay = true
	return p
