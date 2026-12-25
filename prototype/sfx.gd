extends Node
## Tous les sons passent par ici. Les fichiers viennent de outils/make_audio.mjs.
## Un son "pick" choisit tout seul entre pick1, pick2… sans jamais rejouer le même deux fois de suite.
## La musique est faite de couches synchronisées (mus_<thème>_<couche>) dont le volume change en direct.

const VOICES := 24
const VOICE_IDS := ["vox", "diva", "sob", "burp", "prout", "blabla", "laugh", "snore", "gasp", "hurt", "dragon", "squeak", "roar"]
const LEGACY := { "hub": "atelier", "titre": "atelier", "rush": "course" }
const FADE := 1.1

var streams: Dictionary = { }
var themes: Dictionary = { }
var enabled := true
var levels := { "general": 0.8, "musique": 0.6, "effets": 0.8, "voix": 0.7 }
var volume := 0.8:
	set(value):
		volume = clampf(value, 0.0, 1.0)
		levels.general = volume
		_apply_levels()
var theme := ""
var intensity := 0.5
## Coupe tout d'un coup : le jeu s'en sert quand il fait semblant de planter.
var muted := false:
	set(value):
		muted = value
		if enabled:
			AudioServer.set_bus_mute(0, value)

var _pool: Array[AudioStreamPlayer] = []
var _loops: Dictionary = { }
var _last: Dictionary = { }
var _previous: Dictionary = { }
var _heat: Dictionary = { }
var _next := 0
var _decks: Array[Dictionary] = []
var _deck := 0
var _melody := -1
var _position := 0.0
var _turns := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	enabled = DisplayServer.get_name() != "headless"
	if not enabled:
		return
	for file in ResourceLoader.list_directory("res://audio"):
		if not (file.ends_with(".wav") or file.ends_with(".ogg")):
			continue
		var stream: AudioStream = load("res://audio/" + file)
		if stream == null:
			continue
		var id: String = file.get_basename()
		if id.begins_with("mus_"):
			var parts := id.trim_prefix("mus_").rsplit("_", true, 1)
			if parts.size() == 2:
				if not themes.has(parts[0]):
					themes[parts[0]] = { }
				themes[parts[0]][parts[1]] = stream
			continue
		var key := id.rstrip("0123456789")
		if key == "" or key.ends_with("_"):
			key = id
		if not streams.has(key):
			streams[key] = []
		streams[key].append(stream)
	for bus: String in ["Musique", "Effets", "Voix"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	# Dix explosions à la fois ne doivent pas saturer les haut-parleurs.
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.5
	AudioServer.add_bus_effect(0, limiter)
	for i in range(VOICES):
		var player := AudioStreamPlayer.new()
		add_child(player)
		_pool.append(player)
	for i in range(2):
		var player := AudioStreamPlayer.new()
		player.bus = "Musique"
		player.volume_db = -60.0
		add_child(player)
		_decks.append({ "player": player, "level": 0.0, "target": 0.0, "layers": [], "gains": [] })
	_apply_levels()


func set_level(kind: String, value: float) -> void:
	levels[kind] = clampf(value, 0.0, 1.0)
	if kind == "general":
		volume = value
	_apply_levels()


func _apply_levels() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(levels.general, 0.0001)))
	for pair: Array in [["Musique", "musique"], ["Effets", "effets"], ["Voix", "voix"]]:
		var bus := AudioServer.get_bus_index(pair[0])
		if bus >= 0:
			AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(levels[pair[1]], 0.0001)))


func has(id: String) -> bool:
	return streams.has(id)


## "gap" évite qu'une réaction en chaîne joue cent fois le même son d'un coup.
## Un son rejoué sans arrêt baisse tout seul : l'oreille se fatigue moins.
func play(id: String, level: float = 1.0, pitch: float = 1.0, spread: float = 0.06, gap: float = 0.035) -> void:
	if not enabled or level <= 0.01 or not streams.has(id):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last.get(id, -9.0) < gap:
		return
	var heat: float = maxf(0.0, _heat.get(id, 0.0) - (now - _last.get(id, now)) * 1.6) + 1.0
	_heat[id] = heat
	_last[id] = now
	if heat > 2.5:
		level /= 1.0 + 0.14 * (heat - 2.5)
	var options: Array = streams[id]
	var pick := randi_range(0, options.size() - 1)
	if options.size() > 1 and pick == _previous.get(id, -1):
		pick = (pick + 1 + randi_range(0, options.size() - 2)) % options.size()
	_previous[id] = pick
	var player := _pool[_next]
	_next = (_next + 1) % _pool.size()
	player.stream = options[pick]
	player.bus = "Voix" if _is_voice(id) else "Effets"
	player.volume_db = linear_to_db(level)
	player.pitch_scale = maxf(0.05, pitch * randf_range(1.0 - spread, 1.0 + spread))
	player.play()


func _is_voice(id: String) -> bool:
	for prefix: String in VOICE_IDS:
		if id.begins_with(prefix):
			return true
	return false


## Ancienne écriture : any("pick", 3) revient à play("pick").
func any(prefix: String, _amount: int, level: float = 1.0, pitch: float = 1.0) -> void:
	play(prefix, level, pitch)


## Boucle d'ambiance ou de machine. Un niveau de zéro l'éteint en fondu. Un nom inconnu est ignoré.
func loop(id: String, level: float) -> void:
	if not enabled:
		return
	if not _loops.has(id):
		if not streams.has(id):
			if id.begins_with("amb_") and streams.has("ambiance"):
				loop("ambiance", level)
			return
		var player := AudioStreamPlayer.new()
		player.stream = _looping(streams[id][0])
		player.bus = "Effets"
		player.volume_db = -60.0
		add_child(player)
		_loops[id] = { "player": player, "target": 0.0, "level": 0.0 }
	var entry: Dictionary = _loops[id]
	entry.target = level
	if level > 0.0 and not entry.player.playing:
		entry.player.play()


func _looping(stream: AudioStream) -> AudioStream:
	if stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	elif stream is AudioStreamOggVorbis:
		stream.loop = true
	return stream


func stop_loops() -> void:
	for id in _loops:
		_loops[id].target = 0.0


## Change de musique en fondu. "force" (0 à 1) règle le nombre de couches jouées.
func music(new_theme: String, force: float = 0.5) -> void:
	intensity = clampf(force, 0.0, 1.0)
	if not enabled or new_theme == theme:
		return
	theme = new_theme
	_decks[_deck].target = 0.0
	if new_theme == "":
		return
	_deck = 1 - _deck
	var deck: Dictionary = _decks[_deck]
	var player: AudioStreamPlayer = deck.player
	deck.layers = []
	deck.gains = []
	if themes.has(new_theme):
		var mix := AudioStreamSynchronized.new()
		var names: Array = themes[new_theme].keys()
		names.sort()
		mix.stream_count = names.size()
		for i in range(names.size()):
			mix.set_sync_stream(i, _looping(themes[new_theme][names[i]]))
			mix.set_sync_stream_volume(i, 0.0 if names[i] == "base" else -60.0)
			deck.layers.append(names[i])
			deck.gains.append(1.0 if names[i] == "base" else 0.0)
		player.stream = mix
	elif streams.has(LEGACY.get(new_theme, new_theme)):
		player.stream = _looping(streams[LEGACY.get(new_theme, new_theme)][0])
	else:
		player.stop()
		return
	deck.level = 0.0
	deck.target = 1.0
	_melody = randi_range(1, 3)
	_position = 0.0
	_turns = 0
	player.volume_db = -60.0
	player.play()


func _wanted(layer: String) -> float:
	match layer:
		"base":
			return 1.0
		"perc":
			return clampf((intensity - 0.2) * 3.0, 0.0, 1.0)
		"extra":
			return clampf((intensity - 0.62) * 4.0, 0.0, 0.9)
	if layer.begins_with("mel"):
		return 0.9 if layer == "mel%d" % _melody else 0.0
	return 0.0


func _process(delta: float) -> void:
	if not enabled:
		return
	for id in _loops:
		var entry: Dictionary = _loops[id]
		entry.level = move_toward(entry.level, entry.target, delta * 1.4)
		entry.player.volume_db = linear_to_db(maxf(entry.level, 0.0001))
		if entry.level <= 0.0 and entry.target <= 0.0 and entry.player.playing:
			entry.player.stop()
	for i in range(_decks.size()):
		var deck: Dictionary = _decks[i]
		var player: AudioStreamPlayer = deck.player
		deck.level = move_toward(deck.level, deck.target, delta / FADE)
		player.volume_db = linear_to_db(maxf(deck.level, 0.0001))
		if deck.level <= 0.0 and deck.target <= 0.0 and player.playing:
			player.stop()
		if i != _deck or not player.playing or not player.stream is AudioStreamSynchronized:
			continue
		# À chaque tour de boucle, la mélodie change ou se tait : on n'entend jamais deux fois le même tour.
		var position := player.get_playback_position()
		if position < _position - 1.0:
			_turns += 1
			var options := [0, 1, 2, 3]
			options.erase(_melody)
			if _turns % 4 != 3:
				options.erase(0)
			_melody = options[randi_range(0, options.size() - 1)]
		_position = position
		var mix: AudioStreamSynchronized = player.stream
		for k in range(deck.layers.size()):
			deck.gains[k] = move_toward(deck.gains[k], _wanted(deck.layers[k]), delta * 0.7)
			mix.set_sync_stream_volume(k, linear_to_db(maxf(deck.gains[k], 0.0001)))
