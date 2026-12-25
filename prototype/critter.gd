extends Node3D
## Les bestioles de la mine. Quatre façons d'être pénible :
## voleur (part avec une géode), fonceur (te rentre dedans), tireur (reste loin et crache), diviseur (se coupe en deux).

const Data = preload("res://data.gd")
const Shapes = preload("res://shapes.gd")
const Geode = preload("res://geode.gd")

var kind := "grignote"
var info: Dictionary = { }
var pos := Vector2.ZERO
var hp := 2.0
var loot: Node3D
var away := Vector2.ZERO
var dead := false
var small := false
var slowed := 1.0 # les Grignotes bourrées du pot de départ

var _eat := 0.0
var _daze := 0.0
var _life := 0.0
var _time := randf() * 9.0
var _act := 2.0
var _flee := 0.0
var _legs: Array[MeshInstance3D] = []
var _wings: Array[MeshInstance3D] = []
var body: Node3D


func setup(critter_kind: String, at: Vector2, toughness: float, is_small: bool = false) -> void:
	kind = critter_kind if Data.CRITTERS.has(critter_kind) else "grignote"
	info = Data.CRITTERS[kind]
	pos = at
	small = is_small
	hp = toughness * (0.5 if small else 1.0)
	_act = randf_range(1.5, 3.0)
	body = Node3D.new()
	add_child(body)
	_build()
	if small:
		body.scale = Vector3.ONE * 0.62
	Shapes.on_stage(self)


func hit(power: float) -> bool:
	hp -= power
	_daze = 0.35
	dead = hp <= 0.0
	return dead


func mode() -> String:
	return info.mode


func tick(dt: float, shift: Node) -> void:
	_life += dt
	_daze = maxf(0.0, _daze - dt)
	if _daze > 0.0:
		return
	if _life > 55.0 and loot == null:
		dead = true
		hp = maxf(hp, 0.01)
		return
	match info.mode:
		"voleur":
			_tick_thief(dt, shift)
		"fonceur":
			_tick_rusher(dt, shift)
		"tireur":
			_tick_shooter(dt, shift)
		"diviseur":
			_tick_blob(dt, shift)


func _inside(shift: Node) -> bool:
	return shift.model.solid(Vector2i(floori(pos.x + 0.5), floori(pos.y + 0.5)))


## Celles qui ne creusent pas se faufilent quand même dans la roche, au ralenti : aucune ne reste coincée.
func _speed(shift: Node) -> float:
	var base: float = info.speed * slowed
	if not _inside(shift):
		return base
	return base * (0.62 if info.digs else 0.3)


func _toward(target: Vector2, dt: float, shift: Node, factor: float = 1.0) -> void:
	pos += (target - pos).limit_length(1.0) * _speed(shift) * factor * dt
	pos = pos.clamp(Vector2(1.5, 1.0), Vector2(43.0, 82.0))


func _tick_thief(dt: float, shift: Node) -> void:
	if loot:
		if not is_instance_valid(loot):
			loot = null
			return
		if away == Vector2.ZERO:
			away = (pos - shift.miner.pos).normalized()
			if away == Vector2.ZERO:
				away = Vector2.RIGHT
		pos += away * _speed(shift) * 0.85 * dt
		pos = pos.clamp(Vector2(1.5, 1.0), Vector2(43.0, 82.0))
		loot.pos = pos + Vector2(0, -0.45)
		_eat += dt
		if _eat > (8.0 if kind != "huissier" else 11.0):
			shift.eaten(self)
		return
	var target: Node3D = null
	var best := INF
	for geode in shift.geodes:
		if geode.state == Geode.LOOSE or geode.state == Geode.CARRIED:
			var distance: float = pos.distance_to(geode.pos)
			if distance < best:
				best = distance
				target = geode
	if target == null:
		pos += Vector2(sin(_life * 0.9), cos(_life * 0.7)) * dt
		if _life > 14.0:
			dead = true
			hp = maxf(hp, 0.01)
		return
	_toward(target.pos, dt, shift)
	if best < 0.55:
		if target.state == Geode.CARRIED and kind != "huissier":
			shift.bump_pack(self)
			_daze = 0.7
		elif not shift.in_cage():
			if target.state == Geode.CARRIED:
				shift.carried.erase(target)
			loot = target
			target.state = Geode.STOLEN
			shift.stolen(self)


func _tick_rusher(dt: float, shift: Node) -> void:
	var miner_pos: Vector2 = shift.miner.pos
	_flee = maxf(0.0, _flee - dt)
	_act -= dt
	if kind == "bogue" and _act <= 0.0:
		_act = randf_range(2.0, 3.2)
		pos = miner_pos + Vector2.from_angle(randf() * TAU) * randf_range(2.5, 4.5)
		pos = pos.clamp(Vector2(1.5, 1.0), Vector2(43.0, 82.0))
		shift.glitch_at(pos)
		return
	if _flee > 0.0:
		_toward(pos + (pos - miner_pos).normalized() * 3.0, dt, shift)
		return
	_toward(miner_pos, dt, shift)
	if kind == "braisillon":
		var cell := Vector2i(floori(pos.x + 0.5), floori(pos.y + 0.5))
		if shift.model.water_at(cell) > 0.3:
			shift.doused(self)
			dead = true
			return
		if _act <= 0.0:
			_act = 0.5
			for side: Vector2i in [Vector2i.ZERO, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				shift.model.ignite(cell + side, 2.2)
	if pos.distance_to(miner_pos) < 0.6 and not shift.in_cage():
		_flee = 1.8
		_daze = 0.25
		match kind:
			"braisillon":
				shift.hurt(1, (miner_pos - pos).normalized() * 5.0, "bestiole")
			"pipistrelle":
				shift.rob(self)
			"bogue":
				shift.warp_miner(self)


func _tick_shooter(dt: float, shift: Node) -> void:
	var miner_pos: Vector2 = shift.miner.pos
	var distance := pos.distance_to(miner_pos)
	if info.speed > 0.0 and distance > 4.5:
		_toward(miner_pos, dt, shift)
	_act -= dt
	if _act <= 0.0 and distance < 9.0 and not shift.in_cage():
		_act = 2.8 if kind == "champi" else 3.6
		shift.shoot(self, (miner_pos + Vector2(0, -0.2) - pos).normalized(), "spore" if kind == "champi" else "reunion")


func _tick_blob(dt: float, shift: Node) -> void:
	var miner_pos: Vector2 = shift.miner.pos
	_flee = maxf(0.0, _flee - dt)
	if _flee > 0.0:
		return
	_toward(miner_pos, dt, shift, 1.5 if small else 1.0)
	if pos.distance_to(miner_pos) < 0.6 and not shift.in_cage():
		_flee = 2.2
		shift.slime(self)


# --- Image ----------------------------------------------------------------------------

func _build() -> void:
	var color: Color = info.color
	var shell := Shapes.material(color, 0.3, 0.1)
	var dark := Shapes.material(Color("2a1233"))
	var white := Shapes.material(Color.WHITE, 0.3, 0.5)
	match kind:
		"huissier":
			Shapes.box(body, Vector3(0.36, 0.46, 0.26), Vector3(0, -0.05, 0), shell)
			Shapes.ball(body, 0.15, Vector3(0, 0.3, 0), Shapes.material(Color("e0c8b8"), 0.6))
			Shapes.box(body, Vector3(0.06, 0.2, 0.03), Vector3(0, 0.0, 0.14), Shapes.material(Color("b02a2a")))
			Shapes.box(body, Vector3(0.3, 0.2, 0.08), Vector3(0.3, -0.16, 0.1), Shapes.material(Color("5a3a22"), 0.5))
			Shapes.box(body, Vector3(0.34, 0.03, 0.34), Vector3(0, 0.42, 0), dark)
			Shapes.box(body, Vector3(0.2, 0.16, 0.2), Vector3(0, 0.5, 0), dark)
			_eyes(Vector3(0, 0.31, 0.12), 0.045, white, dark)
		"residu":
			var mud := Shapes.material(color, 0.15, 0.05)
			Shapes.ball(body, 0.34, Vector3.ZERO, mud, 0.44)
			Shapes.ball(body, 0.18, Vector3(-0.22, -0.1, 0.05), mud, 0.2)
			Shapes.ball(body, 0.15, Vector3(0.25, -0.12, 0.0), mud, 0.18)
			Shapes.ball(body, 0.1, Vector3(-0.1, 0.12, 0.24), white)
			Shapes.ball(body, 0.05, Vector3(-0.1, 0.12, 0.31), dark)
			Shapes.ball(body, 0.07, Vector3(0.12, 0.04, 0.27), white)
			Shapes.ball(body, 0.035, Vector3(0.12, 0.04, 0.32), dark)
		"braisillon":
			var hot := Shapes.material(color, 0.4, 1.4)
			Shapes.ball(body, 0.26, Vector3.ZERO, hot)
			for side: float in [-1.0, 1.0]:
				var horn := CylinderMesh.new()
				horn.top_radius = 0.0
				horn.bottom_radius = 0.06
				horn.height = 0.2
				Shapes.piece(body, horn, Vector3(side * 0.14, 0.27, 0), dark).rotation.z = -side * 0.4
			_eyes(Vector3(0, 0.05, 0.2), 0.07, Shapes.material(Color("fff2a0"), 0.3, 1.5), dark)
			var glow := OmniLight3D.new()
			glow.light_color = color
			glow.omni_range = 2.6
			glow.light_energy = 0.9
			glow.light_cull_mask = 1
			body.add_child(glow)
		"pipistrelle":
			Shapes.ball(body, 0.2, Vector3.ZERO, shell)
			for side: float in [-1.0, 1.0]:
				_wings.append(Shapes.box(body, Vector3(0.34, 0.03, 0.2), Vector3(side * 0.3, 0.05, 0), Shapes.material(color.darkened(0.3))))
				Shapes.box(body, Vector3(0.06, 0.14, 0.03), Vector3(side * 0.1, 0.22, 0), shell)
			_eyes(Vector3(0, 0.04, 0.16), 0.06, white, dark)
		"champi":
			Shapes.pill(body, 0.12, 0.36, Vector3(0, -0.15, 0), Shapes.material(Color("f0e8d8"), 0.6))
			var cap := SphereMesh.new()
			cap.radius = 0.36
			cap.height = 0.34
			cap.is_hemisphere = true
			Shapes.piece(body, cap, Vector3(0, 0.02, 0), shell)
			for spot: Vector3 in [Vector3(-0.16, 0.22, 0.18), Vector3(0.14, 0.26, 0.14), Vector3(0.02, 0.14, 0.3)]:
				Shapes.ball(body, 0.06, spot, white)
			_eyes(Vector3(0, -0.08, 0.11), 0.045, white, dark)
		"bogue":
			var pink := Shapes.material(Color("ff00dc"), 0.9, 0.6)
			var black := Shapes.material(Color("0a0a0a"), 0.9)
			for k in range(8):
				Shapes.box(body, Vector3.ONE * 0.22, Vector3((k % 2) - 0.5, ((k >> 1) % 2) - 0.5, ((k >> 2) % 2) - 0.5) * 0.22, pink if (k % 2 + (k >> 1) % 2 + (k >> 2) % 2) % 2 == 0 else black)
			Shapes.ball(body, 0.11, Vector3(0, 0, 0.24), white)
			Shapes.ball(body, 0.055, Vector3(0, 0, 0.32), dark)
		"manager":
			Shapes.pill(body, 0.17, 0.44, Vector3(0, 0.02, 0), shell)
			Shapes.ball(body, 0.15, Vector3(0, 0.32, 0), Shapes.material(Color("f0c8a8"), 0.6))
			Shapes.box(body, Vector3(0.06, 0.22, 0.03), Vector3(0, 0.04, 0.17), Shapes.material(Color("d8a02a")))
			Shapes.box(body, Vector3(0.42, 0.05, 0.36), Vector3(0, -0.24, 0), dark)
			Shapes.box(body, Vector3(0.05, 0.2, 0.05), Vector3(0, -0.36, 0), dark)
			Shapes.box(body, Vector3(0.36, 0.26, 0.02), Vector3(0.36, 0.12, 0.08), white)
			_eyes(Vector3(0, 0.33, 0.12), 0.04, white, dark)
		_:
			Shapes.ball(body, 0.3, Vector3.ZERO, shell, 0.42)
			Shapes.ball(body, 0.06, Vector3(-0.1, 0.12, 0.2), Shapes.material(Color("ff9ad5"), 0.4, 0.6))
			for x: float in [-0.11, 0.11]:
				Shapes.ball(body, 0.09, Vector3(x, 0.12, 0.2), white)
				Shapes.ball(body, 0.05, Vector3(x * 0.9, 0.12, 0.27), dark)
			for i in range(4):
				var tooth := Shapes.box(body, Vector3(0.05, 0.08, 0.03), Vector3((i - 1.5) * 0.07, -0.07, 0.25), Shapes.material(Color.WHITE))
				tooth.rotation.z = (i % 2) * 0.2
			for i in range(6):
				_legs.append(Shapes.box(body, Vector3(0.05, 0.2, 0.05), Vector3((i % 3 - 1) * 0.2, -0.18, 0.12 if i < 3 else -0.12), dark))


func _eyes(at: Vector3, radius: float, white: Material, dark: Material) -> void:
	for side: float in [-1.0, 1.0]:
		Shapes.ball(body, radius, at + Vector3(side * radius * 1.5, 0, 0), white)
		Shapes.ball(body, radius * 0.55, at + Vector3(side * radius * 1.4, 0, radius * 0.7), dark)


func animate(delta: float, shift: Node) -> void:
	_time += delta
	position = Vector3(pos.x, -pos.y, 0.72)
	var base := 0.62 if small else 1.0
	body.rotation.y = clampf((shift.miner.pos.x - pos.x) * 0.2, -0.6, 0.6)
	body.scale = Vector3.ONE * base * (1.0 + _daze * 0.9)
	match kind:
		"residu":
			body.scale = Vector3(1.0 + sin(_time * 4.0) * 0.12, 1.0 - sin(_time * 4.0) * 0.12, 1.0) * base * (1.0 + _daze * 0.9)
		"pipistrelle":
			body.position.y = sin(_time * 7.0) * 0.08
			for i in range(_wings.size()):
				_wings[i].rotation.z = sin(_time * 26.0) * 0.8 * (1.0 if i == 0 else -1.0)
		"bogue":
			body.position.x = randf_range(-0.1, 0.1) if fmod(_time, 0.9) < 0.07 else 0.0
			body.rotation.z = floorf(_time * 3.0) * PI * 0.5
		"champi":
			body.scale.y *= 1.0 + maxf(0.0, 0.35 - _act) * 0.9
		"manager":
			body.rotation.z = sin(_time * 2.0) * 0.06
		"braisillon":
			body.position.y = absf(sin(_time * 9.0)) * 0.1
		_:
			body.rotation.z = sin(_time * 15.0) * 0.12
	for i in range(_legs.size()):
		_legs[i].rotation.z = sin(_time * 24.0 + i * 1.8) * 0.6
