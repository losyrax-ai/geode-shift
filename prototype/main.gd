extends Node
## Enchaîne les écrans : titre, contrat, poste, atelier, fin. Garde et sauvegarde la semaine.

const Data = preload("res://data.gd")
const Ui = preload("res://ui.gd")
const Shift = preload("res://shift.gd")
const Workshop = preload("res://workshop.gd")
const Sfx = preload("res://sfx.gd")
const SaveStore = preload("res://save_store.gd")

const SAVE_PATH := "user://semaine.save"
const KEYS := {
	"gauche": [KEY_A, KEY_LEFT], "droite": [KEY_D, KEY_RIGHT], "haut": [KEY_W, KEY_UP], "bas": [KEY_S, KEY_DOWN],
	"sauter": [KEY_SPACE], "prendre": [KEY_E], "tapoter": [KEY_F], "siffler": [KEY_R], "creuser": [KEY_CTRL], "pause": [KEY_ESCAPE],
}
const PADS := {
	"sauter": JOY_BUTTON_A, "prendre": JOY_BUTTON_B, "tapoter": JOY_BUTTON_Y, "siffler": JOY_BUTTON_LEFT_SHOULDER,
	"creuser": JOY_BUTTON_X, "pause": JOY_BUTTON_START, "gauche": JOY_BUTTON_DPAD_LEFT, "droite": JOY_BUTTON_DPAD_RIGHT, "haut": JOY_BUTTON_DPAD_UP, "bas": JOY_BUTTON_DPAD_DOWN,
}
const STICK := { "gauche": [JOY_AXIS_LEFT_X, -1.0], "droite": [JOY_AXIS_LEFT_X, 1.0], "haut": [JOY_AXIS_LEFT_Y, -1.0], "bas": [JOY_AXIS_LEFT_Y, 1.0], "creuser": [JOY_AXIS_TRIGGER_RIGHT, 1.0] }

var sfx: Sfx
var layer: CanvasLayer
var screen: Node
var pause_menu: Control
var run: Dictionary = { }
var record := { "nights": 0, "wins": 0, "gold": 0 }
var volume := 0.8
var save_path := SAVE_PATH
var known: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	setup_inputs()
	sfx = Sfx.new()
	add_child(sfx)
	layer = CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_load()
	sfx.volume = volume
	show_title()


static func setup_inputs() -> void:
	for action: String in KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.3)
		for code: Key in KEYS[action]:
			var key := InputEventKey.new()
			key.physical_keycode = code
			InputMap.action_add_event(action, key)
		if PADS.has(action):
			var pad := InputEventJoypadButton.new()
			pad.button_index = PADS[action]
			InputMap.action_add_event(action, pad)
		if STICK.has(action):
			var stick := InputEventJoypadMotion.new()
			stick.axis = STICK[action][0]
			stick.axis_value = STICK[action][1]
			InputMap.action_add_event(action, stick)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	if not InputMap.action_has_event("creuser", click):
		InputMap.action_add_event("creuser", click)


func _show(node: Node) -> void:
	if screen:
		screen.queue_free()
	screen = node
	if node is Control:
		layer.add_child(node)
	else:
		node.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(node)


func _page() -> BoxContainer:
	var page := Control.new()
	page.theme = Ui.theme()
	var back := ColorRect.new()
	back.color = Data.NIGHT
	page.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	page.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_show(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := Ui.stack(center, 16)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	return column


func _line(column: Node, text: String, size: int, color: Color = Data.INK, heavy: bool = false) -> Label:
	var label := Ui.label(column, text, size, color, heavy)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


# --- Écrans --------------------------------------------------------------------

func show_title() -> void:
	sfx.loop("atelier", 0.35)
	var column := _page()
	var family := Ui.stack(column, 6, true)
	family.alignment = BoxContainer.ALIGNMENT_CENTER
	for id: String in ["pleureuse", "couple", "jarder", "diva", "oeuf"]:
		var portrait := Ui.Portrait.new(id, 190 if id == "jarder" else 118)
		portrait.size_flags_vertical = Control.SIZE_SHRINK_END
		family.add_child(portrait)
	_line(column, "GEODE SHIFT", 68, Data.INK, true)
	_line(column, "Tiens cinq nuits chez Gravats & Fils.", 22, Data.SOFT)
	var buttons := Ui.stack(column, 10)
	buttons.custom_minimum_size.x = 360
	buttons.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if not run.is_empty():
		Ui.button(buttons, "Reprendre à la nuit %d" % run.night, show_contracts, true).grab_focus()
	var fresh := Ui.button(buttons, "Nouvelle semaine", new_run, run.is_empty())
	if run.is_empty():
		fresh.grab_focus()
	_add_volume(buttons)
	Ui.button(buttons, "Quitter", func(): get_tree().quit())
	if record.nights > 0:
		_line(column, "Record : nuit %d%s" % [record.nights, ", %d CDI" % record.wins if record.wins > 0 else ""], 17, Data.GOLD)


func _add_volume(parent: Node) -> void:
	var line := Ui.stack(parent, 14, true)
	Ui.label(line, "Son", 18, Data.SOFT)
	var slider := HSlider.new()
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = volume
	slider.custom_minimum_size = Vector2(200, 40)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(value: float):
		volume = value
		sfx.volume = value
		sfx.play("ui", 0.5))
	slider.drag_ended.connect(func(_changed: bool): _save())
	line.add_child(slider)


func new_run() -> void:
	run = { "night": 1, "gold": 0, "stones": [], "gear": { }, "seed": randi_range(1, 2000000000) }
	_save()
	show_contracts()


func offers() -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(run.seed) + int(run.night) * 7919
	var twists: Array = Data.TWISTS.keys()
	var result: Array[Dictionary] = []
	var used: Array = []
	for contract: Dictionary in Data.CONTRACTS:
		var twist := "rien"
		if not (run.night == 1 and contract.id == "court"):
			twist = twists[rng.randi_range(0, twists.size() - 1)]
			while used.has(twist):
				twist = twists[rng.randi_range(0, twists.size() - 1)]
		used.append(twist)
		result.append({
			"id": contract.id, "name": contract.name, "text": contract.text, "minutes": contract.minutes,
			"quota": Data.quota(run.night, contract), "twist": twist, "prime": Data.TWISTS[twist].prime, "seed": rng.randi_range(1, 2000000000),
		})
	return result


func show_contracts() -> void:
	sfx.loop("atelier", 0.35)
	sfx.loop("ambiance", 0.0)
	var column := _page()
	_line(column, "Nuit %d sur %d" % [run.night, Data.NIGHTS] if run.night <= Data.NIGHTS else "Nuit %d, heures supplémentaires" % run.night, 42, Data.INK, true)
	var lines: Array = Data.CHEF.hello if run.night == 1 else Data.CHEF.night
	_line(column, "« %s »" % lines[(int(run.night) + int(run.seed)) % lines.size()], 20, Data.SOFT)
	var deep := Data.lift_depth(run.night)
	_line(column, "L'ascenseur descend jusqu'à %d m, couche %s. Tu as %d G." % [deep, Data.stratum(deep).name, run.gold], 18, Data.MINT)
	var row := Ui.stack(column, 18, true)
	for offer in offers():
		var card := Ui.card(row, Color("2a1f38"), 22, 10)
		card.get_parent().custom_minimum_size = Vector2(300, 330)
		Ui.label(card, offer.name, 26, Data.INK, true)
		Ui.label(card, "%d minutes" % offer.minutes, 22, Data.GOLD)
		Ui.wrap(card, offer.text, 16, Data.SOFT)
		var gap := Control.new()
		gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_child(gap)
		var twist: Dictionary = Data.TWISTS[offer.twist]
		Ui.label(card, twist.name, 19, Data.MINT)
		Ui.wrap(card, twist.text + (" Géodes payées +%d %%." % roundi(twist.prime * 100) if twist.prime > 0.0 else ""), 16, Data.INK)
		Ui.label(card, "Quota %d G" % offer.quota, 24, Data.HOT, true)
		var go := Ui.button(card, "Descendre", start_shift.bind(offer), true)
		if offer.id == "court":
			go.grab_focus()
	if not run.stones.is_empty():
		var gems := Ui.stack(column, 8, true)
		gems.alignment = BoxContainer.ALIGNMENT_CENTER
		for id: String in run.stones:
			gems.add_child(Ui.Stone.new(id, 38))
	Ui.button(column, "Retour au titre", show_title).size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func start_shift(offer: Dictionary) -> void:
	sfx.stop_loops()
	sfx.play("ding", 0.6)
	var shift := Shift.new()
	_show(shift)
	shift.begin({
		"night": run.night, "quota": offer.quota, "twist": offer.twist, "gear": run.gear, "minutes": offer.minutes,
		"seed": offer.seed, "stones": run.stones,
	}, sfx)
	shift.hud.known.assign(known)
	shift.finished.connect(func(result: Dictionary):
		known.assign(shift.hud.known)
		sfx.play("ding" if result.reason == "remonte" else "fail", 0.7)
		await get_tree().create_timer(1.3).timeout
		if screen == shift:
			show_workshop(result, offer))


func show_workshop(result: Dictionary, offer: Dictionary) -> void:
	var workshop := Workshop.new()
	_show(workshop)
	workshop.setup(run, result, offer, sfx)
	workshop.passed.connect(func():
		record.nights = maxi(record.nights, run.night)
		record.gold = maxi(record.gold, run.gold)
		if run.night == Data.NIGHTS:
			record.wins += 1)
	workshop.fired.connect(show_end.bind(false))
	workshop.closed.connect(func():
		var finished_week: bool = run.night == Data.NIGHTS
		run.night += 1
		_save()
		if finished_week:
			show_end(true)
		else:
			show_contracts())


func show_end(won: bool) -> void:
	sfx.play("win" if won else "fail", 0.8)
	var column := _page()
	var portrait := Ui.Portrait.new("jarder" if won else "pleureuse", 220)
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(portrait)
	_line(column, "CDI décroché" if won else "Viré à la nuit %d" % run.night, 48, Data.MINT if won else Data.HOT, true)
	var lines: Array = Data.CHEF.cdi if won else Data.CHEF.fired
	_line(column, "« %s »" % lines[randi_range(0, lines.size() - 1)], 20, Data.SOFT)
	var gems := Ui.stack(column, 8, true)
	gems.alignment = BoxContainer.ALIGNMENT_CENTER
	for id: String in run.stones:
		gems.add_child(Ui.Stone.new(id, 44))
	var row := Ui.stack(column, 14, true)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	if won:
		Ui.button(row, "Continuer en heures supplémentaires", show_contracts, true).grab_focus()
	else:
		run = { }
		_save()
		Ui.button(row, "Nouvelle semaine", new_run, true).grab_focus()
	Ui.button(row, "Titre", show_title)


# --- Pause et sauvegarde ---------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and screen is Shift and not screen.over:
		toggle_pause()


func toggle_pause() -> void:
	if pause_menu:
		pause_menu.queue_free()
		pause_menu = null
		get_tree().paused = false
		return
	get_tree().paused = true
	pause_menu = Control.new()
	pause_menu.theme = Ui.theme()
	layer.add_child(pause_menu)
	pause_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var veil := ColorRect.new()
	veil.color = Color(Data.DEEP, 0.78)
	pause_menu.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	pause_menu.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := Ui.card(center, Color("2a1f38"), 28, 12)
	Ui.label(card, "Pause syndicale", 32, Data.INK, true)
	Ui.button(card, "Reprendre", toggle_pause, true).grab_focus()
	_add_volume(card)
	Ui.wrap(card, "Déplacement : %s %s %s %s ou les flèches\nCreuser : clic gauche ou Ctrl\nSauter : %s\nPrendre, poser : %s\nConsoler une géode : %s\nSiffler l'ascenseur : %s" % [Ui.key("haut"), Ui.key("gauche"), Ui.key("bas"), Ui.key("droite"), Ui.key("sauter"), Ui.key("prendre"), Ui.key("tapoter"), Ui.key("siffler")], 17, Data.SOFT).custom_minimum_size.x = 380
	Ui.button(card, "Abandonner cette nuit", func():
		toggle_pause()
		sfx.stop_loops()
		show_contracts())


func _save() -> void:
	if save_path == "":
		return
	var error := SaveStore.write(save_path, { "run": run, "record": record, "volume": volume, "known": known })
	if error != OK:
		push_warning("Sauvegarde impossible : %s" % error_string(error))


## Les identifiants inconnus sont ignorés, les manquants prennent leur valeur de départ :
## une sauvegarde ancienne survit à l'ajout ou au retrait de contenu.
func _load() -> void:
	if save_path == "":
		return
	for data in SaveStore.read_candidates(save_path):
		record.merge(data.get("record", { }), true)
		volume = clampf(float(data.get("volume", 0.8)), 0.0, 1.0)
		for id in data.get("known", []):
			if Data.GEODES.has(id) or id == "lecon":
				known.append(id)
		run = clean_run(data.get("run", { }))
		return


static func clean_run(data: Variant) -> Dictionary:
	if not data is Dictionary or not data.has("night"):
		return { }
	var stones: Array = []
	for id in data.get("stones", []):
		if Data.STONES.has(id) and stones.size() < Data.SLOTS:
			stones.append(id)
	var gear := { }
	for id in data.get("gear", { }):
		if Data.GEAR.has(id):
			gear[id] = clampi(int(data.gear[id]), 0, Data.GEAR[id].costs.size())
	return { "night": maxi(1, int(data.night)), "gold": maxi(0, int(data.get("gold", 0))), "stones": stones, "gear": gear, "seed": int(data.get("seed", 1)) }
