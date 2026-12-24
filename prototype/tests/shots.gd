extends SceneTree
## Photographie chaque écran. Usage : godot --path prototype -s tests/shots.gd -- dossier scène
## scène : menus, atelier, ou un numéro de nuit

const Data = preload("res://data.gd")
const Main = preload("res://main.gd")
const Brain = preload("res://tests/brain.gd")

var folder := ""
var main: Node


func _init() -> void:
	_go.call_deferred()


func _snap(name: String, wait: float = 0.7) -> void:
	await create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))


func _go() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	seed(5)
	main = Main.new()
	main.save_path = "" # pas de sauvegarde
	root.add_child(main)
	main.volume = 0.0
	main.sfx.volume = 0.0
	match args[1]:
		"menus": await _menus()
		"atelier": await _workshop()
		"galerie": await _gallery()
		_: await _shift(int(args[1]))
	quit()


func _menus() -> void:
	await _snap("titre")
	main.new_run()
	await _snap("contrats")
	main.run = { "night": 4, "gold": 212, "stones": ["echo", "braise", "vide"], "gear": { "pioche": 2 }, "seed": 77 }
	main.show_contracts()
	await _snap("contrats_n4")
	main.show_end(true)
	await _snap("fin")


func _workshop() -> void:
	main.run = { "night": 2, "gold": 30, "stones": ["echo", "braise"], "gear": { }, "seed": 77 }
	var haul: Array[Dictionary] = []
	for id: String in ["diva", "couple", "jarder", "oeuf", "ordinaire"]:
		haul.append({ "id": id, "value": Data.GEODES[id].value, "health": 0.8 if id == "diva" else 1.0, "row": 9 })
	var result := { "reason": "remonte", "gold": 74, "geodes": haul, "elapsed": 300.0, "stats": { "blocks": 212, "chain": 14, "patted": 3, "thieves": 2, "quakes": 1, "hurt": 1, "lost": 0 } }
	main.show_workshop(result, main.offers()[0])
	var shop: Control = main.screen
	await _snap("atelier_debut")
	shop._choose(0)
	await _snap("atelier_choix", 0.3)
	shop._open()
	await _snap("atelier_rythme", 0.5)
	shop._opened(1.3, "Ovation")
	await _snap("atelier_ouverte", 1.6)
	shop._keep()
	for i in [0, 1, 2]:
		shop._choose(i)
		shop._open()
		await _snap("atelier_jeu%d" % i, 0.4)
		shop.stone = ""
		shop._refresh()
	shop.run.gold = 400
	shop._pay()
	await _snap("atelier_magasin", 0.4)


func _shift(night: int) -> void:
	main.run = { "night": night, "gold": 0, "stones": [["echo"], ["echo", "fer", "metronome"], ["trilobite", "vide", "braise", "miroir", "echo"]][mini(2, night / 2)], "gear": { "pioche": night - 1, "lampe": mini(2, night / 2) }, "seed": 40 + night }
	main.start_shift(main.offers()[1])
	var shift: Node3D = main.screen
	var brain := Brain.new(2, night)
	await _snap("n%d_00" % night, 0.6)
	var frame := 0
	var choice := { }
	var stops := [6.0, 25.0, 60.0, 110.0, 170.0, 240.0, 330.0, 430.0]
	for stop: float in stops:
		shift.set_physics_process(false)
		while shift.elapsed < stop and not shift.over:
			if frame % 2 == 0:
				choice = brain.think(shift)
			shift.tick(1.0 / 60.0, choice)
			frame += 1
			if frame % 20 == 0:
				shift._process(0.33)
		if shift.over:
			break
		shift.bot = func(s: Node3D, _d: float) -> Dictionary: return brain.think(s)
		shift.set_physics_process(true)
		await _snap("n%d_%03d" % [night, int(stop)], 0.8)


## Met en scène ce qui n'arrive que par hasard dans un poste.
func _gallery() -> void:
	const Model = preload("res://mine_model.gd")
	const Geode = preload("res://geode.gd")
	main.run = { "night": 2, "gold": 0, "stones": ["larme", "vide"], "gear": { "sac": 3, "lampe": 1 }, "seed": 9 }
	main.start_shift(main.offers()[1])
	var shift: Node3D = main.screen
	shift.bot = func(_s: Node3D, _d: float) -> Dictionary: return { "move": Vector2.ZERO, "aim": Vector2.RIGHT, "mine": false, "tap": false, "jump": false, "grab": false, "pat": false, "whistle": false }
	for y in range(16, 21):
		for x in range(27, 38):
			if y < 20 and (y > 17 or x > 28):
				shift.model.clear_cell(Vector2i(x, y))
	shift.miner.pos = Vector2(30, 19)
	var ids := ["perle", "oeuf", "couple", "couple", "jarder", "pleureuse"]
	for i in range(6):
		var geode := Geode.new()
		geode.first_of_pair = i != 3
		geode.setup(ids[i], Vector2i(30, 19))
		shift.add_child(geode)
		shift.geodes.append(geode)
		geode.state = Geode.CARRIED if i < 5 else Geode.LOOSE
		if i < 5: shift.carried.append(geode)
		else: geode.pos = Vector2(34, 19)
	shift.carried[2].partner = shift.carried[3]
	shift.carried[3].partner = shift.carried[2]
	shift.spawn_critter()
	shift.critters[0].pos = Vector2(33, 18.6)
	await _snap("g_pile", 0.5)
	for i in range(14):
		shift.model.pour(Vector2i(30 + i % 6, 19), 0.7)
	await _snap("g_eau", 0.7)
	shift.critters[0].pos = Vector2(35, 18.4)
	shift.critters[0]._daze = 0.0
	shift.carried[0].belly = 3
	shift.burp(shift.carried[0], 3)
	await _snap("g_rot", 0.12)
	shift.hatch(shift.carried[1])
	await _snap("g_dragon", 0.9)
	shift.noise = 101.0
	await _snap("g_secousse", 0.9)
	shift.time_left = 25.0
	shift.oil = 0.05
	await _snap("g_fin", 0.8)
	main.toggle_pause()
	await _snap("g_pause", 0.3)
