extends Control
## Joue une scène de l'histoire : un portrait, un nom, un texte qui s'écrit.
## Une étape est [personnage, texte] ou une commande : ["@son", id], ["@plantage", ""], ["@generique", ""], ["@titre", texte].

const Data = preload("res://data.gd")
const Story = preload("res://story.gd")
const Ui = preload("res://ui.gd")

signal done

const SPEED := 46.0

var steps: Array = []
var vars: Dictionary = { }
var sfx: Node
var index := -1
var shown := 0.0
var full := ""
var voice: Array = ["o", 1.0]
var waiting := 0.0 # une commande occupe l'écran : on n'avance pas
var finished := false
var instant := false # pour les tests : tout passe sans attendre

var back: ColorRect
var band: ColorRect
var holder: Control
var face: Control
var name_label: Label
var text_label: Label
var hint: Label
var overlay: Control
var credits: Control

var _syllable := 0.0
var _time := 0.0
var _pop := 0.0
var _credit_time := -1.0
var _who := ""


func play(scene_steps: Array, variables: Dictionary, sound: Node) -> void:
	steps = scene_steps
	vars = variables
	sfx = sound
	theme = Ui.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	back = ColorRect.new()
	back.color = Color(Data.DEEP, 0.96)
	add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	band = ColorRect.new()
	band.color = Color(Data.MINT, 0.12)
	add_child(band)
	band.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	band.offset_top = -150
	band.offset_bottom = 170
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var line := Ui.stack(center, 40, true)
	holder = Control.new()
	holder.custom_minimum_size = Vector2(300, 300)
	line.add_child(holder)
	var words := Ui.stack(line, 10)
	words.custom_minimum_size = Vector2(640, 280)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	name_label = Ui.label(words, "", 30, Data.INK, true)
	text_label = Ui.wrap(words, "", 25, Data.INK)
	text_label.custom_minimum_size = Vector2(640, 170)
	hint = Ui.label(words, "", 15, Data.SOFT)
	var skip := Ui.button(self, "Passer la scène", _end)
	skip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	skip.offset_left = -220
	skip.offset_right = -24
	skip.offset_top = 20
	skip.offset_bottom = 64
	skip.focus_mode = Control.FOCUS_NONE
	_next()


func fill(text: String) -> String:
	for key: String in vars:
		text = text.replace("{%s}" % key, str(vars[key]))
	return text


func _next() -> void:
	if finished:
		return
	index += 1
	if index >= steps.size():
		_end()
		return
	var step: Array = steps[index]
	var who: String = step[0]
	if who.begins_with("@"):
		_command(who, fill(str(step[1])) if step.size() > 1 else "")
		return
	var person: Dictionary = Story.person(who)
	if who != _who:
		_who = who
		Ui.clear(holder)
		face = Ui.avatar(who, 300)
		holder.add_child(face)
		_pop = 1.0
		band.color = Color(person.color, 0.13)
	name_label.text = person.name
	name_label.add_theme_color_override("font_color", person.color)
	voice = person.voice
	full = fill(step[1])
	shown = float(full.length()) if instant else 0.0
	text_label.text = full if instant else ""
	hint.text = ""
	if instant:
		_next.call_deferred()


func _command(what: String, value: String) -> void:
	match what:
		"@son":
			sfx.play(value, 0.7)
			_next()
		"@titre":
			if DisplayServer.get_name() != "headless":
				DisplayServer.window_set_title(value)
			_next()
		"@plantage":
			if instant:
				_next()
			else:
				_fake_crash()
		"@generique":
			if instant:
				_next()
			else:
				_roll_credits()
		_:
			_next()


## Le jeu fait semblant de planter. Il s'en remet très bien.
func _fake_crash() -> void:
	waiting = 3.4
	sfx.play("error", 0.7)
	sfx.set("muted", true)
	overlay = Control.new()
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var veil := ColorRect.new()
	veil.color = Color(1, 1, 1, 0.55)
	overlay.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Ui.box(Color("f0f0f0"), 4, 0, Color("8a8a8a")))
	center.add_child(panel)
	var column := Ui.stack(panel, 0)
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", Ui.box(Color("2a5ad8"), 0, 8))
	column.add_child(bar)
	Ui.label(bar, "geode_shift.exe", 15, Color.WHITE)
	var body := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		body.add_theme_constant_override("margin_" + side, 22)
	column.add_child(body)
	var lines := Ui.stack(body, 10)
	Ui.label(lines, "Geode Shift a cessé de fonctionner.", 20, Color("1a1a1a"))
	Ui.label(lines, "Windows recherche une solution au problème…", 15, Color("4a4a4a"))
	Ui.label(lines, "(Il n'y en a pas. Le problème, c'est %s.)" % vars.get("joueur", "toi"), 15, Color("4a4a4a"))
	var bar_back := ColorRect.new()
	bar_back.color = Color("c8c8c8")
	bar_back.custom_minimum_size = Vector2(420, 14)
	lines.add_child(bar_back)
	var bar_fill := ColorRect.new()
	bar_fill.color = Color("3aa84a")
	bar_fill.size = Vector2(0, 14)
	bar_back.add_child(bar_fill)
	create_tween().tween_property(bar_fill, "size:x", 420.0, 3.0)


func _roll_credits() -> void:
	_credit_time = 0.0
	waiting = 9999.0
	sfx.music("titre", 0.8)
	credits = Control.new()
	credits.clip_contents = true
	add_child(credits)
	credits.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var veil := ColorRect.new()
	veil.color = Data.DEEP
	credits.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := Ui.stack(credits, 14)
	column.name = "rouleau"
	column.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	column.offset_left = -500
	column.offset_right = 500
	for i in range(Story.CREDITS.size()):
		var line := Ui.label(column, fill(Story.CREDITS[i]), 54 if i == 0 else 24, Data.GOLD if i == 0 else Data.INK, i == 0)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.custom_minimum_size.y = 34
	var skip := Ui.label(credits, "Espace : passer", 14, Data.SOFT)
	skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	skip.offset_left = -170
	skip.offset_top = -40


func _process(delta: float) -> void:
	if finished:
		return
	_time += delta
	_pop = move_toward(_pop, 0.0, delta * 4.0)
	if face:
		face.scale = Vector2.ONE * (1.0 + _pop * 0.08)
		face.pivot_offset = face.size * 0.5
	if credits:
		_credit_time += delta
		var roll: Control = credits.get_node("rouleau")
		roll.position.y = size.y - _credit_time * 74.0
		if roll.position.y + roll.size.y < -20.0:
			_stop_credits()
		return
	if waiting > 0.0:
		waiting -= delta
		if waiting <= 0.0:
			if overlay:
				overlay.queue_free()
				overlay = null
				sfx.set("muted", false)
			_next()
		return
	if shown < full.length():
		shown = minf(full.length(), shown + delta * SPEED)
		text_label.text = full.substr(0, floori(shown))
		if face:
			face.talk = 0.2
		_syllable -= delta
		if _syllable <= 0.0 and voice[0] != "":
			_syllable = randf_range(0.075, 0.12)
			sfx.play("vox_" + ["a", "e", "i", "o", "u", voice[0]][randi_range(0, 5)], 0.42, voice[1], 0.12, 0.05)
	else:
		hint.text = "▶  %s ou clic" % Ui.key("sauter")
		hint.modulate.a = 0.5 + 0.5 * sin(_time * 5.0)


func _stop_credits() -> void:
	credits.queue_free()
	credits = null
	waiting = 0.0
	_next()


func advance() -> void:
	if finished:
		return
	if credits:
		_stop_credits()
	elif waiting > 0.0:
		return
	elif shown < full.length():
		shown = full.length()
		text_label.text = full
	else:
		sfx.play("ui", 0.3)
		_next()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		advance()
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("sauter") or event.is_action_pressed("prendre") or event.is_action_pressed("ui_accept"):
		advance()
		get_viewport().set_input_as_handled()


func _end() -> void:
	if finished:
		return
	finished = true
	if overlay:
		sfx.set("muted", false)
	done.emit()
