extends Node3D
## Affiche la grille. Les blocs d'un même secteur partagent un seul MultiMesh :
## toute la mine tient en quelques dizaines d'appels de dessin.

const Data = preload("res://data.gd")
const Model = preload("res://mine_model.gd")
const Shapes = preload("res://shapes.gd")
const CHUNK := Vector2i(9, 12)
const BORDER := 11
const HIDDEN := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)

var model: Model
var chunks: Array[MultiMesh] = []
var columns := 0
var water_mesh: MultiMesh
var falling_mesh: MultiMesh
var mark_light: OmniLight3D
var back: ShaderMaterial
var holes: Array[Vector4] = []
var _dirty: Dictionary = { }
var _jolts: Dictionary = { }
var _levels: Dictionary = { }
var _time := 0.0


static func at(cell: Vector2) -> Vector3:
	return Vector3(cell.x, -cell.y, 0.0)


func setup(mine: Model) -> void:
	model = mine
	var mesh := Shapes.rock_mesh()
	var rock := ShaderMaterial.new()
	rock.shader = preload("res://shaders/rock.gdshader")
	columns = ceili(float(Model.W) / CHUNK.x)
	for cy in range(ceili(float(Model.H) / CHUNK.y)):
		for cx in range(columns):
			var multi := _multi(mesh, CHUNK.x * CHUNK.y, rock)
			chunks.append(multi)
			for i in range(multi.instance_count):
				multi.set_instance_transform(i, HIDDEN)
	for y in range(Model.H):
		for x in range(Model.W):
			_draw_cell(Vector2i(x, y))
	model.changed.connect(func(cell: Vector2i): _dirty[cell] = true)
	model.block_hit.connect(func(cell: Vector2i, _source: String): _jolts[cell] = 0.14)
	_make_back()
	_make_border(mesh, rock)
	var drop := BoxMesh.new()
	drop.size = Vector3.ONE
	var liquid := Shapes.material(Data.biome().water, 0.05, 0.1)
	liquid.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_mesh = _multi(drop, Model.MAX_WATER_CELLS + 40, liquid)
	water_mesh.visible_instance_count = 0
	falling_mesh = _multi(mesh, 40, rock)
	falling_mesh.visible_instance_count = 0
	mark_light = OmniLight3D.new()
	mark_light.light_color = Color("b6ea7c")
	mark_light.omni_range = 2.4
	mark_light.light_cull_mask = 1
	mark_light.visible = false
	add_child(mark_light)


func _multi(mesh: Mesh, amount: int, surface: Material) -> MultiMesh:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.use_custom_data = true
	multi.mesh = mesh
	multi.instance_count = amount
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.material_override = surface
	add_child(node)
	return multi


func _make_back() -> void:
	var wall := ShaderMaterial.new()
	wall.shader = preload("res://shaders/back.gdshader")
	var tints: Array[Color] = []
	var rows := PackedFloat32Array()
	for layer: Dictionary in Data.strata():
		tints.append(layer.color)
		rows.append(layer.row)
	wall.set_shader_parameter("tints", tints)
	wall.set_shader_parameter("rows", rows)
	back = wall
	_send_holes()
	var mesh := PlaneMesh.new()
	mesh.orientation = PlaneMesh.FACE_Z
	mesh.size = Vector2(Model.W + 40, Model.H + 20)
	Shapes.piece(self, mesh, Vector3(Model.W * 0.5, 0.5 - (Model.H + 20) * 0.5, -0.62), wall)


func _send_holes() -> void:
	var list: Array[Vector4] = []
	list.assign(holes)
	while list.size() < 6:
		list.append(Vector4(0, 0, 0, 0))
	back.set_shader_parameter("holes", list)


## Perce le fond derrière une salle secrète : on voit la vitrine cachée derrière.
func open_window(center: Vector2i) -> Vector3:
	var origin := Vector3(center.x, -center.y + 0.5, -0.62)
	if holes.size() < 6:
		holes.append(Vector4(origin.x, origin.y, Model.ROOM.x + 0.5, Model.ROOM.y))
		_send_holes()
	return origin


## De la roche tout autour : on ne voit jamais le vide au bord de la mine.
func _make_border(mesh: Mesh, rock: Material) -> void:
	var cells: Array[Vector2i] = []
	for y in range(Model.H + BORDER):
		for x in range(-BORDER, Model.W + BORDER):
			if not model.inside(Vector2i(x, y)):
				cells.append(Vector2i(x, y))
	var multi := _multi(mesh, cells.size(), rock)
	for i in range(cells.size()):
		multi.set_instance_transform(i, Transform3D(Basis.IDENTITY, at(cells[i])))
		multi.set_instance_color(i, _tint(cells[i]))
		multi.set_instance_custom_data(i, Color(0, 0, 0, Model.WALL / 16.0))


func _draw_cell(cell: Vector2i) -> void:
	var chunk := chunks[(cell.y / CHUNK.y) * columns + cell.x / CHUNK.x]
	var slot := (cell.y % CHUNK.y) * CHUNK.x + cell.x % CHUNK.x
	var i := model.index(cell)
	var kind := model.kinds[i]
	if kind == Model.EMPTY or kind == Model.GEODE:
		chunk.set_instance_transform(slot, HIDDEN)
		return
	var offset := Vector3.ZERO
	var jolt: float = _jolts.get(cell, 0.0)
	if jolt > 0.0:
		offset = Vector3(sin(jolt * 190.0), cos(jolt * 160.0), 0.0) * jolt * 0.4
	elif model.shaking(cell):
		offset = Vector3(sin(_time * 70.0 + cell.x), cos(_time * 61.0), 0.0) * 0.035
	chunk.set_instance_transform(slot, Transform3D(Basis.IDENTITY, at(cell) + offset))
	chunk.set_instance_color(slot, _tint(cell))
	var damage := 1.0 - model.hp[i] / maxf(model.max_hp[i], 0.01) if kind != Model.WALL else 0.0
	chunk.set_instance_custom_data(slot, Color(damage, 1.0 if model.wet.has(i) else 0.0, 1.0 if model.burn.has(i) else 0.0, kind / 16.0))


func _tint(cell: Vector2i) -> Color:
	var color: Color = Data.stratum(cell.y).color
	var next := Data.stratum_index(mini(cell.y + 2, Model.H - 1))
	if next != Data.stratum_index(cell.y):
		color = color.lerp(Data.strata()[next].color, 0.4)
	var shade := 0.86 + 0.28 * fposmod(sin(cell.x * 12.9 + cell.y * 78.2) * 437.5, 1.0)
	color = Color(color.r * shade, color.g * shade, color.b * shade)
	return color.darkened(0.55) if model.kind_at(cell) == Model.WALL else color


func update(delta: float, mark: Vector2i) -> void:
	_time += delta
	for cell: Vector2i in _jolts.keys():
		_jolts[cell] -= delta
		if _jolts[cell] <= 0.0:
			_jolts.erase(cell)
		_dirty[cell] = true
	for i: int in model._shaking:
		_dirty[model.cell_of(i)] = true
	for cell: Vector2i in _dirty:
		if model.inside(cell):
			_draw_cell(cell)
	_dirty.clear()
	falling_mesh.visible_instance_count = mini(model.falling.size(), 40)
	for k in range(falling_mesh.visible_instance_count):
		var rock: Dictionary = model.falling[k]
		falling_mesh.set_instance_transform(k, Transform3D(Basis(Vector3.FORWARD, _time * 1.5 + k), at(Vector2(rock.x, rock.y))))
		falling_mesh.set_instance_color(k, _tint(Vector2i(rock.x, clampi(roundi(rock.y), 0, Model.H - 1))))
		falling_mesh.set_instance_custom_data(k, Color(0.2, 0, 0, Model.LOOSE / 16.0))
	_update_water(delta)
	mark_light.visible = model.breakable(mark)
	if mark_light.visible:
		mark_light.position = at(mark) + Vector3(0, 0, 0.9)
		mark_light.light_energy = 2.2 + sin(_time * 7.0)


func _update_water(delta: float) -> void:
	for i in model.water:
		_levels[i] = lerpf(_levels.get(i, 0.0), model.water[i], minf(1.0, delta * 9.0))
	var k := 0
	for i: int in _levels.keys():
		if not model.water.has(i):
			_levels[i] -= delta * 2.0
			if _levels[i] <= 0.02:
				_levels.erase(i)
				continue
		if k >= water_mesh.instance_count:
			break
		var cell := model.cell_of(i)
		var full := model.water_at(cell + Vector2i.UP) > 0.03 and not model.solid(cell + Vector2i.UP)
		var level := 1.0 if full else clampf(_levels[i], 0.04, 1.0)
		var wave := 0.0 if full else sin(_time * 3.0 + cell.x * 1.7) * 0.025
		var size := Vector3(1.0, level + wave, 0.02)
		water_mesh.set_instance_transform(k, Transform3D(Basis.from_scale(size), at(cell) + Vector3(0, -0.5 + size.y * 0.5, 0.44)))
		k += 1
	water_mesh.visible_instance_count = k
