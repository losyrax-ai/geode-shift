extends SceneTree
## Règles de la mine et des pierres, sans image.
## godot --headless --path prototype -s tests/test_logic.gd

const Data = preload("res://data.gd")
const Model = preload("res://mine_model.gd")
const Pick = preload("res://pick.gd")

var failures := 0
var checks := 0


func _init() -> void:
	_test_generation()
	_test_falling_and_gas()
	_test_water()
	_test_stones()
	_test_combos()
	_test_data()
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
	pick.gold_seen = 100
	check(pick.damage_now() == 3.0, "la citrine renforce")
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
	check(Data.STONES.size() == 10, "dix pierres")
	check(Data.QUOTAS.size() == Data.NIGHTS, "un quota par nuit")
