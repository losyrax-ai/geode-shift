extends SceneTree
## Mesure la fluidité et enregistre le son d'une mine, dans une vraie fenêtre.
## Usage : godot --path prototype --disable-vsync -s tests/perf.gd -- chapitre fichier.wav

const Main = preload("res://main.gd")
const Career = preload("res://career.gd")
const Data = preload("res://data.gd")
const Brain = preload("res://tests/brain.gd")


func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	var args := OS.get_cmdline_user_args()
	var chapter := int(args[0]) if args.size() > 0 else 0
	var main := Main.new()
	main.save_path = "" # pas de sauvegarde
	main.quick = true
	main.greeted = true
	root.add_child(main)
	var recorder := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, recorder)
	main.career = Career.new(Career.fresh(3))
	var s: Dictionary = main.career.s
	s.chapter = chapter
	s.step = 3
	s.night = chapter * Data.STEPS + 3
	s.stones = ["trilobite", "vide", "braise", "larme", "fer"]
	s.gear = { "pioche": 3 + chapter * 2, "lampe": 3 }
	main.start_shift(main.career.offers()[1])
	var shift: Node3D = main.screen
	var brain := Brain.new(2, 3)
	shift.bot = func(mine: Node3D, _d: float) -> Dictionary: return brain.think(mine)
	await create_timer(3.0).timeout
	recorder.set_recording_active(true)
	var times: Array[float] = []
	var start := Time.get_ticks_usec()
	var last := start
	while Time.get_ticks_usec() - start < 14_000_000 and not shift.over:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	recorder.set_recording_active(false)
	var sound := recorder.get_recording()
	if sound and args.size() > 1:
		sound.save_to_wav(args[1])
	times.sort()
	print("chapitre %d (%s) : %d images, médiane %.1f ms, 99e centile %.1f ms, pire %.1f ms, %d blocs, carte %s" % [chapter, main.career.site().id, times.size(), times[times.size() / 2], times[int(times.size() * 0.99)], times[-1], shift.stats.blocks, RenderingServer.get_video_adapter_name()])
	quit()
