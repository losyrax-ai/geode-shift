extends RefCounted
## La mine en tant que grille de règles, sans aucune image.
## x va vers la droite, y vers le bas. Les lignes négatives sont la surface.

const Data = preload("res://data.gd")

signal changed(cell: Vector2i)
signal block_hit(cell: Vector2i, source: String)
signal block_broken(cell: Vector2i, kind: int, source: String)
signal geode_hit(cell: Vector2i, source: String)
signal gas_released(cell: Vector2i)
signal blast(cell: Vector2i, radius: float, kind: String)
signal rock_landed(cell: Vector2i)

enum { EMPTY, DIRT, ROCK, ORE, GAS, LOOSE, EMBER, GEODE, WALL }

const W := 45
const H := 84
const SHAFT := 22
const SIDES: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const FUSE := 1.6
const MAX_WATER_CELLS := 260

var kinds := PackedByteArray()
var hp := PackedFloat32Array()
var max_hp := PackedFloat32Array()
var wet: Dictionary = { }
var burn: Dictionary = { }
var water: Dictionary = { }
var falling: Array[Dictionary] = []
var fuses: Array[Dictionary] = []
var geode_spots: Array[Dictionary] = []
var lift_row := 16
var rng := RandomNumberGenerator.new()

var _shaking: Dictionary = { }
var _flow_acc := 0.0


func generate(seed_value: int, night: int, twist: String = "rien") -> void:
	rng.seed = seed_value
	lift_row = Data.lift_depth(night)
	kinds.resize(W * H)
	hp.resize(W * H)
	max_hp.resize(W * H)
	wet.clear()
	burn.clear()
	water.clear()
	falling.clear()
	fuses.clear()
	geode_spots.clear()
	_shaking.clear()
	var soft := FastNoiseLite.new()
	soft.seed = rng.randi()
	soft.frequency = 0.11
	var caves := FastNoiseLite.new()
	caves.seed = rng.randi()
	caves.frequency = 0.095
	for y in range(H):
		for x in range(W):
			var kind := ROCK
			if x == 0 or x == W - 1 or y == H - 1:
				kind = WALL
			elif absi(x - SHAFT) <= 1 and y <= lift_row:
				kind = EMPTY
			elif y > 3 and caves.get_noise_2d(x, y * 1.35) > 0.43:
				kind = EMPTY
			elif soft.get_noise_2d(x, y) > 0.12:
				kind = DIRT
			elif y > 5 and rng.randf() < 0.035:
				kind = LOOSE
			_put(Vector2i(x, y), kind)
	var gold_boost := 1.7 if twist == "grisou" else 1.0
	for i in range(roundi(46 * gold_boost)):
		_vein(ORE, Vector2i(rng.randi_range(2, W - 3), rng.randi_range(2, H - 4)), rng.randi_range(2, 5))
	for i in range(9):
		_vein(EMBER, Vector2i(rng.randi_range(2, W - 3), rng.randi_range(28, 46)), rng.randi_range(2, 4))
	for i in range(34 if twist == "grisou" else 13):
		var cell := Vector2i(rng.randi_range(2, W - 3), rng.randi_range(15, H - 4))
		if kind_at(cell) in [ROCK, DIRT]:
			_put(cell, GAS)
	_place_geodes(twist)


func _put(cell: Vector2i, kind: int) -> void:
	var i := index(cell)
	var base: float = Data.stratum(cell.y).hp
	var amount := 0.0
	match kind:
		DIRT, LOOSE:
			amount = maxf(1.0, base * 0.5)
		ROCK, GEODE:
			amount = base
		ORE:
			amount = base * 1.1
		GAS:
			amount = base * 0.6
		EMBER:
			amount = base * 0.9
	kinds[i] = kind
	hp[i] = amount
	max_hp[i] = amount


func _vein(kind: int, start: Vector2i, length: int) -> void:
	var cell := start
	for i in range(length):
		if kind_at(cell) in [ROCK, DIRT, LOOSE] and cell.y > 0:
			_put(cell, kind)
		cell += SIDES[rng.randi_range(0, 3)]
		if cell.x < 2 or cell.x > W - 3 or cell.y < 1 or cell.y > H - 3:
			return


func _place_geodes(twist: String) -> void:
	for s in range(Data.STRATA.size()):
		var top: int = maxi(3, Data.STRATA[s].row)
		var bottom: int = Data.STRATA[s + 1].row - 1 if s + 1 < Data.STRATA.size() else H - 4
		for i in range(1 if twist == "bavards" else 3):
			_spot("ordinaire", top, bottom)
		for i in range(4 if twist == "bavards" else 3):
			_spot(_roll_geode(top), top, bottom)
	if twist == "fuites":
		for i in range(2):
			_spot("pleureuse", 4, lift_row + 4)


func _roll_geode(row: int) -> String:
	var total := 0
	for id: String in Data.GEODES:
		if Data.GEODES[id].row <= row + 8:
			total += int(Data.GEODES[id].chance)
	var roll := rng.randi_range(1, total)
	for id: String in Data.GEODES:
		if Data.GEODES[id].row <= row + 8:
			roll -= int(Data.GEODES[id].chance)
			if roll <= 0:
				return id
	return "diva"


func _spot(id: String, top: int, bottom: int) -> void:
	var cell := _free_spot(top, bottom, Vector2i(-99, -99))
	if cell.x < 0:
		return
	_embed(cell, id, "")
	if id == "couple":
		var pair := "c%d" % geode_spots.size()
		geode_spots[-1].pair = pair
		var other := _free_spot(maxi(3, cell.y - 6), mini(H - 4, cell.y + 6), cell)
		if other.x < 0:
			geode_spots[-1].id = "ordinaire"
			geode_spots[-1].pair = ""
			return
		_embed(other, id, pair)


func _free_spot(top: int, bottom: int, near: Vector2i) -> Vector2i:
	for attempt in range(80):
		var cell := Vector2i(rng.randi_range(3, W - 4), rng.randi_range(top, bottom))
		if near.x >= 0:
			cell = near + Vector2i(rng.randi_range(-9, 9), rng.randi_range(-6, 6))
		if cell.x < 3 or cell.x > W - 4 or cell.y < 3 or cell.y > H - 4 or absi(cell.x - SHAFT) < 4:
			continue
		if not kind_at(cell) in [ROCK, DIRT, ORE, LOOSE]:
			continue
		var gap := 5 if near.x < 0 else 4
		var clear := true
		for spot in geode_spots:
			if Vector2(spot.cell - cell).length() < gap:
				clear = false
				break
		if clear:
			return cell
	return Vector2i(-1, -1)


func _embed(cell: Vector2i, id: String, pair: String) -> void:
	_put(cell, GEODE)
	geode_spots.append({ "cell": cell, "id": id, "pair": pair })


func index(cell: Vector2i) -> int:
	return cell.y * W + cell.x


func inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < W and cell.y >= 0 and cell.y < H


func kind_at(cell: Vector2i) -> int:
	if cell.y < 0:
		return EMPTY if cell.x >= 0 and cell.x < W else WALL
	return kinds[cell.y * W + cell.x] if inside(cell) else WALL


func solid(cell: Vector2i) -> bool:
	return kind_at(cell) != EMPTY


func breakable(cell: Vector2i) -> bool:
	var kind := kind_at(cell)
	return kind != EMPTY and kind != WALL and kind != GEODE


func open_sides(cell: Vector2i) -> int:
	var count := 0
	for side in SIDES:
		if not solid(cell + side):
			count += 1
	return count


func water_at(cell: Vector2i) -> float:
	return water.get(index(cell), 0.0) if inside(cell) else 0.0


## Renvoie vrai si le bloc casse.
func damage(cell: Vector2i, amount: float, source: String) -> bool:
	var kind := kind_at(cell)
	if kind == EMPTY or kind == WALL:
		return false
	if kind == GEODE:
		geode_hit.emit(cell, source)
		return false
	var i := index(cell)
	hp[i] -= amount
	block_hit.emit(cell, source)
	if hp[i] > 0.001:
		changed.emit(cell)
		return false
	clear_cell(cell)
	block_broken.emit(cell, kind, source)
	if kind == GAS:
		fuses.append({ "cell": cell, "time": FUSE })
		gas_released.emit(cell)
	return true


func clear_cell(cell: Vector2i) -> void:
	var i := index(cell)
	kinds[i] = EMPTY
	hp[i] = 0.0
	wet.erase(i)
	burn.erase(i)
	_shaking.erase(i)
	changed.emit(cell)
	_unsettle(cell + Vector2i.UP)


func _unsettle(cell: Vector2i) -> void:
	if kind_at(cell) == LOOSE and not _shaking.has(index(cell)):
		_shaking[index(cell)] = 0.5


## Fragilise un bloc pour qu'il tombe : utilisé par les secousses.
func loosen(cell: Vector2i) -> bool:
	if not kind_at(cell) in [ROCK, DIRT, LOOSE] or solid(cell + Vector2i.DOWN):
		return false
	_put(cell, LOOSE)
	_shaking[index(cell)] = rng.randf_range(0.35, 1.3)
	changed.emit(cell)
	return true


func shaking(cell: Vector2i) -> bool:
	return _shaking.has(index(cell))


func soak(cell: Vector2i, seconds: float) -> void:
	if breakable(cell):
		wet[index(cell)] = maxf(wet.get(index(cell), 0.0), seconds)
		changed.emit(cell)


func ignite(cell: Vector2i, seconds: float) -> void:
	if breakable(cell):
		burn[index(cell)] = maxf(burn.get(index(cell), 0.0), seconds)
		changed.emit(cell)


func pour(cell: Vector2i, amount: float) -> void:
	if solid(cell) or cell.y < 0 or water.size() > MAX_WATER_CELLS:
		return
	water[index(cell)] = minf(1.0, water_at(cell) + amount)


func explode(cell: Vector2i, radius: float, power: float, kind: String) -> void:
	blast.emit(cell, radius, kind)
	var reach := ceili(radius)
	for y in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			var target := cell + Vector2i(x, y)
			if Vector2(x, y).length() <= radius and solid(target):
				damage(target, power, "souffle")


func tick(dt: float) -> void:
	for i: int in wet.keys():
		wet[i] -= dt
		if wet[i] <= 0.0:
			wet.erase(i)
			changed.emit(cell_of(i))
	for i: int in _shaking.keys():
		_shaking[i] -= dt
		if _shaking[i] <= 0.0:
			_shaking.erase(i)
			var cell := cell_of(i)
			if kinds[i] == LOOSE and not solid(cell + Vector2i.DOWN):
				falling.append({ "x": cell.x, "y": float(cell.y), "speed": 1.0 })
				clear_cell(cell)
	for rock in falling.duplicate():
		rock.speed = minf(rock.speed + 26.0 * dt, 17.0)
		rock.y += rock.speed * dt
		var cell := Vector2i(rock.x, floori(rock.y + 0.5))
		if solid(cell + Vector2i.DOWN) and rock.y >= cell.y or solid(cell):
			falling.erase(rock)
			while solid(cell) and cell.y > 0:
				cell += Vector2i.UP
			if cell.y >= 0:
				_put(cell, LOOSE)
				changed.emit(cell)
				rock_landed.emit(cell)
	for fuse in fuses.duplicate():
		fuse.time -= dt
		if fuse.time <= 0.0:
			fuses.erase(fuse)
			explode(fuse.cell, 2.3, 6.0, "grisou")
	_flow_acc += dt
	if _flow_acc >= 0.1:
		_flow_acc = fmod(_flow_acc, 0.1)
		_flow()


func cell_of(i: int) -> Vector2i:
	return Vector2i(i % W, floori(float(i) / W))


func _flow() -> void:
	if water.is_empty():
		return
	var keys := water.keys()
	keys.sort()
	keys.reverse()
	for i: int in keys:
		var amount: float = water.get(i, 0.0)
		var cell := cell_of(i)
		if solid(cell):
			water.erase(i)
			continue
		var below := cell + Vector2i.DOWN
		if not solid(below):
			var moved := minf(amount, 1.0 - water_at(below))
			if moved > 0.0:
				water[index(below)] = water_at(below) + moved
				amount -= moved
		elif _quench(below):
			amount = 0.0
		if amount > 0.03:
			var order: Array = [Vector2i.LEFT, Vector2i.RIGHT]
			if rng.randf() < 0.5:
				order.reverse()
			for side: Vector2i in order:
				var next := cell + side
				if solid(next):
					_quench(next)
					if rng.randf() < 0.02:
						soak(next, 3.0)
					continue
				var level := water_at(next)
				if amount > level + 0.02:
					var moved := (amount - level) * 0.32
					water[index(next)] = level + moved
					amount -= moved
		amount -= 0.0015
		if amount <= 0.03:
			water.erase(i)
		else:
			water[i] = amount


## L'eau éteint une braise dans un nuage de vapeur.
func _quench(cell: Vector2i) -> bool:
	if kind_at(cell) != EMBER:
		return false
	_put(cell, ROCK)
	changed.emit(cell)
	explode(cell, 1.5, 3.0, "vapeur")
	return true
