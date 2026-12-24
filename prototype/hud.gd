extends CanvasLayer
## Tout ce qui s'affiche par-dessus la mine : chrono, quota, humeur, bulles.

const Data = preload("res://data.gd")
const Ui = preload("res://ui.gd")
const Pick = preload("res://pick.gd")

var shift: Node3D
var root: Control
var paint: Control
var clock: Label
var place: Label
var money: Label
var mood: Label
var bag: Label
var prompt: Label
var lesson := 0
var toast_label: Label
var intro: PanelContainer
var intro_name: Label
var intro_text: Label
var bubbles: Dictionary = { }
var known: Array[String] = []

var _toast_time := 0.0
var _intro_time := 0.0
var _heart := 0.0
var _lesson_time := 0.0
var _gain := 0.0
var _time := 0.0


func setup(owner_shift: Node3D) -> void:
	shift = owner_shift
	root = Control.new()
	root.theme = Ui.theme()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paint = Control.new()
	paint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(paint)
	paint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paint.draw.connect(_draw_gauges)
	clock = _text(34, Control.PRESET_CENTER_TOP, Vector2(-100, 12), 200, true)
	place = _text(16, Control.PRESET_CENTER_TOP, Vector2(-200, 58), 400)
	money = _text(19, Control.PRESET_TOP_LEFT, Vector2(28, 64), 420)
	money.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	mood = _text(17, Control.PRESET_TOP_RIGHT, Vector2(-328, 18), 300)
	mood.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bag = _text(17, Control.PRESET_BOTTOM_RIGHT, Vector2(-328, -86), 300)
	bag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	toast_label = _text(28, Control.PRESET_CENTER_TOP, Vector2(-400, 104), 800, true)
	prompt = _text(18, Control.PRESET_TOP_LEFT, Vector2.ZERO, 340)
	intro = PanelContainer.new()
	intro.add_theme_stylebox_override("panel", Ui.box(Color(Data.NIGHT, 0.92), 14, 16))
	intro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(intro)
	intro.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	intro.offset_left = -260
	intro.offset_right = 260
	intro.offset_top = -150
	intro.offset_bottom = -64
	intro.visible = false
	var words := Ui.stack(intro, 2)
	intro_name = Ui.label(words, "", 22, Data.INK, true)
	intro_text = Ui.wrap(words, "", 17, Data.SOFT)


func _text(size: int, preset: int, offset: Vector2, width: float, heavy: bool = false) -> Label:
	var label := Ui.label(root, "", size, Data.INK, heavy)
	label.set_anchors_preset(preset)
	label.offset_left = offset.x
	label.offset_top = offset.y
	label.offset_right = offset.x + width
	label.offset_bottom = offset.y + size * 1.5
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_constant_override("outline_size", 8)
	label.add_theme_color_override("font_outline_color", Color(Data.DEEP, 0.85))
	return label


func toast(text: String, color: Color) -> void:
	toast_label.text = text
	toast_label.modulate = color
	_toast_time = 2.6


func pulse_hearts() -> void:
	_heart = 1.0


func gain() -> void:
	_gain = 1.0


func introduce(geode: Node3D) -> void:
	if known.has(geode.id):
		return
	known.append(geode.id)
	intro_name.text = geode.info().name
	intro_name.modulate = geode.info().light
	intro_text.text = geode.info().trait
	_intro_time = 6.5


func bubble(geode: Node3D, text: String, color: Color) -> void:
	if bubbles.has(geode):
		bubbles[geode].node.queue_free()
	elif bubbles.size() >= 4:
		var oldest = bubbles.keys()[0] # sans type : la géode a pu être mangée
		bubbles[oldest].node.queue_free()
		bubbles.erase(oldest)
	var node := PanelContainer.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_stylebox_override("panel", Ui.box(Color(1, 0.98, 0.95, 0.96 if color.a >= 1.0 else 0.55), 12, 8, Color(color, 1.0)))
	Ui.label(node, text, 16, Data.NIGHT)
	root.add_child(node)
	bubbles[geode] = { "node": node, "time": 1.4 + text.length() * 0.055 }


func _process(delta: float) -> void:
	if shift == null:
		return
	_time += delta
	_heart = move_toward(_heart, 0.0, delta * 2.0)
	_gain = move_toward(_gain, 0.0, delta * 4.0)
	_toast_time -= delta
	_intro_time -= delta
	toast_label.visible = _toast_time > 0.0
	toast_label.modulate.a = clampf(_toast_time * 2.5, 0.0, 1.0)
	_teach(delta)
	var seconds := ceili(shift.time_left)
	clock.text = "%d:%02d" % [floori(seconds / 60.0), seconds % 60] if not shift.leaving else "TROP TARD"
	clock.modulate = Data.HOT.lerp(Color.WHITE, 0.5 + 0.5 * sin(_time * 9.0)) if shift.time_left <= 60.0 else Color.WHITE
	var row := maxi(0, roundi(shift.miner.pos.y))
	var away: Vector2 = Vector2(22.0, minf(shift.cage, shift.model.lift_row)) - shift.miner.pos
	place.text = ("Surface" if shift.miner.pos.y < 0.0 else "%s, %d m" % [Data.stratum(row).name, row]) + ("" if away.length() < 4.0 else "    Ascenseur %s" % shift.arrow(away))
	var safe := caged_value()
	money.text = "%d G en poche   +%d G dans l'ascenseur" % [shift.gold, safe]
	money.modulate = Color.WHITE.lerp(Data.GOLD, _gain)
	mood.text = "Humeur de la mine : %s" % ["elle dort", "elle grogne", "elle bout"][clampi(floori(shift.noise / 38.0), 0, 2)]
	bag.text = "Sac %d/%d%s" % [shift.carried.size(), shift.capacity(), "   trop lourd !" if shift.load_ratio() > 0.75 else ""]
	_update_prompt()
	_update_bubbles(delta)
	paint.queue_redraw()


## La première nuit, une consigne à la fois, et seulement tant qu'elle sert.
func _teach(delta: float) -> void:
	var introducing := _intro_time > 0.0
	var text := ""
	if shift.night == 1 and not known.has("lecon"):
		var stored := caged_value() > 0
		var got: bool = stored or not shift.carried.is_empty()
		var steps := [
			[shift.cage >= 4.0 or shift.stats.blocks > 3, "Maintiens %s pour descendre. Cinq mètres suffisent pour commencer." % Ui.key("bas")],
			[shift.stats.blocks > 3, "Sors de la cabine et creuse : clic gauche en visant la roche."],
			[got or shift.nearest_geode(0, 1.75) != null, "Cherche une géode. Elles luisent, et elles marmonnent."],
			[got, "Casse la roche autour, sans frapper la géode. Puis %s pour l'extraire." % Ui.key("prendre")],
			[stored, "Rapporte-la à l'ascenseur. %s le fait venir à ta hauteur. Longe un mur en tenant %s pour grimper." % [Ui.key("siffler"), Ui.key("haut")]],
		]
		while lesson < steps.size() and steps[lesson][0]:
			lesson += 1
			_lesson_time = 12.0
		if lesson < steps.size():
			text = steps[lesson][1]
		else:
			_lesson_time -= delta
			text = "Elle est à l'abri. Recommence, et sois dans l'ascenseur à la surface avant 0:00."
			if _lesson_time <= 0.0:
				known.append("lecon")
	if not introducing and text != "":
		intro_name.text = "Consigne"
		intro_name.modulate = Data.MINT
		intro_text.text = text
	intro.visible = introducing or text != ""
	intro.modulate.a = clampf(_intro_time * 2.0, 0.0, 1.0) if introducing and text == "" else 1.0


func caged_value() -> int:
	var total := 0
	for geode in shift.geodes:
		if geode.state == 3:
			total += geode.value()
	return total


func _update_prompt() -> void:
	var text := ""
	var geode: Node3D = shift.nearest_geode(1, 1.25)
	if shift.in_cage() and shift.cage <= -0.95 and shift.elapsed > 15.0:
		text = "%s  finir le poste" % Ui.key("prendre")
	elif geode:
		text = "%s  ramasser" % Ui.key("prendre")
	else:
		geode = shift.nearest_geode(0, 1.75)
		if geode:
			text = "%s  extraire" % Ui.key("prendre") if shift.model.open_sides(geode.home) >= 2 else "Dégage un second côté, sans la frapper"
		elif shift.helmet_gone > 0.0:
			text = "%s  faire roter la Perle !" % Ui.key("tapoter")
		elif shift.miner.riding and shift.elapsed < 25.0 and shift.night > 1:
			text = "%s / %s  piloter l'ascenseur" % [Ui.key("haut"), Ui.key("bas")]
	prompt.visible = text != "" and not shift.over
	prompt.text = text
	prompt.position = shift.camera.unproject_position(shift.miner.global_position + Vector3(0, -0.75, 0)) * _ratio() - Vector2(170, 0)


func _ratio() -> Vector2:
	return root.size / Vector2(shift.get_viewport().get_visible_rect().size)


func _update_bubbles(delta: float) -> void:
	for geode in bubbles.keys():
		var entry: Dictionary = bubbles[geode]
		entry.time -= delta
		if entry.time <= 0.0 or not is_instance_valid(geode):
			entry.node.queue_free()
			bubbles.erase(geode)
			continue
		var at: Vector2 = shift.camera.unproject_position(geode.global_position + Vector3(0, 0.55, 0)) * _ratio()
		var node: PanelContainer = entry.node
		var goal := at - Vector2(node.size.x * 0.5, node.size.y + 6.0)
		if geode.state == 2:
			goal.x += 70.0 + node.size.x * 0.4
		goal = goal.clamp(Vector2(12, 158), root.size - node.size - Vector2(12, 165))
		node.position = goal if node.position == Vector2.ZERO else node.position.lerp(goal, minf(1.0, delta * 16.0))
		node.modulate.a = clampf(entry.time * 4.0, 0.0, 1.0)


func _bar(at: Vector2, size: Vector2, part: float, color: Color) -> void:
	paint.draw_style_box(Ui.box(Color(Data.DEEP, 0.8), 6), Rect2(at, size))
	if part > 0.01:
		paint.draw_style_box(Ui.box(color, 6), Rect2(at, Vector2(maxf(10.0, size.x * clampf(part, 0.0, 1.0)), size.y)))


func _draw_gauges() -> void:
	var wide := paint.size.x
	var high := paint.size.y
	for i in range(shift.max_hp):
		var full: bool = i < shift.hp
		var center := Vector2(46 + i * 40, 38 + (sin(_time * 40.0) * 4.0 * _heart if full else 0.0))
		var color := Data.HOT if full else Color("4a3a55")
		var dome := PackedVector2Array()
		for k in range(13):
			dome.append(center + Vector2(cos(PI + k * PI / 12.0) * 15.0, sin(PI + k * PI / 12.0) * 15.0))
		paint.draw_colored_polygon(dome, color)
		paint.draw_rect(Rect2(center + Vector2(-18, 0), Vector2(36, 5)), color.lightened(0.15))
		if full:
			paint.draw_circle(center + Vector2(0, -7), 4.0, Color("fff2c4"))
	var goal := float(shift.quota)
	_bar(Vector2(28, 98), Vector2(290, 14), (shift.gold + caged_value()) / goal, Data.MINT)
	if shift.gold > 0:
		_bar(Vector2(28, 98), Vector2(290, 14), shift.gold / goal, Data.GOLD)
	paint.draw_string(Ui.theme().default_font, Vector2(28, 132), "Quota %d G" % shift.quota, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Data.SOFT)
	_bar(Vector2(wide - 248, 48), Vector2(220, 12), shift.noise / 100.0, Data.MINT.lerp(Data.HOT, clampf(shift.noise / 80.0, 0.0, 1.0)))
	_bar(Vector2(wide - 248, high - 54), Vector2(220, 10), shift.load_ratio(), Data.MINT.lerp(Data.HOT, clampf(shift.load_ratio(), 0.0, 1.0)))
	_bar(Vector2(wide - 248, high - 34), Vector2(220, 10), shift.oil, Data.GOLD)
	paint.draw_string(Ui.theme().default_font, Vector2(wide - 324, high - 25), "Huile", HORIZONTAL_ALIGNMENT_RIGHT, 68, 15, Data.SOFT)
	for i in range(shift.pick.stones.size()):
		var center := Vector2(48 + i * 46, high - 44)
		var color: Color = Data.STONES[shift.pick.stones[i]].color
		var gem := PackedVector2Array()
		for k in range(6):
			gem.append(center + Vector2.from_angle(k * TAU / 6 - PI / 2) * 17.0)
		paint.draw_colored_polygon(gem, color.darkened(0.3))
		paint.draw_colored_polygon(PackedVector2Array([gem[0], gem[1], center, gem[5]]), color.lightened(0.35))
		paint.draw_colored_polygon(PackedVector2Array([gem[1], gem[2], center]), color)
	if shift.pick.count("metronome") > 0:
		var beat := fposmod(shift.pick.clock, Pick.BEAT) / Pick.BEAT
		var at: Vector2 = shift.camera.unproject_position(shift.miner.global_position) * _ratio()
		paint.draw_arc(at, 34.0 + 40.0 * (1.0 - beat), 0, TAU, 48, Color(1.0, 0.56, 0.77, 0.15 + beat * 0.5), 2.5, true)
		paint.draw_arc(at, 34.0, 0, TAU, 48, Color(1.0, 0.56, 0.77, 0.55), 1.5, true)
	if shift.blink > 0.8:
		paint.draw_rect(Rect2(Vector2.ZERO, paint.size), Color(0.9, 0.15, 0.1, (shift.blink - 0.8) * 0.5))
