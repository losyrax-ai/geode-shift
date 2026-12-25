extends SceneTree
## Règles de la mine et des pierres, sans image.
## godot --headless --path prototype -s tests/test_logic.gd

const Data = preload("res://data.gd")
const Model = preload("res://mine_model.gd")
const Pick = preload("res://pick.gd")
const Story = preload("res://story.gd")
const Career = preload("res://career.gd")

var failures := 0
var checks := 0


func _init() -> void:
	_test_generation()
	_test_falling_and_gas()
	_test_water()
	_test_stones()
	_test_combos()
	_test_data()
	_test_sites()
	_test_story()
	_test_career()
	_test_long_career()
	print("%s : %d vérifications, %d échec(s)" % ["RÉUSSI" if failures == 0 else "ÉCHEC", checks, failures])
	quit(1 if failures > 0 else 0)


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("ÉCHEC : " + label)


func _filled(hp: float = 3.0) -> Model:
	var model := Model.new()
	model.generate(1, 1)
	for y in range(Model.H):
		for x in range(Model.W):
			var i := y * Model.W + x
			var border := x == 0 or x == Model.W - 1 or y == Model.H - 1
			model.kinds[i] = Model.WALL if border else Model.ROCK
			model.hp[i] = hp
			model.max_hp[i] = hp
	model.geode_spots.clear()
	return model


func _pick(model: Model, stones: Array, power: float = 1.0) -> Pick:
	var pick := Pick.new()
	pick.model = model
	pick.stones.assign(stones)
	pick.power = power
	pick.rng.seed = 7
	pick.player = Vector2i(9, 20)
	return pick


func _count_empty(model: Model) -> int:
	return model.kinds.count(Model.EMPTY)


func _test_generation() -> void:
	for night in range(1, 6):
		for seed_value in range(1, 13):
			var model := Model.new()
			model.generate(seed_value, night, ["rien", "fuites", "grisou", "bavards"][seed_value % 4])
			for y in range(model.lift_row + 1):
				if model.solid(Vector2i(Model.SHAFT, y)):
					check(false, "puits bouché")
			var reachable := 0
			var pairs := { }
			for spot in model.geode_spots:
				check(model.kind_at(spot.cell) == Model.GEODE, "géode absente de la grille")
				check(Data.GEODES.has(spot.id), "géode inconnue")
				if spot.cell.y <= model.lift_row + 5:
					reachable += 1
				if spot.pair != "":
					pairs[spot.pair] = pairs.get(spot.pair, 0) + 1
			check(reachable >= 6, "nuit %d graine %d : %d géodes accessibles" % [night, seed_value, reachable])
			for pair in pairs:
				check(pairs[pair] == 2, "couple dépareillé")
	var a := Model.new()
	var b := Model.new()
	a.generate(42, 3)
	b.generate(42, 3)
	check(a.kinds == b.kinds, "même graine, même mine")


func _test_falling_and_gas() -> void:
	var model := _filled()
	var loose := Vector2i(10, 20)
	model._put(loose, Model.LOOSE)
	model.damage(Vector2i(10, 21), 99, "test")
	model.damage(Vector2i(10, 22), 99, "test")
	for i in range(120):
		model.tick(1.0 / 60)
	check(model.kind_at(loose) == Model.EMPTY and model.kind_at(Vector2i(10, 22)) == Model.LOOSE, "le gravier tombe au fond")
	check(model.falling.is_empty(), "plus rien ne tombe")
	model = _filled()
	model._put(Vector2i(10, 20), Model.GAS)
	var blasts := []
	model.blast.connect(func(cell, _radius, _kind): blasts.append(cell))
	model.damage(Vector2i(10, 20), 99, "test")
	for i in range(60):
		model.tick(1.0 / 60)
	check(blasts.is_empty(), "le grisou laisse le temps de fuir")
	for i in range(60):
		model.tick(1.0 / 60)
	check(blasts.size() == 1 and _count_empty(model) > 8, "le grisou explose")


func _test_water() -> void:
	var model := _filled()
	for y in range(10, 16):
		model.clear_cell(Vector2i(10, y))
	for x in range(8, 13):
		model.clear_cell(Vector2i(x, 15))
	for i in range(3):
		model.pour(Vector2i(10, 10), 1.0)
		for k in range(60):
			model.tick(1.0 / 60)
	var total := 0.0
	for i in model.water:
		total += model.water[i]
		check(model.cell_of(i).y >= 14, "l'eau descend")
	check(total > 1.8 and total <= 3.01, "l'eau ne se crée pas : %.2f" % total)
	model._put(Vector2i(10, 16), Model.EMBER)
	var steam := []
	model.blast.connect(func(_cell, _radius, kind): steam.append(kind))
	for k in range(30):
		model.tick(1.0 / 60)
	check(steam.has("vapeur"), "l'eau sur la braise fait de la vapeur")


func _test_stones() -> void:
	var cell := Vector2i(10, 20)
	var right := Vector2i.RIGHT
	var model := _filled(2.0)
	var pick := _pick(model, [])
	check(not pick.swing(cell, right).broken and pick.swing(cell, right).broken, "deux coups cassent un bloc de 2")
	model = _filled(1.0)
	pick = _pick(model, ["echo"])
	for i in range(3):
		pick.swing(Vector2i(10 + i, 20), right)
	check(_count_empty(model) == 5, "l'écho frappe deux blocs plus loin au troisième coup : %d" % _count_empty(model))
	model = _filled(1.0)
	pick = _pick(model, ["miroir"])
	pick.swing(cell, right)
	check(not model.solid(Vector2i(8, 20)), "l'alliance frappe à l'opposé")
	model = _filled(1.5)
	pick = _pick(model, ["larme"])
	check(pick.swing(cell, right).broken, "la roche mouillée prend le double")
	model = _filled(3.0)
	pick = _pick(model, ["braise"])
	pick.swing(cell, right)
	for i in range(180):
		pick.tick(1.0 / 60)
	check(not model.solid(cell), "le feu finit le bloc")
	model = _filled(1.0)
	pick = _pick(model, ["cupide"])
	var gold := []
	pick.gold_bonus.connect(func(_c, amount, _j): gold.append(amount))
	pick.swing(cell, right)
	check(gold == [1], "la citrine paie")
	pick.gold_seen = 90
	check(is_equal_approx(pick.damage_now(), 1.5), "la citrine renforce : %.2f" % pick.damage_now())
	model = _filled(4.0)
	pick = _pick(model, ["metronome"])
	pick.clock = 1.0
	pick.swing(cell, right)
	pick.clock = 1.5
	check(pick.swing(cell, right).broken, "le rythme double puis triple")
	pick.clock = 1.75
	pick.swing(cell, right)
	check(pick.chain == 0, "hors rythme, la série retombe")
	model = _filled(1.0)
	pick = _pick(model, ["trilobite"])
	for i in range(100):
		pick.tick(1.0 / 60)
	check(_count_empty(model) == 0, "le trilobite a besoin d'un accès")
	model.clear_cell(pick.player)
	for i in range(300):
		pick.tick(1.0 / 60)
	check(_count_empty(model) >= 3, "le trilobite creuse")
	model = _filled(0.7)
	pick = _pick(model, ["vide"])
	pick.swing(cell, right)
	check(_count_empty(model) > 10, "le vide enchaîne")
	model = _filled(1.0)
	pick = _pick(model, ["fer"])
	pick.swing(cell, right)
	check(_count_empty(model) >= 3, "l'éclat casse plus loin")
	model = _filled(1.0)
	pick = _pick(model, ["doigt"])
	var results := { "gold": 0, "cave": 0 }
	pick.gold_bonus.connect(func(_c, _a, jackpot): results.gold += int(jackpot))
	pick.cave_in.connect(func(_c): results.cave += 1)
	for i in range(300):
		pick._choose_mark()
		if model.breakable(pick.mark):
			var marked: Vector2i = pick.mark
			pick.swing(marked, right)
			model._put(marked, Model.ROCK)
			model.hp[model.index(marked)] = 1.0
	check(results.gold > results.cave and results.cave > 40, "Jarder a raison deux fois sur trois : %s" % results)


func _test_combos() -> void:
	var model := _filled(6.0)
	var pick := _pick(model, ["larme", "braise"])
	var steam := []
	model.blast.connect(func(_c, _r, kind): steam.append(kind))
	pick.swing(Vector2i(10, 20), Vector2i.RIGHT)
	check(steam.has("vapeur"), "larme et braise font exploser")
	# Le pire assemblage possible doit rester borné et rapide.
	var ids := Data.STONES.keys()
	var slowest := 0
	for a in range(ids.size()):
		for b in range(ids.size()):
			model = _filled(1.0)
			pick = _pick(model, [ids[a], ids[b], ids[b], "vide", "fer"], 5.0)
			model.clear_cell(pick.player)
			var start := Time.get_ticks_usec()
			for i in range(6):
				pick.swing(Vector2i(10, 20 + i), Vector2i.RIGHT)
			slowest = maxi(slowest, (Time.get_ticks_usec() - start) / 6)
			check(pick.biggest_chain <= Pick.CHAIN_LIMIT + 1, "réaction en chaîne bornée")
	check(slowest < 8000, "un coup reste sous 8 ms : %d µs" % slowest)
	print("coup le plus lent : %d µs" % slowest)
	model = _filled(1.0)
	model._put(Vector2i(10, 20), Model.GEODE)
	var hits := []
	model.geode_hit.connect(func(_c, source): hits.append(source))
	pick = _pick(model, ["vide", "larme", "braise"], 9.0)
	pick.swing(Vector2i(11, 20), Vector2i.RIGHT)
	check(hits.is_empty() and model.kind_at(Vector2i(10, 20)) == Model.GEODE, "les effets épargnent les géodes")
	pick.swing(Vector2i(10, 20), Vector2i.RIGHT)
	check(hits.has("pioche"), "un coup direct blesse la géode")


func _test_data() -> void:
	for id in Data.GEODES:
		var stone: String = Data.GEODES[id].stone
		check(stone == "" or Data.STONES.has(stone), "pierre inconnue pour " + id)
	for id in Data.COMMON_STONES:
		check(Data.STONES.has(id), "pierre commune inconnue " + id)
	check(Data.STONES.size() == 24, "vingt-quatre pierres")
	check(Data.QUOTAS.size() == Data.STEPS and Data.LATER_QUOTAS.size() == Data.STEPS, "un quota par nuit")


## Chaque site doit donner une mine jouable : puits libre, géodes du cru, salles secrètes hors du puits.
func _test_sites() -> void:
	for chapter in range(Data.BIOMES.size() + 2):
		Data.enter(chapter)
		var site: Dictionary = Data.biome()
		for step in [1, 3, 5]:
			var model := Model.new()
			model.generate(100 + chapter * 7 + step, step, "rien", { "rooms": 3 })
			for y in range(model.lift_row + 1):
				if model.solid(Vector2i(Model.SHAFT, y)):
					check(false, "%s : puits bouché" % site.id)
			var local := 0
			for spot in model.geode_spots:
				check(Data.GEODES.has(spot.id), "%s : géode inconnue %s" % [site.id, spot.id])
				if site.geodes.has(spot.id):
					local += 1
			check(model.geode_spots.size() >= 10, "%s nuit %d : %d géodes" % [site.id, step, model.geode_spots.size()])
			check(local >= 3, "%s nuit %d : %d géodes du cru" % [site.id, step, local])
			check(model.rooms.size() >= 2, "%s nuit %d : %d salles secrètes" % [site.id, step, model.rooms.size()])
			for room: Vector2i in model.rooms:
				check(absi(room.x - Model.SHAFT) >= 7, "%s : salle dans le puits" % site.id)
				check(model.kind_at(room) == Model.EMPTY, "%s : salle pleine" % site.id)
			check(is_equal_approx(model.scale, Data.hp_scale(chapter)), "%s : la roche durcit avec le chapitre" % site.id)
	Data.enter(0)
	check(Data.quota(1, 1, Data.CONTRACTS[1]) > Data.quota(0, 1, Data.CONTRACTS[1]), "les quotas montent d'un chapitre à l'autre")
	check(Data.value_scale(200) == Data.value_scale(45), "les nombres plafonnent")
	check(Data.money(1250) == "1 250" and Data.money(38400) == "38,4 k" and Data.money(2100000) == "2,10 M", "les montants sont lisibles")


## L'histoire ne doit citer que des gens, des scènes et des sons qui existent.
func _test_story() -> void:
	for id: String in Story.SCENES:
		for step: Array in Story.SCENES[id]:
			var who: String = step[0]
			check(who.begins_with("@") or Story.PEOPLE.has(who), "scène %s : personnage inconnu %s" % [id, who])
			check(step.size() == 2 and step[1] is String, "scène %s : réplique mal formée" % id)
			if who.begins_with("@"):
				check(who in ["@son", "@plantage", "@generique", "@titre"], "scène %s : commande inconnue %s" % [id, who])
	for progress: int in Career.BEATS:
		check(Story.SCENES.has(Career.BEATS[progress]), "scène d'étape manquante : %s" % Career.BEATS[progress])
	for site: Dictionary in Data.BIOMES:
		check(Story.SCENES.has("boss_%s_avant" % site.boss) and Story.SCENES.has("boss_%s_apres" % site.boss), "scènes du boss %s" % site.boss)
		check(Story.BARKS.has(site.id), "répliques d'interphone pour %s" % site.id)
		for id: String in site.geodes:
			check(Data.GEODES.has(id), "%s : géode inconnue %s" % [site.id, id])
		for id: String in site.critters:
			check(Data.CRITTERS.has(id), "%s : bestiole inconnue %s" % [site.id, id])
	for id: String in ["heures_sup", "ardoise", "huissier", "dette_zero", "retour", "noel", "nuit_blanche", "patron", "tout", "boss_perdu", "wagon"]:
		check(Story.SCENES.has(id), "scène manquante : %s" % id)
	for id: String in Story.PEOPLE:
		var person: Dictionary = Story.PEOPLE[id]
		check(person.has("name") and person.has("color") and person.voice.size() == 2, "personnage incomplet : %s" % id)
		check(person.kind != "geode" or Data.GEODES.has(person.get("geode", "")), "portrait de géode inconnu : %s" % id)
	for tab: String in ["descendre", "magasin", "bourse", "sites", "banque", "noir", "ce", "journal", "commandes"]:
		check(Story.TALK.has(tab) and Story.PEOPLE.has(Story.TALK[tab][0]) and not Story.TALK[tab][1].is_empty(), "accueil du service %s" % tab)
	for topic: String in Story.BARKS:
		for line: String in Story.BARKS[topic]:
			check(line.substr(1, 1) == "|" and "cjmk".contains(line.substr(0, 1)), "interphone %s : réplique sans voix « %s »" % [topic, line.left(20)])
	for i in range(Story.EVENTS.size()):
		var event: Dictionary = Story.EVENTS[i]
		check(Story.PEOPLE.has(event.who) and event.choices.size() >= 2, "événement %d mal formé" % i)
		for choice: Dictionary in event.choices:
			check(choice.has("label") and (choice.has("text") or choice.has("gamble") or choice.has("lottery")), "événement %d : choix sans suite" % i)
			check(not choice.has("item") or Data.ITEMS.has(choice.item), "événement %d : objet inconnu" % i)
	for news: Dictionary in Story.NEWS:
		check(news.id in ["", "-"] or Data.GEODES.has(news.id), "dépêche sur une géode inconnue : %s" % news.id)
	for medal: Dictionary in Data.MEDALS:
		check(medal.stat == "" or Career.STATS.has(medal.stat), "médaille %s : compteur inconnu %s" % [medal.id, medal.stat])
	for id: String in Data.GEODES:
		check(Story.ORDER_WHY.has(id) or id == "dragon", "Mamie ne sait pas pourquoi elle veut %s" % id)
	if ResourceLoader.exists("res://vitrine.gd"):
		var vitrine: GDScript = load("res://vitrine.gd")
		for site: Dictionary in Data.BIOMES:
			check(vitrine.ids_for(site.id).size() >= 3, "au moins trois vitrines pour %s" % site.id)
	if ResourceLoader.exists("res://boss_defs.gd"):
		var defs: GDScript = load("res://boss_defs.gd")
		for site: Dictionary in Data.BIOMES:
			check(defs.BOSSES.has(site.boss), "boss sans combat : %s" % site.boss)


## L'économie, sans jouer une seule nuit de mine.
func _test_career() -> void:
	var career := Career.new(Career.fresh(42))
	var s: Dictionary = career.s
	check(s.debt == Data.START_DEBT and s.gold == 0 and career.progress() == 1, "on commence endetté et à la première nuit")
	check(not career.bailiff() and career.credit() > 0, "la dette de départ n'attire pas l'huissier")
	check(not career.unlocked("magasin") and not career.unlocked("bourse"), "les services ouvrent peu à peu")
	var offers := career.offers()
	check(offers.size() == 3 and offers[0].twist == "rien", "trois contrats, le premier sans surprise")
	check(str(offers) == str(career.offers()), "les contrats d'une nuit ne changent pas quand on revient les voir")
	check(career.pending_scenes() == ["intro"], "l'histoire commence par l'introduction : %s" % [career.pending_scenes()])
	career.mark_seen("intro")
	check(career.pending_scenes().is_empty(), "une scène ne passe qu'une fois")
	# Vendre : le cours baisse à chaque vente et la prime du contrat s'ajoute.
	var geode := { "id": "diva", "value": 100, "health": 1.0 }
	check(career.price(geode, 1.0) == 100 and career.price(geode, 1.0, 0.3) == 130, "prix de base et prime")
	var first := career.sell(geode, 1.0)
	var second := career.sell(geode, 1.0)
	check(first == 100 and second == 94 and s.gold == 194 and s.stats.sold == 2, "chaque vente fait baisser le cours : %d puis %d" % [first, second])
	# Le quota : payé, ou sur l'ardoise avec majoration.
	check(career.pay_quota(150).paid and s.gold == 44, "le quota se paie")
	var missed := career.pay_quota(144)
	check(not missed.paid and missed.short == 100 and missed.added == 125 and s.gold == 0 and s.debt == Data.START_DEBT + 125, "un quota raté part sur l'ardoise, majoré d'un quart")
	# Le coffre.
	for i in range(career.vault_size()):
		check(career.store(geode), "le coffre accepte jusqu'à sa taille")
	check(not career.store(geode), "le coffre plein refuse")
	s.market.diva = 2.0
	check(career.sell_from_vault(0) == roundi(100 * 2.0 * Career.VAULT_PRICE), "vendre au plus haut depuis le coffre, moins la commission")
	# Les commandes de Mamie.
	s.orders = [{ "id": "diva", "count": 2, "got": 0, "pay": 500, "tr": 1, "left": 3 }]
	check(career.wants("diva") and not career.wants("couple"), "Mamie sait ce qu'elle veut")
	check(career.deliver(geode).has("partial"), "une livraison partielle ne paie pas encore")
	var gold_before: int = s.gold
	var done := career.deliver(geode)
	check(done.get("pay", 0) == 500 and s.gold == gold_before + 500 and s.tr == 1 and s.orders.is_empty(), "la commande complète paie et donne un ticket")
	check(career.deliver(geode).is_empty(), "plus de commande, plus de livraison")
	# Achats.
	s.gold = 100000
	check(career.buy_gear("pioche") and career.gear("pioche") == 1 and s.gold == 100000 - Data.gear_cost("pioche", 0), "la pioche s'achète")
	check(Data.gear_cost("pioche", 5) > Data.gear_cost("pioche", 4), "chaque niveau coûte plus cher")
	for i in range(9):
		career.buy_item("dynamite")
	check(s.items.dynamite == career.item_limit(), "les poches ont un fond")
	s.chapter = 1
	check(career.buy_site("kevin") and career.buy_site("kevin") and career.income() > 0, "les stagiaires rapportent")
	var income := career.income()
	check(career.buy_site("kevin") and career.income() > income, "plus de stagiaires, plus de rente")
	check(not career.buy_site("tourisme"), "une installation lointaine reste fermée")
	s.tr = 3
	check(career.buy_perk("nego") and career.sale_bonus() > 1.0, "un avantage du comité améliore les ventes")
	# Banque.
	s.debt = 0
	s.gold = 0
	var loan := career.borrow(career.loan_step())
	check(loan > 0 and s.gold == loan and s.debt == loan, "emprunter donne de l'or et de la dette")
	check(career.repay(loan) == loan and s.debt == 0 and s.gold == 0, "rembourser efface la dette")
	s.debt = career.debt_limit() + 1
	check(career.bailiff() and career.credit() == 0, "trop de dette : l'huissier descend, le crédit est coupé")
	check(not career.buy_share(), "pas de parts tant qu'on doit de l'argent")
	check(not career.can_bankrupt() and not career.bankrupt(), "pas de faillite pour une dette supportable")
	s.debt = career.debt_limit() * 2 + 1
	s.sites.kevin = 5
	s.vault = [geode]
	check(career.bankrupt() and s.debt < career.debt_limit() and s.gold == 0 and s.vault.is_empty() and s.sites.kevin == 2, "la faillite efface la dette et saisit le reste")
	s.debt = 0
	s.gold = career.share_cost()
	check(career.buy_share() and s.shares == 1 and s.gold == 0, "une part s'achète sans dette")
	# Fin de nuit : intérêts, rente, calendrier.
	s.debt = 1000
	s.gold = 0
	var night: int = s.night
	var rent := career.income()
	var report := career.end_night()
	check(report.interest == 30 and s.debt == 1030, "3 %% d'intérêts par nuit : %d" % report.interest)
	check(report.income == rent and s.gold == rent, "la rente tombe chaque nuit")
	check(s.night == night + 1 and s.step == 2 and not s.boss_ready, "la nuit avance")
	check(report.news.size() >= 1 and s.history.size() > 0, "la Bourse bouge et s'en souvient")
	for i in range(6):
		career.end_night()
	check(s.step == Data.STEPS and s.boss_ready, "après la cinquième nuit, le boss attend")
	check(career.boss_setup().boss == "bouchon" and career.boss_setup().power > 1.0, "le combat reçoit le bon boss et la force de la pioche")
	check(career.boss_done(false) == 0 and s.boss_tries == 1 and s.boss_ready, "un boss raté ne coûte rien")
	var tickets: int = s.tr
	check(career.boss_done(true, { "dynamite": 1 }) > 0 and s.tr > tickets and s.flags.get("wagon", false), "un boss battu paie en tickets resto")
	check(s.items.dynamite == career.item_limit() - 1, "les objets utilisés contre le boss sont consommés")
	career.next_chapter({ "gold": 50, "hits": 0 })
	check(s.chapter == 2 and s.step == 1 and not s.boss_ready and not s.flags.has("wagon") and s.stats.clean_rides == 1, "le wagonnet mène au site suivant")
	check(career.site().id == "fournaise" and career.pending_scenes().has("chapitre_2"), "nouveau site, nouvelle scène")
	# Ce qu'un poste laisse dans le dossier.
	s.items = { "dynamite": 2 }
	s.debt = 500
	s.gold = 0
	var fee := career.record({ "reason": "ko", "gold": 40, "used": { "dynamite": 1, "cafe": -1 }, "seized": 120, "found": ["oeil", "oeil"], "elapsed": 61.0, "stats": { "blocks": 10, "chain": 7, "thieves": 2 } })
	check(s.items.dynamite == 1 and s.items.cafe == 1, "objets consommés et objets trouvés")
	check(fee == career.fee() and s.stats.kos == 1 and s.stats.blocks >= 10 and s.stats.best_chain == 7, "le brancard se paie et le dossier s'étoffe")
	check(s.finds == ["oeil"], "une vitrine ne se découvre qu'une fois")
	check(s.debt == 500 - 120 + maxi(0, fee - 40), "la saisie de l'huissier réduit la dette : %d" % s.debt)
	# Médailles, événements, absence.
	s.stats.blocks = 100000
	var medals := career.check_medals(["noel"])
	check(medals.size() >= 2 and career.check_medals(["noel"]).is_empty(), "les médailles ne tombent qu'une fois : %d" % medals.size())
	for i in range(Story.EVENTS.size()):
		for k in range(Story.EVENTS[i].choices.size()):
			s.gold = 5000
			check(career.choose(i, k) != "", "événement %d choix %d : rien à raconter" % [i, k])
			check(s.gold >= 0 and s.debt >= 0, "un événement ne rend ni l'or ni la dette négatifs")
	s.last_seen = 1000
	var back := career.welcome_back(1000 + 3600 * 20)
	check(is_equal_approx(back.hours, 20.0) and back.gain == roundi(career.income() * Career.AWAY_RATE * Career.AWAY_HOURS), "l'absence rapporte, plafonnée à huit heures")
	check(career.welcome_back(500).gain == 0, "une horloge qui recule ne rapporte rien")
	# Une sauvegarde abîmée ou d'une autre version ne casse rien.
	var dirty := Career.clean({ "night": -4, "chapter": "trois", "gold": -50, "stones": ["fer", "inconnue", 7], "gear": { "pioche": 9999, "truc": 2 }, "vault": [{ "id": "licorne" }, { "id": "diva" }, 12], "orders": "non", "market": { "diva": 99.0 } })
	check(dirty.night == 1 and dirty.gold == 0 and dirty.stones == ["fer"] and dirty.gear == { "pioche": Data.GEAR.pioche.max } and dirty.vault.size() == 1, "une sauvegarde abîmée est nettoyée")
	check(dirty.market.diva <= Career.MARKET_CEIL and dirty.stats.blocks == 0, "les valeurs folles sont bornées")
	var copy := Career.new(bytes_to_var(var_to_bytes(career.s)))
	check(str(copy.s) == str(Career.clean(career.s)), "la carrière survit à la sauvegarde")
	check(Career.clean(42).night == 1, "n'importe quoi donne une carrière neuve")


## Deux cents nuits d'un joueur moyen, sans mine : rien ne doit devenir négatif, infini ou bloqué.
func _test_long_career() -> void:
	var career := Career.new(Career.fresh(7))
	var s: Dictionary = career.s
	var dice := RandomNumberGenerator.new()
	dice.seed = 99
	var chapters := 0
	for night in range(200):
		if int(s.event) >= 0:
			career.choose(int(s.event), 0)
		if s.boss_ready and dice.randf() < 0.6:
			if career.boss_done(dice.randf() < 0.7) > 0:
				career.next_chapter({ "gold": roundi(40 * career.scale()), "hits": dice.randi_range(0, 3) })
				chapters += 1
				check(not career.pending_scenes().is_empty() or s.chapter > Data.BIOMES.size(), "chaque arrivée sur un site a sa scène (chapitre %d)" % s.chapter)
		for scene in career.pending_scenes():
			career.mark_seen(scene)
		var offer: Dictionary = career.offers()[dice.randi_range(0, 2)]
		var setup := career.shift_setup(offer)
		check(setup.quota > 0 and setup.hp >= 3 and Data.TWISTS.has(setup.twist), "un poste a ce qu'il lui faut")
		var haul := dice.randi_range(2, 9)
		career.record({ "reason": ["remonte", "remonte", "oublie", "ko"][dice.randi_range(0, 3)], "gold": roundi(60 * career.scale() * dice.randf()), "stats": { "blocks": 200 }, "elapsed": 400.0 })
		for i in range(haul):
			var id: String = career.site().geodes.keys()[dice.randi_range(0, career.site().geodes.size() - 1)]
			var geode := { "id": id, "value": roundi(Data.GEODES[id].value * career.scale()), "health": 1.0 }
			if career.wants(id):
				career.deliver(geode)
			elif dice.randf() < 0.2 and career.unlocked("bourse"):
				career.store(geode)
			else:
				career.sell(geode, dice.randf_range(0.6, 1.3), offer.prime)
		career.pay_quota(offer.quota)
		for id: String in Data.GEAR:
			career.buy_gear(id)
		for id: String in Data.SITES:
			career.buy_site(id)
		for id: String in Data.PERKS:
			career.buy_perk(id)
		for deal in career.deals():
			check(deal.cost > 0, "le marché noir a des prix")
		career.repay(int(s.gold) / 2)
		career.buy_share()
		career.end_night()
		career.check_medals()
		check(s.gold >= 0 and s.debt >= 0 and s.tr >= 0 and s.vault.size() <= career.vault_size(), "nuit %d : comptes sains" % night)
		check(s.orders.size() <= 2 and s.step >= 1 and s.step <= Data.STEPS, "nuit %d : état cohérent" % night)
		for id: String in s.market:
			check(s.market[id] >= Career.MARKET_FLOOR and s.market[id] <= Career.MARKET_CEIL, "cours borné")
	check(chapters >= 12 and career.endless(), "en deux cents nuits on dépasse les huit sites : %d chapitres" % chapters)
	check(s.stats.nights == 200 and s.medals.size() >= 8, "le dossier garde tout : %d médailles" % s.medals.size())
	print("carrière simulée : chapitre %d, or %s, dette %s, rente %s, parts %d, médailles %d" % [s.chapter, Data.money(s.gold), Data.money(s.debt), Data.money(career.income()), s.shares, s.medals.size()])
