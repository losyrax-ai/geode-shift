extends Node3D
## La Grignote : elle traverse la roche, vole une géode et s'enfuit pour la manger.

const Shapes = preload("res://shapes.gd")
const Geode = preload("res://geode.gd")

var pos := Vector2.ZERO
var hp := 2.0
var loot: Node3D
var away := Vector2.ZERO
var dead := false
var _eat := 0.0
var _daze := 0.0
var _life := 0.0
var _time := 0.0
var _legs: Array[MeshInstance3D] = []
var body: Node3D


func setup(at: Vector2, toughness: float) -> void:
	pos = at
	hp = toughness
	body = Node3D.new()
	add_child(body)
	var shell := Shapes.material(Color("7a3f8f"), 0.3, 0.1)
	var dark := Shapes.material(Color("2a1233"))
	Shapes.ball(body, 0.3, Vector3.ZERO, shell, 0.42)
	Shapes.ball(body, 0.06, Vector3(-0.1, 0.12, 0.2), Shapes.material(Color("ff9ad5"), 0.4, 0.6))
	for x: float in [-0.11, 0.11]:
		Shapes.ball(body, 0.09, Vector3(x, 0.12, 0.2), Shapes.material(Color.WHITE, 0.3, 0.5))
		Shapes.ball(body, 0.05, Vector3(x * 0.9, 0.12, 0.27), dark)
	for i in range(4):
		var tooth := Shapes.box(body, Vector3(0.05, 0.08, 0.03), Vector3((i - 1.5) * 0.07, -0.07, 0.25), Shapes.material(Color.WHITE))
		tooth.rotation.z = (i % 2) * 0.2
	for i in range(6):
		_legs.append(Shapes.box(body, Vector3(0.05, 0.2, 0.05), Vector3((i % 3 - 1) * 0.2, -0.18, 0.12 if i < 3 else -0.12), dark))
	Shapes.on_stage(self)


func hit(power: float) -> bool:
	hp -= power
	_daze = 0.35
	dead = hp <= 0.0
	return dead


func tick(dt: float, shift: Node) -> void:
	_life += dt
	_daze = maxf(0.0, _daze - dt)
	if _daze > 0.0:
		return
	var inside: bool = shift.model.solid(Vector2i(floori(pos.x + 0.5), floori(pos.y + 0.5)))
	var speed := 1.9 if inside else 3.1
	if loot:
		if not is_instance_valid(loot):
			loot = null
			return
		if away == Vector2.ZERO:
			away = (pos - shift.miner.pos).normalized()
			if away == Vector2.ZERO:
				away = Vector2.RIGHT
		pos += away * speed * 0.85 * dt
		loot.pos = pos + Vector2(0, -0.45)
		_eat += dt
		if _eat > 8.0:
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
		return
	pos += (target.pos - pos).limit_length(1.0) * speed * dt
	if best < 0.55:
		if target.state == Geode.CARRIED:
			shift.bump_pack(self)
			_daze = 0.7
		else:
			loot = target
			target.state = Geode.STOLEN
			shift.stolen(self)


func animate(delta: float, shift: Node) -> void:
	_time += delta
	position = Vector3(pos.x, -pos.y, 0.72)
	body.rotation.z = sin(_time * 15.0) * 0.12
	body.rotation.y = clampf((shift.miner.pos.x - pos.x) * 0.2, -0.6, 0.6)
	body.scale = Vector3.ONE * (1.0 + _daze * 0.9)
	for i in range(_legs.size()):
		_legs[i].rotation.z = sin(_time * 24.0 + i * 1.8) * 0.6
