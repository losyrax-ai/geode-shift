extends SceneTree
## Joue une carrière entière sans image, à vitesse accélérée, pour trouver les plantages et mesurer l'économie.
## Usage : godot --headless --path prototype -s tests/bot.gd -- graine nuits niveau [chapitre_de_départ]
## niveau : 0 débutant, 1 correct, 2 bon

const Data = preload("res://data.gd")
const Story = preload("res://story.gd")
const Main = preload("res://main.gd")
const Career = preload("res://career.gd")
const Shift = preload("res://shift.gd")
const Sfx = preload("res://sfx.gd")
const Workshop = preload("res://workshop.gd")
const Brain = preload("res://tests/brain.gd")
const BossTest = preload("res://tests/test_boss.gd")
const WagonTest = preload("res://tests/test_wagon.gd")

const DT := 1.0 / 60.0

var skill := 1
var rng := RandomNumberGenerator.new()
var sfx: Sfx
var failed := false
var last_fight := ""
var last_ride := ""


func _init() -> void:
	_play.call_deferred()


func _play() -> void:
	var args := OS.get_cmdline_user_args()
	var seed_value := int(args[0]) if args.size() > 0 else 1
	var nights := int(args[1]) if args.size() > 1 else 5
	skill = int(args[2]) if args.size() > 2 else 1
	seed(seed_value)
	rng.seed = seed_value
	Main.setup_inputs()
	sfx = Sfx.new()
	root.add_child(sfx)
	var career := Career.new(Career.fresh(seed_value))
	if args.size() > 3:
		_skip_to(career, int(args[3]))
	for n in range(nights):
		var s: Dictionary = career.s
		_base(career)
		if s.boss_ready and (s.boss_tries > 0 or career.gear("pioche") >= mini(Data.GEAR.pioche.max, (int(s.chapter) + 1) * 2)):
			var boss_name := career.boss_id()
			var attempt: int = s.boss_tries + 1
			var won: bool = await _boss(career)
			print("graine %d BOSS %s ch%d : %s (essai %d, %s)" % [seed_value, boss_name, s.chapter, "battu" if won else "perdu", attempt, last_fight])
			if won:
				await _wagon(career)
				print("graine %d WAGONNET vers %s : %s" % [seed_value, career.site().id, last_ride])
				continue
		var offer: Dictionary = career.offers()[1 if skill > 0 else 0]
		var result: Dictionary = await _shift(career, offer, seed_value + n)
		if failed:
			quit(1)
			return
		var closed := 0
		var names: Array[String] = []
		for geode in result.geodes:
			closed += geode.value
			names.append(geode.id)
		var before: int = s.gold
		var debt: int = s.debt
		var workshop := Workshop.new()
		root.add_child(workshop)
		workshop.setup(career, result, offer, sfx)
		var paid := _workshop(workshop, career)
		print("graine %d N%d ch%d.%d %s q%d | %s(%s) %ds or%d géodes%d(%s) | caisse %d>%d dette %d>%d %s | blocs%d chaîne%d dégâts%d bêtes%d salles%d | pioche%d rente%d tr%d" % [
			seed_value, s.night, s.chapter, s.step, offer.twist, offer.quota, result.reason, result.stats.get("cause", ""), result.elapsed, result.gold, closed, ",".join(names),
			before, s.gold, debt, s.debt, "PAYÉ" if paid else "ARDOISE", result.stats.blocks, result.stats.chain, result.stats.hurt, result.stats.thieves, result.stats.rooms,
			career.gear("pioche"), career.income(), s.tr])
		workshop.queue_free()
		career.end_night()
		await process_frame
	var s: Dictionary = career.s
	print("graine %d FIN nuit %d chapitre %d or %d dette %d tr %d parts %d pierres %s équipement %s installations %s avantages %s médailles %d vitrines %d" % [
		seed_value, s.night, s.chapter, s.gold, s.debt, s.tr, s.shares, s.stones, s.gear, s.sites, s.perks, s.medals.size(), s.finds.size()])
	quit(0)


## Pour essayer un site lointain sans jouer les précédents : un mineur équipé comme s'il y était arrivé.
func _skip_to(career: Career, chapter: int) -> void:
	var s: Dictionary = career.s
	s.chapter = chapter
	s.night = chapter * 7 + 1
	s.gear = { "pioche": mini(Data.GEAR.pioche.max, chapter * 2), "sac": mini(Data.GEAR.sac.max, 1 + chapter / 2), "bottes": mini(Data.GEAR.bottes.max, chapter / 2), "casque": mini(Data.GEAR.casque.max, chapter / 3) }
	s.gold = roundi(300 * Data.value_scale(chapter))
	s.items = { "dynamite": 2, "sandwich": 2, "cafe": 1, "fusee": 1 }


func _shift(career: Career, offer: Dictionary, brain_seed: int) -> Dictionary:
	var shift := Shift.new()
	root.add_child(shift)
	shift.set_physics_process(false)
	var outcome: Array[Dictionary] = []
	shift.finished.connect(func(result: Dictionary): outcome.append(result))
	shift.begin(career.shift_setup(offer), sfx)
	var brain := Brain.new(skill, brain_seed)
	var ticks := 0
	var choice := { }
	while outcome.is_empty() and ticks < 60 * 60 * 16:
		if ticks % 2 == 0:
			choice = brain.think(shift)
		else:
			for once: String in ["jump", "grab", "pat", "whistle"]:
				choice[once] = false
			choice.use = ""
		shift.tick(DT, choice)
		ticks += 1
		if ticks % 20 == 0:
			shift._process(DT * 20)
		if OS.has_environment("TRACE") and ticks % 120 == 0 and shift.time_left < 50.0:
			print("%.0f s mineur %.1v vit %.1v cage %.2f appel %s dedans %s monte %s sac %d pv %d sol %s part %s" % [shift.time_left, shift.miner.pos, shift.miner.vel, shift.cage, shift.cage_call, shift.in_cage(), shift.miner.riding, shift.carried.size(), shift.hp, shift.miner.on_floor, shift.leaving])
		if ticks % 600 == 0:
			await process_frame
	if outcome.is_empty():
		printerr("POSTE SANS FIN graine ", brain_seed)
		failed = true
		outcome.append({ "reason": "oublie", "gold": 0, "geodes": [], "stats": shift.stats, "elapsed": 0.0, "found": [], "used": { }, "seized": 0 })
	shift.queue_free()
	await process_frame
	return outcome[0]


## Un joueur raisonnable : livre Mamie, sertit s'il est large, vend sinon.
func _workshop(shop: Workshop, career: Career) -> bool:
	var s: Dictionary = career.s
	while not shop.haul.is_empty():
		shop._choose(0)
		var geode: Dictionary = shop.haul[0]
		if career.wants(geode.id):
			shop._deliver()
			continue
		var own: String = Data.GEODES[geode.id].stone
		shop.stone = own if own != "" else Data.COMMON_STONES[rng.randi_range(0, Data.COMMON_STONES.size() - 1)]
		shop.factor = [0.85, 1.0, 1.2][skill] + rng.randf_range(-0.2, 0.2)
		shop.word = "test"
		shop._refresh()
		var rest := 0
		for i in range(1, shop.haul.size()):
			rest += shop.shown_price(shop.haul[i], 0.9)
		if s.stones.size() < career.slots() and s.gold + rest >= shop.quota:
			shop._keep()
		else:
			shop._sell(shop.factor)
	shop._pay()
	return shop.paid


## Entre deux nuits : l'événement du jour, puis les courses, dans l'ordre d'un joueur prudent.
func _base(career: Career) -> void:
	var s: Dictionary = career.s
	if int(s.event) >= 0:
		career.choose(int(s.event), rng.randi_range(0, Story.EVENTS[int(s.event)].choices.size() - 1))
	for i in range(s.vault.size() - 1, -1, -1):
		if career.market(s.vault[i].id) >= 1.1 or s.vault.size() > career.vault_size() - 2:
			career.sell_from_vault(i)
	var reserve := career.base_quota() / 3
	for attempt in range(12):
		var bought := false
		for id: String in ["pioche", "sac", "bottes", "casque", "lampe", "treuil", "detecteur", "gants"]:
			var level := career.gear(id)
			var wanted: bool = level < Data.GEAR[id].max and (id == "pioche" or level <= int(s.chapter))
			if wanted and s.gold - Data.gear_cost(id, level) >= reserve and career.unlocked("magasin"):
				bought = career.buy_gear(id) or bought
		if career.unlocked("sites"):
			for id: String in Data.SITES:
				if career.site_open(id) and s.gold - Data.site_cost(id, s.sites.get(id, 0)) >= reserve * 2 and int(s.sites.get(id, 0)) < 3 + int(s.chapter) * 2:
					bought = career.buy_site(id) or bought
		if not bought:
			break
	if career.unlocked("magasin"):
		for id: String in ["sandwich", "dynamite"]:
			if int(s.items.get(id, 0)) < 2 and s.gold - Data.item_cost(id, s.chapter) >= reserve * 2:
				career.buy_item(id)
	if career.unlocked("ce"):
		for id: String in Data.PERKS:
			career.buy_perk(id)
	if career.unlocked("banque") and s.debt > 0 and s.gold > reserve * 3:
		career.repay(int(s.gold) - reserve * 3)
	if career.unlocked("parts") and s.debt <= 0:
		while s.gold - career.share_cost() >= reserve * 4 and career.buy_share():
			pass
	career.check_medals()


## Le boss, joué par le robot du combat s'il existe, sinon tiré au sort.
func _boss(career: Career) -> bool:
	var script: GDScript = Main._script("res://boss.gd")
	var won := rng.randf() < 0.7
	var used := { }
	if script != null:
		var boss: Node = script.new()
		root.add_child(boss)
		var outcome: Array[Dictionary] = []
		boss.connect("finished", func(result: Dictionary): outcome.append(result))
		boss.call("begin", career.boss_setup(), sfx)
		boss.set_process(false)
		boss.set_physics_process(false)
		# Débutant : joueur moyen sans objets. Correct : joueur moyen qui pense à ses objets. Bon : esquive tout.
		var robot := BossTest.Bot.new(2, skill > 0, skill < 2, rng.randi())
		var ticks := 0
		while outcome.is_empty() and ticks < 60 * 60 * 6:
			boss.call("tick", DT, robot.think(boss, DT))
			ticks += 1
			if ticks % 600 == 0:
				await process_frame
		if outcome.is_empty():
			printerr("BOSS SANS FIN ", career.boss_id())
			failed = true
		else:
			won = outcome[0].get("won", false)
			used = outcome[0].get("used", { })
			last_fight = "%d s, %d coups reçus, boss à %d %%" % [roundi(outcome[0].get("time", 0.0)), outcome[0].get("hurt", 0), roundi(100.0 * float(boss.get("b_hp")) / maxf(1.0, float(boss.get("b_max"))))]
		boss.queue_free()
		await process_frame
	career.boss_done(won, used)
	return won


func _wagon(career: Career) -> void:
	var script: GDScript = Main._script("res://wagon.gd")
	var ride := { "gold": roundi(40 * Data.value_scale(career.s.chapter)), "hits": rng.randi_range(0, 2) }
	if script != null:
		var wagon: Node = script.new()
		root.add_child(wagon)
		wagon.set_process(false)
		wagon.set_physics_process(false)
		var outcome: Array[Dictionary] = []
		wagon.connect("finished", func(result: Dictionary): outcome.append(result))
		wagon.call("begin", career.ride_setup(), sfx)
		var robot := WagonTest.Robot.new(2 if skill == 2 else 1, rng.randi(), [0.3, 0.15, 0.05][skill])
		var ticks := 0
		while outcome.is_empty() and ticks < 60 * 150:
			wagon.call("tick", DT, robot.think(wagon, DT))
			ticks += 1
			if ticks % 600 == 0:
				await process_frame
		if outcome.is_empty():
			printerr("WAGONNET SANS FIN ", career.site().id)
			failed = true
		else:
			ride = outcome[0]
		wagon.queue_free()
		await process_frame
	last_ride = "%s G, %d chocs" % [Data.money(int(ride.get("gold", 0))), int(ride.get("hits", 0))]
	career.next_chapter(ride)
