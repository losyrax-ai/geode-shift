extends RefCounted
## Boîte à outils de l'interface : thème, boutons, dessins de géodes et de pierres.

const Data = preload("res://data.gd")

static var _theme: Theme


static func font(heavy: bool = false) -> SystemFont:
	var result := SystemFont.new()
	result.font_names = PackedStringArray(["Arial Black", "Segoe UI Black", "Impact"] if heavy else ["Bahnschrift", "Trebuchet MS", "Verdana"])
	result.font_weight = 900 if heavy else 500
	result.allow_system_fallback = true
	return result


static func box(color: Color, radius: int = 12, margin: int = 0, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(margin)
	if border.a > 0.0:
		style.border_color = border
		style.set_border_width_all(2)
	return style


static func theme() -> Theme:
	if _theme:
		return _theme
	_theme = Theme.new()
	_theme.default_font = font()
	_theme.default_font_size = 18
	_theme.set_color("font_color", "Label", Data.INK)
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var fill: Color = { "normal": Data.TEAL, "hover": Data.TEAL.lightened(0.14), "pressed": Data.TEAL.darkened(0.25), "disabled": Color("2a2036"), "focus": Color.TRANSPARENT }[state]
		var style := box(fill, 12, 12, Data.MINT if state == "focus" else Color.TRANSPARENT)
		style.content_margin_left = 20
		style.content_margin_right = 20
		_theme.set_stylebox(state, "Button", style)
	_theme.set_color("font_color", "Button", Data.INK)
	_theme.set_color("font_hover_color", "Button", Color.WHITE)
	_theme.set_color("font_focus_color", "Button", Data.INK)
	_theme.set_color("font_disabled_color", "Button", Color("8d7f94"))
	_theme.set_font_size("font_size", "Button", 19)
	return _theme


static func label(parent: Node, text: String, size: int = 18, color: Color = Data.INK, heavy: bool = false) -> Label:
	var result := Label.new()
	result.text = text
	result.add_theme_font_size_override("font_size", size)
	result.add_theme_color_override("font_color", color)
	if heavy:
		result.add_theme_font_override("font", font(true))
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(result)
	return result


static func wrap(parent: Node, text: String, size: int = 18, color: Color = Data.INK) -> Label:
	var result := label(parent, text, size, color)
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return result


static func button(parent: Node, text: String, action: Callable, main: bool = false) -> Button:
	var result := Button.new()
	result.text = text
	result.custom_minimum_size.y = 48
	if main:
		for state: String in ["normal", "hover", "pressed"]:
			var style := box({ "normal": Data.HOT, "hover": Data.HOT.lightened(0.18), "pressed": Data.HOT.darkened(0.2) }[state], 12, 12)
			style.content_margin_left = 24
			style.content_margin_right = 24
			result.add_theme_stylebox_override(state, style)
		for state: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
			result.add_theme_color_override(state, Data.NIGHT)
	result.pressed.connect(action)
	parent.add_child(result)
	return result


static func stack(parent: Node, gap: int = 10, across: bool = false) -> BoxContainer:
	var result := BoxContainer.new()
	result.vertical = not across
	result.add_theme_constant_override("separation", gap)
	parent.add_child(result)
	return result


static func card(parent: Node, color: Color = Color("2a1f38"), margin: int = 20, gap: int = 10) -> BoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", box(color, 16, margin))
	parent.add_child(panel)
	return stack(panel, gap)


static func clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


## Nom de la touche tel qu'il est écrit sur le clavier du joueur (Z en AZERTY, W en QWERTY).
static func key(action: String) -> String:
	if action.begins_with("objet"):
		return action.right(1)
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var code: int = DisplayServer.keyboard_get_keycode_from_physical(event.physical_keycode) if DisplayServer.get_name() != "headless" else event.physical_keycode
			return { KEY_SPACE: "Espace" }.get(code, OS.get_keycode_string(code))
	return "?"


static func stars(quality: float) -> Color:
	return Data.MINT if quality >= 1.0 else (Data.GOLD if quality >= 0.8 else Data.HOT)


## Une pierre taillée, ou un emplacement vide.
class Stone extends Control:
	const Data = preload("res://data.gd")
	var id := "":
		set(value):
			id = value
			queue_redraw()

	func _init(stone: String = "", edge: float = 44.0) -> void:
		id = stone
		custom_minimum_size = Vector2(edge, edge)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var center := size * 0.5
		var r := minf(size.x, size.y) * 0.46
		if not Data.STONES.has(id):
			draw_arc(center, r * 0.8, 0, TAU, 40, Color(1, 1, 1, 0.22), 2.0, true)
			return
		var color: Color = Data.STONES[id].color
		var points := PackedVector2Array()
		var sides := 5 + Data.STONES.keys().find(id) % 4
		for i in range(sides):
			points.append(center + Vector2.from_angle(i * TAU / sides - PI / 2) * r)
		draw_colored_polygon(points, color.darkened(0.28))
		for i in range(sides):
			var next := points[(i + 1) % sides]
			var inner_a := center + (points[i] - center) * 0.52
			var inner_b := center + (next - center) * 0.52
			var light := 0.5 + 0.5 * cos((points[i] - center).angle() + PI * 0.7)
			draw_colored_polygon(PackedVector2Array([points[i], next, inner_b, inner_a]), color.darkened(0.45).lerp(color.lightened(0.35), light))
		var table := PackedVector2Array()
		for point in points:
			table.append(center + (point - center) * 0.52)
		draw_colored_polygon(table, color.lightened(0.18))


## Portrait d'une géode avec sa bouille, qui se fend quand on l'ouvre.
class Portrait extends Control:
	const Data = preload("res://data.gd")
	const LEFT := [Vector2(0, -30), Vector2(-6, -12), Vector2(5, -2), Vector2(-5, 12), Vector2(3, 29), Vector2(-18, 25), Vector2(-30, 8), Vector2(-28, -9), Vector2(-14, -27)]
	const RIGHT := [Vector2(0, -30), Vector2(-6, -12), Vector2(5, -2), Vector2(-5, 12), Vector2(3, 29), Vector2(9, 29), Vector2(26, 15), Vector2(29, -10), Vector2(12, -29)]
	var id := "ordinaire"
	var open := 0.0
	var shake := 0.0
	var stone := ""
	var time := randf() * 5.0
	var talk := 0.0

	func _init(geode: String = "ordinaire", edge: float = 200.0) -> void:
		id = geode
		custom_minimum_size = Vector2(edge, edge)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		time += delta
		shake = move_toward(shake, 0.0, delta * 3.0)
		talk = maxf(0.0, talk - delta)
		queue_redraw()

	func _draw() -> void:
		var info: Dictionary = Data.GEODES[id]
		var unit := minf(size.x, size.y) / 74.0
		var center := size * 0.5 + Vector2(sin(time * 60.0), cos(time * 47.0)) * shake * unit * 3.0
		var bob := sin(time * 2.2) * unit * 0.8
		center.y += bob
		if open > 0.0:
			for i in range(12):
				var angle := i * TAU / 12.0 + time * 0.3
				draw_line(center + Vector2.from_angle(angle) * unit * 22.0, center + Vector2.from_angle(angle) * unit * (28.0 + 6.0 * sin(time * 3.0 + i)) * open, Color(info.light, 0.4 * open), unit, true)
			# Trop petite, la pierre n'est qu'un point : rien à dessiner.
			if stone != "" and open > 0.05:
				var gem_color: Color = Data.STONES[stone].color
				var gem := PackedVector2Array()
				for i in range(6):
					gem.append(center + Vector2.from_angle(i * TAU / 6 - PI / 2) * unit * 15.0 * open)
				draw_colored_polygon(gem, gem_color.darkened(0.25))
				draw_colored_polygon(PackedVector2Array([gem[0], gem[1], center, gem[5]]), gem_color.lightened(0.5))
				draw_colored_polygon(PackedVector2Array([gem[1], gem[2], center]), gem_color)
				draw_colored_polygon(PackedVector2Array([gem[5], center, gem[4]]), gem_color.lightened(0.2))
		for half in range(2):
			var side := -1.0 if half == 0 else 1.0
			var points := PackedVector2Array()
			for point: Vector2 in (LEFT if half == 0 else RIGHT):
				points.append(center + (point.rotated(side * open * 0.5) + Vector2(side * open * 24.0, open * 5.0)) * unit)
			draw_colored_polygon(points, info.color if half == 0 else info.color.darkened(0.14))
		if open > 0.02:
			return
		draw_colored_polygon(PackedVector2Array([center + Vector2(-14, -27) * unit, center + Vector2(12, -29) * unit, center + Vector2(2, -18) * unit]), info.light)
		if id == "ordinaire":
			return
		var ink := Color("1d1528")
		var closed := id == "dragon" or fmod(time, 3.4) < 0.12
		for x: float in [-9.5, 9.5]:
			var eye := center + Vector2(x, -4) * unit
			if closed:
				draw_line(eye - Vector2(4, 0) * unit, eye + Vector2(4, 0) * unit, ink, unit * 1.4, true)
				continue
			draw_circle(eye, unit * 6.2, Color.WHITE, true, -1.0, true)
			draw_circle(eye + Vector2(sin(time * 0.9) * 2.0, 1.0) * unit, unit * 3.0, ink, true, -1.0, true)
		if id == "jarder":
			draw_line(center + Vector2(-17, -15) * unit, center + Vector2(-3, -11) * unit, Color("33581f"), unit * 2.6, true)
			draw_line(center + Vector2(4, -13) * unit, center + Vector2(17, -14) * unit, Color("33581f"), unit * 2.6, true)
		if id == "pleureuse":
			for x: float in [-9.5, 9.5]:
				var fall := fposmod(time * 0.8 + x * 0.05, 1.0)
				draw_circle(center + Vector2(x, 2.0 + fall * 16.0) * unit, unit * 1.9 * (1.0 - fall * 0.5), Color("c8f0ff"), true, -1.0, true)
		var gap := 1.5 + absf(sin(time * 17.0)) * 5.0 if talk > 0.0 else (7.0 if id == "diva" else 1.6)
		draw_set_transform(center + Vector2(0, 11) * unit, 0.0, Vector2(1.0, gap / 5.0))
		draw_circle(Vector2.ZERO, unit * 5.0, ink, true, -1.0, true)
		draw_set_transform(Vector2.ZERO)


## Le portrait de n'importe quel personnage de l'histoire : géode, humain, bête ou le Jeu lui-même.
static func avatar(who: String, edge: float = 200.0) -> Control:
	var story := preload("res://story.gd")
	if not story.PEOPLE.has(who) and preload("res://data.gd").GEODES.has(who):
		return Portrait.new(who, edge)
	var person: Dictionary = story.person(who)
	if person.kind == "geode":
		return Portrait.new(person.geode, edge)
	return Face.new(who, edge)


static func _arc_points(center: Vector2, radius: Vector2, from: float, to: float, steps: int = 18) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(steps + 1):
		var angle := lerpf(from, to, i / float(steps))
		points.append(center + Vector2(cos(angle) * radius.x, sin(angle) * radius.y))
	return points


## Un visage dessiné à partir d'une fiche : peau, cheveux, couvre-chef, regard, bouche, accessoires.
class Face extends Control:
	const Data = preload("res://data.gd")
	const Story = preload("res://story.gd")
	const Ui = preload("res://ui.gd")
	const INK := Color("1d1528")
	var who := "chef"
	var person: Dictionary
	var look: Dictionary
	var time := randf() * 5.0
	var talk := 0.0
	var shake := 0.0
	var u := 1.0
	var c := Vector2.ZERO

	func _init(id: String = "chef", edge: float = 200.0) -> void:
		who = id
		person = Story.person(id)
		look = person.get("look", { })
		custom_minimum_size = Vector2(edge, edge)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		time += delta
		talk = maxf(0.0, talk - delta)
		shake = move_toward(shake, 0.0, delta * 3.0)
		queue_redraw()

	func p(x: float, y: float) -> Vector2:
		return c + Vector2(x, y) * u

	func _draw() -> void:
		u = minf(size.x, size.y) / 74.0
		c = size * 0.5 + Vector2(sin(time * 60.0), cos(time * 47.0)) * shake * u * 3.0 + Vector2(0, sin(time * 2.0) * u * 0.7)
		match person.kind:
			"jeu":
				_draw_screen()
			"bete":
				_draw_beast()
			_:
				_draw_human()

	func _mouth_gap() -> float:
		return 1.0 + absf(sin(time * 17.0)) * 5.0 if talk > 0.0 else 0.0

	func _draw_human() -> void:
		var skin: Color = look.get("skin", Color("f2c2a0"))
		var hair: Color = look.get("hair", Color("5a3a22"))
		var shirt: Color = look.get("shirt", Color("e8e0d0"))
		var extra: Array = look.get("extra", [])
		var top: String = look.get("top", "")
		draw_colored_polygon(Ui._arc_points(p(0, 40), Vector2(31, 20) * u, PI, TAU), shirt)
		draw_rect(Rect2(p(-7, 14), Vector2(14, 10) * u), skin.darkened(0.12))
		if extra.has("cravate"):
			draw_colored_polygon(PackedVector2Array([p(-3, 22), p(3, 22), p(4.5, 37), p(0, 40), p(-4.5, 37)]), Color("b02a2a"))
		if extra.has("noeud"):
			draw_colored_polygon(PackedVector2Array([p(0, 24), p(-8, 20), p(-8, 28)]), Color("8a1a2a"))
			draw_colored_polygon(PackedVector2Array([p(0, 24), p(8, 20), p(8, 28)]), Color("8a1a2a"))
		if extra.has("collier"):
			for i in range(7):
				draw_circle(p(-9 + i * 3.0, 23.0 + sin(i / 6.0 * PI) * 3.0), u * 1.5, Color("f4f0ff"))
		if top in ["chignon", "permanente", "gomina"]:
			draw_colored_polygon(Ui._arc_points(p(0, -4), Vector2(24.5, 25) * u, PI * 0.92, TAU + PI * 0.08), hair)
		if top == "chignon":
			draw_circle(p(0, -30), u * 9.0, hair, true, -1.0, true)
		for side: float in [-1.0, 1.0]:
			draw_circle(p(side * 21.5, 0), u * 4.5, skin.darkened(0.08), true, -1.0, true)
		draw_set_transform(p(0, -1), 0.0, Vector2(1.0, 1.08))
		draw_circle(Vector2.ZERO, u * 21.5, skin, true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
		if extra.has("barbe"):
			draw_colored_polygon(Ui._arc_points(p(0, 4), Vector2(20.5, 19) * u, 0.1, PI - 0.1), Color(hair, 0.55))
		match top:
			"calvitie":
				for side: float in [-1.0, 1.0]:
					draw_circle(p(side * 20, -9), u * 6.5, hair, true, -1.0, true)
				draw_arc(p(-5, -18), u * 6.0, PI * 1.1, PI * 1.6, 8, Color(1, 1, 1, 0.35), u * 1.2, true)
			"chignon", "gomina":
				draw_colored_polygon(Ui._arc_points(p(0, -8), Vector2(21, 17) * u, PI, TAU), hair)
				if top == "gomina":
					draw_arc(p(-3, -12), u * 12.0, PI * 1.15, PI * 1.75, 10, hair.lightened(0.35), u * 1.3, true)
			"permanente":
				for i in range(9):
					var angle := PI + i * PI / 8.0
					draw_circle(p(cos(angle) * 19.0, -8.0 + sin(angle) * 17.0), u * 7.0, hair if i % 2 == 0 else hair.lightened(0.1), true, -1.0, true)
			"casquette":
				draw_colored_polygon(Ui._arc_points(p(0, -10), Vector2(22, 18) * u, PI, TAU), shirt.darkened(0.15))
				draw_colored_polygon(PackedVector2Array([p(8, -12), p(34, -9), p(33, -5), p(8, -7)]), shirt.darkened(0.3))
				for side: float in [-1.0, 1.0]:
					draw_circle(p(side * 19, -4), u * 4.0, hair, true, -1.0, true)
			"hautdeforme":
				for side: float in [-1.0, 1.0]:
					draw_circle(p(side * 20, -9), u * 5.0, hair, true, -1.0, true)
				draw_rect(Rect2(p(-15, -50), Vector2(30, 31) * u), INK)
				draw_rect(Rect2(p(-15, -27), Vector2(30, 4) * u), Color("8a1a2a"))
				draw_rect(Rect2(p(-25, -21), Vector2(50, 4.5) * u), INK)
			"chapeau":
				draw_colored_polygon(PackedVector2Array([p(-14, -18), p(-11, -36), p(11, -36), p(14, -18)]), Color("5a4a36"))
				draw_rect(Rect2(p(-14, -22), Vector2(28, 4) * u), Color("2a2018"))
				draw_colored_polygon(PackedVector2Array([p(-30, -15), p(30, -15), p(24, -19), p(-24, -19)]), Color("4a3c2c"))
		if extra.has("rides"):
			for y: float in [-15.0, -12.0]:
				draw_arc(p(0, y + 9.0), u * 11.0, PI * 1.3, PI * 1.7, 8, skin.darkened(0.25), u * 0.8, true)
			for side: float in [-1.0, 1.0]:
				draw_arc(p(side * 9, 6), u * 7.0, PI * 0.5 - side * 0.9, PI * 0.5 - side * 0.2, 6, skin.darkened(0.25), u * 0.8, true)
		if extra.has("boutons"):
			for spot: Vector2 in [Vector2(-13, 3), Vector2(-10, 7), Vector2(12, 5), Vector2(14, 1), Vector2(3, -14)]:
				draw_circle(p(spot.x, spot.y), u * 1.2, Color("e0584a"))
		if extra.has("mouche"):
			draw_circle(p(10, 9), u * 1.1, INK)
		_draw_eyes(look.get("eyes", "normal"), skin, hair)
		draw_arc(p(0, 1), u * 3.2, 0.3, PI - 0.3, 8, skin.darkened(0.28), u * 1.3, true)
		if extra.has("moustache"):
			draw_colored_polygon(PackedVector2Array([p(0, 5.5), p(-10, 6), p(-13, 10.5), p(-5, 9), p(0, 8), p(5, 9), p(13, 10.5), p(10, 6)]), hair)
		_draw_mouth(look.get("mouth", "plat"))
		if extra.has("clope"):
			draw_line(p(5, 13), p(15, 11), Color("f4f0e8"), u * 1.8)
			draw_circle(p(15.5, 11), u * 1.3, Color("ff7a3a"))
			for i in range(3):
				var rise := fposmod(time * 0.5 + i * 0.33, 1.0)
				draw_circle(p(17 + sin(time + i * 2.0) * 2.0, 9.0 - rise * 16.0), u * (1.5 + rise * 2.5), Color(1, 1, 1, 0.3 * (1.0 - rise)))

	func _draw_eyes(kind: String, skin: Color, hair: Color) -> void:
		var blink := fmod(time, 3.6) < 0.12
		for side: float in [-1.0, 1.0]:
			var eye := p(side * 8.5, -5)
			if kind == "soleil":
				draw_style_box(Ui.box(INK, int(u * 3.0)), Rect2(eye - Vector2(7, 4.5) * u, Vector2(14, 9) * u))
				draw_line(eye - Vector2(4, 2) * u, eye - Vector2(0, 3) * u, Color(1, 1, 1, 0.4), u, true)
				continue
			if blink:
				draw_line(eye - Vector2(4, 0) * u, eye + Vector2(4, 0) * u, INK, u * 1.3, true)
			else:
				draw_circle(eye, u * 5.0, Color.WHITE, true, -1.0, true)
				draw_circle(eye + Vector2(sin(time * 0.8) * 1.6, 0.6) * u, u * 2.4, INK, true, -1.0, true)
				if kind == "fatigue":
					draw_colored_polygon(Ui._arc_points(eye, Vector2(5.4, 5.4) * u, PI, TAU, 10), skin.darkened(0.1))
			if kind == "fatigue":
				draw_arc(eye + Vector2(0, 2) * u, u * 6.0, 0.4, PI - 0.4, 8, skin.darkened(0.3), u, true)
			if kind == "lunettes":
				draw_arc(eye, u * 7.0, 0, TAU, 20, INK, u * 1.3, true)
			draw_line(eye + Vector2(-5.5, -7.5 - side * (1.5 if who in ["chef", "huissier", "chiffre"] else 0.0)) * u, eye + Vector2(5.5, -7.5 + side * (1.5 if who in ["chef", "huissier", "chiffre"] else 0.0)) * u, hair.darkened(0.2), u * 1.6, true)
		if kind == "soleil" or kind == "lunettes":
			draw_line(p(-2, -5.5), p(2, -5.5), INK, u * 1.3, true)
		if kind == "monocle":
			draw_arc(p(8.5, -5), u * 7.2, 0, TAU, 20, Data.GOLD, u * 1.5, true)
			draw_line(p(14, -0.5), p(17, 16), Data.GOLD, u * 0.8, true)

	func _draw_mouth(kind: String) -> void:
		var gap := _mouth_gap()
		var at := p(0, 13)
		if gap > 0.0:
			draw_set_transform(at, 0.0, Vector2(1.0, gap / 5.0))
			draw_circle(Vector2.ZERO, u * 5.0, INK, true, -1.0, true)
			draw_set_transform(Vector2.ZERO)
			return
		match kind:
			"dents":
				draw_style_box(Ui.box(Color.WHITE, int(u * 2.0), 0, INK), Rect2(at - Vector2(8, 2.5) * u, Vector2(16, 6) * u))
				for x: float in [-4.0, 0.0, 4.0]:
					draw_line(at + Vector2(x, -2) * u, at + Vector2(x, 3) * u, Color(INK, 0.5), u * 0.6)
			"sourire":
				draw_arc(at - Vector2(0, 3) * u, u * 6.5, 0.35, PI - 0.35, 10, INK, u * 1.5, true)
			"moue":
				draw_arc(at + Vector2(0, 5) * u, u * 6.0, PI + 0.5, TAU - 0.5, 10, INK, u * 1.5, true)
			_:
				draw_line(at - Vector2(5.5, 0) * u, at + Vector2(5.5, 0) * u, INK, u * 1.5, true)

	## Le Jeu : un vieil écran avec une tête faite de pixels. Il saute de temps en temps.
	func _draw_screen() -> void:
		var mint: Color = person.color
		var jump := Vector2(randf_range(-2.0, 2.0), 0) * u if fmod(time, 2.9) < 0.06 else Vector2.ZERO
		draw_style_box(Ui.box(Color("3a2f4a"), int(u * 7.0)), Rect2(p(-31, -29), Vector2(62, 52) * u))
		draw_style_box(Ui.box(Color("0d1a1a"), int(u * 5.0), 0, mint), Rect2(p(-27, -25), Vector2(54, 44) * u))
		draw_rect(Rect2(p(-5, 23), Vector2(10, 6) * u), Color("3a2f4a"))
		draw_rect(Rect2(p(-15, 29), Vector2(30, 4) * u), Color("3a2f4a"))
		var blink := fmod(time, 4.1) < 0.14
		for side: float in [-1.0, 1.0]:
			if blink:
				draw_rect(Rect2(p(side * 11 - 5, -8) + jump, Vector2(10, 2) * u), mint)
			else:
				draw_rect(Rect2(p(side * 11 - 4, -13) + jump, Vector2(8, 10) * u), mint)
				draw_rect(Rect2(p(side * 11 - 1 + sin(time * 0.7) * 1.5, -9) + jump, Vector2(3, 4) * u), Color("0d1a1a"))
		var gap := _mouth_gap()
		if gap > 0.0:
			draw_rect(Rect2(p(-7, 5) + jump, Vector2(14, 2.0 + gap * 1.4) * u), mint)
		else:
			for i in range(5):
				draw_rect(Rect2(p(-10 + i * 4, 6.0 + (2.0 if i == 0 or i == 4 else 4.0)) + jump, Vector2(4, 2) * u), mint)
		for i in range(11):
			draw_rect(Rect2(p(-27, -25 + i * 4.0 + fmod(time * 3.0, 4.0)), Vector2(54, 1) * u), Color(0, 0, 0, 0.22))
		draw_circle(p(24, 22), u * 1.3, Color("ff5a4a") if fmod(time, 1.0) < 0.5 else Color("5a2a2a"))

	func _draw_beast() -> void:
		var color: Color = person.color
		var top: String = look.get("top", "")
		if top == "cornes":
			for side: float in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([p(side * 12, -20), p(side * 30, -36), p(side * 22, -12)]), color.darkened(0.4))
		if top == "damier":
			for y in range(6):
				for x in range(6):
					draw_rect(Rect2(p(-27 + x * 9, -26 + y * 9 + (randf_range(-1.0, 1.0) if fmod(time + x, 1.3) < 0.05 else 0.0)), Vector2(9, 9) * u), Color("ff00dc") if (x + y) % 2 == 0 else Color("0a0a0a"))
		else:
			draw_set_transform(p(0, 2), 0.0, Vector2(1.08, 1.0))
			draw_circle(Vector2.ZERO, u * 27.0, color, true, -1.0, true)
			draw_set_transform(Vector2.ZERO)
			for spot: Vector2 in [Vector2(-17, 14), Vector2(15, 17), Vector2(20, -9), Vector2(-21, -6)]:
				draw_circle(p(spot.x, spot.y), u * 4.0, color.darkened(0.16), true, -1.0, true)
		match top:
			"couronne":
				draw_colored_polygon(PackedVector2Array([p(-17, -20), p(-20, -38), p(-10, -29), p(0, -41), p(10, -29), p(20, -38), p(17, -20)]), Data.GOLD)
				for x: float in [-20.0, 0.0, 20.0]:
					draw_circle(p(x, -39 if x != 0.0 else -42), u * 2.2, Color("ff5a8a"))
			"cuvette":
				draw_arc(p(0, -22), u * 15.0, PI, TAU, 16, Color("f4f4ff"), u * 5.0, true)
				draw_rect(Rect2(p(-17, -22), Vector2(34, 4) * u), Color("f4f4ff"))
			"bonnet":
				draw_colored_polygon(Ui._arc_points(p(0, -13), Vector2(24, 22) * u, PI, TAU), Color("d8342a"))
				draw_rect(Rect2(p(-24, -15), Vector2(48, 5) * u), Color("f4f4ff"))
				draw_circle(p(0, -36), u * 5.0, Color("f4f4ff"), true, -1.0, true)
		var open := _mouth_gap()
		for side: float in [-1.0, 1.0]:
			var eye := p(side * 10.5, -5)
			draw_circle(eye, u * 7.0, Color.WHITE, true, -1.0, true)
			draw_circle(eye + Vector2(sin(time * 1.1) * 1.5, 0.5) * u, u * 2.6, INK, true, -1.0, true)
			draw_line(eye + Vector2(-8, -10 - side * 4.0) * u, eye + Vector2(8, -10 + side * 4.0) * u, INK, u * 2.6, true)
		var mouth := Rect2(p(-13, 10), Vector2(26, 6.0 + open * 1.8) * u)
		draw_style_box(Ui.box(INK, int(u * 3.0)), mouth)
		if look.get("teeth", false):
			for i in range(6):
				var x := -12.0 + i * 4.2
				draw_colored_polygon(PackedVector2Array([p(x, 10), p(x + 4, 10), p(x + 2, 14)]), Color.WHITE)
		if top == "moustache":
			draw_colored_polygon(PackedVector2Array([p(0, 5), p(-16, 4), p(-24, 12), p(-8, 10), p(0, 8), p(8, 10), p(24, 12), p(16, 4)]), Color("f4f4ff"))
			draw_arc(p(10.5, -5), u * 9.0, 0, TAU, 20, Data.GOLD, u * 1.4, true)
