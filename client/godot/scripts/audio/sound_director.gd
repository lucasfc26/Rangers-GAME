class_name SoundDirector
extends Node
## Autoload "Sound": plays effects and blends the music. Files are made by tools/make-audio.mjs.

enum Mood { SILENT, CALM, COMBAT, DRAMA }

const FOLDER := "res://assets/audio/%s.wav"
const VOICES := 24
const FADE_DB_PER_SECOND := 34.0
const OFF_DB := -60.0
## The same effect does not start twice within this time, so a blast breaking ten pieces stays clear.
const REPEAT_GAP := 0.045
## The calm music, then the two layers of the fight, which always run together to stay in time.
const LAYERS: Array[String] = ["music_calm", "music_combat", "music_drama"]
## The last two standing fight to faster music.
const DRAMA_SPEED := 1.07
## Loudness of each piece, by mood.
const MIX: Dictionary[int, Array] = {
	Mood.SILENT: [OFF_DB, OFF_DB, OFF_DB],
	Mood.CALM: [0.0, OFF_DB, OFF_DB],
	Mood.COMBAT: [OFF_DB, 0.0, OFF_DB],
	Mood.DRAMA: [OFF_DB, 0.0, 0.0],
}

var _voices: Array[AudioStreamPlayer2D] = []
var _next_voice := 0
var _interface := AudioStreamPlayer.new()
var _calm := AudioStreamPlayer.new()
var _fight := AudioStreamPlayer.new()
var _theme := AudioStreamPlayer.new()
var _layers := AudioStreamSynchronized.new()
var _volumes: Array[float] = [OFF_DB, OFF_DB, OFF_DB]
var _mood := Mood.SILENT
var _streams: Dictionary[String, AudioStream] = {}
var _last_played: Dictionary[String, float] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus: String in ["Music", "Effects", "Interface"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	for i: int in VOICES:
		var voice := AudioStreamPlayer2D.new()
		voice.bus = &"Effects"
		voice.max_distance = 6000.0
		voice.attenuation = 0.3
		voice.panning_strength = 0.7
		add_child(voice)
		_voices.append(voice)
	_interface.bus = &"Interface"
	_interface.max_polyphony = 4
	add_child(_interface)
	_layers.stream_count = LAYERS.size() - 1
	for i: int in LAYERS.size():
		var piece := _stream(LAYERS[i]) as AudioStreamWAV
		piece.loop_mode = AudioStreamWAV.LOOP_FORWARD
		piece.loop_end = int(piece.get_length() * piece.mix_rate)
		if i > 0:
			_layers.set_sync_stream(i - 1, piece)
	_calm.stream = _stream(LAYERS[0])
	_fight.stream = _layers
	for player: AudioStreamPlayer in [_calm, _fight]:
		player.bus = &"Music"
		add_child(player)
	_theme.bus = &"Music"
	add_child(_theme)
	apply_volumes()


## Volumes run from 0 to 1.
func apply_volumes() -> void:
	for entry: Array in [["Master", Settings.master_volume], ["Music", Settings.music_volume * float(Settings.music_on)], ["Effects", Settings.effects_volume * float(Settings.effects_on)], ["Interface", Settings.interface_volume]]:
		var bus := AudioServer.get_bus_index(entry[0])
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(entry[1], 0.0001)))
		AudioServer.set_bus_mute(bus, float(entry[1]) <= 0.0)


## An effect somewhere in the arena.
func play(effect: String, at: Vector2 = Vector2(800, 450), volume_db: float = 0.0, vary: float = 0.06) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_played.get(effect, -1.0) < REPEAT_GAP:
		return
	_last_played[effect] = now
	var voice := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % VOICES
	voice.stream = _stream(effect)
	voice.position = at
	voice.volume_db = volume_db
	voice.pitch_scale = randf_range(1.0 - vary, 1.0 + vary)
	voice.play()


func play_interface(effect: String) -> void:
	_interface.stream = _stream(effect)
	_interface.play()


## Fades to the music of a mood. A fight starts at full volume, on its first beat.
func set_mood(mood: Mood) -> void:
	if mood == _mood:
		return
	_mood = mood
	if mood == Mood.CALM and not _calm.playing:
		_calm.play()
	elif mood in [Mood.COMBAT, Mood.DRAMA] and not _fight.playing:
		_volumes[1] = float(MIX[mood][1])
		_apply_mix()
		_fight.play()


func mood() -> Mood:
	return _mood


## Plays the victory or defeat theme over silence.
func play_ending(won: bool) -> void:
	set_mood(Mood.SILENT)
	_theme.stream = _stream("music_victory" if won else "music_defeat")
	_theme.play()


func _process(delta: float) -> void:
	for i: int in LAYERS.size():
		_volumes[i] = move_toward(_volumes[i], float(MIX[_mood][i]), FADE_DB_PER_SECOND * delta)
	_apply_mix()
	_fight.pitch_scale = move_toward(_fight.pitch_scale, DRAMA_SPEED if _mood == Mood.DRAMA else 1.0, delta * 0.05)
	if _calm.playing and _volumes[0] <= OFF_DB:
		_calm.stop()
	if _fight.playing and _volumes[1] <= OFF_DB:
		_fight.stop()


func _apply_mix() -> void:
	_calm.volume_db = _volumes[0]
	for i: int in LAYERS.size() - 1:
		_layers.set_sync_stream_volume(i, _volumes[i + 1])


func _stream(effect: String) -> AudioStream:
	if not _streams.has(effect):
		_streams[effect] = load(FOLDER % effect)
	return _streams[effect]
