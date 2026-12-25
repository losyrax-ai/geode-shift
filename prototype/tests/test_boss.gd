extends SceneTree
## Joue les combats de boss sans image, à pas fixe, avec un robot qui lit l'état du combat comme un joueur lirait l'écran.
## Usage : godot --headless --path . -s tests/test_boss.gd [-- boss[,boss…] [graines]]
## Le robot aux 99 casques doit battre chaque boss, le robot inerte à un seul casque doit perdre,
## et aucune ligne « SCRIPT ERROR » ne doit sortir.

const Boss = preload("res://boss.gd")
const Defs = preload("res://boss_defs.gd")

const DT := 1.0 / 60.0
const LIMIT := 300.0 # cinq minutes simulées, au-delà le combat est déclaré sans fin
const KEYS := { "won": TYPE_BOOL, "time": TYPE_FLOAT, "hurt": TYPE_INT, "used": TYPE_DICTIONARY }
const KINDS := ["charge", "ring", "volley", "rain", "lob", "beam", "summon", "zone", "cone", "line", "pull", "teleport", "dive", "slam"]

var checks := 0
var failures := 0


## Un son muet qui compte ce qu'on lui demande.
class Mute extends Node:
	var calls := 0
	var names: Dictionary = { }
	var songs: Array = []

	func play(id: String, _level: float = 1.0, _pitch: float = 1.0, _spread: float = 0.06, _gap: float = 0.035) -> void:
		calls += 1
		names[id] = int(names.get(id, 0)) + 1

	func music(theme: String, _force: float = 0.5) -> void:
		songs.append(theme)


## Le robot. level : 0 inerte, 1 fonce et tape sans rien esquiver, 2 lit les annonces et esquive.
## sloppy : le « joueur moyen ». Il réagit en 0,2 s, hésite entre deux coups et n'ose approcher que quand le boss souffle.
class Bot extends RefCounted:
	var level := 2
	var use_items := false
	var sloppy := false
	var skip_intro := true
	var rolls := 0
	var rng := RandomNumberGenerator.new()
	var _move := Vector2.ZERO
	var _roll := false
	var _wait := 0
	var _pause := 0.0

	func _init(skill: int = 2, with_items: bool = false, average: bool = false, seed_value: int = 1) -> void:
		level = skill
		use_items = with_items
		sloppy = average
		rng.seed = seed_value

	func think(f: Node, _delta: float = 0.0) -> Dictionary:
		var out := { "move": Vector2.ZERO, "aim": Vector2.ZERO, "attack": false, "dodge": false, "use": "" }
		if level <= 0 or f.over:
			return out
		if f.intro > 0.0:
			out.dodge = skip_intro
			return out
		var me: Vector2 = f.p_pos
		var boss: Vector2 = f.b_pos
		var to_boss := boss - me
		var gap: float = to_boss.length() - float(f.b_radius)
		var open: bool = not f.b_shield and not f.b_hidden
		# Qui taper : le boss s'il est à portée et vulnérable, sinon la bestiole la plus proche.
		out.aim = to_boss
		var reach: float = f.REACH - 0.15
		if open and gap <= reach:
			out.attack = true
		else:
			var best := reach
			for minion: Dictionary in f.minions:
				var to: Vector2 = minion.p - me
				if to.length() - float(minion.r) < best:
					best = to.length() - float(minion.r)
					out.aim = to
					out.attack = true
		if level == 1:
			out.move = to_boss.normalized() if gap > 1.0 else Vector2.ZERO
			return out
		if sloppy and out.attack and f.p_cool <= 0.0:
			_pause -= 1.0 / 60.0
			if _pause > 0.0:
				out.attack = false
			elif rng.randf() < 0.35:
				_pause = 0.3
		_wait -= 1
		if _wait <= 0:
			_wait = 12 if sloppy else 4
			_plan(f, open and (not sloppy or f.b_state in ["idle", "rest"] or f.b_attack.get("kind", "") in ["summon", "rain", "zone", "lob", "line", "teleport"]))
		out.move = _move
		if _roll:
			_roll = false
			out.dodge = true
			rolls += 1
		if use_items:
			out.use = _item(f, open, gap)
			if out.use == "dynamite":
				out.aim = to_boss
		return out

	func _item(f: Node, open: bool, gap: float) -> String:
		if int(f.items.get("sandwich", 0)) > 0 and f.hp < f.max_hp:
			return "sandwich"
		if int(f.items.get("cafe", 0)) > 0 and f.p_coffee <= 0.0 and open and f.elapsed > 3.0:
			return "cafe"
		if int(f.items.get("fusee", 0)) > 0 and open and f.b_state == "windup" and f.elapsed > 5.0:
			return "fusee"
		if int(f.items.get("dynamite", 0)) > 0 and f.bombs.is_empty() and open and f.b_state in ["idle", "rest", "windup"] and gap > 2.6 and gap < 6.0:
			return "dynamite"
		return ""

	## Choisit où marcher : douze directions, trois instants, le moins risqué gagne ; à risque égal, le plus près du but.
	func _plan(f: Node, open: bool) -> void:
		var me: Vector2 = f.p_pos
		var speed: float = f.SPEED * f.agility * f.slow_at(me)
		var drift: Vector2 = f.pull_at(me)
		var goal := _goal(f, open)
		var best := INF
		var best_now := 0.0
		var pick := Vector2.ZERO
		for i in range(-1, 12):
			var dir := Vector2.ZERO if i < 0 else Vector2.from_angle(i * TAU / 12.0)
			var cost := 0.0
			var first := 0.0
			var spot := me
			for k in range(1, 4):
				var t := 0.15 * k
				spot = (me + (dir * speed + drift) * t).limit_length(f.ARENA - 0.5)
				var here := risk(f, spot, t)
				if k == 1:
					first = here
				cost += here * (4 - k)
			cost += spot.distance_to(goal) * 0.12
			if dir.distance_to(_move) < 0.1:
				cost -= 0.08
			if cost < best:
				best = cost
				best_now = first
				pick = dir
		_move = pick
		if best_now < 1.0 or f.p_roll > 0.0 or f.p_roll_wait > 0.0:
			return
		# Aucune issue à pied : roulade vers l'endroit le plus sûr à l'arrivée.
		var far: float = f.ROLL_SPEED * f.ROLL_TIME
		best = INF
		for i in range(12):
			var dir := Vector2.from_angle(i * TAU / 12.0)
			var land := (me + dir * far).limit_length(f.ARENA - 0.5)
			var cost := risk(f, land, f.ROLL_TIME + 0.05) * 3.0 + risk(f, land, f.ROLL_TIME + 0.25) * 2.0 + risk(f, land, f.ROLL_TIME + 0.5) + land.distance_to(goal) * 0.05
			if cost < best:
				best = cost
				pick = dir
		_move = pick
		_roll = true
		_wait = 12 if sloppy else 6

	func _goal(f: Node, open: bool) -> Vector2:
		var me: Vector2 = f.p_pos
		var boss: Vector2 = f.b_pos
		var away := me - boss
		if away.length() < 0.05:
			away = Vector2.DOWN
		var keep: float = float(f.b_radius) + (1.0 if open else (3.0 if sloppy else 4.5))
		return (boss + away.normalized() * keep).limit_length(f.ARENA - 1.2)

	## Où sera ce projectile dans "t" secondes, rebond au mur et retour à l'envoyeur compris, à peu près.
	func _shot_at(f: Node, shot: Dictionary, t: float) -> Vector2:
		var p: Vector2 = shot.p
		var v: Vector2 = shot.v
		var back: float = shot.back
		if back > 0.0 and float(shot.age) + t > back:
			var out := maxf(0.0, back - float(shot.age))
			return (p + v * out).move_toward(f.b_pos, 11.0 * maxf(0.0, t - out - 0.25))
		p += v * t
		var limit: float = f.ARENA - float(shot.r)
		if int(shot.bounce) > 0 and p.length() > limit:
			p = p.normalized() * maxf(0.0, 2.0 * limit - p.length())
		return p

	## Risque d'être touché en "spot" dans "t" secondes : 1 et plus, c'est un coup quasi certain.
	func risk(f: Node, spot: Vector2, t: float) -> float:
		var total := 0.0
		for mark: Dictionary in f.marks:
			if mark.get("blast", false) or not (mark.hurt or mark.threat):
				continue
			if f.inside_mark(mark, spot, 0.45):
				total += 1.0 if float(mark.t) < t + 0.1 else 0.3
		if f.b_state == "act" and f.b_attack.get("kind", "") == "charge":
			var path: Array = f.b_work.path
			var from: Vector2 = f.b_pos
			var spent := 0.0
			for i in range(int(f.b_work.i) + 1, path.size()):
				var to: Vector2 = path[i]
				var leg := to - from
				if leg.length() > 0.05:
					var along := clampf((spot - from).dot(leg.normalized()), 0.0, leg.length())
					var side := spot.distance_to(from + leg.normalized() * along)
					var when: float = spent + along / float(f.b_attack.speed)
					if side < float(f.b_radius) + 1.0 and absf(when - t) < 0.3:
						total += 1.0
					spent += leg.length() / float(f.b_attack.speed)
				from = to
		for shot: Dictionary in f.shots:
			var p: Vector2 = shot.p
			if p.distance_to(spot) > 9.0:
				continue
			var a := _shot_at(f, shot, maxf(0.0, t - 0.15))
			var b := _shot_at(f, shot, t)
			if Geometry2D.get_closest_point_to_segment(spot, a, b).distance_to(spot) < float(shot.r) + 0.7:
				total += 1.0
		for ring: Dictionary in f.rings:
			if ring.harmless or ring.done:
				continue
			var at: float = float(ring.r) + float(ring.speed) * t
			var before: float = float(ring.r) + float(ring.speed) * maxf(0.0, t - 0.15)
			var d: float = spot.distance_to(ring.c)
			if d > before - 0.7 and d < at + 0.7:
				total += 1.0
		for beam: Dictionary in f.beams:
			var wait: float = float(f.b_time) if beam.warn else 0.0
			var turned := { "angle": float(beam.angle) + float(beam.turn) * maxf(0.0, t - wait), "width": beam.width }
			if f.beam_hits(spot, turned, 0.75):
				total += 1.0 if t >= wait - 0.1 else 0.3
		for zone: Dictionary in f.zones:
			if spot.distance_to(zone.p) < float(zone.r) + 0.35:
				if not zone.hurt:
					total += 0.15
				else:
					total += 1.0 if float(zone.arm) < t + 0.25 else 0.4
		for minion: Dictionary in f.minions:
			if float(minion.daze) <= 0.0 and spot.distance_to(minion.p) < float(minion.r) + 0.4 + float(minion.speed) * t * 0.5:
				total += 0.6
		for bomb: Dictionary in f.bombs:
			if spot.distance_to(bomb.to) < f.BOMB_RADIUS + 0.4:
				total += 1.0 if 1.0 - float(bomb.t) < t + 0.35 else 0.4
		if not f.pull.is_empty() and float(f.pull.core) > 0.0 and spot.distance_to(f.pull.c) < float(f.pull.core) + 1.0:
			total += 1.0
		return total


func _init() -> void:
	_go.call_deferred()


func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("  RATÉ : " + text)


## Joue un combat entier et rend ce qu'on a observé. "fight" permet de rejouer sur le même nœud.
func _run(setup: Dictionary, robot: Bot, sound: Node, fight: Node3D = null, watch: Callable = Callable()) -> Dictionary:
	var own := fight == null
	if own:
		fight = Boss.new()
		root.add_child(fight)
		fight.set_physics_process(false)
		fight.set_process(false)
	var got: Array = []
	var on_end := func(result: Dictionary) -> void: got.append(result)
	fight.finished.connect(on_end)
	fight.begin(setup, sound)
	var report := {
		"ended": false, "won": false, "time": -1.0, "hurt": -1, "used": { }, "gold": 0, "phase": 0, "b_max": fight.b_max, "pity": false,
		"most_shots": 0, "most_marks": 0, "most_minions": 0, "kinds": { }, "over_at": -1.0, "intro": 0.0, "early": 0.0,
	}
	var steps := 0
	var limit := int((LIMIT + 10.0) / DT)
	var was_intro := true
	while got.is_empty() and steps < limit:
		fight.tick(DT, robot.think(fight, DT))
		steps += 1
		if was_intro:
			if fight.intro > 0.0:
				report.intro += DT
			else:
				was_intro = false
				report.pity = fight.speech == fight.info.lines.pity
		if fight.b_attack.has("kind"):
			report.kinds[fight.b_attack.kind] = true
		report.most_shots = maxi(report.most_shots, fight.shots.size())
		report.most_marks = maxi(report.most_marks, fight.marks.size())
		report.most_minions = maxi(report.most_minions, fight.minions.size())
		if fight.over and report.over_at < 0.0:
			report.over_at = fight.elapsed
		if watch.is_valid():
			watch.call(fight, steps)
		if steps % 20 == 0:
			# L'image n'existe pas ici, mais son code doit tourner sans erreur.
			fight._process(DT * 20.0)
			fight.hud._process(DT * 20.0)
	fight.finished.disconnect(on_end)
	report.ended = not got.is_empty()
	report.steps = steps
	report.hp = fight.hp
	report.b_hp = fight.b_hp
	report.speech = fight.speech_count
	report.rolls = robot.rolls
	report.swings = fight.swings
	report.strikes = fight.strikes
	report.state = fight.b_state
	var causes: Dictionary = { }
	for entry: Dictionary in fight.hurt_log:
		var key := "%s/%s" % [entry.by, entry.attack]
		causes[key] = int(causes.get(key, 0)) + 1
	var parts: PackedStringArray = []
	for key: String in causes:
		parts.append("%s ×%d" % [key, causes[key]])
	report.causes = ", ".join(parts)
	if report.ended:
		var result: Dictionary = got[0]
		report.result = result
		for key: String in KEYS:
			_check(result.has(key) and typeof(result[key]) == KEYS[key], "%s : le résultat n'a pas « %s » du bon type" % [setup.boss, key])
		report.won = result.won
		report.time = result.time
		report.hurt = result.hurt
		report.used = result.used
		report.gold = result.get("gold", 0)
		report.phase = result.get("phase", 0)
		# Après la fin, tick ne doit plus rien faire ni rien émettre.
		var again: Array = []
		var late := func(_result: Dictionary) -> void: again.append(1)
		fight.finished.connect(late)
		for i in range(30):
			fight.tick(DT, robot.think(fight, DT))
		fight.finished.disconnect(late)
		_check(again.is_empty(), "%s : « finished » émis deux fois" % setup.boss)
	if own:
		fight.queue_free()
	return report


func _setup(boss: String, extra: Dictionary = { }) -> Dictionary:
	var setup := { "boss": boss, "hp": 99, "power": 1.0, "stones": [], "items": { "dynamite": 0, "sandwich": 0, "cafe": 0 }, "agility": 1.0, "seed": 123, "tries": 0 }
	setup.merge(extra, true)
	return setup


func _data() -> void:
	_check(Defs.ORDER == ["reine", "bouchon", "maman_dragon", "yeti", "papy_jarder", "le_bug", "mme_chiffre", "mamie"], "les huit boss, dans l'ordre")
	var last := 0
	for id: String in Defs.ORDER:
		var info: Dictionary = Defs.BOSSES.get(id, { })
		_check(not info.is_empty(), "%s : pas de fiche" % id)
		if info.is_empty():
			continue
		var lines: Dictionary = info.lines
		var amount: int = lines.taunt.size() + lines.phase.size() + lines.win.size() + 2
		_check(amount >= 10, "%s : %d répliques seulement" % [id, amount])
		_check(lines.phase.size() == 2 and lines.win.size() >= 1 and str(lines.death) != "" and str(lines.pity) != "", "%s : il manque un cri de phase, une réplique de victoire, de mort ou de pitié" % id)
		_check(str(info.name) != "" and str(info.title) != "", "%s : nom ou sous-titre vide" % id)
		_check(int(info.hits) >= 55 and int(info.hits) <= 80 and int(info.hits) >= last, "%s : %d coups (55 à 80, de plus en plus)" % [id, info.hits])
		last = int(info.hits)
		_check(info.phases.size() == 3, "%s : il faut trois phases" % id)
		var seen: Dictionary = { }
		for list: Array in info.phases:
			_check(list.size() >= 2, "%s : une phase n'a qu'une attaque" % id)
			for key: String in list:
				seen[key] = true
				var spec := Defs.attack(id, key)
				_check(KINDS.has(spec.get("kind", "")), "%s : attaque « %s » de sorte inconnue" % [id, key])
				if spec.has("then"):
					_check(info.attacks.has(spec.then), "%s : « %s » enchaîne sur une attaque absente" % [id, key])
		_check(seen.size() >= 5, "%s : %d attaques différentes seulement" % [id, seen.size()])


func _go() -> void:
	var began := Time.get_ticks_msec()
	var args := OS.get_cmdline_user_args()
	var bosses: Array = Defs.ORDER.duplicate()
	if args.size() > 0 and args[0] != "tous":
		bosses = Array(args[0].split(","))
	var seeds: Array = [123, 7, 2024]
	if args.size() > 1:
		seeds = []
		for text: String in args[1].split(","):
			seeds.append(int(text))
	var mute := Mute.new()
	root.add_child(mute)
	_data()

	# 1. Le robot aux 99 casques bat chaque boss ; le robot inerte à un casque perd.
	var times: Dictionary = { }
	var average: Dictionary = { }
	var sums: Dictionary = { }
	var hurts: Dictionary = { }
	var clean: Dictionary = { }
	for id: String in bosses:
		for seed_value: int in seeds:
			var report: Dictionary = _run(_setup(id, { "seed": seed_value }), Bot.new(2), mute)
			times[id] = report.time if not times.has(id) else times[id]
			sums[id] = float(sums.get(id, 0.0)) + report.time
			print("%-13s graine %-5d : %s en %5.1f s, %2d coup(s) reçu(s), %3d coups de pioche portés sur %3d, %2d roulades, %d répliques, jusqu'à %d projectiles et %d marques" % [
				id, seed_value, "gagné" if report.won else ("perdu" if report.ended else "SANS FIN (%s, %d PV restants)" % [report.state, report.b_hp]),
				report.time, report.hurt, report.strikes, report.swings, report.rolls, report.speech, report.most_shots, report.most_marks])
			_check(report.ended, "%s : le combat ne finit pas en %d s" % [id, LIMIT])
			_check(report.won, "%s : le robot aux 99 casques doit gagner" % id)
			_check(report.ended and report.time >= 35.0 and report.time <= 150.0, "%s : durée %.1f s (attendu entre 35 et 150)" % [id, report.time])
			_check(report.phase == 3, "%s : le boss meurt en phase %d" % [id, report.phase])
			_check(report.hurt <= 40, "%s : %d coups reçus, les annonces ne suffisent pas à esquiver" % [id, report.hurt])
			_check(report.speech >= 5, "%s : le boss n'a presque rien dit (%d)" % [id, report.speech])
			_check(absf(report.intro - 0.3) < 0.1, "%s : l'ouverture ne se passe pas avec la roulade (%.2f s)" % [id, report.intro])
			_check(report.kinds.size() >= 3, "%s : %d sortes d'attaque vues" % [id, report.kinds.size()])
			if report.hurt > 0:
				print("              touché par : %s" % report.causes)
			var human: Dictionary = _run(_setup(id, { "seed": seed_value }), Bot.new(2, false, true, seed_value), mute)
			average[id] = float(average.get(id, 0.0)) + human.time
			hurts[id] = int(hurts.get(id, 0)) + human.hurt
			clean[id] = int(clean.get(id, 0)) + report.hurt
			print("%-13s joueur moyen : %s en %5.1f s, %2d coup(s) reçu(s) (%s)" % [id, "gagné" if human.won else "PAS GAGNÉ", human.time, human.hurt, human.causes])
			_check(human.won, "%s : le joueur moyen aux 99 casques doit gagner" % id)
			_check(human.won and human.time >= 40.0 and human.time <= 170.0, "%s : joueur moyen, durée %.1f s (attendu entre 40 et 170)" % [id, human.time])
			_check(human.hurt <= 40, "%s : joueur moyen, %d coups reçus" % [id, human.hurt])
		var still: Dictionary = _run(_setup(id, { "hp": 1 }), Bot.new(0), mute)
		print("%-13s inerte, 1 casque : %s en %.1f s" % [id, "perdu" if still.ended and not still.won else "PAS PERDU", still.time])
		_check(still.ended and not still.won, "%s : le robot inerte doit perdre" % id)
		_check(still.ended and still.hurt == 1 and still.time < 40.0, "%s : inerte, %d coup(s) en %.1f s" % [id, still.hurt, still.time])
		_check(absf(still.intro - 2.5) < 0.05, "%s : l'ouverture dure %.2f s au lieu de 2,5" % [id, still.intro])
	_check(mute.songs.size() > 0 and mute.songs[0] == "boss", "la musique « boss » n'est pas demandée")
	_check(mute.calls > 100 * bosses.size(), "le son n'est presque jamais appelé (%d fois)" % mute.calls)

	var first: String = bosses[0]
	var last: String = bosses[bosses.size() - 1]

	# 2. La puissance de la pioche : les PV suivent, le combat garde sa durée.
	for id: String in [first, last]:
		var base: float = times[id]
		for strength: float in [1.0, 3.0, 10.0, 50.0]:
			var report: Dictionary = _run(_setup(id, { "power": strength }), Bot.new(2), mute)
			print("%-13s puissance %4.0f : %d PV, %s en %.1f s, %d coup(s) reçu(s)" % [id, strength, report.b_max, "gagné" if report.won else "PAS GAGNÉ", report.time, report.hurt])
			_check(report.won, "%s : puissance %.0f, le robot doit gagner" % [id, strength])
			_check(is_equal_approx(report.b_max, strength * float(Defs.BOSSES[id].hits)), "%s : puissance %.0f, %d PV" % [id, strength, report.b_max])
			_check(report.won and absf(report.time - base) < base * 0.35 + 5.0, "%s : puissance %.0f, durée %.1f s contre %.1f s" % [id, strength, report.time, base])

	# 3. Heures sup : chapitre au-delà du huitième, « scale » qui s'envole. Le combat reste jouable.
	for row: Array in [[0, 1.0, 1.0], [3, 4.1, 3.0], [7, 26.8, 10.0], [9, 68.7, 50.0], [15, 1152.9, 50.0], [26, 203000.0, 330.0], [2, 2.56, 50.0]]:
		var id: String = Defs.ORDER[int(row[0]) % Defs.ORDER.size()]
		if not bosses.has(id):
			continue
		var report: Dictionary = _run(_setup(id, { "chapter": row[0], "scale": row[1], "power": row[2] }), Bot.new(2), mute)
		var hits: float = report.b_max / float(row[2])
		print("%-13s chapitre %2d, scale %8.1f, puissance %5.1f : %.0f coups à donner, %s en %.1f s, %d coup(s) reçu(s)" % [id, row[0], row[1], row[2], hits, "gagné" if report.won else "PAS GAGNÉ", report.time, report.hurt])
		_check(report.won, "%s : chapitre %d, le robot doit gagner" % [id, row[0]])
		_check(hits >= 30.0 and hits <= 135.0, "%s : chapitre %d, %.0f coups à donner" % [id, row[0], hits])
		_check(report.won and report.time <= 200.0, "%s : chapitre %d, durée %.1f s" % [id, row[0], report.time])

	# 4. Après deux défaites, le boss a un quart de PV en moins et le dit.
	var pity: Dictionary = _run(_setup(first, { "tries": 2 }), Bot.new(2), mute)
	_check(is_equal_approx(pity.b_max, 0.75 * float(Defs.BOSSES[first].hits)), "tries 2 : %d PV au lieu de 75 %%" % pity.b_max)
	_check(pity.pity, "tries 2 : le boss ne se moque pas")
	_check(pity.won and pity.time < times[first], "tries 2 : le combat devrait être plus court (%.1f s)" % pity.time)
	var once: Dictionary = _run(_setup(first, { "tries": 1, "hp": 1 }), Bot.new(0), mute)
	_check(is_equal_approx(once.b_max, float(Defs.BOSSES[first].hits)) and not once.pity, "tries 1 : pas encore de pitié")

	# 5. Les pierres : toutes ensemble, en double, et des inconnues. Rien ne casse, et ça aide.
	var all_stones := ["echo", "fer", "cupide", "trilobite", "metronome", "miroir", "larme", "braise", "vide", "doigt"]
	var loaded: Dictionary = _run(_setup(last, { "stones": all_stones + ["echo", "braise", "caillou_inconnu", "", "defaut", "gaz", "givre", "overflow", "hustle", "alu", "piquet", "merguez", "xanax", "champi", "plansocial", "pyrite", "buzz", "dividende"] }), Bot.new(2), mute)
	print("%-13s toutes les pierres : %s en %.1f s, %d G ramassés" % [last, "gagné" if loaded.won else "PAS GAGNÉ", loaded.time, loaded.gold])
	_check(loaded.won, "toutes les pierres : le robot doit gagner")
	_check(loaded.won and loaded.time < times[last], "toutes les pierres : %.1f s, pas plus court que sans (%.1f s)" % [loaded.time, times[last]])
	_check(loaded.gold > 0, "citrine cupide : pas d'or ramassé")
	for stone: String in all_stones:
		var alone: Dictionary = _run(_setup(first, { "stones": [stone, stone] }), Bot.new(2), mute)
		print("%-13s deux %-9s : %s en %.1f s" % [first, stone, "gagné" if alone.won else "PAS GAGNÉ", alone.time])
		_check(alone.won, "pierre %s : le robot doit gagner" % stone)
		_check(alone.won and alone.time <= times[first] * 1.15 + 3.0, "pierre %s : %.1f s contre %.1f s sans" % [stone, alone.time, times[first]])

	# 6. Les objets : comptés quand ils servent, jamais en dessous de zéro.
	var packed: Dictionary = _run(_setup(first, { "hp": 6, "items": { "dynamite": 2, "sandwich": 1, "cafe": 1, "fusee": 2, "canari": 1 } }), Bot.new(2, true), mute)
	print("%-13s avec objets, 6 casques : %s en %.1f s, %d coup(s) reçu(s), utilisés %s" % [first, "gagné" if packed.won else "perdu", packed.time, packed.hurt, packed.used])
	_check(packed.ended and int(packed.used.get("dynamite", -1)) == 2 and int(packed.used.get("cafe", -1)) == 1 and int(packed.used.get("fusee", -1)) == 2, "objets : dynamite, café et fusées mal comptés (%s)" % str(packed.used))
	_check(not packed.used.has("canari"), "objets : un objet sans usage ici ne doit pas apparaître dans le résultat")
	_check(packed.ended and int(packed.used.get("sandwich", -1)) == (1 if packed.hurt > 0 else 0), "objets : sandwich mal compté (%s, %d coups reçus)" % [str(packed.used), packed.hurt])
	_check(packed.ended and packed.time < times[first], "objets : deux dynamites et un café devraient raccourcir le combat (%.1f s)" % packed.time)
	var empty: Dictionary = _run(_setup(first, { "hp": 2, "items": { } }), Bot.new(2, true), mute)
	_check(empty.ended and int(empty.used.get("dynamite", -1)) == 0 and int(empty.used.get("sandwich", -1)) == 0 and int(empty.used.get("cafe", -1)) == 0 and int(empty.used.get("fusee", -1)) == 0, "objets : rien en poche, rien d'utilisé (%s)" % str(empty.used))
	_items(mute)

	# 7. Le même nœud rejoue : begin remet tout à zéro, et le robot fonceur finit par perdre avec trois casques.
	var fight: Node3D = Boss.new()
	root.add_child(fight)
	fight.set_physics_process(false)
	fight.set_process(false)
	var rush: Dictionary = _run(_setup(last, { "hp": 3 }), Bot.new(1), mute, fight)
	print("%-13s fonceur, 3 casques : %s en %.1f s" % [last, "perdu" if rush.ended and not rush.won else "PAS PERDU", rush.time])
	_check(rush.ended and not rush.won and rush.hurt == 3, "fonceur : il doit perdre en trois coups (%d)" % rush.hurt)
	_check(fight.over, "après la défaite, « over » doit être vrai")
	var retry: Dictionary = _run(_setup(last, { "tries": 1 }), Bot.new(2), mute, fight)
	_check(retry.won and retry.hurt < 99, "rejouer sur le même nœud : le robot doit gagner")
	_check(retry.won and absf(retry.time - times[last]) < 0.01, "même graine, même combat : %.2f s contre %.2f s" % [retry.time, times[last]])
	var odd: Dictionary = _run({ "boss": "pas_un_boss" }, Bot.new(0), mute, fight)
	_check(odd.ended and not odd.won, "un boss inconnu et un réglage vide ne doivent pas planter")
	fight.queue_free()

	# 7 bis. Un jeu de sept pierres fortes (le maximum en poche) : le combat raccourcit sans devenir une formalité.
	var build: Dictionary = _run(_setup(last, { "stones": ["overflow", "givre", "metronome", "braise", "larme", "echo", "doigt"] }), Bot.new(2), mute)
	print("%-13s sept pierres fortes : %s en %.1f s, phase finale %d" % [last, "gagné" if build.won else "PAS GAGNÉ", build.time, build.phase])
	_check(build.won and build.phase == 3, "sept pierres : le boss doit quand même passer ses trois phases")
	_check(build.won and build.time >= 12.0 and build.time < times[last], "sept pierres : %.1f s" % build.time)
	await _keyboard(mute)

	# 8. Avec le vrai module de son du jeu : sans image, il doit tout avaler sans broncher.
	var script: GDScript = load("res://sfx.gd")
	_check(script != null and script.can_instantiate(), "sfx.gd ne se charge pas")
	if script != null and script.can_instantiate():
		var sound: Node = script.new()
		root.add_child(sound)
		var real: Dictionary = _run(_setup(first, { "seed": 7 }), Bot.new(2), sound)
		print("%-13s avec sfx.gd : %s en %.1f s" % [first, "gagné" if real.won else "PAS GAGNÉ", real.time])
		_check(real.won, "combat avec le vrai sfx.gd")
		sound.queue_free()

	print("--- moyennes sur %d graine(s) ---" % seeds.size())
	for id: String in bosses:
		print("%-13s robot adroit %5.1f s, %4.1f coup(s) reçu(s) ; joueur moyen %5.1f s, %4.1f coup(s) reçu(s)" % [id, sums[id] / seeds.size(), float(clean[id]) / seeds.size(), average[id] / seeds.size(), float(hurts[id]) / seeds.size()])
	print("sons demandés : %s" % ", ".join(PackedStringArray(mute.names.keys())))
	print("durée du test : %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0))
	if failures == 0:
		print("RÉUSSI : %d vérifications, 0 échec(s)" % checks)
	else:
		print("ÉCHEC : %d vérifications, %d échec(s)" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Les commandes du joueur : read_input lit le clavier, et le moteur fait tourner le combat tout seul.
func _keyboard(mute: Node) -> void:
	var keys := { "gauche": KEY_A, "droite": KEY_D, "haut": KEY_W, "bas": KEY_S, "sauter": KEY_SPACE, "creuser": KEY_CTRL }
	for action: String in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.3)
			var key := InputEventKey.new()
			key.physical_keycode = keys[action]
			InputMap.action_add_event(action, key)
	var fight: Node3D = Boss.new()
	root.add_child(fight)
	fight.set_physics_process(false)
	fight.begin(_setup("bouchon", { "hp": 3, "items": { "dynamite": 1, "sandwich": 1, "cafe": 1, "fusee": 1 } }), mute)
	var quiet: Dictionary = fight.read_input()
	for key: String in ["move", "aim", "attack", "dodge", "use"]:
		_check(quiet.has(key), "read_input : il manque « %s »" % key)
	_check(quiet.move == Vector2.ZERO and not quiet.attack and not quiet.dodge and quiet.use == "", "read_input au repos : %s" % str(quiet))
	Input.action_press("droite")
	Input.action_press("creuser")
	var jump := InputEventAction.new()
	jump.action = "sauter"
	jump.pressed = true
	fight._unhandled_input(jump)
	var two := InputEventKey.new()
	two.physical_keycode = KEY_2
	two.pressed = true
	fight._unhandled_input(two)
	var pressed: Dictionary = fight.read_input()
	_check(pressed.move.x > 0.5 and pressed.attack and pressed.dodge, "read_input : droite, pioche et roulade (%s)" % str(pressed))
	_check(pressed.use == ("sandwich" if not InputMap.has_action("objet2") else ""), "read_input : la touche 2 sert le sandwich (%s)" % pressed.use)
	_check(not fight.read_input().dodge, "read_input : la roulade ne part qu'une fois par appui")
	# Le moteur aux commandes : la roulade passe l'ouverture, le mineur part à droite en piochant.
	var start: Vector2 = fight.p_pos
	fight._unhandled_input(jump)
	fight.set_physics_process(true)
	for i in range(6):
		await physics_frame
	_check(fight.intro > 2.0, "un appui dans le premier quart de seconde ne doit pas sauter l'ouverture")
	for i in range(16):
		await physics_frame
	fight._unhandled_input(jump)
	for i in range(40):
		await physics_frame
	fight.set_physics_process(false)
	Input.action_release("droite")
	Input.action_release("creuser")
	_check(fight.intro <= 0.0, "l'ouverture se passe avec la touche de roulade")
	_check(fight.p_pos.x > start.x + 0.5 and fight.swings > 0, "piloté par le moteur : le mineur avance (%.1f) et pioche (%d)" % [fight.p_pos.x - start.x, fight.swings])
	fight.queue_free()


## Les objets un par un, à la main, sans robot.
func _items(mute: Node) -> void:
	var fight: Node3D = Boss.new()
	root.add_child(fight)
	fight.set_physics_process(false)
	fight.set_process(false)
	fight.begin(_setup("reine", { "hp": 3, "items": { "dynamite": 1, "sandwich": 2, "cafe": 1, "fusee": 2 } }), mute)
	var idle := { "move": Vector2.ZERO, "aim": Vector2.ZERO, "attack": false, "dodge": false, "use": "" }
	_check(fight.b_shield, "pendant l'ouverture, le boss est intouchable")
	var before: float = fight.b_hp
	fight.damage_boss(5.0, fight.b_pos)
	_check(fight.b_hp == before, "pendant l'ouverture, le boss ne doit pas perdre de PV")
	while fight.intro > 0.0:
		fight.tick(DT, idle)
	# Sandwich à pleine santé : refusé, pas consommé.
	var eat := idle.duplicate()
	eat.use = "sandwich"
	fight.tick(DT, eat)
	_check(fight.items.sandwich == 2 and fight.used.sandwich == 0, "sandwich à pleine santé : il ne doit pas être mangé")
	fight._hurt(fight.p_pos + Vector2(1, 0), 0.0)
	_check(fight.hp == 2, "un coup retire un casque")
	fight._hurt(fight.p_pos + Vector2(1, 0), 0.0)
	_check(fight.hp == 2, "une seconde d'invulnérabilité après un coup")
	fight.tick(DT, eat)
	_check(fight.hp == 3 and fight.items.sandwich == 1 and fight.used.sandwich == 1, "sandwich : +1 casque, compté une fois")
	# Café : plus vite pendant huit secondes.
	var drink := idle.duplicate()
	drink.use = "cafe"
	fight.tick(DT, drink)
	_check(fight.p_coffee > 7.9 and fight.used.cafe == 1 and fight.items.cafe == 0, "café : huit secondes, compté une fois")
	fight.tick(DT, drink)
	_check(fight.used.cafe == 1, "café : plus rien en poche, plus rien à boire")
	# Dynamite : part vers la visée, saute une seconde plus tard, blesse le boss et le mineur imprudent.
	fight.p_safe = 0.0
	fight.b_pos = fight.p_pos + Vector2(0, -3.5)
	fight.b_state = "rest"
	fight.b_time = 5.0
	before = fight.b_hp
	var hp_before: int = fight.hp
	var toss := idle.duplicate()
	toss.use = "dynamite"
	toss.aim = Vector2(0, -2.0)
	fight.tick(DT, toss)
	_check(fight.bombs.size() == 1 and fight.used.dynamite == 1, "dynamite : lancée et comptée")
	for i in range(50):
		fight.tick(DT, idle)
	fight.p_pos = fight.bombs[0].to + Vector2(0, 2.2)
	for i in range(20):
		fight.tick(DT, idle)
	_check(fight.bombs.is_empty() and fight.b_hp < before - 5.0, "dynamite : gros dégâts au boss (%.1f PV de moins)" % (before - fight.b_hp))
	_check(fight.hp == hp_before - 1, "dynamite : elle blesse aussi le mineur trop près")
	# Fusée de détresse : le boss lâche son attaque et reste sonné ; refusée quand il est intouchable.
	var flare := idle.duplicate()
	flare.use = "fusee"
	fight._announce("morsure")
	_check(fight.b_state == "windup" and not fight.marks.is_empty(), "une attaque annoncée laisse une marque")
	fight.tick(DT, flare)
	_check(fight.b_state == "rest" and fight.b_time > 2.0 and fight.used.fusee == 1, "fusée : le boss est sonné, la fusée est comptée")
	var left := 0
	for mark: Dictionary in fight.marks:
		if mark.manual:
			left += 1
	_check(left == 0, "fusée : l'attaque annoncée est annulée")
	fight.b_shield = true
	fight.tick(DT, flare)
	_check(fight.used.fusee == 1 and fight.items.fusee == 1, "fusée : refusée quand le boss est intouchable")
	fight.b_shield = false
	# Un objet inconnu ne fait rien.
	var odd := idle.duplicate()
	odd.use = "n_importe_quoi"
	fight.tick(DT, odd)
	_check(not fight.used.has("n_importe_quoi"), "objet inconnu : ignoré")
	# La roulade : 0,35 s d'invulnérabilité, 0,8 s de recharge.
	fight.p_safe = 0.0
	var roll := idle.duplicate()
	roll.dodge = true
	roll.move = Vector2(1, 0)
	fight.tick(DT, roll)
	_check(fight.p_roll > 0.3 and not fight._hurt(fight.p_pos, 0.0), "roulade : invulnérable")
	for i in range(30):
		fight.tick(DT, roll)
	_check(fight.p_roll <= 0.0 and fight.p_roll_wait > 0.0, "roulade : 0,8 s avant la suivante")
	var result: Dictionary = fight.result()
	_check(result.used == { "dynamite": 1, "sandwich": 1, "cafe": 1, "fusee": 1 }, "résultat : objets utilisés %s" % str(result.used))
	fight.queue_free()
