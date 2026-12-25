extends Node3D
## Le mineur : déplacements sur la grille, escalade, nage, et son petit corps animé.

const Model = preload("res://mine_model.gd")
const Shapes = preload("res://shapes.gd")
const Data = preload("res://data.gd")

const HALF := Vector2(0.3, 0.42)
const GRAVITY := 24.0
const FALL_LIMIT := 23.0
const HURT_SPEED := 21.0

signal landed(speed: float)
signal jumped
signal stepped
signal bounced

var pos := Vector2(Model.SHAFT, -1.0)
var vel := Vector2.ZERO
var facing := 1.0
var on_floor := false
var climbing := false
var swimming := false
var riding := false
var agility := 1.0
var stun := 0.0
var swing_time := 0.0
var aim := Vector2.RIGHT
var boost := 1.0 # café, coach : tout va plus vite
var slow := 0.0 # secondes englué
var floaty := false # le Perché : on flotte
var mud_proof := false
var ground := 0 # genre du bloc sous les pieds

var _coyote := 0.0
var _jump_buffer := 0.0
var _stride := 0.0
var _time := 0.0
var _squash := 0.0
var _hurt := 0.0

var body: Node3D
var arm: Node3D
var legs: Array[MeshInstance3D] = []
var helmet: Node3D
var pick_head: StandardMaterial3D


func _ready() -> void:
	body = Node3D.new()
	add_child(body)
	var suit := Shapes.material(Color("2b8a8f"))
	var skin := Shapes.material(Color("ffd2b0"), 0.7)
	var dark := Shapes.material(Color("2a1a30"))
	Shapes.pill(body, 0.19, 0.46, Vector3(0, -0.1, 0), suit)
	Shapes.box(body, Vector3(0.4, 0.07, 0.3), Vector3(0, -0.2, 0), Shapes.material(Color("8a5a3c")))
	Shapes.ball(body, 0.2, Vector3(0, 0.19, 0), skin)
	for x: float in [-0.075, 0.075]:
		Shapes.ball(body, 0.032, Vector3(x, 0.2, 0.185), dark)
	Shapes.ball(body, 0.045, Vector3(0, 0.145, 0.2), Shapes.material(Color("f0a988"), 0.7))
	helmet = Node3D.new()
	helmet.position = Vector3(0, 0.25, 0)
	body.add_child(helmet)
	var shell := Shapes.material(Data.HOT, 0.35)
	var dome := SphereMesh.new()
	dome.radius = 0.23
	dome.height = 0.23
	dome.is_hemisphere = true
	Shapes.piece(helmet, dome, Vector3.ZERO, shell)
	var brim := CylinderMesh.new()
	brim.top_radius = 0.27
	brim.bottom_radius = 0.28
	brim.height = 0.03
	Shapes.piece(helmet, brim, Vector3.ZERO, shell)
	Shapes.ball(helmet, 0.055, Vector3(0, 0.1, 0.21), Shapes.material(Color("fff2c4"), 0.3, 1.6))
	for x: float in [-0.09, 0.09]:
		legs.append(Shapes.box(body, Vector3(0.11, 0.16, 0.14), Vector3(x, -0.36, 0), dark))
	arm = Node3D.new()
	arm.position = Vector3(0.0, -0.03, 0.24)
	add_child(arm)
	Shapes.box(arm, Vector3(0.5, 0.045, 0.045), Vector3(0.3, 0, 0), Shapes.material(Color("8a5a3c")))
	Shapes.ball(arm, 0.07, Vector3(0.1, 0, 0), skin)
	pick_head = Shapes.material(Color("dfeef2"), 0.25, 0.15, 0.4)
	for side: float in [-1.0, 1.0]:
		var blade := Shapes.box(arm, Vector3(0.07, 0.24, 0.06), Vector3(0.52, side * 0.12, 0), pick_head)
		blade.rotation.z = side * 0.42
	Shapes.on_stage(self)


func cell() -> Vector2i:
	return Vector2i(floori(pos.x + 0.5), floori(pos.y + 0.5))


func _blocked(model: Model, at: Vector2) -> bool:
	for y in range(floori(at.y - HALF.y + 0.5), floori(at.y + HALF.y + 0.5) + 1):
		for x in range(floori(at.x - HALF.x + 0.5), floori(at.x + HALF.x + 0.5) + 1):
			if model.solid(Vector2i(x, y)):
				return true
	return false


## "load" va de 0 (léger) à 1 (écrasé). "cage" est la hauteur de l'ascenseur.
func tick(dt: float, move: Vector2, jump: bool, model: Model, weight: float, cage: float) -> void:
	_coyote -= dt
	_jump_buffer = 0.13 if jump else _jump_buffer - dt
	stun = maxf(0.0, stun - dt)
	if stun > 0.0:
		move = Vector2.ZERO
		_jump_buffer = 0.0
	slow = maxf(0.0, slow - dt)
	var ease := lerpf(1.0, 0.34, clampf(weight, 0.0, 1.0)) * agility * boost
	swimming = model.water_at(cell()) > 0.4
	ground = model.kind_at(Vector2i(floori(pos.x + 0.5), floori(pos.y + HALF.y + 0.6))) if on_floor else Model.EMPTY
	var sticky := (ground == Model.SLIME or slow > 0.0) and not mud_proof
	var speed := 5.2 * ease * (0.7 if swimming else 1.0) * (0.5 if sticky else 1.0)
	# Sur la glace on ne freine presque pas : il faut anticiper.
	var grip := 60.0 if on_floor else 34.0
	if ground == Model.ICE:
		grip = 7.0 if absf(move.x) < 0.2 else 16.0
	vel.x = move_toward(vel.x, move.x * speed, dt * grip)
	if absf(move.x) > 0.2:
		facing = signf(move.x)
	riding = on_floor and absf(pos.x - Model.SHAFT) < 1.3 and absf(pos.y + HALF.y - cage - 0.5) < 0.12
	var wall_left := _blocked(model, pos + Vector2(-0.12, 0))
	var wall_right := _blocked(model, pos + Vector2(0.12, 0))
	climbing = not riding and move.y < -0.3 and (wall_left or wall_right)
	if climbing:
		vel.y = move_toward(vel.y, -3.7 * ease, dt * 60.0)
	elif swimming:
		vel.y = move_toward(vel.y, 1.6 + move.y * 4.2 * ease, dt * 22.0)
	else:
		vel.y = minf(vel.y + GRAVITY * model.gravity * (0.55 if floaty else 1.0) * dt, FALL_LIMIT * (0.6 if floaty else 1.0))
		if (wall_left and move.x < -0.3 or wall_right and move.x > 0.3) and vel.y > 2.6:
			vel.y = move_toward(vel.y, 2.6, dt * 90.0)
	if _jump_buffer > 0.0 and (_coyote > 0.0 or climbing or swimming):
		vel.y = -9.0 * lerpf(1.0, 0.72, clampf(weight, 0.0, 1.0)) * sqrt(agility) * (0.8 if sticky else 1.0)
		_jump_buffer = 0.0
		_coyote = 0.0
		jumped.emit()
	_move(dt, model, cage)
	if on_floor:
		_coyote = 0.1
		if absf(vel.x) > 1.0:
			_stride += absf(vel.x) * dt
			if _stride > 0.9:
				_stride = 0.0
				stepped.emit()


func _move(dt: float, model: Model, cage: float) -> void:
	var steps := maxi(1, ceili(maxf(absf(vel.x), absf(vel.y)) * dt / 0.18))
	var part := dt / steps
	var was_on_floor := on_floor
	on_floor = false
	for i in range(steps):
		var next := pos + Vector2(vel.x * part, 0)
		if _blocked(model, next):
			vel.x = 0.0
		else:
			pos = next
		next = pos + Vector2(0, vel.y * part)
		var floor_line := cage + 0.5
		var over_cage := absf(pos.x - Model.SHAFT) < 1.45
		if vel.y >= 0.0 and over_cage and pos.y + HALF.y <= floor_line + 0.02 and next.y + HALF.y >= floor_line - 0.001:
			_touch_down(was_on_floor)
			pos.y = floor_line - HALF.y
		elif _blocked(model, next):
			if vel.y > 0.0:
				var under := model.kind_at(Vector2i(floori(pos.x + 0.5), floori(next.y + HALF.y + 0.5)))
				pos.y = floorf(next.y + HALF.y + 0.5) - 0.5 - HALF.y - 0.0005
				if under == Model.SHROOM and vel.y > 2.0:
					# Un champignon rose : on rebondit plus haut qu'on n'est tombé.
					vel.y = -minf(15.0, maxf(11.0, vel.y * 0.95))
					_squash = 0.5
					bounced.emit()
					continue
				_touch_down(was_on_floor)
			vel.y = 0.0
		else:
			pos = next


func _touch_down(was_on_floor: bool) -> void:
	if not was_on_floor and vel.y > 3.0:
		_squash = clampf(vel.y / 18.0, 0.1, 0.6)
		landed.emit(vel.y)
	vel.y = 0.0
	on_floor = true


## Dégage le mineur si un éboulement l'a recouvert.
func unstick(model: Model) -> void:
	if not _blocked(model, pos):
		return
	for radius in range(1, 4):
		for offset: Vector2i in [Vector2i(0, -radius), Vector2i(-radius, 0), Vector2i(radius, 0), Vector2i(0, radius)]:
			var target := Vector2(cell() + offset)
			if not _blocked(model, target):
				pos = target
				vel = Vector2.ZERO
				return
	model.clear_cell(cell())


func flinch() -> void:
	_hurt = 0.5


func animate(delta: float, blink: bool) -> void:
	_time += delta
	position = Vector3(pos.x, -pos.y, 0.05)
	_squash = move_toward(_squash, 0.0, delta * 3.2)
	_hurt = maxf(0.0, _hurt - delta)
	var walk := clampf(absf(vel.x) / 4.0, 0.0, 1.0) if on_floor else 0.0
	body.scale = Vector3(1.0 + _squash * 0.4, 1.0 - _squash * 0.5, 1.0)
	body.position.y = absf(sin(_time * 13.0)) * 0.05 * walk - _squash * 0.16
	body.rotation.y = lerp_angle(body.rotation.y, (PI if climbing else facing * 0.75), minf(1.0, delta * 14.0))
	body.rotation.z = lerpf(body.rotation.z, -vel.x * 0.025, minf(1.0, delta * 10.0)) + (sin(_time * 50.0) * 0.12 if _hurt > 0.0 else 0.0)
	for i in range(2):
		var phase := sin(_time * 13.0 + i * PI)
		legs[i].position.z = phase * 0.1 * walk + (0.05 if climbing else 0.0)
		legs[i].position.y = -0.36 + maxf(0.0, phase) * 0.06 * walk + (sin(_time * 11.0 + i * PI) * 0.07 if climbing else 0.0)
	visible = not blink or fmod(_time, 0.14) < 0.09
	swing_time = maxf(0.0, swing_time - delta)
	var raise := sin(clampf(swing_time / 0.2, 0.0, 1.0) * PI) * 1.35
	var angle := atan2(-aim.y, aim.x)
	arm.rotation.z = angle + (raise if aim.x >= 0.0 else -raise)
