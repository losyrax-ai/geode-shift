extends SceneTree
## Joue la descente en wagonnet sans image, à pas fixe, pour 8 graines et les 8 thèmes.
## Usage : godot --headless --path . -s tests/test_wagon.gd
## Le robot parfait doit finir sans un choc (donc chaque obstacle est franchissable),
## le robot inerte doit dérailler, et le « joueur moyen » simulé sert à régler la difficulté.

const Wagon = preload("res://wagon.gd")

const DT := 1.0 / 60.0
const THEMES := ["carriere", "egouts", "fournaise", "glace", "jardin", "bug", "vide", "siege"]
const SEEDS := [1, 7, 42, 99, 314, 2024, 65537, 123456789]
const KEYS := { "gold": TYPE_INT, "hits": TYPE_INT, "crashed": TYPE_BOOL, "seconds": TYPE_FLOAT, "best_combo": TYPE_INT }

var checks := 0
var failures := 0


## Un son muet : hors du dernier essai, le test ne dépend que de wagon.gd.
class Mute extends Node:
	var calls := 0

	func play(_id: String, _level: float = 1.0, _pitch: float = 1.0, _spread: float = 0.06, _gap: float = 0.035) -> void:
		calls += 1

	func loop(_id: String, _level: float) -> void:
		pass

	func music(_theme: String, _force: float = 0.5) -> void:
		pass


## Le pilote d'essai. Il lit les obstacles à venir dans wagon.obstacles et répond comme un joueur.
## level : 0 inerte, 1 joueur moyen (ne voit pas une part "slip" des obstacles), 2 parfait.
class Robot extends RefCounted:
	var level := 2
	var slip := 0.05
	var rng := RandomNumberGenerator.new()
	var _blind: Dictionary = { }

	func _init(skill: int = 2, seed_value: int = 1, mistakes: float = 0.05) -> void:
		level = skill
		slip = mistakes
		rng.seed = seed_value

	func think(w: Node, _delta: float = 0.0) -> Dictionary:
		var out := { "left": false, "right": false, "jump": false, "duck": false }
		if level <= 0 or w.over or w.phase >= 2:
			return out
		var v: float = maxf(w.speed, 5.0)
		var ahead: Array[Dictionary] = []
		for o: Dictionary in w.obstacles:
			if o.d - 3.0 - w.dist > v * 2.6:
				break
			if o.done or o.d + o.front < w.dist:
				continue
			if level == 1:
				var key := "%s %.2f %s" % [o.kind, o.d, o.lanes]
				if not _blind.has(key):
					_blind[key] = rng.randf() < slip
				if _blind[key]:
					continue
			ahead.append(o)
		_choose_lane(w, v, ahead, out)
		# Le premier obstacle qui me concerne décide du geste.
		var concern := INF
		for o in ahead:
			var near: float = o.d - w.dist
			match o.kind:
				"beam":
					if _over(w, o.lanes, 1.0):
						out.duck = near <= v * 0.4
						concern = near
				"gap":
					if _over(w, o.lanes, 0.9):
						out.jump = near <= v * 0.1 + 0.05
						concern = near
				"critter":
					out.jump = near <= v * 0.31
					concern = near
				"switch":
					if o.lanes[0] == w.lane:
						out.jump = near <= v * 0.31
						concern = near
			if concern < INF:
				break
		# Rien ne presse : on saute pour les pépites en l'air.
		if concern > v * 1.1 and not w.airborne:
			for i in range(w._nugget_from, w.nuggets.size()):
				var nugget: Dictionary = w.nuggets[i]
				var near: float = nugget.d - w.dist
				if near > v * 0.2:
					break
				if not nugget.taken and near > v * 0.04 and nugget.h > 1.45 and absf(nugget.x - w.lane_x) < 0.5:
					out.jump = true
		return out

	func _over(w: Node, lanes: Array, reach: float) -> bool:
		for l: int in lanes:
			if absf(w.lane_x - l * Wagon.LANE) < reach:
				return true
		return false

	## Fuit la prochaine rangée d'éboulis et de wagonnets, puis va vers les pépites.
	func _choose_lane(w: Node, v: float, ahead: Array[Dictionary], out: Dictionary) -> void:
		var row := INF
		for o in ahead:
			if o.kind == "rock" or o.kind == "cart":
				row = minf(row, o.d - o.back)
		var banned: Array = []
		var later: Array = []
		var second := INF
		for o in ahead:
			if o.kind == "rock" or o.kind == "cart":
				if o.d - o.back <= row + v * 0.5:
					banned.append_array(o.lanes)
				else:
					second = minf(second, o.d - o.back)
		for o in ahead:
			if (o.kind == "rock" or o.kind == "cart") and o.d - o.back > row + v * 0.5 and o.d - o.back <= second + v * 0.5:
				later.append_array(o.lanes)
		var target: int = w.lane
		var best := -INF
		for l: int in [-1, 0, 1]:
			var score := -0.5 * absi(l - w.lane)
			if banned.has(l):
				score -= 1000.0
			if later.has(l):
				score -= 20.0
			if absi(l - w.lane) == 2 and banned.has(0) and (row - w.dist) / v < 0.6:
				score -= 1000.0
			for o in ahead:
				if o.kind == "switch" and o.lanes[0] == l and o.d - w.dist < v * 1.2:
					score -= 2.0
			for i in range(w._nugget_from, w.nuggets.size()):
				var nugget: Dictionary = w.nuggets[i]
				if nugget.d - w.dist > v * 1.3:
					break
				if not nugget.taken and nugget.d > w.dist + 1.0 and absf(nugget.x - l * Wagon.LANE) < 0.1:
					score += 1.2
			if score > best:
				best = score
				target = l
		out.left = target < w.lane
		out.right = target > w.lane


func _init() -> void:
	_play.call_deferred()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("ÉCHEC : ", what)


## Joue une course entière. Rend le résultat, plus quelques mesures du parcours.
func _run(setup: Dictionary, robot: Robot, sound: Node) -> Dictionary:
	var wagon: Node3D = Wagon.new()
	root.add_child(wagon)
	wagon.set_physics_process(false)
	var outcome: Array[Dictionary] = []
	wagon.finished.connect(func(result: Dictionary) -> void: outcome.append(result))
	wagon.begin(setup, sound)
	var report := { "ended": false, "duration": wagon.duration, "obstacles": wagon.obstacles.size(), "pieces": wagon.nuggets.size(), "signs": wagon.signs.size() }
	report.merge(_measure(wagon))
	var ticks := 0
	var limit := int((wagon.duration + 30.0) * 60.0)
	while outcome.is_empty() and ticks < limit:
		wagon.tick(DT, robot.think(wagon, DT))
		ticks += 1
		if ticks % 12 == 0:
			wagon._process(DT * 12.0)
	report.ended = not outcome.is_empty()
	report.over = wagon.over
	report.spoken = wagon.spoken
	report.hp = wagon.hp
	if report.ended:
		report.merge(outcome[0])
		wagon.tick(DT, robot.think(wagon, DT)) # après la fin, tick ne doit plus rien faire
		report.still = wagon.elapsed == outcome[0].seconds
	wagon.queue_free()
	await process_frame
	return report


## Écart le plus court entre deux rangées d'obstacles, en secondes, et vérifie qu'aucune ne barre les trois voies.
func _measure(wagon: Node3D) -> Dictionary:
	var kinds := { }
	var tight := INF
	var walled := 0
	var end := -INF
	var blocked: Array = []
	for o: Dictionary in wagon.obstacles:
		kinds[o.kind] = true
		var from: float = o.d - o.back
		var speed: float = wagon.base_speed(from)
		if from > end + speed * 0.4:
			if end > -INF:
				tight = minf(tight, (from - end) / speed)
			blocked = []
		if o.kind == "rock" or o.kind == "cart":
			for l: int in o.lanes:
				if not blocked.has(l):
					blocked.append(l)
			if blocked.size() >= 3:
				walled += 1
		end = maxf(end, o.d + o.front)
	return { "kinds": kinds.size(), "tight": tight, "walled": walled }


func _text(report: Dictionary) -> String:
	if not report.ended:
		return "SANS FIN"
	return "%.1f s, %d choc(s)%s, %d G, %d/%d pépites, combo %d, %d obstacles (%d sortes), écart mini %.2f s, %d répliques" % [
		report.seconds, report.hits, ", DÉRAILLÉ" if report.crashed else "", report.gold, report.nuggets, report.get("pieces", report.nuggets),
		report.best_combo, report.obstacles, report.kinds, report.tight, report.spoken]


func _play() -> void:
	var mute := Mute.new()
	root.add_child(mute)
	var began := Time.get_ticks_msec()

	print("--- Robot parfait : 8 graines × 8 thèmes ---")
	var golds: Array[int] = []
	for seed_value: int in SEEDS:
		var first := { }
		for theme: String in THEMES:
			var setup := { "theme": theme, "seed": seed_value, "seconds": 70.0, "hp": 3, "value": 5, "passengers": ["jarder", "diva"], "signs": ["Panneau de l'histoire"] }
			var report: Dictionary = await _run(setup, Robot.new(2, seed_value), mute)
			var name := "graine %d %s" % [seed_value, theme]
			print("%s : %s" % [name, _text(report)])
			_check(report.ended and report.over, "%s : la course ne se termine pas" % name)
			if not report.ended:
				continue
			_check(report.hits == 0 and not report.crashed, "%s : le robot parfait a pris %d choc(s)" % [name, report.hits])
			_check(report.gold > 0 and report.bonus > 0, "%s : pas d'or ou pas de prime" % name)
			_check(absf(report.seconds - 70.0) < 1.0, "%s : durée %.1f s au lieu de 70" % [name, report.seconds])
			_check(report.still, "%s : tick() continue après la fin" % name)
			var typed := true
			for key: String in KEYS:
				typed = typed and report.has(key) and typeof(report[key]) == KEYS[key]
			_check(typed, "%s : résultat incomplet ou mal typé" % name)
			if first.is_empty():
				first = report
				golds.append(report.gold)
				_check(report.kinds == 6, "%s : %d sortes d'obstacles au lieu de 6" % [name, report.kinds])
				_check(report.tight >= 0.85, "%s : deux rangées à %.2f s d'écart" % [name, report.tight])
				_check(report.walled == 0, "%s : une rangée barre les trois voies" % name)
				_check(report.signs >= 12 and report.spoken >= 5, "%s : %d panneaux, %d répliques" % [name, report.signs, report.spoken])
			else:
				_check(report.gold == first.gold and report.obstacles == first.obstacles, "%s : le parcours dépend du thème" % name)

	print("--- Robot inerte : il doit dérailler ---")
	for i in range(SEEDS.size()):
		var report: Dictionary = await _run({ "theme": THEMES[i], "seed": SEEDS[i] }, Robot.new(0), mute)
		print("graine %d inerte : %s" % [SEEDS[i], _text(report)])
		_check(report.ended and report.crashed and report.hits == 3, "graine %d : le robot inerte survit" % SEEDS[i])
		_check(report.ended and report.seconds < 60.0, "graine %d : le robot inerte tient trop longtemps" % SEEDS[i])

	print("--- Joueur moyen simulé (ne voit pas 10 % des obstacles) ---")
	var total_hits := 0
	var crashes := 0
	var runs := 0
	for seed_value: int in SEEDS:
		for attempt in range(4):
			var report: Dictionary = await _run({ "theme": "carriere", "seed": seed_value }, Robot.new(1, seed_value * 10 + attempt, 0.1), mute)
			runs += 1
			total_hits += report.get("hits", 9)
			crashes += int(report.get("crashed", true))
			_check(report.ended, "graine %d essai %d : la course ne se termine pas" % [seed_value, attempt])
	print("%d courses : %.2f choc(s) en moyenne, %d déraillement(s)" % [runs, float(total_hits) / runs, crashes])
	_check(float(total_hits) / runs <= 2.0, "le joueur moyen prend %.2f chocs en moyenne" % (float(total_hits) / runs))
	_check(crashes * 4 <= runs, "le joueur moyen déraille %d fois sur %d" % [crashes, runs])

	print("--- Cas limites ---")
	var bare: Dictionary = await _run({ }, Robot.new(2), mute)
	print("sans réglage : %s" % _text(bare))
	_check(bare.ended and bare.hits == 0 and bare.gold > 0, "réglages par défaut")
	var odd: Dictionary = await _run({ "theme": "inconnu", "colors": [Color.RED, "pas une couleur"], "signs": "pas une liste", "seed": -5, "seconds": 3.0, "hp": 0, "value": 0, "passengers": ["bidule", 12, "diva"] }, Robot.new(2), mute)
	print("réglages tordus : %s" % _text(odd))
	_check(odd.ended and odd.hits == 0 and odd.gold > 0, "réglages tordus")
	for pair: Array in [[40.0, 0.6], [55.0, 1.0], [120.0, 1.5], [90.0, 2.0]]:
		for seed_value: int in [3, 77]:
			var report: Dictionary = await _run({ "theme": "glace", "seed": seed_value, "seconds": pair[0], "difficulty": pair[1], "hp": 5, "value": 1 }, Robot.new(2, seed_value), mute)
			print("graine %d, %d s, difficulté %.1f : %s" % [seed_value, pair[0], pair[1], _text(report)])
			_check(report.ended and report.hits == 0, "%d s difficulté %.1f graine %d : %d choc(s)" % [pair[0], pair[1], seed_value, report.get("hits", -1)])
			_check(report.ended and absf(report.seconds - pair[0]) < 1.0, "%d s : durée %.1f" % [pair[0], report.get("seconds", -1.0)])
			_check(report.tight >= 0.85, "difficulté %.1f : deux rangées à %.2f s" % [pair[1], report.tight])
	var fragile: Dictionary = await _run({ "seed": 11, "hp": 1 }, Robot.new(0), mute)
	print("un seul casque, inerte : %s" % _text(fragile))
	_check(fragile.ended and fragile.crashed and fragile.hits == 1, "un seul casque : un choc doit suffire")
	var lonely: Dictionary = await _run({ "seed": 5, "passengers": [], "theme": "vide" }, Robot.new(2), mute)
	_check(lonely.ended and lonely.spoken >= 5, "sans passager, le wagonnet doit commenter")
	var again: Dictionary = await _run({ "theme": "siege", "seed": 1, "seconds": 70.0, "hp": 3, "value": 5, "passengers": ["jarder", "diva"], "signs": ["Panneau de l'histoire"] }, Robot.new(2, 1), mute)
	_check(again.ended and again.gold == golds[0], "même graine, même résultat")
	_check(mute.calls > 1000, "le son n'est presque jamais appelé (%d fois)" % mute.calls)
	# Comme le jeu s'en sert : begin() avant d'entrer dans l'arbre, puis la boucle du moteur et un pilote branché sur "bot".
	var loose: Node3D = Wagon.new()
	var driver := Robot.new(2, 21)
	var ended: Array[Dictionary] = []
	loose.finished.connect(func(result: Dictionary) -> void: ended.append(result))
	loose.bot = driver.think
	loose.begin({ "theme": "fournaise", "seed": 21, "seconds": 30.0, "passengers": ["diva"] }, mute)
	root.add_child(loose)
	loose.set_physics_process(false)
	for i in range(60 * 45):
		if loose.over:
			break
		loose._physics_process(DT)
		if i % 12 == 0:
			loose._process(DT * 12.0)
	print("begin() hors de l'arbre, pilote branché sur bot : %.1f s, %d choc(s), %d G" % [loose.elapsed, loose.hits, loose.gold])
	_check(loose.over and ended.size() == 1 and loose.hits == 0 and loose.gold > 0, "begin() avant add_child puis _physics_process avec bot")
	_check(loose.read_input().keys() == ["left", "right", "jump", "duck"], "read_input() ne rend pas les quatre commandes")
	loose.queue_free()
	await process_frame
	# Avec le vrai module de son du jeu : sans image, il doit tout avaler sans broncher.
	var script: GDScript = load("res://sfx.gd")
	_check(script != null and script.can_instantiate(), "sfx.gd ne se charge pas")
	if script != null and script.can_instantiate():
		var sound: Node = script.new()
		root.add_child(sound)
		var real: Dictionary = await _run({ "theme": "egouts", "seed": 42, "passengers": ["perle"] }, Robot.new(2, 42), sound)
		print("avec sfx.gd : %s" % _text(real))
		_check(real.ended and real.hits == 0, "course avec le vrai sfx.gd")
		sound.queue_free()

	print("or du robot parfait (value 5, 70 s) selon la graine : %s" % str(golds))
	print("durée du test : %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0))
	if failures == 0:
		print("RÉUSSI : %d vérifications, 0 échec(s)" % checks)
	else:
		print("ÉCHEC : %d vérifications, %d échec(s)" % [checks, failures])
	quit(1 if failures > 0 else 0)
