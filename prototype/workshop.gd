extends Control
## L'atelier : ouvrir, sertir ou vendre, payer le quota, puis s'équiper.

const Data = preload("res://data.gd")
const Ui = preload("res://ui.gd")
const CrackGame = preload("res://crack_game.gd")

signal passed
signal fired
signal closed

const CLOSED_PRICE := 0.6

var run: Dictionary
var result: Dictionary
var quota := 0
var prime := 0.0
var sfx: Node
var haul: Array[Dictionary] = []
var current := -1
var stone := ""
var factor := 1.0
var word := ""
var choosing := false
var phase := "tri"
var portrait: Ui.Portrait

var money: Label
var goal: Label
var tray: BoxContainer
var tray_list: BoxContainer
var bench: BoxContainer
var sockets: BoxContainer
var footer: BoxContainer


func setup(run_state: Dictionary, shift_result: Dictionary, contract: Dictionary, sound: Node) -> void:
	run = run_state
	result = shift_result
	quota = contract.quota
	prime = contract.prime
	sfx = sound
	haul.assign(result.geodes)
	theme = Ui.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Data.NIGHT
	add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var edge := MarginContainer.new()
	add_child(edge)
	edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		edge.add_theme_constant_override("margin_" + side, 28)
	var page := Ui.stack(edge, 18)
	var head := Ui.stack(page, 24, true)
	var title := Ui.label(head, "L'atelier, nuit %d" % run.night, 34, Data.INK, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	money = Ui.label(head, "", 28, Data.GOLD, true)
	goal = Ui.label(head, "", 22, Data.SOFT)
	goal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var middle := Ui.stack(page, 18, true)
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tray = _column(middle, 250)
	bench = _column(middle, 0)
	bench.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bench.alignment = BoxContainer.ALIGNMENT_CENTER
	sockets = _column(middle, 340)
	footer = Ui.stack(page, 14, true)
	footer.alignment = BoxContainer.ALIGNMENT_END
	run.gold += int(result.gold)
	if result.reason != "remonte":
		run.gold = maxi(0, run.gold - 20)
	_refresh()
	sfx.loop("atelier", 0.42)


func _column(parent: Node, width: float) -> BoxContainer:
	var column := Ui.card(parent, Color("2a1f38"), 18, 10)
	column.get_parent().custom_minimum_size.x = width
	return column


func price(geode: Dictionary, quality: float) -> int:
	return maxi(1, roundi(geode.value * quality * (1.0 + prime)))


func owed() -> int:
	return maxi(0, quota - int(run.gold))


func _refresh() -> void:
	money.text = "%d G" % run.gold
	goal.text = "Quota : %d G" % quota if phase == "tri" else "Quota payé"
	goal.modulate = Data.MINT if owed() == 0 or phase != "tri" else Data.HOT
	_fill_tray()
	_fill_sockets()
	_fill_bench()
	_fill_footer()


func _fill_tray() -> void:
	Ui.clear(tray)
	Ui.label(tray, "Butin", 22, Data.INK, true)
	if haul.is_empty():
		Ui.wrap(tray, "Plus rien à trier." if result.geodes.size() > 0 else "L'ascenseur est remonté vide. Même lui a l'air déçu.", 17, Data.SOFT)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tray.add_child(scroll)
	tray_list = Ui.stack(scroll, 8)
	tray_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(haul.size()):
		var button := Ui.button(tray_list, "%s  %d G" % [Data.GEODES[haul[i].id].name, price(haul[i], 1.0)], _choose.bind(i))
		button.add_theme_font_size_override("font_size", 15)
		button.custom_minimum_size.y = 38
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.disabled = stone != "" or i == current
		button.add_theme_color_override("font_color", Data.GEODES[haul[i].id].light)


func _choose(index: int) -> void:
	current = index
	stone = ""
	choosing = false
	sfx.play("ui", 0.4)
	_refresh()


func _fill_sockets() -> void:
	Ui.clear(sockets)
	Ui.label(sockets, "Ta pioche", 22, Data.INK, true)
	Ui.wrap(sockets, "Choisis l'emplacement à remplacer." if choosing else "Cinq pierres au plus. Deux pierres identiques se renforcent.", 15, Data.HOT if choosing else Data.SOFT)
	for i in range(Data.SLOTS):
		var line := Ui.stack(sockets, 12, true)
		var id: String = run.stones[i] if i < run.stones.size() else ""
		line.add_child(Ui.Stone.new(id, 46))
		var words := Ui.stack(line, 0)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if id == "":
			Ui.label(words, "Emplacement libre", 16, Color("8d7f94"))
			continue
		Ui.label(words, Data.STONES[id].name, 17, Data.STONES[id].color)
		Ui.wrap(words, Data.STONES[id].text, 13, Data.SOFT)
		if choosing or (phase == "tri" and haul.is_empty() and owed() > 0):
			var act := Ui.button(line, "Remplacer" if choosing else "Vendre 25 G", _use_slot.bind(i))
			act.add_theme_font_size_override("font_size", 14)
			act.custom_minimum_size.y = 36


func _use_slot(index: int) -> void:
	if choosing:
		run.stones[index] = stone
		_settled("buy")
	else:
		run.stones.remove_at(index)
		run.gold += 25
		sfx.play("coin", 0.6)
		_refresh()


func _fill_bench() -> void:
	Ui.clear(bench)
	portrait = null
	if phase == "magasin":
		_fill_shop()
		return
	if current < 0:
		var text: String = {
			"remonte": "Tu es remonté à l'heure. Choisis une géode : ouvre-la pour sa pierre ou pour en tirer un meilleur prix.",
			"oublie": "L'ascenseur est parti sans toi. Une équipe t'a remonté au matin : 20 G de frais, et ton sac est resté en bas.",
			"ko": "On t'a remonté sur un brancard. Cause officielle : %s. 20 G d'infirmerie, et ton sac est resté en bas." % Data.CAUSES.get(result.stats.get("cause", ""), "la fatigue"),
		}[result.reason]
		var lines := Ui.wrap(bench, text, 20)
		lines.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var stats: Dictionary = result.stats
		var facts := Ui.wrap(bench, "%d blocs cassés, %d G d'or ramassés, %d Grignotes écrasées.\nPlus longue réaction : %d coups d'un seul." % [stats.blocks, result.gold, stats.thieves, stats.chain], 17, Data.SOFT)
		facts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return
	var geode: Dictionary = haul[current]
	var info: Dictionary = Data.GEODES[geode.id]
	portrait = Ui.Portrait.new(geode.id, 210)
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bench.add_child(portrait)
	var name_label := Ui.label(bench, info.name, 28, info.light, true)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if stone == "":
		var note := Ui.wrap(bench, info.trait + ("" if geode.health > 0.99 else "\nAbîmée : %d %% de sa valeur." % roundi(geode.health * 100.0)), 17, Data.SOFT)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var row := Ui.stack(bench, 14, true)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		Ui.button(row, "Ouvrir", _open, true).grab_focus()
		Ui.button(row, "Vendre fermée  %d G" % price(geode, CLOSED_PRICE), _sell.bind(CLOSED_PRICE))
	else:
		portrait.open = 1.0
		portrait.stone = stone
		name_label.text = "%s : %s" % [word, Data.STONES[stone].name]
		name_label.add_theme_color_override("font_color", Data.STONES[stone].color)
		var effect := Ui.wrap(bench, Data.STONES[stone].text, 19)
		effect.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var owned: int = run.stones.count(stone)
		if owned > 0:
			var twin := Ui.wrap(bench, "Tu en as déjà %d : l'effet sera renforcé." % owned, 16, Data.MINT)
			twin.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var row := Ui.stack(bench, 14, true)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		var keep := Ui.button(row, "Sertir sur la pioche", _keep, true)
		keep.disabled = choosing
		Ui.button(row, "Vendre  %d G" % price(geode, factor), _sell.bind(factor)).grab_focus()


func _open() -> void:
	var game := CrackGame.new()
	var row := bench.get_child(bench.get_child_count() - 1)
	bench.remove_child(row)
	row.queue_free()
	for button in tray_list.get_children():
		if button is Button:
			button.disabled = true
	Ui.clear(footer)
	game.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bench.add_child(game)
	game.start(haul[current].id, sfx)
	game.bumped.connect(func(amount: float): portrait.shake = maxf(portrait.shake, amount))
	game.done.connect(_opened)


func _opened(quality: float, verdict: String) -> void:
	factor = quality
	word = verdict
	var own: String = Data.GEODES[haul[current].id].stone
	var found: String = own if own != "" else Data.COMMON_STONES[randi_range(0, Data.COMMON_STONES.size() - 1)]
	portrait.shake = 1.0
	portrait.stone = found
	var tween := create_tween()
	tween.tween_interval(0.18)
	tween.tween_callback(func(): sfx.play("reveal", 0.6, lerpf(0.8, 1.1, clampf(quality - 0.4, 0.0, 1.0))))
	tween.tween_property(portrait, "open", 1.0, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.25)
	tween.tween_callback(func():
		stone = found
		_refresh())


func _keep() -> void:
	if run.stones.size() < Data.SLOTS:
		run.stones.append(stone)
		_settled("buy")
	else:
		choosing = true
		sfx.play("ui", 0.4)
		_refresh()


func _sell(quality: float) -> void:
	run.gold += price(haul[current], quality)
	_settled("coin")


func _settled(sound: String) -> void:
	sfx.play(sound, 0.7)
	haul.remove_at(current)
	stone = ""
	choosing = false
	current = mini(current, haul.size() - 1)
	_refresh()


func _fill_footer() -> void:
	Ui.clear(footer)
	if phase == "magasin":
		Ui.button(footer, "Nuit suivante", func(): closed.emit(), true)
		return
	if not haul.is_empty() and stone == "":
		Ui.button(footer, "Tout vendre fermé", _sell_all)
	if owed() == 0:
		var pay := Ui.button(footer, "Payer le quota  %d G" % quota, _pay, true)
		pay.disabled = stone != ""
	elif haul.is_empty():
		var chance: int = run.stones.size() * 25
		if chance >= owed():
			Ui.label(footer, "Il manque %d G. Vends une pierre de ta pioche." % owed(), 18, Data.HOT)
		Ui.button(footer, "Avouer au chef", func(): fired.emit())
	else:
		Ui.label(footer, "Il manque %d G" % owed(), 20, Data.HOT).size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _sell_all() -> void:
	for geode in haul:
		run.gold += price(geode, CLOSED_PRICE)
	haul.clear()
	current = -1
	sfx.play("coin", 0.8)
	_refresh()


func _pay() -> void:
	if owed() > 0:
		return
	# Le butin restant est vendu fermé : rien ne se perd par inattention.
	for geode in haul:
		run.gold += price(geode, CLOSED_PRICE)
	haul.clear()
	current = -1
	run.gold -= quota
	phase = "magasin"
	sfx.play("win", 0.6)
	passed.emit()
	_refresh()


func _fill_shop() -> void:
	bench.alignment = BoxContainer.ALIGNMENT_BEGIN
	var said: String = Data.CHEF.win[(int(run.night) - 1) % Data.CHEF.win.size()]
	Ui.wrap(bench, "« %s »" % said, 20, Data.INK)
	Ui.label(bench, "Magasin de la compagnie", 24, Data.MINT, true)
	for id: String in Data.GEAR:
		var item: Dictionary = Data.GEAR[id]
		var level: int = run.gear.get(id, 0)
		var line := Ui.stack(bench, 14, true)
		var words := Ui.stack(line, 0)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Ui.label(words, "%s  %s" % [item.name, "●".repeat(level) + "○".repeat(item.costs.size() - level)], 20)
		Ui.label(words, item.text, 15, Data.SOFT)
		var maxed: bool = level >= item.costs.size()
		var buy := Ui.button(line, "Au maximum" if maxed else "%d G" % item.costs[level], _buy.bind(id))
		buy.custom_minimum_size.x = 130
		buy.disabled = maxed or run.gold < item.costs[level]


func _buy(id: String) -> void:
	var level: int = run.gear.get(id, 0)
	var cost: int = Data.GEAR[id].costs[level]
	if run.gold < cost:
		return
	run.gold -= cost
	run.gear[id] = level + 1
	sfx.play("buy", 0.7)
	_refresh()
