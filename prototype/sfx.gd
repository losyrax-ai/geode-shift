extends Node
## Tous les sons passent par ici. Les fichiers viennent de outils/make_audio.mjs.

const LOOPS := ["lift", "ambiance", "atelier", "course"]
const VOICES := 20

var streams: Dictionary = { }
var enabled := true
var volume := 0.8:
	set(value):
		volume = clampf(value, 0.0, 1.0)
		AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))

var _pool: Array[AudioStreamPlayer] = []
var _loops: Dictionary = { }
var _last: Dictionary = { }
var _next := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	enabled = DisplayServer.get_name() != "headless"
	if not enabled:
		return
	for file in ResourceLoader.list_directory("res://audio"):
		if file.ends_with(".wav"):
			streams[file.get_basename()] = load("res://audio/" + file)
	# Dix explosions à la fois ne doivent pas saturer les haut-parleurs.
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, limiter)
	for id: String in LOOPS:
		var stream: AudioStreamWAV = streams[id]
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
		var player := AudioStreamPlayer.new()
		player.stream = stream
		player.volume_db = -60.0
		add_child(player)
		_loops[id] = { "player": player, "target": 0.0, "level": 0.0 }
	for i in range(VOICES):
		var player := AudioStreamPlayer.new()
		add_child(player)
		_pool.append(player)
	volume = volume


## "gap" évite qu'une réaction en chaîne joue cent fois le même son d'un coup.
func play(id: String, level: float = 1.0, pitch: float = 1.0, spread: float = 0.06, gap: float = 0.035) -> void:
	if not enabled or level <= 0.01 or not streams.has(id):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last.get(id, -9.0) < gap:
		return
	_last[id] = now
	var player := _pool[_next]
	_next = (_next + 1) % _pool.size()
	player.stream = streams[id]
	player.volume_db = linear_to_db(level)
	player.pitch_scale = maxf(0.05, pitch * randf_range(1.0 - spread, 1.0 + spread))
	player.play()


func any(prefix: String, amount: int, level: float = 1.0, pitch: float = 1.0) -> void:
	play("%s%d" % [prefix, randi_range(1, amount)], level, pitch)


func loop(id: String, level: float) -> void:
	if not enabled:
		return
	var entry: Dictionary = _loops[id]
	entry.target = level
	if level > 0.0 and not entry.player.playing:
		entry.player.play()


func stop_loops() -> void:
	for id in _loops:
		_loops[id].target = 0.0


func _process(delta: float) -> void:
	for id in _loops:
		var entry: Dictionary = _loops[id]
		entry.level = move_toward(entry.level, entry.target, delta * 1.4)
		entry.player.volume_db = linear_to_db(maxf(entry.level, 0.0001))
		if entry.level <= 0.0 and entry.target <= 0.0 and entry.player.playing:
			entry.player.stop()
