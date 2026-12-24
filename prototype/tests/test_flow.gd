extends SceneTree
## Parcourt le jeu comme un joueur : écrans, touches, souris, atelier, sauvegarde.

const Data = preload("res://data.gd")
const Main = preload("res://main.gd")
const CrackGame = preload("res://crack_game.gd")
const Model = preload("res://mine_model.gd")

var SAVE := "user://essai_parcours_%d.save" % OS.get_process_id()
var checks := 0
var failures := 0


func _init() -> void:
	_go.call_deferred()


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("ÉCHEC : ", what)


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func _ticks(amount: int) -> void:
	for i in range(amount):
		await physics_frame


func _wipe() -> void:
	for suffix: String in ["", ".tmp", ".bak", ".backup"]:
		if FileAccess.file_exists(SAVE + suffix):
			DirAccess.remove_absolute(SAVE + suffix)


func _go() -> void:
	_wipe()
	var main := Main.new()
	main.save_path = SAVE
	root.add_child(main)
	await process_frame
	check(main.run.is_empty(), "pas de semaine au premier lancement")
	main.new_run()
	if OS.has_environment("GRAINE"):
		main.run.seed = int(OS.get_environment("GRAINE"))
	await process_frame
	var offers: Array = main.offers()
	check(offers.size() == 3 and offers[0].twist == "rien", "trois contrats, le premier sans surprise")
	check(str(offers) == str(main.offers()), "les contrats d'une nuit ne changent pas quand on revient les voir")
	await _shift(main, offers[0])
	await _workshop(main, offers[0])
	await _saves(main)
	await _endings(main)
	main.queue_free()
	await process_frame
	_wipe()
	print("%s : %d vérifications, %d échec(s)" % ["RÉUSSI" if failures == 0 else "ÉCHEC", checks, failures])
	quit(1 if failures else 0)


func _shift(main: Node, offer: Dictionary) -> void:
	main.start_shift(offer)
	var shift: Node3D = main.screen
	await _ticks(30)
	check(shift.miner.riding, "le mineur commence dans l'ascenseur")
	_key(KEY_S, true)
	await _ticks(90)
	_key(KEY_S, false)
	await _ticks(20)
	check(shift.cage > 4.0, "la touche bas fait descendre l'ascenseur : %.1f" % shift.cage)
	check(absf(shift.miner.pos.y - shift.cage) < 0.3, "le mineur descend avec lui")
	# Une grotte peut s'ouvrir ici selon la mine : on mure la paroi avant d'avancer.
	for y in range(6, 17):
		shift.model._put(Vector2i(Model.SHAFT + 2, y), Model.ROCK)
	_key(KEY_D, true)
	await _ticks(50)
	check(shift.miner.pos.x > Model.SHAFT + 0.9, "la touche droite fait marcher à droite")
	_key(KEY_D, false)
	var row: int = shift.miner.cell().y
	var wall := Vector2i(Model.SHAFT + 2, row)
	var motion := InputEventMouseMotion.new()
	for i in range(6):
		motion = InputEventMouseMotion.new()
		motion.position = root.get_final_transform() * shift.camera.unproject_position(Vector3(wall.x, -wall.y, 0.4))
		motion.global_position = motion.position
		Input.parse_input_event(motion)
		await _ticks(8)
	# Dans une vraie fenêtre, Godot lit la souris de la personne et ignore celle du test.
	check(DisplayServer.get_name() != "headless" or shift.mouse_world().distance_to(Vector2(wall)) < 0.6, "la souris vise la bonne case : %s contre %s" % [shift.mouse_world(), wall])
	var broken: Array = []
	shift.model.block_broken.connect(func(cell: Vector2i, kind: int, source: String): broken.append([cell, kind, source]))
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = motion.position
	click.global_position = motion.position
	Input.parse_input_event(click)
	await _ticks(100)
	click = click.duplicate()
	click.pressed = false
	Input.parse_input_event(click)
	check(shift.model.kind_at(wall) == Model.EMPTY, "maintenir le clic casse la roche visée : case %s genre %d solidité %.1f, mineur %s, visée %s, cible %s, cassés %s, graine %d" % [wall, shift.model.kind_at(wall), shift.model.hp[shift.model.index(wall)], shift.miner.pos, shift.mouse_world(), shift.target, broken, main.run.seed])
	var before: float = shift.miner.pos.y
	_key(KEY_SPACE, true)
	await _ticks(8)
	_key(KEY_SPACE, false)
	check(shift.miner.pos.y < before - 0.3, "espace fait sauter")
	await _ticks(40)
	var geode: Node3D = shift.geodes[0]
	geode.state = 1
	geode.pos = shift.miner.pos
	_key(KEY_E, true)
	await _ticks(2)
	_key(KEY_E, false)
	await _ticks(2)
	check(geode.state >= 2, "E ramasse une géode")
	# La cabine sifflée remonte vite : elle doit rattraper un mineur qui tombe, à toutes les hauteurs.
	var caught := 0
	for i in range(12):
		shift.cage = 16.0
		shift.cage_speed = 0.0
		shift.miner.pos = Vector2(Model.SHAFT, 9.0 + i * 0.07)
		shift.miner.vel = Vector2.ZERO
		shift.cage_call = 6.0
		await _ticks(70)
		caught += int(shift.miner.pos.y < 7.0)
	check(caught == 12, "la cabine rattrape un mineur en chute : %d fois sur 12" % caught)
	main.toggle_pause()
	var frozen: float = shift.time_left
	await _ticks(20)
	check(shift.time_left == frozen, "la pause arrête le chrono")
	main.toggle_pause()
	await _ticks(5)
	check(shift.time_left < frozen, "le chrono repart après la pause")
	for id: String in ["diva", "oeuf"]:
		var other: Node3D = shift.geodes[1 if id == "diva" else 2]
		other.id = id
		other.bonus = 1.0
		if other.state < 2:
			shift.model.clear_cell(other.home)
		shift.store(other)
	# Une géode mangée pendant qu'elle parle ne doit pas casser les bulles suivantes.
	# L'affichage est figé pour que la géode disparaisse avant sa bulle, comme sur un PC qui rame.
	shift.hud.set_process(false)
	var talkers: Array = shift.geodes.slice(3, 8)
	for old in shift.hud.bubbles.values():
		old.node.queue_free()
	shift.hud.bubbles.clear()
	shift.spawn_critter()
	shift.critters[-1].loot = shift.geodes[-1]
	shift.say(shift.geodes[-1], "Au secours !")
	shift.eaten(shift.critters[-1])
	await process_frame
	await process_frame
	check(not is_instance_valid(shift.hud.bubbles.keys()[0]), "le test reproduit bien le cas")
	for talker in talkers:
		shift.say(talker, "Tu as vu ça ?")
	check(shift.hud.bubbles.size() == 4 and shift.hud.bubbles.has(talkers[-1]), "les bulles survivent à une géode mangée : %d" % shift.hud.bubbles.size())
	shift.hud.set_process(true)
	await _ticks(3)
	shift.time_left = 0.02
	shift.miner.pos = Vector2(Model.SHAFT, shift.cage + 0.05)
	for i in range(900):
		await physics_frame
		if shift.over:
			break
	check(shift.over, "le poste se termine quand le chrono tombe à zéro")
	for i in range(200):
		await process_frame
		if main.screen != shift:
			break
		await create_timer(0.02).timeout
	check(main.screen != shift and main.screen.has_method("price"), "on arrive à l'atelier")


func _workshop(main: Node, offer: Dictionary) -> void:
	var shop: Control = main.screen
	check(shop.result.reason == "remonte", "remonté à l'heure : %s" % shop.result.reason)
	check(shop.haul.size() >= 2, "le butin de l'ascenseur est à l'atelier")
	shop.haul.clear()
	for id: String in Data.GEODES:
		shop.haul.append({ "id": id, "value": 50, "health": 1.0, "row": 5 })
	var opened := 0
	while not shop.haul.is_empty():
		shop._choose(0)
		var mode: String = Data.GEODES[shop.haul[0].id].open
		shop._open()
		await process_frame
		var game: Control = null
		for child in shop.bench.get_children():
			if child is CrackGame:
				game = child
		check(game != null, "le jeu d'ouverture s'affiche : " + mode)
		if mode == "negocie":
			game.replies.get_child(0).pressed.emit()
		else:
			for i in range(400):
				if game.finished:
					break
				match mode:
					"jauge":
						if absf(game.cursor() - game.zone) < 0.02: game.press()
					"croise":
						if absf(game.cursor() - 0.5) < 0.03: game.press()
					"rythme":
						if absf(fposmod(game.time + 0.31, 0.62) - 0.31) < 0.02 and game.time > (game.beats + 1) * 0.6: game.press()
					"doux":
						if not game.holding: game.press()
						if game.pressure >= game.zone: game.release()
				game._process(1.0 / 60.0)
		check(game.finished, "l'ouverture se termine : " + mode)
		for i in range(140):
			if shop.stone != "":
				break
			await create_timer(0.02).timeout
		check(Data.STONES.has(shop.stone), "une pierre apparaît")
		check(shop.factor >= 0.9 or mode == "negocie", "bien joué, bien payé (%s) : %.2f" % [mode, shop.factor])
		var stones: int = main.run.stones.size()
		var gold: int = main.run.gold
		if opened < 6:
			shop._keep()
			if shop.choosing:
				shop._use_slot(2)
			check(main.run.stones.size() == mini(5, stones + 1), "la pierre est sertie, cinq au plus")
		else:
			shop._sell(shop.factor)
			check(main.run.gold > gold, "la vente rapporte")
		opened += 1
	main.run.gold = offer.quota + 95
	shop._refresh()
	shop._pay()
	check(main.run.gold == 95, "le quota est retiré")
	shop._buy("pioche")
	check(main.run.gear.get("pioche", 0) == 1 and main.run.gold == 95 - Data.GEAR.pioche.costs[0], "achat de la pioche")
	shop._buy("pioche")
	check(main.run.gear.pioche == 1, "pas d'achat à crédit")
	shop.closed.emit()
	await process_frame
	check(main.run.night == 2, "nuit suivante")


func _saves(main: Node) -> void:
	var again := Main.new()
	again.save_path = SAVE
	root.add_child(again)
	await process_frame
	check(again.run.get("night", 0) == 2 and again.run.stones == main.run.stones and again.run.gear == main.run.gear, "la semaine est retrouvée après relance")
	check(again.record.nights == 1, "le record est gardé")
	again.queue_free()
	var odd: Dictionary = Main.clean_run({ "night": 3, "stones": ["echo", "inconnue", "vide"], "gear": { "pioche": 99, "jetpack": 2 }, "gold": -5 })
	check(odd.stones == ["echo", "vide"] and odd.gear == { "pioche": 4 } and odd.gold == 0, "une sauvegarde bizarre est nettoyée")
	check(Main.clean_run("n'importe quoi").is_empty() and Main.clean_run({ }).is_empty(), "une sauvegarde illisible repart de zéro")


func _endings(main: Node) -> void:
	main.show_end(true)
	await process_frame
	check(not main.run.is_empty(), "après le CDI, on peut continuer")
	main.run.night = 6
	main.show_contracts()
	await process_frame
	check(main.offers()[1].quota > Data.quota(5, Data.CONTRACTS[1]), "les heures supplémentaires sont plus dures")
	main.show_end(false)
	await process_frame
	check(main.run.is_empty(), "viré, la semaine est effacée")
	main.show_title()
	await process_frame
