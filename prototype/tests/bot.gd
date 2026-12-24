extends SceneTree
## Joue des semaines entières sans image, à vitesse accélérée, pour trouver les plantages et mesurer l'économie.
## Usage : godot --headless --path prototype -s tests/bot.gd -- graine nuits niveau [pierres nuit_de_départ]
## niveau : 0 débutant, 1 correct, 2 bon

const Data = preload("res://data.gd")
const Main = preload("res://main.gd")
const Shift = preload("res://shift.gd")
const Sfx = preload("res://sfx.gd")
const Workshop = preload("res://workshop.gd")
const Brain = preload("res://tests/brain.gd")

const DT := 1.0 / 60.0

var skill := 1
var rng := RandomNumberGenerator.new()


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
	var sfx := Sfx.new()
	root.add_child(sfx)
	var main := Main.new()
	main.run = { "night": 1, "gold": 0, "stones": [], "gear": { }, "seed": seed_value }
	var run: Dictionary = main.run
	if args.size() > 3:
		run.stones = Array(args[3].split(","))
		run.night = int(args[4])
		run.gear = { "pioche": run.night - 1, "sac": 1 }
	for n in range(nights):
		var offer: Dictionary = main.offers()[1 if skill > 0 else 0]
		var shift := Shift.new()
		root.add_child(shift)
		shift.set_physics_process(false)
		var outcome: Array[Dictionary] = []
		shift.finished.connect(func(result: Dictionary): outcome.append(result))
		shift.begin({ "night": run.night, "quota": offer.quota, "twist": offer.twist, "gear": run.gear, "minutes": offer.minutes, "seed": offer.seed, "stones": run.stones }, sfx)
		var brain := Brain.new(skill, seed_value + n)
		var began := Time.get_ticks_usec()
		var worst := 0
		var ticks := 0
		var choice := { }
		while outcome.is_empty() and ticks < 60 * 60 * 14:
			var start := Time.get_ticks_usec()
			if ticks % 2 == 0:
				choice = brain.think(shift)
			else:
				for once: String in ["jump", "grab", "pat", "whistle"]:
					choice[once] = false
			shift.tick(DT, choice)
			worst = maxi(worst, Time.get_ticks_usec() - start)
			ticks += 1
			if ticks % 20 == 0:
				shift._process(DT * 20)
			if OS.has_environment("TRACE") and shift.time_left < 45.0 and ticks % 120 == 0:
				print("%.0f s mineur %.1v vit %.1v cage %.2f appel %s dedans %s monte %s sac %d pioche %s sol %s" % [shift.time_left, shift.miner.pos, shift.miner.vel, shift.cage, shift.cage_call, shift.in_cage(), shift.miner.riding, shift.carried.size(), shift.target, shift.miner.on_floor])
			if ticks % 600 == 0:
				await process_frame
		if outcome.is_empty():
			printerr("POSTE SANS FIN graine ", seed_value)
			quit(1)
			return
		var result: Dictionary = outcome[0]
		var closed := 0
		var names: Array[String] = []
		for geode in result.geodes:
			closed += geode.value
			names.append(geode.id)
		var before: int = run.gold
		var workshop := Workshop.new()
		root.add_child(workshop)
		workshop.setup(run, result, offer, sfx)
		var paid := _workshop(workshop, run)
		print("graine %d N%d %s q%d | %s(%s) %ds or%d géodes%d(%s) | bourse %d>%d %s | blocs%d chaine%d secousses%d dégâts%d voleuses%d%s | moy %.2f ms pire %.1f ms" % [
			seed_value, run.night, offer.twist, offer.quota, result.reason, result.stats.cause, result.elapsed, result.gold, closed, ",".join(names), before, run.gold, "PAYÉ" if paid else "VIRÉ",
			result.stats.blocks, result.stats.chain, result.stats.quakes, result.stats.hurt, result.stats.thieves, result.stats.get("causes", ""), (Time.get_ticks_usec() - began) / 1000.0 / ticks, worst / 1000.0])
		workshop.queue_free()
		shift.queue_free()
		await process_frame
		if not paid:
			break
		run.night += 1
	print("graine %d pierres %s équipement %s" % [seed_value, run.stones, run.gear])
	main.free()
	quit(0)


## Un joueur raisonnable : sertit s'il est large, vend sinon, puis s'équipe.
func _workshop(shop: Workshop, run: Dictionary) -> bool:
	while not shop.haul.is_empty():
		shop._choose(0)
		var own: String = Data.GEODES[shop.haul[0].id].stone
		shop.stone = own if own != "" else Data.COMMON_STONES[rng.randi_range(0, 3)]
		shop.factor = [0.85, 1.0, 1.2][skill] + rng.randf_range(-0.2, 0.2)
		shop.word = "test"
		shop._refresh()
		var rest := 0
		for i in range(1, shop.haul.size()):
			rest += shop.price(shop.haul[i], 0.9)
		if run.stones.size() < Data.SLOTS and run.gold + rest >= shop.quota:
			shop._keep()
		else:
			shop._sell(shop.factor)
	if shop.owed() > 0:
		while not run.stones.is_empty() and shop.owed() > 0:
			shop._use_slot(0)
		if shop.owed() > 0:
			return false
	shop._pay()
	for attempt in range(8):
		for id: String in ["pioche", "sac", "bottes", "lampe", "casque"]:
			var level: int = run.gear.get(id, 0)
			if level < Data.GEAR[id].costs.size() and run.gold >= Data.GEAR[id].costs[level] and (level == 0 or id == "pioche"):
				shop._buy(id)
	return true
