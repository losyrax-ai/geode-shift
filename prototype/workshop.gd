extends Control
## L'atelier, après le poste : ouvrir, sertir, vendre, mettre au coffre, livrer Mamie, puis payer le quota.
## Un quota raté ne vaut plus la porte : il part sur l'ardoise.

const Data = preload("res://data.gd")
const Story = preload("res://story.gd")
const Ui = preload("res://ui.gd")
const Career = preload("res://career.gd")
const CrackGame = preload("res://crack_game.gd")

signal closed(paid: bool)

var career: Career
var result: Dictionary
var quota := 0
var prime := 0.0
var fee := 0
var sfx: Node
var haul: Array[Dictionary] = []
var current := -1
var stone := ""
var factor := 1.0
var word := ""
var choosing := false
var phase := "tri"
var paid := true
var payment: Dictionary = { }
var medals: Array[Dictionary] = []
var note := ""
var portrait: Ui.Portrait

var money: Label
var goal: Label
var tray: BoxContainer
var tray_list: BoxContainer
var bench: BoxContainer
var sockets: BoxContainer
var footer: BoxContainer


func setup(state: Career, shift_result: Dictionary, contract: Dictionary, sound: Node) -> void:
	career = state
	result = shift_result
	quota = contract.quota
	prime = contract.prime
	sfx = sound
	haul.assign(result.geodes)
	fee = career.record(result)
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
	var title := Ui.label(head, "L'atelier, %de nuit" % career.s.night, 34, Data.INK, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	money = Ui.label(head, "", 28, Data.GOLD, true)
	goal = Ui.label(head, "", 22, Data.SOFT)
	goal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var middle := Ui.stack(page, 18, true)
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tray = _column(middle, 270)
	bench = _column(middle, 0)
	bench.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bench.alignment = BoxContainer.ALIGNMENT_CENTER
	sockets = _column(middle, 340)
	footer = Ui.stack(page, 14, true)
	footer.alignment = BoxContainer.ALIGNMENT_END
	_refresh()
	sfx.music("hub", 0.3)


func _column(parent: Node, width: float) -> BoxContainer:
	var column := Ui.card(parent, Data.CARD, 18, 10)
	column.get_parent().custom_minimum_size.x = width
	return column


## Le prix affiché. Le Mytho affiche ce qu'il prétend valoir : la vérité tombe à la vente.
func shown_price(geode: Dictionary, quality: float) -> int:
	var shown := geode.duplicate()
	shown.value = geode.get("claimed", geode.value)
	return career.price(shown, quality, prime)


func owed() -> int:
	return maxi(0, quota - int(career.s.gold))


func _refresh() -> void:
	money.text = "%s G" % Data.money(career.s.gold)
	goal.text = "Quota : %s G" % Data.money(quota) if phase == "tri" else ("Quota payé" if paid else "Sur l'ardoise")
	goal.modulate = Data.MINT if (owed() == 0 and phase == "tri") or (phase != "tri" and paid) else Data.HOT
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
		var wanted := "  ✉" if career.wants(haul[i].id) else ""
		var button := Ui.button(tray_list, "%s  %s G%s" % [Data.GEODES[haul[i].id].name, Data.money(shown_price(haul[i], 1.0)), wanted], _choose.bind(i))
		button.add_theme_font_size_override("font_size", 15)
		button.custom_minimum_size.y = 38
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.disabled = stone != "" or i == current or phase != "tri"
		button.add_theme_color_override("font_color", Data.GEODES[haul[i].id].light)


func _choose(index: int) -> void:
	current = index
	stone = ""
	choosing = false
	note = ""
	sfx.play("ui", 0.4)
	_refresh()


func _fill_sockets() -> void:
	Ui.clear(sockets)
	var slots := career.slots()
	var stones: Array = career.s.stones
	Ui.label(sockets, "Ta pioche", 22, Data.INK, true)
	Ui.wrap(sockets, "Choisis l'emplacement à remplacer." if choosing else "%d pierres au plus. Deux pierres identiques se renforcent." % slots, 15, Data.HOT if choosing else Data.SOFT)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sockets.add_child(scroll)
	var list := Ui.stack(scroll, 8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(slots):
		var line := Ui.stack(list, 12, true)
		var id: String = stones[i] if i < stones.size() else ""
		line.add_child(Ui.Stone.new(id, 44))
		var words := Ui.stack(line, 0)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if id == "":
			Ui.label(words, "Emplacement libre", 16, Color("8d7f94"))
			continue
		Ui.label(words, Data.STONES[id].name, 17, Data.STONES[id].color)
		Ui.wrap(words, Data.STONES[id].text, 13, Data.SOFT)
		if choosing or (phase == "tri" and haul.is_empty() and owed() > 0):
			var act := Ui.button(line, "Remplacer" if choosing else "Vendre %s G" % Data.money(career.stone_resale()), _use_slot.bind(i))
			act.add_theme_font_size_override("font_size", 14)
			act.custom_minimum_size.y = 36


func _use_slot(index: int) -> void:
	if choosing:
		career.s.stones[index] = stone
		_settled("buy")
	else:
		career.sell_stone(index)
		sfx.play("coin", 0.6)
		_refresh()


func _fill_bench() -> void:
	Ui.clear(bench)
	portrait = null
	bench.alignment = BoxContainer.ALIGNMENT_CENTER
	if phase == "bilan":
		_fill_summary()
		return
	if current < 0:
		_fill_welcome()
		return
	var geode: Dictionary = haul[current]
	var info: Dictionary = Data.GEODES[geode.id]
	portrait = Ui.Portrait.new(geode.id, 200)
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bench.add_child(portrait)
	var name_label := Ui.label(bench, info.name, 28, info.light, true)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var rate := career.market(geode.id)
	if stone == "":
		var extra := "" if geode.health > 0.99 else "\nAbîmée : %d %% de sa valeur." % roundi(geode.health * 100.0)
		if career.unlocked("bourse"):
			extra += "\nCours du jour : ×%s." % ("%.2f" % rate).replace(".", ",")
		var trait_label := Ui.wrap(bench, info.trait + extra, 17, Data.SOFT)
		trait_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var row := Ui.stack(bench, 12, true)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		Ui.button(row, "Ouvrir", _open, true).grab_focus()
		Ui.button(row, "Vendre fermée  %s G" % Data.money(shown_price(geode, Career.CLOSED_PRICE)), _sell.bind(Career.CLOSED_PRICE))
		var more := Ui.stack(bench, 12, true)
		more.alignment = BoxContainer.ALIGNMENT_CENTER
		if career.unlocked("bourse"):
			var keep := Ui.button(more, "Au coffre  (%d/%d)" % [career.s.vault.size(), career.vault_size()], _store)
			keep.disabled = career.s.vault.size() >= career.vault_size()
		if career.wants(geode.id):
			Ui.button(more, "Livrer à Mamie", _deliver)
	else:
		portrait.open = 1.0
		portrait.stone = stone
		name_label.text = "%s : %s" % [word, Data.STONES[stone].name]
		name_label.add_theme_color_override("font_color", Data.STONES[stone].color)
		var effect := Ui.wrap(bench, Data.STONES[stone].text, 19)
		effect.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var owned: int = career.s.stones.count(stone)
		if owned > 0:
			var twin := Ui.wrap(bench, "Tu en as déjà %d : l'effet sera renforcé." % owned, 16, Data.MINT)
			twin.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var row := Ui.stack(bench, 14, true)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		var keep := Ui.button(row, "Sertir sur la pioche", _keep, true)
		keep.disabled = choosing
		Ui.button(row, "Vendre  %s G" % Data.money(shown_price(geode, factor)), _sell.bind(factor)).grab_focus()


func _fill_welcome() -> void:
	var stats: Dictionary = result.get("stats", { })
	var text: String = {
		"remonte": "Tu es remonté à l'heure. Choisis une géode : ouvre-la pour sa pierre ou pour en tirer un meilleur prix.",
		"oublie": "L'ascenseur est parti sans toi. Kévin t'a remonté au matin, dans une brouette : %s G de frais, et ton sac est resté en bas." % Data.money(fee),
		"ko": "On t'a remonté sur un brancard. Cause officielle : %s. %s G d'infirmerie, et ton sac est resté en bas." % [Data.CAUSES.get(stats.get("cause", ""), "la fatigue"), Data.money(fee)],
	}.get(result.reason, "")
	if note != "":
		text = note
	var lines := Ui.wrap(bench, text, 20)
	lines.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var facts := "%d blocs cassés, %s G d'or ramassés, %d bestioles écrasées.\nPlus longue réaction : %d coups d'un seul." % [stats.get("blocks", 0), Data.money(result.get("gold", 0)), stats.get("thieves", 0), stats.get("chain", 0)]
	if not result.get("found", []).is_empty():
		facts += "\nVitrines secrètes découvertes cette nuit : %d." % result.found.size()
	if int(result.get("seized", 0)) > 0:
		facts += "\nMaître Saisie a emporté de quoi réduire ta dette de %s G. C'est sa façon de dire bonjour." % Data.money(result.seized)
	var details := Ui.wrap(bench, facts, 17, Data.SOFT)
	details.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _fill_summary() -> void:
	var who := "chef"
	var lines: Array = Story.CHEF.win if paid else Story.CHEF.fail
	var top := Ui.stack(bench, 18, true)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	var face := Ui.avatar(who, 130)
	top.add_child(face)
	face.talk = 1.6
	var said := Ui.wrap(top, "« %s »" % lines[(int(career.s.night) + int(career.s.seed)) % lines.size()], 21, Data.INK)
	said.custom_minimum_size.x = 380
	said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if paid:
		var ok := Ui.wrap(bench, "Quota payé : %s G. Le reste est à toi." % Data.money(quota), 19, Data.MINT)
		ok.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		var bad := Ui.wrap(bench, "Il manquait %s G. Avec la majoration, ça fait %s G de plus sur ton ardoise. Personne ne te vire : on t'endette, c'est plus moderne." % [Data.money(payment.short), Data.money(payment.added)], 19, Data.HOT)
		bad.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for medal: Dictionary in medals:
		var line := Ui.wrap(bench, "★ Médaille : %s. %s  (+1 ticket resto)" % [medal.name, medal.text], 17, Data.GOLD)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _open() -> void:
	var game := CrackGame.new()
	var count := bench.get_child_count()
	for i in range(2):
		var row := bench.get_child(count - 1 - i)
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
	if career.s.stones.size() < career.slots():
		career.s.stones.append(stone)
		_settled("buy")
	else:
		choosing = true
		sfx.play("ui", 0.4)
		_refresh()


func _sell(quality: float) -> void:
	var geode: Dictionary = haul[current]
	var amount := career.sell(geode, quality, prime)
	note = ""
	if geode.id == "mytho":
		var claimed := shown_price(geode, quality)
		if amount > claimed * 1.1:
			note = "Le Mytho annonçait %s G. Il en valait %s. Pour une fois qu'il se sous-estime." % [Data.money(claimed), Data.money(amount)]
			sfx.play("jackpot", 0.5)
		elif amount < claimed * 0.9:
			note = "Le Mytho annonçait %s G. L'expert en a donné %s. « C'est le marché qui n'y connaît rien », dit-il." % [Data.money(claimed), Data.money(amount)]
			sfx.play("fail", 0.4)
	_settled("coin")


func _store() -> void:
	if career.store(haul[current]):
		_settled("clonk")


func _deliver() -> void:
	var order := career.deliver(haul[current])
	if order.is_empty():
		return
	note = "Mamie : « Reçu. Continue. »" if order.has("partial") else "Commande complète ! Mamie paie %s G%s. « T'es moins con que t'en as l'air. »" % [Data.money(order.pay), " et un ticket resto" if int(order.get("tr", 0)) > 0 else ""]
	_settled("coin" if order.has("partial") else "jackpot")


func _settled(sound: String) -> void:
	sfx.play(sound, 0.7)
	haul.remove_at(current)
	stone = ""
	choosing = false
	current = mini(current, haul.size() - 1) if note == "" else -1
	_refresh()


func _fill_footer() -> void:
	Ui.clear(footer)
	if phase == "bilan":
		Ui.button(footer, "Retour à la base", func(): closed.emit(paid), true).grab_focus()
		return
	if stone != "":
		return
	if not haul.is_empty():
		Ui.button(footer, "Tout vendre fermé", _sell_all)
	if owed() == 0:
		Ui.button(footer, "Payer le quota  %s G" % Data.money(quota), _pay, true)
	else:
		Ui.label(footer, "Il manque %s G" % Data.money(owed()), 20, Data.HOT).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		Ui.button(footer, "Mettre le reste sur l'ardoise  (+%s G de dette)" % Data.money(ceili(owed() * Career.PENALTY)), _pay)


func _sell_all() -> void:
	for geode in haul:
		career.sell(geode, Career.CLOSED_PRICE, prime)
	haul.clear()
	current = -1
	sfx.play("coin", 0.8)
	_refresh()


func _pay() -> void:
	# Le butin restant est vendu fermé : rien ne se perd par inattention.
	for geode in haul:
		career.sell(geode, Career.CLOSED_PRICE, prime)
	haul.clear()
	current = -1
	payment = career.pay_quota(quota)
	paid = payment.paid
	medals = career.check_medals()
	phase = "bilan"
	sfx.play("win" if paid else "stamp", 0.6)
	if not medals.is_empty():
		sfx.play("jackpot", 0.5)
	_refresh()
