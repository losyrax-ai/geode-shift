extends Node
## Enchaîne les écrans : titre, base, poste, atelier, boss, wagonnet. Garde et sauvegarde la carrière.

const Data = preload("res://data.gd")
const Story = preload("res://story.gd")
const Ui = preload("res://ui.gd")
const Career = preload("res://career.gd")
const Shift = preload("res://shift.gd")
const Workshop = preload("res://workshop.gd")
const Hub = preload("res://hub.gd")
const ScenePlayer = preload("res://scene_player.gd")
const Sfx = preload("res://sfx.gd")
const SaveStore = preload("res://save_store.gd")

const SAVE_PATH := "user://carriere.save"
const OLD_SAVE := "user://semaine.save"
const KEYS := {
	"gauche": [KEY_A, KEY_LEFT], "droite": [KEY_D, KEY_RIGHT], "haut": [KEY_W, KEY_UP], "bas": [KEY_S, KEY_DOWN],
	"sauter": [KEY_SPACE], "prendre": [KEY_E], "tapoter": [KEY_F], "siffler": [KEY_R], "creuser": [KEY_CTRL], "pause": [KEY_ESCAPE],
	"objet1": [KEY_1], "objet2": [KEY_2], "objet3": [KEY_3], "objet4": [KEY_4],
}
const PADS := {
	"sauter": JOY_BUTTON_A, "prendre": JOY_BUTTON_B, "tapoter": JOY_BUTTON_Y, "siffler": JOY_BUTTON_LEFT_SHOULDER,
	"creuser": JOY_BUTTON_X, "pause": JOY_BUTTON_START, "gauche": JOY_BUTTON_DPAD_LEFT, "droite": JOY_BUTTON_DPAD_RIGHT, "haut": JOY_BUTTON_DPAD_UP, "bas": JOY_BUTTON_DPAD_DOWN,
	"objet1": JOY_BUTTON_RIGHT_SHOULDER, "objet2": JOY_BUTTON_BACK, "objet3": JOY_BUTTON_LEFT_STICK, "objet4": JOY_BUTTON_RIGHT_STICK,
}
const STICK := { "gauche": [JOY_AXIS_LEFT_X, -1.0], "droite": [JOY_AXIS_LEFT_X, 1.0], "haut": [JOY_AXIS_LEFT_Y, -1.0], "bas": [JOY_AXIS_LEFT_Y, 1.0], "creuser": [JOY_AXIS_TRIGGER_RIGHT, 1.0] }
const MONTHS := ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre", "novembre", "décembre"]
const LEVEL_NAMES := [["general", "Volume"], ["musique", "Musique"], ["effets", "Bruitages"], ["voix", "Voix"]]
## Le jeu change le titre de sa fenêtre quand il s'ennuie.
const WINDOW_TITLES := [
	"Geode Shift", "Geode Shift (ne ferme pas, je m'attache)", "Geode Shift : {blocs} blocs cassés, et pour quoi ?", "Geode Shift, {joueur} est encore là",
	"Geode Shift (il est {heure}, au fait)", "Pas un virus.exe", "Geode Shift : dette actuelle {dette} G", "Geode Shift (la fenêtre d'à côté est moins bien)",
]
const SUBTITLES := [
	"Un jeu de cailloux qui parlent. Trop.", "Creuse. Rembourse. Recommence.", "Tu ne seras jamais viré. Seulement endetté.",
	"Les sons ont été refaits. On n'en parle plus.", "Huit sites, huit patrons à cogner, zéro convention collective.",
]

var sfx: Sfx
var layer: CanvasLayer
var screen: Node
var pause_menu: Control
var career: Career
var has_save := false
var levels := { "general": 0.8, "musique": 0.6, "effets": 0.8, "voix": 0.7 }
var save_path := SAVE_PATH
var quick := false # pour les tests : les scènes et les cartons passent sans attendre
var greeted := false # le retour d'absence et les gags de calendrier ne passent qu'une fois par lancement
var away := { "hours": 0.0, "gain": 0 }

var _title_clock := 0.0
var _title_index := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	setup_inputs()
	sfx = Sfx.new()
	add_child(sfx)
	layer = CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	career = Career.new()
	_load()
	for kind: String in levels:
		sfx.set_level(kind, levels[kind])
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


func _process(delta: float) -> void:
	_title_clock += delta
	if _title_clock > 150.0 and DisplayServer.get_name() != "headless":
		_title_clock = 0.0
		_title_index = (_title_index + 1 + randi_range(0, WINDOW_TITLES.size() - 2)) % WINDOW_TITLES.size()
		DisplayServer.window_set_title(fill(WINDOW_TITLES[_title_index]))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and career != null and has_save:
		_save()


func _show(node: Node) -> void:
	get_tree().paused = false
	if pause_menu:
		pause_menu.queue_free()
		pause_menu = null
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


# --- Ce que le jeu sait de toi ------------------------------------------------------

static func player_name() -> String:
	var found := OS.get_environment("USERNAME")
	if found == "":
		found = OS.get_environment("USER")
	found = found.strip_edges()
	return found.capitalize() if found != "" else "l'inconnu"


## Les mots à glisser dans les répliques : le jeu connaît l'heure, ton nom de session et ton dossier.
func vars() -> Dictionary:
	var s: Dictionary = career.s
	var now := Time.get_datetime_dict_from_system()
	var minutes := int(s.stats.seconds) / 60
	var hours: float = away.hours
	var absence := "%d jours" % roundi(hours / 24.0) if hours >= 48.0 else ("%d heures" % roundi(hours) if hours >= 2.0 else "%d minutes" % maxi(1, roundi(hours * 60.0)))
	return {
		"joueur": player_name(), "heure": "%d h %02d" % [now.hour, now.minute], "temps": "%d h %02d" % [minutes / 60, minutes % 60] if minutes >= 60 else "%d minutes" % minutes,
		"blocs": Data.money(s.stats.blocks), "ko": str(s.stats.kos), "dette": Data.money(s.debt), "or": Data.money(s.gold),
		"dossier": OS.get_executable_path().get_base_dir().get_file(), "date": "%d %s" % [now.day, MONTHS[now.month - 1]],
		"tour": str(maxi(1, int(s.chapter) - Data.BIOMES.size() + 1)), "absence": absence, "gain": Data.money(away.gain),
	}


func fill(text: String) -> String:
	var values := vars()
	for key: String in values:
		text = text.replace("{%s}" % key, str(values[key]))
	return text


# --- Titre --------------------------------------------------------------------------

func show_title() -> void:
	sfx.stop_loops()
	sfx.music("titre", 0.5)
	var column := _page()
	var family := Ui.stack(column, 6, true)
	family.alignment = BoxContainer.ALIGNMENT_CENTER
	for id: String in ["pleureuse", "chef", "couple", "jarder", "petomane", "mamie", "oeuf"]:
		var guest: Control = Ui.avatar(id, 178 if id == "jarder" else 112)
		guest.size_flags_vertical = Control.SIZE_SHRINK_END
		family.add_child(guest)
	_line(column, "GEODE SHIFT", 68, Data.INK, true)
	_line(column, SUBTITLES[randi_range(0, SUBTITLES.size() - 1)], 22, Data.SOFT)
	var buttons := Ui.stack(column, 10)
	buttons.custom_minimum_size.x = 420
	buttons.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if has_save:
		var s: Dictionary = career.s
		var where := "chapitre %d" % (int(s.chapter) + 1) if not career.endless() else "heures sup"
		Ui.button(buttons, "Reprendre : %s, %de nuit" % [where, s.night], enter_hub, true).grab_focus()
	var fresh := Ui.button(buttons, "Nouvelle carrière", _ask_new_career if has_save else new_career, not has_save)
	if not has_save:
		fresh.grab_focus()
	_add_volumes(buttons)
	Ui.button(buttons, "Quitter", _ask_quit)
	if has_save:
		_line(column, "%s nuits travaillées, %d médailles, %d vitrines secrètes trouvées" % [career.s.stats.nights, career.s.medals.size(), career.s.finds.size()], 16, Data.GOLD)


func _add_volumes(parent: Node) -> void:
	for pair: Array in LEVEL_NAMES:
		var line := Ui.stack(parent, 14, true)
		var label := Ui.label(line, pair[1], 16, Data.SOFT)
		label.custom_minimum_size.x = 96
		var slider := HSlider.new()
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = levels[pair[0]]
		slider.custom_minimum_size = Vector2(200, 30)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.value_changed.connect(func(value: float):
			levels[pair[0]] = value
			sfx.set_level(pair[0], value)
			sfx.play("vox_a" if pair[0] == "voix" else "ui", 0.5))
		slider.drag_ended.connect(func(_changed: bool): _save())
		line.add_child(slider)


func _ask_new_career() -> void:
	_card("jeu", "Tout recommencer ?", [
		"Tu as %s nuits de carrière, %s G et une dette de %s G." % [career.s.stats.nights, Data.money(career.s.gold), Data.money(career.s.debt)],
		"Si tu recommences, j'efface tout. Les géodes ne se souviendront de rien. Moi si.",
	], "Tout effacer", new_career, "Non, je garde", show_title)


func _ask_quit() -> void:
	var lines := ["Tu pars ? Déjà ? Bon.", "Je reste là, dans le noir, avec les cailloux. T'inquiète."]
	if has_save and career.income() > 0:
		lines[1] = "Tes installations bossent pendant ton absence, jusqu'à huit heures. Moi je reste dans le noir."
	_card("jeu", "Fermer le jeu", lines, "Quitter", func():
		_save()
		get_tree().quit(), "Rester", show_title)


func new_career() -> void:
	career = Career.new()
	has_save = true
	greeted = true
	career.s.last_seen = int(Time.get_unix_time_from_system())
	_save()
	enter_hub()


## Un carton entre deux moments : un personnage, un titre, quelques lignes, un ou deux boutons.
func _card(who: String, title: String, lines: Array, button: String, then: Callable, other: String = "", otherwise: Callable = Callable()) -> void:
	if quick:
		then.call()
		return
	var column := _page()
	var face: Control = Ui.avatar(who, 190)
	face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(face)
	face.set("talk", 2.0)
	_line(column, title, 40, Story.person(who).color, true)
	for text in lines:
		var label := Ui.wrap(column, fill(str(text)), 20, Data.INK)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.custom_minimum_size.x = 760
	var row := Ui.stack(column, 14, true)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	Ui.button(row, button, then, true).grab_focus()
	if other != "":
		Ui.button(row, other, otherwise)


# --- Histoire -----------------------------------------------------------------------

## Joue des scènes à la suite, puis appelle "then". Une scène inconnue est sautée.
func play_scenes(ids: Array, then: Callable, extra: Dictionary = { }) -> void:
	var queue := ids.duplicate()
	while not queue.is_empty() and not Story.SCENES.has(queue[0]):
		queue.pop_front()
	if queue.is_empty():
		then.call()
		return
	var id: String = queue.pop_front()
	career.mark_seen(id)
	_save()
	var player := ScenePlayer.new()
	_show(player)
	var values := vars()
	values.merge(extra, true)
	player.instant = quick
	player.done.connect(func(): play_scenes(queue, then, extra), CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	player.play(Story.SCENES[id], values, sfx)


## Les scènes qui ne passent qu'une fois dans une carrière.
func _once(ids: Array) -> Array:
	var result: Array = []
	for id in ids:
		if not career.s.seen.has(id):
			result.append(id)
	return result


## Le jeu regarde l'horloge et le calendrier de l'ordinateur : absence, Noël, nuit blanche.
func _greetings() -> Dictionary:
	var scenes: Array = []
	var extra: Array = []
	var s: Dictionary = career.s
	var now := Time.get_datetime_dict_from_system()
	away = career.welcome_back(int(Time.get_unix_time_from_system()))
	if away.hours >= 1.0 and s.night > 1:
		scenes.append("retour")
	if now.month == 12 and now.day in [24, 25]:
		extra.append("noel")
		var flag := "noel_%d" % now.year
		if not s.flags.get(flag, false):
			s.flags[flag] = true
			var gift := maxi(50, roundi(career.base_quota() * 0.5 / 5.0) * 5)
			career.earn(gift)
			away.gain = gift if not scenes.has("retour") else away.gain
			scenes.append("noel")
	if now.hour >= 2 and now.hour < 5:
		extra.append("nuit")
		var flag := "nuit_%d_%d_%d" % [now.year, now.month, now.day]
		if not s.flags.get(flag, false):
			s.flags[flag] = true
			scenes.append("nuit_blanche")
	return { "scenes": scenes, "medals": extra }


# --- La base ------------------------------------------------------------------------

func enter_hub() -> void:
	sfx.stop_loops()
	sfx.music("hub", 0.45)
	has_save = true
	var scenes: Array = []
	var extra: Array = []
	if not greeted:
		greeted = true
		var hello := _greetings()
		scenes.append_array(hello.scenes)
		extra = hello.medals
	scenes.append_array(career.pending_scenes())
	var medals := career.check_medals(extra)
	_save()
	play_scenes(scenes, func():
		if career.s.flags.get("wagon", false):
			start_wagon()
		elif medals.is_empty():
			show_hub()
		else:
			_show_medals(medals, show_hub))


func _show_medals(medals: Array, then: Callable) -> void:
	var lines: Array = []
	for medal: Dictionary in medals:
		lines.append("★ %s : %s" % [medal.name, medal.text])
	lines.append("Un ticket resto par médaille. À dépenser au comité d'entreprise.")
	sfx.play("jackpot", 0.5)
	_card("josiane", "Médaille du travail" if medals.size() == 1 else "%d médailles du travail" % medals.size(), lines, "Merci Josiane", then)


func show_hub() -> void:
	var hub := Hub.new()
	_show(hub)
	hub.setup(career, sfx, vars())
	hub.changed.connect(_save)
	hub.leave.connect(show_title)
	hub.descend.connect(start_shift)
	hub.fight.connect(start_boss)


# --- La mine ------------------------------------------------------------------------

func start_shift(offer: Dictionary) -> void:
	sfx.stop_loops()
	sfx.play("ding", 0.6)
	var shift := Shift.new()
	_show(shift)
	shift.begin(career.shift_setup(offer), sfx)
	shift.hud.known.assign(career.s.known)
	shift.finished.connect(func(result: Dictionary):
		career.s.known.assign(shift.hud.known)
		sfx.play("ding" if result.reason == "remonte" else "fail", 0.7)
		if not quick:
			await get_tree().create_timer(1.3).timeout
		if screen == shift:
			show_workshop(result, offer))


func show_workshop(result: Dictionary, offer: Dictionary) -> void:
	sfx.stop_loops()
	var workshop := Workshop.new()
	_show(workshop)
	workshop.setup(career, result, offer, sfx)
	_save()
	workshop.closed.connect(func(paid: bool):
		career.end_night()
		_save()
		play_scenes([] if paid else _once(["ardoise"]), enter_hub))


# --- Les boss -----------------------------------------------------------------------

static func _script(path: String) -> GDScript:
	if not ResourceLoader.exists(path):
		return null
	var script: GDScript = load(path)
	return script if script != null and script.can_instantiate() else null


func start_boss() -> void:
	play_scenes(_once(["boss_%s_avant" % career.boss_id()]), _fight)


func _fight() -> void:
	var script := _script("res://boss.gd")
	if script == null:
		push_warning("boss.gd manque : le boss déclare forfait.")
		_boss_over({ "won": true, "used": { } })
		return
	sfx.stop_loops()
	var boss: Node = script.new()
	_show(boss)
	boss.call("begin", career.boss_setup(), sfx)
	boss.connect("finished", _boss_over, CONNECT_ONE_SHOT | CONNECT_DEFERRED)


func _boss_over(result: Dictionary) -> void:
	var id := career.boss_id()
	var won: bool = result.get("won", false)
	var reward := career.boss_done(won, result.get("used", { }))
	_save()
	if not won:
		play_scenes(_once(["boss_perdu"]), func():
			_card("jeu", "Raté", [
				"Le boss t'a aplati. Ça ne coûte rien : pas de frais, pas de dette, juste ta fierté.",
				"Reviens mieux équipé. À la troisième tentative, il fatigue, et moi aussi.",
			], "Retour à la base", enter_hub))
		return
	var medals := career.check_medals()
	_save()
	sfx.music("hub", 0.6)
	play_scenes(_once(["boss_%s_apres" % id]), func():
		var lines := ["Tu gagnes %d tickets resto." % reward]
		for medal: Dictionary in medals:
			lines.append("★ Médaille : %s (+1 ticket)" % medal.name)
		lines.append("Le wagonnet t'attend pour le site suivant : %s." % Data.biome(int(career.s.chapter) + 1).name)
		sfx.play("jackpot", 0.6)
		_card("josiane", "Boss battu", lines, "Monter dans le wagonnet", start_wagon))


# --- Le wagonnet --------------------------------------------------------------------

func start_wagon() -> void:
	play_scenes(_once(["wagon"]), _ride)


func _ride() -> void:
	var script := _script("res://wagon.gd")
	if script == null:
		push_warning("wagon.gd manque : on fait le trajet à pied.")
		_ride_over({ })
		return
	sfx.stop_loops()
	var s: Dictionary = career.s
	var next: Dictionary = Data.biome(int(s.chapter) + 1)
	var setup := career.ride_setup()
	setup.signs = ["Prochain arrêt : %s" % next.name, "%s, tu conduis comme une enclume" % player_name(), "Dette à bord : %s G" % Data.money(s.debt)]
	var wagon: Node = script.new()
	_show(wagon)
	wagon.call("begin", setup, sfx)
	wagon.connect("finished", _ride_over, CONNECT_ONE_SHOT | CONNECT_DEFERRED)


func _ride_over(result: Dictionary) -> void:
	career.next_chapter(result)
	var medals := career.check_medals()
	_save()
	var lines: Array = []
	if result.has("gold"):
		lines.append("Pépites ramassées en route : %s G." % Data.money(result.get("gold", 0)))
		var hits := int(result.get("hits", 0))
		lines.append("Aucun choc. Le wagonnet est presque neuf. Presque." if hits == 0 else "%d choc%s. Le wagonnet ressemble à ta carrière." % [hits, "s" if hits > 1 else ""])
	for medal: Dictionary in medals:
		lines.append("★ Médaille : %s (+1 ticket)" % medal.name)
	lines.append("Les prix, les quotas et les cailloux sont plus gros ici. Toi, non.")
	_card("chef", "Terminus : %s" % career.site().name, lines, "Descendre du wagonnet", enter_hub)


# --- Pause et sauvegarde ------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and screen is Node3D and not screen.get("over"):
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
	var card := Ui.card(center, Color("2a1f38"), 28, 10)
	Ui.label(card, Story.PAUSES[randi_range(0, Story.PAUSES.size() - 1)], 32, Data.INK, true)
	Ui.button(card, "Reprendre", toggle_pause, true).grab_focus()
	_add_volumes(card)
	if screen is Shift:
		Ui.wrap(card, "Déplacement : %s %s %s %s ou les flèches\nCreuser : clic gauche ou Ctrl     Sauter : %s\nPrendre, poser : %s     Consoler une géode : %s\nSiffler l'ascenseur : %s     Objets : 1, 2, 3, 4" % [
			Ui.key("haut"), Ui.key("gauche"), Ui.key("bas"), Ui.key("droite"), Ui.key("sauter"), Ui.key("prendre"), Ui.key("tapoter"), Ui.key("siffler"),
		], 16, Data.SOFT).custom_minimum_size.x = 440
		Ui.button(card, "Abandonner : Kévin te remonte en brouette", func():
			var shift: Node = screen
			toggle_pause()
			shift.call("_finish", "oublie"))
	else:
		Ui.wrap(card, "Déplacement : %s %s %s %s ou les flèches\nFrapper : clic gauche ou Ctrl     Esquiver, sauter : %s\nObjets : 1, 2, 3" % [
			Ui.key("haut"), Ui.key("gauche"), Ui.key("bas"), Ui.key("droite"), Ui.key("sauter"),
		], 16, Data.SOFT).custom_minimum_size.x = 440


func _save() -> void:
	if save_path == "" or not has_save:
		return
	career.s.last_seen = int(Time.get_unix_time_from_system())
	var error := SaveStore.write(save_path, { "career": career.s, "levels": levels })
	if error != OK:
		push_warning("Sauvegarde impossible : %s" % error_string(error))


func _load() -> void:
	if save_path == "":
		return
	for data in SaveStore.read_candidates(save_path):
		_read_levels(data.get("levels", { }))
		if data.get("career", { }) is Dictionary and data.career.has("night"):
			career = Career.new(data.career)
			has_save = true
		return
	# Une sauvegarde de l'ancienne version : on ne garde que le réglage du son.
	for data in SaveStore.read_candidates(OLD_SAVE):
		levels.general = clampf(float(data.get("volume", 0.8)), 0.0, 1.0)
		return


func _read_levels(data: Variant) -> void:
	if data is Dictionary:
		for kind: String in levels:
			levels[kind] = clampf(float(data.get(kind, levels[kind])), 0.0, 1.0)
