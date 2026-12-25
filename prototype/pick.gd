extends RefCounted
## La pioche et ses pierres serties. Toutes les combinaisons passent par _apply :
## un coup répété par une pierre déclenche donc aussi les effets des autres.

const Data = preload("res://data.gd")
const Model = preload("res://mine_model.gd")

signal shard(from: Vector2i, to: Vector2i)
signal echo(cell: Vector2i, stone: String)
signal gold_bonus(cell: Vector2i, amount: int, jackpot: bool)
signal cave_in(cell: Vector2i)
signal marked(cell: Vector2i)
signal special(cell: Vector2i, word: String)

const BEAT := 0.5
const BEAT_WINDOW := 0.11
const CHAIN_LIMIT := 120
const BURN_LIMIT := 40

var model: Model
var stones: Array[String] = []
var power := 1.0
var worth := 1.0 # richesse du site : les gains en or des pierres la suivent
var player := Vector2i.ZERO
var clock := 0.0
var swings := 0
var chain := 0
var gold_seen := 0
var rage := 0.0 # bruit de la mine, de 0 à 1
var still := 0.0 # secondes sans bouger
var mark := Vector2i(-1, -1)
var biggest_chain := 0
var steaming := false # vrai pendant que la pioche fait sa propre vapeur : elle ne blesse pas son porteur
var last_chain := 0
var rng := RandomNumberGenerator.new()

var _budget := 0
var _burn_acc := 0.0
var _pet_acc := 0.0
var _mark_acc := 5.0


## La « Valeur par défaut » fait compter chaque autre pierre une fois de plus.
func count(id: String) -> int:
	var amount := stones.count(id)
	if amount > 0 and id != "defaut":
		amount += stones.count("defaut")
	return amount


func beat_error() -> float:
	return absf(fposmod(clock + BEAT * 0.5, BEAT) - BEAT * 0.5)


func damage_now() -> float:
	var amount := power * (1.0 + minf(3.0, 0.25 * count("cupide") * floorf(gold_seen / (45.0 * worth))))
	if count("xanax") > 0 and rage > 0.5:
		amount *= 1.0 + 0.5 * count("xanax")
	return amount


## Cadence de la pioche : 1 = normale, plus petit = plus rapide.
func tempo() -> float:
	return maxf(0.5, 1.0 - 0.12 * count("hustle"))


## Un coup donné par le joueur. Renvoie ce qu'il faut pour l'image et le son.
func swing(cell: Vector2i, direction: Vector2i) -> Dictionary:
	swings += 1
	_budget = CHAIN_LIMIT
	var amount := damage_now()
	var on_beat := false
	if count("metronome") > 0:
		on_beat = beat_error() <= BEAT_WINDOW
		chain = mini(chain + 1, 3) if on_beat else 0
		amount *= 1.0 + chain * (1.0 + 0.5 * (count("metronome") - 1))
	if count("givre") > 0 and swings % 4 == 0:
		amount *= 2.0 + count("givre")
		special.emit(cell, "GIVRE")
	if count("piquet") > 0 and still >= 1.0:
		amount *= 3.0 + count("piquet")
		still = 0.0
		special.emit(cell, "PIQUET !")
	if count("overflow") > 0 and rng.randf() < 0.083 * count("overflow"):
		amount *= 10.0
		special.emit(cell, "OVERFLOW ×10")
	var broken := _apply(cell, amount, "pioche", 0)
	if count("echo") > 0 and swings % 3 == 0:
		var target := cell
		for i in range(1 + count("echo")):
			target += direction
			if model.solid(target):
				echo.emit(target, "echo")
				_apply(target, amount, "echo", 1)
	for i in range(count("miroir")):
		var target := player - (cell - player) - direction * i
		if model.breakable(target):
			echo.emit(target, "miroir")
			_apply(target, amount, "miroir", 1)
	if count("champi") > 0:
		var options: Array[Vector2i] = []
		for side in Model.SIDES:
			if model.breakable(cell + side):
				options.append(cell + side)
		if not options.is_empty():
			var bounce := options[rng.randi_range(0, options.size() - 1)]
			echo.emit(bounce, "champi")
			_apply(bounce, amount * 0.5 * count("champi"), "champi", 1)
	_note_chain()
	if count("buzz") > 0 and last_chain >= 5:
		gold_bonus.emit(cell, roundi(last_chain * count("buzz") * worth), false)
	return { "broken": broken, "beat": on_beat, "chain": chain }


func tick(dt: float) -> void:
	clock += dt
	_burn_acc += dt
	if _burn_acc >= 0.5:
		_burn_acc -= 0.5
		_burn_step()
	if count("trilobite") > 0:
		_pet_acc += dt
		if _pet_acc >= 1.3 / count("trilobite"):
			_pet_acc = 0.0
			_pet_step()
	if count("doigt") > 0:
		_mark_acc += dt
		if _mark_acc >= 9.0 / count("doigt") and not model.breakable(mark):
			_mark_acc = 0.0
			_choose_mark()


func _apply(cell: Vector2i, amount: float, source: String, depth: int) -> bool:
	if _budget <= 0 or depth > 10:
		return false
	_budget -= 1
	if not model.breakable(cell):
		if source == "pioche" or source == "echo":
			model.damage(cell, amount, source)
		return false
	var i := model.index(cell)
	if count("larme") > 0 and source != "feu":
		model.soak(cell, 4.0 + 2.0 * count("larme"))
	if count("braise") > 0 and source in ["pioche", "echo", "miroir", "trilobite", "champi"]:
		model.ignite(cell, 2.0 + 1.0 * count("braise"))
	if model.wet.has(i) and model.burn.has(i):
		_steam(cell, depth)
		if not model.breakable(cell):
			return true
	if model.wet.has(i):
		amount *= 2.0
	var burning: float = model.burn.get(i, 0.0)
	if not model.damage(cell, amount, source):
		# Plan social : un bloc assez entamé est achevé d'office.
		if count("plansocial") > 0 and model.breakable(cell) and model.health(cell) < 0.24 + 0.1 * count("plansocial"):
			if not model.damage(cell, 1e9, source):
				return false
		else:
			return false
	_broken(cell, burning, depth)
	return true


func _broken(cell: Vector2i, burning: float, depth: int) -> void:
	if cell == mark:
		_open_mark(cell)
	if count("cupide") > 0:
		gold_bonus.emit(cell, maxi(1, roundi(count("cupide") * worth)), false)
	# Le feu faiblit à chaque bloc : sinon deux pierres suffisent à raser toute la mine.
	if burning * 0.7 > 0.6:
		for side in Model.SIDES:
			if rng.randf() < 0.3 + 0.15 * count("braise"):
				model.ignite(cell + side, burning * 0.7)
	if count("vide") > 0:
		for side in Model.SIDES:
			_apply(cell + side, 0.75 * count("vide") * maxf(1.0, power * 0.6), "vide", depth + 1)
	for i in range(count("fer")):
		if depth < 4:
			_throw_shard(cell, depth)
	if count("gaz") > 0 and depth < 3 and rng.randf() < 0.125 * count("gaz"):
		model.fuses.append({ "cell": cell, "time": 0.35, "radius": 1.4, "power": 2.5 + 1.2 * power / model.scale, "kind": "prout" })
		special.emit(cell, "prout")


func _throw_shard(cell: Vector2i, depth: int) -> void:
	var direction: Vector2i = Model.SIDES[rng.randi_range(0, 3)]
	var target := cell
	for i in range(5):
		target += direction
		if model.solid(target):
			break
	shard.emit(cell, target)
	var amount := maxf(1.0, power * 0.75)
	_apply(target, amount, "fer", depth + 1)
	_apply(target, amount, "fer", depth + 1)


func _steam(cell: Vector2i, depth: int) -> void:
	model.wet.erase(model.index(cell))
	model.burn.erase(model.index(cell))
	var strength := count("larme") + count("braise")
	var radius := 1.0 + 0.5 * maxi(1, strength - 1)
	steaming = true
	model.blast.emit(cell, radius, "vapeur")
	steaming = false
	var reach := ceili(radius)
	for y in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			var offset := Vector2(x, y)
			if offset.length() <= radius and model.breakable(cell + Vector2i(x, y)):
				if model.damage(cell + Vector2i(x, y), 2.0 * model.scale + power * 1.5, "vapeur"):
					_broken(cell + Vector2i(x, y), 0.0, depth + 2)


func _burn_step() -> void:
	_budget = BURN_LIMIT
	var heat := (0.5 * model.scale + 0.35 * power) * (1.0 + count("merguez"))
	for i: int in model.burn.keys():
		if not model.burn.has(i):
			continue
		model.burn[i] -= 0.5
		var cell := model.cell_of(i)
		if model.burn[i] <= 0.0:
			model.burn.erase(i)
			model.changed.emit(cell)
			continue
		_apply(cell, heat, "feu", 2)
	_note_chain(BURN_LIMIT)


func _pet_step() -> void:
	var options: Array[Vector2i] = []
	for y in range(-1, 2):
		for x in range(-2, 3):
			var cell := player + Vector2i(x, y)
			if model.breakable(cell) and cell != player + Vector2i.DOWN and model.open_sides(cell) > 0 and model.kind_at(cell) != Model.BETON:
				options.append(cell)
	if options.is_empty():
		return
	_budget = CHAIN_LIMIT
	var cell := options[rng.randi_range(0, options.size() - 1)]
	echo.emit(cell, "trilobite")
	_apply(cell, power, "trilobite", 1)
	_note_chain()


func _choose_mark() -> void:
	var options: Array[Vector2i] = []
	for y in range(-3, 4):
		for x in range(-4, 5):
			var cell := player + Vector2i(x, y)
			if model.breakable(cell) and absi(x) + absi(y) > 1:
				options.append(cell)
	if options.is_empty():
		return
	mark = options[rng.randi_range(0, options.size() - 1)]
	marked.emit(mark)


func _open_mark(cell: Vector2i) -> void:
	mark = Vector2i(-1, -1)
	if rng.randf() < 0.67:
		gold_bonus.emit(cell, roundi((14 + floori(cell.y * 0.6)) * worth), true)
	else:
		cave_in.emit(cell)


func _note_chain(limit: int = CHAIN_LIMIT) -> void:
	last_chain = limit - _budget
	biggest_chain = maxi(biggest_chain, last_chain)
