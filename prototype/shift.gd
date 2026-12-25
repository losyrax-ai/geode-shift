extends Node3D
## Un poste de mine, de la descente à la remontée.
## tick() contient toutes les règles et peut tourner sans image : le robot testeur s'en sert.

const Data = preload("res://data.gd")
const Story = preload("res://story.gd")
const Model = preload("res://mine_model.gd")
const Pick = preload("res://pick.gd")
const View = preload("res://mine_view.gd")
const Miner = preload("res://miner.gd")
const Geode = preload("res://geode.gd")
const Critter = preload("res://critter.gd")
const Fx = preload("res://fx.gd")
const Hud = preload("res://hud.gd")
const Shapes = preload("res://shapes.gd")

signal finished(result: Dictionary)

const TOP := -1.0
const REACH := 1.6
const SWING := 0.31
const SPEAKERS := { "c": "chef", "j": "jeu", "m": "mamie", "k": "kevin" }
const MEETINGS := [
	"Réunion : point d'étape sur le point d'étape", "Réunion : préparation de la réunion de demain", "Réunion : « on fait un tour de table ? »",
	"Réunion : brainstorming sur la couleur du logo", "Réunion : celle-là aurait pu être un mail", "Réunion : rétrospective de la rétrospective",
]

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
var shots: Array[Dictionary] = []

var site: Dictionary = { }
var chapter := 0
var step := 1
var night := 1
var quota := 100
var twist := "rien"
var gear: Dictionary = { }
var perks: Dictionary = { }
var items: Dictionary = { }
var used: Dictionary = { }
var found: Array[String] = []
var known_finds: Array = []
var room_ids: Array[String] = []
var opened: Dictionary = { }
var duration := 300.0
var time_left := 300.0
var grace := 0.0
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
var seized := 0
var over := false
var leaving := false
var bot: Callable
var blink := 0.0
var caffeine := 0.0
var dizzy := 0.0
var pep_time := 0.0
var tip_cell := Vector2i(-1, -1)
var tip_time := 0.0
var target := Vector2i(-1, -1)
var bailiff := false
var canary := false
var in_room := -1
var stats := { "blocks": 0, "chain": 0, "patted": 0, "thieves": 0, "quakes": 0, "hurt": 0, "farts": 0, "rooms": 0 }

var _cooldown := 0.0
var _leave_speed := 0.0
var _mouse_time := -9.0
var _warned := 0
var _tap := false
var _queued: Dictionary = { }
var _critter_wait := 0.0
var _ambient_wait := 60.0
var _bailiff_wait := 35.0
var _kevin_wait := 9.0
var _canary_wait := 2.0
var _unload := 0.0
var _jarder_wait := 0.0
var _radio_wait := 5.0
var _site_wait := 45.0
var _idle := 0.0
var _rich := false
var _bags: Dictionary = { }
var _blink_wait := 0.0
var _room_time := 0.0
var _vitrine_script: GDScript
var _ride := 0.0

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
var kevin: Node3D
var environment: Environment


func begin(setup: Dictionary, sound: Node) -> void:
	sfx = sound
	chapter = setup.get("chapter", 0)
	Data.enter(chapter)
	site = Data.biome()
	step = setup.get("step", setup.get("night", 1))
	night = setup.get("night", step)
	quota = setup.quota
	twist = setup.twist
	gear = setup.gear
	perks = setup.get("perks", { })
	items = setup.get("items", { }).duplicate()
	known_finds = setup.get("found", [])
	bailiff = setup.get("bailiff", false) or twist == "huissier"
	grace = 5.0 * gear.get("treuil", 0)
	duration = setup.minutes * 60.0 + float(setup.get("extra_seconds", 0.0))
	time_left = duration
	max_hp = setup.get("hp", 3 + gear.get("casque", 0))
	hp = max_hp
	model.generate(setup.seed, step, twist, { "flair": perks.get("flair", 0), "rooms": 2 if step <= 2 else 3 })
	_choose_vitrines(setup.seed)
	pick.model = model
	pick.stones.assign(setup.stones)
	pick.power = Data.pick_power(gear.get("pioche", 0))
	pick.worth = Data.value_scale(chapter)
	pick.rng.seed = setup.seed + 1
	for id: String in ["canari", "pq"]:
		if items.get(id, 0) > 0:
			items[id] -= 1
			used[id] = 1
	canary = used.has("canari")
	_build()
	miner.mud_proof = used.has("pq")
	_connect()


## Une vitrine par salle secrète : d'abord celles du site qu'on n'a jamais vues.
func _choose_vitrines(seed_value: int) -> void:
	if ResourceLoader.exists("res://vitrine.gd"):
		_vitrine_script = load("res://vitrine.gd")
	if _vitrine_script == null:
		return
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value + 77
	var fresh: Array = []
	var seen: Array = []
	for id in _vitrine_script.ids_for(site.id):
		if known_finds.has(id):
			seen.append(id)
		else:
			fresh.append(id)
	for list: Array in [fresh, seen]:
		for i in range(list.size() - 1, 0, -1):
			var j := dice.randi_range(0, i)
			var swap: Variant = list[i]
			list[i] = list[j]
			list[j] = swap
	var order: Array = fresh + seen
	for i in range(model.rooms.size()):
		room_ids.append(order[i % order.size()] if not order.is_empty() else "")


func capacity() -> int:
	return 3 + gear.get("sac", 0)


func load_ratio() -> float:
	var total := 0.0
	var strike := false
	for geode in carried:
		total += geode.weight()
		strike = strike or (geode.id == "silex" and geode.striking > 0.0)
	if twist == "greve":
		total *= 1.33
	if strike:
		total *= 2.0
	if gear.get("gants", 0) >= 2:
		total *= 0.85
	return total / (9.0 + 2.5 * gear.get("sac", 0))


func has_carried(id: String) -> bool:
	for geode in carried:
		if geode.id == id:
			return true
	return false


func safe_value() -> int:
	var total := 0
	for geode in geodes:
		if geode.state == Geode.CAGED:
			total += geode.claimed()
	return total


# --- Règles -----------------------------------------------------------------

func tick(dt: float, inp: Dictionary) -> void:
	if over:
		return
	elapsed += dt
	blink = maxf(0.0, blink - dt)
	caffeine = maxf(0.0, caffeine - dt)
	dizzy = maxf(0.0, dizzy - dt)
	pep_time = maxf(0.0, pep_time - dt)
	_blink_wait -= dt
	_cooldown -= dt
	_tick_clock(dt)
	_tick_cage(dt, inp)
	var aim: Vector2 = inp.aim
	if dizzy > 0.0:
		aim = aim.rotated(sin(elapsed * 5.0) * 0.45)
	miner.aim = aim
	miner.boost = (1.35 if caffeine > 0.0 else 1.0) * (1.12 if has_carried("coach") else 1.0) * (1.2 if pep_time > 0.0 else 1.0) * (0.75 if dizzy > 0.0 else 1.0)
	miner.floaty = false
	for geode in carried:
		if geode.id == "perche" and geode.soothed > 0.0:
			miner.floaty = true
	pick.player = miner.cell()
	pick.rage = noise / 100.0
	pick.still = pick.still + dt if miner.vel.length() < 0.4 else 0.0
	pick.tick(dt)
	model.tick(dt)
	miner.tick(dt, inp.move, inp.jump, model, load_ratio(), cage)
	miner.unstick(model)
	_unload -= dt
	if in_cage() and not carried.is_empty() and _unload <= 0.0:
		_unload = 0.2
		store(carried.back())
	_tick_pick(inp, aim)
	if inp.grab:
		_grab()
	if inp.pat:
		_pat()
	if inp.get("use", "") != "":
		use_item(inp.use, aim)
	_tick_rocks()
	_stack_pack()
	for geode in geodes.duplicate():
		if is_instance_valid(geode):
			geode.tick(dt, self)
	_tick_wild(dt)
	var grilling := pick.count("merguez") > 0
	for critter in critters.duplicate():
		critter.tick(dt, self)
		if grilling and critter.pos.distance_to(miner.pos) < 1.5:
			critter.hit(dt * 1.6 * pick.count("merguez") * pick.power)
			if randf() < dt * 6.0:
				fx.burst(critter.pos, Color("ff7b4a"), 3, 2.0, 0.08)
		if critter.dead:
			_remove_critter(critter)
	_tick_shots(dt)
	_tick_nuggets(dt)
	_tick_mood(dt)
	_tick_rooms(dt)
	_tick_company(dt, inp)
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
	time_left = maxf(-grace, time_left - dt)
	var warnings := [60.0, 30.0, 10.0]
	if _warned < warnings.size() and time_left <= warnings[_warned]:
		sfx.play("siren", 0.4)
		hud.toast(["Dernière minute", "30 secondes", "10 secondes, COURS"][_warned], Data.HOT)
		if _warned == 0:
			sfx.music("rush", 1.0)
			jarder_says("rush")
			radio("retard", true)
		_warned += 1
	if time_left <= -grace:
		leaving = true
		cage_call = NAN
		sfx.play("siren", 0.55, 1.2)
		hud.toast("L'ascenseur s'en va !", Data.HOT)


func in_cage() -> bool:
	return absf(miner.pos.x - Model.SHAFT) < 1.3 and miner.pos.y < cage + 0.6 and miner.pos.y > cage - 1.4


func _tick_cage(dt: float, inp: Dictionary) -> void:
	var before := cage
	var winch: float = 1.0 + 0.3 * gear.get("treuil", 0)
	if leaving:
		_leave_speed = minf(9.0, _leave_speed + dt * 1.3)
		cage_speed = -_leave_speed
	elif miner.riding and absf(inp.move.y) > 0.3:
		cage_call = NAN
		cage_speed = move_toward(cage_speed, signf(inp.move.y) * 9.0 * winch, dt * 30.0)
	elif not is_nan(cage_call):
		cage_speed = clampf((cage_call - cage) * 6.0, -13.0 * winch, 13.0 * winch)
		if absf(cage_call - cage) < 0.02:
			cage = cage_call
			cage_call = NAN
			cage_speed = 0.0
			sfx.play("ding", 0.35 * _near(Vector2(Model.SHAFT, cage)))
	else:
		cage_speed = clampf((roundf(cage + cage_speed * 0.04) - cage) * 7.0, -5.0, 5.0)
	if inp.whistle and not leaving:
		sfx.play("whistle", 0.4)
		cage_call = clampf(roundf(miner.pos.y), TOP, model.lift_row)
		if miner.pos.y > model.lift_row + 1.0:
			hud.toast("L'ascenseur s'arrête à %d m. Remonte !" % model.lift_row, Data.HOT)
	var riding := miner.riding
	cage = clampf(cage + cage_speed * dt, TOP, model.lift_row)
	if riding and cage != before:
		miner.pos.y = cage + 0.5 - Miner.HALF.y
	_ride = _ride + dt if riding and absf(cage_speed) > 3.0 else 0.0
	for geode in geodes:
		if geode.state == Geode.CAGED:
			geode.pos.y += cage - before
	if leaving and cage <= TOP + 0.001:
		_finish("remonte" if in_cage() or miner.pos.y < 0.2 else "oublie")


func swing_time() -> float:
	return SWING * pick.tempo() * (0.6 if caffeine > 0.0 else 1.0) * (0.88 if has_carried("coach") else 1.0) * (0.85 if pep_time > 0.0 else 1.0)


func _tick_pick(inp: Dictionary, aim: Vector2) -> void:
	target = find_target(aim)
	if not (inp.mine or inp.tap) or miner.stun > 0.0:
		return
	if _cooldown > (0.13 if inp.tap else 0.0):
		return
	_cooldown = swing_time()
	_idle = 0.0
	miner.swing_time = 0.2
	for critter in critters:
		var to: Vector2 = critter.pos - miner.pos
		if to.length() < 1.65 and (to.length() < 0.7 or to.normalized().dot(aim.normalized()) > 0.45):
			fx.burst(critter.pos, critter.info.color.lightened(0.2), 8)
			sfx.play("squeak", 0.5)
			critter.hit(pick.damage_now())
			return
	for shot in shots:
		if shot.pos.distance_to(miner.pos) < 1.5:
			shot.age = 99.0
			fx.burst(shot.pos, Color.WHITE, 6, 3.0, 0.1)
	if target.x < 0:
		sfx.play("whoosh", 0.12, 1.3)
		return
	var direction := Vector2i(signi(roundi(aim.x * 10)), 0) if absf(aim.x) > absf(aim.y) else Vector2i(0, signi(roundi(aim.y * 10)))
	if direction == Vector2i.ZERO:
		direction = Vector2i.RIGHT
	pick.gold_seen = gold
	var result := pick.swing(target, direction)
	fx.shake(0.1)
	if result.beat:
		sfx.play("beat", 0.5, 1.0 + 0.2 * result.chain)
		fx.label(target, "×%s" % str(1.0 + result.chain), Color("ff8fc4"))
	stats.chain = maxi(stats.chain, pick.biggest_chain)
	if pick.last_chain >= 14:
		notify("chaine")
		radio("chaine")


func find_target(aim: Vector2) -> Vector2i:
	if aim.length() < 0.1:
		return Vector2i(-1, -1)
	var direction := aim.normalized()
	var reach := 0.35
	while reach <= REACH:
		var point: Vector2 = miner.pos + direction * reach
		var cell := Vector2i(floori(point.x + 0.5), floori(point.y + 0.5))
		if model.solid(cell):
			return cell if model.kind_at(cell) != Model.WALL else Vector2i(-1, -1)
		reach += 0.06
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


func sides_needed() -> int:
	return 1 if gear.get("gants", 0) >= 1 else 2


func _grab() -> void:
	if in_cage() and cage <= TOP + 0.05 and elapsed > 15.0 and not leaving:
		_finish("remonte")
		return
	var geode := nearest_geode(Geode.LOOSE, 1.25)
	if geode == null:
		geode = nearest_geode(Geode.EMBEDDED, 1.75)
		if geode and model.open_sides(geode.home) < sides_needed():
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


## La plus pressée passe en premier : inutile de réordonner son sac dans la panique.
## Une alerte gagne toujours ; puis les géodes « outils » (pet, saut de mémoire) si elles sont prêtes ; puis celles à calmer.
func _need(geode: Node3D) -> float:
	match geode.id:
		"drh": return 6.0 if geode.warned > 0.0 else (0.9 if geode.soothed <= 0.0 else 0.0)
		"silex": return 5.0 if geode.striking > 0.0 else 0.2
		"perle": return geode.belly * 0.75 + (4.5 if helmet_gone > 0.0 else 0.0)
		"oeuf": return geode.heat / 25.0 + (2.0 if geode.heat > 55.0 else 0.0)
		"petomane": return 2.4 if _fart_ready(geode) else 0.1
		"glitch": return 2.2 if _blink_wait <= 0.0 else 0.1
		"pleureuse", "diva": return 1.6 if geode.soothed <= 0.0 else 0.0
		"stresse": return 1.5 if geode.soothed <= 0.0 else 0.0
		"merguez": return 1.2 if geode.soothed <= 0.0 else 0.0
		"coach": return 1.1 if geode.soothed <= 0.0 else 0.0
		"hibernatus": return 1.0 if not geode.thawed else 0.0
		"perche": return 0.9 if geode.soothed <= 0.0 else 0.0
		"jarder", "complotiste": return 0.5
		"influenceuse": return 0.4
	return 0.05


func _fart_ready(geode: Node3D) -> bool:
	return geode.get_meta("fart", 0.0) <= elapsed


func _pat() -> void:
	if carried.is_empty():
		hud.toast("Personne à consoler", Data.SOFT)
		return
	var best: Node3D = carried.back()
	var urgency := -1.0
	for geode in carried:
		var need := _need(geode)
		if need > urgency:
			urgency = need
			best = geode
	stats.patted += 1
	_idle = 0.0
	best.pat(self)


func store(geode: Node3D) -> void:
	carried.erase(geode)
	geode.state = Geode.CAGED
	var slot := 0
	for other in geodes:
		if other != geode and other.state == Geode.CAGED:
			slot += 1
	geode.pos = Vector2(Model.SHAFT - 1.05 + (slot % 6) * 0.42, cage + 0.28 - floorf(slot / 6.0) * 0.42)
	sfx.play("clonk", 0.6)
	sfx.play("ding", 0.3, 1.0 + (slot % 12) * 0.05)
	if geode.id == "couple" and geode.together():
		geode.bonus = 3.0
		geode.partner.bonus = 3.0
		say(geode, "Enfin réunis ! Triple tarif !")
		sfx.play("jackpot", 0.6)
	elif randf() < 0.6:
		say(geode, geode._pick(geode.info().cage))
	fx.label(geode.pos + Vector2(0, -0.6), "%s G" % Data.money(geode.claimed()), Data.MINT, true)
	if not _rich and gold + safe_value() >= quota:
		_rich = true
		radio("riche", true)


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
			sfx.play("break", 0.7)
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
	sfx.play("hurt", 0.6)
	fx.shake(0.45)
	hud.pulse_hearts()
	jarder_says("hurt")
	notify("mal")
	radio("chute" if why == "chute" else "mal")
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
				_collect(nugget)
			continue
		nugget.vel.y = minf(nugget.vel.y + 22.0 * model.gravity * dt, 14.0)
		var next: Vector2 = nugget.pos + nugget.vel * dt
		if model.solid(Vector2i(floori(next.x + 0.5), floori(next.y + 0.62))):
			nugget.vel = Vector2(nugget.vel.x * 0.5, -nugget.vel.y * 0.35 if nugget.vel.y > 2.0 else 0.0)
		else:
			nugget.pos = next
		if nugget.age > 45.0:
			nuggets.erase(nugget)


func _collect(nugget: Dictionary) -> void:
	var value: int = nugget.value
	# L'Actionnaire se sert au passage ; le Glitch, lui, compte parfois deux fois.
	if has_carried("actionnaire") and randf() < 0.3:
		if randf() < 0.25:
			fx.label(miner.pos + Vector2(0, -1.0), "pour moi", Color("ffd070"))
		return
	if has_carried("glitch") and randf() < 0.15:
		value *= 2
		fx.label(miner.pos + Vector2(0, -1.0), "×2 ?!", Color("ff9aff"))
	gold += value
	sfx.play("nugget", 0.3, 1.0, 0.0, 0.05)
	hud.gain()
	if not _rich and gold + safe_value() >= quota:
		_rich = true
		radio("riche", true)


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
		sfx.play("quake", 0.8)
		hud.toast("La mine se réveille !", Data.HOT)
		jarder_says("quake")
		notify("secousse")
		radio("secousse")
		loosen_around(miner.cell(), 8, 10)
		_critter_wait = 1.6
	if _critter_wait > 0.0:
		_critter_wait -= dt
		if _critter_wait <= 0.0:
			for i in range((1 + floori(step / 2.0)) * (2 if twist == "pot" else 1)):
				spawn_critter()
	# Passé le premier site, les bestioles du coin viennent aussi sans y être invitées.
	if chapter > 0 and miner.pos.y > 4.0:
		_ambient_wait -= dt
		if _ambient_wait <= 0.0:
			_ambient_wait = randf_range(50.0, 80.0)
			if critters.size() < 4:
				spawn_critter(site.critters[0])
	if bailiff and miner.pos.y > 3.0:
		_bailiff_wait -= dt
		if _bailiff_wait <= 0.0:
			_bailiff_wait = 50.0
			var present := false
			for critter in critters:
				present = present or critter.kind == "huissier"
			if not present:
				spawn_critter("huissier")
				hud.toast("Maître Saisie est descendu. Il a un constat à faire.", Data.HOT)
				sfx.play("paper", 0.5)
	sfx.intensity = clampf(0.3 + noise / 140.0 + (0.3 if quake > 0.0 else 0.0) + critters.size() * 0.08, 0.0, 1.0)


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


func spawn_critter(kind: String = "", at: Vector2 = Vector2.INF, small: bool = false) -> Node3D:
	if kind == "":
		kind = site.critters[randi_range(0, site.critters.size() - 1)]
	var critter := Critter.new()
	add_child(critter)
	if at == Vector2.INF:
		var side := -1.0 if randf() < 0.5 else 1.0
		at = miner.pos + Vector2(side * (7.0 if Data.CRITTERS[kind].mode == "tireur" else 9.0), randf_range(-3.0, 3.0))
	var tough: float = Data.CRITTERS[kind].hp * Data.hp_scale(chapter) * (1.0 + 0.25 * (step - 1))
	critter.setup(kind, at.clamp(Vector2(1.5, 1.0), Vector2(Model.W - 2.5, Model.H - 2.5)), tough, small)
	if twist == "pot" and kind == "grignote":
		critter.slowed = 0.55
	critters.append(critter)
	if not small:
		jarder_says("thief")
		notify("bestiole")
	return critter


func _remove_critter(critter: Node3D) -> void:
	critters.erase(critter)
	if critter.loot and is_instance_valid(critter.loot):
		critter.loot.state = Geode.LOOSE
		critter.loot.vel = Vector2(0, -3)
	if critter.hp <= 0.0:
		stats.thieves += 1
		fx.burst(critter.pos, critter.info.color.lightened(0.15), 26, 6.0)
		sfx.play("splat", 0.55)
		_spill(critter.pos, 4, maxi(1, roundi(Data.stratum(maxi(0, roundi(critter.pos.y))).gold * 0.6)))
		notify("tue")
		if randf() < 0.4:
			radio("bestiole")
		if critter.kind == "residu" and not critter.small:
			for side: float in [-0.5, 0.5]:
				spawn_critter("residu", critter.pos + Vector2(side, -0.2), true)
	critter.queue_free()


func bump_pack(critter: Node3D) -> void:
	if carried.is_empty():
		return
	sfx.play("squeak", 0.6, 0.7)
	fx.shake(0.25)
	drop(carried.back(), (critter.pos - miner.pos).normalized() * -2.0 + Vector2(0, -4.0))


func stolen(critter: Node3D) -> void:
	sfx.play("squeak", 0.7, 1.3)
	if critter.kind == "huissier":
		hud.toast("Maître Saisie saisit %s ! Tape-le pour faire appel." % Data.CALLED[critter.loot.id], Data.HOT)
	else:
		hud.toast("Une Grignote vole %s !" % Data.CALLED[critter.loot.id], Data.HOT)
	radio("vol")


func eaten(critter: Node3D) -> void:
	var meal: Node3D = critter.loot
	if critter.kind == "huissier":
		seized += floori(meal.value() * 0.5)
		sfx.play("stamp", 0.7 * _near(critter.pos))
		hud.toast("Saisie ! %s part payer ta dette." % Data.CALLED[meal.id].capitalize(), Data.HOT)
	else:
		sfx.play("munch", 0.8 * _near(critter.pos))
		sfx.play("burp", 0.4 * _near(critter.pos), 1.6)
		hud.toast("Croc. Adieu, %s." % Data.CALLED[meal.id], Data.HOT)
	critter.loot = null
	critter.dead = true
	geodes.erase(meal)
	meal.queue_free()


## La pipistrelle fait les poches : l'or tombe par terre, à toi de le ramasser.
func rob(_critter: Node3D) -> void:
	var lost := mini(gold, maxi(Data.stratum(miner.cell().y).gold * 3, roundi(gold * 0.08)))
	if lost <= 0:
		return
	gold -= lost
	var pieces := clampi(ceili(lost / float(maxi(1, Data.stratum(miner.cell().y).gold))), 1, 8)
	_spill(miner.pos, pieces, maxi(1, floori(lost / float(pieces))))
	sfx.play("squeak", 0.6, 1.4)
	hud.toast("La pipistrelle t'a fait les poches !", Data.HOT)
	fx.shake(0.2)


func slime(_critter: Node3D) -> void:
	sfx.play("splat", 0.6, 0.8)
	fx.burst(miner.pos, site.water, 14, 3.0, 0.14)
	if miner.mud_proof:
		fx.label(miner.pos, "triple épaisseur !", Data.MINT)
		return
	miner.slow = 3.0
	fx.label(miner.pos, "beurk.", Color("b8a04a"))
	bump_pack(_critter)


func glitch_at(at: Vector2) -> void:
	fx.burst(at, Color("ff00dc"), 10, 3.0, 0.12)
	sfx.play("glitch", 0.3 * _near(at))


func warp_miner(_critter: Node3D) -> void:
	for attempt in range(30):
		var spot := Vector2(miner.cell() + Vector2i(randi_range(-5, 5), randi_range(-4, 4)))
		if spot.distance_to(miner.pos) > 2.5 and spot.y > 1.0 and not miner._blocked(model, spot):
			glitch_at(miner.pos)
			miner.pos = spot
			miner.vel = Vector2.ZERO
			glitch_at(spot)
			fx.label(spot, "ERREUR 404", Color("ff9aff"), true)
			fx.shake(0.3)
			return


func doused(critter: Node3D) -> void:
	fx.burst(critter.pos, Color("d8f4ff"), 16, 3.0, 0.14)
	sfx.play("steam", 0.4 * _near(critter.pos))


func shoot(critter: Node3D, direction: Vector2, what: String) -> void:
	var node := Node3D.new()
	add_child(node)
	if what == "spore":
		Shapes.ball(node, 0.14, Vector3.ZERO, Shapes.material(Color("d88aff"), 0.4, 1.2))
		sfx.play("spit", 0.4 * _near(critter.pos))
	else:
		Shapes.box(node, Vector3(0.62, 0.4, 0.04), Vector3.ZERO, Shapes.material(Color("f4f4ff"), 0.5, 0.5))
		var title := Label3D.new()
		title.text = "RÉUNION"
		title.font_size = 40
		title.pixel_size = 0.0034
		title.modulate = Color("2a2a3a")
		title.position.z = 0.03
		node.add_child(title)
		sfx.play("paper", 0.4 * _near(critter.pos))
	Shapes.on_stage(node)
	shots.append({ "pos": critter.pos, "vel": direction * (5.5 if what == "spore" else 3.2), "kind": what, "age": 0.0, "node": node })


func _tick_shots(dt: float) -> void:
	for shot in shots.duplicate():
		shot.age += dt
		shot.pos += shot.vel * dt
		var gone: bool = shot.age > 5.0 or model.solid(Vector2i(floori(shot.pos.x + 0.5), floori(shot.pos.y + 0.5)))
		if not gone and shot.pos.distance_to(miner.pos) < 0.55 and not in_cage():
			gone = true
			if shot.kind == "spore":
				dizzy = 4.5
				sfx.play("boing", 0.4, 0.7)
				hud.toast("Tu vois flou. Très flou.", Color("d88aff"))
			else:
				miner.stun = 2.4
				miner.vel = Vector2.ZERO
				sfx.play("blabla", 0.6)
				hud.toast(MEETINGS[randi_range(0, MEETINGS.size() - 1)], Data.SOFT)
				cause = "reunion"
		if gone:
			fx.burst(shot.pos, Color("d88aff") if shot.kind == "spore" else Color.WHITE, 6, 2.0, 0.1)
			shot.node.queue_free()
			shots.erase(shot)


# --- Objets -------------------------------------------------------------------

func use_item(id: String, aim: Vector2) -> bool:
	if items.get(id, 0) <= 0 or over:
		if not over and Data.ITEMS.has(id):
			hud.toast("Plus de %s." % Data.ITEMS[id].name.to_lower(), Data.SOFT)
		return false
	match id:
		"dynamite":
			var cell := target if target.x >= 0 else miner.cell() + Vector2i(roundi(aim.normalized().x), roundi(aim.normalized().y))
			model.fuses.append({ "cell": cell, "time": 1.3, "radius": 2.7, "power": 10.0 + 4.0 * pick.power / model.scale, "kind": "dynamite" })
			fx.label(cell, "pssshh…", Data.HOT, true)
			sfx.play("fuse", 0.6)
			radio("dynamite")
		"sandwich":
			if hp >= max_hp:
				hud.toast("Tu n'as pas faim. Enfin, pas de ça.", Data.SOFT)
				return false
			hp = mini(max_hp, hp + 1)
			sfx.play("munch", 0.6)
			sfx.play("burp", 0.3, 1.2)
			fx.label(miner.pos, "+1 casque", Data.MINT, true)
			hud.pulse_hearts()
		"cafe":
			caffeine = 12.0
			sfx.play("slurp", 0.6)
			fx.label(miner.pos, "CAFÉ !", Data.GOLD, true)
		"fusee":
			if in_cage() or leaving and cage <= TOP + 0.5:
				hud.toast("Tu es déjà dans l'ascenseur, gros malin.", Data.SOFT)
				return false
			fx.flash(miner.pos, Color("ff5a4a"), 8.0, 9.0)
			fx.burst(miner.pos, Color("ff5a4a"), 20, 6.0)
			miner.pos = Vector2(Model.SHAFT, cage + 0.5 - Miner.HALF.y - 0.01)
			miner.vel = Vector2.ZERO
			sfx.play("whoosh", 0.8, 0.7)
			hud.toast("Câble de secours ! Te voilà dans l'ascenseur.", Data.MINT)
		_:
			return false
	items[id] -= 1
	used[id] = used.get(id, 0) + 1
	_idle = 0.0
	return true


# --- Réactions des géodes ----------------------------------------------------

func say(geode: Node3D, text: String) -> void:
	if text != "":
		geode.speak(text)
		hud.bubble(geode, text, geode.info().light)


func muffled(geode: Node3D, level: float) -> void:
	var murmur: String = {
		"diva": "la la…", "pleureuse": "snif…", "couple": "ohé ?", "oeuf": "toc.", "perle": "slurp…", "jarder": "hum hum.",
		"petomane": "prrt.", "mytho": "psst, par ici !", "merguez": "tss tss…", "stresse": "ah ! ah !", "hibernatus": "glglgl…", "silex": "camarade ?",
		"perche": "wooow…", "influenceuse": "coucou ?", "glitch": "bzzt.", "cube": "…pardon.", "complotiste": "chut !", "drh": "hum. Hum.",
		"actionnaire": "ça rapporte ?", "coach": "ALLEZ !",
	}.get(geode.id, "")
	if murmur != "":
		hud.bubble(geode, murmur, Color(geode.info().light, 0.6))
		var sound: String = { "pleureuse": "sob", "oeuf": "knock", "diva": "diva", "petomane": "prout", "glitch": "glitch" }.get(geode.id, "vox_" + Geode.VOICE[geode.id][0])
		sfx.play(sound, 0.22 * level, 0.8 if geode.id != "diva" else 1.0)


func jarder_says(topic: String) -> void:
	if _jarder_wait > 0.0:
		return
	for geode in carried:
		if geode.id == "jarder":
			_jarder_wait = 6.0
			say(geode, geode._pick(Story.JARDER_TIPS[topic]))
			return


## Prévient les géodes du sac qu'il vient de se passer quelque chose de notable.
func notify(what: String) -> void:
	for geode in carried:
		geode.notice(what, self)


func arrow(offset: Vector2) -> String:
	return ["→", "↘", "↓", "↙", "←", "↖", "↑", "↗"][posmod(roundi(offset.angle() / (PI / 4.0)), 8)]


func sing(geode: Node3D, note: int, level: float) -> void:
	sfx.play("diva", 0.22 + 0.3 * level, Geode.MELODY[note % Geode.MELODY.size()], 0.0)
	add_noise(1.3 + 2.1 * level)
	fx.label(geode.pos + Vector2(randf_range(-0.4, 0.4), -0.5), ["♪", "♫"][randi_range(0, 1)], geode.info().light)


func weep(geode: Node3D) -> void:
	var cell: Vector2i = geode._cell(geode.pos)
	model.pour(cell if not model.solid(cell) else miner.cell(), 0.85)
	fx.burst(geode.pos, Color("8fdcff"), 6, 2.5, 0.09)
	sfx.play("sob", 0.28)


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
	sfx.play("dragon", 0.8)
	sfx.play("crack", 0.6)
	fx.flash(geode.pos, Color("ff8a4a"), 9.0, 8.0)
	fx.burst(geode.pos, Color("e8694a"), 26, 6.0)
	hud.toast("L'œuf a éclos ! ÉCARTE-TOI !", Data.HOT)
	notify("eclosion")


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
						model.damage(cell, (5.0 + step * 2.0) * model.scale, "dragon")
						if randf() < 0.3:
							model.ignite(cell, 2.5)
			fx.flash(geode.pos, Color("ff9a4a"), 3.0, 5.0)
		if beast.age > 1.4 and geode.pos.distance_to(miner.pos) < 0.95:
			hurt(1, (miner.pos - geode.pos).normalized() * 7.0, "dragon")
		if randf() < dt * 1.2:
			sfx.play("dragon", 0.4 * _near(geode.pos))
		if beast.time <= 0.0:
			wild.erase(beast)
			geode.state = Geode.LOOSE
			geode.vel = Vector2.ZERO
			say(geode, "zzz")
			hud.toast("Il s'est endormi. Il vaut une fortune.", Data.MINT)


func inhale(geode: Node3D) -> void:
	sfx.play("inhale", 0.45)
	for nugget in nuggets:
		if nugget.pos.distance_to(miner.pos) < 10.0:
			nugget.pull = true
	fx.burst(geode.pos, geode.info().light, 10, 2.0, 0.08)
	if geode.belly >= 2 and helmet_gone <= 0.0:
		helmet_gone = 9.0
		say(geode, "Slurp. C'était à toi, ce casque ?")
	for critter in critters:
		if critter.loot == null and critter.pos.distance_to(miner.pos) < 5.0:
			critter.hit(9999.0 * model.scale)
			say(geode, "Croustillant.")


func burp(_geode: Node3D, belly: int) -> void:
	helmet_gone = 0.0
	sfx.play("burp", 0.8, 1.15 - belly * 0.07)
	gold += roundi(belly * 2 * pick.worth)
	model.explode(miner.cell(), 0.8 + belly * 0.38, 1.0 + belly * (0.6 + pick.power / model.scale * 0.5), "rot")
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
		best = _random_spot()
	if best.x < 0:
		return
	tip_cell = best
	tip_time = 9.0
	say(geode, "Creuse là %s  Fais-moi confiance." % arrow(Vector2(best) - miner.pos))


func _random_spot() -> Vector2i:
	var best := Vector2i(-1, -1)
	for attempt in range(60):
		var cell := miner.cell() + Vector2i(randi_range(-9, 9), randi_range(-4, 7))
		if model.breakable(cell) and Vector2(cell).distance_to(miner.pos) > 3.0:
			best = cell
			if model.kind_at(cell) in [Model.GAS, Model.LOOSE]:
				break
	return best


## Le Complotiste sait où sont les salles secrètes. Deux fois sur trois.
func conspiracy(geode: Node3D) -> void:
	var best := Vector2i(-1, -1)
	if randf() < 0.67:
		var closest := 60.0
		for i in range(model.rooms.size()):
			if not opened.has(i) and Vector2(model.rooms[i]).distance_to(miner.pos) < closest:
				closest = Vector2(model.rooms[i]).distance_to(miner.pos)
				best = model.rooms[i]
		if best.x < 0:
			for other in geodes:
				if other.state == Geode.EMBEDDED and other.pos.distance_to(miner.pos) < closest:
					closest = other.pos.distance_to(miner.pos)
					best = other.home
	if best.x < 0:
		best = _random_spot()
	if best.x < 0:
		return
	tip_cell = best
	tip_time = 12.0
	say(geode, "ILS cachent un truc par là %s  Dis rien à personne." % arrow(Vector2(best) - miner.pos))


## Dirigé (on a consolé le Pétomane) : ça propulse. Sinon, ça parfume. Près d'une flamme, ça explose.
func fart(geode: Node3D, directed: bool) -> void:
	if directed and not _fart_ready(geode):
		fx.label(geode.pos, "pfff… (à vide)", Color("d8d27a"))
		sfx.play("prout", 0.25, 1.6)
		return
	sfx.play("prout", 0.75 if directed else 0.5)
	fx.burst(miner.pos + Vector2(0, 0.3), Color(0.72, 0.8, 0.3), 18 if directed else 9, 3.5, 0.18)
	add_noise(3.0 if directed else 1.5)
	notify("prout")
	if directed:
		geode.set_meta("fart", elapsed + 5.0)
		stats.farts += 1
		miner.vel.y = -14.0
		miner.vel.x += miner.facing * 2.0
		fx.label(miner.pos, "PROUT !", Color("d8d27a"), true)
		fx.shake(0.2)
	for critter in critters:
		if critter.pos.distance_to(miner.pos) < 3.2:
			critter._daze = 1.6
	var cell := miner.cell()
	for y in range(-2, 3):
		for x in range(-2, 3):
			var near := cell + Vector2i(x, y)
			if model.kind_at(near) == Model.EMBER or model.inside(near) and model.burn.has(model.index(near)):
				model.fuses.append({ "cell": cell, "time": 0.15, "radius": 1.7, "power": 3.0, "kind": "prout" })
				return


func grill(geode: Node3D) -> void:
	sfx.play("fire", 0.5)
	say(geode, geode._pick(["Barbecue !", "Qui veut une merguez ?", "Ça, c'est de la braise, mon p'tit."]))
	var cell := miner.cell()
	for y in range(-2, 3):
		for x in range(-2, 3):
			if Vector2(x, y).length() <= 2.3:
				model.ignite(cell + Vector2i(x, y), 3.0)
	fx.flash(miner.pos, Color("ff7b4a"), 4.0, 5.0)
	for critter in critters:
		if critter.pos.distance_to(miner.pos) < 3.2:
			critter.hit(3.0 * pick.power + 2.0 * model.scale)
			fx.burst(critter.pos, Color("ff7b4a"), 10)


func panic(geode: Node3D) -> void:
	add_noise(7.0)
	sfx.play("gasp", 0.5)
	say(geode, geode._pick(geode.info().hurt))


func strike(geode: Node3D) -> void:
	sfx.play("honk", 0.6)
	say(geode, "GRÈVE GÉNÉRALE ! Plus personne ne bouge !")
	hud.toast("Grève : ton sac pèse double. Console Silex pour négocier.", Data.HOT)


func settle(geode: Node3D) -> void:
	sfx.play("stamp", 0.6)
	for other in carried:
		other.bonus = minf(3.0, other.bonus * 1.05)
	fx.label(geode.pos, "+5 % pour tout le sac", Data.MINT, true)
	hud.toast("Accord signé : tout le sac prend 5 %.", Data.MINT)


func thawed(geode: Node3D) -> void:
	sfx.play("ice", 0.6)
	fx.burst(geode.pos, Color("c8f0ff"), 20, 4.0)
	say(geode, "Ah ! Ça va mieux. On est en quelle année ? … QUOI ?")
	hud.toast("Hibernatus est dégelé : il vaut le double et ne pèse plus rien.", Data.MINT)


func trip(geode: Node3D) -> void:
	sfx.play("boing", 0.35, 0.8)
	fx.label(geode.pos, "~ wooow ~", geode.info().light)


func liked(geode: Node3D) -> void:
	fx.label(geode.pos + Vector2(randf_range(-0.3, 0.3), -0.4), "♥ +%d %%" % roundi((geode.bonus - 1.0) * 100.0), Color("ff8ac8"))
	sfx.play("like", 0.25, 1.0, 0.1, 0.3)


func selfie(geode: Node3D) -> void:
	fx.flash(miner.pos, Color.WHITE, 7.0, 6.0)
	sfx.play("shutter", 0.5)
	liked(geode)


## Le Glitch te fait traverser la roche : jusqu'à six cases dans la direction visée.
func blink_through(geode: Node3D) -> void:
	if _blink_wait > 0.0:
		return
	var direction := miner.aim.normalized() if miner.aim.length() > 0.1 else Vector2(miner.facing, 0)
	for reach in range(6, 1, -1):
		var spot := Vector2(miner.cell()) + (direction * reach).round()
		if spot.x > 1.5 and spot.x < Model.W - 2.5 and spot.y > 0.5 and spot.y < Model.H - 2.5 and not miner._blocked(model, spot):
			glitch_at(miner.pos)
			fx.streak(miner.pos, spot, Color("ff9aff"))
			miner.pos = spot
			miner.vel = Vector2.ZERO
			glitch_at(spot)
			_blink_wait = 3.0
			return
	fx.label(geode.pos, "Segfault.", Color("ff9aff"))
	sfx.play("error", 0.4)
	_blink_wait = 1.0


func warn_dismissal(geode: Node3D) -> void:
	sfx.play("paper", 0.5)
	say(geode, "Je vais devoir me séparer de quelqu'un.")
	hud.toast("Le DRH prépare un licenciement : console-le vite !", Data.HOT)


func dismiss(geode: Node3D) -> void:
	var victim: Node3D = null
	for other in carried:
		if other != geode:
			victim = other
	if victim == null:
		return
	sfx.play("stamp", 0.7)
	say(geode, "Vous êtes viré. Avec bienveillance.")
	drop(victim, Vector2(randf_range(-6.0, 6.0), -7.0))
	victim.hurt(0.12)
	hud.toast("Le DRH a licencié %s !" % Data.CALLED[victim.id], Data.HOT)


func pep(geode: Node3D) -> void:
	pep_time = 8.0
	add_noise(4.0)
	sfx.play("whistle", 0.35, 1.3)
	fx.label(geode.pos, "MINDSET !", geode.info().light, true)


# --- Salles secrètes, compagnie, interphone ----------------------------------------

func _tick_rooms(dt: float) -> void:
	_room_time = maxf(0.0, _room_time - dt)
	in_room = model.room_at(miner.cell())
	if in_room >= 0 and not opened.has(in_room):
		_open_room(in_room)
	_canary_wait -= dt
	if canary and _canary_wait <= 0.0:
		_canary_wait = 1.8
		var cell := miner.cell()
		for y in range(-4, 5):
			for x in range(-4, 5):
				if model.kind_at(cell + Vector2i(x, y)) == Model.GAS:
					fx.label(cell + Vector2i(x, y), "cui !", Color("ffe24a"))
					sfx.play("chirp", 0.2, 1.0, 0.1, 0.6)


func _open_room(index: int) -> void:
	var center: Vector2i = model.rooms[index]
	var id: String = room_ids[index] if index < room_ids.size() else ""
	opened[index] = null
	stats.rooms += 1
	_room_time = 5.0
	sfx.play("reveal", 0.7, 0.8)
	fx.shake(0.25)
	fx.flash(Vector2(center), Color("fff2c4"), 5.0, 9.0)
	notify("jackpot")
	var origin := view.open_window(center) if view else Vector3(center.x, -center.y + 0.5, -0.62)
	if _vitrine_script == null or id == "":
		return
	var node: Node3D = _vitrine_script.new()
	add_child(node)
	node.position = origin
	if "sfx" in node:
		node.set("sfx", sfx)
	node.setup(id)
	node.wake()
	opened[index] = node
	var info: Dictionary = _vitrine_script.LIST[id]
	var first := not known_finds.has(id) and not found.has(id)
	if first:
		found.append(id)
		var reward := roundi(60.0 * Data.value_scale(chapter) / 5.0) * 5
		gold += reward
		fx.label(Vector2(center) + Vector2(0, -1.0), "DÉCOUVERTE +%s G" % Data.money(reward), Data.GOLD, true)
	hud.reveal(info.name, info.get("caption", ""), first)
	if info.get("quip", "") != "":
		_radio_wait = 0.0
		hud.radio("jeu", info.quip)
		_radio_wait = 16.0


## Kévin, le chrono de l'interphone et les petites phrases du site.
func _tick_company(dt: float, inp: Dictionary) -> void:
	_radio_wait -= dt
	_idle = 0.0 if inp.move.length() > 0.2 or inp.mine or inp.jump else _idle + dt
	if _idle > 22.0 and not in_cage():
		_idle = -40.0
		radio("mou")
	if elapsed > 3.0 and elapsed - dt <= 3.0:
		radio("debut", true)
	_site_wait -= dt
	if _site_wait <= 0.0:
		_site_wait = randf_range(60.0, 100.0)
		radio(site.id)
	if _ride > 7.0:
		_ride = -30.0
		radio("ascenseur")
	if twist != "kevin" or miner.pos.y < 2.0:
		return
	_kevin_wait -= dt
	if _kevin_wait > 0.0:
		return
	_kevin_wait = randf_range(6.0, 11.0)
	var options: Array[Vector2i] = []
	var bad: Array[Vector2i] = []
	for y in range(-4, 5):
		for x in range(-5, 6):
			var cell := miner.cell() + Vector2i(x, y)
			if model.breakable(cell) and absi(x) + absi(y) > 1:
				options.append(cell)
				if model.kind_at(cell) in [Model.GAS, Model.LOOSE, Model.EMBER]:
					bad.append(cell)
	if options.is_empty():
		return
	var chosen: Vector2i = bad[randi_range(0, bad.size() - 1)] if not bad.is_empty() and randf() < 0.45 else options[randi_range(0, options.size() - 1)]
	if kevin:
		kevin.set_meta("goal", Vector2(chosen))
	model.damage(chosen, 9999.0 * model.scale, "kevin")
	fx.label(chosen, "oups.", Color("ffd45e"))
	if randf() < 0.5:
		radio("kevin")


## Une phrase dans l'interphone. Chaque sujet a son sac de répliques : aucune ne revient avant que toutes soient passées.
func radio(topic: String, force: bool = false) -> void:
	if not Story.BARKS.has(topic) or (_radio_wait > 0.0 and not force) or over:
		return
	for attempt in range(4):
		var bag: Array = _bags.get(topic, [])
		if bag.is_empty():
			bag = Story.BARKS[topic].duplicate()
			bag.shuffle()
		var line: String = bag.pop_back()
		_bags[topic] = bag
		var who: String = SPEAKERS.get(line.substr(0, 1), "chef")
		# On ne parle pas avec quelqu'un qu'on n'a pas encore rencontré.
		var progress := chapter * Data.STEPS + step
		if who == "kevin" and progress < 3 or who == "mamie" and progress < 7:
			continue
		hud.radio(who, line.substr(2))
		_radio_wait = 15.0
		return


# --- Réactions de la mine -----------------------------------------------------

func _connect() -> void:
	model.block_hit.connect(_on_hit)
	model.block_broken.connect(_on_broken)
	model.geode_hit.connect(_on_geode_hit)
	model.blast.connect(_on_blast)
	model.gas_released.connect(func(cell: Vector2i):
		sfx.play("hiss", 0.5 * _near(cell))
		fx.label(cell, "pschhh…", Color("b8e84a"), true)
		fx.burst(cell, Color("a5d83a"), 22, 2.0, 0.2)
		jarder_says("gas")
		radio("gaz"))
	model.rock_landed.connect(func(cell: Vector2i):
		sfx.play("crumble", 0.45 * _near(cell), 1.2)
		fx.burst(Vector2(cell) + Vector2(0, 0.4), Data.stratum(cell.y).color, 8, 3.0)
		if absi(cell.x - Model.SHAFT) <= 1 and cell.y <= model.lift_row:
			model.clear_cell(cell)
		for geode in geodes:
			if geode.state == Geode.LOOSE and geode._cell(geode.pos) == cell:
				model.clear_cell(cell)
				geode.hurt(0.2))
	pick.shard.connect(func(from: Vector2i, to: Vector2i):
		fx.streak(from, to, Color("7ce8e0"))
		sfx.play("shard", 0.22, 1.0, 0.2))
	pick.echo.connect(func(cell: Vector2i, stone: String):
		fx.streak(miner.pos, cell, Data.STONES[stone].color)
		if stone == "trilobite":
			pet.set_meta("goal", Vector2(cell))
		else:
			sfx.play("echo", 0.25))
	pick.gold_bonus.connect(func(cell: Vector2i, amount: int, jackpot: bool):
		gold += amount
		if jackpot:
			sfx.play("jackpot", 0.6)
			fx.label(cell, "JACKPOT +%s" % Data.money(amount), Data.GOLD, true)
			fx.burst(cell, Data.GOLD, 30, 6.0)
			notify("jackpot"))
	pick.cave_in.connect(func(cell: Vector2i):
		hud.toast("Jarder s'est trompé.", Data.HOT)
		sfx.play("crumble", 0.7)
		loosen_around(cell, 4, 7))
	pick.marked.connect(func(cell: Vector2i): fx.label(cell, "là !", Color("b6ea7c")))
	pick.special.connect(func(cell: Vector2i, word: String):
		if word == "prout":
			sfx.play("prout", 0.4 * _near(cell), 1.3)
		else:
			fx.label(cell, word, Data.GOLD, true)
			sfx.play("zap", 0.35))
	miner.landed.connect(func(speed: float):
		sfx.play("land", clampf(speed / 18.0, 0.15, 0.8))
		if speed > Miner.HURT_SPEED and not miner.floaty and not has_carried("perche"):
			hurt(1, Vector2.ZERO, "chute")
			fx.label(miner.pos, "Aïe.", Data.HOT))
	miner.jumped.connect(func(): sfx.play("jump", 0.22))
	miner.stepped.connect(func(): sfx.play("ice" if miner.ground == Model.ICE else ("splat" if miner.ground == Model.SLIME else "step"), 0.2 if miner.ground != Model.SLIME else 0.12, 1.0, 0.12))
	miner.bounced.connect(func():
		sfx.play("boing", 0.5)
		fx.burst(miner.pos + Vector2(0, 0.5), Color("e85a9a"), 8, 3.0, 0.1))


func _near(at: Vector2) -> float:
	return clampf(1.15 - miner.pos.distance_to(at) / 15.0, 0.0, 1.0)


func _on_hit(cell: Vector2i, source: String) -> void:
	if source == "pioche" or source == "miroir" or source == "echo":
		var kind := model.kind_at(cell)
		var sound: String = { Model.ICE: "ice", Model.SLIME: "splat", Model.SHROOM: "boing", Model.GLITCH: "glitch", Model.BETON: "clonk" }.get(kind, "pick")
		sfx.play(sound, 0.4 if sound == "pick" else 0.25, lerpf(1.1, 0.82, cell.y / 80.0))
		fx.burst(cell, Data.stratum(cell.y).color, 4, 3.0, 0.1)
	elif source == "feu":
		sfx.play("fire", 0.14 * _near(cell), 1.0, 0.2, 0.25)


func _on_broken(cell: Vector2i, kind: int, source: String) -> void:
	stats.blocks += 1
	var level := _near(cell)
	if level > 0.0:
		sfx.play("break", 0.45 * level)
		fx.burst(cell, Data.stratum(cell.y).color, 9 if source != "dragon" else 5)
	if source == "pioche":
		fx.shake(0.08)
		add_noise(1.3)
		for geode in carried:
			if geode.id == "oeuf" and geode.soothed <= 0.0:
				geode.heat += 2.6
	var worth: int = Data.stratum(cell.y).gold
	match kind:
		Model.ORE:
			_spill(cell, roundi((2 + randi_range(0, 1)) * (1.0 + 0.5 * pick.count("pyrite"))), worth)
		Model.EMBER:
			_spill(cell, 1, worth)
			fx.flash(cell, Color("ff6a2a"), 3.0, 4.0)
		Model.CRATE:
			_spill(cell, 6, worth * 2)
			sfx.play("crate", 0.6 * level)
			if randf() < 0.45:
				var id: String = ["dynamite", "sandwich", "cafe", "fusee"][randi_range(0, 3)]
				items[id] = items.get(id, 0) + 1
				used[id] = used.get(id, 0) - 1
				hud.toast("Dans le carton : %s !" % Data.ITEMS[id].name.to_lower(), Data.MINT)
		Model.GLITCH:
			_glitch_block(cell, worth)
		_:
			if randf() < 0.06:
				_spill(cell, 1, maxi(1, worth - 2))


## Un bloc à texture manquante : on ne sait jamais ce qu'il fait. Le développeur non plus.
func _glitch_block(cell: Vector2i, worth: int) -> void:
	sfx.play("glitch", 0.5 * _near(cell))
	match randi_range(0, 4):
		0:
			_spill(cell, 7, worth)
			fx.label(cell, "gold += 7", Color("ff9aff"))
		1:
			model.fuses.append({ "cell": cell, "time": 0.6, "radius": 1.8, "power": 4.0, "kind": "grisou" })
			fx.label(cell, "throw Boum()", Color("ff9aff"))
		2:
			for side in Model.SIDES:
				if model.kind_at(cell + side) == Model.EMPTY and cell.y + side.y > 1 and absi(cell.x + side.x - Model.SHAFT) > 1:
					model._put(cell + side, Model.GLITCH)
					model.changed.emit(cell + side)
			fx.label(cell, "copier-coller", Color("ff9aff"))
		3:
			time_left += 5.0
			fx.label(cell, "chrono += 5", Color("ff9aff"), true)
		_:
			fx.label(cell, "null", Color("ff9aff"))


func _on_geode_hit(cell: Vector2i, source: String) -> void:
	for geode in geodes:
		if geode.state == Geode.EMBEDDED and geode.home == cell:
			geode.hurt(0.16 if source == "pioche" else 0.1)
			sfx.play("crack", 0.4, 1.3)
			fx.burst(cell, geode.info().light, 8)
			fx.label(cell, "%d %%" % roundi(geode.health * 100.0), Data.HOT)
			if source == "pioche":
				say(geode, geode._pick(geode.info().hurt))


func _on_blast(cell: Vector2i, radius: float, kind: String) -> void:
	var color: Color = { "grisou": Color("d8f05a"), "vapeur": Color("d8f4ff"), "rot": Color("c79aff"), "prout": Color("c8d050"), "dynamite": Color("ffb04a") }.get(kind, Color.WHITE)
	var level := maxf(0.15, _near(cell))
	var big := kind == "grisou" or kind == "dynamite"
	fx.flash(cell, color, 5.0 + radius * 2.0, radius * 3.2)
	fx.burst(cell, color, roundi(10 + radius * 9), 5.0 + radius, 0.2)
	fx.shake(0.16 * radius * level)
	if kind != "rot":
		sfx.play("boom" if big else ("prout" if kind == "prout" else "steam"), (0.7 if big else 0.4) * level, 1.0 if kind != "prout" else 0.7, 0.1, 0.07)
		add_noise(9.0 if big else 1.2)
		notify("boum")
	var offset: Vector2 = miner.pos - Vector2(cell)
	if kind == "rot" or offset.length() > radius + 0.45:
		return
	var push := (offset.normalized() if offset.length() > 0.05 else Vector2.UP) * (8.0 if big else 4.0)
	if pick.count("alu") > 0:
		miner.vel += push * 0.5
		fx.label(miner.pos, "ILS ne m'auront pas", Color("d0e0d0"))
	elif big or kind == "prout" or (randf() < 0.06 and not pick.steaming):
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
			haul.append({ "id": geode.id, "value": geode.value(), "claimed": geode.claimed(), "health": geode.health, "row": geode.home.y })
	stats.lost = carried.size()
	stats.cause = cause
	if reason == "oublie":
		radio("oubli", true)
	finished.emit({ "reason": reason, "gold": gold, "geodes": haul, "stats": stats, "elapsed": elapsed, "found": found, "used": used, "seized": seized })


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
	lamp_front = _light(site.lamp, 7.0)
	lamp_deep = _light(site.lamp.darkened(0.1), 9.0)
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
	if twist == "kevin":
		_build_kevin()
	environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = site.back
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = site.ambient
	environment.ambient_light_energy = 0.2
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.15
	environment.glow_enabled = true
	environment.glow_intensity = 0.75
	environment.glow_bloom = 0.08
	environment.ssao_enabled = true
	environment.ssao_radius = 0.6
	environment.ssao_intensity = 1.6
	if site.id in ["egouts", "jardin", "fournaise", "vide"]:
		environment.fog_enabled = true
		environment.fog_light_color = site.ambient.darkened(0.55)
		environment.fog_density = 0.012
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	sfx.loop("amb_" + site.id, 0.45)
	sfx.music(site.music, 0.4)


func _build_kevin() -> void:
	kevin = Node3D.new()
	add_child(kevin)
	Shapes.pill(kevin, 0.16, 0.4, Vector3(0, -0.1, 0), Shapes.material(Color("4ac8e0")))
	Shapes.ball(kevin, 0.17, Vector3(0, 0.17, 0), Shapes.material(Color("ffd8b8"), 0.7))
	var cap := SphereMesh.new()
	cap.radius = 0.19
	cap.height = 0.19
	cap.is_hemisphere = true
	Shapes.piece(kevin, cap, Vector3(0, 0.22, 0), Shapes.material(Color("e8b84a")))
	Shapes.box(kevin, Vector3(0.2, 0.03, 0.16), Vector3(0.12, 0.23, 0.1), Shapes.material(Color("e8b84a")))
	for x: float in [-0.06, 0.06]:
		Shapes.ball(kevin, 0.03, Vector3(x, 0.18, 0.15), Shapes.material(Color("2a1a30")))
	var tag := Label3D.new()
	tag.text = "Kévin"
	tag.font_size = 44
	tag.pixel_size = 0.004
	tag.outline_size = 12
	tag.modulate = Color("ffd45e")
	tag.position = Vector3(0, 0.6, 0)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	kevin.add_child(tag)
	Shapes.on_stage(kevin)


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
	paint.set_shader_parameter("low", Vector3(site.sky[0].r, site.sky[0].g, site.sky[0].b))
	paint.set_shader_parameter("high", Vector3(site.sky[1].r, site.sky[1].g, site.sky[1].b))
	paint.set_shader_parameter("style", Data.BIOMES.find(site))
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
	Shapes.box(self, Vector3(5.4, 1.3, 0.1), Vector3(Model.SHAFT - 7.0, 2.3, -0.9), Shapes.material(Color("6b4630")))
	for x: float in [-2.2, 2.2]:
		Shapes.box(self, Vector3(0.14, 2.4, 0.14), Vector3(Model.SHAFT - 7.0 + x, 1.1, -1.0), Shapes.material(Color("553524")))
	var sign_text := Label3D.new()
	sign_text.text = "GRAVATS & FILS\n%s\n« %s »" % [site.name, site.title]
	sign_text.font_size = 44
	sign_text.pixel_size = 0.0062
	sign_text.outline_size = 0
	sign_text.modulate = Color("ffe3bd")
	sign_text.position = Vector3(Model.SHAFT - 7.0, 2.3, -0.83)
	add_child(sign_text)
	_build_props()
	var moon := DirectionalLight3D.new()
	moon.light_color = site.ambient.lerp(Color("9aa7ff"), 0.5)
	moon.light_energy = 0.12
	moon.light_cull_mask = 1
	moon.rotation_degrees = Vector3(-35, 25, 0)
	add_child(moon)


## Un peu de décor à la surface, différent sur chaque site.
func _build_props() -> void:
	var base := Vector3(Model.SHAFT + 6.0, 0.5, -1.2)
	match site.id:
		"egouts":
			for i in range(3):
				var pipe := CylinderMesh.new()
				pipe.top_radius = 0.5
				pipe.bottom_radius = 0.5
				pipe.height = 3.0 + i
				Shapes.piece(self, pipe, base + Vector3(i * 2.2, 1.2 + i * 0.5, -0.5), Shapes.material(Color("5f8f7a"), 0.5, 0.0, 0.5)).rotation.z = PI / 2.0 if i == 1 else 0.0
			Shapes.box(self, Vector3(1.4, 0.1, 1.4), base + Vector3(-1.5, 0.05, 0.8), Shapes.material(Color("3a4038"), 0.4, 0.0, 0.7))
		"fournaise":
			var cone := CylinderMesh.new()
			cone.top_radius = 1.2
			cone.bottom_radius = 5.0
			cone.height = 6.0
			Shapes.piece(self, cone, base + Vector3(4.0, 2.5, -5.0), Shapes.material(Color("3a2020")))
			Shapes.ball(self, 1.1, base + Vector3(4.0, 5.6, -5.0), Shapes.material(Color("ff6a2a"), 0.4, 2.5))
		"glace":
			for i in range(5):
				var spike := CylinderMesh.new()
				spike.top_radius = 0.0
				spike.bottom_radius = 0.5 + (i % 2) * 0.3
				spike.height = 2.0 + (i % 3)
				Shapes.piece(self, spike, base + Vector3(i * 1.5 - 1.0, spike.height * 0.5 - 0.5, -0.4 * (i % 2)), Shapes.material(Color("b8e0f8"), 0.1, 0.15))
			Shapes.ball(self, 0.7, base + Vector3(-9.5, 0.2, 1.0), Shapes.material(Color.WHITE, 0.6))
			Shapes.ball(self, 0.5, base + Vector3(-9.5, 1.1, 1.0), Shapes.material(Color.WHITE, 0.6))
		"jardin":
			for i in range(4):
				var cap := SphereMesh.new()
				cap.radius = 0.9 + (i % 2) * 0.5
				cap.height = cap.radius
				cap.is_hemisphere = true
				Shapes.pill(self, 0.25, 2.0 + i * 0.5, base + Vector3(i * 2.0, 0.6 + i * 0.25, -0.5), Shapes.material(Color("f0e8d8")))
				Shapes.piece(self, cap, base + Vector3(i * 2.0, 1.6 + i * 0.5, -0.5), Shapes.material([Color("e85a9a"), Color("9a7ad8"), Color("5fc88a"), Color("e8b84a")][i], 0.5, 0.3))
		"bug":
			var pink := Shapes.material(Color("ff00dc"), 0.9, 0.5)
			var black := Shapes.material(Color("0a0a0a"), 0.9)
			for i in range(12):
				Shapes.box(self, Vector3.ONE, base + Vector3(i % 4, floorf(i / 4.0), -1.0), pink if (i + int(i / 4.0)) % 2 == 0 else black)
			var todo := Label3D.new()
			todo.text = "TODO : décor"
			todo.font_size = 56
			todo.pixel_size = 0.006
			todo.modulate = Color.WHITE
			todo.position = base + Vector3(1.5, 4.0, -0.4)
			add_child(todo)
		"vide":
			for i in range(6):
				Shapes.ball(self, 0.3 + (i % 3) * 0.25, base + Vector3(i * 2.0 - 12.0, 3.0 + sin(i * 2.0) * 2.0, -3.0), Shapes.material([Color("8a4a9a"), Color("4a8ab0"), Color("e0d8ff")][i % 3], 0.4, 0.8))
		"siege":
			Shapes.box(self, Vector3(6.0, 9.0, 3.0), base + Vector3(2.5, 4.0, -4.0), Shapes.material(Color("3a4a5a"), 0.3, 0.0, 0.4))
			for i in range(15):
				Shapes.box(self, Vector3(0.8, 0.9, 0.1), base + Vector3(0.6 + (i % 3) * 1.9, 1.0 + floorf(i / 3.0) * 1.7, -2.45), Shapes.material(Color("ffe9a0"), 0.3, 1.2 if i % 4 != 1 else 0.0))
		_:
			Shapes.box(self, Vector3(1.6, 1.0, 1.0), base + Vector3(0.0, 0.5, 0.2), Shapes.material(Color("6b4630")))
			Shapes.box(self, Vector3(1.2, 0.7, 0.8), base + Vector3(1.6, 0.35, 0.1), Shapes.material(Color("7a5236")))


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
	var use := ""
	for id: String in Data.ITEMS:
		if Data.ITEMS[id].key != "" and _queued.has(Data.ITEMS[id].key):
			use = id
	var result := {
		"move": move, "aim": aim, "mine": Input.is_action_pressed("creuser"), "tap": _tap,
		"jump": _queued.has("sauter"), "grab": _queued.has("prendre"), "pat": _queued.has("tapoter"), "whistle": _queued.has("siffler"), "use": use,
	}
	_tap = false
	_queued.clear()
	return result


func mouse_world() -> Vector2:
	var point := get_viewport().get_mouse_position()
	var origin := camera.project_ray_origin(point)
	var ray := camera.project_ray_normal(point)
	if absf(ray.z) < 0.001:
		return miner.pos + Vector2(miner.facing, 0)
	var hit := origin + ray * ((0.4 - origin.z) / ray.z)
	return Vector2(hit.x, -hit.y)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse_time = elapsed
	if event.is_action_pressed("creuser"):
		_tap = true
	for action: String in ["sauter", "prendre", "tapoter", "siffler", "objet1", "objet2", "objet3", "objet4"]:
		if InputMap.has_action(action) and event.is_action_pressed(action):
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
	for shot in shots:
		shot.node.position = Vector3(shot.pos.x, -shot.pos.y, 0.7)
		shot.node.rotation.z = shot.age * (6.0 if shot.kind == "spore" else 1.5)
	for index: int in opened:
		var node: Variant = opened[index]
		if node != null and is_instance_valid(node) and "look_at_point" in node:
			node.look_at_point = Vector3(miner.pos.x, -miner.pos.y, 0.3)
	_animate_lights(delta)
	cage_node.position = Vector3(Model.SHAFT, -cage, 0)
	cage_node.rotation.z = sin(elapsed * 2.0) * 0.004
	sfx.loop("lift", clampf(absf(cage_speed) / 9.0, 0.0, 1.0) * 0.26 * _near(Vector2(Model.SHAFT, cage)))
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
	if kevin:
		var goal: Vector2 = kevin.get_meta("goal", miner.pos)
		if goal.distance_to(miner.pos) > 6.5 or _kevin_wait < 3.0:
			goal = miner.pos + Vector2(-miner.facing * 1.3, 0.0)
		kevin.position = kevin.position.lerp(Vector3(goal.x, -goal.y + absf(sin(elapsed * 7.0)) * 0.12, 0.5), minf(1.0, delta * 3.0))
		kevin.rotation.z = sin(elapsed * 5.0) * 0.15
		kevin.visible = miner.pos.y > 1.0


## La caméra ne reste pas sagement de face : elle tourne autour du puits en ascenseur,
## plonge vers les vitrines secrètes, recule quand la mine tremble et tangue quand on voit flou.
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
	var turn := Vector3(0, clampf(-miner.vel.x * 0.006, -0.03, 0.03), 0)
	if in_room >= 0:
		# Dans une salle secrète : on s'approche et on regarde par la fenêtre.
		var center: Vector2i = model.rooms[in_room]
		focus = Vector3(lerpf(miner.pos.x, center.x, 0.7), -center.y + 0.6, 9.2 if _room_time > 0.0 else 10.6)
		turn = Vector3(0.02, (miner.pos.x - center.x) * -0.035, 0)
	elif miner.riding and absf(cage_speed) > 3.0:
		# En ascenseur : la caméra passe de trois quarts, on voit la profondeur du puits.
		focus += Vector3(4.6, -signf(cage_speed) * 1.2, -1.6)
		turn = Vector3(signf(cage_speed) * 0.05, 0.3, 0)
	elif quake > 0.0:
		focus.z += 2.2
	camera.position = camera.position.lerp(focus, 1.0 - exp(-delta * (3.2 if in_room >= 0 or miner.riding else 6.5)))
	if dizzy > 0.0:
		turn.z = sin(elapsed * 2.3) * 0.12 * minf(1.0, dizzy)
	camera.rotation = camera.rotation.lerp(turn, 1.0 - exp(-delta * 3.0))
	camera.fov = lerpf(camera.fov, 36.0 + (5.0 if caffeine > 0.0 else 0.0) + (4.0 if _warned > 0 and not leaving else 0.0), minf(1.0, delta * 3.0))
	var shake := fx.trauma * fx.trauma
	camera.h_offset = randf_range(-1.0, 1.0) * shake * 0.45
	camera.v_offset = randf_range(-1.0, 1.0) * shake * 0.45
