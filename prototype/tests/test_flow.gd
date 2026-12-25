extends SceneTree
## Parcourt le jeu comme un joueur : titre, histoire, base, mine, atelier, ardoise, boss, wagonnet, sauvegarde.
## godot --headless --path prototype -s tests/test_flow.gd

const Data = preload("res://data.gd")
const Story = preload("res://story.gd")
const Main = preload("res://main.gd")
const Career = preload("res://career.gd")
const Hub = preload("res://hub.gd")
const Shift = preload("res://shift.gd")
const Workshop = preload("res://workshop.gd")
const ScenePlayer = preload("res://scene_player.gd")
const CrackGame = preload("res://crack_game.gd")
const Model = preload("res://mine_model.gd")
const BossTest = preload("res://tests/test_boss.gd")
const WagonTest = preload("res://tests/test_wagon.gd")

const DT := 1.0 / 60.0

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


## Attend qu'une condition devienne vraie, sans jamais attendre pour toujours.
func _until(condition: Callable, frames: int = 400) -> bool:
	for i in range(frames):
		if condition.call():
			return true
		await process_frame
	return condition.call()


func _wipe() -> void:
	for suffix: String in ["", ".tmp", ".bak", ".backup"]:
		if FileAccess.file_exists(SAVE + suffix):
			DirAccess.remove_absolute(SAVE + suffix)


func _buttons(node: Node, into: Array[Button]) -> void:
	for child in node.get_children():
		if child is Button:
			into.append(child)
		_buttons(child, into)


func _go() -> void:
	_wipe()
	var main := Main.new()
	main.save_path = SAVE
	main.quick = true
	main.greeted = true
	root.add_child(main)
	await process_frame
	check(not main.has_save and main.screen is Control, "premier lancement : l'écran titre, sans carrière")
	main.new_career()
	if OS.has_environment("GRAINE"):
		main.career.s.seed = int(OS.get_environment("GRAINE"))
	await _until(func(): return main.screen is Hub)
	check(main.screen is Hub and main.career.s.seen.has("intro"), "nouvelle carrière : l'introduction passe, puis la base")
	await _story(main)
	await _first_base(main)
	var offer: Dictionary = main.career.offers()[0]
	await _shift(main, offer)
	await _workshop(main, offer)
	await _slate(main)
	await _saves(main)
	await _boss_and_wagon(main)
	await _whole_base(main)
	await _calendar(main)
	main.queue_free()
	await process_frame
	_wipe()
	print("%s : %d vérifications, %d échec(s)" % ["RÉUSSI" if failures == 0 else "ÉCHEC", checks, failures])
	quit(1 if failures else 0)


## Toutes les scènes, jouées pour de vrai : aucune ne doit rester bloquée ni montrer une variable oubliée.
func _story(main: Node) -> void:
	var values: Dictionary = main.vars()
	for id: String in Story.SCENES:
		var player := ScenePlayer.new()
		root.add_child(player)
		var ended: Array = []
		player.done.connect(func(): ended.append(id))
		player.play(Story.SCENES[id], values, main.sfx)
		var holes := 0
		for i in range(4000):
			if player.finished:
				break
			if player.full.contains("{") or player.full.contains("}"):
				holes += 1
			player.advance()
			player._process(0.25)
		check(player.finished and ended.size() == 1, "la scène « %s » va au bout" % id)
		check(holes == 0, "la scène « %s » n'oublie aucune variable : « %s »" % [id, player.full.left(60)])
		player.queue_free()
		await process_frame
	check(not main.sfx.muted, "le faux plantage rend le son")
	for line: String in Main.WINDOW_TITLES + Main.SUBTITLES:
		var text: String = main.fill(line)
		check(not text.contains("{"), "titre sans variable oubliée : " + text)


func _first_base(main: Node) -> void:
	var hub: Hub = main.screen
	var open: Array = []
	for entry: Array in Hub.TABS:
		if hub.available(entry):
			open.append(entry[0])
	check(open == ["descendre", "journal"], "la première nuit, la base n'a que le poste et le dossier : %s" % [open])
	for id: String in open:
		hub.open_tab(id)
		await process_frame
		check(hub.content.get_child_count() > 0, "l'onglet %s a du contenu" % id)
	hub.open_tab("descendre")
	await process_frame
	var buttons: Array[Button] = []
	_buttons(hub.content, buttons)
	check(buttons.size() >= 3, "trois contrats à signer : %d boutons" % buttons.size())


func _shift(main: Node, offer: Dictionary) -> void:
	main.screen.descend.emit(offer)
	await process_frame
	check(main.screen is Shift, "signer un contrat fait descendre à la mine")
	var shift: Shift = main.screen
	await _ticks(30)
	check(shift.miner.riding, "le mineur commence dans l'ascenseur")
	check(shift.quota == offer.quota and shift.site.id == "carriere", "le poste connaît son quota et son site")
	_key(KEY_S, true)
	await _ticks(90)
	_key(KEY_S, false)
	await _ticks(20)
	check(shift.cage > 4.0, "la touche bas fait descendre l'ascenseur : %.1f" % shift.cage)
	check(absf(shift.miner.pos.y - shift.cage) < 0.3, "le mineur descend avec lui")
	# Une grotte peut s'ouvrir ici selon la mine : on mure la paroi avant d'avancer.
	for y in range(6, 17):
		shift.model._put(Vector2i(Model.SHAFT + 2, y), Model.ROCK)
		shift.model.hp[shift.model.index(Vector2i(Model.SHAFT + 2, y))] = 2.0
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
	check(shift.model.kind_at(wall) == Model.EMPTY, "maintenir le clic casse la roche visée : case %s genre %d, mineur %s, visée %s, graine %d" % [wall, shift.model.kind_at(wall), shift.miner.pos, shift.mouse_world(), main.career.s.seed])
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
	# Les objets de poche : touches 1 à 4.
	shift.items = { "dynamite": 1, "sandwich": 1, "cafe": 1, "fusee": 1 }
	shift.hp = shift.max_hp - 1
	_key(KEY_2, true)
	await _ticks(3)
	_key(KEY_2, false)
	await _ticks(3)
	check(shift.hp == shift.max_hp and shift.items.sandwich == 0 and shift.used.get("sandwich", 0) == 1, "la touche 2 mange le sandwich et rend un casque")
	check(not shift.use_item("sandwich", Vector2.RIGHT), "pas de sandwich, pas de repas")
	check(shift.use_item("cafe", Vector2.RIGHT) and shift.caffeine > 0.0, "le café réveille")
	check(shift.use_item("dynamite", Vector2.RIGHT) and shift.model.fuses.size() == 1, "la dynamite se pose")
	shift.miner.pos = Vector2(Model.SHAFT + 6.0, shift.cage + 0.3)
	shift.model.fuses.clear()
	check(shift.use_item("fusee", Vector2.RIGHT) and absf(shift.miner.pos.x - Model.SHAFT) < 0.1, "le câble de secours ramène à l'ascenseur")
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
	check(shift.time_left == frozen and main.pause_menu != null, "la pause arrête le chrono")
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
	# Chaque bestiole du jeu doit pouvoir naître, bouger et mourir sans erreur.
	for kind: String in Data.CRITTERS:
		var critter: Node3D = shift.spawn_critter(kind, shift.miner.pos + Vector2(2.0, 0.0))
		check(critter != null and critter.kind == kind, "la bestiole %s apparaît" % kind)
	await _ticks(40)
	for critter in shift.critters.duplicate():
		if is_instance_valid(critter):
			critter.queue_free()
	shift.critters.clear()
	shift.time_left = 0.02
	shift.miner.pos = Vector2(Model.SHAFT, shift.cage + 0.05)
	var ends: Array = []
	shift.finished.connect(func(result: Dictionary): ends.append(result.reason))
	for i in range(900):
		await physics_frame
		if not ends.is_empty():
			break
	check(ends == ["remonte"], "le poste se termine quand le chrono tombe à zéro : %s" % [ends])
	await _until(func(): return main.screen is Workshop, 600)
	check(main.screen is Workshop, "on arrive à l'atelier")


func _workshop(main: Node, offer: Dictionary) -> void:
	var shop: Workshop = main.screen
	var career: Career = main.career
	var s: Dictionary = career.s
	check(shop.result.reason == "remonte", "remonté à l'heure : %s" % shop.result.reason)
	check(shop.haul.size() >= 2, "le butin de l'ascenseur est à l'atelier")
	check(s.items.is_empty() or int(s.items.get("sandwich", 0)) == 0, "les objets consommés en bas ne reviennent pas")
	shop.haul.clear()
	for id: String in Data.GEODES:
		shop.haul.append({ "id": id, "value": 50, "claimed": 50, "health": 1.0, "row": 5 })
	var opened := 0
	while not shop.haul.is_empty():
		shop._choose(0)
		var id: String = shop.haul[0].id
		var mode: String = Data.GEODES[id].open
		shop._open()
		await process_frame
		var game: Control = null
		for child in shop.bench.get_children():
			if child is CrackGame:
				game = child
		check(game != null, "le jeu d'ouverture s'affiche : " + mode)
		if game == null:
			shop._settled("coin")
			continue
		if mode == "negocie":
			check(CrackGame.TALKS.has(id), "%s a ses propres questions" % id)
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
				game._process(DT)
		check(game.finished, "l'ouverture se termine : " + mode)
		for i in range(140):
			if shop.stone != "":
				break
			await create_timer(0.02).timeout
		check(Data.STONES.has(shop.stone), "une pierre apparaît pour %s : « %s »" % [id, shop.stone])
		check(shop.factor >= 0.9 or mode == "negocie", "bien joué, bien payé (%s) : %.2f" % [mode, shop.factor])
		var stones: int = s.stones.size()
		var gold: int = s.gold
		if opened < career.slots() + 2:
			shop._keep()
			if shop.choosing:
				shop._use_slot(1)
			check(s.stones.size() == mini(career.slots(), stones + 1), "la pierre est sertie, sans dépasser les emplacements")
		else:
			shop._sell(shop.factor)
			check(s.gold > gold, "la vente rapporte")
		opened += 1
	check(s.stats.sold > 0 and opened == Data.GEODES.size(), "toutes les géodes s'ouvrent, le dossier compte les ventes")
	s.gold = offer.quota + 95
	shop._refresh()
	shop._pay()
	check(s.gold == 95 and shop.paid and shop.phase == "bilan", "le quota est retiré, le bilan s'affiche")
	shop.closed.emit(shop.paid)
	await _until(func(): return main.screen is Hub)
	check(main.screen is Hub and s.night == 2 and s.step == 2, "retour à la base, nuit suivante")
	check(s.seen.has("nuit_2") and not s.seen.has("ardoise"), "la scène de la deuxième nuit est passée")
	check((main.screen as Hub).available(Hub.TABS[1]), "le magasin ouvre la deuxième nuit")


## Un quota raté : pas de fin de partie, mais une ardoise, des intérêts et une scène.
func _slate(main: Node) -> void:
	var career: Career = main.career
	var s: Dictionary = career.s
	var offer: Dictionary = career.offers()[1]
	s.gold = 10
	var debt: int = s.debt
	main.show_workshop({ "reason": "ko", "gold": 0, "geodes": [], "stats": { "blocks": 12 }, "elapsed": 80.0, "found": [], "used": { }, "seized": 0 }, offer)
	await process_frame
	var shop: Workshop = main.screen
	check(shop.owed() > 0, "sans butin, il manque de l'or")
	shop._pay()
	check(not shop.paid and s.gold == 0 and s.debt > debt and s.stats.missed == 1, "le reste part sur l'ardoise : dette %d → %d" % [debt, s.debt])
	shop.closed.emit(shop.paid)
	await _until(func(): return main.screen is Hub)
	check(main.screen is Hub and s.night == 3 and s.seen.has("ardoise"), "pas de fin de partie : la scène de l'ardoise, puis la nuit 3")
	check(s.stats.kos == 1, "le K.-O. est au dossier")


func _saves(main: Node) -> void:
	var s: Dictionary = main.career.s
	main._save()
	var again := Main.new()
	again.save_path = SAVE
	again.quick = true
	again.greeted = true
	root.add_child(again)
	await process_frame
	var t: Dictionary = again.career.s
	check(again.has_save and t.night == s.night and t.stones == s.stones and t.debt == s.debt and t.seen == s.seen, "la carrière est retrouvée après relance")
	check(str(t.market) == str(s.market) and t.seed == s.seed, "la Bourse et la graine aussi")
	again.enter_hub()
	await _until(func(): return again.screen is Hub)
	check(again.screen is Hub, "« Reprendre » mène à la base")
	again.queue_free()
	await process_frame
	# Un fichier abîmé ne doit pas empêcher le jeu de démarrer.
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_string("ceci n'est pas une sauvegarde")
	file.close()
	var broken := Main.new()
	broken.save_path = SAVE
	broken.quick = true
	broken.greeted = true
	root.add_child(broken)
	await process_frame
	check(broken.screen is Control and broken.career != null, "une sauvegarde illisible n'empêche pas de jouer")
	broken.queue_free()
	await process_frame
	main._save()


## Le boss du premier site, puis le wagonnet vers le deuxième, dans le vrai enchaînement du jeu.
func _boss_and_wagon(main: Node) -> void:
	var career: Career = main.career
	var s: Dictionary = career.s
	s.step = Data.STEPS
	s.boss_ready = true
	# Perdre ne coûte rien.
	main._boss_over({ "won": false, "used": { } })
	await _until(func(): return main.screen is Hub)
	check(s.boss_tries == 1 and s.boss_ready and s.chapter == 0 and s.seen.has("boss_perdu"), "un boss perdu : retour à la base, on réessaie quand on veut")
	s.gear["pioche"] = 10
	s.gear["casque"] = Data.GEAR.casque.max
	s.items = { "sandwich": 2, "dynamite": 2 }
	(main.screen as Hub).fight.emit()
	var boss_script: GDScript = load("res://boss.gd")
	await _until(func(): return main.screen != null and main.screen.get_script() == boss_script)
	check(main.screen.get_script() == boss_script and s.seen.has("boss_reine_avant"), "la scène d'avant-combat, puis l'arène")
	if main.screen.get_script() != boss_script:
		return
	var fight: Node = main.screen
	fight.set_physics_process(false)
	var ends: Array = []
	fight.finished.connect(func(result: Dictionary): ends.append(result))
	var fighter := BossTest.Bot.new(2, true, false, 5)
	for i in range(60 * 240):
		if not ends.is_empty():
			break
		fight.tick(DT, fighter.think(fight, DT))
		if i % 40 == 0:
			fight._process(DT * 40.0)
	check(not ends.is_empty() and ends[0].get("won", false), "une bonne pioche vient à bout de la Reine Grignote")
	var wagon_script: GDScript = load("res://wagon.gd")
	await _until(func(): return main.screen != null and main.screen.get_script() == wagon_script)
	check(main.screen.get_script() == wagon_script and s.flags.get("wagon", false), "boss battu : tickets resto, puis le wagonnet")
	check(s.seen.has("boss_reine_apres") and s.seen.has("wagon") and s.tr >= career.boss_reward(), "les scènes d'après-combat sont passées")
	if main.screen.get_script() != wagon_script:
		return
	# Quitter pendant le trajet ne doit pas faire perdre le voyage : on recharge, on repart dans le wagonnet.
	main._save()
	var again := Main.new()
	again.save_path = SAVE
	again.quick = true
	again.greeted = true
	root.add_child(again)
	await process_frame
	again.enter_hub()
	await _until(func(): return again.screen != null and again.screen.get_script() == wagon_script)
	check(again.screen.get_script() == wagon_script, "une partie quittée avant le wagonnet y reprend")
	again.queue_free()
	await process_frame
	var ride: Node = main.screen
	ride.set_physics_process(false)
	var arrivals: Array = []
	ride.finished.connect(func(result: Dictionary): arrivals.append(result))
	var driver := WagonTest.Robot.new(2, 3)
	var gold: int = s.gold
	for i in range(60 * 150):
		if not arrivals.is_empty():
			break
		ride.tick(DT, driver.think(ride, DT))
		if i % 12 == 0:
			ride._process(DT * 12.0)
	check(not arrivals.is_empty(), "le wagonnet arrive")
	await _until(func(): return main.screen is Hub)
	check(main.screen is Hub and s.chapter == 1 and s.step == 1 and not s.boss_ready, "terminus : le deuxième site")
	check(career.site().id == "egouts" and s.seen.has("chapitre_1") and not s.flags.has("wagon"), "la scène d'arrivée aux Égouts est passée")
	check(arrivals.is_empty() or s.gold == gold + int(arrivals[0].get("gold", 0)), "les pépites du trajet sont encaissées")
	# Une mine du nouveau site se lance et tourne.
	(main.screen as Hub).descend.emit(career.offers()[0])
	await process_frame
	var shift: Shift = main.screen
	check(shift.site.id == "egouts", "la mine suivante est aux Égouts")
	await _ticks(60)
	shift._finish("remonte")
	await _until(func(): return main.screen is Workshop, 600)
	var shop: Workshop = main.screen
	shop._pay()
	shop.closed.emit(shop.paid)
	await _until(func(): return main.screen is Hub)
	check(main.screen is Hub, "et on en revient")


## Une carrière avancée : tous les services ouverts, on appuie sur tout.
func _whole_base(main: Node) -> void:
	var career: Career = main.career
	var s: Dictionary = career.s
	s.chapter = 3
	s.step = 2
	s.night = 18
	s.debt = 0
	s.gold = 50000000
	s.tr = 40
	s.boss_ready = false
	s.event = -1
	s.vault = [{ "id": "diva", "value": 400, "health": 1.0 }, { "id": career.site().geodes.keys()[0], "value": 900, "health": 0.8 }]
	s.orders = [{ "id": "diva", "count": 1, "got": 0, "pay": 900, "tr": 1, "left": 2 }]
	main.show_hub()
	await process_frame
	var hub: Hub = main.screen
	for entry: Array in Hub.TABS:
		var id: String = entry[0]
		check(hub.available(entry), "au chapitre 4, le service %s est ouvert" % id)
		hub.open_tab(id)
		await process_frame
		check(hub.content.get_child_count() > 0, "l'onglet %s a du contenu" % id)
		if id == "descendre":
			continue
		# On appuie une fois sur chaque bouton de l'onglet, dans l'ordre : rien ne doit casser ni devenir négatif.
		var count: Array[Button] = []
		_buttons(hub.content, count)
		for i in range(count.size()):
			var now: Array[Button] = []
			_buttons(hub.content, now)
			if i < now.size() and not now[i].disabled:
				now[i].pressed.emit()
				await process_frame
			if main.screen != hub:
				break
		check(main.screen == hub, "l'onglet %s ne fait pas quitter la base" % id)
		check(s.gold >= 0 and s.debt >= 0 and s.tr >= 0, "après l'onglet %s : or %d, dette %d, tickets %d" % [id, s.gold, s.debt, s.tr])
		if main.screen != hub:
			return
	check(career.gear("pioche") >= 11 and not s.perks.is_empty() and career.income() > 0, "les boutons achètent vraiment : pioche %d, rente %d" % [career.gear("pioche"), career.income()])
	# Les événements de la base : chaque choix se lit et se ferme.
	for index in range(Story.EVENTS.size()):
		s.gold = maxi(s.gold, 100000)
		hub._show_event(index)
		await process_frame
		var choices: Array[Button] = []
		_buttons(hub.modal, choices)
		check(choices.size() == Story.EVENTS[index].choices.size(), "événement %d : un bouton par choix" % index)
		choices[index % choices.size()].pressed.emit()
		await process_frame
		var close: Array[Button] = []
		_buttons(hub.modal, close)
		check(close.size() == 1, "événement %d : un bouton pour refermer" % index)
		close[0].pressed.emit()
		await process_frame
		await process_frame
		check(hub.modal == null, "événement %d : la fenêtre se referme" % index)
	# La faillite, pour qui a tout raté.
	s.debt = career.debt_limit() * 3
	hub.open_tab("banque")
	await process_frame
	var bank: Array[Button] = []
	_buttons(hub.content, bank)
	var found := false
	for button in bank:
		if button.text.contains("Tout plaquer"):
			found = true
			button.pressed.emit()
	await process_frame
	check(found and s.debt < career.debt_limit() and s.stats.bankruptcies == 1, "la banque propose la faillite aux surendettés")
	# Les heures sup : au-delà des huit sites, le jeu continue.
	s.chapter = Data.BIOMES.size() + 3
	s.step = 3
	s.debt = 0
	check(career.endless() and career.site().id == Data.BIOMES[3].id, "après les huit sites, on repart pour un tour")
	main.show_hub()
	await process_frame
	(main.screen as Hub).descend.emit(career.offers()[2])
	await process_frame
	var shift: Shift = main.screen
	check(shift.site.id == Data.BIOMES[3].id and shift.model.scale > 100.0, "les heures sup sont plus dures : roche ×%.0f" % shift.model.scale)
	await _ticks(90)
	shift._finish("oublie")
	await _until(func(): return main.screen is Workshop, 600)
	var shop: Workshop = main.screen
	check(shop.fee > 0, "se faire oublier en bas coûte le brancard")
	shop._pay()
	shop.closed.emit(shop.paid)
	await _until(func(): return main.screen is Hub)
	check(main.screen is Hub, "retour à la base après les heures sup")


## Le jeu regarde l'horloge : une longue absence rapporte la rente, plafonnée.
func _calendar(main: Node) -> void:
	var career: Career = main.career
	var s: Dictionary = career.s
	s.sites["kevin"] = maxi(3, int(s.sites.get("kevin", 0)))
	s.seen.erase("retour")
	s.last_seen = int(Time.get_unix_time_from_system()) - 3600 * 30
	var gold: int = s.gold
	var hello: Dictionary = main._greetings()
	check(hello.scenes.has("retour") and main.away.hours > 29.0, "trente heures d'absence : le jeu le remarque")
	check(s.gold > gold, "et la rente est tombée pendant ce temps : +%d" % (s.gold - gold))
	var now := Time.get_datetime_dict_from_system()
	var christmas: bool = now.month == 12 and now.day in [24, 25]
	check(hello.scenes.has("noel") == christmas and hello.medals.has("noel") == christmas, "Noël n'arrive qu'à Noël")
	check(main._greetings().scenes.has("noel") == false, "et une seule fois par an")
	var values: Dictionary = main.vars()
	for key: String in ["joueur", "heure", "temps", "blocs", "ko", "dette", "or", "dossier", "date", "tour", "absence", "gain"]:
		check(values.has(key) and str(values[key]) != "", "variable d'histoire « %s »" % key)
	main.show_title()
	await process_frame
	check(main.screen is Control and main.has_save, "retour au titre, la carrière attend")
