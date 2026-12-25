extends RefCounted
## Les huit boss de fin de chapitre : chiffres, attaques, répliques, et leur fabrication en formes simples.
## boss.gd lit BOSSES puis appelle build_body, build_arena, build_minion, build_shot, build_drop et build_zone.
##
## Une attaque est un dictionnaire : "kind" choisit le comportement dans la bibliothèque de boss.gd
## (charge, ring, volley, rain, lob, beam, summon, zone, cone, line, pull, teleport, dive, slam),
## le reste le règle. "base" recopie une autre attaque du même boss avant d'appliquer les différences.

const Shapes = preload("res://shapes.gd")
const Data = preload("res://data.gd")
const Ui = preload("res://ui.gd")

const ORDER := ["reine", "bouchon", "maman_dragon", "yeti", "papy_jarder", "le_bug", "mme_chiffre", "mamie"]

const BOSSES := {
	"reine": {
		"name": "La Reine Grignote",
		"title": "A mangé 14 stagiaires. En a recraché 2.",
		"hits": 55, "radius": 1.6, "height": 3.5, "speed": 3.3, "move": "chase", "escape": "hop", "grit": 6.0,
		"color": Color("c477e6"), "pause": [1.15, 0.95, 0.75],
		"arena": {
			"pattern": 0, "floor": [Color("8a6a9c"), Color("775a8a"), Color("35203f")], "glow": 0.0,
			"sky": Color("150c20"), "ambient": Color("b9a2e8"), "ambient_energy": 0.6, "sun": Color("ffe6cc"), "sun_energy": 1.5,
			"fill": Color("d070ff"), "fog": Color("2a1638"), "fog_density": 0.010,
			"pit": [Color("1b0f26"), Color("3a1c48"), Color("ff7ad0")], "pit_kind": 0, "pit_power": 0.8, "pit_y": -3.0,
		},
		"phases": [["morsure", "ruee", "ponte", "plongeon"], ["morsure", "ruee", "ponte", "plongeon"], ["morsure", "ruee3", "ponte4", "plongeon"]],
		"attacks": {
			"morsure": { "kind": "cone", "windup": 0.7, "half": 0.8, "reach": 4.4, "push": 13.0, "rest": 0.9, "range": "near", "look": "bite", "sound": "munch" },
			"ruee": { "kind": "charge", "windup": 0.9, "speed": 15.0, "rest": 1.2, "range": "far" },
			"ruee3": { "base": "ruee", "count": 3, "gap": 0.5 },
			"ponte": { "kind": "summon", "windup": 0.8, "count": 3, "rest": 1.0, "minion": { "look": "grignote", "hp": 2.0, "speed": 3.3 }, "say": ["À table, les enfants !", "Ramenez-moi sa pioche, mes chéris !"] },
			"ponte4": { "base": "ponte", "count": 4 },
			"plongeon": { "kind": "dive", "windup": 0.6, "track": 1.8, "lock": 0.6, "radius": 2.5, "rest": 1.3 },
		},
		"lines": {
			"taunt": [
				"J'ai bouffé Kévin. Il avait un goût de stage non rémunéré.",
				"Viens là que je te grignote le CDI !",
				"Tu sens le sandwich triangle. J'adore.",
				"Mes petits ont faim. Et toi, t'es en promo.",
				"Je suis le boss du chapitre un. Le tuto, c'est fini, mon lapin.",
				"Arrête de rouler partout, on dirait un nem !",
				"Ta pioche ? Je me cure les dents avec.",
				"Quatorze stagiaires. Zéro indigestion. Enfin, presque.",
			],
			"phase": ["Ma couronne, bordel ! Les enfants, À TABLE !", "Ok. Là, tu commences à me faire chier."],
			"win": ["Miam. Goût CDD. Un peu sec.", "Suivant ! Et envoyez-moi un stagiaire plus gras."],
			"death": "Dites à mes quatre mille enfants… de ranger leur chambre…",
			"pity": "Encore toi ? Bon, je me lime les dents. Ça te laissera une chance, mon pauvre.",
		},
	},
	"bouchon": {
		"name": "Le Bouchon",
		"title": "Fait de tout ce que vous jetez dans les chiottes.",
		"hits": 58, "radius": 2.3, "height": 4.6, "speed": 0.0, "move": "center", "escape": "shove", "grit": 12.0,
		"color": Color("b8a45a"), "pause": [1.2, 1.0, 0.75],
		"arena": {
			"pattern": 7, "floor": [Color("86a08c"), Color("74907c"), Color("2c3d36")], "glow": 0.0,
			"sky": Color("0e1a14"), "ambient": Color("a8d8b0"), "ambient_energy": 0.6, "sun": Color("f4ffd8"), "sun_energy": 1.4,
			"fill": Color("7aff9a"), "fog": Color("1c3024"), "fog_density": 0.010,
			"pit": [Color("2f5a2c"), Color("4f7a34"), Color("b8e84a")], "pit_kind": 0, "pit_power": 0.85, "pit_y": -0.7,
		},
		"phases": [["splash", "boue", "flaques"], ["splash2", "boue", "flaques", "rot"], ["splash3", "boue4", "flaques", "rot", "chasse"]],
		"attacks": {
			"splash": { "kind": "ring", "windup": 0.9, "count": 1, "speed": 6.5, "rest": 1.4, "look": "mud", "sound": "splat" },
			"splash2": { "base": "splash", "count": 2, "gap": 1.1 },
			"splash3": { "base": "splash", "count": 3, "gap": 1.05 },
			"boue": { "kind": "volley", "windup": 0.7, "bullets": 10, "waves": 2, "gap": 0.55, "speed": 5.5, "spin": 0.31, "rest": 1.3, "look": "mud", "sound": "splat" },
			"boue4": { "base": "boue", "waves": 4, "bullets": 9, "gap": 0.45 },
			"flaques": { "kind": "lob", "windup": 0.7, "count": 4, "radius": 1.7, "flight": 1.1, "spread": 4.5, "rest": 1.1, "look": "mud", "sound": "prout",
				"leave": { "radius": 1.7, "life": 7.0, "slow": 0.5, "hurt": false, "look": "mud" } },
			"rot": { "kind": "cone", "windup": 0.85, "half": 0.55, "reach": 9.0, "push": 16.0, "rest": 1.3, "look": "gas", "sound": "burp", "say": ["BEUARP.", "Celle-là, elle vient de loin."] },
			"chasse": { "kind": "pull", "windup": 0.9, "duration": 3.2, "force": 4.3, "core": 3.2, "rest": 0.2, "then": "splash", "look": "water", "sound": "slide_down", "say": ["Je tire la chasse !"] },
		},
		"lines": {
			"taunt": [
				"Merci pour les lingettes, connard.",
				"Tire la chasse, pour voir !",
				"« Biodégradable », qu'ils disaient. Mon cul.",
				"Je suis fait de TES cotons-tiges. On est de la famille.",
				"Dans mon bras gauche, il y a un poisson rouge. Il s'appelait Bubulle.",
				"Ça sent mauvais ? C'est toi qui l'as mangé, à la base.",
				"Les développeurs voulaient un boss élégant. Ils ont eu moi.",
				"Vas-y, frappe. Je suis mou partout.",
			],
			"phase": ["BEUARP. Pardon. Non, en fait, pas pardon.", "Tu me débouches ?! JE SUIS UNE ŒUVRE COLLECTIVE !"],
			"win": ["Et hop, à l'égout. Comme tout le reste.", "Un de plus dans les canalisations. Ça fera du liant."],
			"death": "Glou… glou… Dis au plombier… que je l'aimais…",
			"pity": "T'es encore tombé dans le trou ? Je me ramollis exprès. C'est cadeau, ça me fait pitié.",
		},
	},
	"maman_dragon": {
		"name": "Maman Dragon",
		"title": "« TU AS VENDU MES GOSSES ?! »",
		"hits": 62, "radius": 1.8, "height": 4.4, "speed": 3.0, "move": "chase", "escape": "hop", "grit": 5.5,
		"color": Color("ff7a3a"), "pause": [1.15, 0.95, 0.75],
		"arena": {
			"pattern": 6, "floor": [Color("6e4c56"), Color("573b46"), Color("ff8a3a")], "glow": 1.8,
			"sky": Color("1a0806"), "ambient": Color("ffb089"), "ambient_energy": 0.55, "sun": Color("ffd6ac"), "sun_energy": 1.45,
			"fill": Color("ff5a2a"), "fog": Color("3a120a"), "fog_density": 0.012,
			"pit": [Color("b82a08"), Color("ff7a1a"), Color("ffe27a")], "pit_kind": 0, "pit_power": 1.3, "pit_y": -1.4,
		},
		"phases": [["rayon", "pluie", "charge"], ["rayon", "pluie", "charge", "souffle"], ["rayon2", "pluie2", "charge2", "souffle"]],
		"attacks": {
			"rayon": { "kind": "beam", "windup": 1.0, "duration": 3.4, "turn": 0.85, "beams": 1, "width": 0.8, "rest": 1.5, "look": "fire", "sound": "fire" },
			"rayon2": { "base": "rayon", "beams": 2, "turn": 0.95 },
			"pluie": { "kind": "rain", "windup": 0.6, "count": 7, "interval": 0.28, "radius": 1.5, "delay": 1.15, "on_player": 0.5, "spread": 6.0, "rest": 1.2, "look": "fire", "sound": "boom",
				"leave": { "radius": 1.2, "life": 3.0, "hurt": true, "look": "fire" } },
			"pluie2": { "base": "pluie", "count": 11, "interval": 0.22 },
			"charge": { "kind": "charge", "windup": 0.85, "speed": 16.0, "rest": 1.6, "range": "far", "sound": "dragon" },
			"charge2": { "base": "charge", "count": 2, "gap": 0.55 },
			"souffle": { "kind": "cone", "windup": 0.8, "half": 0.5, "reach": 8.0, "push": 8.0, "rest": 1.3, "look": "fire", "sound": "fire",
				"leave": { "count": 3, "radius": 1.2, "life": 3.5, "hurt": true, "look": "fire" }, "say": ["Thermostat huit !", "Qui veut du mineur flambé ?"] },
		},
		"lines": {
			"taunt": [
				"TU AS VENDU MES GOSSES ?!",
				"Douze pièces d'or l'œuf ! DOUZE ! Ils valent au moins le double !",
				"Je vais te cramer le cul jusqu'au générique de fin !",
				"Mon petit dernier, tu l'as serti sur une PIOCHE ?!",
				"Quarante œufs pondus sans péridurale. T'as aucune chance.",
				"Reste dans le feu, mon grand, ça ira plus vite.",
				"Attends que leur père rentre… Ah non, je l'ai mangé.",
				"C'est ça, roule ! T'as vu ça dans un autre jeu, hein ?",
			],
			"phase": ["On passe en cuisson À CŒUR !", "Chaleur tournante, thermostat TA GUEULE !"],
			"win": ["Bien cuit. Au suivant, et qu'il rapporte mes enfants.", "À point. Dommage, je préfère saignant."],
			"death": "Dis-leur… de mettre un pull… Il fait froid, en surface…",
			"pity": "Tu reviens encore ? Bon. Je souffle moins fort. Mais je te juge.",
		},
	},
	"yeti": {
		"name": "Camarade Yéti",
		"title": "Délégué syndical. En grève depuis 1936.",
		"hits": 65, "radius": 1.5, "height": 4.3, "speed": 3.4, "move": "strafe", "escape": "hop", "grit": 10.0,
		"color": Color("9fd8ff"), "pause": [1.2, 0.95, 0.7],
		"arena": {
			"pattern": 4, "floor": [Color("6f9fc4"), Color("8dbbd9"), Color("d9f1ff")], "glow": 0.0,
			"sky": Color("0c1a2e"), "ambient": Color("bcdcff"), "ambient_energy": 0.5, "sun": Color("ffffff"), "sun_energy": 1.05,
			"fill": Color("6ab8ff"), "fog": Color("16304a"), "fog_density": 0.009,
			"pit": [Color("0a1626"), Color("14304a"), Color("5aa8e8")], "pit_kind": 0, "pit_power": 0.7, "pit_y": -4.0,
		},
		"phases": [["boules", "stalactites", "megaphone"], ["boules", "stalactites", "megaphone", "manif"], ["boules2", "avalanche", "megaphone2", "manif"]],
		"attacks": {
			"boules": { "kind": "volley", "aimed": true, "windup": 0.6, "bullets": 5, "spread": 0.5, "waves": 3, "gap": 0.45, "speed": 7.0, "rest": 1.6, "look": "snow", "sound": "ice" },
			"boules2": { "base": "boules", "bullets": 7, "spread": 0.7, "waves": 4, "gap": 0.38 },
			"stalactites": { "kind": "rain", "windup": 0.6, "count": 9, "interval": 0.22, "radius": 1.3, "delay": 1.0, "on_player": 0.6, "spread": 6.0, "rest": 1.2, "look": "ice", "sound": "ice" },
			"avalanche": { "base": "stalactites", "count": 18, "interval": 0.14, "on_player": 0.35, "spread": 9.0, "say": ["Tous ensemble ! Tous ensemble ! Ouais !"] },
			"megaphone": { "kind": "cone", "windup": 0.8, "half": 0.5, "reach": 9.5, "push": 17.0, "rest": 1.8, "look": "sound", "sound": "honk", "say": ["BLA BLA BLA BLA !", "CAMARADES !", "AH, ÇA IRA, ÇA IRA !"] },
			"megaphone2": { "base": "megaphone", "sweeps": 2, "gap": 0.95 },
			"manif": { "kind": "summon", "windup": 0.8, "count": 2, "rest": 1.0, "minion": { "look": "camarade", "hp": 3.0, "speed": 2.6 }, "say": ["Le cortège s'élance !"] },
		},
		"lines": {
			"taunt": [
				"Préavis de baffe déposé !",
				"On lâche rien ! Surtout pas ta gueule !",
				"Camarade mineur, la pioche appartient à ceux qui la prennent dans la tronche !",
				"Les boss de fin de niveau exigent une prime de pénibilité !",
				"Trois phases sans pause café ? C'EST ILLÉGAL !",
				"Tes points de vie, on les collectivise !",
				"Je suis payé au coup reçu. Merci pour les heures sup'.",
				"Toi, derrière l'écran ! Syndique-toi, feignasse !",
			],
			"phase": ["ASSEMBLÉE GÉNÉRALE ! Ordre du jour : te péter les dents !", "GRÈVE GÉNÉRALE ! Reconductible sur ta gueule !"],
			"win": ["Motion adoptée à l'unanimité : t'es nul.", "Licenciement abusif ? Non. Mérité."],
			"death": "Je pose… mes RTT… Tous… D'un coup…",
			"pity": "Troisième tentative ? Par solidarité, je baisse mes PV. C'est ça, les acquis sociaux.",
		},
	},
	"papy_jarder": {
		"name": "Papy Jarder",
		"title": "Quatre milliards d'années de conseils. Aucun de bon.",
		"hits": 68, "radius": 1.9, "height": 4.2, "speed": 2.6, "move": "chase", "escape": "hop", "grit": 6.0,
		"color": Color("b6ea7c"), "pause": [1.2, 0.95, 0.7],
		"arena": {
			"pattern": 0, "floor": [Color("84ae62"), Color("709a54"), Color("35552c")], "glow": 0.0,
			"sky": Color("0e1a0c"), "ambient": Color("c8e8a0"), "ambient_energy": 0.6, "sun": Color("fff2c0"), "sun_energy": 1.5,
			"fill": Color("9aff7a"), "fog": Color("18301a"), "fog_density": 0.010,
			"pit": [Color("16240f"), Color("284018"), Color("b6ea7c")], "pit_kind": 0, "pit_power": 0.7, "pit_y": -3.0,
		},
		"phases": [["roulade", "conseils", "racines"], ["roulade2", "conseils", "racines", "seisme"], ["roulade3", "conseils2", "racines5", "seisme"]],
		"attacks": {
			"roulade": { "kind": "charge", "windup": 0.9, "speed": 14.0, "bounces": 1, "rest": 1.2, "sound": "quake" },
			"roulade2": { "base": "roulade", "bounces": 2, "speed": 15.5 },
			"roulade3": { "base": "roulade", "bounces": 3, "speed": 17.0 },
			"conseils": { "kind": "rain", "windup": 0.6, "count": 6, "interval": 0.3, "radius": 1.6, "delay": 1.3, "on_player": 0.5, "spread": 6.0, "rest": 1.0, "look": "rock", "sound": "crack",
				"labels": ["Mange cinq cailloux par jour", "Investis dans le silex", "Mets un pull", "Appelle ta mère", "Regarde en l'air", "C'était mieux avant", "Bois de l'eau", "Coupe-toi les cheveux", "Fais un vrai métier", "Tiens-toi droit"] },
			"conseils2": { "base": "conseils", "count": 10, "interval": 0.22 },
			"racines": { "kind": "line", "from": "edge", "windup": 0.95, "count": 3, "gap": 0.35, "width": 1.2, "rest": 1.0, "look": "root", "sound": "crack" },
			"racines5": { "base": "racines", "count": 5, "gap": 0.28 },
			"seisme": { "kind": "slam", "windup": 0.7, "flight": 0.95, "radius": 3.3, "ring": 7.0, "rest": 1.4, "sound": "quake", "say": ["Attention, je m'assois !", "Pousse-toi, j'ai une hanche en granit !"] },
		},
		"lines": {
			"taunt": [
				"De mon temps, les boss avaient trois phases. TROIS.",
				"Esquive à gauche. Non, l'autre gauche.",
				"Conseil : arrête de saigner, ça tache.",
				"Moi, à ton âge, j'étais déjà du gravier !",
				"Fais-moi confiance : reste bien au milieu.",
				"Tu veux un bonbon ? Il est dans ma moustache depuis 1974.",
				"Approche, j'entends rien avec cette mousse dans les oreilles.",
				"Les jeunes, ça sait plus prendre un rocher dans la gueule.",
			],
			"phase": ["Phase deux ! Tu vois ? C'était mieux avant.", "TROIS phases, je t'avais dit ! Personne m'écoute, merde !"],
			"win": ["Je t'avais dit d'esquiver. Ou pas. Je sais plus.", "Conseil posthume : fallait pas venir."],
			"death": "Dernier conseil… ne lis jamais… les crédits…",
			"pity": "Encore perdu ? Conseil : sois meilleur. Bon, je roule moins vite, j'ai mal au dos.",
		},
	},
	"le_bug": {
		"name": "Le Bug",
		"title": "Erreur 404 : sous-titre rigolo introuvable.",
		"hits": 72, "radius": 1.4, "height": 4.0, "speed": 3.0, "move": "strafe", "escape": "teleport", "grit": 9.0, "liar": true,
		"color": Color("ff40ff"), "pause": [1.1, 0.9, 0.65],
		"arena": {
			"pattern": 1, "floor": [Color("9aa0ae"), Color("868c9a"), Color("3a3e4a")], "glow": 0.0,
			"sky": Color("46536e"), "ambient": Color("ffffff"), "ambient_energy": 0.5, "sun": Color("ffffff"), "sun_energy": 1.0,
			"fill": Color("ff40ff"), "fog": Color("46536e"), "fog_density": 0.006,
			"pit": [Color("20242e"), Color("2c3140"), Color("ff40ff")], "pit_kind": 1, "pit_power": 1.0, "pit_y": -5.0,
		},
		"phases": [["tp_salve", "tp_dos", "segfault"], ["tp_salve2", "tp_dos", "segfault", "clones"], ["tp_salve2", "tp_dos", "segfault", "clones", "croix"]],
		"attacks": {
			"tp_salve": { "kind": "teleport", "windup": 0.5, "where": "far", "then": "salve", "sound": "glitch" },
			"tp_salve2": { "base": "tp_salve", "freeze": true },
			"salve": { "kind": "volley", "windup": 0.6, "bullets": 8, "waves": 2, "gap": 0.5, "speed": 6.0, "spin": 0.39, "split": 0.7, "rest": 1.4, "look": "glitch", "sound": "zap" },
			"tp_dos": { "kind": "teleport", "windup": 0.5, "where": "behind", "then": "claque", "sound": "glitch" },
			"claque": { "kind": "cone", "windup": 0.6, "half": 0.85, "reach": 4.0, "push": 13.0, "rest": 1.5, "look": "glitch", "sound": "zap" },
			"segfault": { "kind": "zone", "windup": 0.6, "count": 4, "radius": 1.6, "arm": 0.9, "life": 5.0, "spread": 4.0, "rest": 1.1, "look": "hole", "sound": "glitch", "say": ["Segmentation fault.", "Le sol n'a pas fini de charger."] },
			"clones": { "kind": "summon", "windup": 0.7, "count": 2, "rest": 1.0, "minion": { "look": "clone", "hp": 1.0, "speed": 3.1 }, "sound": "glitch", "say": ["Ctrl+C. Ctrl+V. Ctrl+V."] },
			"croix": { "kind": "beam", "windup": 1.0, "duration": 3.2, "turn": 0.6, "beams": 4, "width": 0.6, "rest": 1.5, "look": "glitch", "sound": "laser", "freeze": true },
		},
		"lines": {
			"taunt": [
				"NullReferenceException : ta mère.",
				"Je ne suis pas un bug. Je suis une fonctionnalité non documentée.",
				"Tes points de vie tiennent sur huit bits. Les miens, sur ta patience.",
				"As-tu essayé d'éteindre et de rallumer le mineur ?",
				"Le développeur m'a laissé là un vendredi à 18 h. Devine son humeur.",
				"print(\"aïe\")  # TODO : enlever avant la sortie",
				"Sauvegarde corrompue. Non, je déconne. Ou pas.",
				"Je vois ton curseur. Il tremble.",
			],
			"phase": ["Segmentation fault. (core dumped sur tes pieds)", "« undefined » n'est pas une fonction. Ta survie non plus."],
			"win": ["Le joueur a cessé de fonctionner. Envoyer un rapport ? Non.", "Erreur fatale. La tienne."],
			"death": "Corrigé… dans le patch 1.0.1… Salaud…",
			"pity": "Tentative numéro NaN. Je réduis mes PV de 25 %. Ou de 2 500. Je sais pas compter.",
		},
	},
	"mme_chiffre": {
		"name": "Mme Chiffre",
		"title": "Inspectrice de l'URSSAF. Elle a lu les petites lignes. Toutes.",
		"hits": 76, "radius": 1.6, "height": 3.9, "speed": 2.8, "move": "orbit", "orbit": 5.8, "escape": "dash", "grit": 11.0, "hole": 1.9, "hover": 0.55,
		"color": Color("ffd88a"), "pause": [1.1, 0.9, 0.65],
		"arena": {
			"pattern": 2, "floor": [Color("b9b29c"), Color("aaa28c"), Color("5a6aa0")], "glow": 0.0,
			"sky": Color("0a0618"), "ambient": Color("c8c0ff"), "ambient_energy": 0.5, "sun": Color("f6f0ff"), "sun_energy": 1.05,
			"fill": Color("ffcf6b"), "fog": Color("140a2a"), "fog_density": 0.008,
			"pit": [Color("07040f"), Color("2a1450"), Color("ffd88a")], "pit_kind": 2, "pit_power": 1.2, "pit_y": -6.0,
		},
		"phases": [["formulaires", "majoration", "controle"], ["formulaires", "majoration", "controle", "aspiration", "tampons"], ["formulaires2", "majoration3", "controle2", "aspiration", "tampons"]],
		"attacks": {
			"formulaires": { "kind": "volley", "aimed": true, "windup": 0.6, "bullets": 7, "spread": 0.7, "waves": 3, "gap": 0.42, "speed": 7.0, "rest": 1.7, "look": "paper", "sound": "paper" },
			"formulaires2": { "base": "formulaires", "bullets": 9, "spread": 0.9, "waves": 4, "gap": 0.36 },
			"majoration": { "kind": "ring", "windup": 0.85, "count": 2, "gap": 0.36, "speed": 7.0, "rest": 1.8, "look": "gold", "sound": "stamp", "say": ["Majoration !", "Dix pour cent. Puis dix pour cent des dix pour cent."] },
			"majoration3": { "base": "majoration", "count": 3 },
			"controle": { "kind": "beam", "windup": 1.0, "duration": 2.6, "turn": 0.9, "beams": 1, "width": 0.8, "rest": 1.9, "look": "search", "sound": "laser", "say": ["Contrôle !", "Ne bougez plus. Enfin si, mais dans le rayon."] },
			"controle2": { "base": "controle", "beams": 2, "turn": 1.0 },
			"aspiration": { "kind": "pull", "windup": 0.9, "duration": 2.8, "force": 3.6, "core": 0.0, "center": "arena", "rest": 1.8, "look": "hole", "sound": "slide_down",
				"shots": { "every": 1.1, "bullets": 3, "spread": 0.35, "speed": 6.0, "look": "paper" }, "say": ["Prélèvement à la source !"] },
			"tampons": { "kind": "rain", "windup": 0.6, "count": 6, "interval": 0.3, "radius": 1.8, "delay": 1.2, "on_player": 0.5, "spread": 6.0, "rest": 1.6, "look": "stamp", "sound": "stamp",
				"labels": ["REFUSÉ", "MAJORÉ", "PÉNALITÉ", "EN RETARD", "INCOMPLET", "PIÈCE MANQUANTE"] },
		},
		"lines": {
			"taunt": [
				"Vous avez déclaré vos géodes ? TOUTES ?",
				"Majoration de dix pour cent. Dans ta gueule.",
				"Formulaire 2042-C-PRO. En trois exemplaires. Avec les dents.",
				"Votre pioche est-elle amortie sur cinq ans ? J'en doute.",
				"Le guichet ferme à 16 h 30. Il est 16 h 29. Dommage.",
				"Les pépites, c'est du revenu. Les coups de pioche, c'est de l'outrage.",
				"Le trou noir ? C'est là que vont vos cotisations. Ne posez pas de questions.",
				"Même ce jeu vidéo est soumis à cotisations, mon petit monsieur.",
			],
			"phase": ["Contrôle APPROFONDI ! Videz vos poches. Et vos organes.", "Redressement ! Pénalités ! INTÉRÊTS DE RETARD, BORDEL !"],
			"win": ["Dossier classé. Dans le trou noir.", "Vous receviez pourtant nos courriers."],
			"death": "Je reviendrai… en recommandé… avec accusé de réception…",
			"pity": "Troisième relance. Je vous accorde un dégrèvement de 25 %. Signez ici. Et ici. Et là.",
		},
	},
	"mamie": {
		"name": "Mamie Gravats",
		"title": "Fondatrice de Gravats & Fils. 97 ans. Aucune pitié.",
		"hits": 80, "radius": 1.5, "height": 3.6, "speed": 3.7, "move": "chase", "escape": "dash", "grit": 4.5,
		"color": Color("ff9ad5"), "pause": [0.95, 0.8, 0.6],
		"arena": {
			"pattern": 3, "floor": [Color("b5606c"), Color("d2b074"), Color("5c2c3c")], "glow": 0.0,
			"sky": Color("1a0e0a"), "ambient": Color("ffd8b0"), "ambient_energy": 0.55, "sun": Color("ffe2b0"), "sun_energy": 1.45,
			"fill": Color("ff9a6a"), "fog": Color("2a1a12"), "fog_density": 0.010,
			"pit": [Color("2a1a10"), Color("4a2c1a"), Color("8a5a3c")], "pit_kind": 3, "pit_power": 0.8, "pit_y": -1.0,
		},
		"phases": [["aiguilles", "pelotes", "rail", "dentier"], ["aiguilles", "pelotes", "rail2", "dentier3", "bisou"], ["aiguilles5", "pelotes2", "rail3", "dentier3", "bisou"]],
		"attacks": {
			"aiguilles": { "kind": "line", "from": "boss", "windup": 0.75, "count": 3, "fan": 0.36, "gap": 0.16, "width": 0.85, "length": 12.0, "rest": 0.85, "look": "needle", "sound": "whoosh" },
			"aiguilles5": { "base": "aiguilles", "count": 5, "fan": 0.3 },
			"pelotes": { "kind": "volley", "windup": 0.65, "bullets": 6, "waves": 1, "speed": 6.0, "bounce": 2, "life": 7.0, "size": 0.45, "rest": 0.85, "look": "wool", "sound": "whoosh" },
			"pelotes2": { "base": "pelotes", "waves": 2, "gap": 0.7, "spin": 0.52 },
			"rail": { "kind": "charge", "windup": 0.8, "speed": 18.0, "rest": 0.95, "range": "far", "sound": "slide_down" },
			"rail2": { "base": "rail", "count": 2, "gap": 0.5 },
			"rail3": { "base": "rail", "count": 3, "gap": 0.45 },
			"dentier": { "kind": "volley", "aimed": true, "windup": 0.6, "bullets": 1, "spread": 0.0, "waves": 1, "speed": 9.5, "back": 0.85, "life": 4.0, "size": 0.6, "rest": 0.85, "look": "teeth", "sound": "munch", "say": ["Attrape, c'est mon dentier !"] },
			"dentier3": { "base": "dentier", "bullets": 3, "spread": 0.5 },
			"bisou": { "kind": "cone", "windup": 0.55, "half": 0.9, "reach": 3.9, "push": 15.0, "rest": 0.9, "range": "near", "look": "bite", "sound": "hit", "say": ["Bisou !", "Viens là, mon poussin !"] },
		},
		"lines": {
			"taunt": [
				"J'ai creusé cette mine avec mes dents, petit con.",
				"Viens faire un bisou à Mamie. Avec le front.",
				"Tu veux un gâteau ? Il est de 1987. Comme ton niveau.",
				"De mon temps, on avait UNE vie. Et on la perdait en silence.",
				"Mon monte-escalier fait du zéro à cent en une hanche.",
				"Je t'ai tricoté un pull. Il est en fil barbelé.",
				"Tu creuses comme ton grand-père. Il est mort, d'ailleurs.",
				"C'est moi, le boss de fin. Après, il y a les crédits. Lis-les, pour une fois.",
				"Rends-moi mon dentier ! Non, garde-le, il mord.",
			],
			"phase": ["Bon. Mamie sort les aiguilles de douze.", "J'AI SURVÉCU À DEUX GUERRES ET À TROIS REFONTES DU JEU !"],
			"win": ["Va te coucher. Sans dessert. Et sans tes points de vie.", "Tu repasseras dimanche. Avec des fleurs."],
			"death": "Bien joué, mon petit… La mine est à toi… Les dettes aussi.",
			"pity": "Encore par terre ? Mamie retire son dentier. Ça te fera 25 % de morsure en moins.",
		},
	},
}

static var _font: Font
static var _shaders: Dictionary = { }


## Renvoie l'attaque complète, "base" comprise.
static func attack(boss: String, id: String) -> Dictionary:
	var all: Dictionary = BOSSES[boss].attacks
	var result := { }
	var source: Dictionary = all[id]
	if source.has("base"):
		result = attack(boss, source.base)
	for key in source:
		if key != "base":
			result[key] = source[key]
	result["id"] = id
	return result


# --- Petites pièces ----------------------------------------------------------------

static func group(parent: Node3D, at: Vector3 = Vector3.ZERO) -> Node3D:
	var node := Node3D.new()
	node.position = at
	parent.add_child(node)
	return node


static func cyl(parent: Node3D, top: float, bottom: float, height: float, at: Vector3, surface: Material, sides: int = 20) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	return Shapes.piece(parent, mesh, at, surface)


static func torus(parent: Node3D, inner: float, outer: float, at: Vector3, surface: Material) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 40
	mesh.ring_segments = 12
	return Shapes.piece(parent, mesh, at, surface)


static func dome(parent: Node3D, radius: float, at: Vector3, surface: Material, tall: float = -1.0) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius if tall < 0.0 else tall
	mesh.is_hemisphere = true
	mesh.radial_segments = 20
	mesh.rings = 8
	return Shapes.piece(parent, mesh, at, surface)


static func prism(parent: Node3D, size: Vector3, at: Vector3, surface: Material, lean: float = 0.5) -> MeshInstance3D:
	var mesh := PrismMesh.new()
	mesh.size = size
	mesh.left_to_right = lean
	return Shapes.piece(parent, mesh, at, surface)


static func gem(parent: Node3D, seed_value: int, radius: float, at: Vector3, surface: Material) -> MeshInstance3D:
	return Shapes.piece(parent, Shapes.gem_mesh(seed_value, radius), at, surface)


static func font() -> Font:
	if _font == null:
		_font = Ui.font(true)
	return _font


## Texte posé dans le décor. "tall" est la hauteur d'une ligne en mètres.
static func text(parent: Node3D, words: String, at: Vector3, tall: float = 0.5, color: Color = Color.WHITE, outline: Color = Color("1d1528")) -> Label3D:
	var label := Label3D.new()
	label.text = words
	label.font = font()
	label.font_size = 80
	label.pixel_size = tall / 80.0
	label.outline_size = 20 if outline.a > 0.0 else 0
	label.modulate = color
	label.outline_modulate = outline
	label.position = at
	parent.add_child(label)
	return label


## Pancarte sur son piquet, penchée vers la caméra.
static func board(parent: Node3D, words: String, at: Vector3, size: Vector2, plank: Color, ink: Color, turn: float = 0.0) -> Node3D:
	var node := group(parent, at)
	node.rotation.y = turn
	Shapes.box(node, Vector3(0.14, at.y - size.y * 0.1, 0.14), Vector3(0, -(at.y + size.y * 0.1) * 0.5, -0.1), Shapes.material(plank.darkened(0.35)))
	var face := group(node)
	face.rotation.x = -0.42
	Shapes.box(face, Vector3(size.x, size.y, 0.1), Vector3.ZERO, Shapes.material(plank, 0.8))
	var lines := words.count("\n") + 1
	var tall := minf(size.y * 0.72 / lines, size.x * 1.75 / maxf(1.0, _widest(words)))
	text(face, words, Vector3(0, 0, 0.07), tall, ink, Color.TRANSPARENT)
	return node


static func _widest(words: String) -> int:
	var best := 1
	for line in words.split("\n"):
		best = maxi(best, line.length())
	return best


static func eye(parent: Node3D, radius: float, at: Vector3, pupil: float = 0.5, iris: Color = Color("1d1528")) -> Node3D:
	var node := group(parent, at)
	Shapes.ball(node, radius, Vector3.ZERO, Shapes.material(Color("fffaf0"), 0.3, 0.15))
	Shapes.ball(node, radius * pupil, Vector3(0, 0, radius * 0.72), Shapes.material(iris, 0.3))
	return node


static func shader(id: String) -> Shader:
	if not _shaders.has(id):
		var result := Shader.new()
		result.code = { "floor": FLOOR_SHADER, "mark": MARK_SHADER, "pit": PIT_SHADER }[id]
		_shaders[id] = result
	return _shaders[id]


## Matériau d'une marque au sol. shape : 0 disque, 1 anneau, 2 secteur, 3 bande.
static func mark_material(shape: int, color: Color) -> ShaderMaterial:
	var surface := ShaderMaterial.new()
	surface.shader = shader("mark")
	surface.set_shader_parameter("shape", shape)
	surface.set_shader_parameter("tint", color)
	return surface


static func glow(color: Color, energy: float = 2.0, alpha: float = 1.0) -> StandardMaterial3D:
	var surface := Shapes.material(color, 0.5, energy)
	surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.albedo_color = Color(color.r * energy, color.g * energy, color.b * energy, alpha) if alpha >= 1.0 else Color(color, alpha)
	if alpha < 1.0:
		surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		surface.cull_mode = BaseMaterial3D.CULL_DISABLED
	return surface


static func checker() -> StandardMaterial3D:
	var image := Image.create(2, 2, false, Image.FORMAT_RGB8)
	for y in range(2):
		for x in range(2):
			image.set_pixel(x, y, Color("ff00ff") if (x + y) % 2 == 0 else Color("0c0c0c"))
	var surface := Shapes.material(Color.WHITE, 0.6)
	surface.albedo_texture = ImageTexture.create_from_image(image)
	surface.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	surface.uv1_triplanar = true
	surface.uv1_triplanar_sharpness = 150.0
	surface.uv1_scale = Vector3(0.75, 0.75, 0.75)
	surface.emission_enabled = true
	surface.emission = Color("ff00ff")
	surface.emission_energy_multiplier = 0.12
	return surface


## Les matériaux d'un corps, avec leur lueur d'origine : boss.gd les fait blanchir quand le boss est touché.
static func materials(root: Node) -> Array:
	var seen := { }
	var result: Array = []
	for child: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var surface := child.material_override as StandardMaterial3D
		if surface and not seen.has(surface):
			seen[surface] = true
			result.append([surface, surface.emission_enabled, surface.emission, surface.emission_energy_multiplier])
	return result


# --- Corps des boss ------------------------------------------------------------------
# Tous regardent vers +z. Le dictionnaire rendu nomme les pièces que boss.gd anime :
# body (respire), head, jaw (s'ouvre), arms (se lèvent), legs (trottinent), wings (battent),
# spin (roule), jitter (saute par à-coups), orbit (tourne autour), mouth (d'où partent les tirs).

static func build_body(id: String, root: Node3D) -> Dictionary:
	var parts := { }
	match id:
		"reine": parts = _reine(root)
		"bouchon": parts = _bouchon(root)
		"maman_dragon": parts = _dragon(root)
		"yeti": parts = _yeti(root)
		"papy_jarder": parts = _papy(root)
		"le_bug": parts = _bug(root)
		"mme_chiffre": parts = _chiffre(root)
		_: parts = _mamie(root)
	parts["mats"] = materials(root)
	return parts


static func _reine(root: Node3D) -> Dictionary:
	var shell := Shapes.material(Color("8f44b0"), 0.32, 0.1)
	var belly := Shapes.material(Color("d39ae8"), 0.5)
	var dark := Shapes.material(Color("2a1233"))
	var white := Shapes.material(Color("fff6ea"), 0.35)
	var gold := Shapes.material(Data.GOLD, 0.25, 0.6, 0.7)
	var body := group(root, Vector3(0, 1.5, 0))
	Shapes.ball(body, 1.6, Vector3.ZERO, shell, 2.6)
	Shapes.ball(body, 1.3, Vector3(0, -0.3, 0.5), belly, 1.8)
	for x: float in [-0.6, 0.6]:
		eye(body, 0.42, Vector3(x, 0.55, 1.2), 0.5)
		var brow := Shapes.box(body, Vector3(0.7, 0.16, 0.2), Vector3(x, 1.0, 1.32), dark)
		brow.rotation.z = -signf(x) * 0.5
		Shapes.ball(body, 0.2, Vector3(x * 1.65, 0.15, 1.05), Shapes.material(Color("ff9ad5"), 0.4, 0.5))
	Shapes.ball(body, 0.78, Vector3(0, -0.2, 1.22), dark, 0.75)
	for i in range(6):
		var fang := cyl(body, 0.09, 0.0, 0.3, Vector3((i - 2.5) * 0.2, 0.0, 1.72 - absf(i - 2.5) * 0.06), white, 8)
		fang.rotation.z = (i % 2) * 0.16 - 0.08
	var jaw := group(body, Vector3(0, -0.38, 0.95))
	Shapes.ball(jaw, 0.82, Vector3(0, -0.12, 0.32), shell, 0.5)
	for i in range(5):
		cyl(jaw, 0.0, 0.09, 0.28, Vector3((i - 2.0) * 0.22, 0.14, 0.82 - absf(i - 2.0) * 0.07), white, 8)
	var crown := group(body, Vector3(0, 1.28, 0.1))
	crown.rotation.z = 0.12
	cyl(crown, 0.58, 0.5, 0.3, Vector3.ZERO, gold, 24)
	for i in range(6):
		var angle := i * TAU / 6.0
		cyl(crown, 0.0, 0.13, 0.42, Vector3(cos(angle) * 0.5, 0.34, sin(angle) * 0.5), gold, 8)
		Shapes.ball(crown, 0.07, Vector3(cos(angle + 0.52) * 0.56, 0.0, sin(angle + 0.52) * 0.56), Shapes.material(Data.HOT, 0.2, 1.4))
	var legs: Array = []
	for side: float in [-1.0, 1.0]:
		for z: float in [-0.75, 0.0, 0.75]:
			var leg := group(root, Vector3(side * 1.15, 0.85, z))
			var bone := Shapes.box(leg, Vector3(0.2, 1.05, 0.2), Vector3(side * 0.32, -0.4, 0), dark)
			bone.rotation.z = side * 0.62
			legs.append(leg)
	return { "body": body, "jaw": jaw, "legs": legs, "head": crown, "mouth": Vector3(0, 1.3, 1.5) }


static func _bouchon(root: Node3D) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var fat := Shapes.material(Color("9a8a4c"), 0.28, 0.05)
	var fat_light := Shapes.material(Color("b8a860"), 0.25, 0.05)
	var wipe := Shapes.material(Color("eef2ec"), 0.9)
	var dark := Shapes.material(Color("241a12"))
	var china := Shapes.material(Color("f6f8fa"), 0.15)
	var body := group(root)
	Shapes.ball(body, 2.35, Vector3(0, 0.8, 0), fat, 2.9)
	Shapes.ball(body, 1.85, Vector3(0, 1.95, 0.05), fat_light, 2.3)
	Shapes.ball(body, 1.3, Vector3(0, 3.0, 0.1), fat, 1.7)
	for i in range(16):
		var angle := rng.randf() * TAU
		var high := rng.randf_range(0.3, 2.9)
		var wide := lerpf(2.3, 1.15, high / 3.0)
		var at := Vector3(cos(angle) * wide, high, sin(angle) * wide)
		if i % 3 == 0:
			Shapes.ball(body, rng.randf_range(0.22, 0.4), at * 0.98, Shapes.material(Color("cdb86a"), 0.2, 0.08))
		elif i % 3 == 1:
			var sheet := Shapes.box(body, Vector3(0.95, 0.06, 0.62), at, wipe)
			sheet.rotation = Vector3(rng.randf_range(-0.8, 0.8), angle, rng.randf_range(-0.9, 0.9))
		else:
			var swab := group(body, at)
			swab.rotation = Vector3(rng.randf_range(-1.0, 1.0), angle, rng.randf_range(0.3, 1.3))
			cyl(swab, 0.04, 0.04, 1.2, Vector3.ZERO, Shapes.material(Color("7ab8e8")), 6)
			Shapes.ball(swab, 0.1, Vector3(0, 0.6, 0), wipe)
			Shapes.ball(swab, 0.1, Vector3(0, -0.6, 0), wipe)
	for x: float in [-0.52, 0.52]:
		eye(body, 0.36, Vector3(x, 3.1, 1.08), 0.45)
		var lid := Shapes.ball(body, 0.39, Vector3(x, 3.24, 1.08), fat_light, 0.5)
		lid.rotation.z = -signf(x) * 0.3
	Shapes.ball(body, 0.85, Vector3(0, 2.25, 1.45), dark, 0.7)
	for i in range(4):
		var tooth := Shapes.box(body, Vector3(0.16, 0.22, 0.1), Vector3((i - 1.5) * 0.32, 2.5 - (i % 2) * 0.04, 1.86), Shapes.material(Color("e8dc9a")))
		tooth.rotation.z = (i % 2) * 0.3 - 0.15
	var jaw := group(body, Vector3(0, 2.0, 1.2))
	Shapes.ball(jaw, 0.9, Vector3(0, -0.12, 0.3), fat_light, 0.45)
	var hat := group(body, Vector3(0, 3.92, 0.0))
	hat.rotation = Vector3(-0.18, 0.3, 0.16)
	var bowl := Shapes.ball(hat, 0.72, Vector3(0, 0.02, 0.1), china, 0.75)
	bowl.scale = Vector3(1.0, 1.0, 1.25)
	var seat := torus(hat, 0.5, 0.78, Vector3(0, 0.36, 0.14), china)
	seat.scale = Vector3(1.0, 0.5, 1.25)
	Shapes.box(hat, Vector3(1.15, 0.85, 0.42), Vector3(0, 0.7, -0.82), china)
	Shapes.box(hat, Vector3(0.22, 0.08, 0.1), Vector3(0.36, 1.0, -0.58), Shapes.material(Color("c9ced6"), 0.2, 0.0, 0.8))
	var arms: Array = []
	for side: float in [-1.0, 1.0]:
		var arm := group(body, Vector3(side * 1.75, 2.1, 0.3))
		var flesh := Shapes.pill(arm, 0.42, 1.9, Vector3(side * 0.45, -0.55, 0.2), fat_light)
		flesh.rotation.z = side * 0.55
		Shapes.ball(arm, 0.5, Vector3(side * 0.95, -1.3, 0.3), fat)
		arms.append(arm)
	var flies := group(root, Vector3(0, 4.5, 0))
	for i in range(5):
		Shapes.ball(flies, 0.07, Vector3(cos(i * 1.3) * (1.2 + i * 0.15), sin(i * 2.1) * 0.4, sin(i * 1.3) * (1.2 + i * 0.15)), dark)
	return { "body": body, "jaw": jaw, "arms": arms, "orbit": [flies], "head": hat, "mouth": Vector3(0, 2.3, 2.0) }


static func _dragon(root: Node3D) -> Dictionary:
	var scale_red := Shapes.material(Color("d8453a"), 0.4, 0.06)
	var scale_dark := Shapes.material(Color("a02c30"), 0.45)
	var cream := Shapes.material(Color("f6c27a"), 0.55)
	var horn := Shapes.material(Color("f2e6c8"), 0.4)
	var dark := Shapes.material(Color("2a1018"))
	var body := group(root)
	var trunk := Shapes.ball(body, 1.4, Vector3(0, 1.55, -0.2), scale_red)
	trunk.scale = Vector3(1.0, 0.92, 1.3)
	var chest := Shapes.ball(body, 1.12, Vector3(0, 1.32, 0.28), cream)
	chest.scale = Vector3(0.9, 0.85, 1.2)
	for i in range(5):
		cyl(body, 0.0, 0.2, 0.55, Vector3(0, 2.75 - i * 0.14, -0.3 - i * 0.42), scale_dark, 8)
	var tail_at := [Vector3(0, 1.15, -1.75), Vector3(0, 0.85, -2.45), Vector3(0, 0.65, -3.05), Vector3(0, 0.55, -3.55)]
	for i in range(4):
		Shapes.ball(body, 0.62 - i * 0.12, tail_at[i], scale_red)
	var tip := prism(body, Vector3(0.7, 0.7, 0.12), Vector3(0, 0.6, -4.0), scale_dark)
	tip.rotation.x = -PI / 2.0
	var legs: Array = []
	for x: float in [-0.95, 0.95]:
		for z: float in [-0.9, 0.7]:
			var leg := group(root, Vector3(x, 0.9, z))
			Shapes.pill(leg, 0.36, 1.0, Vector3(0, -0.42, 0), scale_dark)
			for k in range(3):
				cyl(leg, 0.0, 0.07, 0.24, Vector3((k - 1) * 0.18, -0.84, 0.32), horn, 6).rotation.x = PI / 2.0
			legs.append(leg)
	Shapes.ball(body, 0.66, Vector3(0, 2.35, 0.85), scale_red)
	Shapes.ball(body, 0.56, Vector3(0, 2.95, 1.25), scale_red)
	var head := group(body, Vector3(0, 3.5, 1.55))
	var skull := Shapes.ball(head, 0.66, Vector3.ZERO, scale_red)
	skull.scale = Vector3(1.0, 0.88, 1.12)
	Shapes.box(head, Vector3(0.7, 0.42, 0.85), Vector3(0, -0.06, 0.72), scale_red)
	for x: float in [-0.2, 0.2]:
		Shapes.ball(head, 0.07, Vector3(x, 0.1, 1.14), dark)
		cyl(head, 0.0, 0.13, 0.7, Vector3(x * 1.7, 0.62, -0.28), horn, 8).rotation.x = -0.5
	for x: float in [-0.36, 0.36]:
		Shapes.ball(head, 0.17, Vector3(x, 0.24, 0.4), Shapes.material(Color("ffe14a"), 0.2, 1.6))
		Shapes.box(head, Vector3(0.05, 0.22, 0.05), Vector3(x, 0.24, 0.56), dark)
		var brow := Shapes.box(head, Vector3(0.42, 0.1, 0.16), Vector3(x, 0.46, 0.42), scale_dark)
		brow.rotation.z = -signf(x) * 0.45
	for i in range(3):
		var curler := cyl(head, 0.14, 0.14, 0.5, Vector3((i - 1) * 0.32, 0.6, 0.02), Shapes.material(Color("ff9ad5"), 0.5, 0.2), 10)
		curler.rotation.z = PI / 2.0
	var jaw := group(head, Vector3(0, -0.3, 0.3))
	Shapes.box(jaw, Vector3(0.6, 0.14, 0.82), Vector3(0, -0.06, 0.4), scale_dark)
	for i in range(4):
		cyl(jaw, 0.0, 0.06, 0.2, Vector3((i - 1.5) * 0.15, 0.1, 0.72), horn, 6)
	var wings: Array = []
	for side: float in [-1.0, 1.0]:
		var wing := group(body, Vector3(side * 0.85, 2.45, -0.45))
		wing.rotation.y = side * 0.35
		var sail := prism(wing, Vector3(2.9, 2.0, 0.08), Vector3(side * 1.45, 0.55, 0), Shapes.material(Color("b8323a"), 0.6), 0.0 if side < 0.0 else 1.0)
		sail.rotation.x = -0.25
		Shapes.box(wing, Vector3(3.0, 0.14, 0.14), Vector3(side * 1.45, -0.42, 0.04), scale_dark)
		wings.append(wing)
	var apron := group(body, Vector3(0, 1.3, 1.62))
	apron.rotation.x = -0.12
	Shapes.box(apron, Vector3(1.25, 1.1, 0.06), Vector3.ZERO, Shapes.material(Color("fff4f8"), 0.9))
	text(apron, "MAMAN\nN°1", Vector3(0, 0, 0.05), 0.3, Color("ff4a8a"), Color.TRANSPARENT)
	return { "body": body, "head": head, "jaw": jaw, "wings": wings, "legs": legs, "mouth": Vector3(0, 3.3, 2.6) }


static func _yeti(root: Node3D) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var fur := Shapes.material(Color("f4f8fc"), 0.95)
	var fur_blue := Shapes.material(Color("cfe6f6"), 0.95)
	var face := Shapes.material(Color("8cc0e2"), 0.6)
	var dark := Shapes.material(Color("1d2a3a"))
	var vest := Shapes.material(Color("dcf23c"), 0.7, 0.35)
	var band := Shapes.material(Color("eef2f6"), 0.2, 0.3, 0.6)
	var body := group(root)
	Shapes.ball(body, 1.42, Vector3(0, 1.75, 0), fur, 3.1)
	for i in range(14):
		var angle := rng.randf() * TAU
		var high := rng.randf_range(0.5, 3.0)
		var wide := 1.4 * sqrt(maxf(0.05, 1.0 - pow((high - 1.75) / 1.55, 2.0)))
		Shapes.ball(body, rng.randf_range(0.25, 0.42), Vector3(cos(angle) * wide, high, sin(angle) * wide), fur_blue if i % 2 == 0 else fur)
	cyl(body, 1.36, 1.46, 1.25, Vector3(0, 1.95, 0), vest, 28)
	for y: float in [1.6, 2.2]:
		cyl(body, 1.44, 1.47, 0.14, Vector3(0, y, 0), band, 28)
	text(body, "DÉLÉGUÉ", Vector3(0, 1.9, 1.49), 0.26, Color("1d2a3a"), Color.TRANSPARENT)
	var head := group(body, Vector3(0, 3.35, 0.12))
	Shapes.ball(head, 0.88, Vector3.ZERO, fur)
	var mask := Shapes.ball(head, 0.64, Vector3(0, -0.06, 0.5), face)
	mask.scale = Vector3(1.0, 0.95, 0.55)
	for x: float in [-0.26, 0.26]:
		Shapes.ball(head, 0.11, Vector3(x, 0.08, 0.82), dark)
		var brow := Shapes.box(head, Vector3(0.42, 0.14, 0.14), Vector3(x, 0.3, 0.82), fur)
		brow.rotation.z = -signf(x) * 0.5
	dome(head, 0.8, Vector3(0, 0.36, -0.05), Shapes.material(Color("e8453a"), 0.9), 0.62)
	Shapes.ball(head, 0.2, Vector3(0, 1.02, -0.05), fur)
	var jaw := group(head, Vector3(0, -0.34, 0.55))
	Shapes.box(jaw, Vector3(0.55, 0.2, 0.18), Vector3(0, 0, 0.22), dark)
	for x: float in [-0.17, 0.17]:
		cyl(jaw, 0.0, 0.07, 0.24, Vector3(x, 0.16, 0.26), fur, 6)
	var arms: Array = []
	for side: float in [-1.0, 1.0]:
		var arm := group(body, Vector3(side * 1.35, 2.75, 0.05))
		var limb := Shapes.pill(arm, 0.4, 2.0, Vector3(side * 0.4, -0.8, 0.25), fur)
		limb.rotation.z = side * 0.35
		limb.rotation.x = -0.3
		arms.append(arm)
		if side > 0.0:
			var horn := group(arm, Vector3(0.62, -1.5, 0.75))
			horn.rotation.x = PI / 2.0
			cyl(horn, 0.5, 0.14, 0.95, Vector3(0, 0.3, 0), Shapes.material(Color("e8453a"), 0.4, 0.15), 20)
			cyl(horn, 0.54, 0.5, 0.1, Vector3(0, 0.8, 0), Shapes.material(Color("fff6ea"), 0.4), 20)
			cyl(horn, 0.12, 0.12, 0.4, Vector3(0, -0.36, 0), dark, 10)
		else:
			var picket := group(arm, Vector3(-0.72, -1.3, 0.6))
			Shapes.box(picket, Vector3(0.1, 2.6, 0.1), Vector3(0, 1.0, 0), Shapes.material(Color("8a5a3c")))
			Shapes.box(picket, Vector3(1.5, 0.85, 0.08), Vector3(0, 2.2, 0.04), Shapes.material(Color("fff6ea"), 0.9))
			text(picket, "EN GRÈVE", Vector3(0, 2.2, 0.1), 0.3, Color("d8322a"), Color.TRANSPARENT)
	var legs: Array = []
	for x: float in [-0.6, 0.6]:
		var leg := group(root, Vector3(x, 0.55, 0.1))
		Shapes.pill(leg, 0.42, 1.0, Vector3(0, -0.1, 0), fur)
		Shapes.ball(leg, 0.46, Vector3(0, -0.4, 0.3), fur_blue, 0.5)
		legs.append(leg)
	return { "body": body, "head": head, "jaw": jaw, "arms": arms, "legs": legs, "mouth": Vector3(0.9, 2.2, 1.8) }


static func _papy(root: Node3D) -> Dictionary:
	var stone := Shapes.material(Color("74ae4c"), 0.55, 0.04)
	var moss := Shapes.material(Color("4a7c34"), 0.95)
	var hair := Shapes.material(Color("f6f4ee"), 0.9)
	var dark := Shapes.material(Color("1d2a16"))
	var spin := group(root, Vector3(0, 1.85, 0))
	var body := group(spin)
	gem(body, 21, 1.95, Vector3.ZERO, stone)
	for i in range(9):
		var dir := Vector3(sin(i * 2.4) * cos(i * 1.1), cos(i * 2.4) * 0.9, -absf(sin(i * 1.7)) + 0.25).normalized()
		var patch := Shapes.ball(body, 0.6, dir * 1.62, moss, 0.5)
		patch.basis = Basis(Quaternion(Vector3.UP, dir))
	for x: float in [-0.6, 0.6]:
		eye(body, 0.24, Vector3(x, 0.48, 1.55), 0.5)
		var brow := Shapes.ball(body, 0.36, Vector3(x * 1.05, 0.88, 1.5), hair, 0.36)
		brow.scale = Vector3(1.3, 1.0, 0.8)
		brow.rotation.z = signf(x) * 0.35
		var whisker := Shapes.ball(body, 0.5, Vector3(x * 1.08, -0.22, 1.66), hair, 0.5)
		whisker.scale = Vector3(1.55, 1.0, 0.7)
		whisker.rotation.z = -signf(x) * 0.42
	Shapes.ball(body, 0.3, Vector3(0, 0.12, 1.86), Shapes.material(Color("5c9440"), 0.5))
	var jaw := group(body, Vector3(0, -0.5, 1.5))
	Shapes.ball(jaw, 0.36, Vector3(0, -0.12, 0.12), dark, 0.36)
	var cap := group(body, Vector3(0.15, 1.78, 0.25))
	cap.rotation = Vector3(0.25, 0, -0.2)
	cyl(cap, 0.95, 1.05, 0.2, Vector3.ZERO, Shapes.material(Color("2c3a5a"), 0.9), 24)
	Shapes.ball(cap, 0.12, Vector3(0, 0.14, 0), Shapes.material(Color("2c3a5a"), 0.9))
	var pipe := group(body, Vector3(0.5, -0.42, 1.75))
	pipe.rotation.y = -0.5
	cyl(pipe, 0.05, 0.05, 0.7, Vector3(0, 0, 0.35), Shapes.material(Color("5a3a24")), 8).rotation.x = PI / 2.0
	cyl(pipe, 0.16, 0.12, 0.26, Vector3(0, 0.08, 0.72), Shapes.material(Color("5a3a24")), 10)
	Shapes.ball(pipe, 0.1, Vector3(0, 0.2, 0.72), Shapes.material(Color("ff9a4a"), 0.4, 1.8))
	var cane := group(root, Vector3(2.25, 0.0, 0.5))
	cyl(cane, 0.07, 0.07, 2.2, Vector3(0, 1.1, 0), Shapes.material(Color("7a4e2c")), 8)
	torus(cane, 0.16, 0.3, Vector3(0, 2.2, -0.22), Shapes.material(Color("7a4e2c"))).rotation.z = PI / 2.0
	return { "body": body, "spin": spin, "jaw": jaw, "head": cap, "orbit": [], "mouth": Vector3(0, 1.6, 2.0), "prop": cane }


static func _bug(root: Node3D) -> Dictionary:
	var missing := checker()
	var plain := Shapes.material(Color("c8ccd4"), 0.6)
	var body := group(root)
	var cubes: Array = []
	cubes.append(Shapes.box(body, Vector3(1.5, 1.5, 1.2), Vector3(0, 1.75, 0), missing))
	var head := group(body, Vector3(0, 3.05, 0))
	cubes.append(Shapes.box(head, Vector3(1.05, 1.05, 1.05), Vector3.ZERO, missing))
	Shapes.box(head, Vector3(0.34, 0.34, 0.06), Vector3(-0.26, 0.12, 0.54), glow(Color.WHITE, 1.6))
	Shapes.box(head, Vector3(0.16, 0.16, 0.06), Vector3(0.28, 0.2, 0.54), glow(Color.WHITE, 1.6))
	Shapes.box(head, Vector3(0.1, 0.1, 0.07), Vector3(-0.22, 0.08, 0.56), Shapes.material(Color.BLACK))
	Shapes.box(head, Vector3(0.06, 0.06, 0.07), Vector3(0.3, 0.2, 0.56), Shapes.material(Color.BLACK))
	var jaw := group(head, Vector3(0, -0.3, 0.5))
	Shapes.box(jaw, Vector3(0.5, 0.08, 0.08), Vector3(0, 0, 0.05), glow(Color("ff3030"), 1.8))
	var arms: Array = []
	for side: float in [-1.0, 1.0]:
		var arm := group(body, Vector3(side * 0.75, 2.25, 0))
		cubes.append(Shapes.box(arm, Vector3(1.5, 0.46, 0.46), Vector3(side * 0.8, 0, 0), missing))
		cubes.append(Shapes.box(arm, Vector3(0.62, 0.62, 0.62), Vector3(side * 1.75, 0, 0), plain if side > 0.0 else missing))
		arms.append(arm)
		cubes.append(Shapes.box(body, Vector3(0.56, 0.95, 0.56), Vector3(side * 0.42, 0.5, 0), missing))
	var bits := group(root, Vector3(0, 2.2, 0))
	for i in range(7):
		var size := 0.22 + (i % 3) * 0.1
		var bit := Shapes.box(bits, Vector3.ONE * size, Vector3(cos(i * 0.9) * (1.9 + (i % 2) * 0.5), sin(i * 1.7) * 1.3, sin(i * 0.9) * (1.9 + (i % 2) * 0.5)), missing if i % 3 != 0 else glow(Color("40ff80"), 1.4))
		cubes.append(bit)
	for axis in range(3):
		var size := Vector3(0.07, 0.07, 0.07)
		size[axis] = 1.3
		var at := Vector3.ZERO
		at[axis] = 0.65
		Shapes.box(root, size, at + Vector3(0, 0.06, 0), glow([Color("ff4040"), Color("60ff60"), Color("4080ff")][axis], 1.5))
	var tag := text(root, "boss_06 (Clone) (1)", Vector3(0, 4.15, 0), 0.26, Color("fffcf0"), Color("101010"))
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	return { "body": body, "head": head, "jaw": jaw, "arms_t": arms, "jitter": cubes, "orbit": [bits], "mouth": Vector3(0, 2.2, 1.0) }


static func _chiffre(root: Node3D) -> Dictionary:
	var wood := Shapes.material(Color("8a5a3c"), 0.6)
	var wood_dark := Shapes.material(Color("6a422c"), 0.7)
	var suit := Shapes.material(Color("5a6274"), 0.8)
	var skin := Shapes.material(Color("f2c8a8"), 0.7)
	var hair := Shapes.material(Color("4a3f4c"), 0.5)
	var red := Shapes.material(Color("c9304a"), 0.4)
	var paper := Shapes.material(Color("f6f2e6"), 0.9)
	var brass := Shapes.material(Data.GOLD, 0.3, 0.3, 0.7)
	var body := group(root, Vector3(0, 0.6, 0))
	Shapes.box(body, Vector3(3.0, 0.16, 1.5), Vector3(0, 0.82, 0.55), wood)
	Shapes.box(body, Vector3(2.9, 0.8, 0.1), Vector3(0, 0.36, 1.22), wood_dark)
	for x: float in [-1.05, 1.05]:
		Shapes.box(body, Vector3(0.75, 0.78, 1.3), Vector3(x, 0.36, 0.55), wood_dark)
		cyl(body, 0.2, 0.32, 0.3, Vector3(x, -0.2, 0.55), Shapes.material(Color("3a3e4a"), 0.4, 0.0, 0.6), 12)
		Shapes.ball(body, 0.22, Vector3(x, -0.4, 0.55), glow(Color("7ad8ff"), 2.2), 0.3)
	text(body, "Mme CHIFFRE", Vector3(0, 0.5, 1.28), 0.24, Data.GOLD, Color.TRANSPARENT)
	text(body, "URSSAF · GUICHET 3 · FERMÉ", Vector3(0, 0.2, 1.28), 0.13, Color("f6f2e6"), Color.TRANSPARENT)
	for i in range(3):
		Shapes.box(body, Vector3(0.6, 0.12 + i * 0.1, 0.45), Vector3(0.95 - i * 0.05, 0.96 + i * 0.05, 0.75 - i * 0.2), paper).rotation.y = i * 0.3
	cyl(body, 0.04, 0.04, 0.5, Vector3(-1.1, 1.15, 0.85), brass, 6)
	var shade := cyl(body, 0.16, 0.16, 0.5, Vector3(-1.1, 1.42, 0.85), glow(Color("58e89a"), 1.5), 10)
	shade.rotation.z = PI / 2.0
	Shapes.box(body, Vector3(0.5, 0.08, 0.34), Vector3(-0.35, 0.94, 0.9), Shapes.material(Color("20263a"), 0.4))
	Shapes.box(body, Vector3(1.05, 1.25, 0.6), Vector3(0, 1.5, -0.42), suit)
	Shapes.box(body, Vector3(1.4, 0.26, 0.66), Vector3(0, 2.0, -0.42), suit)
	Shapes.box(body, Vector3(0.3, 0.6, 0.05), Vector3(0, 1.75, -0.1), paper)
	var head := group(body, Vector3(0, 2.52, -0.36))
	Shapes.ball(head, 0.44, Vector3.ZERO, skin)
	Shapes.ball(head, 0.47, Vector3(0, 0.1, -0.1), hair)
	Shapes.ball(head, 0.27, Vector3(0, 0.52, -0.12), hair)
	for x: float in [-0.19, 0.19]:
		var rim := torus(head, 0.13, 0.19, Vector3(x, 0.02, 0.4), red)
		rim.rotation.x = PI / 2.0
		var lens := cyl(head, 0.13, 0.13, 0.02, Vector3(x, 0.02, 0.4), glow(Color("f4fbff"), 1.7), 14)
		lens.rotation.x = PI / 2.0
		var brow := Shapes.box(head, Vector3(0.26, 0.05, 0.06), Vector3(x, 0.24, 0.4), hair)
		brow.rotation.z = -signf(x) * 0.4
	var jaw := group(head, Vector3(0, -0.24, 0.36))
	Shapes.box(jaw, Vector3(0.2, 0.06, 0.08), Vector3(0, 0, 0.04), red)
	var arm := group(body, Vector3(0.72, 2.0, -0.4))
	var sleeve := Shapes.pill(arm, 0.17, 1.0, Vector3(0.1, 0.35, 0.3), suit)
	sleeve.rotation.x = 0.7
	var stamp := group(arm, Vector3(0.1, 0.85, 0.65))
	cyl(stamp, 0.1, 0.1, 0.45, Vector3(0, 0.2, 0), wood_dark, 10)
	Shapes.box(stamp, Vector3(0.5, 0.2, 0.36), Vector3(0, -0.1, 0), red)
	var other := Shapes.pill(body, 0.17, 0.95, Vector3(-0.72, 1.35, 0.1), suit)
	other.rotation.x = 1.1
	return { "body": body, "head": head, "jaw": jaw, "arms": [arm], "mouth": Vector3(0, 1.9, 1.4) }


static func _mamie(root: Node3D) -> Dictionary:
	var steel := Shapes.material(Color("6e7686"), 0.35, 0.0, 0.7)
	var dark := Shapes.material(Color("2a2630"), 0.6)
	var chair := Shapes.material(Color("d87a9a"), 0.9)
	var chair_dark := Shapes.material(Color("a8546e"), 0.9)
	var lace := Shapes.material(Color("fff6ea"), 0.9)
	var cardigan := Shapes.material(Color("b89ad8"), 0.9)
	var skin := Shapes.material(Color("f2c8a8"), 0.7)
	var hair := Shapes.material(Color("eceaf2"), 0.6)
	var needle := Shapes.material(Color("e6eef4"), 0.2, 0.25, 0.8)
	var body := group(root)
	Shapes.box(body, Vector3(1.8, 0.5, 2.3), Vector3(0, 0.5, 0), steel)
	for x: float in [-1.0, 1.0]:
		for z: float in [-0.75, 0.75]:
			cyl(body, 0.36, 0.36, 0.26, Vector3(x, 0.36, z), dark, 14).rotation.z = PI / 2.0
	Shapes.box(body, Vector3(2.0, 0.3, 0.2), Vector3(0, 0.5, 1.25), dark)
	for i in range(5):
		cyl(body, 0.0, 0.13, 0.5, Vector3((i - 2) * 0.42, 0.5, 1.55), steel, 8).rotation.x = PI / 2.0
	for x: float in [-0.62, 0.62]:
		var pipe := cyl(body, 0.15, 0.15, 1.0, Vector3(x, 1.1, -1.2), steel, 10)
		pipe.rotation.x = -0.6
		Shapes.ball(body, 0.17, Vector3(x, 1.52, -1.5), glow(Color("ff9a3a"), 2.2))
	Shapes.box(body, Vector3(1.4, 0.32, 1.25), Vector3(0, 0.95, 0), chair)
	Shapes.box(body, Vector3(1.4, 1.7, 0.32), Vector3(0, 1.8, -0.58), chair)
	Shapes.box(body, Vector3(1.0, 0.4, 0.05), Vector3(0, 2.5, -0.4), lace)
	for x: float in [-0.76, 0.76]:
		Shapes.box(body, Vector3(0.24, 0.5, 1.15), Vector3(x, 1.25, 0), chair_dark)
	for i in range(8):
		Shapes.ball(body, 0.08, Vector3(sin(i * 2.3) * 0.55, 1.4 + (i % 4) * 0.3, -0.41), Shapes.material(Color("fff0a8"), 0.6, 0.3))
	var torso := Shapes.ball(body, 0.62, Vector3(0, 1.62, 0.05), cardigan)
	torso.scale = Vector3(1.0, 1.1, 0.9)
	Shapes.ball(body, 0.3, Vector3(0.3, 1.3, 0.5), Shapes.material(Color("ff7ab0"), 0.8, 0.15))
	for x: float in [-0.22, 0.22]:
		Shapes.box(body, Vector3(0.24, 0.16, 0.42), Vector3(x, 1.02, 0.8), Shapes.material(Color("7a4a8a"), 0.9))
	var head := group(body, Vector3(0, 2.5, 0.16))
	Shapes.ball(head, 0.44, Vector3.ZERO, skin)
	Shapes.ball(head, 0.47, Vector3(0, 0.1, -0.12), hair)
	Shapes.ball(head, 0.24, Vector3(0, 0.56, -0.1), hair)
	for x: float in [-0.17, 0.17]:
		torus(head, 0.1, 0.14, Vector3(x, 0.03, 0.41), Shapes.material(Data.GOLD, 0.3, 0.3, 0.8)).rotation.x = PI / 2.0
		Shapes.ball(head, 0.045, Vector3(x, 0.03, 0.4), Shapes.material(Color("1d1528")))
		Shapes.ball(head, 0.09, Vector3(x * 1.7, -0.12, 0.33), Shapes.material(Color("ff9aa8"), 0.6, 0.2))
		var brow := Shapes.box(head, Vector3(0.2, 0.05, 0.05), Vector3(x, 0.2, 0.4), hair)
		brow.rotation.z = -signf(x) * 0.5
	var jaw := group(head, Vector3(0, -0.22, 0.34))
	Shapes.box(jaw, Vector3(0.3, 0.1, 0.1), Vector3(0, 0, 0.05), Shapes.material(Color("fffdf6"), 0.2, 0.2))
	var arms: Array = []
	for side: float in [-1.0, 1.0]:
		var arm := group(body, Vector3(side * 0.58, 1.95, 0.1))
		arm.rotation.y = -side * 0.32
		var sleeve := Shapes.pill(arm, 0.15, 0.8, Vector3(0, -0.1, 0.32), cardigan)
		sleeve.rotation.x = PI / 2.0 - 0.3
		var spike := group(arm, Vector3(0, 0.02, 0.7))
		spike.rotation.x = -0.25
		cyl(spike, 0.055, 0.055, 3.3, Vector3(0, 0, 1.3), needle, 8).rotation.x = PI / 2.0
		cyl(spike, 0.0, 0.055, 0.35, Vector3(0, 0, 3.12), needle, 8).rotation.x = PI / 2.0
		Shapes.ball(spike, 0.11, Vector3(0, 0, -0.38), Shapes.material(Color("ff7ab0"), 0.5, 0.2))
		arms.append(arm)
	return { "body": body, "head": head, "jaw": jaw, "arms_z": arms, "mouth": Vector3(0, 2.3, 1.2) }


# --- Petits ennemis, projectiles, objets qui tombent, zones -----------------------------

static func build_minion(look: String, root: Node3D) -> Dictionary:
	var legs: Array = []
	var body := group(root)
	match look:
		"grignote":
			var shell := Shapes.material(Color("9a4fb8"), 0.3, 0.12)
			var dark := Shapes.material(Color("2a1233"))
			Shapes.ball(body, 0.46, Vector3(0, 0.45, 0), shell, 0.66)
			Shapes.ball(body, 0.07, Vector3(-0.2, 0.52, 0.34), Shapes.material(Color("ff9ad5"), 0.4, 0.6))
			for x: float in [-0.15, 0.15]:
				eye(body, 0.13, Vector3(x, 0.62, 0.3), 0.5)
			for i in range(4):
				Shapes.box(body, Vector3(0.07, 0.11, 0.05), Vector3((i - 1.5) * 0.1, 0.36, 0.4), Shapes.material(Color.WHITE)).rotation.z = (i % 2) * 0.25
			for i in range(6):
				legs.append(Shapes.box(root, Vector3(0.07, 0.3, 0.07), Vector3((i % 3 - 1) * 0.28, 0.15, 0.2 if i < 3 else -0.2), dark))
		"camarade":
			var fur := Shapes.material(Color("f4f8fc"), 0.95)
			Shapes.ball(body, 0.44, Vector3(0, 0.5, 0), fur, 0.95)
			cyl(body, 0.43, 0.46, 0.34, Vector3(0, 0.5, 0), Shapes.material(Color("dcf23c"), 0.7, 0.35), 16)
			for x: float in [-0.13, 0.13]:
				Shapes.ball(body, 0.05, Vector3(x, 0.78, 0.33), Shapes.material(Color("1d2a3a")))
			Shapes.box(body, Vector3(0.05, 1.0, 0.05), Vector3(0.42, 0.9, 0.1), Shapes.material(Color("8a5a3c")))
			Shapes.box(body, Vector3(0.7, 0.42, 0.05), Vector3(0.42, 1.4, 0.12), Shapes.material(Color("fff6ea"), 0.9))
			text(body, "NON", Vector3(0.42, 1.4, 0.16), 0.26, Color("d8322a"), Color.TRANSPARENT)
			for x: float in [-0.2, 0.2]:
				legs.append(Shapes.box(root, Vector3(0.16, 0.22, 0.2), Vector3(x, 0.11, 0.04), fur))
		"clone":
			var missing := checker()
			Shapes.box(body, Vector3(0.62, 0.62, 0.5), Vector3(0, 0.7, 0), missing)
			Shapes.box(body, Vector3(0.44, 0.44, 0.44), Vector3(0, 1.26, 0), missing)
			Shapes.box(body, Vector3(1.7, 0.2, 0.2), Vector3(0, 0.9, 0), missing)
			Shapes.box(body, Vector3(0.14, 0.14, 0.04), Vector3(-0.1, 1.3, 0.23), glow(Color.WHITE, 1.5))
			for x: float in [-0.17, 0.17]:
				legs.append(Shapes.box(root, Vector3(0.22, 0.4, 0.22), Vector3(x, 0.2, 0), missing))
		_:
			Shapes.ball(body, 0.42, Vector3(0, 0.42, 0), Shapes.material(Color("8a8f9a")))
	return { "body": body, "legs": legs, "mats": materials(root) }


static func build_shot(look: String, size: float, root: Node3D) -> void:
	match look:
		"mud":
			Shapes.ball(root, size, Vector3.ZERO, Shapes.material(Color("7a5c2c"), 0.15, 0.1))
			Shapes.ball(root, size * 0.55, Vector3(size * 0.4, size * 0.3, 0), Shapes.material(Color("9aa83c"), 0.15, 0.25))
		"snow":
			Shapes.ball(root, size, Vector3.ZERO, Shapes.material(Color("f4fbff"), 0.6, 0.5))
		"fire":
			Shapes.ball(root, size, Vector3.ZERO, glow(Color("ff7a2a"), 2.2))
			Shapes.ball(root, size * 0.55, Vector3.ZERO, glow(Color("ffe27a"), 2.6))
		"paper":
			Shapes.box(root, Vector3(size * 1.5, 0.04, size * 2.0), Vector3.ZERO, Shapes.material(Color("fbf8ee"), 0.8, 0.45))
			for i in range(3):
				Shapes.box(root, Vector3(size * 1.1, 0.045, 0.05), Vector3(0, 0, (i - 1) * size * 0.5), Shapes.material(Color("5a6aa0")))
			Shapes.box(root, Vector3(size * 0.5, 0.05, size * 0.3), Vector3(size * 0.3, 0, -size * 0.7), Shapes.material(Color("d8322a"), 0.5, 0.6))
		"glitch":
			Shapes.box(root, Vector3.ONE * size * 1.5, Vector3.ZERO, checker())
			Shapes.box(root, Vector3.ONE * size * 0.8, Vector3(size * 0.7, size * 0.6, 0), glow(Color("ff40ff"), 1.8))
		"wool":
			Shapes.ball(root, size, Vector3.ZERO, Shapes.material(Color("ff7ab0"), 0.9, 0.35))
			for i in range(3):
				var strand := torus(root, size * 0.86, size * 1.04, Vector3.ZERO, Shapes.material(Color("ffc0dc"), 0.9, 0.3))
				strand.rotation = Vector3(i * 1.1, i * 0.7, i * 2.0)
		"teeth":
			var gum := Shapes.material(Color("ff8a9a"), 0.4, 0.3)
			var enamel := Shapes.material(Color("fffdf6"), 0.2, 0.5)
			for row: float in [-1.0, 1.0]:
				Shapes.box(root, Vector3(size * 1.9, size * 0.3, size * 1.1), Vector3(0, row * size * 0.5, 0), gum)
				for i in range(5):
					Shapes.box(root, Vector3(size * 0.3, size * 0.36, size * 0.2), Vector3((i - 2) * size * 0.36, row * size * 0.2, size * 0.5), enamel)
		_:
			Shapes.ball(root, size, Vector3.ZERO, glow(Data.HOT, 2.0))


static func build_drop(look: String, size: float, root: Node3D) -> void:
	match look:
		"fire":
			Shapes.ball(root, size * 0.55, Vector3(0, size * 0.5, 0), glow(Color("ff7a2a"), 2.4))
			Shapes.ball(root, size * 0.32, Vector3(0, size * 0.5, 0), glow(Color("ffe27a"), 2.8))
			cyl(root, 0.0, size * 0.45, size * 1.6, Vector3(0, size * 1.5, 0), glow(Color("ff5a1a"), 1.6, 0.55), 10)
		"ice":
			cyl(root, size * 0.42, 0.0, size * 1.7, Vector3(0, size * 0.85, 0), Shapes.material(Color("bfe8ff"), 0.1, 0.5), 7)
			cyl(root, size * 0.2, 0.0, size * 0.9, Vector3(size * 0.3, size * 0.6, size * 0.1), Shapes.material(Color("e6f8ff"), 0.1, 0.5), 6)
		"rock":
			gem(root, 5 + int(size * 10.0), size * 0.62, Vector3(0, size * 0.55, 0), Shapes.material(Color("7a9a5c"), 0.7))
		"stamp":
			cyl(root, size * 0.2, size * 0.2, size * 1.0, Vector3(0, size * 1.05, 0), Shapes.material(Color("6a422c")), 10)
			Shapes.ball(root, size * 0.3, Vector3(0, size * 1.6, 0), Shapes.material(Color("6a422c")))
			Shapes.box(root, Vector3(size * 1.3, size * 0.5, size * 0.9), Vector3(0, size * 0.3, 0), Shapes.material(Color("c9304a"), 0.4, 0.2))
		"mud":
			Shapes.ball(root, size * 0.5, Vector3(0, size * 0.4, 0), Shapes.material(Color("7a5c2c"), 0.15, 0.1))
			Shapes.ball(root, size * 0.3, Vector3(size * 0.25, size * 0.65, 0.1), Shapes.material(Color("9aa83c"), 0.15, 0.2))
		_:
			Shapes.ball(root, size * 0.5, Vector3(0, size * 0.5, 0), Shapes.material(Color("4a4450")))


## Flaque, feu ou trou : "r" est le rayon au sol. Rend les pièces à animer.
static func build_zone(look: String, r: float, root: Node3D) -> Dictionary:
	var parts := { "flames": [], "spin": [] }
	match look:
		"mud":
			var puddle := cyl(root, r, r, 0.05, Vector3(0, 0.03, 0), Shapes.material(Color("6a4e24"), 0.08, 0.05), 28)
			puddle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for i in range(4):
				Shapes.ball(root, r * 0.16, Vector3(cos(i * 1.9) * r * 0.5, 0.06, sin(i * 1.9) * r * 0.5), Shapes.material(Color("9aa83c"), 0.1, 0.2), r * 0.12)
		"fire":
			cyl(root, r, r, 0.04, Vector3(0, 0.03, 0), glow(Color("ff5a1a"), 1.3, 0.5), 28)
			for i in range(6):
				var flame := cyl(root, 0.0, r * 0.2, r * 0.75, Vector3(cos(i * 1.05) * r * 0.55, r * 0.36, sin(i * 1.05) * r * 0.55), glow(Color("ff9a3a"), 2.2), 6)
				flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				parts.flames.append(flame)
		"hole":
			cyl(root, r, r, 0.04, Vector3(0, 0.035, 0), Shapes.material(Color.BLACK, 1.0), 28).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var ring := torus(root, r * 0.9, r * 1.02, Vector3(0, 0.06, 0), glow(Color("ff40ff"), 2.0))
			ring.scale.y = 0.3
			parts.spin.append(ring)
		"gas":
			var cloud := Shapes.ball(root, r, Vector3(0, 0.1, 0), glow(Color("b8e84a"), 1.0, 0.3), r * 0.7)
			cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_:
			cyl(root, r, r, 0.04, Vector3(0, 0.03, 0), glow(Data.HOT, 1.2, 0.45), 28)
	return parts


# --- Arènes ------------------------------------------------------------------------------
# Le dictionnaire rendu liste ce que boss.gd fait vivre : spin [nœud, vitesse], bob [nœud, hauteur, vitesse],
# flicker [lumière, énergie], orbit [nœud, rayon, vitesse, hauteur].

static func build_arena(id: String, root: Node3D, radius: float) -> Dictionary:
	var look: Dictionary = BOSSES[id].arena
	var live := { "spin": [], "bob": [], "flicker": [], "orbit": [] }
	var ground := ShaderMaterial.new()
	ground.shader = shader("floor")
	ground.set_shader_parameter("color_a", look.floor[0])
	ground.set_shader_parameter("color_b", look.floor[1])
	ground.set_shader_parameter("color_c", look.floor[2])
	ground.set_shader_parameter("pattern", look.pattern)
	ground.set_shader_parameter("radius", radius)
	ground.set_shader_parameter("glow", look.glow)
	cyl(root, radius, radius - 0.7, 1.6, Vector3(0, -0.8, 0), ground, 72)
	var curb := torus(root, radius - 0.1, radius + 0.34, Vector3(0, -0.03, 0), Shapes.material(look.floor[2].lerp(look.floor[0], 0.35), 0.7))
	curb.scale.y = 0.55
	var below := ShaderMaterial.new()
	below.shader = shader("pit")
	below.set_shader_parameter("color_a", look.pit[0])
	below.set_shader_parameter("color_b", look.pit[1])
	below.set_shader_parameter("color_c", look.pit[2])
	below.set_shader_parameter("kind", look.pit_kind)
	below.set_shader_parameter("power", look.pit_power)
	below.set_shader_parameter("far_color", look.sky)
	var plane := PlaneMesh.new()
	plane.size = Vector2(260, 260)
	var pit := Shapes.piece(root, plane, Vector3(0, look.pit_y, 0), below)
	pit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	match id:
		"reine": _arena_reine(root, radius, rng, live)
		"bouchon": _arena_bouchon(root, radius, rng, live)
		"maman_dragon": _arena_dragon(root, radius, rng, live)
		"yeti": _arena_yeti(root, radius, rng, live)
		"papy_jarder": _arena_papy(root, radius, rng, live)
		"le_bug": _arena_bug(root, radius, rng, live)
		"mme_chiffre": _arena_chiffre(root, radius, rng, live)
		_: _arena_mamie(root, radius, rng, live)
	return live


## Point autour de l'arène. Angle en degrés : 270 = au fond, 90 = côté caméra.
static func _around(degrees: float, distance: float, high: float = 0.0) -> Vector3:
	var angle := deg_to_rad(degrees)
	return Vector3(cos(angle) * distance, high, sin(angle) * distance)


static func _lamp(root: Node3D, at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 1.2
	root.add_child(light)
	return light


## Mur de fond : de gros volumes derrière et sur les côtés, plus bas devant pour ne rien cacher.
static func _backdrop(root: Node3D, radius: float, rng: RandomNumberGenerator, maker: Callable, amount: int = 26) -> void:
	for i in range(amount):
		var degrees := 150.0 + 240.0 * (i + rng.randf_range(-0.3, 0.3)) / amount
		var depth := rng.randf_range(4.5, 15.0)
		var back := clampf(-sin(deg_to_rad(degrees)), 0.0, 1.0)
		maker.call(_around(degrees, radius + depth, 0.0), lerpf(0.5, 1.0, back) * (0.6 + depth / 12.0), rng)
	for i in range(7):
		maker.call(_around(50.0 + i * 13.0 + rng.randf_range(-3.0, 3.0), radius + rng.randf_range(3.0, 6.5), 0.0), 0.22, rng)


static func _arena_reine(root: Node3D, radius: float, rng: RandomNumberGenerator, live: Dictionary) -> void:
	var rock := Shapes.material(Color("4a2e5c"), 0.85)
	var rock_light := Shapes.material(Color("6a4680"), 0.8)
	_backdrop(root, radius, rng, func(at: Vector3, big: float, r: RandomNumberGenerator):
		var pillar := gem(root, r.randi_range(1, 99), 2.6 * big, at + Vector3(0, 2.0 * big - 2.0, 0), rock if r.randf() < 0.6 else rock_light)
		pillar.scale = Vector3(1.0, r.randf_range(1.5, 3.2), 1.0))
	var egg := Shapes.material(Color("f0e2f6"), 0.35, 0.12)
	for i in range(13):
		var at := _around(rng.randf_range(160.0, 380.0), radius + rng.randf_range(1.3, 3.6), -0.2)
		var shell := Shapes.ball(root, rng.randf_range(0.55, 0.85), at + Vector3(0, 0.7, 0), egg, rng.randf_range(1.5, 2.1))
		shell.rotation = Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
		if i % 4 == 0:
			live.flicker.append([_lamp(root, at + Vector3(0, 1.6, 0), Color("ff7ad0"), 1.6, 6.0), 1.6])
	# Ce qu'il reste des stagiaires.
	var pile := group(root, _around(205.0, radius + 2.2, 0.0))
	for i in range(7):
		var helmet := dome(pile, 0.42, Vector3(rng.randf_range(-1.1, 1.1), 0.05 + (i % 3) * 0.22, rng.randf_range(-0.7, 0.7)), Shapes.material(Data.HOT, 0.35))
		helmet.rotation = Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6))
	for i in range(6):
		var bone := Shapes.pill(pile, 0.07, 0.9, Vector3(rng.randf_range(-1.3, 1.3), 0.08, rng.randf_range(-0.9, 0.9)), Shapes.material(Color("f6f0e0")))
		bone.rotation = Vector3(PI / 2.0, rng.randf() * TAU, 0)
	board(root, "STAGIAIRES\n14  12", _around(222.0, radius + 2.4, 2.3), Vector2(3.0, 1.5), Color("8a5a3c"), Color("fff0d8"), 0.3)
	board(root, "CANTINE", _around(318.0, radius + 2.2, 2.0), Vector2(2.6, 0.9), Color("8a5a3c"), Color("fff0d8"), -0.3)
	# Les tribunes : la famille est venue voir maman.
	var stand := group(root, _around(270.0, radius + 3.4, 0.0))
	Shapes.box(stand, Vector3(9.0, 1.2, 1.8), Vector3(0, 0.3, 0), rock_light)
	Shapes.box(stand, Vector3(9.0, 2.4, 1.8), Vector3(0, 0.9, -1.8), rock)
	for i in range(11):
		var fan := group(stand, Vector3(-4.0 + (i % 6) * 1.6 + (0.8 if i >= 6 else 0.0), 1.05 if i < 6 else 2.25, 0.2 if i < 6 else -1.6))
		build_minion("grignote", fan)
		live.bob.append([fan, 0.22, 5.0 + (i % 4) * 1.3])
	var banner := group(stand, Vector3(0, 4.4, -2.4))
	banner.rotation.x = -0.3
	Shapes.box(banner, Vector3(7.5, 1.2, 0.08), Vector3.ZERO, Shapes.material(Color("fff0d8"), 0.9))
	text(banner, "ALLEZ MAMAN ! BOUFFE-LE !", Vector3(0, 0, 0.06), 0.62, Color("8f44b0"), Color.TRANSPARENT)
	for x: float in [-3.7, 3.7]:
		Shapes.box(stand, Vector3(0.14, 3.6, 0.14), Vector3(x, 2.7, -2.5), Shapes.material(Color("5a3a24")))


static func _arena_bouchon(root: Node3D, radius: float, rng: RandomNumberGenerator, live: Dictionary) -> void:
	var brick := Shapes.material(Color("4c5c50"), 0.9)
	var iron := Shapes.material(Color("5a6a66"), 0.45, 0.0, 0.6)
	for i in range(18):
		var degrees := 150.0 + i * 240.0 / 17.0
		var wall := Shapes.box(root, Vector3(6.6, 13.0, 2.0), _around(degrees, radius + 11.0, 3.5), brick)
		wall.rotation.y = -deg_to_rad(degrees) + PI / 2.0
	for i in range(6):
		var degrees := 196.0 + i * 30.0
		var mouth := group(root, _around(degrees, radius + 8.4, 2.6 + (i % 2) * 1.6))
		mouth.rotation.y = -deg_to_rad(degrees) - PI / 2.0
		var tube := cyl(mouth, 1.5, 1.5, 5.0, Vector3.ZERO, iron, 20)
		tube.rotation.x = PI / 2.0
		cyl(mouth, 1.3, 1.3, 5.05, Vector3.ZERO, Shapes.material(Color("0c1410")), 20).rotation.x = PI / 2.0
		torus(mouth, 1.45, 1.75, Vector3(0, 0, 2.5), iron).rotation.x = PI / 2.0
		var stream := cyl(mouth, 0.3, 0.42, 4.6, Vector3(0, -2.9, 2.9), glow(Color("8ac83a"), 1.2, 0.7), 10)
		stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if i % 2 == 0:
			live.flicker.append([_lamp(root, _around(degrees, radius + 5.0, 1.0), Color("9aff6a"), 1.3, 9.0), 1.3])
	for i in range(9):
		var roll := group(root, _around(rng.randf_range(0.0, 360.0), radius + rng.randf_range(1.6, 5.5), -0.55))
		cyl(roll, 0.42, 0.42, 0.7, Vector3.ZERO, Shapes.material(Color("f4f6f0"), 0.95), 14).rotation = Vector3(PI / 2.0, rng.randf() * TAU, 0)
		live.bob.append([roll, 0.07, 1.2 + i * 0.2])
	# Le canard fait des tours. Personne ne sait depuis quand.
	var duck := group(root)
	var yellow := Shapes.material(Color("ffd83a"), 0.3, 0.25)
	Shapes.ball(duck, 0.6, Vector3(0, 0.3, 0), yellow, 0.95)
	Shapes.ball(duck, 0.38, Vector3(0, 0.95, 0.35), yellow)
	Shapes.box(duck, Vector3(0.3, 0.12, 0.3), Vector3(0, 0.9, 0.75), Shapes.material(Color("ff8a2a"), 0.4))
	for x: float in [-0.15, 0.15]:
		Shapes.ball(duck, 0.06, Vector3(x, 1.05, 0.66), Shapes.material(Color("1d1528")))
	prism(duck, Vector3(0.5, 0.4, 0.3), Vector3(0, 0.5, -0.6), yellow).rotation.x = -0.9
	live.orbit.append([duck, radius + 2.6, 0.22, -0.62])
	board(root, "NE RIEN JETER\nDANS LES TOILETTES\n(trop tard)", _around(232.0, radius + 2.2, 2.6), Vector2(4.2, 2.0), Color("e8e4c8"), Color("2c3d36"), 0.35)
	board(root, "BAIGNADE\nDÉCONSEILLÉE", _around(312.0, radius + 2.0, 2.2), Vector2(3.0, 1.4), Color("ffcf6b"), Color("2c3d36"), -0.3)
	var grate := group(root, _around(270.0, radius + 3.0, 0.4))
	for i in range(7):
		Shapes.box(grate, Vector3(0.14, 3.0, 0.14), Vector3((i - 3) * 0.5, 1.5, 0), iron)
	Shapes.box(grate, Vector3(3.6, 0.16, 0.16), Vector3(0, 3.0, 0), iron)
	for x: float in [-0.5, 0.5]:
		Shapes.ball(grate, 0.16, Vector3(x * 0.6, 1.6, -0.5), glow(Color("ffe14a"), 2.2))


static func _arena_dragon(root: Node3D, radius: float, rng: RandomNumberGenerator, live: Dictionary) -> void:
	var basalt := Shapes.material(Color("3a2228"), 0.9)
	var basalt_hot := Shapes.material(Color("5a2c28"), 0.8, 0.12)
	_backdrop(root, radius, rng, func(at: Vector3, big: float, r: RandomNumberGenerator):
		var spire := cyl(root, 0.3 * big, 2.2 * big, 9.0 * big * r.randf_range(0.7, 1.5), at + Vector3(0, 1.5 * big, 0), basalt if r.randf() < 0.7 else basalt_hot, 7)
		spire.rotation = Vector3(r.randf_range(-0.12, 0.12), r.randf() * TAU, r.randf_range(-0.12, 0.12)))
	for i in range(5):
		live.flicker.append([_lamp(root, _around(170.0 + i * 50.0, radius + 3.0, 0.6), Color("ff6a1a"), 2.6, 11.0), 2.6])
	# Le nid, et ce que le mineur en a fait.
	var nest := group(root, _around(270.0, radius + 3.6, 0.0))
	Shapes.box(nest, Vector3(9.5, 1.6, 4.5), Vector3(0, -0.6, 0), basalt)
	var straw := torus(nest, 1.5, 2.6, Vector3(-1.5, 0.45, 0.2), Shapes.material(Color("b8863a"), 0.95))
	straw.scale.y = 0.8
	var shell := Shapes.material(Color("f6d8b0"), 0.4, 0.1)
	for i in range(3):
		var half := dome(nest, 0.55, Vector3(-2.2 + i * 0.75, 0.55, 0.1 + (i % 2) * 0.5), shell)
		half.rotation.x = PI + rng.randf_range(-0.4, 0.4)
	Shapes.ball(nest, 0.55, Vector3(-0.6, 0.95, -0.3), Shapes.material(Color("ff9a5a"), 0.35, 0.5), 1.5)
	board(nest, "VENDU", Vector3(-2.3, 2.1, 1.5), Vector2(1.9, 0.8), Color("fff0d8"), Color("d8322a"), 0.2)
	board(nest, "SOLDÉ\n12 G", Vector3(-0.3, 2.3, 1.5), Vector2(1.6, 1.1), Color("ffcf6b"), Color("3a2228"), -0.1)
	board(nest, "DERNIER ŒUF\nAVANT LIQUIDATION", Vector3(2.9, 2.2, 1.2), Vector2(3.6, 1.3), Color("fff0d8"), Color("3a2228"), -0.25)
	# Dessins d'enfants au mur.
	var drawing := group(root, _around(205.0, radius + 4.6, 3.4))
	drawing.rotation = Vector3(-0.35, 0.6, 0)
	Shapes.box(drawing, Vector3(2.6, 2.0, 0.1), Vector3.ZERO, Shapes.material(Color("fff6ea"), 0.9))
	text(drawing, "MAMAN", Vector3(0, 0.55, 0.06), 0.42, Color("d8453a"), Color.TRANSPARENT)
	Shapes.ball(drawing, 0.36, Vector3(-0.5, -0.3, 0.06), Shapes.material(Color("d8453a")), 0.1).rotation.x = PI / 2.0
	Shapes.ball(drawing, 0.2, Vector3(0.5, -0.45, 0.06), Shapes.material(Color("ff9a5a")), 0.1).rotation.x = PI / 2.0
	for i in range(8):
		var bubble := Shapes.ball(root, rng.randf_range(0.25, 0.55), _around(rng.randf_range(0.0, 360.0), radius + rng.randf_range(2.0, 9.0), -1.4), glow(Color("ffd24a"), 2.4))
		live.bob.append([bubble, 0.35, 1.0 + i * 0.37])


static func _arena_yeti(root: Node3D, radius: float, rng: RandomNumberGenerator, live: Dictionary) -> void:
	var ice := Shapes.material(Color("a8dcf6"), 0.12, 0.25)
	var ice_deep := Shapes.material(Color("5a9cd0"), 0.15, 0.15)
	var snow := Shapes.material(Color("f4faff"), 0.95)
	_backdrop(root, radius, rng, func(at: Vector3, big: float, r: RandomNumberGenerator):
		var spike := cyl(root, 0.0, 1.9 * big, 10.0 * big * r.randf_range(0.6, 1.5), at + Vector3(0, 2.0 * big, 0), ice if r.randf() < 0.5 else ice_deep, 6)
		spike.rotation = Vector3(r.randf_range(-0.2, 0.2), r.randf() * TAU, r.randf_range(-0.2, 0.2))
		Shapes.ball(root, 2.0 * big, at + Vector3(r.randf_range(-1.5, 1.5), -0.6, r.randf_range(-1.0, 1.0)), snow, 2.0 * big))
	var slogans := ["EN GRÈVE", "NON AUX\n3 PHASES", "BOSS\nEXPLOITÉS", "DU RAB\nDE PV", "35 H MAX\nPAR COMBAT", "PRIME\nDE NEIGE", "ET LA\nPÉNIBILITÉ ?"]
	for i in range(slogans.size()):
		var degrees := 186.0 + i * 28.0
		board(root, slogans[i], _around(degrees, radius + 1.7 + (i % 2) * 1.0, 1.9 + (i % 3) * 0.4), Vector2(2.3, 1.4), Color("fff6ea"), Color("d8322a") if i % 2 == 0 else Color("1d2a3a"), (270.0 - degrees) * 0.012)
		var picket := group(root, _around(degrees + 4.0, radius + 2.9, 0.0))
		build_minion("camarade", picket)
		picket.scale = Vector3.ONE * 1.5
		live.bob.append([picket, 0.16, 3.0 + i * 0.7])
	var banner := group(root, _around(270.0, radius + 5.2, 5.6))
	banner.rotation.x = -0.3
	Shapes.box(banner, Vector3(13.0, 1.5, 0.1), Vector3.ZERO, Shapes.material(Color("d8322a"), 0.9))
	text(banner, "SYNDICAT DES MONSTRES DE FIN DE NIVEAU", Vector3(0, 0, 0.07), 0.62, Color("fff6ea"), Color.TRANSPARENT)
	for x: float in [-6.4, 6.4]:
		Shapes.box(root, Vector3(0.2, 7.0, 0.2), _around(270.0, radius + 5.5, 3.0) + Vector3(x, 0, 0), Shapes.material(Color("5a3a24")))
	# Le brasero du piquet de grève.
	var fire := group(root, _around(338.0, radius + 2.2, 0.0))
	cyl(fire, 0.7, 0.6, 1.3, Vector3(0, 0.65, 0), Shapes.material(Color("3a3e4a"), 0.5, 0.0, 0.5), 14)
	for i in range(4):
		var flame := cyl(fire, 0.0, 0.3, 1.1, Vector3(cos(i * 1.6) * 0.25, 1.7, sin(i * 1.6) * 0.25), glow(Color("ff9a3a"), 2.4), 6)
		live.bob.append([flame, 0.2, 7.0 + i])
	for i in range(3):
		Shapes.box(fire, Vector3(1.6, 0.16, 1.2), Vector3(1.9, 0.1 + i * 0.2, 0.3), Shapes.material(Color("8a5a3c"))).rotation.y = i * 0.15
	live.flicker.append([_lamp(root, fire.position + Vector3(0, 2.2, 0), Color("ff9a4a"), 3.0, 9.0), 3.0])
	live.flicker.append([_lamp(root, _around(200.0, radius + 3.0, 2.0), Color("6ab8ff"), 1.6, 12.0), 1.6])


static func _arena_papy(root: Node3D, radius: float, rng: RandomNumberGenerator, live: Dictionary) -> void:
	var bark := Shapes.material(Color("4a3a26"), 0.9)
	var leaf := Shapes.material(Color("3f7a34"), 0.9)
	var leaf_light := Shapes.material(Color("6aa84a"), 0.9)
	_backdrop(root, radius, rng, func(at: Vector3, big: float, r: RandomNumberGenerator):
		cyl(root, 0.7 * big, 1.1 * big, 9.0 * big, at + Vector3(0, 2.5 * big, 0), bark, 8)
		for k in range(3):
			Shapes.ball(root, r.randf_range(2.2, 3.4) * big, at + Vector3(r.randf_range(-1.6, 1.6) * big, (6.0 + k * 1.3) * big, r.randf_range(-1.2, 1.2) * big), leaf if k % 2 == 0 else leaf_light))
	for i in range(11):
		var at := _around(rng.randf_range(150.0, 392.0), radius + rng.randf_range(1.2, 4.2), 0.0)
		var tall := rng.randf_range(0.8, 2.6)
		var shroom := group(root, at)
		cyl(shroom, 0.2 * tall, 0.3 * tall, tall, Vector3(0, tall * 0.5 - 0.3, 0), Shapes.material(Color("f2ead2"), 0.8), 10)
		var bright := i % 3 == 0
		dome(shroom, 0.75 * tall, Vector3(0, tall - 0.3, 0), Shapes.material(Color("6ae8c8") if bright else Color("d8453a"), 0.5, 1.2 if bright else 0.1), 0.7 * tall)
		for k in range(4):
			Shapes.ball(shroom, 0.12 * tall, Vector3(cos(k * 1.6) * 0.4 * tall, tall - 0.3 + 0.48 * tall, sin(k * 1.6) * 0.4 * tall), Shapes.material(Color("fffaf0"), 0.6, 0.2))
		if bright:
			live.flicker.append([_lamp(root, at + Vector3(0, tall + 0.6, 0), Color("6ae8c8"), 1.3, 6.0), 1.3])
	board(root, "PELOUSE\nINTERDITE", _around(228.0, radius + 1.9, 1.8), Vector2(2.6, 1.3), Color("8a5a3c"), Color("fff0d8"), 0.3)
	board(root, "C'ÉTAIT MIEUX AVANT", _around(300.0, radius + 2.0, 2.3), Vector2(4.6, 0.8), Color("8a5a3c"), Color("fff0d8"), -0.2)
	board(root, "CONSEIL DU JOUR :\nNON.", _around(338.0, radius + 1.8, 1.7), Vector2(3.2, 1.3), Color("fff0d8"), Color("35552c"), -0.45)
	# Le coin sieste de Papy : fauteuil à bascule, tisane, nains de jardin qui jugent.
	var nook := group(root, _around(262.0, radius + 2.8, 0.0))
	var wood := Shapes.material(Color("8a5a3c"), 0.7)
	Shapes.box(nook, Vector3(1.5, 0.14, 1.3), Vector3(0, 0.75, 0), wood)
	var back := Shapes.box(nook, Vector3(1.5, 1.8, 0.14), Vector3(0, 1.6, -0.62), wood)
	back.rotation.x = -0.15
	for x: float in [-0.7, 0.7]:
		torus(nook, 0.95, 1.05, Vector3(x, 0.72, 0), wood).rotation.z = PI / 2.0
	live.bob.append([nook, 0.03, 1.5])
	for i in range(4):
		var gnome := group(root, _around(244.0 + i * 13.0 + (20.0 if i > 1 else 0.0), radius + 1.3, 0.0))
		Shapes.ball(gnome, 0.34, Vector3(0, 0.36, 0), Shapes.material([Color("3a6ad8"), Color("d8453a"), Color("e8b83a"), Color("7a4ad8")][i], 0.7), 0.75)
		Shapes.ball(gnome, 0.25, Vector3(0, 0.84, 0), Shapes.material(Color("f2c8a8"), 0.7))
		Shapes.ball(gnome, 0.22, Vector3(0, 0.68, 0.14), Shapes.material(Color("fffaf0"), 0.9), 0.44)
		cyl(gnome, 0.0, 0.27, 0.75, Vector3(0, 1.35, 0), Shapes.material(Color("d8453a"), 0.7), 10)
		gnome.rotation.y = atan2(-gnome.position.x, -gnome.position.z)
	live.flicker.append([_lamp(root, _around(270.0, radius + 2.0, 3.5), Color("fff2a0"), 2.2, 12.0), 2.2])


static func _arena_bug(root: Node3D, radius: float, rng: RandomNumberGenerator, live: Dictionary) -> void:
	var grey := Shapes.material(Color("b4b8c2"), 0.7)
	var missing := checker()
	_backdrop(root, radius, rng, func(at: Vector3, big: float, r: RandomNumberGenerator):
		var block := Shapes.box(root, Vector3(3.0, 6.0 * r.randf_range(0.5, 1.6), 3.0) * big, at + Vector3(0, 1.5 * big, 0), missing if r.randf() < 0.3 else grey)
		block.rotation.y = r.randf() * TAU
		if r.randf() < 0.3:
			live.bob.append([block, 0.6, r.randf_range(0.3, 0.9)]))
	var notes := [
		["TODO : finir l'arène", 205.0, 6.0, 5.2], ["IPS : 12", 248.0, 8.0, 7.6], ["ERREUR : boss_final_v2_VRAIFINAL.tscn introuvable", 276.0, 9.0, 9.6],
		["décor provisoire (depuis 2 ans)", 322.0, 6.5, 5.0], ["Cube.001", 180.0, 4.0, 3.4], ["ombre désactivée : trop chère", 350.0, 5.0, 3.6],
	]
	for note in notes:
		var label := text(root, note[0], _around(note[1], radius + note[2], note[3]), 0.62, Color("f6fff0"), Color("101418"))
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	# Le mannequin de test, bras en croix, oublié là par le développeur.
	var dummy := group(root, _around(232.0, radius + 2.2, 0.0))
	Shapes.box(dummy, Vector3(0.7, 1.1, 0.4), Vector3(0, 1.3, 0), grey)
	Shapes.box(dummy, Vector3(0.5, 0.5, 0.5), Vector3(0, 2.15, 0), grey)
	Shapes.box(dummy, Vector3(2.4, 0.26, 0.26), Vector3(0, 1.7, 0), grey)
	for x: float in [-0.2, 0.2]:
		Shapes.box(dummy, Vector3(0.28, 0.8, 0.3), Vector3(x, 0.4, 0), grey)
	var tag := text(dummy, "mineur_test_NE_PAS_LIVRER", Vector3(0, 2.9, 0), 0.3, Color("ffe14a"), Color("101418"))
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	var mug := group(root, _around(302.0, radius + 1.9, 0.0))
	Shapes.box(mug, Vector3(1.4, 1.4, 1.4), Vector3(0, 0.7, 0), grey)
	cyl(mug, 0.3, 0.26, 0.6, Vector3(0, 1.7, 0), Shapes.material(Color("fff6ea"), 0.3), 14)
	torus(mug, 0.14, 0.22, Vector3(0.34, 1.7, 0), Shapes.material(Color("fff6ea"), 0.3)).rotation.x = PI / 2.0
	var mug_tag := text(mug, "café du dev (froid)", Vector3(0, 2.5, 0), 0.26, Color("f6fff0"), Color("101418"))
	mug_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	var ball := Shapes.ball(root, 2.4, _around(338.0, radius + 6.0, 4.5), missing)
	live.spin.append([ball, 0.4])
	live.bob.append([ball, 0.5, 0.6])
	for axis in range(3):
		var size := Vector3(0.12, 0.12, 0.12)
		size[axis] = 5.0
		var at := Vector3.ZERO
		at[axis] = 2.5
		Shapes.box(root, size, _around(196.0, radius + 4.0, 1.0) + at, glow([Color("ff4040"), Color("60ff60"), Color("4080ff")][axis], 1.5))


static func _arena_chiffre(root: Node3D, radius: float, rng: RandomNumberGenerator, live: Dictionary) -> void:
	var metal := Shapes.material(Color("7a8296"), 0.4, 0.0, 0.5)
	var metal_dark := Shapes.material(Color("4a5066"), 0.5, 0.0, 0.5)
	var paper := Shapes.material(Color("f6f2e6"), 0.9)
	_backdrop(root, radius, rng, func(at: Vector3, big: float, r: RandomNumberGenerator):
		var cabinet := group(root, at + Vector3(0, r.randf_range(-1.0, 3.0), 0))
		cabinet.rotation = Vector3(r.randf_range(-0.3, 0.3), r.randf() * TAU, r.randf_range(-0.3, 0.3))
		var tall := 6.5 * big * r.randf_range(0.6, 1.4)
		Shapes.box(cabinet, Vector3(2.6 * big, tall, 2.6 * big), Vector3.ZERO, metal if r.randf() < 0.5 else metal_dark)
		for k in range(4):
			Shapes.box(cabinet, Vector3(1.0 * big, 0.14 * big, 0.2), Vector3(0, tall * (k / 4.0 - 0.38), 1.32 * big), Shapes.material(Data.GOLD, 0.3, 0.4, 0.7))
		live.bob.append([cabinet, 0.5, r.randf_range(0.25, 0.7)]))
	# Le trou noir fiscal.
	var hole := group(root)
	cyl(hole, 1.9, 1.9, 0.05, Vector3(0, 0.03, 0), Shapes.material(Color.BLACK, 1.0), 40).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in range(3):
		var ring := torus(hole, 1.95 + i * 0.36, 2.1 + i * 0.4, Vector3(0, 0.07, 0), glow([Data.GOLD, Color("c88aff"), Color("7a4ad8")][i], 2.2 - i * 0.5, 1.0))
		ring.scale.y = 0.22
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		live.spin.append([ring, 1.6 - i * 0.5])
	live.flicker.append([_lamp(root, Vector3(0, 1.2, 0), Color("c88aff"), 2.2, 9.0), 2.2])
	# Les cases du formulaire, imprimées à même le sol.
	var fields := [["CERFA N° 0000*00", Vector3(-4.6, 0.02, -6.4), 0.7], ["Case 7DB : géodes non déclarées", Vector3(2.6, 0.02, -4.2), 0.42],
		["Signature du mineur :", Vector3(-4.4, 0.02, 6.0), 0.5], ["(en trois exemplaires)", Vector3(4.6, 0.02, 7.0), 0.36], ["NE RIEN INSCRIRE ICI", Vector3(5.4, 0.02, 1.4), 0.4]]
	for field in fields:
		var label := text(root, field[0], field[1], field[2], Color(0.2, 0.26, 0.5, 0.85), Color.TRANSPARENT)
		label.rotation.x = -PI / 2.0
	# La salle d'attente. Le numéro 4 attend toujours.
	var room := group(root, _around(236.0, radius + 2.6, 0.0))
	room.rotation.y = 0.45
	for i in range(4):
		Shapes.box(room, Vector3(0.9, 0.12, 0.9), Vector3(i * 1.1 - 1.6, 0.7, 0), Shapes.material(Color("3a6ad8"), 0.6))
		Shapes.box(room, Vector3(0.9, 0.9, 0.12), Vector3(i * 1.1 - 1.6, 1.2, -0.42), Shapes.material(Color("3a6ad8"), 0.6))
	Shapes.box(room, Vector3(4.4, 0.1, 0.1), Vector3(0, 0.35, 0), metal)
	var bones := Shapes.material(Color("f6f0e0"), 0.6)
	Shapes.ball(room, 0.3, Vector3(-0.5, 1.9, -0.1), bones)
	Shapes.box(room, Vector3(0.5, 0.75, 0.25), Vector3(-0.5, 1.25, -0.1), bones)
	for x: float in [-0.6, -0.4]:
		Shapes.ball(room, 0.07, Vector3(x, 1.95, 0.17), Shapes.material(Color.BLACK))
	Shapes.box(room, Vector3(0.3, 0.2, 0.02), Vector3(-0.3, 1.1, 0.25), paper)
	board(root, "VOTRE NUMÉRO : 9 999\nGUICHET OUVERT : AUCUN", _around(256.0, radius + 2.6, 3.0), Vector2(5.6, 1.6), Color("20263a"), Color("ff6a4a"), 0.2)
	board(root, "FERMÉ\nÀ 16 H 30", _around(312.0, radius + 2.0, 2.0), Vector2(2.6, 1.4), Color("f6f2e6"), Color("20263a"), -0.3)
	var stamp := group(root, _around(338.0, radius + 4.5, 2.5))
	stamp.rotation = Vector3(0.3, 0, 0.5)
	cyl(stamp, 0.5, 0.5, 2.2, Vector3(0, 1.4, 0), Shapes.material(Color("6a422c")), 12)
	Shapes.box(stamp, Vector3(3.0, 1.0, 2.0), Vector3(0, -0.1, 0), Shapes.material(Color("c9304a"), 0.4, 0.2))
	live.bob.append([stamp, 0.6, 0.5])
	for i in range(16):
		var sheet := Shapes.box(root, Vector3(0.7, 0.02, 0.95), _around(rng.randf_range(0.0, 360.0), radius + rng.randf_range(1.0, 8.0), rng.randf_range(-0.5, 5.0)), paper)
		sheet.rotation = Vector3(rng.randf_range(-0.8, 0.8), rng.randf() * TAU, rng.randf_range(-0.8, 0.8))
		live.bob.append([sheet, 0.5, rng.randf_range(0.4, 1.1)])


static func _arena_mamie(root: Node3D, radius: float, rng: RandomNumberGenerator, live: Dictionary) -> void:
	var wall := Shapes.material(Color("7a5a52"), 0.95)
	var stripe := Shapes.material(Color("9a7466"), 0.95)
	var wood := Shapes.material(Color("6a4028"), 0.6)
	var steel := Shapes.material(Color("8a92a2"), 0.3, 0.0, 0.8)
	for i in range(22):
		var degrees := 150.0 + i * 240.0 / 21.0
		var panel := Shapes.box(root, Vector3(5.2, 14.0, 0.6), _around(degrees, radius + 9.0, 5.0), wall if i % 2 == 0 else stripe)
		panel.rotation.y = -deg_to_rad(degrees) + PI / 2.0
	# Le rail du monte-escalier fait le tour du salon.
	var rail := torus(root, radius + 0.55, radius + 0.75, Vector3(0, 0.12, 0), steel)
	rail.scale.y = 0.6
	for i in range(36):
		var tie := Shapes.box(root, Vector3(0.7, 0.1, 0.24), _around(i * 10.0, radius + 0.65, 0.02), wood)
		tie.rotation.y = -deg_to_rad(i * 10.0)
	# Fauteuil, télé, horloge, buffet : le salon de Mamie, intact depuis 1962.
	var tv := group(root, _around(294.0, radius + 2.4, 0.0))
	tv.rotation.y = -0.25
	Shapes.box(tv, Vector3(2.4, 1.0, 1.2), Vector3(0, 0.5, 0), wood)
	Shapes.box(tv, Vector3(2.0, 1.5, 1.0), Vector3(0, 1.75, 0), Shapes.material(Color("3a3038"), 0.5))
	var screen := group(tv, Vector3(0, 1.75, 0.52))
	Shapes.box(screen, Vector3(1.6, 1.15, 0.04), Vector3.ZERO, glow(Color("a8d8ff"), 1.4))
	text(screen, "TÉLÉ-ACHAT\nPIOCHE EN OR\n999 G", Vector3(0, 0, 0.04), 0.22, Color("20263a"), Color.TRANSPARENT)
	for x: float in [-0.4, 0.4]:
		cyl(tv, 0.02, 0.02, 1.1, Vector3(x, 2.9, 0), steel, 6).rotation.z = -x
	live.flicker.append([_lamp(root, tv.position + Vector3(0, 1.8, 1.6), Color("a8d8ff"), 1.8, 7.0), 1.8])
	var clock := group(root, _around(246.0, radius + 2.4, 0.0))
	clock.rotation.y = 0.3
	Shapes.box(clock, Vector3(1.1, 4.4, 0.8), Vector3(0, 2.2, 0), wood)
	cyl(clock, 0.42, 0.42, 0.06, Vector3(0, 3.7, 0.42), Shapes.material(Color("fff6ea"), 0.5, 0.3), 20).rotation.x = PI / 2.0
	Shapes.box(clock, Vector3(0.04, 0.3, 0.03), Vector3(0, 3.82, 0.47), Shapes.material(Color.BLACK))
	var pendulum := group(clock, Vector3(0, 3.0, 0.42))
	Shapes.box(pendulum, Vector3(0.05, 1.3, 0.03), Vector3(0, -0.65, 0), Shapes.material(Data.GOLD, 0.3, 0.3, 0.8))
	Shapes.ball(pendulum, 0.2, Vector3(0, -1.35, 0), Shapes.material(Data.GOLD, 0.3, 0.4, 0.8), 0.1)
	live.bob.append([pendulum, 0.0, 3.0, "swing"])
	var lamp := group(root, _around(206.0, radius + 2.0, 0.0))
	cyl(lamp, 0.06, 0.06, 3.2, Vector3(0, 1.6, 0), steel, 8)
	cyl(lamp, 0.4, 0.75, 0.8, Vector3(0, 3.4, 0), glow(Color("ffd88a"), 1.5), 16)
	live.flicker.append([_lamp(root, lamp.position + Vector3(0.5, 3.0, 0.8), Color("ffc87a"), 3.2, 13.0), 3.2])
	var seat := group(root, _around(222.0, radius + 2.6, 0.0))
	seat.rotation.y = 0.6
	var cloth := Shapes.material(Color("7a9a6a"), 0.95)
	Shapes.box(seat, Vector3(1.9, 0.8, 1.7), Vector3(0, 0.4, 0), cloth)
	Shapes.box(seat, Vector3(1.9, 1.5, 0.45), Vector3(0, 1.4, -0.65), cloth)
	for x: float in [-0.95, 0.95]:
		Shapes.box(seat, Vector3(0.4, 0.55, 1.7), Vector3(x, 1.0, 0), cloth)
	# Le chat. Il ne fera rien du combat. C'est un chat.
	var cat := Shapes.material(Color("2a2630"), 0.9)
	Shapes.ball(seat, 0.45, Vector3(0, 1.05, 0.1), cat, 0.6)
	Shapes.ball(seat, 0.24, Vector3(0.36, 1.2, 0.3), cat)
	for x: float in [0.24, 0.48]:
		cyl(seat, 0.0, 0.08, 0.18, Vector3(x, 1.44, 0.3), cat, 4)
	var cat_tag := text(seat, "boss secret", Vector3(0, 2.3, 0.2), 0.24, Color("fff0d8"), Color("1d1528"))
	cat_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	var buffet := group(root, _around(328.0, radius + 2.8, 0.0))
	buffet.rotation.y = -0.6
	Shapes.box(buffet, Vector3(3.6, 1.8, 1.0), Vector3(0, 0.9, 0), wood)
	for i in range(3):
		var plate := cyl(buffet, 0.42, 0.42, 0.05, Vector3((i - 1) * 1.1, 2.3, -0.2), Shapes.material(Color("fff6ea"), 0.2, 0.15), 18)
		plate.rotation.x = PI / 2.0 - 0.2
	Shapes.box(buffet, Vector3(0.7, 0.5, 0.5), Vector3(-1.1, 2.05, 0.2), Shapes.material(Color("d87a9a"), 0.6))
	text(buffet, "GÂTEAUX\n(1987)", Vector3(-1.1, 2.05, 0.46), 0.15, Color("fff6ea"), Color.TRANSPARENT)
	# Portraits de famille.
	var frames := [["PAPY", Color("74ae4c"), 262.0], ["FILS", Color("d8a070"), 276.0], ["MOI, 1934", Color("f2c8a8"), 290.0]]
	for i in range(frames.size()):
		var frame := group(root, _around(frames[i][2] - 14.0, radius + 6.2, 5.2))
		frame.rotation = Vector3(-0.3, (270.0 - frames[i][2] + 14.0) * 0.012, 0)
		Shapes.box(frame, Vector3(2.4, 2.9, 0.14), Vector3.ZERO, Shapes.material(Data.GOLD, 0.35, 0.2, 0.7))
		Shapes.box(frame, Vector3(2.0, 2.5, 0.16), Vector3.ZERO, Shapes.material(Color("3a2a34"), 0.9))
		Shapes.ball(frame, 0.7, Vector3(0, 0.25, 0.1), Shapes.material(frames[i][1], 0.7), 0.3).rotation.x = PI / 2.0
		text(frame, frames[i][0], Vector3(0, -0.95, 0.1), 0.3, Color("fff0d8"), Color.TRANSPARENT)
	var knit := group(root, _around(270.0, radius + 4.6, 7.4))
	knit.rotation.x = -0.3
	Shapes.box(knit, Vector3(12.0, 1.4, 0.1), Vector3.ZERO, Shapes.material(Color("fff0f6"), 0.95))
	text(knit, "BIENVENUE CHEZ MAMIE · ESSUIE TES PIEDS", Vector3(0, 0, 0.07), 0.56, Color("c9304a"), Color.TRANSPARENT)


# --- Shaders --------------------------------------------------------------------------------

const FLOOR_SHADER := "
shader_type spatial;
uniform vec3 color_a : source_color = vec3(0.5);
uniform vec3 color_b : source_color = vec3(0.4);
uniform vec3 color_c : source_color = vec3(0.1);
uniform int pattern = 0;
uniform float radius = 10.5;
uniform float glow = 0.0;
varying vec3 wp;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
// x : distance au centre de la dalle ; y : distance au joint ; z : numéro de la dalle
vec3 cells(vec2 p) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	float id = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = vec2(hash(n + g), hash(n + g + 17.0));
			float d = length(g + o - f);
			if (d < d1) { d2 = d1; d1 = d; id = hash(n + g + 5.0); }
			else if (d < d2) { d2 = d; }
		}
	}
	return vec3(d1, d2 - d1, id);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	float r = length(p);
	vec3 col = color_a;
	float rough = 0.9;
	float lit = 0.0;
	if (pattern == 1) {
		vec2 c = floor(p / 1.75);
		col = mix(color_a, color_b, mod(c.x + c.y, 2.0));
		vec2 f = abs(fract(p / 1.75) - 0.5);
		col = mix(col, color_c, smoothstep(0.47, 0.49, max(f.x, f.y)) * 0.7);
		rough = 0.6;
	} else if (pattern == 2) {
		col = mix(color_a, color_b, noise(p * 0.5) * 0.6);
		float line = smoothstep(0.045, 0.015, abs(fract(p.y / 1.5) - 0.5));
		col = mix(col, color_c, line * 0.5);
		float box = smoothstep(0.05, 0.02, abs(fract(p.x / 3.0) - 0.5)) * step(0.5, fract(p.y / 3.0));
		col = mix(col, color_c, box * 0.35);
		col = mix(col, vec3(0.85, 0.25, 0.25), smoothstep(0.07, 0.03, abs(p.x + 7.2)) * 0.55);
	} else if (pattern == 3) {
		float band = fract(r / 2.6 + 0.2);
		col = mix(color_a, color_b, step(0.78, band));
		float petal = step(0.0, sin(atan(p.y, p.x) * 14.0 + floor(r / 2.6) * 1.7));
		col = mix(col, color_c, petal * step(0.83, band) * step(band, 0.95) * 0.85);
		col = mix(col, color_c, smoothstep(0.03, 0.0, abs(band - 0.78)) * 0.6);
		col *= 0.92 + 0.16 * noise(p * 9.0);
		rough = 1.0;
	} else if (pattern == 4) {
		vec3 v = cells(p * 0.4);
		col = mix(color_a, color_b, v.z * 0.55 + noise(p * 1.3) * 0.45);
		col = mix(col, color_c, smoothstep(0.05, 0.0, v.y) * 0.9);
		rough = 0.22;
	} else if (pattern == 6) {
		vec3 v = cells(p * 0.5);
		col = mix(color_a, color_b, v.z) * (0.85 + 0.3 * noise(p * 2.5));
		float crack = smoothstep(0.075, 0.0, v.y);
		col = mix(col, color_c, crack);
		lit = crack * (0.6 + 0.4 * sin(TIME * 1.6 + v.z * 20.0));
	} else if (pattern == 7) {
		vec2 f = abs(fract(p / 1.25) - 0.5);
		vec2 c = floor(p / 1.25);
		col = mix(color_a, color_b, hash(c));
		col = mix(col, color_c, smoothstep(0.44, 0.48, max(f.x, f.y)));
		col = mix(col, color_c * 1.4, smoothstep(0.55, 0.8, noise(p * 0.45)) * 0.45);
		rough = 0.35;
	} else {
		vec3 v = cells(p * 0.42);
		col = mix(color_a, color_b, v.z) * (0.88 + 0.24 * noise(p * 3.0));
		col = mix(col, color_c, smoothstep(0.07, 0.02, v.y));
	}
	col = mix(col, color_c, smoothstep(radius - 0.6, radius - 0.3, r) * 0.55);
	ALBEDO = col;
	ROUGHNESS = rough;
	EMISSION = color_c * lit * glow;
}
"

const MARK_SHADER := "
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform vec4 tint : source_color = vec4(1.0, 0.35, 0.25, 1.0);
uniform int shape = 0;
uniform float fill = 0.0;
uniform float half_angle = 0.6;
uniform float aspect = 1.0;
uniform float boost = 1.7;
uniform float inner = 0.74;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = 0.0;
	if (shape == 3) {
		vec2 q = abs(p);
		float ends = smoothstep(1.0 - 0.14 / aspect, 1.0 - 0.07 / aspect, q.x);
		float sides = smoothstep(0.84, 0.92, q.y);
		float along = step((p.x + 1.0) * 0.5, fill);
		float arrows = step(0.55, fract(p.x * aspect * 0.5 - TIME * 2.0 - q.y * 0.6)) * 0.14;
		a = max(max(ends, sides) * 0.95, 0.14 + along * 0.3 + arrows);
	} else {
		float r = length(p);
		float inside = step(r, 1.0);
		if (shape == 1) {
			float edge_in = min(inner, 0.93);
			a = smoothstep(edge_in, edge_in + (0.96 - edge_in) * 0.45, r) * smoothstep(1.0, 0.96, r);
		} else {
			float rim = smoothstep(0.9, 0.94, r);
			a = max(rim * 0.95, 0.15 + step(r, fill) * 0.32) * inside;
			if (shape == 2) {
				float ang = abs(atan(p.y, p.x));
				float thick = 0.05 / max(r, 0.12);
				float cut = step(ang, half_angle);
				float edge = smoothstep(half_angle - thick, half_angle - thick * 0.5, ang);
				a = max(a, edge * 0.95 * inside) * cut;
			}
		}
	}
	ALBEDO = tint.rgb * boost;
	ALPHA = clamp(a, 0.0, 1.0) * tint.a;
}
"

const PIT_SHADER := "
shader_type spatial;
render_mode unshaded;
uniform vec3 color_a : source_color = vec3(0.1);
uniform vec3 color_b : source_color = vec3(0.2);
uniform vec3 color_c : source_color = vec3(1.0);
uniform vec3 far_color : source_color = vec3(0.0);
uniform int kind = 0;
uniform float power = 1.0;
varying vec3 wp;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	float r = length(p);
	vec3 col = color_a;
	if (kind == 1) {
		vec2 f = abs(fract(p / 4.0) - 0.5);
		float grid = smoothstep(0.46, 0.49, max(f.x, f.y));
		col = mix(mix(color_a, color_b, noise(p * 0.05)), color_c, grid * 0.6);
	} else if (kind == 2) {
		float angle = atan(p.y, p.x) + 5.0 / (r * 0.12 + 1.0) - TIME * 0.12;
		float arm = 0.5 + 0.5 * sin(angle * 3.0 + r * 0.14);
		col = mix(color_a, color_b, arm * smoothstep(90.0, 8.0, r));
		vec2 cell = floor(p / 1.6);
		float star = step(0.985, hash(cell)) * smoothstep(0.35, 0.0, length(fract(p / 1.6) - 0.5));
		col += color_c * star * (0.6 + 0.4 * sin(TIME * 3.0 + hash(cell + 3.0) * 40.0));
	} else if (kind == 3) {
		vec2 plank = vec2(p.x / 1.1, p.y / 5.0 + floor(p.x / 1.1) * 0.37);
		float joint = smoothstep(0.46, 0.49, abs(fract(plank.x) - 0.5)) + smoothstep(0.485, 0.497, abs(fract(plank.y) - 0.5));
		col = mix(color_a, color_b, hash(floor(plank))) * (0.9 + 0.2 * noise(vec2(p.x * 6.0, p.y * 0.6)));
		col = mix(col, color_a * 0.5, clamp(joint, 0.0, 1.0));
	} else {
		float t = TIME * 0.18;
		float n = noise(p * 0.22 + vec2(t, t * 0.6)) * 0.6 + noise(p * 0.6 - vec2(t * 1.4, t * 0.3)) * 0.4;
		col = mix(color_a, color_b, smoothstep(0.3, 0.62, n));
		col = mix(col, color_c, smoothstep(0.66, 0.82, n));
	}
	ALBEDO = mix(col * power, far_color, smoothstep(26.0, 80.0, r));
}
"
