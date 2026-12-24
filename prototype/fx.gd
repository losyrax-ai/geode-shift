extends Node3D
## Éclats, pépites, éclairs, traînées et petits textes. Tout est recyclé.

const Shapes = preload("res://shapes.gd")
const Model = preload("res://mine_model.gd")
const CHIPS := 420
const NUGGETS := 90

var chips: Array[Dictionary] = []
var chip_mesh: MultiMesh
var nugget_mesh: MultiMesh
var flashes: Array[OmniLight3D] = []
var streaks: Array[MeshInstance3D] = []
var labels: Array[Label3D] = []
var trauma := 0.0
var _flash := 0
var _streak := 0
var _label := 0


func _ready() -> void:
	chip_mesh = _multi(Shapes.gem_mesh(3, 0.5), CHIPS, Shapes.material(Color.WHITE, 0.7), true)
	nugget_mesh = _multi(Shapes.gem_mesh(8, 0.11), NUGGETS, Shapes.material(Color("ffc94f"), 0.2, 0.9, 0.5), false)
	for i in range(8):
		var light := OmniLight3D.new()
		light.light_energy = 0.0
		light.visible = false
		add_child(light)
		flashes.append(light)
	for i in range(16):
		var surface := Shapes.material(Color.WHITE, 0.5, 3.0)
		surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var streak := Shapes.box(self, Vector3.ONE, Vector3.ZERO, surface)
		streak.visible = false
		streaks.append(streak)
	for i in range(18):
		var label := Label3D.new()
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.font_size = 64
		label.outline_size = 18
		label.outline_modulate = Color("1d1528")
		label.pixel_size = 0.0062
		label.visible = false
		add_child(label)
		labels.append(label)


func _multi(mesh: Mesh, amount: int, surface: StandardMaterial3D, colored: bool) -> MultiMesh:
	surface.vertex_color_use_as_albedo = colored
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = colored
	multi.mesh = mesh
	multi.instance_count = amount
	multi.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.material_override = surface
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-20, -110, -10), Vector3(90, 130, 30))
	add_child(node)
	return multi


func burst(at: Vector2, color: Color, amount: int, force: float = 4.0, size: float = 0.16) -> void:
	for i in range(amount):
		if chips.size() >= CHIPS:
			chips.pop_front()
		var angle := randf() * TAU
		chips.append({
			"p": Vector3(at.x + randf_range(-0.3, 0.3), -at.y + randf_range(-0.3, 0.3), randf_range(0.1, 0.6)),
			"v": Vector3(cos(angle), sin(angle) + 0.6, randf_range(0.0, 1.0)) * force * randf_range(0.35, 1.0),
			"s": size * randf_range(0.45, 1.25), "t": randf_range(0.45, 1.0), "r": randf() * TAU,
			"c": color.lightened(randf() * 0.25),
		})


func flash(at: Vector2, color: Color, energy: float, reach: float) -> void:
	var light := flashes[_flash]
	_flash = (_flash + 1) % flashes.size()
	light.position = Vector3(at.x, -at.y, 1.2)
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.visible = true


func streak(from: Vector2, to: Vector2, color: Color) -> void:
	var line := streaks[_streak]
	_streak = (_streak + 1) % streaks.size()
	var a := Vector3(from.x, -from.y, 0.75)
	var b := Vector3(to.x, -to.y, 0.75)
	line.position = (a + b) * 0.5
	line.scale = Vector3(maxf(0.2, a.distance_to(b)), 0.07, 0.05)
	line.rotation = Vector3(0, 0, atan2(b.y - a.y, b.x - a.x))
	line.material_override.albedo_color = color
	line.visible = true


func label(at: Vector2, text: String, color: Color, big: bool = false) -> void:
	var node := labels[_label]
	_label = (_label + 1) % labels.size()
	node.text = text
	node.modulate = color
	node.position = Vector3(at.x, -at.y + 0.3, 1.3)
	node.scale = Vector3.ONE * (1.5 if big else 1.0)
	node.set_meta("life", 1.5 if big else 0.9)
	node.visible = true


func shake(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


func update(delta: float, model: Model, nuggets: Array[Dictionary]) -> void:
	trauma = move_toward(trauma, 0.0, delta * 1.5)
	var k := 0
	for chip in chips.duplicate():
		chip.t -= delta
		if chip.t <= 0.0:
			chips.erase(chip)
			continue
		chip.v.y -= 15.0 * delta
		var next: Vector3 = chip.p + chip.v * delta
		if next.z < 0.5 and model.solid(Vector2i(floori(next.x + 0.5), floori(-next.y + 0.5))):
			chip.v = Vector3(chip.v.x * 0.4, -chip.v.y * 0.3, absf(chip.v.z) + 0.8)
		else:
			chip.p = next
		chip.r += delta * 7.0
		var size: float = chip.s * minf(1.0, chip.t * 4.0)
		chip_mesh.set_instance_transform(k, Transform3D(Basis(Vector3(0.6, 0.64, 0.48), chip.r).scaled(Vector3.ONE * size), chip.p))
		chip_mesh.set_instance_color(k, chip.c)
		k += 1
	chip_mesh.visible_instance_count = k
	k = mini(nuggets.size(), NUGGETS)
	for i in range(k):
		nugget_mesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, nuggets[i].age * 6.0), Vector3(nuggets[i].pos.x, -nuggets[i].pos.y, 0.5)))
	nugget_mesh.visible_instance_count = k
	for light in flashes:
		if light.visible:
			light.light_energy = move_toward(light.light_energy, 0.0, delta * maxf(6.0, light.light_energy * 7.0))
			light.visible = light.light_energy > 0.02
	for line in streaks:
		if line.visible:
			line.scale.y = move_toward(line.scale.y, 0.0, delta * 0.35)
			line.visible = line.scale.y > 0.005
	for node in labels:
		if node.visible:
			var life: float = node.get_meta("life") - delta
			node.set_meta("life", life)
			node.position.y += delta * 1.1
			node.modulate.a = clampf(life * 3.0, 0.0, 1.0)
			node.outline_modulate.a = node.modulate.a
			node.visible = life > 0.0
