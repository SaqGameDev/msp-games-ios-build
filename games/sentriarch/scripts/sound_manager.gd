extends Node
## Sound manager autoload. All audio is procedurally generated (see gen_audio.py).
## Buses: Music + SFX (audio_bus_layout.tres). A small pool of players for SFX.

const SOUNDS := {"shoot": "res://audio/shoot.wav", "hit": "res://audio/hit.wav", "explosion": "res://audio/explosion.wav", "coin": "res://audio/coin.wav", "build": "res://audio/build.wav", "alarm": "res://audio/alarm.wav", "frost": "res://audio/frost.wav", "ui": "res://audio/ui.wav", "win": "res://audio/win.wav", "lose": "res://audio/lose.wav", "hurt": "res://audio/hurt.wav"}

var _pool: Array[AudioStreamPlayer] = []
var _music_player: AudioStreamPlayer
var _streams: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in range(14):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Music"
	add_child(_music_player)
	for key in SOUNDS.keys():
		var path: String = SOUNDS[key]
		if ResourceLoader.exists(path):
			_streams[key] = load(path)
	apply_settings()
	play_music()

func apply_settings() -> void:
	var music_db := linear_to_db(maxf(SaveManager.music_volume, 0.001))
	var sfx_db := linear_to_db(maxf(SaveManager.sfx_volume, 0.001))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), music_db)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), sfx_db)
	AudioServer.set_bus_mute(0, SaveManager.muted)

func play(sound_name: String, pitch: float = 1.0) -> void:
	if not _streams.has(sound_name):
		return
	for p in _pool:
		if not p.playing:
			p.stream = _streams[sound_name]
			p.pitch_scale = pitch * randf_range(0.94, 1.06)
			p.play()
			return

func play_music() -> void:
	var path := "res://audio/music.wav"
	if not ResourceLoader.exists(path):
		return
	var stream: AudioStreamWAV = load(path)
	if stream == null:
		return
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = int(stream.get_length() * stream.mix_rate)
	_music_player.stream = stream
	_music_player.play()

func stop_music() -> void:
	_music_player.stop()
