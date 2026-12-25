extends SceneTree
## Photographie chaque écran. Usage : godot --path prototype -s tests/shots.gd -- dossier scène [chapitre] [nuit]
## scène : menus, base, atelier, histoire, site, salle, boss, wagon (les quatre dernières avec un numéro de chapitre)

const Data = preload("res://data.gd")
const Story = preload("res://story.gd")
const Main = preload("res://main.gd")
const Model = preload("res://mine_model.gd")
const Brain = preload("res://tests/brain.gd")
const BossTest = preload("res://tests/test_boss.gd")
const WagonTest = preload("res://tests/test_wagon.gd")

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
	DirAccess.make_dir_recursive_absolute(folder)
	seed(5)
	main = Main.new()
	main.save_path = "" # pas de sauvegarde
	root.add_child(main)
	for kind: String in ["general", "musique", "effets", "voix"]:
		main.sfx.set_level(kind, 0.0)
	main.greeted = true
	var chapter := int(args[2]) if args.size() > 2 else 0
	var step := int(args[3]) if args.size() > 3 else 2
	match args[1]:
		"menus": await _menus()
		"base": await _base(chapter)
		"atelier": await _workshop(chapter)
		"histoire": await _story()
		"salle": await _room(chapter)
		"boss": await _boss(chapter)
		"wagon": await _wagon(chapter)
		_: await _site(chapter, step)
	quit()


## Une carrière bien entamée, pour que chaque service ait quelque chose à montrer.
func _rich(chapter: int, step: int = 3) -> void:
	var career = main.career
	var s: Dictionary = career.s
	var unit := Data.value_scale(chapter)
	s.chapter = chapter
	s.step = step
	s.night = chapter * 6 + step
	s.seed = 77 + chapter
	s.gold = roundi(2600 * unit)
	s.debt = roundi(1900 * unit)
	s.tr = 9
	s.gear = { "pioche": chapter * 2 + 1, "sac": 2, "lampe": 1, "bottes": 1, "casque": 1, "detecteur": mini(3, chapter) }
	s.items = { "dynamite": 2, "sandwich": 1, "cafe": 3, "fusee": 1, "canari": 1 }
	s.stones = ["echo", "braise", "vide"]
	s.sites = { "kevin": 4, "elevage": 2 }
	s.perks = { "nego": 1, "poches": 1 }
	s.shares = 3 if chapter >= 2 else 0
	s.medals = ["blocs1", "boss1"]
	s.finds = ["oeil", "ikea"]
	s.known = ["lecon", "ordinaire", "couple", "diva"]
	s.stats.blocks = 4812
	s.stats.nights = s.night - 1
	s.stats.seconds = 9400
	s.stats.sold = 63
	s.stats.earned = roundi(21000 * unit)
	for id: String in ["diva", "couple", "ordinaire", "perle"]:
		s.vault.append({ "id": id, "value": roundi(Data.GEODES[id].value * unit), "health": 0.8 if id == "diva" else 1.0 })
	for i in range(8):
		career.market_tick()
	s.orders = [career.new_order(), career.new_order()]
	s.report = { "interest": roundi(57 * unit), "income": career.income(), "news": s.news, "expired": [], "kevin": Story.KEVIN_NEWS[2] % 3, "order": s.orders[0] }
	s.event = -1
	main.has_save = true


func _menus() -> void:
	await _snap("titre")
	_rich(1)
	main.show_title()
	await _snap("titre_reprise")
	main._ask_quit()
	await _snap("quitter")
	main._show_medals([Data.MEDALS[0], Data.MEDALS[3]], main.show_title)
	await _snap("medailles")
	main._ride_over({ "gold": 340, "hits": 2 })
	await _snap("terminus")


func _base(chapter: int) -> void:
	_rich(chapter, 4)
	main.show_hub()
	var hub: Control = main.screen
	await _snap("base_descendre")
	for id: String in ["magasin", "bourse", "sites", "banque", "commandes", "noir", "ce", "journal"]:
		hub.open_tab(id)
		await _snap("base_" + id, 0.9)
	main.career.s.boss_ready = true
	main.show_hub()
	await _snap("base_boss")
	main.screen._show_event(3)
	await _snap("base_evenement", 0.5)


func _story() -> void:
	_rich(0, 1)
	for id: String in ["intro", "chapitre_1", "boss_reine_avant", "nuit_10"]:
		main.play_scenes([id], func(): pass)
		var player: Control = main.screen
		for line in range(4):
			if not is_instance_valid(player) or player.finished:
				break
			await _snap("scene_%s_%d" % [id, line], 0.9)
			player.advance()
			player.advance()
	main.play_scenes(["nuit_5"], func(): pass)
	var crash: Control = main.screen
	for i in range(30):
		if crash.overlay != null or crash.finished:
			break
		crash.advance()
		crash.advance()
		await create_timer(0.05).timeout
	await _snap("scene_plantage", 0.6)


func _workshop(chapter: int) -> void:
	_rich(chapter, 3)
	var unit := Data.value_scale(chapter)
	var haul: Array[Dictionary] = []
	var ids: Array = ["diva", "couple", "jarder", "oeuf", "ordinaire"]
	ids.append_array(main.career.site().geodes.keys().slice(0, 3))
	for id: String in ids:
		haul.append({ "id": id, "value": roundi(Data.GEODES[id].value * unit), "claimed": roundi(Data.GEODES[id].value * unit * 1.4), "health": 0.8 if id == "diva" else 1.0, "row": 9 })
	var result := { "reason": "remonte", "gold": roundi(74 * unit), "geodes": haul, "elapsed": 300.0, "found": ["oeil"], "used": { "dynamite": 1 }, "seized": 0, "stats": { "blocks": 212, "chain": 14, "patted": 3, "thieves": 2, "quakes": 1, "hurt": 1, "farts": 0, "rooms": 1 } }
	main.show_workshop(result, main.career.offers()[0])
	var shop: Control = main.screen
	await _snap("atelier_debut")
	shop._choose(0)
	await _snap("atelier_choix", 0.3)
	shop._open()
	await _snap("atelier_rythme", 0.5)
	shop._opened(1.3, "Ovation")
	await _snap("atelier_ouverte", 1.6)
	shop._keep()
	shop._choose(1)
	shop._open()
	await _snap("atelier_jeu", 0.4)
	shop.stone = ""
	shop._refresh()
	main.career.s.gold = 10
	shop._pay()
	await _snap("atelier_ardoise", 0.4)


func _start(chapter: int, step: int) -> Node3D:
	_rich(chapter, step)
	main.career.s.stones = [["echo"], ["echo", "fer", "metronome"], ["trilobite", "vide", "braise", "miroir", "echo"]][mini(2, chapter)]
	main.start_shift(main.career.offers()[1])
	return main.screen


func _site(chapter: int, step: int) -> void:
	var shift: Node3D = _start(chapter, step)
	var brain := Brain.new(2, chapter * 10 + step)
	var tag := "s%d_%d" % [chapter, step]
	await _snap(tag + "_000", 0.6)
	var frame := 0
	var choice := { }
	for stop: float in [5.0, 22.0, 60.0, 120.0, 200.0, 300.0, 420.0]:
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
		await _snap("%s_%03d" % [tag, int(stop)], 0.8)
	main.toggle_pause()
	await _snap(tag + "_pause", 0.3)


## Entre dans chaque salle secrète du poste et photographie ce qu'il y a derrière.
func _room(chapter: int) -> void:
	var shift: Node3D = _start(chapter, 3)
	var still := { "move": Vector2.ZERO, "aim": Vector2.RIGHT, "mine": false, "tap": false, "jump": false, "grab": false, "pat": false, "whistle": false, "use": "" }
	shift.bot = func(_s: Node3D, _d: float) -> Dictionary: return still
	await create_timer(1.0).timeout
	for i in range(shift.model.rooms.size()):
		var center: Vector2i = shift.model.rooms[i]
		shift.miner.pos = Vector2(center.x - 2, center.y + Model.ROOM.y - 1)
		shift.miner.vel = Vector2.ZERO
		await _snap("salle%d_%d_a" % [chapter, i], 1.2)
		await _snap("salle%d_%d_b" % [chapter, i], 3.0)


## Le combat du chapitre, lancé par le vrai enchaînement du jeu et joué par le robot.
func _boss(chapter: int) -> void:
	_rich(chapter, 5)
	main.career.s.boss_ready = true
	main.career.s.seen.append("boss_%s_avant" % main.career.boss_id())
	main.start_boss()
	await process_frame
	var fight: Node = main.screen
	var robot := BossTest.Bot.new(2, true, true, 4)
	robot.skip_intro = false
	fight.bot = func(f: Node, d: float) -> Dictionary: return robot.think(f, d)
	var tag := "boss%d" % chapter
	await _snap(tag + "_carte", 1.2)
	robot.skip_intro = true
	for stop: float in [4.0, 10.0, 18.0, 28.0, 40.0]:
		while is_instance_valid(fight) and main.screen == fight and not fight.over and fight.elapsed < stop:
			await process_frame
		if not is_instance_valid(fight) or main.screen != fight or fight.over:
			break
		await _snap("%s_%02d" % [tag, int(stop)], 0.1)
	await _snap(tag + "_fin", 2.5)
	await _snap(tag + "_suite", 2.5)


## Le trajet vers le site suivant, piloté par le robot.
func _wagon(chapter: int) -> void:
	_rich(chapter, 5)
	main.career.s.seen.append("wagon")
	main.start_wagon()
	await process_frame
	var ride: Node = main.screen
	var robot := WagonTest.Robot.new(1, 4, 0.2)
	ride.bot = func(w: Node, d: float) -> Dictionary: return robot.think(w, d)
	var tag := "wagon%d" % chapter
	for stop: float in [1.0, 6.0, 14.0, 26.0, 40.0, 55.0]:
		while is_instance_valid(ride) and main.screen == ride and not ride.over and ride.elapsed < stop:
			await process_frame
		if not is_instance_valid(ride) or main.screen != ride:
			break
		await _snap("%s_%02d" % [tag, int(stop)], 0.1)
	await _snap(tag + "_fin", 3.0)
