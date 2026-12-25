extends Control
## Ouvrir une géode : chacune a sa méthode. Renvoie un facteur de prix de 0,6 à 1,4.

const Data = preload("res://data.gd")
const Ui = preload("res://ui.gd")

signal done(factor: float, word: String)
signal bumped(amount: float)

const HINTS := {
	"jauge": "Frappe quand la pointe passe dans la zone.",
	"rythme": "Frappe en rythme quand le cercle se ferme. Quatre fois.",
	"doux": "Maintiens pour appuyer, relâche dans la zone. Doucement.",
	"croise": "Frappe quand les deux se retrouvent.",
	"negocie": "La force ne sert à rien. Trouve les mots.",
}
## Chaque géode qui s'ouvre « à la parole » a ses propres questions. Une seule bonne réponse : celle qu'elle veut entendre.
const TALKS := {
	"jarder": [
		{ "ask": "Pourquoi m'ouvrirais-je pour un stagiaire ?", "good": "Parce que tu sais tout, et moi rien.", "bad": ["Parce que j'ai un marteau.", "Parce que le chef l'a dit."] },
		{ "ask": "Dis-moi : qui creusait mieux, avant ?", "good": "Tout le monde. Surtout toi.", "bad": ["Moi, je creuse très bien.", "Avant, c'était pareil."] },
		{ "ask": "Que penses-tu de mes conseils ?", "good": "Ils sont profonds. Littéralement.", "bad": ["Un sur trois est faux.", "Quels conseils ?"] },
		{ "ask": "J'ai 400 millions d'années. Je les fais ?", "good": "On t'en donnerait à peine 200.", "bad": ["Oui, un peu sur les bords.", "C'est quoi, un million ?"] },
		{ "ask": "De mon temps, on ouvrait les géodes avec les dents. Et toi ?", "good": "Avec respect. Et un peu de peur.", "bad": ["Avec un tutoriel.", "J'ai plus de dents, la mine les a prises."] },
	],
	"silex": [
		{ "ask": "Camarade ! À qui appartient la mine ?", "good": "À ceux qui la creusent.", "bad": ["À Gravats & Fils.", "À la banque, surtout."] },
		{ "ask": "Je ne m'ouvre pas pour un jaune. Tu es syndiqué ?", "good": "Depuis ma naissance, camarade.", "bad": ["C'est payant ?", "Je suis en période d'essai."] },
		{ "ask": "Quelle est la seule réponse à un quota injuste ?", "good": "La grève. Avec merguez.", "bad": ["Des heures sup.", "Un mail poli au Chef."] },
		{ "ask": "Le Chef dit que je suis un agitateur. Ton avis ?", "good": "C'est le plus beau compliment du métier.", "bad": ["Il a pas tort.", "Je préfère ne pas me mouiller."] },
	],
	"complotiste": [
		{ "ask": "Qui t'envoie ? Réfléchis bien.", "good": "Personne. Justement. C'est louche, non ?", "bad": ["Le Chef.", "Je sais pas, je clique où on me dit."] },
		{ "ask": "La mine est plate. Tu es d'accord ?", "good": "Évidemment. On nous cache la bordure.", "bad": ["Elle est en 3D, là.", "C'est une grille de 45 sur 84."] },
		{ "ask": "Tu sens qu'on nous observe ?", "good": "Oui. Quelqu'un tient une souris.", "bad": ["Non, on est seuls.", "C'est juste ma lampe."] },
		{ "ask": "Pourquoi les géodes parlent, d'après toi ?", "good": "Pour qu'on ne pose pas la question.", "bad": ["Parce que c'est un jeu.", "Pour vendre des peluches."] },
	],
	"drh": [
		{ "ask": "Où vous voyez-vous dans cinq ans ?", "good": "Ici. Plus bas. Avec le sourire.", "bad": ["À votre place.", "En arrêt maladie."] },
		{ "ask": "Citez-moi votre plus grand défaut.", "good": "Je travaille trop. Gratuitement.", "bad": ["Je vole des stylos.", "Je lis mon contrat."] },
		{ "ask": "Que pensez-vous de la politique salariale ?", "good": "Quel salaire ? Je suis comblé.", "bad": ["Elle est illégale.", "J'en ai parlé au Camarade Silex."] },
		{ "ask": "Un collègue pleure dans les toilettes. Que faites-vous ?", "good": "Je lui rappelle le quota, avec bienveillance.", "bad": ["Je le console.", "Je pleure avec lui."] },
	],
}
const NOTES := [1.0, 1.26, 1.498, 2.0]

var sfx: Node
var geode_id := "jarder"
var mode := "jauge"
var time := 0.0
var zone := 0.5
var width := 0.16
var pressure := 0.0
var holding := false
var beats := 0
var total := 0.0
var finished := false
var hint: Label
var replies: BoxContainer


func start(geode: String, sound: Node) -> void:
	sfx = sound
	geode_id = geode
	mode = Data.GEODES[geode].open
	zone = randf_range(0.3, 0.8)
	custom_minimum_size = Vector2(460, 150)
	hint = Ui.label(self, HINTS[mode], 17, Data.SOFT)
	hint.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if mode == "negocie":
		_ask()


func _ask() -> void:
	custom_minimum_size.y = 240
	var lines: Array = TALKS.get(geode_id, TALKS.jarder)
	var talk: Dictionary = lines[randi_range(0, lines.size() - 1)]
	hint.text = "« %s »" % talk.ask
	hint.add_theme_color_override("font_color", Data.GEODES[geode_id].light)
	replies = Ui.stack(self, 8)
	replies.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	replies.offset_top = 40
	var choices: Array = [talk.good] + talk.bad
	choices.shuffle()
	for choice: String in choices:
		Ui.button(replies, choice, func(): _finish(1.4 if choice == talk.good else 0.75, "Conquise" if choice == talk.good else "Vexée"))
	replies.get_child(0).grab_focus()


func _finish(factor: float, word: String) -> void:
	if finished:
		return
	finished = true
	sfx.play("crack", 0.8, 1.0 if factor >= 1.0 else 0.7)
	done.emit(factor, word)


func _grade(error: float) -> void:
	if error < width * 0.22:
		_finish(1.4, "Parfait")
	elif error < width * 0.5:
		_finish(1.15, "Net")
	elif error < width:
		_finish(0.9, "Ébréchée")
	else:
		_finish(0.65, "En miettes")


func cursor() -> float:
	match mode:
		"jauge":
			return pingpong(time * 1.05, 1.0)
		"croise":
			return 0.5 + 0.5 * sin(time * 3.4)
		"rythme":
			return fposmod(time, 0.62) / 0.62
	return pressure


func _process(delta: float) -> void:
	if finished:
		return
	time += delta
	if mode == "doux" and holding:
		pressure += delta * (0.24 + pressure * 0.95)
		bumped.emit(pressure * 0.35)
		if pressure >= 1.0:
			_finish(0.6, "En miettes")
	elif mode == "rythme" and time > 0.62 * 5.6:
		_close_rhythm()
	queue_redraw()


func _close_rhythm() -> void:
	var score := total / 4.0
	_finish(lerpf(0.65, 1.4, score), "Ovation" if score > 0.8 else ("Applaudie" if score > 0.45 else "Sifflée"))


func press() -> void:
	if finished or mode == "negocie":
		return
	match mode:
		"jauge":
			_grade(absf(cursor() - zone))
		"croise":
			_grade(absf(cursor() - 0.5) * 0.9)
		"doux":
			holding = true
		"rythme":
			var phase := fposmod(time + 0.31, 0.62) - 0.31
			sfx.play("diva", 0.5, NOTES[mini(beats, 3)], 0.0)
			bumped.emit(0.7)
			total += clampf(1.25 - absf(phase) / 0.13, 0.0, 1.0)
			beats += 1
			if beats >= 4:
				_close_rhythm()


func release() -> void:
	if mode == "doux" and holding and not finished:
		holding = false
		_grade(absf(pressure - zone))


func _input(event: InputEvent) -> void:
	if mode == "negocie" or finished or not is_visible_in_tree():
		return
	if event.is_action_pressed("creuser") or event.is_action_pressed("sauter"):
		press()
		get_viewport().set_input_as_handled()
	elif event.is_action_released("creuser") or event.is_action_released("sauter"):
		release()


func _draw() -> void:
	if mode == "negocie":
		return
	var bar := Rect2(20, 74, size.x - 40, 26)
	if mode == "rythme":
		var center := Vector2(size.x * 0.5, 92)
		draw_circle(center, 20, Data.GEODES.diva.color, true, -1.0, true)
		draw_arc(center, 20.0 + 52.0 * (1.0 - cursor()), 0, TAU, 48, Data.GEODES.diva.light, 4.0, true)
		for i in range(4):
			draw_circle(Vector2(size.x * 0.5 - 36 + i * 24, 146), 6, Data.HOT if i < beats else Color("4a3a55"), true, -1.0, true)
		return
	draw_style_box(Ui.box(Data.DEEP, 10), bar)
	var middle := 0.5 if mode == "croise" else zone
	for layer: Array in [[1.0, Data.TEAL], [0.5, Data.MINT.darkened(0.25)], [0.22, Data.INK]]:
		var half: float = width * layer[0] * (1.1 if mode == "croise" else 1.0)
		draw_rect(Rect2(bar.position.x + (middle - half) * bar.size.x, bar.position.y, half * 2.0 * bar.size.x, bar.size.y), layer[1])
	var marks := [cursor(), 1.0 - cursor()] if mode == "croise" else [cursor()]
	if mode == "doux":
		draw_style_box(Ui.box(Color(Data.HOT, 0.75), 10), Rect2(bar.position, Vector2(maxf(4.0, bar.size.x * pressure), bar.size.y)))
	for mark: float in marks:
		var x := bar.position.x + mark * bar.size.x
		draw_colored_polygon(PackedVector2Array([Vector2(x, bar.position.y - 2), Vector2(x - 10, bar.position.y - 18), Vector2(x + 10, bar.position.y - 18)]), Data.HOT)
		draw_line(Vector2(x, bar.position.y), Vector2(x, bar.end.y), Data.HOT, 3.0)
