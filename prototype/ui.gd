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
			if stone != "":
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
