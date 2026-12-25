extends SceneTree
## Photographie chaque vitrine derrière un mur percé : de face, puis caméra décalée pour juger la parallaxe.
## Cherche aussi le vide : le fond passe au vert criard et on compte les pixels qui dépassent.
## Usage : godot --path . --resolution 1280x720 -s tests/shots_vitrines.gd -- dossier [tout|id,id,…] [distance]
## Sorties : id_a.png (face), id_b.png (biais), planche_N.png (trois vitrines par planche, face et biais côte à côte).

const Vitrine = preload("res://vitrine.gd")
const Shapes = preload("res://shapes.gd")
const WALL_Z := -0.62
const VOID := Color(0.2, 1.0, 0.0)
const LOOKOUTS := [Vector3(0, 0, 0), Vector3(-7, 3, 0), Vector3(7, -3, 0), Vector3(-4, -4, 0), Vector3(5, 4, 0)]

var folder := ""
var camera: Camera3D
var world: Environment


func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	DirAccess.make_dir_recursive_absolute(folder)
	var ids: Array = Vitrine.LIST.keys()
	if args.size() > 1 and args[1] != "tout":
		ids = Array(args[1].split(","))
	var distance := float(args[2]) if args.size() > 2 else 9.0
	_stage()
	var pictures: Array[Image] = []
	var leaks := 0
	for id: String in ids:
		var scene: Node3D = Vitrine.new()
		scene.setup(id)
		scene.position = Vector3(0, 0, WALL_Z)
		root.add_child(scene)
		camera.position = Vector3(0, 0, distance)
		scene.look_at_point = camera.position
		await create_timer(0.3).timeout
		scene.wake()
		await create_timer(1.1).timeout
		pictures.append(await _snap(id + "_a"))
		camera.position = Vector3(2.5, 0.5, distance)
		scene.look_at_point = camera.position
		await create_timer(0.4).timeout
		pictures.append(await _snap(id + "_b"))
		var holes := await _void(distance)
		leaks += holes
		print("vide %s : %d pixel(s)" % [id, holes])
		root.remove_child(scene)
		scene.free()
	for first in range(0, pictures.size(), 6):
		var sheet := Image.create(1280, 1080, false, Image.FORMAT_RGBA8)
		for i in range(first, mini(first + 6, pictures.size())):
			var small := pictures[i]
			small.convert(Image.FORMAT_RGBA8)
			small.resize(640, 360, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(small, Rect2i(0, 0, 640, 360), Vector2i((i - first) % 2 * 640, (i - first) / 2 * 360))
		sheet.save_png(folder.path_join("planche_%02d.png" % (first / 6 + 1)))
	print("VIDE VISIBLE : %d pixel(s) sur %d vitrine(s)" % [leaks, ids.size()])
	quit()


func _snap(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(folder.path_join(name + ".png"))
	return image


## Compte les pixels de vide vus depuis plusieurs postes, effets coupés pour ne pas fausser la couleur.
func _void(distance: float) -> int:
	world.background_color = VOID
	world.glow_enabled = false
	world.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	world.tonemap_exposure = 1.0
	var count := 0
	for spot: Vector3 in LOOKOUTS:
		camera.position = spot + Vector3(0, 0, distance)
		await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		for y in range(0, image.get_height(), 2):
			for x in range(0, image.get_width(), 2):
				var pixel := image.get_pixel(x, y)
				if absf(pixel.r - VOID.r) < 0.03 and pixel.g > 0.97 and pixel.b < 0.03:
					count += 1
	world.background_color = Color.BLACK
	world.glow_enabled = true
	world.tonemap_mode = Environment.TONE_MAPPER_ACES
	world.tonemap_exposure = 1.15
	return count


## Le même réglage d'image que le jeu (voir shift.gd), un mur percé d'une fenêtre de 7 × 4, une lampe de mineur.
func _stage() -> void:
	world = Environment.new()
	world.background_mode = Environment.BG_COLOR
	world.background_color = Color.BLACK
	world.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.ambient_light_color = Color("8f86c8")
	world.ambient_light_energy = 0.2
	world.tonemap_mode = Environment.TONE_MAPPER_ACES
	world.tonemap_exposure = 1.15
	world.glow_enabled = true
	world.glow_intensity = 0.75
	world.glow_bloom = 0.08
	world.ssao_enabled = true
	world.ssao_radius = 0.6
	world.ssao_intensity = 1.6
	var holder := WorldEnvironment.new()
	holder.environment = world
	root.add_child(holder)
	camera = Camera3D.new()
	camera.fov = 36.0
	root.add_child(camera)
	camera.make_current()
	var stage := Node3D.new()
	root.add_child(stage)
	var rock := Shapes.material(Color("2c2536"), 0.95)
	for side: float in [-1.0, 1.0]:
		Shapes.box(stage, Vector3(90, 40, 0.1), Vector3(0, side * 22.0, WALL_Z - 0.05), rock)
		Shapes.box(stage, Vector3(40, 4, 0.1), Vector3(side * 23.5, 0, WALL_Z - 0.05), rock)
	# La lampe du mineur éclaire le mur (calque 1) et ne doit rien changer à la vitrine (calque 3).
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ffdcae")
	lamp.omni_range = 9.0
	lamp.light_energy = 1.2
	lamp.light_cull_mask = 1
	lamp.position = Vector3(-1.5, 0.5, 1.2)
	root.add_child(lamp)
