extends RefCounted
## Tout le contenu du jeu : couches, géodes, pierres, contrats, équipement, répliques.
## Chaque entrée est repérée par un identifiant texte : on peut en ajouter
## sans rendre les anciennes sauvegardes invalides.

const NIGHTS := 5
const SLOTS := 5
const QUOTAS := [120, 280, 540, 900, 1400]

const INK := Color("f8f0ea")
const SOFT := Color("d3c3cf")
const NIGHT := Color("1d1528")
const DEEP := Color("130d1b")
const TEAL := Color("17494f")
const HOT := Color("ff7a66")
const MINT := Color("8ff0d2")
const GOLD := Color("ffcf6b")

const STRATA := [
	{ "row": 0, "name": "Ardoise", "color": Color("6d8ea0"), "hp": 2.0, "gold": 3 },
	{ "row": 14, "name": "Améthyste", "color": Color("7d68ab"), "hp": 3.0, "gold": 4 },
	{ "row": 28, "name": "Braise", "color": Color("a4545a"), "hp": 4.5, "gold": 6 },
	{ "row": 43, "name": "Jade", "color": Color("45877b"), "hp": 6.5, "gold": 8 },
	{ "row": 58, "name": "Racines de Jarder", "color": Color("6f9a45"), "hp": 9.0, "gold": 11 },
]

## "weight" ralentit le mineur. "open" choisit la façon d'ouvrir la géode à l'atelier.
const GEODES := {
	"ordinaire": {
		"name": "Géode ordinaire", "color": Color("9fb4bd"), "light": Color("e4f1f4"), "value": 28, "weight": 1.0,
		"row": 0, "chance": 0, "open": "jauge", "stone": "",
		"trait": "Ne dit rien. C'est reposant.",
		"found": ["…"], "carry": [], "pat": ["…", "(elle a l'air contente)"], "hurt": ["…!"], "drop": [], "cage": [],
	},
	"diva": {
		"name": "La Diva", "color": Color("d86fa8"), "light": Color("ffc0dc"), "value": 55, "weight": 1.2,
		"row": 0, "chance": 10, "open": "rythme", "stone": "metronome",
		"trait": "Chante : sa valeur monte, et la mine se réveille.",
		"found": ["Enfin ! Mon public.", "Lumière sur moi, je te prie.", "Tu as vingt siècles de retard."],
		"carry": ["La la LAAAA !", "Cette galerie a une acoustique !", "Plus fort ? PLUS FORT !", "On dort, là-dessous ? DEBOUT !", "Et maintenant, le grand air du calcaire."],
		"pat": ["Entracte. Et des fleurs.", "Soit. Je repose ma voix.", "Une pastille au miel, vite."],
		"hurt": ["MA GORGE !", "Mon avocat est un granit !"], "drop": ["Par terre ? MOI ?", "Je me produirai ailleurs."], "cage": ["Ma loge est minuscule."],
	},
	"couple": {
		"name": "Le Couple", "color": Color("f0a04b"), "light": Color("ffe0a8"), "value": 26, "weight": 0.8,
		"row": 0, "chance": 9, "open": "croise", "stone": "miroir",
		"trait": "Séparés, ils pèsent des tonnes. Ensemble, ils valent le triple.",
		"found": ["Tu n'aurais pas vu ma moitié ?", "On s'est disputés au Jurassique."],
		"carry": ["Je n'avance plus sans ma moitié.", "Par là ! Je le sens.", "On ne s'est jamais dit au revoir."],
		"pat": ["Tu es gentil. Mais tu n'es pas ma moitié.", "Bisou."],
		"hurt": ["Pas la tête !", "Ça, je le raconterai à ma moitié."], "drop": ["Encore un abandon."], "cage": ["Il reste une place à côté de moi ?"],
	},
	"pleureuse": {
		"name": "La Pleureuse", "color": Color("5fb8d8"), "light": Color("c8f0ff"), "value": 64, "weight": 1.1,
		"row": 4, "chance": 10, "open": "doux", "stone": "larme",
		"trait": "Pleure et inonde la galerie. L'eau ramollit la roche.",
		"found": ["Tu viens pour moi ? Vraiment ?", "Il faisait si noir…"],
		"carry": ["Bouhouhou…", "C'est pas grave. (C'est grave.)", "Personne ne me ramasse jamais.", "Tu vas me vendre, c'est ça ?", "Je pleure parce que je pleure."],
		"pat": ["Snif. Merci.", "Tu as les mains douces."],
		"hurt": ["JE LE SAVAIS !", "Même toi !"], "drop": ["Voilà. Comme les autres."], "cage": ["Tu reviens, hein ?"],
	},
	"oeuf": {
		"name": "Œuf de dragon", "color": Color("e8694a"), "light": Color("ffc39a"), "value": 80, "weight": 1.5,
		"row": 8, "chance": 8, "open": "doux", "stone": "braise",
		"trait": "Chauffe quand tu creuses. S'il éclot, écarte-toi.",
		"found": ["toc.", "…toc toc ?"],
		"carry": ["toc.", "toc toc.", "TOC TOC TOC."],
		"pat": ["ronron", "(il refroidit)"],
		"hurt": ["GRRR."], "drop": ["toc ?"], "cage": ["toc."],
	},
	"perle": {
		"name": "Perle du Vide", "color": Color("6a4fb0"), "light": Color("d9b8ff"), "value": 105, "weight": 1.4,
		"row": 16, "chance": 7, "open": "doux", "stone": "vide",
		"trait": "Aspire tout ce qui traîne, ton casque compris.",
		"found": ["Slurp.", "Tu sens bon le métal."],
		"carry": ["J'ai encore faim.", "C'était à toi, ce casque ?", "Un petit caillou pour la route ?"],
		"pat": ["BUUUURP.", "Pardon. Ça va mieux."],
		"hurt": ["Je m'en souviendrai. J'avale tout, même ça."], "drop": ["Je vais grignoter le sol."], "cage": ["Miam, une cage."],
	},
	"jarder": {
		"name": "Roche Jarder", "color": Color("9ed36a"), "light": Color("d2f5a0"), "value": 120, "weight": 1.8,
		"row": 10, "chance": 6, "open": "negocie", "stone": "doigt",
		"trait": "Donne des conseils. Un sur trois est faux.",
		"found": ["Ah. Te voilà. Tu creuses mal.", "Quatre cents millions d'années que j'attends un stagiaire."],
		"carry": ["À gauche. Non, l'autre gauche.", "J'ai connu cette mine toute petite.", "Ta posture. Ton dos. Tes choix.", "De mon temps, on creusait avec les dents.", "Je dis ça, je ne dis rien. Mais je le dis."],
		"pat": ["Creuse là. Fais-moi confiance.", "Ici. Je suis formel. Plus ou moins."],
		"hurt": ["C'est noté dans ton dossier.", "Vise la roche. Pas LA Roche."], "drop": ["Je resterai donc ici. À juger."], "cage": ["Cet ascenseur manque de moi."],
	},
	"dragon": {
		"name": "Bébé dragon endormi", "color": Color("ff9a5a"), "light": Color("ffe2b0"), "value": 190, "weight": 1.7,
		"row": 999, "chance": 0, "open": "doux", "stone": "braise",
		"trait": "Il a tout cassé, puis il s'est endormi. Vaut une fortune.",
		"found": ["zzz"], "carry": ["zzz", "zzz… miam… zzz"], "pat": ["zzz (sourire)"], "hurt": ["zz?!"], "drop": ["zzz"], "cage": ["zzz"],
	},
}

## Comment on parle d'elles dans une phrase.
const CALLED := {
	"ordinaire": "une géode", "diva": "la Diva", "couple": "la moitié d'un couple", "pleureuse": "la Pleureuse",
	"oeuf": "l'œuf", "perle": "la Perle", "jarder": "la Roche Jarder", "dragon": "le bébé dragon",
}

## Les géodes ordinaires donnent l'une de ces quatre pierres.
const COMMON_STONES := ["echo", "fer", "cupide", "trilobite"]

const STONES := {
	"echo": { "name": "Quartz écho", "color": Color("bfe9f2"), "text": "Un coup sur trois traverse la roche et frappe aussi derrière." },
	"fer": { "name": "Fer d'étoile", "color": Color("7ce8e0"), "text": "Chaque bloc cassé lance un éclat qui file et revient frapper." },
	"cupide": { "name": "Citrine cupide", "color": Color("ffd45e"), "text": "Chaque bloc cassé rapporte. L'or ramassé pendant le poste renforce tes coups." },
	"trilobite": { "name": "Fossile lunaire", "color": Color("d1d9ff"), "text": "Un trilobite creuse autour de toi et profite de toutes tes pierres." },
	"metronome": { "name": "Voix de Diva", "color": Color("ff8fc4"), "text": "Frapper sur le battement double les dégâts, puis triple, puis quadruple." },
	"miroir": { "name": "Alliance", "color": Color("ffb45e"), "text": "Chaque coup est répété à l'opposé de toi." },
	"larme": { "name": "Larme", "color": Color("6fcdf0"), "text": "Mouille la roche : elle prend le double de dégâts. Avec du feu, elle explose en vapeur." },
	"braise": { "name": "Cœur de braise", "color": Color("ff7b4a"), "text": "Met le feu à la roche. Le feu se propage quand un bloc casse." },
	"vide": { "name": "Éclat du Vide", "color": Color("a884ff"), "text": "Un bloc cassé abîme ses voisins. Réactions en chaîne possibles." },
	"doigt": { "name": "Doigt de Jarder", "color": Color("b6ea7c"), "text": "Désigne un bloc : jackpot deux fois sur trois, éboulement sinon." },
}

const GEAR := {
	"pioche": { "name": "Pioche", "costs": [90, 220, 450, 800], "text": "+1 dégât par coup" },
	"lampe": { "name": "Lampe", "costs": [50, 130, 260], "text": "Éclaire plus loin et tient plus longtemps" },
	"sac": { "name": "Sac", "costs": [70, 170, 340], "text": "+1 géode portée, charge mieux répartie" },
	"bottes": { "name": "Bottes", "costs": [60, 150, 300], "text": "Marche, saut et escalade plus rapides" },
	"casque": { "name": "Casque", "costs": [80, 200], "text": "+1 point de vie" },
}

const CONTRACTS := [
	{ "id": "court", "name": "Petit poste", "minutes": 5.0, "quota": 0.75, "text": "Pour ceux qui ont une vie." },
	{ "id": "normal", "name": "Poste de nuit", "minutes": 8.0, "quota": 1.0, "text": "Le classique. Personne ne s'en plaint, c'est interdit." },
	{ "id": "long", "name": "Grand poste", "minutes": 12.0, "quota": 1.35, "text": "Prévoir un sandwich. Il sera retenu sur salaire." },
]

const TWISTS := {
	"rien": { "name": "Rien à signaler", "text": "C'est louche.", "prime": 0.0 },
	"sourdine": { "name": "Sommeil léger", "text": "La mine se réveille plus vite.", "prime": 0.25 },
	"fuites": { "name": "Fuites", "text": "Deux Pleureuses de plus. Prends un ciré.", "prime": 0.1 },
	"grisou": { "name": "Odeur suspecte", "text": "Beaucoup de grisou, beaucoup d'or.", "prime": 0.0 },
	"panne": { "name": "Économies d'huile", "text": "La lampe se vide deux fois plus vite.", "prime": 0.3 },
	"bavards": { "name": "Nuit agitée", "text": "Presque pas de géodes ordinaires.", "prime": 0.0 },
}

const CHEF := {
	"hello": ["Bienvenue chez Gravats & Fils. Le fils, c'est moi. Le reste, c'est toi."],
	"night": ["La cantine est fermée. Elle a toujours été fermée.", "Quelqu'un a encore parlé à la Roche. Évitez.", "Rappel : crier dans la mine est déconseillé, sauf en tombant.", "Le quota monte. C'est pour ton épanouissement."],
	"win": ["Quota payé. Ne prends pas la grosse tête, le casque est loué.", "Pas mal. J'ai failli sourire.", "La direction te remercie. En silence.", "Bon travail. On l'enlèvera de ta prime."],
	"fired": ["Quota raté. Rends le casque. Et le sourire.", "Tu es libre ! De partir. Maintenant."],
	"cdi": ["Cinq nuits. Personne n'avait tenu cinq nuits. Voici ton CDI : Caillou à Durée Indéterminée."],
}

const JARDER_TIPS := {
	"quake": ["Je l'avais dit. Enfin, pensé.", "Ça, c'est toi. Moi, je dormais."],
	"hurt": ["Aïe pour toi.", "Le casque se porte AU-DESSUS de la tête."],
	"gas": ["Ça sent le grisou. Ou le stagiaire.", "Ne respire pas. De manière générale."],
	"rush": ["L'ascenseur ne t'attendra pas. Moi si, longtemps.", "Cours. Avec dignité, si possible."],
	"thief": ["Une Grignote ! Protège-moi, je suis unique."],
}


const CAUSES := {
	"roche": "un caillou tombé de haut", "chute": "une chute sans grâce", "grisou": "une étincelle dans le grisou",
	"vapeur": "un bain de vapeur", "dragon": "un bébé dragon", "": "la fatigue",
}


static func stratum_index(row: int) -> int:
	for i in range(STRATA.size() - 1, -1, -1):
		if row >= STRATA[i].row:
			return i
	return 0


static func stratum(row: int) -> Dictionary:
	return STRATA[stratum_index(row)]


static func lift_depth(night: int) -> int:
	return mini(16 + (night - 1) * 12, 66)


static func quota(night: int, contract: Dictionary) -> int:
	var base: float = QUOTAS[clampi(night - 1, 0, QUOTAS.size() - 1)] * pow(1.3, maxi(0, night - QUOTAS.size()))
	return roundi(base * float(contract.quota) / 5.0) * 5
