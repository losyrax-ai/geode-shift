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
	"petomane": ["u", 0.7], "mytho": ["a", 1.05], "merguez": ["o", 0.55], "stresse": ["i", 1.6],
	"hibernatus": ["u", 0.6], "silex": ["o", 0.85], "perche": ["u", 0.9], "influenceuse": ["i", 1.8],
	"glitch": ["e", 2.0], "cube": ["e", 0.95], "complotiste": ["e", 0.8], "drh": ["o", 0.7],
	"actionnaire": ["a", 0.6], "coach": ["a", 1.3],
}
const SIZES := { "jarder": 0.42, "couple": 0.3, "merguez": 0.4, "drh": 0.38, "actionnaire": 0.4, "stresse": 0.31, "perche": 0.33 }

var id := "ordinaire"
var pair := ""
var partner: Node3D
var state := EMBEDDED
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var home := Vector2i.ZERO
var health := 1.0
var bonus := 1.0
var secret := 1.0 # le vrai multiplicateur du Mytho
var heat := 0.0
var belly := 0
var soothed := 0.0
var likes := 0
var striking := 0.0
var warned := 0.0
var thawed := false
var first_of_pair := true

var _talk := 4.0
var _act := 3.0
var _bored := 0.0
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
var ice: MeshInstance3D


func info() -> Dictionary:
	return Data.GEODES[id]


func setup(geode_id: String, cell: Vector2i, pair_id: String = "") -> void:
	id = geode_id if Data.GEODES.has(geode_id) else "ordinaire"
	pair = pair_id
	home = cell
	pos = cell
	if id == "mytho":
		var roll := fposmod(sin(cell.x * 12.9898 + cell.y * 78.233) * 43758.5453, 1.0)
		secret = [0.2, 0.4, 0.7, 1.0, 1.4, 2.0, 3.0][clampi(floori(roll * 7.0), 0, 6)]
	_act = randf_range(4.0, 9.0)
	_build()


func value() -> int:
	return maxi(1, roundi(info().value * Data.value_scale(Data.chapter) * (1.0 + home.y / 70.0) * health * bonus * secret))


## Ce qu'elle prétend valoir. Seul le Mytho ment.
func claimed() -> int:
	return value() if id != "mytho" else maxi(1, roundi(info().value * Data.value_scale(Data.chapter) * (1.0 + home.y / 70.0) * health * 2.2))


func together() -> bool:
	if partner == null or not is_instance_valid(partner):
		return false
	if state == CAGED or partner.state == CAGED:
		return state == partner.state
	return partner.state in [LOOSE, CARRIED] and pos.distance_to(partner.pos) < 4.0


func weight() -> float:
	if id == "couple" and not together():
		return 4.2
	if id == "hibernatus" and thawed:
		return 0.7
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
	_talk = randf_range(8.0, 15.0) * (0.55 if id == "coach" and soothed <= 0.0 else 1.0)
	if id == "couple":
		if together():
			shift.say(self, _pick(["Tu m'as manqué, mon caillou.", "Serre-toi un peu.", "Tu ronfles depuis le Crétacé.", "Regarde, un stagiaire !", "On refait la vaisselle du Jurassique ?"]))
		elif is_instance_valid(partner):
			shift.say(self, "Ma moitié est par là %s" % shift.arrow(partner.pos - pos))
		return
	if id in ["diva", "coach"] and soothed > 0.0:
		return
	if id == "oeuf":
		shift.say(self, info().carry[clampi(floori(heat / 34.0), 0, 2)])
		return
	if id == "hibernatus" and not thawed and randf() < 0.5:
		shift.say(self, "glglgl… %d %% dégelé." % roundi(heat))
		return
	shift.say(self, _pick(info().carry))


func _behave(dt: float, shift: Node) -> void:
	_act -= dt
	var carried := state == CARRIED
	match id:
		"diva":
			if carried and soothed <= 0.0 and _act <= 0.0:
				_act = 1.25
				_note = (_note + 1) % MELODY.size()
				bonus = minf(2.6, bonus + 0.022)
				_pulse = 0.6
				_speaking = 0.9
				shift.sing(self, _note, clampf((bonus - 1.0) * 0.9 + 0.25, 0.0, 1.0))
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
			if _act <= 0.0 and carried:
				_act = randf_range(8.0, 11.0)
				_pulse = 1.0
				belly = mini(belly + 1, 5)
				shift.inhale(self)
		"jarder":
			if _act <= 0.0 and carried:
				_act = randf_range(15.0, 20.0)
				shift.jarder_tip(self)
		"petomane":
			if _act <= 0.0 and carried and soothed <= 0.0:
				_act = randf_range(9.0, 14.0)
				_pulse = 1.0
				shift.fart(self, false)
		"merguez":
			if _act <= 0.0 and carried and soothed <= 0.0:
				_act = randf_range(7.0, 10.0)
				_pulse = 0.8
				shift.grill(self)
		"stresse":
			if soothed > 0.0:
				bonus = minf(2.4, bonus + dt * 0.012)
		"hibernatus":
			if not thawed:
				heat = clampf(heat + maxf(0.0, shift.warmth(pos)) * dt * 1.6 + (dt * 0.25 if carried else 0.0), 0.0, 100.0)
				if heat >= 100.0:
					_thaw(shift)
		"silex":
			if carried:
				if striking > 0.0:
					striking -= dt
					if striking <= 0.0:
						shift.say(self, "Bon. Fin du mouvement. Faute de merguez.")
				elif _act <= 0.0:
					_act = randf_range(26.0, 36.0)
					striking = 11.0
					_pulse = 1.0
					shift.strike(self)
		"influenceuse":
			if carried:
				_bored += dt
				if _bored > 26.0:
					_bored = 0.0
					likes = maxi(0, likes - 2)
					_recount()
					shift.say(self, _pick(["C'est mou. Je perds des abonnés.", "Fais un truc, là. N'importe quoi.", "Trop nul, j'me désabonne."]))
		"complotiste":
			if _act <= 0.0 and carried:
				_act = randf_range(14.0, 19.0)
				shift.conspiracy(self)
		"drh":
			if carried:
				if warned > 0.0:
					warned -= dt
					if warned <= 0.0 and soothed <= 0.0:
						shift.dismiss(self)
				elif _act <= 0.0 and soothed <= 0.0:
					_act = randf_range(22.0, 30.0)
					if shift.carried.size() > 1:
						warned = 4.0
						_pulse = 1.0
						shift.warn_dismissal(self)
		"actionnaire":
			if carried:
				bonus = minf(3.0, bonus + dt * 0.011)
		"coach":
			if _act <= 0.0 and carried and soothed <= 0.0:
				_act = randf_range(15.0, 20.0)
				_pulse = 1.0
				shift.pep(self)
		"perche":
			if soothed > 0.0 and carried:
				_pulse = maxf(_pulse, 0.25)


func _thaw(shift: Node) -> void:
	thawed = true
	bonus *= 2.0
	_pulse = 1.0
	if ice:
		ice.visible = false
	shift.thawed(self)


func _recount() -> void:
	bonus = minf(3.0, 1.0 + likes * 0.05)


## Une chose remarquable vient d'arriver près d'elle : certaines réagissent.
func notice(what: String, shift: Node) -> void:
	if state != CARRIED:
		return
	match id:
		"stresse":
			if what in ["mal", "boum", "secousse", "bestiole"] and soothed <= 0.0:
				bonus = maxf(0.6, bonus - 0.06)
				_pulse = 1.0
				shift.panic(self)
		"influenceuse":
			if what in ["boum", "chaine", "tue", "mal", "prout", "eclosion", "jackpot"]:
				likes += 3 if what in ["chaine", "eclosion"] else 1
				_bored = 0.0
				_recount()
				_pulse = 0.7
				shift.liked(self)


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
		"petomane":
			shift.fart(self, true)
			_act = 7.0
		"merguez":
			soothed = 16.0
		"stresse":
			soothed = 20.0
		"hibernatus":
			if not thawed:
				heat = minf(100.0, heat + 22.0)
				if heat >= 100.0:
					_thaw(shift)
		"silex":
			if striking > 0.0:
				striking = 0.0
				shift.settle(self)
			_act = maxf(_act, 20.0)
		"perche":
			soothed = 9.0
			shift.trip(self)
		"influenceuse":
			if _act <= 0.0:
				_act = 12.0
				likes += 1
				_recount()
				shift.selfie(self)
		"glitch":
			shift.blink_through(self)
		"complotiste":
			shift.conspiracy(self)
			_act = 14.0
		"drh":
			soothed = 14.0
			warned = 0.0
		"coach":
			soothed = 20.0


func _fall(dt: float, shift: Node) -> void:
	var model: Model = shift.model
	vel.y = minf(vel.y + 22.0 * model.gravity * dt, 16.0)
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
	ice = null
	var color: Color = info().color
	skin = Shapes.material(color, 0.32, 0.22)
	skin.rim_enabled = true
	skin.rim = 0.5
	var bright := Shapes.material(info().light, 0.25, 0.35)
	var dark := Shapes.material(Color("1d1528"), 0.4)
	var white := Shapes.material(Color.WHITE, 0.25, 0.25)
	var size: float = SIZES.get(id, 0.35)
	var face_depth := 0.3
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
		"cube":
			Shapes.box(model_root, Vector3(0.56, 0.56, 0.56), Vector3.ZERO, skin)
			face_depth = 0.29
		"glitch":
			var pink := Shapes.material(Color("ff00dc"), 0.9, 0.5)
			var black := Shapes.material(Color("0a0a0a"), 0.9)
			for k in range(8):
				Shapes.box(model_root, Vector3.ONE * 0.29, Vector3((k % 2) - 0.5, ((k >> 1) % 2) - 0.5, ((k >> 2) % 2) - 0.5) * 0.29, pink if (k % 2 + (k >> 1) % 2 + (k >> 2) % 2) % 2 == 0 else black)
			face_depth = 0.31
		_:
			Shapes.piece(model_root, Shapes.gem_mesh(hash(home) + id.length(), size), Vector3.ZERO, skin)
			var tip := Shapes.piece(model_root, Shapes.gem_mesh(hash(home) + 5, size * 0.42), Vector3(-0.1, size * 0.72, 0), bright)
			tip.rotation.z = 0.5
			face_depth = size * 0.86
	var face := Node3D.new()
	face.position = Vector3(0, 0.02, face_depth)
	model_root.add_child(face)
	if id != "ordinaire" and id != "dragon":
		var wide := 1.25 if id == "stresse" else 1.0
		for x: float in [-0.12, 0.12]:
			var eye := Node3D.new()
			eye.position = Vector3(x, 0.05, 0)
			face.add_child(eye)
			Shapes.ball(eye, 0.085 * wide, Vector3.ZERO, white)
			Shapes.ball(eye, 0.045 if id != "stresse" else 0.03, Vector3(0, 0, 0.055 * wide), dark)
			eyes.append(eye)
		mouth = Shapes.ball(face, 0.06, Vector3(0, -0.12, 0.01), dark)
		mouth.scale = Vector3(1.0, 0.25, 0.5)
	elif id == "dragon":
		for x: float in [0.16, 0.28]:
			Shapes.box(model_root, Vector3(0.07, 0.014, 0.02), Vector3(x, 0.13, 0.28), dark)
	_accessorize(face, size, bright, dark)
	glow = OmniLight3D.new()
	glow.light_color = info().light
	glow.omni_range = 2.3
	glow.light_energy = 0.5
	glow.position.z = 0.7
	glow.light_cull_mask = 1
	add_child(glow)
	Shapes.on_stage(self)


## Le petit détail qui fait qu'on la reconnaît de loin.
func _accessorize(face: Node3D, size: float, bright: StandardMaterial3D, dark: StandardMaterial3D) -> void:
	match id:
		"jarder":
			for x: float in [-0.13, 0.13]:
				var brow := Shapes.box(face, Vector3(0.17, 0.045, 0.04), Vector3(x, 0.17, 0.05), Shapes.material(Color("33581f")))
				brow.rotation.z = -0.25 if x < 0 else 0.12
		"diva":
			for i in range(7):
				Shapes.ball(model_root, 0.075, Vector3((i - 3) * 0.095, -0.24 + absf(i - 3) * 0.03, 0.22), bright)
		"couple":
			_dress(face)
		"petomane":
			var cloud := Shapes.material(Color(0.75, 0.82, 0.3, 0.7), 0.9, 0.2)
			cloud.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			for spot: Vector3 in [Vector3(-0.34, -0.2, -0.05), Vector3(-0.46, -0.1, 0.0), Vector3(-0.4, -0.3, 0.05)]:
				Shapes.ball(model_root, 0.11, spot, cloud)
		"mytho":
			var crown := TorusMesh.new()
			crown.inner_radius = 0.14
			crown.outer_radius = 0.2
			var gold := Shapes.material(Data.GOLD, 0.25, 0.5, 0.7)
			Shapes.piece(model_root, crown, Vector3(0, size * 0.95, 0), gold)
			for k in range(5):
				Shapes.box(model_root, Vector3(0.05, 0.12, 0.05), Vector3(cos(k * TAU / 5.0) * 0.17, size * 0.95 + 0.08, sin(k * TAU / 5.0) * 0.17), gold)
		"merguez":
			Shapes.box(face, Vector3(0.26, 0.06, 0.05), Vector3(0, -0.05, 0.06), Shapes.material(Color("4a2408")))
			var sausage := Shapes.pill(model_root, 0.06, 0.4, Vector3(0, size + 0.05, 0), Shapes.material(Color("a8321e"), 0.4, 0.3))
			sausage.rotation.z = PI / 2.0
		"stresse":
			for spot: Vector3 in [Vector3(-0.28, 0.22, 0.2), Vector3(0.3, 0.16, 0.2), Vector3(0.22, 0.32, 0.15)]:
				Shapes.ball(model_root, 0.045, spot, Shapes.material(Color("9fe0ff"), 0.1, 0.4), 0.13)
		"hibernatus":
			var frost := Shapes.material(Color(0.75, 0.92, 1.0, 0.42), 0.08, 0.15)
			frost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			ice = Shapes.box(model_root, Vector3.ONE * 0.84, Vector3.ZERO, frost)
		"silex":
			Shapes.box(model_root, Vector3(0.03, 0.5, 0.03), Vector3(0.3, 0.3, 0), dark)
			Shapes.box(model_root, Vector3(0.26, 0.17, 0.02), Vector3(0.44, 0.46, 0), Shapes.material(Color("e02a2a"), 0.6, 0.3))
		"perche":
			var cap := SphereMesh.new()
			cap.radius = 0.3
			cap.height = 0.3
			cap.is_hemisphere = true
			Shapes.piece(model_root, cap, Vector3(0, size * 0.6, 0), Shapes.material(Color("e85a9a"), 0.5, 0.25))
			for spot: Vector3 in [Vector3(-0.14, 0.12, 0.16), Vector3(0.12, 0.16, 0.14), Vector3(0.0, 0.25, 0.05)]:
				Shapes.ball(model_root, 0.05, spot + Vector3(0, size * 0.6, 0), Shapes.material(Color.WHITE, 0.4, 0.3))
		"influenceuse":
			var ring := TorusMesh.new()
			ring.inner_radius = 0.44
			ring.outer_radius = 0.48
			Shapes.piece(model_root, ring, Vector3.ZERO, Shapes.material(Color.WHITE, 0.3, 1.2)).rotation.x = PI / 2.0
			for x: float in [-0.04, 0.04]:
				Shapes.ball(model_root, 0.06, Vector3(0.3 + x, 0.36, 0.1), Shapes.material(Data.HOT, 0.3, 0.6))
		"complotiste":
			var cone := CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = 0.26
			cone.height = 0.3
			Shapes.piece(model_root, cone, Vector3(0, size + 0.08, 0), Shapes.material(Color("d8e0e0"), 0.15, 0.1, 0.9))
		"drh":
			Shapes.box(face, Vector3(0.07, 0.2, 0.03), Vector3(0, -0.28, 0.02), Shapes.material(Color("a02a3a")))
			for x: float in [-0.12, 0.12]:
				var lens := TorusMesh.new()
				lens.inner_radius = 0.085
				lens.outer_radius = 0.105
				Shapes.piece(face, lens, Vector3(x, 0.05, 0.04), dark).rotation.x = PI / 2.0
		"actionnaire":
			var hat := CylinderMesh.new()
			hat.top_radius = 0.17
			hat.bottom_radius = 0.17
			hat.height = 0.26
			Shapes.piece(model_root, hat, Vector3(0, size + 0.14, 0), dark)
			var brim := CylinderMesh.new()
			brim.top_radius = 0.28
			brim.bottom_radius = 0.28
			brim.height = 0.03
			Shapes.piece(model_root, brim, Vector3(0, size + 0.02, 0), dark)
		"coach":
			var band := TorusMesh.new()
			band.inner_radius = size * 0.82
			band.outer_radius = size * 0.95
			Shapes.piece(model_root, band, Vector3(0, 0.2, 0), Shapes.material(Data.HOT, 0.6, 0.3))
		"cube":
			pass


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
	if id in ["pleureuse", "stresse", "hibernatus"] and soothed <= 0.0 and state != CAGED and not thawed:
		model_root.position.x = sin(_time * 34.0) * (0.022 if id == "stresse" else 0.012)
	if id == "glitch" and fmod(_time, 1.7) < 0.08:
		model_root.position.x = randf_range(-0.12, 0.12)
	elif id == "glitch":
		model_root.position.x = 0.0
	if id == "perche":
		model_root.position.y = sin(_time * 1.6) * 0.06
	if (striking > 0.0 or warned > 0.0) and state == CARRIED:
		model_root.rotation.z += sin(_time * 30.0) * 0.12
	_look = _look.lerp((shift.miner.pos + Vector2(0, -0.3) - pos).limit_length(1.0), minf(1.0, delta * 6.0))
	var blink := fmod(_time, 3.7) < 0.12
	for eye in eyes:
		eye.rotation = Vector3(_look.y * 0.55, _look.x * 0.6, 0)
		eye.scale.y = 0.12 if blink else (0.55 if id in ["pleureuse", "perche", "merguez"] and soothed <= 0.0 else 1.0)
	if mouth:
		mouth.scale.y = lerpf(mouth.scale.y, (0.35 + absf(sin(_time * 19.0)) * 1.1) if talk else 0.25, minf(1.0, delta * 22.0))
	glow.light_energy = 0.0 if state == CAGED else 0.75 + sin(_time * 2.1) * 0.25 + _pulse
	if talk and VOICE[id][0] != "":
		_syllable -= delta
		if _syllable <= 0.0 and (id != "diva" or soothed > 0.0):
			_syllable = randf_range(0.085, 0.14)
			shift.sfx.play("vox_" + ["a", "e", "i", "o", "u", VOICE[id][0]][randi_range(0, 5)], 0.36, VOICE[id][1] * (0.85 if id == "couple" and not first_of_pair else 1.0), 0.14, 0.06)


## L'œuf devient dragon : même objet, nouveau corps, nouvelle valeur.
func become(new_id: String) -> void:
	id = new_id
	heat = 0.0
	eyes.clear()
	mouth = null
	model_root.queue_free()
	glow.queue_free()
	_build()
