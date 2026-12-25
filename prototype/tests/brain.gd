extends RefCounted
## Le joueur artificiel : va chercher les géodes, dégage la roche, rentre à l'heure.

const Model = preload("res://mine_model.gd")
const Geode = preload("res://geode.gd")
const Route = preload("res://tests/route.gd")

const DT := 1.0 / 30.0 # le robot réfléchit une image sur deux

var skill := 1
var rng := RandomNumberGenerator.new()
var goal: Node3D
var goal_time := 0.0
var skipped := { }
var stuck := 0.0
var last := Vector2.ZERO
var route: Route
var route_age := 0.0
var steps: Array[Vector2i] = []
var whistle_time := -9.0


func _init(level: int = 1, seed_value: int = 1) -> void:
	skill = level
	rng.seed = seed_value


func think(shift: Node3D) -> Dictionary:
	var miner: Node3D = shift.miner
	var out := { "move": Vector2.ZERO, "aim": Vector2.RIGHT, "mine": false, "tap": false, "jump": false, "grab": false, "pat": false, "whistle": false, "use": "" }
	if shift.helmet_gone > 0.0 or rng.randf() < 0.004:
		out.pat = not shift.carried.is_empty()
	for geode in shift.carried:
		if geode.id == "oeuf" and geode.heat > 70.0 and rng.randf() < 0.05:
			out.pat = true
	for critter in shift.critters:
		if critter.pos.distance_to(miner.pos) < 1.6:
			out.aim = critter.pos - miner.pos
			out.mine = true
			return out
	for fuse: Dictionary in shift.model.fuses:
		if Vector2(fuse.cell).distance_to(miner.pos) < 3.3:
			var away: float = signf(miner.pos.x - fuse.cell.x)
			out.move = Vector2(away if away != 0.0 else 1.0, 0)
			if shift.model.solid(miner.cell() + Vector2i(int(out.move.x), 0)):
				out.move.x *= -1.0
			return out
	var deep: int = shift.model.lift_row
	if shift.elapsed < 9.0 + deep * 0.12 and shift.in_cage() and shift.cage < deep * [0.55, 0.75, 0.9][skill]:
		out.move.y = 1.0
		return out
	# Plus on est loin et profond, plus il faut partir tôt.
	var margin: float = [30.0, 40.0, 32.0][skill] + absf(miner.pos.x - Model.SHAFT) * 0.8 + maxf(0.0, miner.pos.y - deep) * 2.2
	var home: bool = shift.time_left < margin or shift.carried.size() >= shift.capacity()
	if shift.hp <= 1 and int(shift.items.get("sandwich", 0)) > 0 and shift.hp < shift.max_hp:
		out.use = "sandwich"
	elif shift.time_left < 14.0 and not shift.in_cage() and int(shift.items.get("fusee", 0)) > 0:
		out.use = "fusee"
	if home:
		if shift.in_cage():
			if shift.time_left < 45.0:
				out.move.y = -1.0 if miner.riding else 0.0
				if shift.cage <= -0.95 and shift.time_left < 20.0:
					out.grab = true
			return out
		var side := 1 if miner.pos.x > Model.SHAFT else -1
		var row := mini(miner.cell().y, deep)
		var close: bool = absf(miner.pos.x - Model.SHAFT) < 2.7 and miner.cell().y <= deep
		if close and absf(shift.cage - miner.cell().y) < 0.3:
			out.move.x = -side
			return out
		if close:
			if shift.elapsed - whistle_time > 1.5:
				out.whistle = true
				whistle_time = shift.elapsed
			# Dans le puits sans cabine : la rappeler en grimpant au bord.
			if absf(miner.pos.x - Model.SHAFT) < 1.6 and miner.on_floor:
				out.move.x = side
			return out
		return _walk(shift, Vector2(Model.SHAFT + side * 2, row), out)
	if goal == null or not is_instance_valid(goal) or goal.state > Geode.LOOSE or shift.elapsed - goal_time > 45.0:
		if goal != null and is_instance_valid(goal) and goal.state <= Geode.LOOSE:
			skipped[goal] = true
		goal = null
		var best := 1e9
		for geode in shift.geodes:
			if geode.state <= Geode.LOOSE and not skipped.has(geode):
				var distance: float = absf(geode.pos.x - miner.pos.x) + absf(geode.pos.y - miner.pos.y) * 1.3
				if distance < best:
					best = distance
					goal = geode
		goal_time = shift.elapsed
	if goal == null:
		skipped.clear()
		return out
	if goal.pos.distance_to(miner.pos) < 1.7:
		if goal.state == Geode.LOOSE or shift.model.open_sides(goal.home) >= 2:
			out.grab = rng.randf() < 0.1
			out.move = (goal.pos - miner.pos).normalized() if goal.state == Geode.LOOSE else Vector2.ZERO
			return out
		for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var cell: Vector2i = goal.home + side
			if shift.model.breakable(cell) and Vector2(cell).distance_to(miner.pos) < 1.75:
				out.aim = Vector2(cell) - miner.pos
				if shift.find_target(out.aim) == cell:
					out.mine = true
					return out
	return _walk(shift, goal.pos, out)


func _walk(shift: Node3D, to: Vector2, out: Dictionary) -> Dictionary:
	var miner: Node3D = shift.miner
	var here: Vector2i = miner.cell()
	if route == null:
		route = Route.new()
		route.prepare(shift.model)
	route_age -= DT
	if route_age <= 0.0 or steps.is_empty() or not steps.has(here):
		if route_age <= 1.0:
			route_age = 1.6
			steps = route.path(here, Vector2i(roundi(to.x), roundi(to.y)), shift.cage)
	if miner.pos.distance_to(last) > 0.35:
		last = miner.pos
		stuck = 0.0
	stuck += DT
	var at := steps.find(here)
	if at < 0 or at + 1 >= steps.size():
		out.move.x = signf(to.x - miner.pos.x)
		return out
	var next: Vector2i = steps[at + 1]
	var way := next - here
	var model: Model = shift.model
	out.aim = Vector2(next) - miner.pos
	if model.solid(next):
		if way.y < 0 and not miner.on_floor and (model.solid(here + Vector2i.LEFT) != model.solid(here + Vector2i.RIGHT)):
			# Accroché à une paroi sous un plafond : rester collé au mur, sinon on retombe.
			out.move.x = -0.7 if model.solid(here + Vector2i.LEFT) else 0.7
		elif way.x == 0 and absf(miner.pos.x - next.x) > 0.12:
			out.move.x = clampf((next.x - miner.pos.x) * 4.0, -1.0, 1.0)
		var hit: Vector2i = shift.find_target(out.aim)
		if hit.x < 0 or model.breakable(hit):
			out.mine = true
		if way.y < 0:
			out.move.y = -1.0
		if hit.x < 0 and way.y < 0:
			out.jump = true
	elif way.x != 0:
		out.move.x = way.x
		if not miner.on_floor and miner.pos.y > here.y + 0.05 or stuck > 0.5:
			out.move.y = -1.0
			out.jump = rng.randf() < 0.1
	elif way.y > 0:
		out.move.x = clampf((next.x - miner.pos.x) * 5.0, -1.0, 1.0)
	else:
		out.move.y = -1.0
		var left: bool = model.solid(here + Vector2i.LEFT) or not model.solid(here + Vector2i.RIGHT) and model.solid(next + Vector2i.LEFT)
		out.move.x = -0.7 if left else 0.7
		if not model.solid(here + Vector2i.LEFT) and not model.solid(here + Vector2i.RIGHT):
			out.move.x = clampf((next.x + (-0.17 if left else 0.17) - miner.pos.x) * 5.0, -1.0, 1.0)
			out.jump = miner.on_floor
	if stuck > 3.0:
		out.jump = rng.randf() < 0.1
		out.move = Vector2(rng.randf_range(-1, 1), -1)
		if stuck > 4.0:
			stuck = 0.0
			steps.clear()
	return out
