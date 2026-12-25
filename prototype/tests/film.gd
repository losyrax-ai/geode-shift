extends "res://tests/shots.gd"
## Tourne un plan du trailer dans le vrai jeu, robots aux commandes.
## Usage : godot --path prototype --resolution 1280x720 --write-movie plan.avi --fixed-fps 30 -s tests/film.gd -- plan chapitre durée "légende" [réglage]
## plan : mine, salle, atelier, bourse, plantage, boss, bosscarte, wagon, carton, titre

const Ui = preload("res://ui.gd")
const Career = preload("res://career.gd")

const STEP := 1.0 / 60.0


func _go() -> void:
	var args := OS.get_cmdline_user_args()
	# « plans.json nom » : les réglages viennent du fichier, accents compris.
	if args[0].ends_with(".json"):
		var plans: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
		args = PackedStringArray(plans[args[1]])
	var kind: String = args[0]
	var chapter := int(args[1]) if args.size() > 1 else 0
	var seconds := float(args[2]) if args.size() > 2 else 4.0
	var caption: String = args[3] if args.size() > 3 else ""
	var extra: String = args[4] if args.size() > 4 else ""
	seed(5 + chapter)
	main = Main.new()
	main.save_path = "" # pas de sauvegarde
	root.add_child(main)
	main.greeted = true
	main.sfx.set_level("musique", 0.0)
	match kind:
		"mine": await _mine(chapter, float(extra) if extra != "" else 40.0)
		"salle": await _secret(chapter, int(extra))
		"atelier": await _bench()
		"bourse": _market(chapter)
		"plantage": await _crash()
		"boss": await _arena(chapter, float(extra) if extra != "" else 8.0)
		"bosscarte": await _arena(chapter, -1.0)
		"wagon": await _rails(chapter, float(extra) if extra != "" else 10.0)
		"carton": _board(caption, extra, false)
		"titre": _board(caption, extra, true)
	if caption != "" and kind != "carton" and kind != "titre":
		_caption(caption)
	await create_timer(seconds).timeout
	quit()


## Une légende en gros, dans un bandeau, par-dessus le jeu.
func _caption(text: String) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 60
	root.add_child(layer)
	var band := ColorRect.new()
	band.color = Color(Data.DEEP, 0.78)
	layer.add_child(band)
	band.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	band.offset_top = 132
	band.offset_bottom = 222
	var label := Ui.label(band, text, 58, Data.GOLD, true)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_constant_override("outline_size", 10)
	label.add_theme_color_override("font_outline_color", Data.DEEP)


## Un carton : des têtes, un gros titre, une ligne en dessous. « texte|sous-titre », têtes séparées par des virgules.
func _board(text: String, faces: String, big: bool) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 60
	root.add_child(layer)
	var back := ColorRect.new()
	back.color = Data.NIGHT
	layer.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	back.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := Ui.stack(center, 22)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	if faces != "":
		var row := Ui.stack(column, 26, true)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		for who: String in faces.split(","):
			var face: Control = Ui.avatar(who, 150 if big else 170)
			face.set("talk", 9.0)
			row.add_child(face)
	var parts := text.split("|")
	var title := Ui.label(column, parts[0], 120 if big else 76, Data.INK if big else Data.GOLD, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in range(1, parts.size()):
		var line := Ui.label(column, parts[i], 34 if i == 1 else 24, Data.SOFT if i == 1 else Data.HOT)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _mine(chapter: int, from: float) -> void:
	var shift: Node3D = _start(chapter, 3)
	var brain := Brain.new(2, chapter * 10 + 3)
	await create_timer(0.3).timeout
	shift.set_physics_process(false)
	var frame := 0
	var choice := { }
	while shift.elapsed < from and not shift.over:
		if frame % 2 == 0:
			choice = brain.think(shift)
		shift.tick(STEP, choice)
		frame += 1
		if frame % 20 == 0:
			shift._process(0.33)
	shift.bot = func(s: Node3D, _d: float) -> Dictionary: return brain.think(s)
	shift.set_physics_process(true)


func _secret(chapter: int, index: int) -> void:
	var shift: Node3D = _start(chapter, 3)
	var still := { "move": Vector2.ZERO, "aim": Vector2.RIGHT, "mine": false, "tap": false, "jump": false, "grab": false, "pat": false, "whistle": false, "use": "" }
	shift.bot = func(_s: Node3D, _d: float) -> Dictionary: return still
	await create_timer(2.6).timeout
	var center: Vector2i = shift.model.rooms[index % shift.model.rooms.size()]
	shift.miner.pos = Vector2(center.x - 2, center.y + Model.ROOM.y - 1)
	shift.miner.vel = Vector2.ZERO


func _bench() -> void:
	_rich(1, 3)
	var haul: Array[Dictionary] = []
	for id: String in ["diva", "couple", "jarder", "oeuf", "petomane"]:
		haul.append({ "id": id, "value": Data.GEODES[id].value * 2, "claimed": Data.GEODES[id].value * 3, "health": 1.0, "row": 9 })
	var result := { "reason": "remonte", "gold": 140, "geodes": haul, "elapsed": 300.0, "found": [], "used": { }, "seized": 0, "stats": { "blocks": 212, "chain": 14, "thieves": 2 } }
	main.show_workshop(result, main.career.offers()[0])
	var shop: Control = main.screen
	await create_timer(0.5).timeout
	shop._choose(0)
	await create_timer(0.9).timeout
	shop._open()
	await create_timer(1.3).timeout
	shop._opened(1.3, "Ovation")


func _market(chapter: int) -> void:
	_rich(chapter, 4)
	main.show_hub()
	main.screen.open_tab("bourse")


func _crash() -> void:
	_rich(0, 1)
	main.play_scenes(["boss_le_bug_avant"], func(): pass)
	var scene: Control = main.screen
	for i in range(200):
		if scene.overlay != null or scene.finished:
			print("PLANTAGE à l'image ", Engine.get_frames_drawn())
			break
		scene.advance()
		scene.advance()
		await create_timer(0.05).timeout


## from < 0 : on garde la carte d'entrée du boss. Sinon le combat est avancé jusqu'à « from » secondes avant de tourner.
func _arena(chapter: int, from: float) -> void:
	_rich(chapter, 5)
	main.career.s.gear["casque"] = 3
	main.career.s.boss_ready = true
	main.career.s.seen.append("boss_%s_avant" % main.career.boss_id())
	main.start_boss()
	await process_frame
	var fight: Node = main.screen
	var robot := BossTest.Bot.new(2, true, true, 4)
	robot.skip_intro = from >= 0.0
	if from >= 0.0:
		fight.set_physics_process(false)
		var count := 0
		while fight.elapsed < from and not fight.over and count < 60 * 120:
			fight.tick(STEP, robot.think(fight, STEP))
			count += 1
			if count % 20 == 0:
				fight._process(0.33)
		fight.set_physics_process(true)
	fight.bot = func(f: Node, d: float) -> Dictionary: return robot.think(f, d)


func _rails(chapter: int, from: float) -> void:
	_rich(chapter, 5)
	main.career.s.seen.append("wagon")
	main.start_wagon()
	await process_frame
	var ride: Node = main.screen
	var robot := WagonTest.Robot.new(1, 4, 0.12)
	ride.set_physics_process(false)
	var count := 0
	while ride.elapsed < from and not ride.over and count < 60 * 120:
		ride.tick(STEP, robot.think(ride, STEP))
		count += 1
		if count % 12 == 0:
			ride._process(0.2)
	ride.set_physics_process(true)
	ride.bot = func(w: Node, d: float) -> Dictionary: return robot.think(w, d)
