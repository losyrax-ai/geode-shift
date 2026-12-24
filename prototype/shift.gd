extends Node3D
## Un poste de mine, de la descente à la remontée.
## tick() contient toutes les règles et peut tourner sans image : le robot testeur s'en sert.

const Data = preload("res://data.gd")
const Model = preload("res://mine_model.gd")
const Pick = preload("res://pick.gd")
const View = preload("res://mine_view.gd")
const Miner = preload("res://miner.gd")
const Geode = preload("res://geode.gd")
const Grignote = preload("res://grignote.gd")
const Fx = preload("res://fx.gd")
const Hud = preload("res://hud.gd")
const Shapes = preload("res://shapes.gd")

signal finished(result: Dictionary)

const TOP := -1.0
const REACH := 1.6
const SWING := 0.31

var model := Model.new()
var pick := Pick.new()
var view: View
var miner: Miner
var fx: Fx
var hud: Hud
var sfx: Node
var geodes: Array[Node3D] = []
var carried: Array[Node3D] = []
var critters: Array[Node3D] = []
var wild: Array[Dictionary] = []
var nuggets: Array[Dictionary] = []

var night := 1
var quota := 100
var twist := "rien"
var gear: Dictionary = { }
var duration := 300.0
var time_left := 300.0
var elapsed := 0.0
var cage := TOP
var cage_speed := 0.0
var cage_call := NAN
var hp := 3
var max_hp := 3
var oil := 1.0
var helmet_gone := 0.0
var noise := 0.0
var quake := 0.0
var gold := 0
var over := false
var leaving := false
var bot: Callable
var blink := 0.0
var tip_cell := Vector2i(-1, -1)
var tip_time := 0.0
var target := Vector2i(-1, -1)
var stats := { "blocks": 0, "chain": 0, "patted": 0, "thieves": 0, "quakes": 0, "hurt": 0 }

var _cooldown := 0.0
var _leave_speed := 0.0
var _mouse_time := -9.0
var _warned := 0
var _tap := false
var _queued: Dictionary = { }
var _critter_wait := 0.0
var _unload := 0.0
var _jarder_wait := 0.0

var camera: Camera3D
var lamp_front: OmniLight3D
var lamp_deep: OmniLight3D
var cage_node: Node3D
var cage_light: OmniLight3D
var portrait: OmniLight3D
var cause := ""
var target_box: MeshInstance3D
var tip_label: Label3D
var pet: Node3D
var environment: Environment


func begin(setup: Dictionary, sound: Node) -> void:
	sfx = sound
	night = setup.night
	quota = setup.quota
	twist = setup.twist
	gear = setup.gear
	duration = setup.minutes * 60.0
	time_left = duration
	max_hp = 3 + gear.get("casque", 0)
	hp = max_hp
	model.generate(setup.seed, night, twist)
	pick.model = model
	pick.stones.assign(setup.stones)
	pick.power = 1.0 + gear.get("pioche", 0)
	pick.rng.seed = setup.seed + 1
	_build()
	_connect()


func capacity() -> int:
	return 3 + gear.get("sac", 0)


func load_ratio() -> float:
	var total := 0.0
	for geode in carried:
		total += geode.weight()
	return total / (9.0 + 2.5 * gear.get("sac", 0))


# --- Règles -----------------------------------------------------------------

func tick(dt: float, inp: Dictionary) -> void:
	if over:
		return
	elapsed += dt
	blink = maxf(0.0, blink - dt)
	_cooldown -= dt
	_tick_clock(dt)
	_tick_cage(dt, inp)
	miner.aim = inp.aim
	pick.player = miner.cell()
	pick.tick(dt)
	model.tick(dt)
	miner.tick(dt, inp.move, inp.jump, model, load_ratio(), cage)
	miner.unstick(model)
	_unload -= dt
	if in_cage() and not carried.is_empty() and _unload <= 0.0:
		_unload = 0.2
		store(carried.back())
	_tick_pick(inp)
	if inp.grab:
		_grab()
	if inp.pat:
		_pat()
	_tick_rocks()
	_stack_pack()
	for geode in geodes.duplicate():
		if is_instance_valid(geode):
			geode.tick(dt, self)
	_tick_wild(dt)
	for critter in critters.duplicate():
		critter.tick(dt, self)
		if critter.dead:
			_remove_critter(critter)
	_tick_nuggets(dt)
	_tick_mood(dt)
	if hp <= 0:
		_finish("ko")


func _tick_clock(dt: float) -> void:
	var drain: float = (2.0 if twist == "panne" else 1.0) / (150.0 + 60.0 * gear.get("lampe", 0))
	oil = minf(1.0, oil + dt * 0.5) if in_cage() or miner.pos.y < 0.0 else maxf(0.0, oil - dt * drain)
	helmet_gone = maxf(0.0, helmet_gone - dt)
	tip_time = maxf(0.0, tip_time - dt)
	_jarder_wait -= dt
	if leaving:
		return
	time_left = maxf(0.0, time_left - dt)
	var warnings := [60.0, 30.0, 10.0]
	if _warned < warnings.size() and time_left <= warnings[_warned]:
		sfx.play("siren", 0.55)
		hud.toast(["Dernière minute", "30 secondes", "10 secondes, COURS"][_warned], Data.HOT)
		if _warned == 0:
			sfx.loop("course", 0.42)
			jarder_says("rush")
		_warned += 1
	if time_left <= 0.0:
		leaving = true
		cage_call = NAN
		sfx.play("siren", 0.8, 1.2)
		hud.toast("L'ascenseur s'en va !", Data.HOT)


func in_cage() -> bool:
	return absf(miner.pos.x - Model.SHAFT) < 1.3 and miner.pos.y < cage + 0.6 and miner.pos.y > cage - 1.4


func _tick_cage(dt: float, inp: Dictionary) -> void:
	var before := cage
	if leaving:
		_leave_speed = minf(9.0, _leave_speed + dt * 1.3)
		cage_speed = -_leave_speed
	elif miner.riding and absf(inp.move.y) > 0.3:
		cage_call = NAN
		cage_speed = move_toward(cage_speed, signf(inp.move.y) * 9.0, dt * 30.0)
	elif not is_nan(cage_call):
		cage_speed = clampf((cage_call - cage) * 6.0, -13.0, 13.0)
		if absf(cage_call - cage) < 0.02:
			cage = cage_call
			cage_call = NAN
			cage_speed = 0.0
			sfx.play("ding", 0.35 * _near(Vector2(Model.SHAFT, cage)))
	else:
		cage_speed = clampf((roundf(cage + cage_speed * 0.04) - cage) * 7.0, -5.0, 5.0)
	if inp.whistle and not leaving:
		sfx.play("whistle", 0.45)
		cage_call = clampf(roundf(miner.pos.y), TOP, model.lift_row)
		if miner.pos.y > model.lift_row + 1.0:
			hud.toast("L'ascenseur s'arrête à %d m. Remonte !" % model.lift_row, Data.HOT)
	var riding := miner.riding
	cage = clampf(cage + cage_speed * dt, TOP, model.lift_row)
	if riding and cage != before:
		miner.pos.y = cage + 0.5 - Miner.HALF.y
	for geode in geodes:
		if geode.state == Geode.CAGED:
			geode.pos.y += cage - before
	if leaving and cage <= TOP + 0.001:
		_finish("remonte" if in_cage() or miner.pos.y < 0.2 else "oublie")


func _tick_pick(inp: Dictionary) -> void:
	target = find_target(inp.aim)
	if not (inp.mine or inp.tap) or miner.stun > 0.0:
		return
	if _cooldown > (0.13 if inp.tap else 0.0):
		return
	_cooldown = SWING
	miner.swing_time = 0.2
	for critter in critters:
		var to: Vector2 = critter.pos - miner.pos
		if to.length() < 1.65 and (to.length() < 0.7 or to.normalized().dot(inp.aim.normalized()) > 0.45):
			fx.burst(critter.pos, Color("b05fd0"), 8)
			sfx.play("squeak", 0.6)
			critter.hit(pick.damage_now())
			return
	if target.x < 0:
		sfx.play("jump", 0.12, 0.6)
		return
	var direction := Vector2i(signi(roundi(inp.aim.x * 10)), 0) if absf(inp.aim.x) > absf(inp.aim.y) else Vector2i(0, signi(roundi(inp.aim.y * 10)))
	if direction == Vector2i.ZERO:
		direction = Vector2i.RIGHT
	pick.gold_seen = gold
	var result := pick.swing(target, direction)
	fx.shake(0.1)
	if result.beat:
		sfx.play("beat", 0.5, 1.0 + 0.2 * result.chain)
		fx.label(target, "×%s" % str(1.0 + result.chain), Color("ff8fc4"))
	stats.chain = maxi(stats.chain, pick.biggest_chain)


func find_target(aim: Vector2) -> Vector2i:
	if aim.length() < 0.1:
		return Vector2i(-1, -1)
	var direction := aim.normalized()
	var step := 0.35
	while step <= REACH:
		var point: Vector2 = miner.pos + direction * step
		var cell := Vector2i(floori(point.x + 0.5), floori(point.y + 0.5))
		if model.solid(cell):
			return cell if model.kind_at(cell) != Model.WALL else Vector2i(-1, -1)
		step += 0.06
	return Vector2i(-1, -1)


func nearest_geode(state: int, reach: float) -> Node3D:
	var best: Node3D = null
	for geode in geodes:
		if geode.state == state:
			var distance: float = geode.pos.distance_to(miner.pos)
			if distance < reach:
				reach = distance
				best = geode
	return best


func _grab() -> void:
	if in_cage() and cage <= TOP + 0.05 and elapsed > 15.0 and not leaving:
		_finish("remonte")
		return
	var geode := nearest_geode(Geode.LOOSE, 1.25)
	if geode == null:
		geode = nearest_geode(Geode.EMBEDDED, 1.75)
		if geode and model.open_sides(geode.home) < 2:
			hud.toast("Dégage encore un côté", Data.INK)
			sfx.play("ui", 0.3, 0.6)
			return
	if geode:
		if carried.size() >= capacity():
			hud.toast("Sac plein : %d géodes" % capacity(), Data.HOT)
			sfx.play("ui", 0.3, 0.6)
			return
		if geode.state == Geode.EMBEDDED:
			model.clear_cell(geode.home)
			fx.burst(geode.pos, geode.info().color, 14)
			sfx.play("reveal", 0.35, 1.3)
			hud.introduce(geode)
		geode.state = Geode.CARRIED
		geode._talk = randf_range(2.0, 4.0)
		carried.append(geode)
		sfx.play("clonk", 0.4, 1.3)
	elif not carried.is_empty():
		drop(carried.back(), Vector2(miner.facing * 3.5, -3.0))


func drop(geode: Node3D, push: Vector2) -> void:
	carried.erase(geode)
	geode.state = Geode.LOOSE
	geode.pos = miner.pos + Vector2(0, -0.15)
	geode.vel = push
	sfx.play("jump", 0.3, 0.7)
	say(geode, geode._pick(geode.info().drop))


func _pat() -> void:
	if carried.is_empty():
		hud.toast("Personne à consoler", Data.SOFT)
		return
	# La plus agitée passe en premier : inutile de réordonner son sac dans la panique.
	var best: Node3D = carried.back()
	var urgency := -1.0
	for geode in carried:
		var need := 0.0
		match geode.id:
			"oeuf": need = geode.heat / 25.0
			"pleureuse", "diva": need = 1.6 if geode.soothed <= 0.0 else 0.0
			"perle": need = geode.belly * 0.75 + (3.0 if helmet_gone > 0.0 else 0.0)
			"jarder": need = 0.5
		if need > urgency:
			urgency = need
			best = geode
	stats.patted += 1
	best.pat(self)


func store(geode: Node3D) -> void:
	carried.erase(geode)
	geode.state = Geode.CAGED
	var slot := 0
	for other in geodes:
		if other != geode and other.state == Geode.CAGED:
			slot += 1
	geode.pos = Vector2(Model.SHAFT - 1.05 + (slot % 6) * 0.42, cage + 0.28 - floorf(slot / 6.0) * 0.42)
	sfx.play("clonk", 0.7)
	sfx.play("ding", 0.35, 1.0 + slot * 0.05)
	if geode.id == "couple" and geode.together():
		geode.bonus = 3.0
		geode.partner.bonus = 3.0
		say(geode, "Enfin réunis ! Triple tarif !")
		sfx.play("jackpot", 0.6)
	elif randf() < 0.6:
		say(geode, geode._pick(geode.info().cage))
	fx.label(geode.pos + Vector2(0, -0.6), "%d G" % geode.value(), Data.MINT, true)


func _stack_pack() -> void:
	var height := 0.74
	for i in range(carried.size()):
		var sway := sin(elapsed * 3.0 + i) * 0.03 * i - miner.vel.x * 0.018 * (i + 1)
		carried[i].pos = miner.pos + Vector2(sway - miner.facing * 0.06, -height)
		height += 0.64


func _tick_rocks() -> void:
	for rock in model.falling.duplicate():
		if absf(rock.x - miner.pos.x) < 0.74 and absf(rock.y - miner.pos.y) < 0.8 and not in_cage():
			model.falling.erase(rock)
			fx.burst(Vector2(rock.x, rock.y), Data.stratum(maxi(0, roundi(rock.y))).color, 16)
			sfx.any("break", 3, 0.7)
			hurt(1, Vector2(0, 2), "roche")


func hurt(amount: int, push: Vector2, why: String) -> void:
	miner.vel += push
	if blink > 0.0 or over:
		return
	hp -= amount
	cause = why
	stats.hurt += amount
	stats.causes = stats.get("causes", "") + " %s@%d" % [why, elapsed]
	blink = 1.3
	miner.stun = 0.22
	miner.flinch()
	sfx.play("hurt", 0.7)
	fx.shake(0.45)
	hud.pulse_hearts()
	jarder_says("hurt")
	if not carried.is_empty() and randf() < 0.5:
		drop(carried.back(), Vector2(randf_range(-3.0, 3.0), -4.0))


func _tick_nuggets(dt: float) -> void:
	for nugget in nuggets.duplicate():
		nugget.age += dt
		var to: Vector2 = miner.pos - nugget.pos
		if nugget.age > 0.35 and (to.length() < 2.8 or nugget.pull):
			nugget.vel = nugget.vel.lerp(to.normalized() * 13.0, minf(1.0, dt * 9.0))
			nugget.pos += nugget.vel * dt
			if to.length() < 0.55:
				nuggets.erase(nugget)
				gold += nugget.value
				sfx.play("nugget", 0.32, 1.0 + randf() * 0.35, 0.0, 0.05)
				hud.gain()
			continue
		nugget.vel.y = minf(nugget.vel.y + 22.0 * dt, 14.0)
		var next: Vector2 = nugget.pos + nugget.vel * dt
		if model.solid(Vector2i(floori(next.x + 0.5), floori(next.y + 0.62))):
			nugget.vel = Vector2(nugget.vel.x * 0.5, -nugget.vel.y * 0.35 if nugget.vel.y > 2.0 else 0.0)
		else:
			nugget.pos = next
		if nugget.age > 45.0:
			nuggets.erase(nugget)


func _spill(at: Vector2, amount: int, value: int) -> void:
	for i in range(amount):
		if nuggets.size() < Fx.NUGGETS:
			nuggets.append({ "pos": at, "vel": Vector2(randf_range(-3.0, 3.0), randf_range(-5.0, -1.5)), "value": value, "age": 0.0, "pull": false })


func _tick_mood(dt: float) -> void:
	noise = maxf(0.0, noise - dt * 0.5)
	quake = maxf(0.0, quake - dt)
	if quake > 0.0:
		fx.shake(dt * 2.4)
	if noise >= 100.0:
		noise = 22.0
		quake = 3.0
		stats.quakes += 1
		sfx.play("quake", 0.9)
		hud.toast("La mine se réveille !", Data.HOT)
		jarder_says("quake")
		loosen_around(miner.cell(), 8, 10)
		_critter_wait = 1.6
	if _critter_wait > 0.0:
		_critter_wait -= dt
		if _critter_wait <= 0.0:
			for i in range(1 + floori(night / 2.0)):
				spawn_critter()


func add_noise(amount: float) -> void:
	noise += amount * (1.6 if twist == "sourdine" else 1.0)


func loosen_around(center: Vector2i, reach: int, amount: int) -> void:
	var options: Array[Vector2i] = []
	for y in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			var cell := center + Vector2i(x, y)
			if absi(cell.x - Model.SHAFT) > 1 and model.breakable(cell) and not model.solid(cell + Vector2i.DOWN):
				options.append(cell)
	options.shuffle()
	for cell in options.slice(0, amount):
		model.loosen(cell)


func spawn_critter() -> void:
	var critter := Grignote.new()
	var side := -1.0 if randf() < 0.5 else 1.0
	add_child(critter)
	critter.setup(miner.pos + Vector2(side * 9.0, randf_range(-3.0, 3.0)), 1.5 + night * 0.9)
	critters.append(critter)
	jarder_says("thief")


func _remove_critter(critter: Node3D) -> void:
	critters.erase(critter)
	if critter.loot and is_instance_valid(critter.loot):
		critter.loot.state = Geode.LOOSE
		critter.loot.vel = Vector2(0, -3)
	if critter.hp <= 0.0:
		stats.thieves += 1
		fx.burst(critter.pos, Color("b05fd0"), 26, 6.0)
		sfx.play("munch", 0.6, 0.7)
		_spill(critter.pos, 4, 2 + night)
	critter.queue_free()


func bump_pack(critter: Node3D) -> void:
	if carried.is_empty():
		return
	sfx.play("squeak", 0.7, 0.7)
	fx.shake(0.25)
	drop(carried.back(), (critter.pos - miner.pos).normalized() * -2.0 + Vector2(0, -4.0))


func stolen(critter: Node3D) -> void:
	sfx.play("squeak", 0.8, 1.3)
	hud.toast("Une Grignote vole %s !" % Data.CALLED[critter.loot.id], Data.HOT)


func eaten(critter: Node3D) -> void:
	sfx.play("munch", 0.8 * _near(critter.pos))
	sfx.play("burp", 0.4 * _near(critter.pos), 1.6)
	hud.toast("Croc. Adieu, %s." % Data.CALLED[critter.loot.id], Data.HOT)
	var meal: Node3D = critter.loot
	critter.loot = null
	critter.dead = true
	geodes.erase(meal)
	meal.queue_free()


# --- Réactions des géodes ----------------------------------------------------

func say(geode: Node3D, text: String) -> void:
	if text != "":
		geode.speak(text)
		hud.bubble(geode, text, geode.info().light)


func muffled(geode: Node3D, level: float) -> void:
	var murmur: String = { "diva": "la la…", "pleureuse": "snif…", "couple": "ohé ?", "oeuf": "toc.", "perle": "slurp…", "jarder": "hum hum." }.get(geode.id, "")
	if murmur != "":
		hud.bubble(geode, murmur, Color(geode.info().light, 0.6))
		sfx.play({ "pleureuse": "sob", "oeuf": "knock", "diva": "diva" }.get(geode.id, "vox_o"), 0.28 * level, 0.8 if geode.id != "diva" else 1.0)


func jarder_says(topic: String) -> void:
	if _jarder_wait > 0.0:
		return
	for geode in carried:
		if geode.id == "jarder":
			_jarder_wait = 6.0
			say(geode, geode._pick(Data.JARDER_TIPS[topic]))
			return


func arrow(offset: Vector2) -> String:
	return ["→", "↘", "↓", "↙", "←", "↖", "↑", "↗"][posmod(roundi(offset.angle() / (PI / 4.0)), 8)]


func sing(geode: Node3D, pitch: float, level: float) -> void:
	sfx.play("diva", 0.3 + 0.4 * level, pitch, 0.0)
	add_noise(1.3 + 2.1 * level)
	fx.label(geode.pos + Vector2(randf_range(-0.4, 0.4), -0.5), ["♪", "♫"][randi_range(0, 1)], geode.info().light)


func weep(geode: Node3D) -> void:
	var cell: Vector2i = geode._cell(geode.pos)
	model.pour(cell if not model.solid(cell) else miner.cell(), 0.85)
	fx.burst(geode.pos, Color("8fdcff"), 6, 2.5, 0.09)
	sfx.play("sob", 0.32)


func warmth(at: Vector2) -> float:
	var cell := Vector2i(floori(at.x + 0.5), floori(at.y + 0.5))
	var heat := -18.0 if model.water_at(cell) > 0.3 else 0.0
	for y in range(-2, 3):
		for x in range(-2, 3):
			var near := cell + Vector2i(x, y)
			if model.kind_at(near) == Model.EMBER:
				heat += 2.6
			elif model.inside(near) and model.burn.has(model.index(near)):
				heat += 1.2
	return minf(heat, 13.0)


func hatch(geode: Node3D) -> void:
	carried.erase(geode)
	geode.pos = miner.pos + Vector2(0, -0.7)
	geode.become("dragon")
	geode.state = Geode.STOLEN
	wild.append({ "geode": geode, "time": 10.0, "way": Vector2(miner.facing, -0.3), "bite": 0.0, "age": 0.0 })
	sfx.play("dragon", 0.9)
	sfx.play("crack", 0.7)
	fx.flash(geode.pos, Color("ff8a4a"), 9.0, 8.0)
	fx.burst(geode.pos, Color("e8694a"), 26, 6.0)
	hud.toast("L'œuf a éclos ! ÉCARTE-TOI !", Data.HOT)


func _tick_wild(dt: float) -> void:
	for beast in wild.duplicate():
		var geode: Node3D = beast.geode
		beast.time -= dt
		beast.age += dt
		beast.bite -= dt
		if randf() < dt * 1.7:
			beast.way = Vector2.from_angle(randf() * TAU)
		geode.pos += beast.way.normalized() * 4.6 * dt
		if geode.pos.x < 3.0 or geode.pos.x > Model.W - 4.0:
			beast.way.x *= -1.0
		if geode.pos.y < 2.0:
			beast.way.y = absf(beast.way.y) + 0.2
		geode.pos = geode.pos.clamp(Vector2(2.5, 1.5), Vector2(Model.W - 3.5, Model.H - 3.5))
		if beast.bite <= 0.0:
			beast.bite = 0.16
			var center: Vector2i = geode._cell(geode.pos)
			for y in range(-1, 2):
				for x in range(-1, 2):
					var cell := center + Vector2i(x, y)
					if model.breakable(cell):
						model.damage(cell, 5.0 + night * 2.0, "dragon")
						if randf() < 0.3:
							model.ignite(cell, 2.5)
			fx.flash(geode.pos, Color("ff9a4a"), 3.0, 5.0)
		if beast.age > 1.4 and geode.pos.distance_to(miner.pos) < 0.95:
			hurt(1, (miner.pos - geode.pos).normalized() * 7.0, "dragon")
		if randf() < dt * 1.2:
			sfx.play("dragon", 0.45 * _near(geode.pos))
		if beast.time <= 0.0:
			wild.erase(beast)
			geode.state = Geode.LOOSE
			geode.vel = Vector2.ZERO
			say(geode, "zzz")
			hud.toast("Il s'est endormi. Il vaut une fortune.", Data.MINT)


func inhale(geode: Node3D) -> void:
	sfx.play("inhale", 0.5)
	for nugget in nuggets:
		if nugget.pos.distance_to(miner.pos) < 10.0:
			nugget.pull = true
	fx.burst(geode.pos, geode.info().light, 10, 2.0, 0.08)
	if geode.belly >= 2 and helmet_gone <= 0.0:
		helmet_gone = 9.0
		say(geode, "Slurp. C'était à toi, ce casque ?")
	for critter in critters:
		if critter.loot == null and critter.pos.distance_to(miner.pos) < 5.0:
			critter.hit(99.0)
			say(geode, "Croustillant.")


func burp(geode: Node3D, belly: int) -> void:
	helmet_gone = 0.0
	sfx.play("burp", 0.9, 1.15 - belly * 0.07)
	gold += belly * 2
	model.explode(miner.cell(), 0.8 + belly * 0.38, 1.0 + belly * (0.6 + pick.power * 0.5), "rot")
	add_noise(belly * 1.5)


func jarder_tip(geode: Node3D) -> void:
	var honest := randf() < 0.67
	var best := Vector2i(-1, -1)
	var closest := 26.0
	if honest:
		for other in geodes:
			if other.state == Geode.EMBEDDED and other.pos.distance_to(miner.pos) < closest:
				closest = other.pos.distance_to(miner.pos)
				best = other.home
	if best.x < 0:
		for attempt in range(60):
			var cell := miner.cell() + Vector2i(randi_range(-9, 9), randi_range(-4, 7))
			if model.breakable(cell) and Vector2(cell).distance_to(miner.pos) > 3.0:
				best = cell
				if model.kind_at(cell) in [Model.GAS, Model.LOOSE]:
					break
	if best.x < 0:
		return
	tip_cell = best
	tip_time = 9.0
	say(geode, "Creuse là %s  Fais-moi confiance." % arrow(Vector2(best) - miner.pos))


# --- Réactions de la mine -----------------------------------------------------

func _connect() -> void:
	model.block_hit.connect(_on_hit)
	model.block_broken.connect(_on_broken)
	model.geode_hit.connect(_on_geode_hit)
	model.blast.connect(_on_blast)
	model.gas_released.connect(func(cell: Vector2i):
		sfx.play("hiss", 0.6 * _near(cell))
		fx.label(cell, "pschhh…", Color("b8e84a"), true)
		fx.burst(cell, Color("a5d83a"), 22, 2.0, 0.2)
		jarder_says("gas"))
	model.rock_landed.connect(func(cell: Vector2i):
		sfx.play("crumble", 0.5 * _near(cell), 1.2)
		fx.burst(Vector2(cell) + Vector2(0, 0.4), Data.stratum(cell.y).color, 8, 3.0)
		if absi(cell.x - Model.SHAFT) <= 1 and cell.y <= model.lift_row:
			model.clear_cell(cell)
		for geode in geodes:
			if geode.state == Geode.LOOSE and geode._cell(geode.pos) == cell:
				model.clear_cell(cell)
				geode.hurt(0.2))
	pick.shard.connect(func(from: Vector2i, to: Vector2i):
		fx.streak(from, to, Color("7ce8e0"))
		sfx.play("shard", 0.3, 1.0, 0.2))
	pick.echo.connect(func(cell: Vector2i, stone: String):
		fx.streak(miner.pos, cell, Data.STONES[stone].color)
		if stone == "trilobite":
			pet.set_meta("goal", Vector2(cell))
		else:
			sfx.play("echo", 0.3))
	pick.gold_bonus.connect(func(cell: Vector2i, amount: int, jackpot: bool):
		gold += amount
		if jackpot:
			sfx.play("jackpot", 0.6)
			fx.label(cell, "JACKPOT +%d" % amount, Data.GOLD, true)
			fx.burst(cell, Data.GOLD, 30, 6.0))
	pick.cave_in.connect(func(cell: Vector2i):
		hud.toast("Jarder s'est trompé.", Data.HOT)
		sfx.play("crumble", 0.8)
		loosen_around(cell, 4, 7))
	pick.marked.connect(func(cell: Vector2i): fx.label(cell, "là !", Color("b6ea7c")))
	miner.landed.connect(func(speed: float):
		sfx.play("land", clampf(speed / 18.0, 0.15, 0.8))
		if speed > Miner.HURT_SPEED:
			hurt(1, Vector2.ZERO, "chute")
			fx.label(miner.pos, "Aïe.", Data.HOT))
	miner.jumped.connect(func(): sfx.play("jump", 0.25))
	miner.stepped.connect(func(): sfx.any("step", 2, 0.22))


func _near(at: Vector2) -> float:
	return clampf(1.15 - miner.pos.distance_to(at) / 15.0, 0.0, 1.0)


func _on_hit(cell: Vector2i, source: String) -> void:
	if source == "pioche" or source == "miroir" or source == "echo":
		sfx.any("pick", 3, 0.42, lerpf(1.12, 0.8, cell.y / 80.0))
		fx.burst(cell, Data.stratum(cell.y).color, 4, 3.0, 0.1)
	elif source == "feu":
		sfx.play("fire", 0.16 * _near(cell), 1.0, 0.2, 0.2)


func _on_broken(cell: Vector2i, kind: int, source: String) -> void:
	stats.blocks += 1
	var level := _near(cell)
	if level > 0.0:
		sfx.any("break", 3, 0.5 * level)
		fx.burst(cell, Data.stratum(cell.y).color, 9 if source != "dragon" else 5)
	if source == "pioche":
		fx.shake(0.08)
		add_noise(1.3)
		for geode in carried:
			if geode.id == "oeuf" and geode.soothed <= 0.0:
				geode.heat += 2.6
	var worth: int = Data.stratum(cell.y).gold
	if kind == Model.ORE:
		_spill(cell, 2 + randi_range(0, 1), worth)
	elif kind == Model.EMBER:
		_spill(cell, 1, worth)
		fx.flash(cell, Color("ff6a2a"), 3.0, 4.0)
	elif randf() < 0.06:
		_spill(cell, 1, maxi(1, worth - 2))


func _on_geode_hit(cell: Vector2i, source: String) -> void:
	for geode in geodes:
		if geode.state == Geode.EMBEDDED and geode.home == cell:
			geode.hurt(0.16 if source == "pioche" else 0.1)
			sfx.play("crack", 0.45, 1.3)
			fx.burst(cell, geode.info().light, 8)
			fx.label(cell, "%d %%" % roundi(geode.health * 100.0), Data.HOT)
			if source == "pioche":
				say(geode, geode._pick(geode.info().hurt))


func _on_blast(cell: Vector2i, radius: float, kind: String) -> void:
	var color: Color = { "grisou": Color("d8f05a"), "vapeur": Color("d8f4ff"), "rot": Color("c79aff") }.get(kind, Color.WHITE)
	var level := maxf(0.15, _near(cell))
	fx.flash(cell, color, 5.0 + radius * 2.0, radius * 3.2)
	fx.burst(cell, color, roundi(10 + radius * 9), 5.0 + radius, 0.2)
	fx.shake(0.16 * radius * level)
	if kind != "rot":
		sfx.play("boom" if kind == "grisou" else "steam", (0.85 if kind == "grisou" else 0.45) * level, 1.0, 0.1, 0.07)
		add_noise(9.0 if kind == "grisou" else 1.2)
	var offset: Vector2 = miner.pos - Vector2(cell)
	if kind == "rot" or offset.length() > radius + 0.45:
		return
	var push := (offset.normalized() if offset.length() > 0.05 else Vector2.UP) * (8.0 if kind == "grisou" else 4.0)
	if kind == "grisou" or randf() < 0.06:
		hurt(1, push, kind)
	else:
		miner.vel += push * 0.5


func _finish(reason: String) -> void:
	if over:
		return
	over = true
	sfx.stop_loops()
	var haul: Array[Dictionary] = []
	for geode in geodes:
		if geode.state == Geode.CAGED:
			haul.append({ "id": geode.id, "value": geode.value(), "health": geode.health, "row": geode.home.y })
	stats.lost = carried.size()
	stats.cause = cause
	finished.emit({ "reason": reason, "gold": gold, "geodes": haul, "stats": stats, "elapsed": elapsed })


# --- Image, son, commandes -----------------------------------------------------

func _build() -> void:
	view = View.new()
	add_child(view)
	view.setup(model)
	fx = Fx.new()
	add_child(fx)
	miner = Miner.new()
	miner.agility = 1.0 + 0.11 * gear.get("bottes", 0)
	add_child(miner)
	hud = Hud.new()
	add_child(hud)
	hud.setup(self)
	var pairs := { }
	for spot in model.geode_spots:
		var geode := Geode.new()
		geode.first_of_pair = not pairs.has(spot.pair)
		geode.setup(spot.id, spot.cell, spot.pair)
		add_child(geode)
		geodes.append(geode)
		if spot.pair != "":
			if pairs.has(spot.pair):
				geode.partner = pairs[spot.pair]
				pairs[spot.pair].partner = geode
			pairs[spot.pair] = geode
	camera = Camera3D.new()
	camera.fov = 36.0
	camera.position = Vector3(Model.SHAFT, 2.0, 15.0)
	add_child(camera)
	camera.make_current()
	lamp_front = _light(Color("ffdcae"), 7.0)
	lamp_deep = _light(Color("ffc98a"), 9.0)
	lamp_deep.shadow_enabled = true
	lamp_deep.shadow_caster_mask = 1
	portrait = _light(Color("ffe9cc"), 5.0)
	portrait.light_cull_mask = 2
	var fill := DirectionalLight3D.new()
	fill.light_cull_mask = 2
	fill.light_energy = 0.55
	fill.light_color = Color("e6e0ff")
	fill.rotation_degrees = Vector3(-32, 28, 0)
	add_child(fill)
	_build_cage()
	_build_surface()
	var frame := Shapes.material(Color(1, 1, 1, 0.22), 0.5, 0.7)
	frame.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	frame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	target_box = Shapes.box(self, Vector3(1.03, 1.03, 0.04), Vector3.ZERO, frame)
	tip_label = Label3D.new()
	tip_label.text = "▼ ICI ▼"
	tip_label.font_size = 72
	tip_label.outline_size = 20
	tip_label.pixel_size = 0.006
	tip_label.modulate = Color("b6ea7c")
	tip_label.no_depth_test = true
	add_child(tip_label)
	pet = Node3D.new()
	add_child(pet)
	var shell := Shapes.material(Color("d1d9ff"), 0.4, 0.5)
	for i in range(4):
		Shapes.ball(pet, 0.17 - i * 0.025, Vector3(-i * 0.12, 0, 0.4), shell, 0.2)
	Shapes.on_stage(pet)
	pet.visible = pick.count("trilobite") > 0
	environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("120c1c")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("8f86c8")
	environment.ambient_light_energy = 0.2
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.15
	environment.glow_enabled = true
	environment.glow_intensity = 0.75
	environment.glow_bloom = 0.08
	environment.ssao_enabled = true
	environment.ssao_radius = 0.6
	environment.ssao_intensity = 1.6
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	sfx.loop("ambiance", 0.5)


func _light(color: Color, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = color
	light.omni_range = reach
	light.omni_attenuation = 1.0
	light.light_cull_mask = 1
	add_child(light)
	return light


func _build_cage() -> void:
	cage_node = Node3D.new()
	add_child(cage_node)
	var iron := Shapes.material(Data.HOT, 0.45, 0.06)
	var wood := Shapes.material(Color("8a5a3c"))
	Shapes.box(cage_node, Vector3(2.7, 0.12, 0.95), Vector3(0, -0.56, 0), wood)
	Shapes.box(cage_node, Vector3(2.7, 0.1, 0.95), Vector3(0, 1.5, 0), iron)
	for x: float in [-1.32, 1.32]:
		for z: float in [-0.42, 0.42]:
			Shapes.box(cage_node, Vector3(0.08, 2.05, 0.08), Vector3(x, 0.47, z), iron)
	Shapes.box(cage_node, Vector3(0.05, 100, 0.05), Vector3(0, 51.5, -0.1), Shapes.material(Color("b9a99c")))
	Shapes.ball(cage_node, 0.1, Vector3(0, 1.36, 0.2), Shapes.material(Color("fff0c0"), 0.3, 2.0))
	cage_light = OmniLight3D.new()
	cage_light.light_color = Color("ffe0a0")
	cage_light.omni_range = 6.0
	cage_light.light_energy = 1.1
	cage_light.light_cull_mask = 1
	cage_light.position = Vector3(0, 1.0, 1.0)
	cage_node.add_child(cage_light)


func _build_surface() -> void:
	var sky := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.orientation = PlaneMesh.FACE_Z
	plane.size = Vector2(130, 44)
	sky.mesh = plane
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/sky.gdshader")
	sky.material_override = paint
	sky.position = Vector3(Model.SHAFT, 17.4, -9)
	add_child(sky)
	var steel := Shapes.material(Color("4a2c42"), 0.6)
	for side: float in [-1.0, 1.0]:
		var leg := Shapes.box(self, Vector3(0.24, 6.6, 0.24), Vector3(Model.SHAFT + side * 2.0, 3.6, -0.75), steel)
		leg.rotation.z = side * 0.27
	Shapes.box(self, Vector3(3.6, 0.2, 0.25), Vector3(Model.SHAFT, 2.6, -0.75), steel)
	var wheel := TorusMesh.new()
	wheel.inner_radius = 0.62
	wheel.outer_radius = 0.8
	var turning := Shapes.piece(self, wheel, Vector3(Model.SHAFT, 6.8, -0.75), Shapes.material(Data.HOT, 0.4, 0.1))
	turning.rotation.x = PI / 2.0
	Shapes.box(self, Vector3(4.4, 1.1, 0.1), Vector3(Model.SHAFT - 6.5, 2.2, -0.9), Shapes.material(Color("6b4630")))
	for x: float in [-1.8, 1.8]:
		Shapes.box(self, Vector3(0.14, 2.4, 0.14), Vector3(Model.SHAFT - 6.5 + x, 1.1, -1.0), Shapes.material(Color("553524")))
	var sign_text := Label3D.new()
	sign_text.text = "GRAVATS & FILS\nOn creuse, vous aussi."
	sign_text.font_size = 60
	sign_text.pixel_size = 0.0062
	sign_text.outline_size = 0
	sign_text.modulate = Color("ffe3bd")
	sign_text.position = Vector3(Model.SHAFT - 6.5, 2.2, -0.83)
	add_child(sign_text)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color("9aa7ff")
	moon.light_energy = 0.12
	moon.light_cull_mask = 1
	moon.rotation_degrees = Vector3(-35, 25, 0)
	add_child(moon)


func read_input() -> Dictionary:
	var move := Input.get_vector("gauche", "droite", "haut", "bas")
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	var aim := Vector2(miner.facing, 0)
	if stick.length() > 0.35:
		aim = stick
	elif elapsed - _mouse_time < 3.0 or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		aim = mouse_world() - miner.pos
	elif move.length() > 0.3:
		aim = move
	var result := {
		"move": move, "aim": aim, "mine": Input.is_action_pressed("creuser"), "tap": _tap,
		"jump": _queued.has("sauter"), "grab": _queued.has("prendre"), "pat": _queued.has("tapoter"), "whistle": _queued.has("siffler"),
	}
	_tap = false
	_queued.clear()
	return result


func mouse_world() -> Vector2:
	var point := get_viewport().get_mouse_position()
	var origin := camera.project_ray_origin(point)
	var ray := camera.project_ray_normal(point)
	var hit := origin + ray * ((0.4 - origin.z) / ray.z)
	return Vector2(hit.x, -hit.y)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse_time = elapsed
	if event.is_action_pressed("creuser"):
		_tap = true
	for action: String in ["sauter", "prendre", "tapoter", "siffler"]:
		if event.is_action_pressed(action):
			_queued[action] = true


func _physics_process(delta: float) -> void:
	if not over and model != null and miner != null:
		tick(delta, bot.call(self, delta) if bot.is_valid() else read_input())


func _process(delta: float) -> void:
	if miner == null:
		return
	view.update(delta, pick.mark)
	fx.update(delta, model, nuggets)
	miner.animate(delta, blink > 0.0)
	miner.helmet.visible = helmet_gone <= 0.0
	for geode in geodes:
		geode.animate(delta, self)
		var small := 0.72 if geode.state == Geode.CAGED else 1.0
		geode.scale = geode.scale.lerp(Vector3.ONE * small, minf(1.0, delta * 9.0))
		if geode.state == Geode.CAGED:
			geode.position.z = -0.1
	for critter in critters:
		critter.animate(delta, self)
	_animate_lights(delta)
	cage_node.position = Vector3(Model.SHAFT, -cage, 0)
	cage_node.rotation.z = sin(elapsed * 2.0) * 0.004
	sfx.loop("lift", clampf(absf(cage_speed) / 9.0, 0.0, 1.0) * 0.3 * _near(Vector2(Model.SHAFT, cage)))
	target_box.visible = target.x >= 0 and not over
	if target_box.visible:
		target_box.position = View.at(target) + Vector3(0, 0, 0.56)
		target_box.material_override.albedo_color = Color(1.0, 0.25, 0.15, 0.45) if model.kind_at(target) == Model.GEODE else Color(1, 1, 1, 0.16)
	tip_label.visible = tip_time > 0.0
	if tip_label.visible:
		tip_label.position = View.at(tip_cell) + Vector3(0, 0.75 + sin(elapsed * 6.0) * 0.12, 1.0)
	if pet.visible:
		var goal: Vector2 = pet.get_meta("goal", miner.pos)
		if goal.distance_to(miner.pos) > 2.6:
			goal = miner.pos + Vector2(-miner.facing * 0.7, 0.25)
			pet.set_meta("goal", goal)
		pet.position = pet.position.lerp(Vector3(goal.x, -goal.y, 0.45), minf(1.0, delta * 8.0))
		pet.rotation.z = sin(elapsed * 9.0) * 0.2


func _animate_lights(delta: float) -> void:
	var strength := lerpf(0.42, 1.0, oil) * (0.3 if helmet_gone > 0.0 else 1.0)
	var flicker := 1.0 + sin(elapsed * 13.0) * 0.02 + (randf_range(-0.12, 0.05) if oil < 0.15 else 0.0)
	var reach: float = (6.4 + 1.1 * gear.get("lampe", 0)) * strength
	var at := Vector3(miner.pos.x, -miner.pos.y + 0.3, 0.0)
	lamp_front.position = lamp_front.position.lerp(at + Vector3(0, 0, 2.7), minf(1.0, delta * 16.0))
	lamp_front.omni_range = lerpf(lamp_front.omni_range, reach, minf(1.0, delta * 5.0))
	lamp_front.light_energy = 1.5 * flicker * lerpf(0.7, 1.0, strength)
	portrait.position = lamp_front.position + Vector3(0, 0.9, 0.3)
	portrait.light_energy = 0.75 * strength
	lamp_deep.position = lamp_front.position + Vector3(0, 0, -2.4)
	lamp_deep.omni_range = lamp_front.omni_range * 1.35
	lamp_deep.light_energy = 1.1 * flicker * strength
	var surface := clampf(1.0 - miner.pos.y / 5.0, 0.0, 1.0)
	environment.ambient_light_energy = lerpf(0.16, 0.5, surface)
	var focus := Vector3(miner.pos.x + miner.vel.x * 0.16, -miner.pos.y - clampf(miner.vel.y * 0.1, -0.8, 1.6) + 0.2 + surface * 1.6, 14.6)
	camera.position = camera.position.lerp(focus, 1.0 - exp(-delta * 6.5))
	var shake := fx.trauma * fx.trauma
	camera.h_offset = randf_range(-1.0, 1.0) * shake * 0.45
	camera.v_offset = randf_range(-1.0, 1.0) * shake * 0.45
