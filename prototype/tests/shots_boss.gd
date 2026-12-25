extends SceneTree
## Photographie les combats de boss, pilotés par le robot de test_boss.gd.
## Usage : godot --path . --resolution 1280x720 -s tests/shots_boss.gd -- dossier [boss,boss… | tous] [galerie] [son]
## Par boss : la carte d'ouverture, une attaque annoncée, le milieu du combat (phase 2 ou 3, dangers à l'écran).
## galerie : ajoute la mort d'un boss, la défaite, la fausse fenêtre du Bug, un combat en heures sup et chaque objet en service.

const Boss = preload("res://boss.gd")
const Defs = preload("res://boss_defs.gd")
const Test = preload("res://tests/test_boss.gd")

const DT := 1.0 / 60.0
const KEYS := {
	"gauche": KEY_A, "droite": KEY_D, "haut": KEY_W, "bas": KEY_S, "sauter": KEY_SPACE, "creuser": KEY_CTRL,
	"objet1": KEY_1, "objet2": KEY_2, "objet3": KEY_3, "objet4": KEY_4,
}

var folder := ""
var fight: Node3D
var robot: RefCounted
var failures := 0


func _init() -> void:
	_go.call_deferred()


func _snap(name: String, wait: float = 0.3) -> void:
	fight.set_physics_process(true)
	await create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
	fight.set_physics_process(false)
	print("%-26s %5.1f s, phase %d, boss %3d %%, %d casque(s), état %s %s, %d projectile(s), %d marque(s), %d bestiole(s) — « %s »" % [
		name, fight.elapsed, fight.phase + 1, roundi(100.0 * fight.b_hp / fight.b_max), fight.hp, fight.b_state, fight.b_last,
		fight.shots.size(), fight.marks.size(), fight.minions.size(), fight.speech if fight.speech_time > 0.0 else ""])


## Avance sans attendre l'horloge jusqu'à ce que "until" soit vrai. Rend faux si le combat finit ou si le temps manque.
func _skip(until: Callable, most: float = 90.0) -> bool:
	fight.set_physics_process(false)
	var guard := 0
	while not until.call() and not fight.over and guard < int(most / DT):
		fight.tick(DT, robot.think(fight, DT))
		guard += 1
		if guard % 6 == 0:
			fight._process(DT * 6.0)
			fight.hud._process(DT * 6.0)
	return until.call()


func _start(id: String, seed_value: int, sound: Node, extra: Dictionary = { }, skill: int = 2, items: bool = false) -> void:
	if fight != null:
		fight.queue_free()
		await process_frame
	fight = Boss.new()
	root.add_child(fight)
	robot = Test.Bot.new(skill, items, true, seed_value)
	robot.skip_intro = false
	fight.bot = robot.think
	var setup := {
		"boss": id, "hp": 5, "power": 1.0, "stones": ["cupide", "echo"], "items": { "dynamite": 2, "sandwich": 1, "cafe": 1, "fusee": 1 },
		"agility": 1.0, "seed": seed_value, "tries": 0, "chapter": Defs.ORDER.find(id), "scale": 1.0,
	}
	setup.merge(extra, true)
	fight.begin(setup, sound)


func _danger() -> bool:
	return fight.shots.size() >= 6 or not fight.beams.is_empty() or fight.zones.size() >= 3 or fight.minions.size() >= 2 or not fight.pull.is_empty() or fight.marks.size() >= 4


func _go() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 else "."
	DirAccess.make_dir_recursive_absolute(folder)
	var bosses: Array = Defs.ORDER.duplicate()
	if args.size() > 1 and args[1] != "tous":
		bosses = Array(args[1].split(","))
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
	for id: String in bosses:
		if not Defs.BOSSES.has(id):
			continue
		var number := 21 + Defs.ORDER.find(id)
		await _start(id, number, mute)
		await _snap("%s_1_carte" % id, 1.35)
		# Une attaque annoncée, marque bien remplie, boss et mineur à l'image.
		var found := _skip(func() -> bool: return fight.elapsed > 5.0 and fight.b_state == "windup" and fight.b_time < fight.b_total * 0.45 and not fight.marks.is_empty() and fight.speech_time > 0.6)
		if not found:
			_skip(func() -> bool: return fight.b_state == "windup" and not fight.marks.is_empty(), 30.0)
		await _snap("%s_2_annonce" % id, 0.08)
		# Le milieu : phase 2 au moins, du danger partout.
		found = _skip(func() -> bool: return fight.phase >= 1 and fight.b_state != "phase" and _danger())
		if not found and fight.over:
			print("  %s : le robot a fini le combat avant la troisième photo (%s)" % [id, "gagné" if fight.won else "perdu"])
		await _snap("%s_3_milieu" % id, 0.2)
	if args.has("galerie"):
		await _gallery(mute)
	fight.queue_free()
	mute.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures > 0 else 0)


## Ce que les trois vues ne montrent pas : changement de phase, mort du boss, défaite, objets, Bug qui plante, heures sup.
func _gallery(mute: Node) -> void:
	# Changement de phase.
	await _start("maman_dragon", 4, mute, { "hp": 7 })
	_skip(func() -> bool: return fight.b_state == "phase")
	await _snap("g_phase", 0.5)
	# Mort du boss : le ralenti, puis le bandeau.
	await _start("reine", 3, mute, { "hp": 9, "power": 3.0 })
	_skip(func() -> bool: return fight.over, 200.0)
	await _snap("g_mort_ralenti", 0.5)
	await _snap("g_mort_bandeau", 1.5)
	# Défaite : un robot inerte, un seul casque.
	await _start("papy_jarder", 5, mute, { "hp": 1 }, 0)
	_skip(func() -> bool: return fight.over, 60.0)
	await _snap("g_defaite", 1.2)
	# Dynamite en l'air, puis café.
	await _start("bouchon", 6, mute, { "hp": 9 }, 2, true)
	_skip(func() -> bool: return not fight.bombs.is_empty() and fight.bombs[0].t > 0.25, 60.0)
	await _snap("g_dynamite", 0.05)
	_skip(func() -> bool: return fight.p_coffee > 6.0 and fight.p_swing > 0.1, 60.0)
	await _snap("g_cafe", 0.05)
	# Le Bug fige le jeu : fausse fenêtre « ne répond pas ».
	await _start("le_bug", 8, mute, { "hp": 9 })
	var before: int = 0
	_skip(func() -> bool: return fight.freezes > before, 200.0)
	await _snap("g_bug_fige", 0.45)
	# Heures sup : troisième passage, pioche à la traîne, deux défaites déjà.
	await _start("yeti", 9, mute, { "hp": 7, "chapter": 19, "scale": 7555.8, "power": 86.7, "stones": ["givre", "overflow", "gaz", "piquet", "metronome", "trilobite", "miroir"] })
	await _snap("g_heures_sup_carte", 1.35)
	_skip(func() -> bool: return fight.intro <= 0.0 and fight.elapsed > 0.5, 20.0)
	await _snap("g_heures_sup", 0.3)
	_skip(func() -> bool: return fight.elapsed > 6.0 and fight.p_swing > 0.1 and fight.strikes > 8 and fight.shots.size() > 2, 90.0)
	await _snap("g_heures_sup_coups", 0.1)
