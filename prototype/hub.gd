extends Control
## La base, entre deux nuits : on y choisit son contrat, on y dépense, on y spécule, on s'y endette.
## Chaque service a son tenancier, qui a toujours quelque chose à dire.

const Data = preload("res://data.gd")
const Story = preload("res://story.gd")
const Ui = preload("res://ui.gd")
const Career = preload("res://career.gd")

signal descend(offer: Dictionary)
signal fight
signal leave
signal changed

## Identifiant, libellé, service à débloquer.
const TABS := [
	["descendre", "Descendre", ""], ["magasin", "Magasin", "magasin"], ["bourse", "Bourse et coffre", "bourse"], ["sites", "Installations", "sites"],
	["banque", "Banque", "banque"], ["commandes", "Commandes", "commandes"], ["noir", "Marché noir", "noir"], ["ce", "Comité d'entreprise", "ce"], ["journal", "Ton dossier", ""],
]

var career: Career
var sfx: Node
var vars: Dictionary = { }
var tab := "descendre"
var picking: Dictionary = { } # une pierre achetée attend qu'on choisisse l'emplacement à remplacer

var gold_label: Label
var tr_label: Label
var debt_label: Label
var tabs_box: BoxContainer
var npc_holder: Control
var npc_face: Control
var npc_name: Label
var npc_line: Label
var content: BoxContainer
var modal: Control

var _line := ""
var _shown := 0.0
var _voice: Array = ["o", 1.0]
var _syllable := 0.0


func setup(state: Career, sound: Node, variables: Dictionary) -> void:
	career = state
	sfx = sound
	vars = variables
	theme = Ui.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Data.NIGHT
	add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stripe := ColorRect.new()
	stripe.color = Color(career.site().strata[1][1], 0.22)
	add_child(stripe)
	stripe.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	stripe.offset_bottom = 92
	var edge := MarginContainer.new()
	add_child(edge)
	edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		edge.add_theme_constant_override("margin_" + side, 22)
	var page := Ui.stack(edge, 14)
	var head := Ui.stack(page, 22, true)
	var titles := Ui.stack(head, 0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var s: Dictionary = career.s
	Ui.label(titles, "Gravats & Fils, %s" % career.site().name, 28, Data.INK, true)
	var where := "Chapitre %d, nuit %d sur %d" % [s.chapter + 1, s.step, Data.STEPS] if not career.endless() else "Heures sup, tour %d, nuit %d sur %d" % [s.chapter - Data.BIOMES.size() + 1, s.step, Data.STEPS]
	Ui.label(titles, "%s  ·  %de nuit de ta carrière" % [where, s.night], 16, Data.SOFT)
	gold_label = Ui.label(head, "", 28, Data.GOLD, true)
	tr_label = Ui.label(head, "", 20, Data.MINT)
	tr_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	debt_label = Ui.label(head, "", 20, Data.HOT)
	debt_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var body := Ui.stack(page, 16, true)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := Ui.stack(body, 8)
	left.custom_minimum_size.x = 236
	tabs_box = Ui.stack(left, 6)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(gap)
	var tip := Ui.wrap(left, Story.TIPS[randi_range(0, Story.TIPS.size() - 1)], 13, Color("8d7f94"))
	tip.custom_minimum_size.x = 220
	Ui.button(left, "Écran titre", func(): leave.emit())
	var main := Ui.card(body, Data.CARD, 18, 12)
	main.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var npc := Ui.stack(main, 14, true)
	npc_holder = Control.new()
	npc_holder.custom_minimum_size = Vector2(92, 92)
	npc.add_child(npc_holder)
	var npc_words := Ui.stack(npc, 2)
	npc_words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	npc_words.alignment = BoxContainer.ALIGNMENT_CENTER
	npc_name = Ui.label(npc_words, "", 17, Data.MINT, true)
	npc_line = Ui.wrap(npc_words, "", 19, Data.INK)
	npc_line.custom_minimum_size.y = 50
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_child(scroll)
	content = Ui.stack(scroll, 10)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	open_tab("descendre")
	if int(s.event) >= 0 and int(s.event) < Story.EVENTS.size():
		_show_event(int(s.event))


func fill(text: String) -> String:
	for key: String in vars:
		text = text.replace("{%s}" % key, str(vars[key]))
	return text


func available(entry: Array) -> bool:
	return entry[2] == "" or career.unlocked(entry[2])


func open_tab(id: String) -> void:
	tab = id
	picking = { }
	career.s.flags["vu_" + id] = true
	var talk: Array = Story.TALK.get(id, ["jeu", ["…"]])
	_say(talk[0], talk[1][randi_range(0, talk[1].size() - 1)])
	refresh()


func _say(who: String, line: String) -> void:
	var person: Dictionary = Story.person(who)
	Ui.clear(npc_holder)
	npc_face = Ui.avatar(who, 92)
	npc_holder.add_child(npc_face)
	npc_name.text = person.name
	npc_name.add_theme_color_override("font_color", person.color)
	_voice = person.voice
	_line = fill(line)
	_shown = 0.0
	npc_line.text = ""


func refresh() -> void:
	var s: Dictionary = career.s
	gold_label.text = "%s G" % Data.money(s.gold)
	tr_label.text = "%d tickets resto" % s.tr if career.unlocked("ce") or s.tr > 0 else ""
	debt_label.text = "Dette %s G" % Data.money(s.debt) if s.debt > 0 else "Sans dette"
	debt_label.add_theme_color_override("font_color", Data.HOT if s.debt > 0 else Data.MINT)
	Ui.clear(tabs_box)
	for entry: Array in TABS:
		if not available(entry):
			continue
		var fresh: bool = not s.flags.get("vu_" + entry[0], false)
		var button := Ui.button(tabs_box, entry[1] + ("   ● nouveau" if fresh else ""), open_tab.bind(entry[0]), entry[0] == tab)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.y = 44
		if fresh:
			button.add_theme_color_override("font_color", Data.GOLD)
	Ui.clear(content)
	match tab:
		"descendre": _fill_descend()
		"magasin": _fill_shop()
		"bourse": _fill_market()
		"sites": _fill_sites()
		"banque": _fill_bank()
		"commandes": _fill_orders()
		"noir": _fill_black()
		"ce": _fill_committee()
		"journal": _fill_file()


func _process(delta: float) -> void:
	if _shown < _line.length():
		_shown = minf(_line.length(), _shown + delta * 48.0)
		npc_line.text = _line.substr(0, floori(_shown))
		if npc_face:
			npc_face.talk = 0.2
		_syllable -= delta
		if _syllable <= 0.0 and _voice[0] != "" and modal == null:
			_syllable = randf_range(0.075, 0.12)
			sfx.play("vox_" + ["a", "e", "i", "o", "u", _voice[0]][randi_range(0, 5)], 0.36, _voice[1], 0.12, 0.05)


func _did(sound: String = "buy") -> void:
	sfx.play(sound, 0.6)
	changed.emit()
	refresh()


func _title(text: String, color: Color = Data.MINT) -> void:
	Ui.label(content, text, 22, color, true)


## Une ligne de boutique : un nom, un détail, un bouton à droite.
func _row(title: String, detail: String, action: String, callback: Callable, enabled: bool = true, color: Color = Data.INK) -> Button:
	var line := Ui.stack(content, 14, true)
	var words := Ui.stack(line, 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Ui.label(words, title, 19, color)
	if detail != "":
		Ui.wrap(words, detail, 14, Data.SOFT)
	if action == "":
		return null
	var button := Ui.button(line, action, callback)
	button.custom_minimum_size = Vector2(170, 42)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.disabled = not enabled
	return button


func _dots(level: int, most: int) -> String:
	return "●".repeat(level) + "○".repeat(most - level) if most <= 7 else "niveau %d" % level


# --- Descendre ------------------------------------------------------------------

func _fill_descend() -> void:
	var s: Dictionary = career.s
	var report: Dictionary = s.get("report", { })
	if not report.is_empty():
		var lines: Array[String] = []
		if int(report.get("income", 0)) > 0:
			lines.append("Tes installations ont rapporté %s G." % Data.money(report.income))
		if int(report.get("interest", 0)) > 0:
			lines.append("M. Agios a ajouté %s G d'intérêts à ta dette." % Data.money(report.interest))
		if str(report.get("kevin", "")) != "":
			lines.append(report.kevin)
		for news in report.get("news", []):
			lines.append("Bourse : " + str(news))
		for order: Dictionary in report.get("expired", []):
			lines.append("Mamie n'a pas reçu %s. Elle note ton nom dans un carnet noir." % Data.CALLED.get(order.id, "sa commande"))
		var fresh: Dictionary = report.get("order", { })
		if not fresh.is_empty():
			lines.append("Nouvelle commande de Mamie : %d × %s." % [fresh.count, Data.GEODES[fresh.id].name])
		if lines.is_empty():
			lines.append("Rien. Pour une fois, personne n'a rien cassé.")
		var card := Ui.card(content, Color("231a30"), 12, 2)
		Ui.label(card, "Pendant que tu dormais", 15, Data.GOLD, true)
		Ui.wrap(card, "  ·  ".join(lines), 14, Data.SOFT)
	if s.boss_ready:
		var boss: Dictionary = Story.person(career.boss_id() if Story.PEOPLE.has(career.boss_id()) else { "mme_chiffre": "chiffre" }.get(career.boss_id(), "chef"))
		var card := Ui.card(content, Color("3a1f2a"), 16, 8)
		var line := Ui.stack(card, 16, true)
		var face := Ui.avatar(career.boss_id() if Story.PEOPLE.has(career.boss_id()) else "chiffre", 96)
		line.add_child(face)
		var words := Ui.stack(line, 4)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Ui.label(words, "Fin du chapitre : %s t'attend au fond." % boss.name, 22, Data.HOT, true)
		Ui.wrap(words, "Combat en 3D. Si tu gagnes : des tickets resto, puis départ en wagonnet pour le site suivant. Si tu perds : rien de grave, tu reviens mieux équipé.%s" % (" (Tentative n° %d : il fatigue.)" % (int(s.boss_tries) + 1) if int(s.boss_tries) > 0 else ""), 15, Data.SOFT)
		var go := Ui.button(line, "Affronter", func(): fight.emit(), true)
		go.custom_minimum_size = Vector2(170, 52)
		go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		go.grab_focus()
	var lines: Array = Story.CHEF.night
	var deep := Data.lift_depth(s.step)
	Data.enter(s.chapter)
	Ui.wrap(content, "L'ascenseur descend jusqu'à %d m, couche « %s ». %s" % [deep, Data.stratum(deep).name, "Ou refais une nuit ici pour t'équiper avant le boss." if s.boss_ready else ""], 16, Data.MINT)
	var row := Ui.stack(content, 14, true)
	for offer in career.offers():
		var card := Ui.card(row, Color("231a30"), 18, 8)
		card.get_parent().custom_minimum_size = Vector2(250, 262)
		card.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Ui.label(card, offer.name, 24, Data.INK, true)
		Ui.label(card, "%d minutes" % offer.minutes, 20, Data.GOLD)
		Ui.wrap(card, offer.text, 15, Data.SOFT)
		var spacer := Control.new()
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_child(spacer)
		var twist: Dictionary = Data.TWISTS[offer.twist]
		Ui.label(card, twist.name, 18, Data.MINT)
		Ui.wrap(card, twist.text + (" Géodes payées +%d %%." % roundi(twist.prime * 100) if twist.prime > 0.0 else ""), 15, Data.INK)
		Ui.label(card, "Quota %s G" % Data.money(offer.quota), 22, Data.HOT, true)
		var go := Ui.button(card, "Descendre", func(): descend.emit(offer), not s.boss_ready)
		if offer.id == "court" and not s.boss_ready:
			go.grab_focus()
	if not s.stones.is_empty():
		var gems := Ui.stack(content, 8, true)
		Ui.label(gems, "Ta pioche :", 15, Data.SOFT).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for id: String in s.stones:
			gems.add_child(Ui.Stone.new(id, 34))
	Ui.wrap(content, "« %s »" % lines[(int(s.night) + int(s.seed)) % lines.size()], 15, Color("8d7f94"))


# --- Magasin --------------------------------------------------------------------

func _fill_shop() -> void:
	var s: Dictionary = career.s
	_title("Équipement")
	for id: String in Data.GEAR:
		var item: Dictionary = Data.GEAR[id]
		var level := career.gear(id)
		var maxed: bool = level >= item.max
		var cost := Data.gear_cost(id, level)
		var detail: String = item.text
		if id == "pioche":
			detail = "Force ×%s%s" % [str(Data.pick_power(level)).replace(".", ","), "  →  ×%s" % str(Data.pick_power(level + 1)).replace(".", ",") if not maxed else ""]
		_row("%s   %s" % [item.name, _dots(level, item.max)], detail, "Au maximum" if maxed else "%s G" % Data.money(cost), func():
			if career.buy_gear(id):
				_did(), not maxed and s.gold >= cost)
	_title("Consommables")
	Ui.wrap(content, "À utiliser en mine avec les touches 1 à 4. Le canari et le PQ servent tout seuls, pour une nuit.", 14, Data.SOFT)
	for id: String in Data.ITEMS:
		var item: Dictionary = Data.ITEMS[id]
		var cost := Data.item_cost(id, s.chapter)
		var owned: int = s.items.get(id, 0)
		var full := owned >= career.item_limit()
		_row("%s   %d/%d%s" % [item.name, owned, career.item_limit(), "   [touche %s]" % Ui.key(item.key) if item.key != "" else ""], item.text, "Plein" if full else "%s G" % Data.money(cost), func():
			if career.buy_item(id):
				_did(), not full and s.gold >= cost)


# --- Bourse et coffre -----------------------------------------------------------

func _fill_market() -> void:
	var s: Dictionary = career.s
	if not s.news.is_empty():
		var card := Ui.card(content, Color("231a30"), 14, 4)
		Ui.label(card, "Dépêches du jour", 17, Data.GOLD, true)
		for news in s.news:
			Ui.wrap(card, "·  " + str(news), 15, Data.SOFT)
	_title("Cours des géodes")
	Ui.wrap(content, "Le prix de vente suit le cours. Chaque géode vendue fait baisser le sien de 6 % : ne brade pas tout d'un coup.", 14, Data.SOFT)
	var listed: Array = ["ordinaire"]
	for id: String in career.site().geodes:
		listed.append(id)
	for geode: Dictionary in s.vault:
		if not listed.has(geode.id):
			listed.append(geode.id)
	for id: String in listed:
		var line := Ui.stack(content, 12, true)
		var value := career.market(id)
		var name_label := Ui.label(line, Data.GEODES[id].name, 17, Data.GEODES[id].light)
		name_label.custom_minimum_size.x = 210
		var rate := Ui.label(line, "×%s" % ("%.2f" % value).replace(".", ","), 19, Data.MINT if value >= 1.05 else (Data.HOT if value <= 0.95 else Data.INK), true)
		rate.custom_minimum_size.x = 78
		line.add_child(Spark.new(s.history.get(id, []), Data.GEODES[id].light))
		var advice := "au plus haut, vends" if value >= 1.5 else ("ça grimpe" if value >= 1.15 else ("bradé, garde" if value <= 0.7 else ("ça baisse" if value <= 0.9 else "calme")))
		Ui.label(line, advice, 14, Data.SOFT).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Ui.label(line, "≈ %s G" % Data.money(Data.GEODES[id].value * career.scale() * value * career.sale_bonus()), 15, Data.GOLD)
	_title("Ton coffre   %d/%d" % [s.vault.size(), career.vault_size()])
	if s.vault.is_empty():
		Ui.wrap(content, "Vide. À l'atelier, après un poste, tu peux mettre une géode au coffre au lieu de la vendre, et attendre que son cours monte.", 15, Data.SOFT)
	for i in range(s.vault.size()):
		var geode: Dictionary = s.vault[i]
		var worth := career.price(geode, Career.VAULT_PRICE)
		var line := Ui.stack(content, 12, true)
		var portrait := Ui.Portrait.new(geode.id, 40)
		line.add_child(portrait)
		var label := Ui.label(line, "%s%s" % [Data.GEODES[geode.id].name, "" if geode.health > 0.99 else "  (abîmée)"], 17, Data.GEODES[geode.id].light)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if career.wants(geode.id):
			Ui.button(line, "Livrer à Mamie", _deliver_from_vault.bind(i)).custom_minimum_size = Vector2(160, 40)
		Ui.button(line, "Vendre %s G" % Data.money(worth), func():
			career.sell_from_vault(i)
			_did("coin")).custom_minimum_size = Vector2(170, 40)


func _deliver_from_vault(index: int) -> void:
	var geode: Dictionary = career.s.vault[index]
	var order := career.deliver(geode)
	if order.is_empty():
		return
	career.s.vault.remove_at(index)
	if not order.has("partial"):
		_say("mamie", "Commande complète. Voilà %s G. T'es moins con que t'en as l'air." % Data.money(order.pay))
		sfx.play("jackpot", 0.6)
	_did("coin")


class Spark extends Control:
	var values: Array = []
	var color := Color.WHITE

	func _init(history: Array, tint: Color) -> void:
		values = history
		color = tint
		custom_minimum_size = Vector2(120, 30)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_line(Vector2(0, size.y * 0.5), Vector2(size.x, size.y * 0.5), Color(1, 1, 1, 0.12), 1.0)
		if values.size() < 2:
			return
		var points := PackedVector2Array()
		for i in range(values.size()):
			points.append(Vector2(i * size.x / (values.size() - 1), size.y * clampf(1.0 - (float(values[i]) - 0.35) / 2.0, 0.05, 0.95)))
		draw_polyline(points, color, 2.0, true)
		draw_circle(points[-1], 3.5, color)


# --- Installations --------------------------------------------------------------

func _fill_sites() -> void:
	var s: Dictionary = career.s
	_title("Installations   +%s G par nuit" % Data.money(career.income()))
	Ui.wrap(content, "Elles rapportent à la fin de chaque nuit, et un peu quand le jeu est fermé (jusqu'à huit heures d'absence).", 14, Data.SOFT)
	var teased := false
	for id: String in Data.SITES:
		var site: Dictionary = Data.SITES[id]
		if not career.site_open(id):
			if not teased:
				_row("???", "Une nouvelle combine arrivera plus tard dans l'histoire.", "", Callable(), false, Color("8d7f94"))
				teased = true
			continue
		var level: int = s.sites.get(id, 0)
		var cost := Data.site_cost(id, level)
		var now := Data.money(career.site_income(id))
		var detail: String = site.text + ("\nRapporte %s G par nuit." % now if level > 0 else "")
		_row("%s   %s" % [site.name, "niveau %d" % level if level > 0 else "à ouvrir"], detail, "Au maximum" if level >= Data.SITE_MAX else "%s G" % Data.money(cost), func():
			if career.buy_site(id):
				_did(), level < Data.SITE_MAX and s.gold >= cost)


# --- Banque ---------------------------------------------------------------------

func _fill_bank() -> void:
	var s: Dictionary = career.s
	_title("Ta dette : %s G" % Data.money(s.debt), Data.HOT if s.debt > 0 else Data.MINT)
	Ui.wrap(content, "Intérêts : %s %% par nuit. Un quota raté part sur l'ardoise avec 25 %% de majoration. Au-delà de %s G de dette, plus de crédit, et un huissier te suit dans la mine." % [("%.1f" % (career.interest_rate() * 100.0)).replace(".", ","), Data.money(career.debt_limit())], 15, Data.SOFT)
	var step := career.loan_step()
	_row("Rembourser", "Chaque G rendu, c'est un G qui ne fait plus de petits.", "Rendre %s G" % Data.money(mini(step, mini(int(s.gold), int(s.debt)))), func():
		if career.repay(step) > 0:
			_did("coin"), s.debt > 0 and s.gold > 0)
	_row("Tout rembourser", "Le rêve de M. Agios est que tu ne le fasses jamais.", "Rendre %s G" % Data.money(mini(int(s.gold), int(s.debt))), func():
		if career.repay(int(s.debt)) > 0:
			_did("coin"), s.debt > 0 and s.gold > 0)
	_row("Emprunter", "Crédit encore disponible : %s G." % Data.money(career.credit()), "Prendre %s G" % Data.money(mini(step, career.credit())), func():
		if career.borrow(step) > 0:
			_did("coin"), career.credit() > 0)
	if career.can_bankrupt():
		_row("Déclarer faillite", "Ta dette retombe à %s G. En échange : tout ton or, ton coffre et tes parts sont saisis, et la moitié de tes installations ferme." % Data.money(roundi(Data.START_DEBT * career.scale() / 5.0) * 5), "Tout plaquer", func():
			if career.bankrupt():
				_say("agios", "Faillite enregistrée. Vous repartez de zéro. Enfin, de moins quelque chose. À très vite.")
				_did("stamp"), true, Data.HOT)
	if not career.unlocked("parts"):
		return
	_title("Parts de Gravats & Fils   %d/%d" % [s.shares, Data.SHARES], Data.GOLD)
	Ui.wrap(content, "Chaque part ajoute 1 % à toutes tes ventes. À 51 parts, la boîte est à toi. Il faut n'avoir aucune dette pour acheter.", 15, Data.SOFT)
	var cost := career.share_cost()
	_row("Acheter une part", "Tes ventes : +%d %% pour l'instant." % int(s.shares), "Complet" if s.shares >= Data.SHARES else "%s G" % Data.money(cost), func():
		if career.buy_share():
			_did("jackpot" if career.s.shares in [51, Data.SHARES] else "buy"), s.shares < Data.SHARES and s.debt <= 0 and s.gold >= cost)
	if s.debt > 0:
		Ui.wrap(content, "M. Agios : « Remboursez d'abord. Ensuite seulement, nous parlerons de capitalisme. »", 14, Data.HOT)


# --- Commandes ------------------------------------------------------------------

func _fill_orders() -> void:
	var s: Dictionary = career.s
	_title("Les commandes de Mamie")
	Ui.wrap(content, "Livre la bonne géode depuis l'atelier, après un poste, ou depuis ton coffre. La prime tombe quand la commande est complète.", 14, Data.SOFT)
	if s.orders.is_empty():
		Ui.wrap(content, "Pas de commande en cours. Mamie fait sa sieste. Ne la réveille pas.", 17, Data.INK)
	for order: Dictionary in s.orders:
		var stock := 0
		for geode: Dictionary in s.vault:
			if geode.id == order.id:
				stock += 1
		_row("%d × %s   (%d livrée%s)" % [order.count, Data.GEODES[order.id].name, order.got, "s" if order.got > 1 else ""], "« C'est %s. » Paie %s G%s. Encore %d nuit%s.%s" % [
			Story.ORDER_WHY.get(order.id, "pour moi"), Data.money(order.pay), " et un ticket resto" if order.tr > 0 else "", order.left, "s" if order.left > 1 else "",
			"  Tu en as %d au coffre." % stock if stock > 0 else "",
		], "Livrer du coffre" if stock > 0 else "", func():
			for i in range(s.vault.size()):
				if s.vault[i].id == order.id:
					_deliver_from_vault(i)
					return, stock > 0, Data.GEODES[order.id].light)


# --- Marché noir ----------------------------------------------------------------

func _fill_black() -> void:
	var s: Dictionary = career.s
	_title("Sous le manteau")
	Ui.wrap(content, "L'arrivage change chaque nuit. Pas de facture, pas de questions.", 14, Data.SOFT)
	for deal: Dictionary in career.deals():
		var sold: bool = s.bought.has(deal.key)
		var title := ""
		var detail := ""
		match deal.kind:
			"stone":
				title = "Pierre : %s" % Data.STONES[deal.id].name
				detail = Data.STONES[deal.id].text
			"item":
				title = "%s, à moitié prix ou presque" % Data.ITEMS[deal.id].name
				detail = Data.ITEMS[deal.id].text
			"geode":
				title = "%s, « trouvée »" % Data.GEODES[deal.id].name
				detail = "Va droit dans ton coffre. Revends-la quand son cours monte, ou livre-la à Mamie."
		_row(title, detail, "Vendu" if sold else "%s G" % Data.money(deal.cost), _buy_deal.bind(deal), not sold and s.gold >= deal.cost, Data.STONES[deal.id].color if deal.kind == "stone" else Data.INK)
	if not picking.is_empty():
		Ui.label(content, "Ta pioche est pleine : quelle pierre remplacer ?", 17, Data.HOT)
		var line := Ui.stack(content, 8, true)
		for i in range(s.stones.size()):
			var button := Ui.button(line, Data.STONES[s.stones[i]].name, func():
				if career.buy_deal(picking, i):
					picking = { }
					_did())
			button.add_theme_font_size_override("font_size", 14)
	_title("Dédé rachète tes pierres : %s G pièce" % Data.money(career.stone_resale()))
	if s.stones.is_empty():
		Ui.wrap(content, "Tu n'as aucune pierre sertie. Ouvre des géodes à l'atelier.", 15, Data.SOFT)
	for i in range(s.stones.size()):
		var id: String = s.stones[i]
		_row(Data.STONES[id].name, Data.STONES[id].text, "Vendre", func():
			career.sell_stone(i)
			_did("coin"), true, Data.STONES[id].color)


func _buy_deal(deal: Dictionary) -> void:
	if deal.kind == "stone" and career.s.stones.size() >= career.slots():
		picking = deal
		refresh()
		return
	if career.buy_deal(deal):
		_did()
	else:
		_say("dede", "Ça rentre pas. T'as plus de place pour ça, chef.")


# --- Comité d'entreprise --------------------------------------------------------

func _fill_committee() -> void:
	var s: Dictionary = career.s
	_title("Avantages acquis   (%d tickets resto)" % s.tr)
	Ui.wrap(content, "Les tickets resto se gagnent en battant les boss, en décrochant des médailles et en livrant Mamie. Un avantage acheté est acquis pour toujours.", 14, Data.SOFT)
	for id: String in Data.PERKS:
		var perk: Dictionary = Data.PERKS[id]
		var level := career.perk(id)
		var maxed: bool = level >= perk.costs.size()
		_row("%s   %s" % [perk.name, _dots(level, perk.costs.size())], perk.text, "Acquis" if maxed else "%d tickets" % perk.costs[level], func():
			if career.buy_perk(id):
				_did(), not maxed and s.tr >= perk.costs[level])


# --- Dossier --------------------------------------------------------------------

func _fill_file() -> void:
	var s: Dictionary = career.s
	var stats: Dictionary = s.stats
	_title("Ton dossier du personnel")
	var minutes := int(stats.seconds) / 60
	var facts := [
		["Nuits travaillées", str(stats.nights)], ["Temps passé au fond", "%d h %02d" % [minutes / 60, minutes % 60]], ["Blocs cassés", Data.money(stats.blocks)],
		["Géodes vendues", str(stats.sold)], ["Or gagné en tout", "%s G" % Data.money(stats.earned)], ["Plus longue réaction en chaîne", str(stats.best_chain)],
		["Bestioles écrasées", str(stats.critters)], ["Boss battus", str(stats.bosses)], ["Brancards", str(stats.kos)], ["Quotas ratés", str(stats.missed)],
		["Commandes livrées", str(stats.delivered)], ["Décollages au pet", str(stats.farts)],
	]
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 18)
	content.add_child(grid)
	for fact: Array in facts:
		Ui.label(grid, fact[0], 15, Data.SOFT)
		Ui.label(grid, fact[1], 17, Data.INK, true).custom_minimum_size.x = 110
	var total := 28
	if ResourceLoader.exists("res://vitrine.gd"):
		total = load("res://vitrine.gd").LIST.size()
	_title("Vitrines secrètes   %d/%d" % [s.finds.size(), total], Data.GOLD)
	Ui.wrap(content, "Derrière certains murs de terre bien carrés, il y a des choses. " + ("Tu n'en as encore trouvé aucune." if s.finds.is_empty() else "Tu as vu : " + ", ".join(_vitrine_names()) + "."), 15, Data.SOFT)
	_title("Médailles du travail   %d/%d" % [s.medals.size(), Data.MEDALS.size()], Data.GOLD)
	for medal: Dictionary in Data.MEDALS:
		var won: bool = s.medals.has(medal.id)
		var progress := ""
		if not won and medal.stat != "":
			progress = "   (%s / %s)" % [Data.money(stats.get(medal.stat, 0)), Data.money(medal.at)]
		_row(("★ " if won else "☆ ") + (medal.name if won or medal.stat != "" else "???"), medal.text + progress, "", Callable(), false, Data.GOLD if won else Color("8d7f94"))


func _vitrine_names() -> Array:
	var names: Array = []
	var list: Dictionary = load("res://vitrine.gd").LIST if ResourceLoader.exists("res://vitrine.gd") else { }
	for id in career.s.finds:
		names.append(str(list.get(id, { }).get("name", id)))
	return names


# --- Événements -----------------------------------------------------------------

func _show_event(index: int) -> void:
	var event: Dictionary = Story.EVENTS[index]
	var person: Dictionary = Story.person(event.who)
	modal = Control.new()
	add_child(modal)
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var veil := ColorRect.new()
	veil.color = Color(Data.DEEP, 0.86)
	modal.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	modal.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := Ui.card(center, Data.CARD, 26, 14)
	card.custom_minimum_size.x = 720
	var top := Ui.stack(card, 20, true)
	var face := Ui.avatar(event.who, 150)
	top.add_child(face)
	var words := Ui.stack(top, 6)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Ui.label(words, "Pendant ce temps, à la base", 15, Data.SOFT)
	Ui.label(words, person.name, 22, person.color, true)
	var text := Ui.wrap(words, fill(event.text), 20, Data.INK)
	text.custom_minimum_size.x = 500
	face.talk = 2.5
	sfx.play("phone" if event.who == "mamie" else "ui", 0.4)
	var buttons := Ui.stack(card, 10)
	for i in range(event.choices.size()):
		var choice: Dictionary = event.choices[i]
		var cost := ""
		if choice.has("gold") and int(choice.gold) < 0:
			cost = "   (%s G)" % Data.money(float(choice.gold) * career.scale())
		elif choice.has("gamble"):
			cost = "   (mise : %s G)" % Data.money(minf(career.s.gold, float(choice.gamble) * career.scale()))
		var button := Ui.button(buttons, choice.label + cost, func():
			var result := career.choose(index, i)
			Ui.clear(buttons)
			text.text = fill(result)
			face.talk = 2.0
			sfx.play("coin" if choice.has("gold") and int(choice.gold) > 0 or choice.has("tr") else "ui", 0.5)
			changed.emit()
			Ui.button(buttons, "Bon.", func():
				modal.queue_free()
				modal = null
				refresh(), true).grab_focus(), i == 0)
		if i == 0:
			button.grab_focus()
