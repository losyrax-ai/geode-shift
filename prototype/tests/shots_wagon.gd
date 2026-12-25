extends SceneTree
## Photographie la descente en wagonnet, pilotée par le robot.
## Usage : godot --path . --resolution 1280x720 -s tests/shots_wagon.gd -- dossier [thèmes] [galerie]
## thèmes : liste séparée par des virgules (par défaut carriere,egouts,fournaise,vide), ou « tous ».
## galerie : ajoute un gros plan de chaque sorte d'obstacle, un panneau, un saut et un choc.
## son : branche le vrai sfx.gd au lieu du muet (à lancer avec --audio-driver Dummy pour ne réveiller personne).

const Wagon = preload("res://wagon.gd")
const Test = preload("res://tests/test_wagon.gd")

const DT := 1.0 / 60.0
const ALL := ["carriere", "egouts", "fournaise", "glace", "jardin", "bug", "vide", "siege"]
const GUESTS := [["jarder", "diva"], ["perle", "pleureuse"], ["oeuf", "couple"], ["diva", "bidule"], ["jarder"], ["glitch", "cube"], ["perle", "mytho"], ["drh", "actionnaire"]]
const KEYS := { "gauche": KEY_A, "droite": KEY_D, "haut": KEY_W, "bas": KEY_S, "sauter": KEY_SPACE }

var folder := ""
var wagon: Node3D
var robot: RefCounted


func _init() -> void:
	_go.call_deferred()


func _snap(name: String, wait: float = 0.45) -> void:
	wagon.set_physics_process(true)
	await create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
	wagon.set_physics_process(false)
	print("%s : %.1f s, %d m, %d km/h, %d G, %d choc(s), %d images/s" % [name, wagon.elapsed, wagon.dist, wagon.speed * 3.6, wagon.gold, wagon.hits, Performance.get_monitor(Performance.TIME_FPS)])


## Avance sans image jusqu'à ce que "until" soit vrai, puis laisse le décor se remettre en place.
func _skip(until: Callable, pilot: RefCounted = null) -> void:
	wagon.set_physics_process(false)
	var guard := 0
	while not until.call() and not wagon.over and guard < 60 * 200:
		wagon.tick(DT, (pilot if pilot != null else robot).think(wagon, DT))
		guard += 1
		if guard % 6 == 0:
			wagon._process(DT * 6.0)


func _near(kind: String, from: float, to: float) -> bool:
	for o: Dictionary in wagon.obstacles:
		var at: float = wagon.cart_at(o) if o.kind == "cart" else o.d
		if o.kind == kind and not o.done and at - wagon.dist > from and at - wagon.dist < to:
			return true
	return false


func _start(theme: String, seed_value: int, sound: Node) -> void:
	if wagon != null:
		wagon.queue_free()
		await process_frame
	wagon = Wagon.new()
	root.add_child(wagon)
	robot = Test.Robot.new(2, seed_value)
	wagon.bot = robot.think
	wagon.begin({
		"theme": theme, "seed": seed_value, "seconds": 70.0, "hp": 3, "value": 5,
		"passengers": GUESTS[ALL.find(theme) % GUESTS.size()],
		"signs": ["Bienvenue dans la descente. Elle n'a pas de frein."],
	}, sound)


func _go() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 else "."
	DirAccess.make_dir_recursive_absolute(folder)
	var themes: Array = ["carriere", "egouts", "fournaise", "vide"]
	if args.size() > 1:
		themes = ALL if args[1] == "tous" else Array(args[1].split(","))
	for action: String in KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.3)
			var key := InputEventKey.new()
			key.physical_keycode = KEYS[action]
			InputMap.action_add_event(action, key)
	seed(5)
	var mute: Node = Test.Mute.new()
	if args.has("son"):
		var real: GDScript = load("res://sfx.gd")
		if real != null and real.can_instantiate():
			mute.free()
			mute = real.new()
			print("son : sfx.gd branché")
	root.add_child(mute)
	for theme: String in themes:
		var number := 40 + ALL.find(theme)
		await _start(theme, number, mute)
		await _skip(func() -> bool: return wagon.elapsed >= 3.0)
		await _snap("%s_1_debut" % theme)
		# Le milieu : un obstacle bien en vue et des pépites, après la demi-course.
		await _skip(func() -> bool: return wagon.elapsed > 33.0 and wagon.height == 0.0 and absf(wagon.lane_x - wagon.lane * Wagon.LANE) < 0.05 and not _near("switch", -6.0, 34.0) and (_near("rock", 19.0, 27.0) or _near("gap", 19.0, 27.0) or _near("beam", 19.0, 27.0)))
		await _snap("%s_2_milieu" % theme, 0.25)
		await _skip(func() -> bool: return wagon.phase == Wagon.STOPPED)
		await _snap("%s_3_arrivee" % theme, 0.5)
	if args.has("galerie"):
		await _gallery(themes[0], mute)
	wagon.queue_free()
	mute.queue_free()
	await process_frame
	await process_frame
	quit()


## Ce qui ne se voit pas forcément dans les trois vues : chaque obstacle de près, un panneau lisible, un saut, un choc, un déraillement.
func _gallery(theme: String, mute: Node) -> void:
	await _start(theme, 7, mute)
	for kind: String in ["rock", "gap", "beam", "critter", "cart", "switch"]:
		await _skip(func() -> bool: return _near(kind, 13.0, 19.0))
		await _snap("g_%s" % kind, 0.15)
	await _start(theme, 8, mute)
	await _skip(func() -> bool:
		for item: Dictionary in wagon.signs:
			if item.side == 0 and item.held > 1.2 and not item.loose:
				return true
		return false)
	await _snap("g_panneau_haut", 0.2)
	await _skip(func() -> bool:
		for item: Dictionary in wagon.signs:
			if item.side != 0 and item.pos - wagon.dist < 13.0 and item.pos - wagon.dist > 9.0:
				return true
		return false)
	await _snap("g_panneau_cote", 0.1)
	await _skip(func() -> bool: return wagon.elapsed > 20.0 and wagon.height > 0.9)
	await _snap("g_saut", 0.05)
	await _skip(func() -> bool: return wagon.elapsed > 26.0 and wagon.crouch > 0.9)
	await _snap("g_baisse", 0.05)
	# De loin : ce que le joueur voit une bonne seconde avant l'obstacle.
	await _start(theme, 11, mute)
	await _skip(func() -> bool: return wagon.elapsed > 40.0 and wagon.height == 0.0 and (_near("rock", 30.0, 36.0) or _near("gap", 30.0, 36.0)))
	await _snap("g_loin", 0.05)
	# Un joueur qui ne fait rien, pour voir un choc puis le déraillement.
	await _start(theme, 9, mute)
	var sleeper: RefCounted = Test.Robot.new(0)
	wagon.bot = sleeper.think
	await _skip(func() -> bool: return wagon.hits >= 1, sleeper)
	await _snap("g_choc", 0.12)
	await _skip(func() -> bool: return wagon.crashed, sleeper)
	await _snap("g_deraille", 0.5)
