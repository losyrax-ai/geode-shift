extends RefCounted
## Formes 3D fabriquées par le code : blocs, géodes, petites pièces.

const Data = preload("res://data.gd")


static func material(color: Color, rough: float = 0.8, glow: float = 0.0, metal: float = 0.0) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = rough
	result.metallic = metal
	if glow > 0.0:
		result.emission_enabled = true
		result.emission = color
		result.emission_energy_multiplier = glow
	return result


## Les personnages vivent sur leur propre calque : leur lumière est réglée à part,
## sinon la lampe du mineur les brûle dès qu'ils s'en approchent.
static func on_stage(node: Node) -> void:
	for child: GeometryInstance3D in node.find_children("*", "GeometryInstance3D", true, false):
		child.layers = 2


static func piece(parent: Node3D, mesh: Mesh, at: Vector3, surface: Material) -> MeshInstance3D:
	var result := MeshInstance3D.new()
	result.mesh = mesh
	result.position = at
	result.material_override = surface
	parent.add_child(result)
	return result


static func box(parent: Node3D, size: Vector3, at: Vector3, surface: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return piece(parent, mesh, at, surface)


static func ball(parent: Node3D, radius: float, at: Vector3, surface: Material, height: float = -1.0) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0 if height < 0.0 else height
	mesh.radial_segments = 20
	mesh.rings = 10
	return piece(parent, mesh, at, surface)


static func pill(parent: Node3D, radius: float, height: float, at: Vector3, surface: Material) -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	return piece(parent, mesh, at, surface)


## Cube aux arêtes arrondies, assez découpé pour que le shader le cabosse.
static func rock_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 5
	var half := 0.5
	var inner := 0.36
	var start := 0
	for axis in range(3):
		for sign_value: float in [-1.0, 1.0]:
			if axis == 2 and sign_value < 0.0:
				continue # la face arrière touche le fond, personne ne la voit
			for j in range(steps + 1):
				for i in range(steps + 1):
					var a := (float(i) / steps * 2.0 - 1.0) * half
					var b := (float(j) / steps * 2.0 - 1.0) * half
					var point := Vector3.ZERO
					point[axis] = sign_value * half
					point[(axis + 1) % 3] = a
					point[(axis + 2) % 3] = b
					var core := point.clamp(Vector3.ONE * -inner, Vector3.ONE * inner)
					var normal := (point - core).normalized()
					tool.set_normal(normal)
					tool.add_vertex(core + normal * (half - inner))
			for j in range(steps):
				for i in range(steps):
					var k := start + j * (steps + 1) + i
					var quad := [k, k + 1, k + steps + 2, k, k + steps + 2, k + steps + 1]
					if sign_value > 0.0:
						quad.reverse()
					for corner: int in quad:
						tool.add_index(corner)
			start += (steps + 1) * (steps + 1)
	return tool.commit()


## Caillou à facettes, différent pour chaque graine.
static func gem_mesh(seed_value: int, radius: float = 0.36) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var golden := (1.0 + sqrt(5.0)) / 2.0
	var points: Array[Vector3] = []
	for a: float in [-1.0, 1.0]:
		for b: float in [-golden, golden]:
			points.append(Vector3(a, b, 0))
			points.append(Vector3(0, a, b))
			points.append(Vector3(b, 0, a))
	for i in range(points.size()):
		points[i] = points[i].normalized() * radius * rng.randf_range(0.88, 1.12)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Enveloppe convexe directe : douze points suffisent pour tester chaque triangle.
	for i in range(points.size()):
		for j in range(i + 1, points.size()):
			for k in range(j + 1, points.size()):
				var normal := (points[j] - points[i]).cross(points[k] - points[i])
				if normal.length() < 0.0001:
					continue
				normal = normal.normalized()
				var above := 0
				var below := 0
				for point in points:
					var side := normal.dot(point - points[i])
					above += int(side > 0.0001)
					below += int(side < -0.0001)
				if above > 0 and below > 0:
					continue
				var outward := normal if above == 0 else -normal
				var order := [points[i], points[k], points[j]] if above == 0 else [points[i], points[j], points[k]]
				for corner: Vector3 in order:
					tool.set_normal(outward)
					tool.add_vertex(corner)
	return tool.commit()
