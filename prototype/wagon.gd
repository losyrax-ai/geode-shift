extends Node3D
## La descente en wagonnet entre deux chapitres : une course à trois voies, en vraie 3D.
## tick() contient toutes les règles et tourne sans image : le robot testeur s'en sert.
## Le parcours entier (obstacles, pépites, panneaux) est tiré de la graine dans _plan().
## _process() ne fait que montrer : tunnel par tronçons recyclés, courbure simulée, lumières.

const Data = preload("res://data.gd")
const Shapes = preload("res://shapes.gd")
const Ui = preload("res://ui.gd")

signal finished(result: Dictionary)

enum { RUN, BRAKE, STOPPED, WRECK }

const LANE := 1.5          ## écart entre deux voies
const SIDE_SPEED := 11.0   ## vitesse en travers
const JUMP := 8.0
const GRAVITY := 26.0
const REACH := 0.8         ## demi-largeur de contact
const BRAKE_TIME := 4.0
const STOP_TIME := 1.0
const SEG := 6.0           ## longueur d'un tronçon de tunnel
const SEGMENTS := 23
const VIEW := 118.0
const NUGGETS := 160
const SPARKS := 90
const MOTES := 46
const VIOLET := Color("b39bff")

## Coupe du tunnel, du bas du mur gauche au bas du mur droit.
const PROFILE: Array[Vector2] = [
	Vector2(-3.8, 0.0), Vector2(-4.0, 1.6), Vector2(-3.85, 3.3), Vector2(-3.1, 4.45), Vector2(-1.2, 4.9),
	Vector2(1.2, 4.9), Vector2(3.1, 4.45), Vector2(3.85, 3.3), Vector2(4.0, 1.6), Vector2(3.8, 0.0),
]

## Couleurs par défaut (roche, accent, brume) et habillage de chaque thème.
const THEMES := {
	"carriere": { "colors": [Color("6d8ea0"), Color("ffcf6b"), Color("1b2430")], "wood": Color("8a5a3c"), "lamp": Color("ffd9a0"), "decor": ["caisses", "cristaux", "echafaud"], "dust": Color("ffe2a8") },
	"egouts": { "colors": [Color("5f7350"), Color("b8e84a"), Color("18240f")], "wood": Color("6b6258"), "lamp": Color("d8ff9a"), "decor": ["tuyau", "cuvette", "cascade"], "dust": Color("b8e84a") },
	"fournaise": { "colors": [Color("7a4038"), Color("ff7b3a"), Color("2a0e0a")], "wood": Color("4a3030"), "lamp": Color("ffb070"), "decor": ["coulee", "fissures", "chaudron"], "dust": Color("ff9a4a") },
	"glace": { "colors": [Color("7aa7c8"), Color("c8f0ff"), Color("16283c")], "wood": Color("8f9fb0"), "lamp": Color("d8f4ff"), "decor": ["stalactites", "glacon", "eclats"], "dust": Color("f0faff") },
	"jardin": { "colors": [Color("4f8055"), Color("ff8fc4"), Color("10261a")], "wood": Color("7a5a36"), "lamp": Color("ffe9a8"), "decor": ["champignon", "champis", "lianes"], "dust": Color("ffb0dc") },
	"bug": { "colors": [Color("4a3a60"), Color("ff2ad4"), Color("120a1c")], "wood": Color("5a4a70"), "lamp": Color("ff9af0"), "decor": ["damier", "panneau", "bloc"], "dust": Color("ff2ad4") },
	"vide": { "colors": [Color("3f3468"), Color("a884ff"), Color("07050f")], "wood": Color("5a4a8a"), "lamp": Color("d9c8ff"), "decor": ["rochers", "satellite", "rochers"], "dust": Color("ffffff") },
	"siege": { "colors": [Color("8a90a0"), Color("8ff0d2"), Color("1c2030")], "wood": Color("5a6070"), "lamp": Color("f0fff8"), "decor": ["neons", "photocopieuse", "fontaine"], "dust": Color("f4f4f4") },
}

## [nom, moment d'apparition (part du trajet), poids, tient sur plusieurs rangées]
const PATTERNS := [
	["rock1", 0.0, 2.0, false], ["gap1", 0.07, 1.5, false], ["beam", 0.14, 2.0, false], ["chasm", 0.23, 2.0, false],
	["rock2", 0.29, 2.0, false], ["critter", 0.35, 1.6, false], ["cart", 0.43, 1.6, false], ["switch", 0.5, 1.2, true],
	["slalom", 0.57, 1.4, true], ["duckjump", 0.64, 1.4, true], ["cartrock", 0.7, 1.0, false], ["rock2gap", 0.76, 1.0, false],
]

const SIGNS := [
	"Prochaine sortie : jamais",
	"Kévin est passé par là (et là) (et là)",
	"Attention : le niveau suivant n'est pas fini",
	"Radar automatique. Souriez, bande de cons.",
	"Tunnel sponsorisé par personne",
	"Ralentir : développeur fatigué",
	"Vitesse limitée à : lol",
	"Défense de vomir sur les géodes",
	"Texture manquante. Faites semblant.",
	"Sortie de secours : Alt+F4. Non, déconne pas.",
	"Ici reposera le joueur (bientôt)",
	"Cédez le passage aux éboulis",
	"Gravats & Fils décline toute responsabilité. Et tout le reste.",
	"Aire de pipi dans 400 km. Serre les fesses.",
	"Ce panneau a coûté trois jours de développement",
	"Vous êtes ici. C'est con, hein ?",
	"Attention : chute de framerate",
	"Si tu lis ça, tu ne regardes pas la voie, abruti",
	"Merde.",
	"Mine familiale depuis 1873. Survivants : zéro.",
	"Zone de saut. Ou de mort. À toi de voir.",
	"Le trésor est à gauche (c'est faux)",
	"Défense de nourrir le wagonnet",
	"Stagiaire à bord. Klaxonnez par pitié.",
	"Les freins sont en DLC (9,99 G)",
	"Pépites garanties sans valeur à la revente",
	"Tout droit : des emmerdes",
	"Ce décor a été recyclé quatorze fois. Bravo le tri.",
	"Tunnel en travaux depuis la version 0.1",
	"Baisse la tête. Plus bas. Voilà, t'as l'air con.",
	"0 jour sans accident",
	"Rappel : tu es payé au caillou, pas au kilomètre",
	"Pas de marche arrière. Comme dans ta vie.",
	"Dernier joueur vivant vu ici : jamais",
	"Putain, encore un tunnel",
	"Sauvegarde automatique : non. Bisous.",
	"Fin du tunnel : un jour, peut-être",
	"Ne pas lécher les rails",
	"Ce panneau te suit. Il est payé à la vue.",
	"Wagonnet volé ? Appelez le 3615 DÉMERDE",
]

const THEME_SIGNS := {
	"carriere": ["Casque obligatoire. Cerveau facultatif.", "Carrière : on y entre, on n'en fait pas"],
	"egouts": ["Tirez la chasse en sortant", "Ça sent le fauve. C'est toi."],
	"fournaise": ["Sauna gratuit. Définitif.", "Merguez interdites (on a essayé)"],
	"glace": ["Ne colle pas ta langue au rail, Kévin", "Chauffage en panne depuis le Crétacé"],
	"jardin": ["Champignons non comestibles (testés sur Kévin)", "Pelouse interdite. Tout est interdit."],
	"bug": ["ERREUR 404 : PANNEAU INTROUVABLE", "TODO : écrire une blague ici"],
	"vide": ["Dans l'espace, personne ne t'entend rater ton saut", "Vide garanti sans contenu additionnel"],
	"siege": ["Réunion obligatoire dans le tunnel B", "La photocopieuse est en panne. Comme toi."],
}

const TERMINUS := [
	"Tout le monde descend. Même les cailloux.",
	"Merci d'avoir voyagé avec Gravats & Fils. On ne rembourse pas.",
	"Vous êtes arrivé. C'était pas gagné.",
	"Fin de la cinématique jouable. Retour au boulot.",
]

## Répliques des passagers. Après « | » : le son qui va avec.
const LINES := {
	"start": [
		"C'est parti ! J'ai déjà envie de gerber.",
		"Attachez vos ceintures. Y en a pas. Bonne chance.",
		"On peut pas plutôt prendre l'ascenseur ?",
		"Qui conduit ? Lui ? On est morts.",
	],
	"idle": [
		"On va trop vite ! Enfin, pour un caillou.",
		"Freine ! Ah non, y a pas de frein. Qui a codé ça ?",
		"Si on meurt, je hante ta sauvegarde.",
		"Maman, c'est encore loin, le niveau suivant ?",
		"Je sens mon quartz qui remonte.",
		"Ferme les yeux, ça passe mieux. Fais-moi confiance.",
		"Lâche tout, le wagonnet connaît le chemin.",
		"Saute pas. Sauter, c'est pour les jeux de plateforme.",
		"Appuie sur toutes les touches en même temps, ça marche toujours.",
		"Penche-toi à gauche. Non, MA gauche. J'ai pas de gauche.",
		"Vise les éboulis, c'est des raccourcis.",
		"Bleuargh. Pardon. C'était du gravier.|splat",
		"Je vais vomir. Je suis un caillou et je vais vomir.",
		"J'ai fait dans ma strate.|prout",
		"Ça y est, j'ai gerbé dans le casque de secours.|splat",
		"T'as vu le budget décors ? Trois cubes et une lanterne.",
		"Le joueur transpire, je le sens à travers l'écran.",
		"Accélère, y a un rapport de bug qui nous poursuit.",
		"Ça secoue comme un jeu mal optimisé.",
		"Putain de bordel de rail !",
	],
	"hit": [
		"AÏE ! Ça, c'était ta faute. Et celle du développeur.",
		"Bravo. Vraiment. Bravo, connard.",
		"Au prochain choc, je porte plainte.",
		"Le casque, c'est sur la tête, pas dans le mur !",
		"J'ai une fissure ! Elle était pas là, la fissure !",
		"On a roulé sur quoi ? Non, me dis pas.",
	],
	"jump": [
		"WOUHOU… bleuargh.|splat",
		"Pas mal, le saut. Pour un stagiaire.",
		"On vole ! On retombe ! Je déteste !",
		"Préviens avant de sauter, merde !",
	],
	"duck": [
		"Baisse-toi ! Plus bas ! T'as l'habitude, non ?",
		"Elle a frôlé mon brushing, la poutre.",
	],
	"combo": [
		"Encore ! ENCORE ! Je suis cupide et j'assume.",
		"Ça, c'est de la pépite. Garde-m'en une.",
		"Ramasse tout, c'est moi qui compte.",
	],
	"fast": [
		"Ça accélère ! Pourquoi ça accélère ?!",
		"On dépasse la vitesse du bon sens.",
	],
	"switch": [
		"Un aiguillage ! Qui a mis un aiguillage ?!",
		"On a changé de voie tout seuls. C'est pas rassurant.",
	],
	"brake": [
		"Ça freine ! Y avait un frein, en fait ?",
		"Terminus ! Je descends vomir en premier.",
	],
	"crash": [
		"Voilà. Je l'avais dit. Je le dis toujours.",
		"On est morts ? Non ? Dommage, j'avais préparé un discours.",
	],
	"end": [
		"On est vivants ! Rembourse quand même.",
		"Plus jamais. À demain.",
	],
}

## Ce que chaque géode dit de son cru quand elle s'ennuie.
const VOICES := {
	"ordinaire": ["…", "… (elle a vomi en silence)|splat", "…!"],
	"jarder": ["À gauche. Non, l'autre gauche. Trop tard.", "De mon temps, les wagonnets, on les poussait. Avec la tête.", "Fonce dans l'éboulis, c'est un raccourci. Fais-moi confiance.", "Tu conduis comme tu creuses : mal."],
	"diva": ["LA LA LAAA… bleuargh. Pardon. C'était un contre-ut.|splat", "Ce tunnel a une acoustique de chiottes.", "Mon brushing ! Mes facettes !"],
	"pleureuse": ["On va mourir. Enfin, toi. Moi, je suis un caillou.", "Bouhouhou, ça va trop viiite.", "Je pleure dans les virages, ça fait de l'aquaplaning."],
	"perle": ["Slurp. Je peux manger les rails ?", "BUUURP. Ça, c'était le frein.|prout", "J'ai avalé une pépite. Et un boulon. Et ta dignité."],
	"oeuf": ["TOC TOC TOC.", "toc. (traduction : freine, connard)"],
	"couple": ["Ma moitié aurait adoré vomir ici.", "On s'est connus dans un éboulis. C'était moins rapide."],
	"petomane": ["Prout. C'était le turbo.|prout", "J'ai lâché une caisse. Dans une caisse. C'est de la poésie.|prout"],
	"mytho": ["J'ai déjà fait ce tunnel à 300 à l'heure. En marche arrière.", "Je connais le développeur. On a mangé ensemble. Enfin, presque."],
	"merguez": ["Ça sent le brûlé. C'est moi ou c'est les freins ?", "À cette vitesse, la merguez cuit toute seule."],
	"stresse": ["ON VA MOURIR ON VA MOURIR ON VA… ah non. ON VA MOURIR.", "C'était quoi ce bruit ?! Et celui-là ?!"],
	"hibernatus": ["Brrr… on est en quelle version ?", "Réveillez-moi au terminus. Ou jamais."],
	"silex": ["Ce wagonnet appartient à ceux qui le poussent, camarade !", "Je déclare la grève du virage."],
	"perche": ["Wouah, les murs respirent. Toi aussi, tu les vois ?", "On roule, ou c'est le tunnel qui recule ?"],
	"influenceuse": ["Coucou les abonnés, aujourd'hui on meurt en direct !", "Mets un pouce bleu si on survit."],
	"glitch": ["J'ai traversé le wagonnet deux fois. Personne n'a rien vu.", "NullReferenceException : frein introuvable."],
	"cube": ["Je suis un cube. Les cubes ne vomissent pas. Bleuargh.|splat", "…cube."],
	"complotiste": ["Les rails, c'est pour nous surveiller. Réfléchis.", "Ce tunnel n'existe pas. Le développeur ment."],
	"drh": ["Ce choc sera retenu sur ton salaire.", "Je note : conduite dangereuse, haleine douteuse."],
	"actionnaire": ["Chaque pépite ratée, c'est mon dividende qui pleure.", "Roule plus vite, le temps c'est mon argent."],
	"coach": ["Visualise le virage ! Deviens le virage !", "La douleur, c'est la faiblesse qui quitte le wagonnet !"],
}

const OUCH := {
	"rock": "ÉBOULIS DANS LA TRONCHE", "beam": "LA POUTRE. EN PLEIN FRONT.", "gap": "LE TROU ! IL ÉTAIT ÉCRIT.",
	"critter": "CROC ! ELLE A MORDU.", "cart": "KÉVIN !!! DÉGAGE !",
}


# --- État des règles (lu par l'affichage et par les robots) ---------------------

var over := false
var bot: Callable                  ## si valide : bot.call(self, delta) remplace le clavier
var sfx: Node
var theme := "carriere"
var colors: Array[Color] = []
var seed_value := 1
var duration := 70.0
var difficulty := 1.0
var value := 5
var hp := 3
var max_hp := 3
var passengers: Array[String] = []

var phase := RUN
var elapsed := 0.0
var dist := 0.0                    ## mètres parcourus le long de la voie
var speed := 0.0
var top_speed := 25.0
var run_length := 0.0              ## là où le frein se serre
var stop_at := 0.0                 ## là où le wagonnet s'arrête
var lane := 0                      ## -1, 0 ou 1
var lane_x := 0.0
var height := 0.0
var vy := 0.0
var airborne := false
var crouch := 0.0
var blink := 0.0
var slow := 1.0
var gold := 0
var bonus := 0
var taken := 0
var combo := 0
var best_combo := 0
var combo_clock := 0.0
var hits := 0
var crashed := false
var obstacles: Array[Dictionary] = []
var nuggets: Array[Dictionary] = []
var signs: Array[Dictionary] = []
var line: Dictionary = { }         ## réplique en cours : who, name, color, text
var line_time := 0.0
var spoken := 0

var rng := RandomNumberGenerator.new()
var _chat := RandomNumberGenerator.new()
var _speeds := PackedFloat32Array()
var _times := PackedFloat32Array()
var _end_speed := 20.0
var _run_time := 60.0
var _dives: Array[Vector2] = []
var _phase: Array[float] = [0.0, 0.0, 0.0]
var _trail := 0
var _seen: Dictionary = { }
var _purse := 0                    ## dixièmes de G : le combo ajoute 10 % par dizaine de pépites
var _jump_buffer := 0.0
var _wait := 0.0
var _nugget_from := 0
var _events: Array[Dictionary] = []
var _quiet := 0.0
var _idle := 1.0
var _said: Dictionary = { }
var _greeted := false
var _fast_said := false
var _queued: Dictionary = { }
var _started := false

# --- Image ------------------------------------------------------------------------

class Piece:
	var node: Node3D
	var shell: MeshInstance3D
	var lantern: Node3D
	var decor: Array[Node3D] = []
	var index := -1000000

var world: Node3D
var camera: Camera3D
var environment: Environment
var pieces: Array[Piece] = []
var shells: Array[ArrayMesh] = []
var lights: Array[OmniLight3D] = []
var cart: Node3D
var tub: Node3D
var rider: Node3D
var riders: Array[Node3D] = []
var wheels: Array[Node3D] = []
var headlight: SpotLight3D
var station: Node3D
var bulbs: Array[StandardMaterial3D] = []
var stars: Node3D
var spinners: Array[Node3D] = []
var pools: Dictionary = { }
var nugget_mesh: MultiMesh
var spark_mesh: MultiMesh
var mote_mesh: MultiMesh
var sparks: Array[Dictionary] = []
var motes: Array[Dictionary] = []
var trauma := 0.0
var m_rock: StandardMaterial3D
var m_glitch: StandardMaterial3D
var m_floor: StandardMaterial3D
var m_wood: StandardMaterial3D
var m_dark: StandardMaterial3D
var m_iron: StandardMaterial3D
var m_rail: StandardMaterial3D
var _hints: Dictionary = { }
var m_accent: StandardMaterial3D
var m_lamp: StandardMaterial3D
var m_hot: StandardMaterial3D
var m_gold: StandardMaterial3D
var m_mint: StandardMaterial3D
var m_violet: StandardMaterial3D
var m_white: StandardMaterial3D
var _gems: Dictionary = { }
var _clock := 0.0
var _here := Vector2.ZERO
var _slope := Vector2.ZERO
var _lean := 0.0
var _roll := 0.0
var _look_back := 0.0

var hud: CanvasLayer
var root: Control
var paint: Control
var gold_label: Label
var combo_label: Label
var far_label: Label
var speed_label: Label
var toast_label: Label
var keys_panel: Control
var banner: PanelContainer
var banner_name: Label
var banner_text: Label
var banner_face: Control
var faces: Dictionary = { }
var _toast_time := 0.0
var _gain := 0.0
var _heart := 0.0


func begin(setup: Dictionary, sound: Node) -> void:
	sfx = sound
	theme = str(setup.get("theme", "carriere"))
	if not THEMES.has(theme):
		theme = "carriere"
	colors.assign(THEMES[theme].colors)
	var given: Variant = setup.get("colors", [])
	if given is Array:
		for i in range(mini(3, given.size())):
			if given[i] is Color:
				colors[i] = given[i]
	seed_value = int(setup.get("seed", 1))
	duration = clampf(float(setup.get("seconds", 70.0)), 25.0, 600.0)
	difficulty = clampf(float(setup.get("difficulty", 1.0)), 0.5, 2.0)
	max_hp = clampi(int(setup.get("hp", 3)), 1, 9)
	hp = max_hp
	value = maxi(1, int(setup.get("value", 5)))
	passengers.clear()
	var guests: Variant = setup.get("passengers", [])
	if guests is Array:
		for id: Variant in guests:
			if passengers.size() < 2:
				passengers.append(str(id))
	var words: Array[String] = []
	var wanted: Variant = setup.get("signs", [])
	if wanted is Array:
		for text: Variant in wanted:
			if str(text).strip_edges() != "":
				words.append(str(text))
	_plan(words)
	_build()
	speed = base_speed(0.0)
	_started = true
	if sfx != null and sfx.has_method("music"):
		sfx.music("wagon", 0.7)
	_play("slide_down", 0.4)


# --- Parcours -------------------------------------------------------------------

func _plan(words: Array[String]) -> void:
	rng.seed = hash([seed_value, "wagonnet"])
	_chat.seed = seed_value + 5
	for i in range(_phase.size()):
		_phase[i] = rng.randf() * TAU
	top_speed = 25.0 * (0.9 + 0.1 * difficulty)
	_run_time = duration - BRAKE_TIME - STOP_TIME
	_speeds.clear()
	_times.clear()
	var t := 0.0
	var d := 0.0
	while t < _run_time:
		var v := _pace(t)
		while _speeds.size() <= int(d):
			_speeds.append(v)
			_times.append(t)
		d += v / 120.0
		t += 1.0 / 120.0
	run_length = d
	_end_speed = _pace(_run_time)
	_speeds.append(_end_speed)
	_times.append(_run_time)
	stop_at = run_length + _end_speed * BRAKE_TIME * 0.5
	_plan_course()
	_plan_signs(words)


func _pace(t: float) -> float:
	return lerpf(12.0, top_speed, pow(clampf(t / _run_time, 0.0, 1.0), 0.9)) * lerpf(0.4, 1.0, smoothstep(0.0, 1.5, t))


## Vitesse prévue à cette distance, sans compter le ralentissement après un choc.
func base_speed(at: float) -> float:
	if at >= run_length:
		return _end_speed * sqrt(maxf(0.003, 1.0 - (at - run_length) / (stop_at - run_length)))
	var i := clampi(int(at), 0, _speeds.size() - 2)
	return lerpf(_speeds[i], _speeds[i + 1], clampf(at - i, 0.0, 1.0))


func time_at(at: float) -> float:
	var i := clampi(int(at), 0, _times.size() - 2)
	return lerpf(_times[i], _times[i + 1], clampf(at - i, 0.0, 1.0))


func _meter_at(t: float) -> float:
	for i in range(_times.size()):
		if _times[i] >= t:
			return float(i)
	return run_length


func _plan_course() -> void:
	obstacles.clear()
	nuggets.clear()
	_dives.clear()
	_seen.clear()
	# Six secondes pour lire les touches : rien que des pépites, qui apprennent à changer de voie puis à sauter.
	var side := -1 if rng.randf() < 0.5 else 1
	_line(0, _meter_at(1.6), 5)
	_line(side, _meter_at(3.4), 5)
	_arc(side, _meter_at(5.3))
	_trail = side
	var d := _meter_at(7.0)
	var last := run_length - base_speed(run_length - 2.0) * 1.7
	var until_rest := rng.randi_range(4, 6)
	var previous := ""
	while d < last:
		var v := base_speed(d)
		var p := time_at(d) / _run_time
		var gap := maxf(0.95, lerpf(1.95, 1.15, pow(p, 0.8)) / pow(difficulty, 0.6))
		var kind := _choose(p, previous, d + v * 2.6 > last)
		var length := _place(kind, d, v, gap, p)
		previous = kind
		d += length
		d += base_speed(d) * gap
		until_rest -= 1
		if until_rest <= 0 and d + base_speed(d) * 3.0 < last:
			until_rest = rng.randi_range(4, 6)
			d += _rest(d)
	# L'entrée en gare : une dernière ligne droite de pépites.
	_line(0, run_length - _end_speed * 1.1, 4)
	_line(0, run_length + 5.0, 6, 2.6)
	obstacles.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.d < b.d)
	nuggets.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.d < b.d)


## Chaque nouveauté passe d'abord seule, dans l'ordre ; ensuite on tire au sort.
func _choose(p: float, previous: String, simple: bool) -> String:
	for entry: Array in PATTERNS:
		if p >= entry[1] and not _seen.has(entry[0]) and not (simple and entry[3]):
			_seen[entry[0]] = true
			return entry[0]
	var total := 0.0
	for entry: Array in PATTERNS:
		if p >= entry[1] and entry[0] != previous and not (simple and entry[3]):
			total += entry[2]
	var roll := rng.randf() * total
	for entry: Array in PATTERNS:
		if p >= entry[1] and entry[0] != previous and not (simple and entry[3]):
			roll -= entry[2]
			if roll <= 0.0:
				return entry[0]
	return "rock1"


## Pose un motif à la distance d et rend sa longueur. Il reste toujours un passage.
func _place(kind: String, d: float, v: float, gap: float, p: float) -> float:
	var step := maxf(2.0, v * 0.2)
	var hole := clampf(v * 0.22, 3.0, 5.5)
	match kind:
		"rock1":
			var a := _trail if rng.randf() < 0.7 else rng.randi_range(-1, 1)
			var b := _other(a)
			_obstacle("rock", d, [a])
			_line(b, d - step * 3.0, 4, step)
			_trail = b
		"rock2":
			var free := rng.randi_range(-1, 1)
			for l: int in [-1, 0, 1]:
				if l != free:
					_obstacle("rock", d, [l])
			_line(free, d - step * 2.0, 4, step)
			_trail = free
		"gap1":
			_obstacle("gap", d, [_trail], { "len": hole })
			_arc(_trail, d - v * 0.1)
			return hole
		"chasm":
			_obstacle("gap", d, [-1, 0, 1], { "len": hole })
			_arc(_trail, d - v * 0.1)
			return hole
		"beam":
			var lanes: Array = [-1, 0, 1]
			if p > 0.5 and rng.randf() < 0.3:
				lanes = [-1, 0] if rng.randf() < 0.5 else [0, 1]
			_obstacle("beam", d, lanes)
			var under: int = _trail if lanes.has(_trail) else 0
			_line(under, d - step * 2.0, 4, step)
			_trail = under
		"critter":
			_obstacle("critter", d, [], { "x": rng.randi_range(-1, 1) * LANE, "locked": false })
			_line(_trail, d + step * 1.5, 3, step)
		"cart":
			var a := _clear_lane(d + 2.3)
			if a > 1:
				return _place("rock1", d, v, gap, p)
			var b := _other(a)
			_obstacle("cart", d + 2.3, [a])
			_line(b, d + 2.3 - step * 3.0, 4, step)
			_trail = b
			return 4.6
		"cartrock":
			var a := _clear_lane(d + 2.3)
			if a > 1:
				return _place("rock2", d, v, gap, p)
			var b := _other(a)
			var free := -(a + b)
			_obstacle("cart", d + 2.3, [a])
			_obstacle("rock", d + 2.3, [b])
			_line(free, d + 2.3 - step * 2.0, 4, step)
			_trail = free
			return 4.6
		"switch":
			# L'aiguillage te jette sur la voie d'à côté, pile devant un éboulis. Sauter par-dessus l'évite.
			var a := _trail
			var way := -a if a != 0 else (-1 if rng.randf() < 0.5 else 1)
			var hop := v * maxf(1.0, gap * 0.6)
			_obstacle("switch", d, [a], { "dir": way })
			_obstacle("rock", d + hop, [a + way])
			_arc(a, d - v * 0.3)
			_line(a, d + hop - step, 3, step)
			return hop
		"slalom":
			var hop := v * maxf(1.0, gap * 0.62)
			var a := rng.randi_range(-1, 1)
			for i in range(3):
				var b := _other(a)
				var free := -(a + b)
				_obstacle("rock", d + hop * i, [a])
				_line(free, d + hop * i - step * 0.5, 2, step)
				_trail = free
				a = b
			return hop * 2.0
		"duckjump":
			var hop := v * maxf(1.05, gap * 0.65)
			if rng.randf() < 0.5:
				_obstacle("beam", d, [-1, 0, 1])
				_line(_trail, d - step, 3, step)
				_obstacle("gap", d + hop, [-1, 0, 1], { "len": hole })
				_arc(_trail, d + hop - v * 0.1)
			else:
				_obstacle("gap", d, [-1, 0, 1], { "len": hole })
				_arc(_trail, d - v * 0.1)
				_obstacle("beam", d + hole + hop, [-1, 0, 1])
				_line(_trail, d + hole + hop - step, 3, step)
			return hop + hole
		"rock2gap":
			for l: int in [-1, 0, 1]:
				if l != _trail:
					_obstacle("rock", d + hole * 0.5, [l])
			_obstacle("gap", d, [_trail], { "len": hole })
			_arc(_trail, d - v * 0.1)
			return hole
	return 0.0


## Une respiration : la voie plonge, rien à éviter, des pépites à la pelle.
func _rest(d: float) -> float:
	var v := base_speed(d)
	var span := v * 2.3
	_dives.append(Vector2(d - v * 0.3, span))
	var step := maxf(2.0, v * 0.2)
	if rng.randf() < 0.5:
		var a := _trail
		for i in range(3):
			_line(a, d + v * 0.3 + i * step * 3.4, 3, step)
			a = _other(a)
		_trail = a
	else:
		_line(_trail, d + v * 0.25, 4, step)
		_arc(_trail, d + v * 1.25)
	return span


func _other(a: int) -> int:
	var options := [-1, 0, 1]
	options.erase(a)
	return options[rng.randi_range(0, 1)]


## Une voie où le wagonnet de Kévin peut rouler sans traverser un éboulis ; 9 s'il n'y en a pas.
func _clear_lane(meet: float) -> int:
	var options := [-1, 0, 1]
	for o in obstacles:
		if o.d + o.front > meet - 34.0 and o.kind != "beam":
			for l: int in (o.lanes if o.kind != "critter" else [-1, 0, 1]):
				options.erase(l)
	if options.is_empty():
		return 9
	return options[rng.randi_range(0, options.size() - 1)]


func _obstacle(kind: String, d: float, lanes: Array, extra: Dictionary = { }) -> void:
	var o := { "kind": kind, "d": d, "lanes": lanes, "back": 0.75, "front": 0.75, "done": false, "hit": false, "node": null }
	o.merge(extra)
	match kind:
		"beam":
			o.back = 0.3
			o.front = 0.3
		"gap":
			o.back = -0.3
			o.front = o.len - 0.3
		"critter":
			o.back = 0.35
			o.front = 0.35
		"cart":
			o.back = 2.3
			o.front = 2.3
		"switch":
			o.back = 0.3
			o.front = 0.3
	obstacles.append(o)


func _line(l: int, from: float, count: int, step: float = 0.0) -> void:
	if step <= 0.0:
		step = maxf(2.0, base_speed(from) * 0.2)
	for i in range(count):
		nuggets.append({ "d": from + i * step, "x": l * LANE, "h": 0.9, "taken": false })


## Cinq pépites le long d'un saut qui décollerait ici.
func _arc(l: int, takeoff: float) -> void:
	var v := base_speed(takeoff)
	for i in range(5):
		var t := (i + 0.5) / 5.0 * 2.0 * JUMP / GRAVITY
		nuggets.append({ "d": takeoff + v * t, "x": l * LANE, "h": 0.9 + JUMP * t - 0.5 * GRAVITY * t * t, "taken": false })


## Un panneau toutes les quatre secondes et quelques : d'abord ceux de l'histoire, puis les miens, mélangés.
func _plan_signs(words: Array[String]) -> void:
	signs.clear()
	var mine: Array[String] = []
	mine.assign(SIGNS)
	mine.append_array(THEME_SIGNS[theme])
	for i in range(mine.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := mine[i]
		mine[i] = mine[j]
		mine[j] = swap
	words.append_array(mine)
	var t := 2.2
	var k := 0
	while t < _run_time - 3.0 and k < words.size():
		var text := words[k]
		var side := 0
		if text.length() <= 24 and k % 3 == 1:
			side = -1 if k % 2 == 0 else 1
		var d := _meter_at(t) + 34.0
		if side != 0:
			d = floorf(d / SEG) * SEG + SEG * 0.5
		signs.append({ "d": d, "pos": d, "text": text, "side": side, "loose": false, "held": 0.0, "node": null })
		t += 4.3
		k += 1


# --- Règles -----------------------------------------------------------------------

func tick(dt: float, inp: Dictionary) -> void:
	if over or not _started:
		return
	elapsed += dt
	blink = maxf(0.0, blink - dt)
	line_time = maxf(0.0, line_time - dt)
	_quiet -= dt
	if _events.size() > 80:
		_events.clear() # personne ne regarde : inutile de garder la file
	if phase == STOPPED or phase == WRECK:
		speed = move_toward(speed, 0.0, dt * 16.0)
		dist += speed * dt
		_fly(dt, false)
		_wait -= dt
		if _wait <= 0.0:
			_finish()
		return
	_steer(dt, inp)
	var before := dist
	slow = move_toward(slow, 1.0, dt * 0.38)
	speed = base_speed(dist) * slow
	dist += speed * dt
	if phase == RUN and dist >= run_length:
		phase = BRAKE
		_play("screech", 0.5)
		_events.append({ "type": "brake" })
		_say("brake", true)
	if phase == BRAKE and dist >= stop_at:
		_arrive()
	_tick_obstacles(before, dt)
	if phase != WRECK:
		_tick_nuggets(before)
	_tick_mood(dt)


func _steer(dt: float, inp: Dictionary) -> void:
	var turn := int(inp.get("right", false)) - int(inp.get("left", false))
	if turn != 0:
		var wanted := clampi(lane + turn, -1, 1)
		if wanted == lane:
			_play("clonk", 0.25, 0.7)
			_events.append({ "type": "bump", "side": turn })
		else:
			lane = wanted
			_play("whoosh", 0.16, 1.0 + 0.1 * turn)
			_events.append({ "type": "lane", "side": turn })
	lane_x = move_toward(lane_x, lane * LANE, SIDE_SPEED * dt)
	_jump_buffer = 0.14 if inp.get("jump", false) else _jump_buffer - dt
	if not airborne and _jump_buffer > 0.0:
		_jump_buffer = 0.0
		vy = JUMP
		airborne = true
		_play("cartjump", 0.4)
		_events.append({ "type": "jump" })
		if _chat.randf() < 0.14:
			_say("jump")
	var ducking: bool = inp.get("duck", false)
	_fly(dt, ducking)
	crouch = move_toward(crouch, 1.0 if ducking else 0.0, dt * (12.0 if ducking else 7.0))


## Se baisser en l'air fait retomber plus vite.
func _fly(dt: float, ducking: bool) -> void:
	if not airborne:
		return
	vy -= GRAVITY * (2.6 if ducking else 1.0) * dt
	height += vy * dt
	if height <= 0.0:
		height = 0.0
		vy = 0.0
		airborne = false
		_play("land", 0.3)
		_events.append({ "type": "land" })


func _over_lanes(lanes: Array, reach: float) -> bool:
	for l: int in lanes:
		if absf(lane_x - l * LANE) < reach:
			return true
	return false


func _touches(o: Dictionary) -> bool:
	match o.kind:
		"rock", "cart":
			return _over_lanes(o.lanes, REACH)
		"beam":
			return _over_lanes(o.lanes, REACH) and (crouch < 0.55 or height > 0.25)
		"gap":
			return _over_lanes(o.lanes, 0.6) and not airborne
		"critter":
			return absf(lane_x - o.x) < REACH and height < 0.45
	return false


func _tick_obstacles(before: float, dt: float) -> void:
	for o in obstacles:
		var near: float = o.d - dist
		if near > 90.0:
			break
		if o.done:
			continue
		if o.kind == "cart" and not o.has("honked") and cart_at(o) - dist < 32.0:
			# Kévin prévient. C'est tout ce qu'il sait faire.
			o["honked"] = true
			_play("honk", 0.45, 0.94 + 0.06 * (int(o.d) % 3))
		if o.kind == "critter" and not o.locked:
			# La bestiole se met en travers de ta voie, puis se fige au dernier moment.
			if near < speed * 0.55:
				o.locked = true
				_play("squeak", 0.35, 1.2)
			elif near < 75.0:
				o.x = move_toward(o.x, lane_x, 4.5 * dt)
		if dist < o.d - o.back:
			continue
		if before > o.d + o.front:
			o.done = true
			if o.kind == "beam" and _chat.randf() < 0.2:
				_say("duck")
			continue
		if o.kind == "switch":
			if lane == o.lanes[0] and absf(lane_x - lane * LANE) < 0.5 and height < 0.15:
				o.done = true
				o.hit = true
				lane = clampi(lane + int(o.dir), -1, 1)
				_play("clonk", 0.5, 1.2)
				_play("slide_up", 0.3)
				_events.append({ "type": "switch", "side": o.dir })
				_say("switch")
		elif _touches(o):
			o.done = true
			if blink <= 0.0:
				_hit(o)


func _hit(o: Dictionary) -> void:
	o.hit = true
	hits += 1
	hp -= 1
	combo = 0
	blink = 1.3
	slow = 0.55
	_play("hit", 0.7)
	_play("hurt", 0.55)
	if o.kind == "beam":
		_play("clonk", 0.6, 0.8)
	_events.append({ "type": "hit", "kind": o.kind })
	if o.kind == "gap":
		# Le trou recrache le wagonnet : on continue, cabossé.
		vy = JUMP * 0.85
		airborne = true
		height = maxf(height, 0.01)
		_play("boing", 0.5)
	if hp <= 0:
		crashed = true
		phase = WRECK
		_wait = 1.7
		_purse = _purse / 2
		gold = _purse / 10
		vy = JUMP * 0.9
		airborne = true
		_play("crack", 0.7)
		_play("fail", 0.6)
		_events.append({ "type": "crash" })
		_say("crash", true)
	else:
		_say("hit", true)


func _tick_nuggets(before: float) -> void:
	while _nugget_from < nuggets.size() and nuggets[_nugget_from].d < before - 0.5:
		_nugget_from += 1
	for i in range(_nugget_from, nuggets.size()):
		var nugget := nuggets[i]
		if nugget.d > dist + 0.5:
			break
		if nugget.taken or absf(nugget.x - lane_x) > 0.85 or absf(nugget.h - height - 0.9) > 0.75:
			continue
		nugget.taken = true
		taken += 1
		combo += 1
		best_combo = maxi(best_combo, combo)
		combo_clock = 3.2
		var tier := mini(5, combo / 10)
		_purse += value * (10 + tier)
		gold = _purse / 10
		_play("nugget", 0.28, 1.0 + minf(combo, 30.0) / 30.0)
		_events.append({ "type": "nugget" })
		if combo % 10 == 0 and combo <= 50:
			_play("coin", 0.45, 1.0 + tier * 0.08)
			_events.append({ "type": "tier", "tier": tier })
			if _chat.randf() < 0.5:
				_say("combo")


## Le combo retombe après trois secondes sans pépite ; les passagers parlent quand ça se calme.
func _tick_mood(dt: float) -> void:
	if combo > 0:
		combo_clock -= dt
		if combo_clock <= 0.0:
			combo = 0
	if not _greeted and elapsed > 0.9:
		_greeted = true
		_say("start", true)
	if not _fast_said and dist > run_length * 0.62:
		_fast_said = true
		_say("fast")
	_idle -= dt
	if _idle <= 0.0 and phase == RUN:
		_idle = _chat.randf_range(5.5, 8.5)
		_say("idle")


func _arrive() -> void:
	dist = stop_at
	speed = 0.0
	phase = STOPPED
	_wait = STOP_TIME
	if hits == 0:
		bonus = maxi(10 * value, roundi(gold * 0.25))
		gold += bonus
		_play("jackpot", 0.6)
	else:
		_play("win", 0.6)
	_play("clonk", 0.5, 0.8)
	_events.append({ "type": "stop" })
	_say("end", true)


func _finish() -> void:
	if over:
		return
	over = true
	finished.emit({
		"gold": gold, "hits": hits, "crashed": crashed, "seconds": elapsed, "best_combo": best_combo,
		"nuggets": taken, "bonus": bonus, "distance": dist,
	})


# --- Passagers -------------------------------------------------------------------

func _say(topic: String, force: bool = false) -> void:
	if _quiet > 0.0 and not force:
		return
	var who := ""
	var lines: Array = LINES.get(topic, [])
	if not passengers.is_empty():
		who = passengers[_chat.randi_range(0, passengers.size() - 1)]
		if who == "ordinaire" or (topic == "idle" and VOICES.has(who) and _chat.randf() < 0.5):
			lines = VOICES[who]
	if lines.is_empty():
		return
	var start := _chat.randi_range(0, lines.size() - 1)
	var text: String = lines[start]
	for i in range(lines.size()):
		text = lines[(start + i) % lines.size()]
		if not _said.has(text):
			break
	_said[text] = true
	var parts := text.split("|")
	var known: bool = Data.GEODES.has(who)
	line = {
		"who": who, "text": parts[0],
		"name": "Le wagonnet" if who == "" else (str(Data.GEODES[who].get("name", who)) if known else "Caillou clandestin"),
		"color": Data.GOLD if who == "" else (Data.GEODES[who].get("light", Data.SOFT) if known else Data.SOFT),
	}
	line_time = 2.3 + parts[0].length() * 0.045
	_quiet = line_time + 1.0
	spoken += 1
	if parts.size() > 1:
		_play(parts[1], 0.32)
	elif _chat.randf() < 0.25:
		_play("squeak", 0.15, 0.8)


func _play(id: String, level: float = 1.0, pitch: float = 1.0) -> void:
	if sfx != null and sfx.has_method("play"):
		sfx.play(id, level, pitch)


func _loop(id: String, level: float) -> void:
	if sfx != null and sfx.has_method("loop"):
		sfx.loop(id, level)


# --- Géométrie de la voie ------------------------------------------------------------

## Écart de l'axe de la voie (à droite, en haut) à cette distance : le tunnel serpente et plonge.
func bend(at: float) -> Vector2:
	var ease := smoothstep(0.0, 40.0, at) * (1.0 - smoothstep(stop_at - 95.0, stop_at - 35.0, at))
	var x := (8.0 * sin(at / 60.0 + _phase[0]) + 2.0 * sin(at / 34.0 + _phase[1])) * ease
	var y := 3.0 * sin(at / 47.0 + _phase[2]) * ease
	for dive in _dives:
		y -= dive.y * 0.13 * smoothstep(dive.x, dive.x + dive.y, at)
	return Vector2(x, y)


## Point du monde affiché pour un point de la voie. Le wagonnet reste à l'origine,
## la voie est droite sous ses roues et se tord au loin.
func place(at: float, x: float, y: float) -> Vector3:
	var near := at - dist
	var offset := bend(at) - _here - _slope * near
	return Vector3(offset.x + x, offset.y + y, -near)


func frame(at: float) -> Transform3D:
	var origin := place(at, 0.0, 0.0)
	return Transform3D(Basis.looking_at(place(at + 1.0, 0.0, 0.0) - origin, Vector3.UP), origin)


## Où se trouve le wagonnet de Kévin : garé, puis il fuit à petite vitesse quand tu arrives.
func cart_at(o: Dictionary) -> float:
	var near: float = o.d - dist
	return o.d - 28.0 if near > 70.0 else dist + near * 0.6


# --- Fabrication de l'image ---------------------------------------------------------

func _build() -> void:
	var info: Dictionary = THEMES[theme]
	# La roche reste dans une plage de clarté où les obstacles et les lanternes ressortent.
	var rock := colors[0]
	rock.v = clampf(rock.v, 0.36, 0.56)
	m_rock = Shapes.material(rock, 0.95)
	m_rock.vertex_color_use_as_albedo = true
	m_rock.cull_mode = BaseMaterial3D.CULL_DISABLED
	m_glitch = Shapes.material(Color.WHITE, 0.8, 0.35)
	m_glitch.vertex_color_use_as_albedo = true
	m_glitch.cull_mode = BaseMaterial3D.CULL_DISABLED
	m_floor = Shapes.material(colors[0].darkened(0.5), 1.0)
	m_wood = Shapes.material(info.wood, 0.85)
	m_dark = Shapes.material(Color("241a2c"), 0.7)
	m_iron = Shapes.material(Color("cfc8d6"), 0.3, 0.1, 0.7)
	m_rail = Shapes.material(Color("a9a2b6"), 0.6, 0.0, 0.45)
	m_accent = Shapes.material(colors[1].darkened(0.22), 0.35, 0.42)
	m_lamp = Shapes.material(info.lamp, 0.3, 2.2)
	m_hot = Shapes.material(Data.HOT, 0.4, 0.8)
	m_gold = Shapes.material(Data.GOLD, 0.4, 0.7)
	m_mint = Shapes.material(Data.MINT, 0.4, 0.8)
	m_violet = Shapes.material(VIOLET, 0.4, 0.8)
	m_white = Shapes.material(Color("f4f0ea"), 0.3)
	world = Node3D.new()
	add_child(world)
	_build_sky()
	_build_tunnel()
	_build_wagon()
	_build_swarms()
	_build_station()
	for key: String in ["rock", "gap1", "gap3", "beam3", "beam2_l", "beam2_r", "critter", "cart"]:
		pools[key] = [_make(key)]
	_build_hud()
	_process(0.0)


func _build_sky() -> void:
	var mist := colors[2]
	environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = mist
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = mist.lerp(Color("cfc8ff"), 0.6)
	environment.ambient_light_energy = 0.46
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.0
	environment.glow_enabled = true
	environment.glow_intensity = 0.5
	environment.glow_bloom = 0.03
	environment.glow_hdr_threshold = 1.15
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = mist.lightened(0.06)
	environment.fog_depth_begin = 16.0
	environment.fog_depth_end = VIEW - 4.0
	environment.fog_depth_curve = 1.1
	environment.fog_sky_affect = 0.0
	environment.ssao_enabled = true
	environment.ssao_radius = 1.2
	environment.ssao_intensity = 1.4
	var sky := WorldEnvironment.new()
	sky.environment = environment
	add_child(sky)
	camera = Camera3D.new()
	camera.fov = 62.0
	camera.near = 0.1
	camera.far = 400.0
	camera.position = Vector3(0, 2.55, 4.7)
	add_child(camera)
	camera.make_current()
	for i in range(6):
		var light := OmniLight3D.new()
		light.light_color = THEMES[theme].lamp
		light.omni_range = 15.0
		light.omni_attenuation = 1.1
		light.light_energy = 2.1
		world.add_child(light)
		lights.append(light)
	if theme == "vide":
		_build_stars()


func _build_stars() -> void:
	stars = Node3D.new()
	world.add_child(stars)
	var glow := Shapes.material(Color.WHITE, 0.5, 2.5)
	glow.vertex_color_use_as_albedo = true
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.disable_fog = true
	var dot := SphereMesh.new()
	dot.radius = 0.5
	dot.height = 1.0
	dot.radial_segments = 6
	dot.rings = 3
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = dot
	multi.instance_count = 320
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	for i in range(multi.instance_count):
		var way := Vector3(random.randfn(), random.randfn() * 0.8, random.randfn()).normalized()
		var size := random.randf_range(0.5, 1.7)
		multi.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), way * random.randf_range(150.0, 210.0)))
		multi.set_instance_color(i, Color.WHITE.lerp(colors[1], random.randf() * 0.6))
	var field := MultiMeshInstance3D.new()
	field.multimesh = multi
	field.material_override = glow
	field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stars.add_child(field)
	for planet: Array in [[Vector3(-95, 46, -150), 26.0, Color("ff8fc4")], [Vector3(120, -30, -110), 13.0, Color("8ff0d2")], [Vector3(60, 70, 120), 18.0, Color("ffcf6b")]]:
		var surface := Shapes.material(planet[2], 0.9, 0.35)
		surface.disable_fog = true
		var globe := Shapes.ball(stars, planet[1], planet[0], surface)
		var ring := TorusMesh.new()
		ring.inner_radius = planet[1] * 1.35
		ring.outer_radius = planet[1] * 1.8
		var band := Shapes.material(Color(planet[2]).lightened(0.4), 0.6, 0.5)
		band.disable_fog = true
		var halo := Shapes.piece(globe, ring, Vector3.ZERO, band)
		halo.scale.y = 0.04
		halo.rotation = Vector3(0.5, 0.0, 0.3)
	var sun := DirectionalLight3D.new()
	sun.light_color = colors[1].lightened(0.5)
	sun.light_energy = 0.35
	sun.rotation_degrees = Vector3(-30, 40, 0)
	add_child(sun)


func _gem(seed_number: int, radius: float) -> ArrayMesh:
	var key := "%d/%.2f" % [seed_number, radius]
	if not _gems.has(key):
		_gems[key] = Shapes.gem_mesh(seed_number, radius)
	return _gems[key]


## Un tronçon de galerie taillé à la serpe. Les deux bouts ont la même coupe : ils se raccordent tous.
## "style" : 0 roche, 1 damier du niveau pas fini.
func _shell_mesh(seed_number: int, style: int) -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = seed_number
	var rings := 4
	var grid: Array = []
	for j in range(rings + 1):
		var row: Array[Vector3] = []
		var rough := 0.0 if j == 0 or j == rings else 1.0
		for i in range(PROFILE.size()):
			var point := PROFILE[i]
			var grow := 1.0 + random.randf_range(-0.05, 0.1) * rough
			var floor_point := i == 0 or i == PROFILE.size() - 1
			row.append(Vector3(point.x * grow, point.y * (1.0 if floor_point else grow), -SEG * j / rings + random.randf_range(-0.45, 0.45) * rough))
		grid.append(row)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(rings):
		for i in range(PROFILE.size() - 1):
			var a: Vector3 = grid[j][i]
			var b: Vector3 = grid[j][i + 1]
			var c: Vector3 = grid[j + 1][i + 1]
			var e: Vector3 = grid[j + 1][i]
			if style == 1:
				var tint := Color("ff00dc") if (i + j) % 2 == 0 else Color("0c0c0c")
				_face(tool, a, b, c, tint)
				_face(tool, a, c, e, tint)
			else:
				var shade := random.randf_range(0.7, 1.08)
				_face(tool, a, b, c, Color(shade, shade, shade))
				shade = random.randf_range(0.7, 1.08)
				_face(tool, a, c, e, Color(shade, shade, shade))
	return tool.commit()


func _face(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	var middle := (a + b + c) / 3.0
	var inward := Vector3(-middle.x, 2.2 - middle.y, 0.0)
	var normal := (c - a).cross(b - a)
	var corners := [a, b, c]
	if normal.dot(inward) < 0.0:
		normal = -normal
		corners = [a, c, b]
	normal = normal.normalized()
	for corner: Vector3 in corners:
		tool.set_color(tint)
		tool.set_normal(normal)
		tool.add_vertex(corner)


func _build_tunnel() -> void:
	for i in range(3):
		shells.append(_shell_mesh(seed_value * 13 + i, 0))
	shells.append(_shell_mesh(7, 1))
	var plank := BoxMesh.new()
	plank.size = Vector3(4.9, 0.09, 0.3)
	var sleepers := MultiMesh.new()
	sleepers.transform_format = MultiMesh.TRANSFORM_3D
	sleepers.mesh = plank
	sleepers.instance_count = 6
	for i in range(6):
		sleepers.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0, 0.045, -0.5 - i)))
	var bar := BoxMesh.new()
	bar.size = Vector3(0.09, 0.13, SEG + 0.12)
	var rails := MultiMesh.new()
	rails.transform_format = MultiMesh.TRANSFORM_3D
	rails.mesh = bar
	rails.instance_count = 6
	for i in range(6):
		rails.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3((i / 2 - 1) * LANE + (-0.42 if i % 2 == 0 else 0.42), 0.15, -SEG * 0.5)))
	var sleeper_wood := Shapes.material(Color(THEMES[theme].wood).darkened(0.3), 0.9)
	var kinds: Array = THEMES[theme].decor
	for i in range(SEGMENTS):
		var piece := Piece.new()
		piece.node = Node3D.new()
		world.add_child(piece.node)
		piece.shell = Shapes.piece(piece.node, shells[0], Vector3.ZERO, m_rock)
		Shapes.box(piece.node, Vector3(8.6, 0.4, SEG + 0.12), Vector3(0, -0.2, -SEG * 0.5), m_floor)
		for pair: Array in [[sleepers, sleeper_wood], [rails, m_rail]]:
			var track := MultiMeshInstance3D.new()
			track.multimesh = pair[0]
			track.material_override = pair[1]
			piece.node.add_child(track)
		# L'étai : deux poteaux, un linteau, deux jambes de force, et le rail des panneaux au plafond.
		for side: float in [-1.0, 1.0]:
			Shapes.box(piece.node, Vector3(0.3, 4.3, 0.3), Vector3(side * 3.35, 2.15, 0), m_wood)
			var brace := Shapes.box(piece.node, Vector3(0.16, 1.1, 0.16), Vector3(side * 3.0, 3.9, 0), m_wood)
			brace.rotation.z = side * 0.8
		Shapes.box(piece.node, Vector3(7.0, 0.3, 0.32), Vector3(0, 4.42, 0), m_wood)
		Shapes.box(piece.node, Vector3(0.08, 0.08, SEG + 0.1), Vector3(0, 4.72, -SEG * 0.5), m_dark)
		piece.lantern = Node3D.new()
		piece.lantern.position = Vector3(2.5, 0, -0.05)
		piece.node.add_child(piece.lantern)
		Shapes.box(piece.lantern, Vector3(0.04, 0.7, 0.04), Vector3(0, 3.92, 0), m_dark)
		Shapes.box(piece.lantern, Vector3(0.3, 0.06, 0.3), Vector3(0, 3.58, 0), m_dark)
		Shapes.ball(piece.lantern, 0.17, Vector3(0, 3.4, 0), m_lamp)
		for kind: String in kinds:
			var decor := _decor(kind)
			decor.visible = false
			piece.node.add_child(decor)
			piece.decor.append(decor)
		pieces.append(piece)


func _lantern_x(k: int) -> float:
	return 2.5 if posmod(k, 4) == 0 else -2.5


## Habille un tronçon selon son numéro : le même numéro donne toujours le même décor.
func _dress(piece: Piece, k: int) -> void:
	piece.index = k
	var h := absi(hash(k * 92821 + seed_value * 31))
	var at := k * SEG
	var calm := at < 12.0 or at > stop_at - 42.0
	var open := theme == "vide" and not calm and posmod(k, 9) >= 6
	var glitch := theme == "bug" and h % 5 == 0
	piece.shell.visible = not open
	piece.shell.mesh = shells[3] if glitch else shells[h % 3]
	piece.shell.material_override = m_glitch if glitch else m_rock
	piece.lantern.visible = posmod(k, 2) == 0
	piece.lantern.position.x = _lantern_x(k)
	var pick := (h >> 3) % (piece.decor.size() + 1)
	for i in range(piece.decor.size()):
		piece.decor[i].visible = i == pick and not calm
	if pick < piece.decor.size():
		var node := piece.decor[pick]
		var side := -1.0 if (h >> 7) % 2 == 0 else 1.0
		if node.get_meta("top", false):
			node.position = Vector3(0, 0, -SEG * 0.5)
		else:
			node.position = Vector3(side * 3.25, 0, -SEG * 0.5)
			node.rotation.y = 0.0 if side < 0.0 else PI


## Décor de bord de voie. Construit côté gauche : x positif vers la voie (0,8 au plus), négatif vers le mur.
## Ceux marqués "top" pendent du plafond, au milieu.
func _decor(kind: String) -> Node3D:
	var node := Node3D.new()
	var accent := colors[1]
	match kind:
		"caisses":
			var crate := Shapes.material(Color(THEMES[theme].wood).lightened(0.18), 0.9)
			for spot: Vector3 in [Vector3(-0.1, 0.4, 0.6), Vector3(-0.05, 0.4, -0.45), Vector3(-0.12, 1.2, 0.1)]:
				var box := Shapes.box(node, Vector3(0.8, 0.8, 0.8), spot, crate)
				box.rotation.y = spot.z * 0.5
				Shapes.box(box, Vector3(0.84, 0.1, 0.84), Vector3.ZERO, m_dark)
			var handle := Shapes.box(node, Vector3(0.07, 1.5, 0.07), Vector3(0.3, 0.72, -1.4), crate)
			handle.rotation.z = -0.3
			Shapes.box(handle, Vector3(0.7, 0.09, 0.09), Vector3(0, 0.72, 0), m_iron)
		"cristaux":
			for i in range(5):
				var crystal := Shapes.piece(node, _gem(40 + i, 0.3 + 0.07 * i), Vector3(-0.35 + 0.1 * i, 0.4 + i * 0.5, (i % 3 - 1) * 0.8), m_accent)
				crystal.scale.y = 1.7
				crystal.rotation.z = 0.5 - i * 0.15
		"echafaud":
			for x: float in [-0.35, 0.45]:
				for z: float in [-1.1, 1.1]:
					Shapes.box(node, Vector3(0.1, 2.5, 0.1), Vector3(x, 1.25, z), m_wood)
			Shapes.box(node, Vector3(1.0, 0.08, 2.5), Vector3(0.05, 1.5, 0), m_wood)
			Shapes.box(node, Vector3(1.0, 0.08, 2.5), Vector3(0.05, 2.5, 0), m_wood)
			var bucket := CylinderMesh.new()
			bucket.top_radius = 0.24
			bucket.bottom_radius = 0.18
			bucket.height = 0.4
			Shapes.piece(node, bucket, Vector3(0.1, 1.76, 0.5), m_iron)
			Shapes.piece(node, _gem(3, 0.2), Vector3(0.1, 1.98, 0.5), m_accent)
		"tuyau":
			var pipe_metal := Shapes.material(Color("7d8a6a"), 0.45, 0.0, 0.6)
			var pipe := CylinderMesh.new()
			pipe.top_radius = 0.34
			pipe.bottom_radius = 0.34
			pipe.height = SEG
			var long := Shapes.piece(node, pipe, Vector3(-0.2, 2.9, 0), pipe_metal)
			long.rotation.x = PI / 2.0
			var ring := CylinderMesh.new()
			ring.top_radius = 0.44
			ring.bottom_radius = 0.44
			ring.height = 0.16
			for z: float in [-2.0, 0.0, 2.0]:
				var flange := Shapes.piece(node, ring, Vector3(-0.2, 2.9, z), pipe_metal)
				flange.rotation.x = PI / 2.0
			var down := CylinderMesh.new()
			down.top_radius = 0.2
			down.bottom_radius = 0.2
			down.height = 2.7
			Shapes.piece(node, down, Vector3(-0.2, 1.45, 1.0), pipe_metal)
			var wheel := TorusMesh.new()
			wheel.inner_radius = 0.16
			wheel.outer_radius = 0.24
			var valve := Shapes.piece(node, wheel, Vector3(0.08, 1.5, 1.0), m_hot)
			valve.rotation.z = PI / 2.0
			Shapes.ball(node, 0.1, Vector3(-0.2, 2.42, -1.0), m_accent, 0.3)
		"cuvette":
			# Une cuvette, parce que tout finit ici. L'eau brille, ne demande pas pourquoi.
			var seat := Node3D.new()
			seat.scale = Vector3.ONE * 1.7
			seat.rotation.y = PI / 2.0
			node.add_child(seat)
			var foot := CylinderMesh.new()
			foot.top_radius = 0.17
			foot.bottom_radius = 0.2
			foot.height = 0.34
			Shapes.piece(seat, foot, Vector3(0, 0.17, 0), m_white)
			var bowl := Shapes.ball(seat, 0.27, Vector3(0, 0.42, 0.04), m_white)
			bowl.scale = Vector3(1.0, 0.7, 1.25)
			var rim := TorusMesh.new()
			rim.inner_radius = 0.17
			rim.outer_radius = 0.27
			var lid := Shapes.piece(seat, rim, Vector3(0, 0.56, 0.05), m_white)
			lid.scale = Vector3(1.0, 0.5, 1.25)
			var water := CylinderMesh.new()
			water.top_radius = 0.17
			water.bottom_radius = 0.17
			water.height = 0.03
			Shapes.piece(seat, water, Vector3(0, 0.57, 0.05), m_accent)
			Shapes.box(seat, Vector3(0.5, 0.48, 0.18), Vector3(0, 0.8, -0.3), m_white)
			var cover := Shapes.box(seat, Vector3(0.44, 0.5, 0.04), Vector3(0, 0.82, -0.17), m_white)
			cover.rotation.x = -0.15
			Shapes.ball(seat, 0.04, Vector3(0.18, 1.07, -0.3), m_iron)
		"cascade":
			var mouth := CylinderMesh.new()
			mouth.top_radius = 0.5
			mouth.bottom_radius = 0.5
			mouth.height = 0.9
			var spout := Shapes.piece(node, mouth, Vector3(-0.3, 2.5, 0), Shapes.material(Color("6a705c"), 0.6, 0.0, 0.5))
			spout.rotation.z = PI / 2.0
			Shapes.box(node, Vector3(0.14, 2.3, 0.6), Vector3(0.12, 1.25, 0), m_accent)
			var pool := CylinderMesh.new()
			pool.top_radius = 0.75
			pool.bottom_radius = 0.75
			pool.height = 0.04
			Shapes.piece(node, pool, Vector3(0.05, 0.03, 0), m_accent)
		"coulee":
			var lava := Shapes.material(Color("ff7a2a"), 0.5, 2.6)
			var flow := Shapes.box(node, Vector3(0.2, 3.6, 1.3), Vector3(-0.42, 1.8, 0), lava)
			flow.rotation.z = -0.07
			var pool := CylinderMesh.new()
			pool.top_radius = 0.75
			pool.bottom_radius = 0.75
			pool.height = 0.05
			Shapes.piece(node, pool, Vector3(0.0, 0.03, 0), lava)
			for i in range(3):
				Shapes.piece(node, _gem(60 + i, 0.3), Vector3(0.45 - i * 0.3, 0.2, 0.9 - i * 0.85), m_dark)
		"fissures":
			var ember := Shapes.material(Color("ffb04a"), 0.5, 3.0)
			for i in range(6):
				var crack := Shapes.box(node, Vector3(0.06, 0.7 + 0.2 * (i % 3), 0.07), Vector3(-0.5, 0.7 + i * 0.5, (i % 3 - 1) * 0.5 + i * 0.1 - 0.3), ember)
				crack.rotation.x = 0.8 if i % 2 == 0 else -0.7
		"chaudron":
			var pot := CylinderMesh.new()
			pot.top_radius = 0.7
			pot.bottom_radius = 0.5
			pot.height = 0.9
			Shapes.piece(node, pot, Vector3(0, 0.6, 0), m_dark)
			var soup := CylinderMesh.new()
			soup.top_radius = 0.62
			soup.bottom_radius = 0.62
			soup.height = 0.04
			Shapes.piece(node, soup, Vector3(0, 1.05, 0), Shapes.material(Color("ff8a2a"), 0.5, 2.8))
			for i in range(3):
				Shapes.box(node, Vector3(0.1, 0.3, 0.1), Vector3(cos(i * TAU / 3.0) * 0.4, 0.15, sin(i * TAU / 3.0) * 0.4), m_dark)
			Shapes.ball(node, 0.12, Vector3(0.2, 1.2, 0.1), Shapes.material(Color("ffd27a"), 0.4, 3.0))
		"stalactites":
			node.set_meta("top", true)
			var ice := _ice()
			for i in range(8):
				var cone := CylinderMesh.new()
				cone.top_radius = 0.14 + 0.03 * (i % 3)
				cone.bottom_radius = 0.0
				cone.height = 0.7 + 0.22 * (i % 4)
				cone.radial_segments = 6
				Shapes.piece(node, cone, Vector3((i - 3.5) * 0.72, 4.8 - cone.height * 0.5, (i * 37 % 11 - 5) * 0.45), ice)
		"glacon":
			# Kévin a léché le rail. On le dégèlera au printemps.
			var block := Shapes.material(Color(accent, 0.42), 0.05, 0.25)
			block.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			var cube := Shapes.box(node, Vector3(1.0, 1.7, 1.0), Vector3(0, 0.85, 0), block)
			cube.rotation.y = 0.3
			Shapes.pill(node, 0.2, 0.75, Vector3(0, 0.6, 0), Shapes.material(Color("2b8a8f")))
			Shapes.ball(node, 0.2, Vector3(0, 1.08, 0), Shapes.material(Color("ffd2b0"), 0.7))
			Shapes.ball(node, 0.23, Vector3(0, 1.2, 0), Shapes.material(Data.GOLD, 0.4), 0.26)
		"eclats":
			var ice := _ice()
			for i in range(5):
				var shard := Shapes.piece(node, _gem(80 + i, 0.3), Vector3(-0.3 + 0.12 * i, 0.5 + 0.1 * (i % 2), (i - 2) * 0.55), ice)
				shard.scale = Vector3(0.8, 2.2 + 0.5 * (i % 3), 0.8)
				shard.rotation.z = 0.25 - 0.12 * i
		"champignon":
			var stem := CylinderMesh.new()
			stem.top_radius = 0.2
			stem.bottom_radius = 0.32
			stem.height = 2.7
			Shapes.piece(node, stem, Vector3(-0.1, 1.35, 0), Shapes.material(Color("f2e6d0"), 0.8))
			var cap := SphereMesh.new()
			cap.radius = 1.05
			cap.height = 0.85
			cap.is_hemisphere = true
			Shapes.piece(node, cap, Vector3(-0.1, 2.65, 0), Shapes.material(accent, 0.5, 0.45))
			for i in range(7):
				var angle := i * TAU / 7.0
				Shapes.ball(node, 0.13, Vector3(-0.1 + cos(angle) * 0.62, 3.2 - 0.12 * (i % 2), sin(angle) * 0.62), Shapes.material(Color("fff6e0"), 0.4, 1.8))
		"champis":
			for i in range(6):
				var at := Vector3(-0.35 + 0.16 * i, 0.0, (i * 5 % 7 - 3) * 0.4)
				var tall := 0.35 + 0.14 * (i % 3)
				Shapes.box(node, Vector3(0.08, tall, 0.08), at + Vector3(0, tall * 0.5, 0), Shapes.material(Color("f2e6d0")))
				Shapes.ball(node, 0.2 + 0.04 * (i % 2), at + Vector3(0, tall, 0), m_accent if i % 2 == 0 else m_mint, 0.22)
		"lianes":
			node.set_meta("top", true)
			var leaf := Shapes.material(Color("4fa860"), 0.8)
			for i in range(9):
				var tall := 0.7 + 0.2 * (i % 4)
				var at := Vector3((i - 4.0) * 0.7, 4.85 - tall * 0.5, (i * 31 % 9 - 4) * 0.5)
				Shapes.box(node, Vector3(0.06, tall, 0.06), at, leaf)
				Shapes.ball(node, 0.1, at - Vector3(0, tall * 0.5, 0), m_accent)
		"damier":
			var spin := Node3D.new()
			spin.position = Vector3(0.1, 1.9, 0)
			node.add_child(spin)
			_checker(spin, 0.5)
			spinners.append(spin)
		"panneau":
			var board := Node3D.new()
			board.position = Vector3(-0.3, 1.9, 0)
			board.rotation = Vector3(0.2, PI / 2.0 - 0.5, 0.25)
			node.add_child(board)
			for i in range(12):
				Shapes.box(board, Vector3(0.6, 0.6, 0.06), Vector3((i % 4 - 1.5) * 0.6, (i / 4 - 1) * 0.6, 0), Shapes.material(Color("ff00dc"), 0.9, 0.6) if (i % 4 + i / 4) % 2 == 0 else m_dark)
			var word := _label(board, "missing_wall.png", 54, Color.WHITE)
			word.position.z = 0.05
		"bloc":
			var big := Node3D.new()
			big.position = Vector3(-0.2, 0.35, 0.3)
			big.rotation = Vector3(0.3, 0.5, 0.2)
			node.add_child(big)
			_checker(big, 0.75)
			var todo := _label(node, "TODO", 90, Color("ff8af0"))
			todo.position = Vector3(0.1, 2.6, 0)
			todo.rotation.y = PI / 2.0
		"rochers":
			for i in range(5):
				var rock := Shapes.piece(node, _gem(90 + i, 0.25 + 0.12 * (i % 3)), Vector3(-2.4 + i * 0.65, 0.9 + (i * 7 % 5) * 0.6, (i - 2) * 1.0), Shapes.material(colors[0].lightened(0.2), 0.8, 0.12))
				spinners.append(rock)
		"satellite":
			var craft := Node3D.new()
			craft.position = Vector3(-0.2, 3.1, 0)
			craft.rotation = Vector3(0.3, 0.4, 0.2)
			node.add_child(craft)
			Shapes.box(craft, Vector3(0.5, 0.5, 0.7), Vector3.ZERO, m_iron)
			for side: float in [-1.0, 1.0]:
				Shapes.box(craft, Vector3(0.9, 0.04, 0.5), Vector3(side * 0.75, 0, 0), Shapes.material(Color("3a6aff"), 0.3, 0.8))
			Shapes.ball(craft, 0.08, Vector3(0, 0.3, 0.2), m_hot)
			spinners.append(craft)
		"neons":
			node.set_meta("top", true)
			var tube := Shapes.material(Color("eafff6"), 0.3, 3.0)
			for x: float in [-1.5, 1.5]:
				Shapes.box(node, Vector3(0.5, 0.08, 3.4), Vector3(x, 4.62, 0), m_dark)
				Shapes.box(node, Vector3(0.12, 0.08, 3.1), Vector3(x - 0.12, 4.55, 0), tube)
				Shapes.box(node, Vector3(0.12, 0.08, 3.1), Vector3(x + 0.12, 4.55, 0), tube)
		"photocopieuse":
			var grey := Shapes.material(Color("d5d8de"), 0.5)
			var machine := Node3D.new()
			machine.scale = Vector3.ONE * 1.3
			machine.rotation.y = PI / 2.0
			node.add_child(machine)
			Shapes.box(machine, Vector3(1.0, 0.85, 0.7), Vector3(0, 0.43, 0), grey)
			var lid := Shapes.box(machine, Vector3(1.0, 0.07, 0.7), Vector3(0, 1.02, -0.12), grey)
			lid.rotation.x = 0.45
			Shapes.box(machine, Vector3(0.84, 0.03, 0.1), Vector3(0, 0.87, 0.1), m_mint)
			Shapes.box(machine, Vector3(0.25, 0.1, 0.12), Vector3(0.3, 0.9, 0.3), m_dark)
			Shapes.ball(machine, 0.03, Vector3(0.36, 0.96, 0.32), m_hot)
			Shapes.box(machine, Vector3(0.5, 0.04, 0.4), Vector3(-0.72, 0.6, 0), grey)
			for i in range(4):
				var sheet := Shapes.box(machine, Vector3(0.21, 0.004, 0.3), Vector3(-0.72 - 0.2 * i, 0.66 + 0.25 * i, 0.1 * (i % 2)), m_white)
				sheet.rotation = Vector3(0.3 * i, 0.4 * i, 0.5 * i)
		"fontaine":
			Shapes.box(node, Vector3(0.08, 1.6, 2.6), Vector3(-0.45, 0.8, 0), Shapes.material(Color("5a6f96"), 0.9))
			Shapes.box(node, Vector3(0.42, 1.0, 0.42), Vector3(0, 0.5, 0.6), m_white)
			var bottle := CylinderMesh.new()
			bottle.top_radius = 0.17
			bottle.bottom_radius = 0.19
			bottle.height = 0.5
			Shapes.piece(node, bottle, Vector3(0, 1.25, 0.6), Shapes.material(Color("7ac8ff"), 0.1, 0.7))
			var pot := CylinderMesh.new()
			pot.top_radius = 0.24
			pot.bottom_radius = 0.18
			pot.height = 0.4
			Shapes.piece(node, pot, Vector3(0.05, 0.2, -0.7), Shapes.material(Color("b8683a")))
			for i in range(5):
				var leaf := Shapes.box(node, Vector3(0.1, 0.8, 0.03), Vector3(0.05, 0.75, -0.7), Shapes.material(Color("4fa860")))
				leaf.rotation = Vector3(0.5 * cos(i * 1.26), i * 1.26, 0.5 * sin(i * 1.26))
	return node


func _ice() -> StandardMaterial3D:
	var ice := Shapes.material(colors[1], 0.08, 0.55)
	ice.rim_enabled = true
	ice.rim = 0.8
	return ice


## Le cube magenta et noir des textures manquantes.
func _checker(parent: Node3D, edge: float) -> void:
	var pink := Shapes.material(Color("ff00dc"), 0.9, 0.7)
	var black := Shapes.material(Color("0a0a0a"), 0.9)
	for k in range(8):
		var odd := (k % 2 + (k >> 1) % 2 + (k >> 2) % 2) % 2 == 0
		Shapes.box(parent, Vector3.ONE * edge, Vector3((k % 2) - 0.5, ((k >> 1) % 2) - 0.5, ((k >> 2) % 2) - 0.5) * edge, pink if odd else black)


func _label(parent: Node3D, text: String, size: int, color: Color) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = Ui.font()
	label.font_size = size
	label.pixel_size = 0.00575
	label.outline_size = 14
	label.outline_modulate = Data.NIGHT
	label.modulate = color
	parent.add_child(label)
	return label


## Couleur franche, sans ombre ni brume : ce qui doit se lire de loin.
## "over" > 0 : dessiné par-dessus tout (les flèches se voient même derrière un panneau ou Kévin).
func _hint(color: Color, alpha: float = 1.0, over: int = 0) -> StandardMaterial3D:
	var key := "%s/%.2f/%d" % [color.to_html(false), alpha, over]
	if not _hints.has(key):
		var surface := StandardMaterial3D.new()
		surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		surface.albedo_color = Color(color.r, color.g, color.b, alpha)
		surface.disable_fog = true
		if alpha < 1.0:
			surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if over > 0:
			surface.no_depth_test = true
			surface.render_priority = over
		_hints[key] = surface
	return _hints[key]


## Flèche au-dessus d'un obstacle : menthe = saute, or = baisse-toi, rouge = change de voie.
## Elle grossit avec la distance (voir _show_things) ; "fan" écarte les flèches jumelles.
func _arrow(parent: Node3D, color: Color, turn: float, at: Vector3, fan: float = 0.0) -> MeshInstance3D:
	var prism := PrismMesh.new()
	prism.size = Vector3(0.8, 0.72, 0.14)
	var arrow := Shapes.piece(parent, prism, at, _hint(color, 1.0, 2))
	arrow.rotation.z = turn
	arrow.set_meta("bob", at)
	arrow.set_meta("fan", fan)
	arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var edge := PrismMesh.new()
	edge.size = Vector3(1.0, 0.92, 0.1)
	var rim := Shapes.piece(arrow, edge, Vector3(0, -0.02, -0.03), _hint(Data.NIGHT, 1.0, 1))
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return arrow


## Pointillés au sol qui mènent à l'obstacle, de la couleur du geste à faire.
func _dashes(parent: Node3D, color: Color, x: float) -> void:
	for i in range(3):
		var dash := Shapes.box(parent, Vector3(0.6, 0.02, 1.15), Vector3(x, 0.115, 1.7 + i * 2.4), _hint(color, 0.8 - i * 0.2))
		dash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _tub(parent: Node3D, metal: Material, trim: Material) -> void:
	Shapes.box(parent, Vector3(1.16, 0.08, 1.5), Vector3(0, 0.42, 0), metal)
	for side: float in [-1.0, 1.0]:
		var wall := Shapes.box(parent, Vector3(0.08, 0.6, 1.5), Vector3(side * 0.6, 0.7, 0), metal)
		wall.rotation.z = side * -0.1
		Shapes.box(parent, Vector3(0.1, 0.07, 1.62), Vector3(side * 0.64, 1.02, 0), trim)
		Shapes.box(parent, Vector3(1.22, 0.6, 0.08), Vector3(0, 0.7, side * 0.75), metal)
		Shapes.box(parent, Vector3(1.36, 0.07, 0.1), Vector3(0, 1.02, side * 0.77), trim)
		Shapes.box(parent, Vector3(0.1, 0.12, 1.1), Vector3(side * 0.42, 0.33, 0), m_dark)


func _wheels(parent: Node3D, into: Array[Node3D]) -> void:
	var tire := CylinderMesh.new()
	tire.top_radius = 0.21
	tire.bottom_radius = 0.21
	tire.height = 0.1
	for x: float in [-0.42, 0.42]:
		for z: float in [-0.5, 0.5]:
			var wheel := Node3D.new()
			wheel.position = Vector3(x, 0.21, z)
			parent.add_child(wheel)
			var round := Shapes.piece(wheel, tire, Vector3.ZERO, m_dark)
			round.rotation.z = PI / 2.0
			Shapes.box(wheel, Vector3(0.12, 0.34, 0.06), Vector3.ZERO, m_iron)
			into.append(wheel)


func _build_wagon() -> void:
	cart = Node3D.new()
	world.add_child(cart)
	tub = Node3D.new()
	cart.add_child(tub)
	_tub(tub, Shapes.material(Color("6a5878"), 0.5, 0.0, 0.5), Shapes.material(Data.HOT, 0.4, 0.3))
	_wheels(tub, wheels)
	Shapes.ball(tub, 0.09, Vector3(0, 0.74, 0.8), m_hot)
	Shapes.ball(tub, 0.12, Vector3(0, 0.86, -0.8), m_lamp)
	var seat: GDScript = load("res://miner.gd")
	if seat != null and seat.can_instantiate():
		rider = seat.new()
	else:
		rider = _little_body(Color("2b8a8f"), Data.HOT)
	tub.add_child(rider)
	rider.rotation.y = PI
	rider.scale = Vector3.ONE * 1.2
	rider.position = Vector3(0, 1.03, -0.12)
	var home: GDScript = load("res://geode.gd")
	for i in range(passengers.size()):
		var guest: Node3D
		if Data.GEODES.has(passengers[i]) and home != null and home.can_instantiate():
			guest = home.new()
			guest.call("setup", passengers[i], Vector2i(i * 3, 1))
			var glow: Variant = guest.get("glow")
			if glow is OmniLight3D:
				glow.light_energy = 0.25
		else:
			guest = _stowaway(hash(passengers[i]))
		tub.add_child(guest)
		guest.position = Vector3(-0.3 if i == 0 else 0.3, 0.98, 0.44)
		guest.scale = Vector3.ONE * 0.74
		riders.append(guest)
	headlight = SpotLight3D.new()
	headlight.position = Vector3(0, 1.25, -0.9)
	headlight.rotation.x = -0.05
	headlight.spot_range = 55.0
	headlight.spot_angle = 36.0
	headlight.spot_attenuation = 0.6
	headlight.light_energy = 3.2
	headlight.light_color = Color("ffe9c4")
	cart.add_child(headlight)
	var fill := OmniLight3D.new()
	fill.position = Vector3(0, 2.4, 2.2)
	fill.omni_range = 7.0
	fill.light_energy = 0.9
	fill.light_color = Color("ffe9d8")
	cart.add_child(fill)


## Petit corps de rechange (et Kévin) : une gélule, une tête, un casque.
func _little_body(suit: Color, helmet: Color) -> Node3D:
	var body := Node3D.new()
	Shapes.pill(body, 0.19, 0.5, Vector3(0, -0.1, 0), Shapes.material(suit))
	Shapes.ball(body, 0.2, Vector3(0, 0.2, 0), Shapes.material(Color("ffd2b0"), 0.7))
	for x: float in [-0.075, 0.075]:
		Shapes.ball(body, 0.05, Vector3(x, 0.22, 0.17), m_white)
		Shapes.ball(body, 0.026, Vector3(x, 0.22, 0.21), m_dark)
	var dome := SphereMesh.new()
	dome.radius = 0.23
	dome.height = 0.23
	dome.is_hemisphere = true
	Shapes.piece(body, dome, Vector3(0, 0.27, 0), Shapes.material(helmet, 0.35))
	return body


## Passager inconnu au bataillon : une pierre à facettes, avec des yeux quand même.
func _stowaway(seed_number: int) -> Node3D:
	var stone := Node3D.new()
	Shapes.piece(stone, _gem(absi(seed_number) % 1000, 0.34), Vector3.ZERO, Shapes.material(Color("b9a99c"), 0.4, 0.1))
	for x: float in [-0.11, 0.11]:
		Shapes.ball(stone, 0.075, Vector3(x, 0.06, 0.28), m_white)
		Shapes.ball(stone, 0.04, Vector3(x, 0.06, 0.34), m_dark)
	return stone


func _swarm(mesh: Mesh, amount: int, surface: Material) -> MultiMesh:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = amount
	multi.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.material_override = surface
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-80, -80, -160), Vector3(160, 160, 200))
	world.add_child(node)
	return multi


func _build_swarms() -> void:
	nugget_mesh = _swarm(_gem(8, 0.2), NUGGETS, Shapes.material(Color("ffb82e"), 0.25, 0.6, 0.4))
	var streak := BoxMesh.new()
	streak.size = Vector3(0.04, 0.04, 0.28)
	spark_mesh = _swarm(streak, SPARKS, Shapes.material(Color("ffb04a"), 0.4, 2.2))
	var mote: Mesh
	if theme == "siege":
		var sheet := BoxMesh.new()
		sheet.size = Vector3(0.21, 0.01, 0.3)
		mote = sheet
	else:
		var grain := BoxMesh.new()
		grain.size = Vector3(0.022, 0.022, 0.5)
		mote = grain
	var dusty := Shapes.material(THEMES[theme].dust, 0.6, 0.4 if theme == "siege" else 0.9)
	mote_mesh = _swarm(mote, MOTES, dusty)
	var random := RandomNumberGenerator.new()
	random.seed = seed_value + 9
	for i in range(MOTES):
		var angle := random.randf_range(0.15, PI - 0.15)
		var reach := random.randf_range(2.6, 3.5)
		motes.append({ "d": random.randf_range(3.0, 90.0), "x": cos(angle) * reach, "y": 0.3 + sin(angle) * reach * 1.15, "r": random.randf() * TAU })


func _build_station() -> void:
	station = Node3D.new()
	world.add_child(station)
	var stone := Shapes.material(m_rock.albedo_color.lightened(0.12), 0.9)
	for side: float in [-1.0, 1.0]:
		Shapes.box(station, Vector3(1.4, 0.9, 40.0), Vector3(side * 3.2, 0.45, 8.0), stone)
		Shapes.box(station, Vector3(0.14, 0.05, 40.0), Vector3(side * 2.56, 0.92, 8.0), m_gold)
		for z: float in [16.0, 4.0, -8.0]:
			Shapes.box(station, Vector3(0.12, 2.3, 0.12), Vector3(side * 3.5, 2.05, z), m_dark)
			Shapes.ball(station, 0.22, Vector3(side * 3.5, 3.3, z), m_lamp)
	# Le heurtoir : après lui, il n'y a plus que le chapitre suivant.
	for i in range(8):
		Shapes.box(station, Vector3(0.66, 0.5, 0.4), Vector3((i - 3.5) * 0.66, 0.8, -2.6), m_hot if i % 2 == 0 else m_white)
	for x: float in [-2.2, 0.0, 2.2]:
		Shapes.box(station, Vector3(0.3, 1.0, 0.5), Vector3(x, 0.5, -2.9), m_dark)
	Shapes.box(station, Vector3(6.8, 1.9, 0.16), Vector3(0, 3.3, -6.0), m_dark)
	Shapes.box(station, Vector3(7.0, 0.14, 0.2), Vector3(0, 4.28, -6.0), m_gold)
	Shapes.box(station, Vector3(7.0, 0.14, 0.2), Vector3(0, 2.32, -6.0), m_gold)
	var title := _label(station, "TERMINUS", 190, Data.GOLD)
	title.font = Ui.font(true)
	title.position = Vector3(0, 3.5, -5.9)
	var under := _label(station, TERMINUS[absi(seed_value) % TERMINUS.size()], 44, Data.INK)
	under.position = Vector3(0, 2.66, -5.9)
	for i in range(16):
		var bulb := Shapes.material(Data.GOLD, 0.3, 1.4)
		bulbs.append(bulb)
		var top := i < 8
		Shapes.ball(station, 0.1, Vector3((i % 8 - 3.5) * 0.92, 4.42 if top else 2.18, -5.88), bulb)
	for side: float in [-1.0, 1.0]:
		var board := Shapes.box(station, Vector3(0.1, 0.8, 1.9), Vector3(side * 3.75, 2.0, 6.0), m_wood)
		board.rotation.y = side * 0.25
		var note := _label(station, "Buvette (fermée)" if side < 0.0 else "Objets trouvés : 1 Kévin", 44, Data.INK)
		note.position = Vector3(side * 3.68, 2.0, 6.0)
		note.rotation.y = -side * (PI / 2.0 - 0.25)
		for i in range(2):
			var waiting := _stowaway(i + int(side) * 7 + 20)
			waiting.position = Vector3(side * 3.2, 1.2, -1.4 - i * 2.6)
			waiting.rotation.y = -side * 0.9
			station.add_child(waiting)
	for z: float in [10.0, -3.0]:
		var glow := OmniLight3D.new()
		glow.position = Vector3(0, 3.6, z)
		glow.omni_range = 17.0
		glow.light_energy = 1.5
		glow.light_color = Color("ffe6b8")
		station.add_child(glow)


## Fabrique l'image d'un obstacle. Tout est centré sur sa voie, à sa distance, vers -Z.
func _make(key: String) -> Node3D:
	var node := Node3D.new()
	node.visible = false
	world.add_child(node)
	match key:
		"rock":
			# Un éboulis de la teinte opposée à celle des murs, derrière une barrière rouge et blanche.
			var stone := Shapes.material(Color.from_hsv(fposmod(colors[0].h + 0.5, 1.0), 0.5, 0.5), 0.85)
			stone.rim_enabled = true
			stone.rim = 0.6
			var spots := [Vector3(0, 0.5, 0), Vector3(-0.42, 0.36, 0.14), Vector3(0.42, 0.4, -0.05), Vector3(0.06, 1.12, 0), Vector3(-0.2, 1.56, 0.05)]
			var sizes := [0.62, 0.44, 0.48, 0.5, 0.32]
			for i in range(spots.size()):
				Shapes.piece(node, _gem(20 + i, sizes[i]), spots[i], stone)
			for row in range(2):
				for i in range(4):
					Shapes.box(node, Vector3(0.35, 0.24, 0.07), Vector3((i - 1.5) * 0.35, 1.0 - row * 0.46, 0.7), _hint(Data.HOT) if (i + row) % 2 == 0 else m_white)
			for x: float in [-0.66, 0.66]:
				Shapes.box(node, Vector3(0.08, 1.16, 0.08), Vector3(x, 0.58, 0.7), m_dark)
			Shapes.ball(node, 0.15, Vector3(0, 1.98, 0.05), _hint(Data.HOT))
			_arrow(node, Data.HOT, PI / 2.0, Vector3(0, 2.55, 0), -0.48)
			_arrow(node, Data.HOT, -PI / 2.0, Vector3(0, 2.55, 0), 0.48)
			_dashes(node, Data.HOT, 0.0)
		"gap1", "gap3":
			var wide := 1.46 if key == "gap1" else 8.4
			var pit := StandardMaterial3D.new()
			pit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			pit.albedo_color = Color(0.015, 0.008, 0.02)
			var stretch := Node3D.new()
			stretch.name = "stretch"
			node.add_child(stretch)
			Shapes.box(stretch, Vector3(wide, 0.06, 1.0), Vector3(0, 0.215, -0.5), pit)
			# Le trou se lit à son cadre : un liseré menthe tout autour du noir.
			for side: float in [-1.0, 1.0]:
				Shapes.box(stretch, Vector3(0.14, 0.09, 1.0), Vector3(side * (wide * 0.5 + 0.07), 0.25, -0.5), _hint(Data.MINT))
			Shapes.box(node, Vector3(wide + 0.28, 0.12, 0.24), Vector3(0, 0.27, 0.07), _hint(Data.MINT))
			var far := Shapes.box(node, Vector3(wide + 0.28, 0.12, 0.24), Vector3(0, 0.27, -1.0), _hint(Data.MINT))
			far.name = "far"
			for l: int in ([0] if key == "gap1" else [-1, 0, 1]):
				for x: float in [-0.42, 0.42]:
					var stub := Shapes.box(node, Vector3(0.09, 0.13, 0.9), Vector3(l * LANE + x, 0.42, 0.2), m_iron)
					stub.rotation.x = 0.75 if x < 0.0 else 0.5
				_arrow(node, Data.MINT, 0.0, Vector3(l * LANE, 1.9, 0.0))
				_dashes(node, Data.MINT, l * LANE)
		"beam3", "beam2_l", "beam2_r":
			# La poutre à deux voies sort du mur et s'arrête sur un poteau, entre le milieu et la voie libre.
			var way := -1.0 if key == "beam2_l" else 1.0
			var wide := 8.1 if key == "beam3" else 4.65
			var center := 0.0 if key == "beam3" else way * 1.575
			var count := roundi(wide / 0.58)
			for i in range(count):
				Shapes.box(node, Vector3(wide / count + 0.01, 0.46, 0.46), Vector3(center - wide * 0.5 + (i + 0.5) * wide / count, 1.58, 0), _hint(Data.GOLD) if i % 2 == 0 else m_dark)
			for x: float in ([-3.2, 3.2] if key == "beam3" else [way * 3.75, way * -0.65]):
				Shapes.box(node, Vector3(0.07, 3.1, 0.07), Vector3(x, 3.36, 0), m_dark)
			if key != "beam3":
				Shapes.box(node, Vector3(0.16, 1.5, 0.16), Vector3(way * -0.75, 0.75, 0), m_wood)
			for x: float in ([-LANE, 0.0, LANE] if key == "beam3" else [way * LANE, 0.0]):
				_arrow(node, Data.GOLD, PI, Vector3(x, 2.4, 0))
				_dashes(node, Data.GOLD, x)
		"critter":
			var fur := Shapes.material(Color("b05fd0"), 0.35, 0.35)
			var body := Node3D.new()
			body.name = "body"
			body.scale = Vector3.ONE * 1.35
			node.add_child(body)
			Shapes.ball(body, 0.38, Vector3(0, 0.42, 0), fur, 0.66)
			for x: float in [-0.2, 0.2]:
				Shapes.ball(body, 0.12, Vector3(x, 0.78, 0), fur, 0.34)
				Shapes.ball(body, 0.12, Vector3(x * 0.75, 0.52, 0.3), Shapes.material(Color.WHITE, 0.3, 0.9))
				Shapes.ball(body, 0.06, Vector3(x * 0.7, 0.52, 0.39), m_dark)
			for i in range(4):
				Shapes.box(body, Vector3(0.07, 0.11, 0.04), Vector3((i - 1.5) * 0.09, 0.27, 0.33), m_white)
			_arrow(node, Data.MINT, 0.0, Vector3(0, 2.0, 0))
			_dashes(node, Data.MINT, 0.0)
		"cart":
			var rust := Shapes.material(Color("2fa39a"), 0.6, 0.0, 0.2)
			_tub(node, rust, Shapes.material(Data.GOLD, 0.5, 0.2))
			var spin: Array[Node3D] = []
			_wheels(node, spin)
			for x: float in [-0.45, 0.45]:
				Shapes.ball(node, 0.14, Vector3(x, 0.78, 0.8), _hint(Data.HOT))
			var kevin := _little_body(Color("8f6ad8"), Data.GOLD)
			kevin.name = "kevin"
			kevin.scale = Vector3.ONE * 1.2
			kevin.position = Vector3(0, 1.05, 0)
			node.add_child(kevin)
			var tag := _label(node, "KÉVIN", 60, Data.INK)
			tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			tag.position = Vector3(0, 2.0, 0)
			_arrow(node, Data.HOT, PI / 2.0, Vector3(0, 2.75, 0), -0.48)
			_arrow(node, Data.HOT, -PI / 2.0, Vector3(0, 2.75, 0), 0.48)
			_dashes(node, Data.HOT, 0.0)
		"switch_l", "switch_r":
			var way := -1.0 if key == "switch_l" else 1.0
			for x: float in [-0.42, 0.42]:
				var rail := Shapes.box(node, Vector3(0.12, 0.17, 4.3), Vector3(way * 0.75 + x, 0.2, -2.0), _hint(VIOLET))
				rail.rotation.y = -way * atan2(LANE, 4.0)
			Shapes.box(node, Vector3(0.08, 1.3, 0.08), Vector3(-way * 0.74, 0.65, 0.1), m_dark)
			var disc := CylinderMesh.new()
			disc.top_radius = 0.34
			disc.bottom_radius = 0.34
			disc.height = 0.06
			var plate := Shapes.piece(node, disc, Vector3(-way * 0.74, 1.45, 0.1), _hint(VIOLET))
			plate.rotation.x = PI / 2.0
			for i in range(2):
				_arrow(node, VIOLET, -way * PI / 2.0, Vector3(0, 2.2, 0), way * (i * 0.62 - 0.2))
			_dashes(node, VIOLET, 0.0)
	return node


func _key_of(o: Dictionary) -> String:
	match o.kind:
		"gap":
			return "gap1" if o.lanes.size() == 1 else "gap3"
		"beam":
			return "beam3" if o.lanes.size() == 3 else ("beam2_l" if o.lanes.min() < 0 else "beam2_r")
		"switch":
			return "switch_l" if o.dir < 0 else "switch_r"
	return o.kind


func _take(key: String) -> Node3D:
	if not pools.has(key):
		pools[key] = []
	var free: Array = pools[key]
	var node: Node3D = free.pop_back() if not free.is_empty() else _make(key)
	node.visible = true
	return node


func _sign_node(key: String) -> Node3D:
	var node := Node3D.new()
	node.visible = false
	world.add_child(node)
	var over_head := key == "sign_top"
	var size := Vector2(6.3, 1.34) if over_head else Vector2(2.7, 1.4)
	Shapes.box(node, Vector3(size.x, size.y, 0.1), Vector3.ZERO, Shapes.material(Color("3b2a33"), 0.9, 0.12))
	for y: float in [-0.5, 0.5]:
		Shapes.box(node, Vector3(size.x + 0.12, 0.07, 0.13), Vector3(0, y * (size.y + 0.07), 0), m_gold if over_head else m_hot)
	if over_head:
		for x: float in [-2.6, 2.6]:
			Shapes.box(node, Vector3(0.06, 0.62, 0.06), Vector3(x, 0.86, 0), m_dark)
			Shapes.ball(node, 0.09, Vector3(x, 1.17, 0), m_iron)
	else:
		Shapes.box(node, Vector3(0.1, 2.0, 0.1), Vector3(0, -1.6, -0.08), m_wood)
	var label := _label(node, "", 80, Color("ffe9c8"))
	label.name = "text"
	label.position.z = 0.07
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.width = (size.x - 0.3) / label.pixel_size
	return node


## Choisit la taille des lettres pour que le texte tienne sur la planche.
func _write(node: Node3D, text: String, over_head: bool) -> void:
	var label: Label3D = node.get_node("text")
	label.text = text
	# Les plus grosses lettres qui tiennent sur la planche, retours à la ligne compris.
	var room := Vector2(label.width * 0.95, ((1.34 if over_head else 1.4) - 0.16) / label.pixel_size)
	var size := 140
	while size > 46:
		var needed := label.font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, room.x, size)
		if needed.x <= room.x and needed.y <= room.y:
			break
		size -= 4
	label.font_size = size


# --- Animation ------------------------------------------------------------------------

func _process(delta: float) -> void:
	if world == null:
		return
	_clock += delta
	_here = bend(dist)
	_slope = bend(dist + 0.5) - bend(dist - 0.5)
	_show_events()
	_show_tunnel()
	_show_things(delta)
	_show_wagon(delta)
	_show_camera(delta)
	_show_swarms(delta)
	_show_hud(delta)
	var rolling := clampf(speed / top_speed, 0.0, 1.0)
	_loop("rail", 0.0 if over or airborne else 0.12 + 0.3 * rolling)


func _show_events() -> void:
	for event in _events:
		match event.type:
			"hit":
				trauma = minf(1.0, trauma + 0.75)
				_heart = 1.0
				_look_back = 1.2
				_spark(Vector3(lane_x, 0.9 + height, -0.6), 30, 7.0)
				_toast(OUCH.get(event.kind, "AÏE."), Data.HOT)
			"nugget":
				_gain = 1.0
				_spark(Vector3(lane_x, 1.2 + height, -0.4), 2, 2.5)
			"tier":
				_toast("COMBO ×%s" % str(1.0 + 0.1 * event.tier), Data.MINT)
			"land":
				trauma = minf(1.0, trauma + 0.14)
				for x: float in [-0.42, 0.42]:
					_spark(Vector3(lane_x + x, 0.15, 0.3), 4, 3.0)
			"lane":
				_spark(Vector3(lane_x - event.side * 0.42, 0.15 + height, 0.3), 5, 3.0)
			"bump":
				trauma = minf(1.0, trauma + 0.2)
				_spark(Vector3(lane_x + event.side * 0.7, 0.7, 0.0), 8, 4.0)
			"switch":
				trauma = minf(1.0, trauma + 0.25)
				_toast("AIGUILLAGE !", VIOLET)
				_spark(Vector3(lane_x, 0.15, 0.0), 12, 4.0)
			"brake":
				_toast("TERMINUS EN VUE. ÇA FREINE.", Data.GOLD)
			"stop":
				_toast("SANS UN CHOC : +%d G" % bonus if bonus > 0 else "TERMINUS. %d G DANS LA POCHE." % gold, Data.MINT if bonus > 0 else Data.GOLD)
				_spark(Vector3(lane_x, 0.3, -0.7), 24, 5.0)
			"crash":
				trauma = 1.0
				_toast("DÉRAILLÉ. LA MOITIÉ DES PÉPITES S'EST FAIT LA MALLE.", Data.HOT)
				_spark(Vector3(lane_x, 0.6, 0.0), 50, 9.0)
	_events.clear()


func _show_tunnel() -> void:
	var first := floori(dist / SEG) - 2
	for i in range(pieces.size()):
		var k := first + i
		var piece := pieces[posmod(k, pieces.size())]
		if piece.index != k:
			_dress(piece, k)
		var from := place(k * SEG, 0.0, 0.0)
		piece.node.transform = Transform3D(Basis.looking_at(place((k + 1) * SEG, 0.0, 0.0) - from, Vector3.UP), from)
	var lit := ceili((dist - 9.0) / SEG / 2.0) * 2
	for i in range(lights.size()):
		var k := lit + i * 2
		lights[posmod(k / 2, lights.size())].position = place(k * SEG, _lantern_x(k), 3.3)
	station.visible = stop_at - dist < VIEW + 20.0
	if station.visible:
		station.transform = frame(stop_at)
		for i in range(bulbs.size()):
			bulbs[i].emission_energy_multiplier = 1.8 if (i + int(_clock * 4.0)) % 2 == 0 else 0.3
	if stars != null:
		stars.rotation.y = atan(_slope.x) * 2.0 + _clock * 0.004
		stars.rotation.x = -atan(_slope.y)
	for i in range(spinners.size()):
		spinners[i].rotation.y += 0.011 * (1.0 + i % 3)
		spinners[i].rotation.x += 0.007


func _show_things(delta: float) -> void:
	for o in obstacles:
		var at: float = cart_at(o) if o.kind == "cart" else o.d
		var near := at - dist
		var seen: bool = near < VIEW and near + o.get("len", 0.0) > -9.0 and not (o.hit and o.kind in ["rock", "critter"])
		if not seen:
			if o.node != null:
				o.node.visible = false
				pools[_key_of(o)].append(o.node)
				o.node = null
			continue
		if o.node == null:
			o.node = _take(_key_of(o))
		var node: Node3D = o.node
		var x := 0.0
		match o.kind:
			"critter":
				x = o.x
				node.get_node("body").position.y = absf(sin(_clock * 9.0 + o.d)) * 0.28
			"beam":
				x = 0.0
			"gap":
				if o.lanes.size() == 1:
					x = o.lanes[0] * LANE
				node.get_node("stretch").scale.z = o.len
				node.get_node("far").position.z = -o.len - 0.05
			_:
				x = o.lanes[0] * LANE
		node.transform = frame(at) * Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 0.0))
		if o.kind == "cart":
			node.get_node("kevin").rotation.y = sin(_clock * 7.0) * 0.5
		# Les flèches grossissent avec la distance : elles gardent à peu près la même taille à l'écran.
		var far_off := clampf(near / 14.0, 1.0, 2.6)
		for child in node.get_children():
			if child.has_meta("bob"):
				var home: Vector3 = child.get_meta("bob")
				child.visible = near > 1.2
				child.scale = Vector3.ONE * far_off
				# De loin, la flèche redescend vers l'obstacle : elle reste sous les panneaux du plafond.
				var level := lerpf(home.y, minf(home.y, 2.2), (far_off - 1.0) / 1.6)
				child.position = Vector3(home.x + float(child.get_meta("fan")) * far_off, level + sin(_clock * 6.0 + o.d) * 0.1, home.z)
	var count := 0
	for i in range(maxi(0, _nugget_from - 14), nuggets.size()):
		var nugget := nuggets[i]
		if nugget.d - dist > VIEW - 8.0 or count >= NUGGETS:
			break
		if nugget.taken or nugget.d - dist < -6.0:
			continue
		nugget_mesh.set_instance_transform(count, Transform3D(Basis(Vector3.UP, _clock * 4.0 + nugget.d), place(nugget.d, nugget.x, nugget.h + sin(_clock * 5.0 + nugget.d) * 0.06)))
		count += 1
	nugget_mesh.visible_instance_count = count
	for item in signs:
		if item.side == 0 and not item.loose and item.pos - dist < 12.5:
			# Le panneau du plafond roule juste devant toi le temps d'être lu, puis se laisse doubler.
			item.pos += speed * 0.88 * delta
			item.held += delta
			if item.pos - dist < 6.0 or item.held > 2.9:
				item.loose = true
		var near: float = item.pos - dist
		if near > VIEW - 6.0 or near < (-2.6 if item.side == 0 else -8.0):
			if item.node != null:
				item.node.visible = false
				pools["sign_top" if item.side == 0 else "sign_side"].append(item.node)
				item.node = null
			continue
		if item.node == null:
			var key := "sign_top" if item.side == 0 else "sign_side"
			if not pools.has(key):
				pools[key] = []
			item.node = pools[key].pop_back() if not pools[key].is_empty() else _sign_node(key)
			item.node.visible = true
			_write(item.node, item.text, item.side == 0)
		var board: Node3D = item.node
		if item.side == 0:
			# Doublé, il se rabat contre le plafond : il ne traverse pas l'objectif.
			var lift := clampf((5.0 - near) / 4.6, 0.0, 1.0)
			board.transform = frame(item.pos) * Transform3D(Basis(Vector3.RIGHT, lift * 1.35), Vector3(0, 3.6 + lift * lift * 0.75, 0))
		else:
			board.transform = frame(item.pos) * Transform3D(Basis(Vector3.UP, -item.side * 0.72), Vector3(item.side * 3.05, 2.6, 0))


func _show_wagon(delta: float) -> void:
	_lean = lerpf(_lean, clampf((lane * LANE - lane_x) / 0.7, -1.0, 1.0), minf(1.0, delta * 12.0))
	_look_back = maxf(0.0, _look_back - delta)
	var rumble := sin(_clock * 31.0) * 0.012 * clampf(speed / 20.0, 0.0, 1.0)
	cart.position = Vector3(lane_x, height + absf(rumble), 0.0)
	if phase == WRECK:
		tub.rotation.z += delta * 7.0
		tub.rotation.x += delta * 3.0
	else:
		tub.rotation = Vector3(clampf(vy * 0.035, -0.3, 0.3), -_lean * 0.16, -_lean * 0.2 + rumble)
	for wheel in wheels:
		wheel.rotation.x -= speed * delta / 0.21
	var shown := blink <= 0.0 or fmod(_clock, 0.14) < 0.09
	var squat := 1.0 - 0.42 * crouch
	rider.visible = shown
	rider.position.y = 1.03 - 0.36 * crouch + (0.05 if airborne else 0.0)
	rider.scale = Vector3(1.2, 1.2 * squat, 1.2)
	rider.rotation = Vector3(0.0, PI + _lean * 0.35 + minf(1.0, _look_back * 2.0) * 2.6, -_lean * 0.2 + (sin(_clock * 50.0) * 0.12 if blink > 0.9 else 0.0))
	var talking := line_time > 0.0
	for i in range(riders.size()):
		var guest := riders[i]
		guest.visible = shown
		var lift := clampf(-vy * 0.03, 0.0, 0.3) if airborne else 0.0
		guest.position.y = 0.98 - 0.12 * crouch + lift + sin(_clock * 9.0 + i * 2.0) * 0.02
		guest.rotation.z = sin(_clock * 5.0 + i) * 0.08 + _lean * 0.3 + (sin(_clock * 44.0 + i) * 0.2 if blink > 0.6 else 0.0)
		var mouth: Variant = guest.get("mouth")
		if mouth is MeshInstance3D:
			var open: bool = talking and line.get("who", "") == passengers[i]
			mouth.scale.y = lerpf(mouth.scale.y, (0.35 + absf(sin(_clock * 19.0)) * 1.1) if open else (0.9 if blink > 0.0 or airborne else 0.25), minf(1.0, delta * 22.0))
	headlight.light_energy = 3.2 * (0.88 + 0.12 * sin(_clock * 23.0))
	if phase == BRAKE and speed > 1.0 and not airborne:
		for x: float in [-0.42, 0.42]:
			_spark(Vector3(lane_x + x, 0.12, 0.5), 2, 4.5)


func _show_camera(delta: float) -> void:
	trauma = move_toward(trauma, 0.0, delta * 1.6)
	var rush := clampf(speed / top_speed, 0.0, 1.0)
	camera.fov = lerpf(camera.fov, lerpf(58.0, 76.0, rush) + (4.0 if airborne else 0.0), minf(1.0, delta * 3.0))
	var shake := trauma * trauma
	var ahead := place(dist + 16.0, 0.0, 0.0)
	var eye := Vector3(lane_x * 0.72 + randf_range(-1.0, 1.0) * shake * 0.3, 2.6 + height * 0.42 + randf_range(-1.0, 1.0) * shake * 0.3 + sin(dist * TAU / SEG) * 0.012 * rush, 4.7)
	var aim := Vector3(lane_x * 0.86 + ahead.x * 0.45, 1.15 + height * 0.25 + ahead.y * 0.45, -10.0)
	# Roulis : on penche dans le changement de voie et dans la courbe.
	var curve := (bend(dist + 6.0).x - 2.0 * _here.x + bend(dist - 6.0).x) / 36.0
	_roll = lerpf(_roll, -_lean * 0.05 - clampf(curve * speed * speed * 0.03, -0.09, 0.09), minf(1.0, delta * 5.0))
	camera.transform = Transform3D(Basis.looking_at(aim - eye, Vector3.UP) * Basis(Vector3.BACK, _roll), eye)


func _spark(at: Vector3, amount: int, force: float) -> void:
	for i in range(amount):
		if sparks.size() >= SPARKS:
			sparks.pop_front()
		sparks.append({ "p": at, "v": Vector3(randf_range(-1.0, 1.0), randf_range(0.2, 1.3), randf_range(0.2, 1.6)) * force * randf_range(0.4, 1.0), "t": randf_range(0.25, 0.6) })


func _show_swarms(delta: float) -> void:
	var count := 0
	for spark in sparks.duplicate():
		spark.t -= delta
		if spark.t <= 0.0:
			sparks.erase(spark)
			continue
		spark.v.y -= 13.0 * delta
		spark.p += (spark.v + Vector3(0, 0, speed * 0.35)) * delta
		if spark.p.y < 0.05:
			spark.p.y = 0.05
			spark.v.y = absf(spark.v.y) * 0.4
		var way: Vector3 = (spark.v + Vector3(0, 0, speed * 0.35)).normalized()
		if way.length() < 0.5:
			way = Vector3.BACK
		spark_mesh.set_instance_transform(count, Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT).scaled(Vector3.ONE * minf(1.0, spark.t * 5.0)), spark.p))
		count += 1
	spark_mesh.visible_instance_count = count
	# Poussières du thème : elles filent vers la caméra et disent la vitesse.
	var rush := clampf(speed / top_speed, 0.0, 1.0)
	for i in range(motes.size()):
		var mote := motes[i]
		mote.d -= speed * 0.5 * delta
		if mote.d < 3.0:
			mote.d += 87.0
		var basis := Basis.IDENTITY.scaled(Vector3(1.0, 1.0, 0.4 + rush * 2.0))
		if theme == "siege":
			mote.r += delta * 3.0
			basis = Basis(Vector3(0.6, 0.5, 0.62).normalized(), mote.r)
		mote_mesh.set_instance_transform(i, Transform3D(basis, place(dist + mote.d, mote.x, mote.y)))
	mote_mesh.visible_instance_count = motes.size()


# --- Affichage par-dessus -----------------------------------------------------------

func _build_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	root = Control.new()
	root.theme = Ui.theme()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paint = Control.new()
	paint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(paint)
	paint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paint.draw.connect(_draw_hud)
	gold_label = _text(30, Control.PRESET_TOP_LEFT, Vector2(28, 62), 360, true)
	gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	combo_label = _text(26, Control.PRESET_CENTER_TOP, Vector2(-220, 14), 440, true)
	far_label = _text(18, Control.PRESET_TOP_RIGHT, Vector2(-348, 14), 320)
	far_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	speed_label = _text(16, Control.PRESET_TOP_RIGHT, Vector2(-348, 64), 320)
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	toast_label = _text(36, Control.PRESET_CENTER_TOP, Vector2(-600, 92), 1200, true)
	# Les touches, le temps de les lire.
	var keys := PanelContainer.new()
	keys.add_theme_stylebox_override("panel", Ui.box(Color(Data.NIGHT, 0.88), 14, 16, Data.TEAL))
	keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(keys)
	keys.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	keys.offset_left = -452
	keys.offset_right = -24
	keys.offset_top = -168
	keys.offset_bottom = -24
	var rows := Ui.stack(keys, 6)
	Ui.label(rows, "%s %s  ou  ← →    changer de voie" % [_key("gauche", "A"), _key("droite", "D")], 18, Data.INK)
	Ui.label(rows, "%s  ou  ↑    sauter (trous, bestioles)" % _key("sauter", "Espace"), 18, Data.MINT)
	Ui.label(rows, "%s  ou  ↓    baisser la tête (poutres)" % _key("bas", "S"), 18, Data.GOLD)
	Ui.label(rows, "Les pépites en série font grimper le combo.", 15, Data.SOFT)
	keys_panel = keys
	banner = PanelContainer.new()
	banner.add_theme_stylebox_override("panel", Ui.box(Color(Data.NIGHT, 0.9), 14, 12, Data.TEAL))
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(banner)
	banner.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	banner.offset_left = 24
	banner.offset_right = 660
	banner.offset_top = -124
	banner.offset_bottom = -24
	banner.visible = false
	var row := Ui.stack(banner, 12, true)
	banner_face = Control.new()
	banner_face.custom_minimum_size = Vector2(72, 72)
	banner_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(banner_face)
	var words := Ui.stack(row, 2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	banner_name = Ui.label(words, "", 17, Data.GOLD, true)
	banner_text = Ui.wrap(words, "", 19, Data.INK)
	for id in passengers:
		if Data.GEODES.has(id) and not faces.has(id):
			var face := Ui.Portrait.new(id, 72.0)
			face.size = Vector2(72, 72)
			face.visible = false
			banner_face.add_child(face)
			faces[id] = face


func _key(action: String, fallback: String) -> String:
	return Ui.key(action) if InputMap.has_action(action) else fallback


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


func _toast(text: String, color: Color) -> void:
	if toast_label == null:
		return
	toast_label.text = text
	toast_label.modulate = color
	_toast_time = 2.4


func _show_hud(delta: float) -> void:
	_toast_time -= delta
	_gain = move_toward(_gain, 0.0, delta * 4.0)
	_heart = move_toward(_heart, 0.0, delta * 2.0)
	toast_label.visible = _toast_time > 0.0
	toast_label.modulate.a = clampf(_toast_time * 2.5, 0.0, 1.0)
	gold_label.text = "%d G" % gold
	gold_label.modulate = Color.WHITE.lerp(Data.GOLD, 0.45 + 0.55 * _gain)
	gold_label.scale = Vector2.ONE * (1.0 + 0.12 * _gain)
	combo_label.visible = combo >= 3
	combo_label.text = "COMBO %d   ×%s" % [combo, str(1.0 + 0.1 * mini(5, combo / 10))]
	combo_label.modulate = Data.MINT.lerp(Data.GOLD, clampf(combo / 50.0, 0.0, 1.0))
	var left := maxf(0.0, stop_at - dist)
	far_label.text = "Terminus dans %d m" % roundi(left) if left > 0.5 else "Terminus"
	speed_label.text = "%d km/h (ressentis : beaucoup plus)" % roundi(speed * 3.6)
	keys_panel.visible = elapsed < 6.0
	keys_panel.modulate.a = clampf((6.0 - elapsed) * 2.0, 0.0, 1.0)
	banner.visible = line_time > 0.0 and not line.is_empty()
	if banner.visible:
		banner.modulate.a = clampf(line_time * 3.0, 0.0, 1.0)
		banner_name.text = line.name
		banner_name.modulate = line.color
		banner_text.text = line.text
		banner_face.visible = faces.has(line.who)
		for id: String in faces:
			faces[id].visible = id == line.who
			if id == line.who:
				faces[id].talk = 0.2
	paint.queue_redraw()


func _draw_hud() -> void:
	var wide := paint.size.x
	for i in range(max_hp):
		var full := i < hp
		var center := Vector2(46 + i * 40, 38 + (sin(_clock * 40.0) * 4.0 * _heart if full else 0.0))
		var color := Data.HOT if full else Color("4a3a55")
		var dome := PackedVector2Array()
		for k in range(13):
			dome.append(center + Vector2(cos(PI + k * PI / 12.0) * 15.0, sin(PI + k * PI / 12.0) * 15.0))
		paint.draw_colored_polygon(dome, color)
		paint.draw_rect(Rect2(center + Vector2(-18, 0), Vector2(36, 5)), color.lightened(0.15))
		if full:
			paint.draw_circle(center + Vector2(0, -7), 4.0, Color("fff2c4"))
	var done := clampf(dist / maxf(1.0, stop_at), 0.0, 1.0)
	paint.draw_style_box(Ui.box(Color(Data.DEEP, 0.8), 6), Rect2(Vector2(wide - 248, 46), Vector2(220, 12)))
	paint.draw_style_box(Ui.box(Data.GOLD, 6), Rect2(Vector2(wide - 248, 46), Vector2(maxf(10.0, 220.0 * done), 12)))
	if combo >= 3:
		var middle := wide * 0.5
		paint.draw_style_box(Ui.box(Color(Data.DEEP, 0.8), 4), Rect2(Vector2(middle - 90, 56), Vector2(180, 7)))
		paint.draw_style_box(Ui.box(Data.MINT, 4), Rect2(Vector2(middle - 90, 56), Vector2(maxf(6.0, 180.0 * clampf(combo_clock / 3.2, 0.0, 1.0)), 7)))
	if blink > 0.8:
		paint.draw_rect(Rect2(Vector2.ZERO, paint.size), Color(0.9, 0.15, 0.1, (blink - 0.8) * 0.5))


# --- Commandes --------------------------------------------------------------------

func read_input() -> Dictionary:
	var result := {
		"left": _queued.has("gauche"), "right": _queued.has("droite"),
		"jump": _queued.has("sauter") or _queued.has("haut"),
		"duck": InputMap.has_action("bas") and Input.is_action_pressed("bas"),
	}
	_queued.clear()
	return result


func _unhandled_input(event: InputEvent) -> void:
	for action: String in ["gauche", "droite", "sauter", "haut"]:
		if InputMap.has_action(action) and event.is_action_pressed(action):
			_queued[action] = true


func _physics_process(delta: float) -> void:
	if _started and not over:
		tick(delta, bot.call(self, delta) if bot.is_valid() else read_input())
