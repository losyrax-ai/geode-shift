extends AStarGrid2D
## Chemin dans la mine : creuser coûte, monter demande un mur, le puits vide est dangereux.

const Model = preload("res://mine_model.gd")

var model: Model
var cage_row := 0


func prepare(mine: Model) -> void:
	model = mine
	region = Rect2i(0, 0, Model.W, Model.H)
	diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	update()


func path(from: Vector2i, to: Vector2i, cage: float) -> Array[Vector2i]:
	cage_row = roundi(cage)
	var low := Vector2i(1, 0)
	var high := Vector2i(Model.W - 2, Model.H - 2)
	return get_id_path(from.clamp(low, high), to.clamp(low, high))


func _estimate_cost(from: Vector2i, to: Vector2i) -> float:
	return absf(from.x - to.x) + absf(from.y - to.y) * 0.7


func _compute_cost(from: Vector2i, to: Vector2i) -> float:
	var kind := model.kind_at(to)
	if kind == Model.WALL or kind == Model.GEODE:
		return 400.0
	var cost := 1.0 if kind == Model.EMPTY else 1.6 + model.hp[model.index(to)] * 0.7
	if to.y < from.y:
		cost += 0.6
		if not (model.solid(from + Vector2i.LEFT) or model.solid(from + Vector2i.RIGHT) or model.solid(to + Vector2i.LEFT) or model.solid(to + Vector2i.RIGHT)):
			cost += 14.0
	elif to.y > from.y:
		cost = maxf(0.7, cost - 0.3)
	elif kind == Model.EMPTY and not model.solid(to + Vector2i.DOWN) and not model.solid(to + Vector2i.DOWN * 2):
		# Marcher dans le vide ne marche pas : dans une grande salle, on longe le sol jusqu'à un mur.
		cost += 9.0
	if absi(to.x - Model.SHAFT) <= 1 and to.y <= model.lift_row and to.y != cage_row:
		cost += 25.0
	return cost
