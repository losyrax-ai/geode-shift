extends Node3D
## Une géode et son sale caractère. Les règles sont dans tick(), l'image dans animate().

const Data = preload("res://data.gd")
const Model = preload("res://mine_model.gd")
const Shapes = preload("res://shapes.gd")

enum { EMBEDDED, LOOSE, CARRIED, CAGED, STOLEN }

const MELODY := [1.0, 1.122, 1.26, 1.335, 1.498, 1.335, 1.26, 1.682, 1.498, 1.26, 1.122, 1.335]
const VOICE := {
	"ordinaire": ["o", 0.8], "diva": ["a", 1.7], "couple": ["e", 1.15], "pleureuse": ["i", 1.35],
	"oeuf": ["", 1.0], "perle": ["o", 0.62], "jarder": ["o", 0.45], "dragon": ["", 1.0],
}

var id := "ordinaire"
var pair := ""
var partner: Node3D
var state := EMBEDDED
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var home := Vector2i.ZERO
var health := 1.0
var bonus := 1.0
var heat := 0.0
var belly := 0
var soothed := 0.0
var first_of_pair := true

var _talk := 4.0
var _act := 3.0
var _note := 0
var _found := false
var _speaking := 0.0
var _syllable := 0.0
var _time := randf() * 9.0
var _look := Vector2.ZERO
var _pulse := 0.0

var model_root: Node3D
var skin: StandardMaterial3D
var eyes: Array[Node3D] = []
var mouth: MeshInstance3D
var glow: OmniLight3D


func info() -> Dictionary:
	return Data.GEODES[id]


func setup(geode_id: String, cell: Vector2i, pair_id: String = "") -> void:
	id = geode_id
	pair = pair_id
	home = cell
	pos = cell
	_build()


func value() -> int:
	return roundi(info().value * (1.0 + home.y / 70.0) * health * bonus)


func together() -> bool:
	if partner == null or not is_instance_valid(partner):
		return false
	if state == CAGED or partner.state == CAGED:
		return state == partner.state
	return partner.state in [LOOSE, CARRIED] and pos.distance_to(partner.pos) < 4.0


func weight() -> float:
	if id == "couple" and not together():
		return 4.2
	return info().weight


func hurt(amount: float) -> void:
	health = maxf(0.4, health - amount)
	_pulse = 1.0


func tick(dt: float, shift: Node) -> void:
	soothed = maxf(0.0, soothed - dt)
	match state:
		EMBEDDED:
			_tick_embedded(dt, shift)
		LOOSE:
			_fall(dt, shift)
			_behave(dt, shift)
		CARRIED:
			_tick_talk(dt, shift)
			_behave(dt, shift)


func _tick_embedded(dt: float, shift: Node) -> void:
	var distance := pos.distance_to(shift.miner.pos)
	if not _found and distance < 2.4 and shift.model.open_sides(home) > 0:
		_found = true
		shift.say(self, _pick(info().found))
	_talk -= dt
	if _talk <= 0.0:
		_talk = randf_range(4.0, 8.0)
		if distance < 8.0 and distance > 2.4 and id != "ordinaire":
			shift.muffled(self, 1.0 - distance / 9.0)


func _tick_talk(dt: float, shift: Node) -> void:
	_talk -= dt
	if _talk > 0.0 or info().carry.is_empty():
		return
	_talk = randf_range(7.0, 13.0)
	if id == "couple":
		if together():
			shift.say(self, _pick(["Tu m'as manqué, mon caillou.", "Serre-toi un peu.", "Tu ronfles depuis le Crétacé.", "Regarde, un stagiaire !"]))
		elif is_instance_valid(partner):
			shift.say(self, "Ma moitié est par là %s" % shift.arrow(partner.pos - pos))
		return
	if id == "diva" and soothed > 0.0:
		return
	if id == "oeuf":
		shift.say(self, info().carry[clampi(floori(heat / 34.0), 0, 2)])
		return
	shift.say(self, _pick(info().carry))


func _behave(dt: float, shift: Node) -> void:
	_act -= dt
	match id:
		"diva":
			if state == CARRIED and soothed <= 0.0 and _act <= 0.0:
				_act = 1.25
				_note = (_note + 1) % MELODY.size()
				bonus = minf(2.6, bonus + 0.022)
				_pulse = 0.6
				_speaking = 0.9
				shift.sing(self, MELODY[_note], clampf((bonus - 1.0) * 0.9 + 0.25, 0.0, 1.0))
		"pleureuse":
			if soothed <= 0.0 and _act <= 0.0:
				_act = randf_range(3.2, 5.0)
				_speaking = 0.8
				shift.weep(self)
		"oeuf":
			heat = clampf(heat - dt * 1.1 + shift.warmth(pos) * dt, 0.0, 100.0)
			if heat >= 100.0:
				shift.hatch(self)
		"perle":
			if _act <= 0.0 and state == CARRIED:
				_act = randf_range(8.0, 11.0)
				_pulse = 1.0
				belly = mini(belly + 1, 5)
				shift.inhale(self)
		"jarder":
			if _act <= 0.0 and state == CARRIED:
				_act = randf_range(15.0, 20.0)
				shift.jarder_tip(self)


## Le geste universel : une petite tape affectueuse.
func pat(shift: Node) -> void:
	shift.say(self, _pick(info().pat))
	_pulse = 0.8
	match id:
		"diva":
			soothed = 14.0
		"pleureuse":
			soothed = 26.0
		"oeuf":
			heat = maxf(0.0, heat - 38.0)
		"perle":
			if belly > 0:
				shift.burp(self, belly)
				belly = 0
				_act = 10.0
		"jarder":
			shift.jarder_tip(self)
			_act = 16.0


func _fall(dt: float, shift: Node) -> void:
	var model: Model = shift.model
	vel.y = minf(vel.y + 22.0 * dt, 16.0)
	vel.x = move_toward(vel.x, 0.0, dt * 5.0)
	if model.water_at(_cell(pos)) > 0.4:
		vel.y = minf(vel.y, 1.5)
	var next := pos + Vector2(vel.x * dt, 0)
	if model.solid(_cell(next + Vector2(signf(vel.x) * 0.3, 0))):
		vel.x = -vel.x * 0.4
	else:
		pos = next
	next = pos + Vector2(0, vel.y * dt)
	var floor_line: float = shift.cage + 0.5
	if absf(pos.x - Model.SHAFT) < 1.45 and pos.y + 0.32 <= floor_line + 0.05 and next.y + 0.32 >= floor_line:
		pos.y = floor_line - 0.32
		vel = Vector2.ZERO
		shift.store(self)
	elif model.solid(_cell(next + Vector2(0, 0.32))):
		pos.y = floorf(next.y + 0.82) - 0.82
		if vel.y > 9.0:
			hurt(0.12)
			shift.say(self, _pick(info().hurt))
		vel.y = -vel.y * 0.25 if vel.y > 3.0 else 0.0
	else:
		pos = next


func _cell(at: Vector2) -> Vector2i:
	return Vector2i(floori(at.x + 0.5), floori(at.y + 0.5))


func _pick(lines: Array) -> String:
	return "" if lines.is_empty() else lines[randi_range(0, lines.size() - 1)]


func speak(text: String) -> void:
	_speaking = clampf(text.length() * 0.055, 0.35, 2.4)
	_syllable = 0.0


func _build() -> void:
	model_root = Node3D.new()
	add_child(model_root)
	var color: Color = info().color
	skin = Shapes.material(color, 0.32, 0.22)
	skin.rim_enabled = true
	skin.rim = 0.5
	var bright := Shapes.material(info().light, 0.25, 0.35)
	var dark := Shapes.material(Color("1d1528"), 0.4)
	var white := Shapes.material(Color.WHITE, 0.25, 0.25)
	match id:
		"oeuf":
			Shapes.ball(model_root, 0.31, Vector3.ZERO, skin, 0.78)
			for spot: Vector3 in [Vector3(-0.17, 0.17, 0.17), Vector3(0.2, -0.05, 0.2), Vector3(0.05, 0.28, 0.12), Vector3(-0.2, -0.16, 0.17)]:
				Shapes.ball(model_root, 0.06, spot, bright)
		"perle":
			Shapes.ball(model_root, 0.32, Vector3.ZERO, skin)
			var ring := TorusMesh.new()
			ring.inner_radius = 0.38
			ring.outer_radius = 0.43
			var halo := Shapes.piece(model_root, ring, Vector3.ZERO, bright)
			halo.rotation = Vector3(0.5, 0, 0.35)
		"dragon":
			Shapes.ball(model_root, 0.3, Vector3.ZERO, skin, 0.5)
			Shapes.ball(model_root, 0.18, Vector3(0.22, 0.12, 0.1), skin)
			for side: float in [-1.0, 1.0]:
				var wing := Shapes.box(model_root, Vector3(0.3, 0.03, 0.2), Vector3(-0.08 + side * 0.12, 0.27, 0), bright)
				wing.rotation.z = side * 0.6
		_:
			var size := 0.42 if id == "jarder" else (0.3 if id == "couple" else 0.35)
			Shapes.piece(model_root, Shapes.gem_mesh(hash(home) + id.length(), size), Vector3.ZERO, skin)
			var tip := Shapes.piece(model_root, Shapes.gem_mesh(hash(home) + 5, size * 0.42), Vector3(-0.1, size * 0.72, 0), bright)
			tip.rotation.z = 0.5
	var face := Node3D.new()
	face.position = Vector3(0, 0.02, 0.3 if id != "jarder" else 0.37)
	model_root.add_child(face)
	if id != "ordinaire" and id != "dragon":
		for x: float in [-0.12, 0.12]:
			var eye := Node3D.new()
			eye.position = Vector3(x, 0.05, 0)
			face.add_child(eye)
			Shapes.ball(eye, 0.085, Vector3.ZERO, white)
			Shapes.ball(eye, 0.045, Vector3(0, 0, 0.055), dark)
			eyes.append(eye)
		mouth = Shapes.ball(face, 0.06, Vector3(0, -0.12, 0.01), dark)
		mouth.scale = Vector3(1.0, 0.25, 0.5)
	elif id == "dragon":
		for x: float in [0.16, 0.28]:
			Shapes.box(model_root, Vector3(0.07, 0.014, 0.02), Vector3(x, 0.13, 0.28), dark)
	if id == "jarder":
		for x: float in [-0.13, 0.13]:
			var brow := Shapes.box(face, Vector3(0.17, 0.045, 0.04), Vector3(x, 0.17, 0.05), Shapes.material(Color("33581f")))
			brow.rotation.z = -0.25 if x < 0 else 0.12
	elif id == "diva":
		for i in range(7):
			Shapes.ball(model_root, 0.075, Vector3((i - 3) * 0.095, -0.24 + absf(i - 3) * 0.03, 0.22), bright)
	elif id == "couple":
		_dress(face)
	glow = OmniLight3D.new()
	glow.light_color = info().light
	glow.omni_range = 2.3
	glow.light_energy = 0.5
	glow.position.z = 0.7
	glow.light_cull_mask = 1
	add_child(glow)
	Shapes.on_stage(self)


func _dress(face: Node3D) -> void:
	if first_of_pair:
		for side: float in [-1.0, 1.0]:
			Shapes.ball(face, 0.075, Vector3(side * 0.08, 0.27, -0.05), Shapes.material(Data.HOT))
	else:
		for side: float in [-1.0, 1.0]:
			var half := Shapes.box(face, Vector3(0.13, 0.04, 0.04), Vector3(side * 0.06, -0.065, 0.06), Shapes.material(Color("4a2408")))
			half.rotation.z = side * -0.35


func animate(delta: float, shift: Node) -> void:
	_time += delta
	_pulse = move_toward(_pulse, 0.0, delta * 2.6)
	_speaking = maxf(0.0, _speaking - delta)
	position = Vector3(pos.x, -pos.y, 0.3 if state == CARRIED else 0.12)
	var talk := _speaking > 0.0
	var wobble := sin(_time * 5.0) * 0.05
	var squeeze := 1.0 + sin(_time * 22.0) * _pulse * 0.16
	model_root.scale = Vector3(squeeze, 2.0 - squeeze, 1.0)
	model_root.rotation.z = wobble if state != EMBEDDED else 0.0
	if id == "oeuf" and heat > 20.0:
		model_root.rotation.z += sin(_time * (14.0 + heat * 0.3)) * heat * 0.0025
		skin.emission_energy_multiplier = 0.22 + heat * 0.022
	if id == "pleureuse" and soothed <= 0.0 and state != CAGED:
		model_root.position.x = sin(_time * 34.0) * 0.012
	_look = _look.lerp((shift.miner.pos + Vector2(0, -0.3) - pos).limit_length(1.0), minf(1.0, delta * 6.0))
	var blink := fmod(_time, 3.7) < 0.12
	for eye in eyes:
		eye.rotation = Vector3(_look.y * 0.55, _look.x * 0.6, 0)
		eye.scale.y = 0.12 if blink else (0.55 if id == "pleureuse" and soothed <= 0.0 else 1.0)
	if mouth:
		mouth.scale.y = lerpf(mouth.scale.y, (0.35 + absf(sin(_time * 19.0)) * 1.1) if talk else 0.25, minf(1.0, delta * 22.0))
	glow.light_energy = 0.0 if state == CAGED else 0.75 + sin(_time * 2.1) * 0.25 + _pulse
	if talk and VOICE[id][0] != "":
		_syllable -= delta
		if _syllable <= 0.0 and id != "diva" or _syllable <= 0.0 and soothed > 0.0:
			_syllable = randf_range(0.075, 0.12)
			shift.sfx.play("vox_" + ["a", "e", "i", "o", VOICE[id][0]][randi_range(0, 4)], 0.3, VOICE[id][1] * (0.85 if id == "couple" and not first_of_pair else 1.0), 0.16, 0.05)


## L'œuf devient dragon : même objet, nouveau corps, nouvelle valeur.
func become(new_id: String) -> void:
	id = new_id
	heat = 0.0
	eyes.clear()
	mouth = null
	model_root.queue_free()
	glow.queue_free()
	_build()
