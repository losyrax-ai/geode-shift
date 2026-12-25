extends RefCounted
## Tout le contenu chiffré du jeu : sites, couches, géodes, pierres, équipement, économie.
## Chaque entrée est repérée par un identifiant texte : on peut en ajouter
## sans rendre les anciennes sauvegardes invalides. Les textes de l'histoire sont dans story.gd.

const STEPS := 5
const SLOTS := 5
const MAX_SLOTS := 7
const QUOTAS := [120, 280, 540, 900, 1400]
const LATER_QUOTAS := [300, 480, 720, 1000, 1400]
const ROWS := [0, 14, 28, 43, 58]
const BASE_HP := [2.0, 3.0, 4.5, 6.5, 9.0]
const BASE_GOLD := [3, 4, 6, 8, 11]

const INK := Color("f8f0ea")
const SOFT := Color("d3c3cf")
const NIGHT := Color("1d1528")
const DEEP := Color("130d1b")
const TEAL := Color("17494f")
const HOT := Color("ff7a66")
const MINT := Color("8ff0d2")
const GOLD := Color("ffcf6b")
const CARD := Color("2a1f38")

## Un site par chapitre. "gen" règle le générateur de mine, "veins" ajoute des blocs spéciaux
## (genre, nombre de veines, longueur), "moves" change la physique du mineur.
const BIOMES := [
	{
		"id": "carriere", "name": "La Carrière Gravats", "title": "Période d'essai", "music": "mine1",
		"strata": [["Ardoise", Color("6d8ea0")], ["Améthyste", Color("7d68ab")], ["Braise", Color("a4545a")], ["Jade", Color("45877b")], ["Racines de Jarder", Color("6f9a45")]],
		"back": Color("120c1c"), "ambient": Color("8f86c8"), "sky": [Color("6b304c"), Color("0f0a21")], "lamp": Color("ffdcae"),
		"gen": { "caves": 0.43, "soft": 0.12, "loose": 0.035, "ore": 46, "ember": 9, "gas": 13, "pools": 0 }, "veins": [],
		"geodes": { "diva": 10, "couple": 9, "pleureuse": 10, "oeuf": 8, "perle": 7, "jarder": 6 },
		"critters": ["grignote"], "boss": "reine", "water": Color(0.2, 0.55, 0.85, 0.5),
	},
	{
		"id": "egouts", "name": "Les Égouts de Morteville", "title": "Ça sent le métier", "music": "mine2",
		"strata": [["Béton municipal", Color("8a8f86")], ["Canalisations", Color("5f8f7a")], ["Fosse (très) commune", Color("8a6a45")], ["Graisse de kebab fossile", Color("b59a4a")], ["Le Grand Collecteur", Color("4f7a3a")]],
		"back": Color("0f140e"), "ambient": Color("8fae7a"), "sky": [Color("4a5a3a"), Color("0d130f")], "lamp": Color("e8ffc0"),
		"gen": { "caves": 0.4, "soft": 0.05, "loose": 0.03, "ore": 44, "ember": 0, "gas": 24, "pools": 9 }, "veins": [[10, 30, 5]],
		"geodes": { "petomane": 11, "mytho": 9, "pleureuse": 8, "couple": 6, "diva": 5 },
		"critters": ["grignote", "residu"], "boss": "bouchon", "water": Color(0.42, 0.5, 0.16, 0.62),
	},
	{
		"id": "fournaise", "name": "La Fournaise", "title": "Chaud devant", "music": "mine3",
		"strata": [["Croûte tiède", Color("9a6a55")], ["Basalte", Color("5a4a55")], ["Soufre", Color("b8a23a")], ["Obsidienne", Color("3d3050")], ["Magma mou", Color("c2502c")]],
		"back": Color("1c0a08"), "ambient": Color("d8866a"), "sky": [Color("8a2f1c"), Color("1a0806")], "lamp": Color("ffd0a0"),
		"gen": { "caves": 0.44, "soft": 0.2, "loose": 0.05, "ore": 48, "ember": 38, "gas": 16, "pools": 0 }, "veins": [],
		"geodes": { "merguez": 10, "stresse": 9, "oeuf": 12, "diva": 5, "petomane": 4 },
		"critters": ["grignote", "braisillon"], "boss": "maman_dragon", "water": Color(0.2, 0.55, 0.85, 0.5),
	},
	{
		"id": "glace", "name": "La Glacière", "title": "Froid dans le dos", "music": "mine3",
		"strata": [["Givre", Color("a9c8d8")], ["Glace bleue", Color("6fa6d0")], ["Permafrost", Color("7a8aa8")], ["Banquise morte", Color("c9dde6")], ["Cœur gelé", Color("4f6fb0")]],
		"back": Color("0a1220"), "ambient": Color("9ac8f0"), "sky": [Color("3a5a7a"), Color("070d1a")], "lamp": Color("d8f0ff"),
		"gen": { "caves": 0.42, "soft": 0.3, "loose": 0.055, "ore": 46, "ember": 4, "gas": 6, "pools": 4 }, "veins": [[9, 46, 5]],
		"geodes": { "hibernatus": 10, "silex": 9, "pleureuse": 7, "couple": 6, "stresse": 4, "jarder": 4 },
		"critters": ["pipistrelle", "grignote"], "boss": "yeti", "water": Color(0.5, 0.8, 0.95, 0.5),
	},
	{
		"id": "jardin", "name": "Le Jardin de Jarder", "title": "Tout est bio, même les ennuis", "music": "mine2",
		"strata": [["Terreau", Color("7a5a3a")], ["Mousse", Color("5f9a4a")], ["Mycélium", Color("b89ac0")], ["Racines", Color("8a6a3a")], ["Jungle fossile", Color("3f8a5a")]],
		"back": Color("0c160c"), "ambient": Color("a8d88a"), "sky": [Color("3a6a3a"), Color("08120a")], "lamp": Color("f0ffc8"),
		"gen": { "caves": 0.41, "soft": -0.05, "loose": 0.02, "ore": 50, "ember": 0, "gas": 12, "pools": 5 }, "veins": [[11, 34, 3]],
		"geodes": { "perche": 10, "influenceuse": 9, "jarder": 10, "diva": 5, "mytho": 4, "merguez": 3 },
		"critters": ["champi", "grignote"], "boss": "papy_jarder", "water": Color(0.3, 0.7, 0.5, 0.5),
	},
	{
		"id": "bug", "name": "La Couche Pas Finie", "title": "TODO : trouver un titre", "music": "mine4",
		"strata": [["Texture manquante", Color("d14ad1")], ["Gris par défaut", Color("9a9a9a")], ["Ébauche v0.2", Color("4ad1c2")], ["Niveau de test", Color("d1b84a")], ["NullPointerite", Color("5a5a7a")]],
		"back": Color("0a0a12"), "ambient": Color("c8a0ff"), "sky": [Color("3a1a5a"), Color("05050a")], "lamp": Color("ffffff"),
		"gen": { "caves": 0.36, "soft": 0.25, "loose": 0.03, "ore": 52, "ember": 6, "gas": 10, "pools": 2 }, "veins": [[12, 44, 4]],
		"geodes": { "glitch": 10, "cube": 9, "perle": 6, "mytho": 5, "influenceuse": 4, "stresse": 4 },
		"critters": ["bogue", "grignote"], "boss": "le_bug", "water": Color(0.9, 0.2, 0.9, 0.45),
	},
	{
		"id": "vide", "name": "Le Vide", "title": "En dessous de tout", "music": "mine4",
		"strata": [["Poussière d'étoile", Color("5a4a8a")], ["Nébuleuse", Color("8a4a9a")], ["Matière grise foncée", Color("3a3a5a")], ["Antimatière molle", Color("4a8ab0")], ["Le Fond du Fond", Color("2a2040")]],
		"back": Color("04030a"), "ambient": Color("9a8aff"), "sky": [Color("2a1a4a"), Color("020108")], "lamp": Color("e0d8ff"),
		"gen": { "caves": 0.33, "soft": 0.25, "loose": 0.02, "ore": 60, "ember": 5, "gas": 8, "pools": 0 }, "veins": [],
		"geodes": { "complotiste": 10, "perle": 12, "glitch": 5, "perche": 5, "hibernatus": 4, "couple": 5 },
		"critters": ["pipistrelle", "bogue"], "boss": "mme_chiffre", "water": Color(0.3, 0.2, 0.7, 0.5), "moves": { "gravity": 0.5 },
	},
	{
		"id": "siege", "name": "Le Siège Social", "title": "Le dernier étage est en bas", "music": "mine1",
		"strata": [["Moquette", Color("7a8a9a")], ["Faux plafond", Color("c8c8b8")], ["Archives", Color("9a7a5a")], ["Open space", Color("5a8aa8")], ["Direction", Color("8a3a4a")]],
		"back": Color("0e1016"), "ambient": Color("c8d8f0"), "sky": [Color("3a4a6a"), Color("0a0c14")], "lamp": Color("f0f4ff"),
		"gen": { "caves": 0.42, "soft": 0.3, "loose": 0.02, "ore": 54, "ember": 0, "gas": 8, "pools": 0, "floors": 9 }, "veins": [[13, 30, 2]],
		"geodes": { "drh": 9, "actionnaire": 9, "coach": 9, "silex": 5, "influenceuse": 4, "mytho": 4, "cube": 3 },
		"critters": ["manager", "grignote"], "boss": "mamie", "water": Color(0.35, 0.22, 0.12, 0.6),
	},
]

## "weight" ralentit le mineur. "open" choisit la façon d'ouvrir la géode à l'atelier.
## "row" (première couche où elle apparaît) ne sert que dans la Carrière.
const GEODES := {
	"ordinaire": {
		"name": "Géode ordinaire", "color": Color("9fb4bd"), "light": Color("e4f1f4"), "value": 28, "weight": 1.0, "row": 0, "open": "jauge", "stone": "",
		"trait": "Ne dit rien. C'est reposant.",
		"found": ["…"], "carry": [], "pat": ["…", "(elle a l'air contente)"], "hurt": ["…!"], "drop": [], "cage": [],
	},
	"diva": {
		"name": "La Diva", "color": Color("d86fa8"), "light": Color("ffc0dc"), "value": 55, "weight": 1.2, "row": 0, "open": "rythme", "stone": "metronome",
		"trait": "Chante : sa valeur monte, et la mine se réveille.",
		"found": ["Enfin ! Mon public.", "Lumière sur moi, je te prie.", "Tu as vingt siècles de retard, mon grand."],
		"carry": ["La la LAAAA !", "Cette galerie a une acoustique de chiottes.", "Plus fort ? PLUS FORT !", "On dort, là-dessous ? DEBOUT, BANDE DE GRAVIERS !", "Et maintenant, le grand air du calcaire.", "Je ne chante pas faux. C'est la roche qui écoute mal.", "Ton casque me boudine."],
		"pat": ["Entracte. Et des fleurs.", "Soit. Je repose ma voix.", "Une pastille au miel, larbin."],
		"hurt": ["MA GORGE !", "Mon avocat est un granit !", "Pas le visage, je passe à la télé !"], "drop": ["Par terre ? MOI ?", "Je me produirai ailleurs, minable."], "cage": ["Ma loge est minuscule.", "Il n'y a même pas de miroir, dans ta boîte à sardines."],
	},
	"couple": {
		"name": "Le Couple", "color": Color("f0a04b"), "light": Color("ffe0a8"), "value": 26, "weight": 0.8, "row": 0, "open": "croise", "stone": "miroir",
		"trait": "Séparés, ils pèsent des tonnes. Ensemble, ils valent le triple.",
		"found": ["Tu n'aurais pas vu ma moitié ?", "On s'est engueulés au Jurassique. Pour une histoire de vaisselle."],
		"carry": ["Je n'avance plus sans ma moitié.", "Par là ! Je le sens.", "On ne s'est jamais dit au revoir. Juste « va chier »."],
		"pat": ["Tu es gentil. Mais tu n'es pas ma moitié.", "Bisou."],
		"hurt": ["Pas la tête !", "Ça, je le raconterai à ma moitié."], "drop": ["Encore un abandon."], "cage": ["Il reste une place à côté de moi ?"],
	},
	"pleureuse": {
		"name": "La Pleureuse", "color": Color("5fb8d8"), "light": Color("c8f0ff"), "value": 64, "weight": 1.1, "row": 4, "open": "doux", "stone": "larme",
		"trait": "Pleure et inonde la galerie. L'eau ramollit la roche.",
		"found": ["Tu viens pour moi ? Vraiment ?", "Il faisait si noir…"],
		"carry": ["Bouhouhou…", "C'est pas grave. (C'est grave.)", "Personne ne me ramasse jamais.", "Tu vas me vendre, c'est ça ? Comme une merde ?", "Je pleure parce que je pleure.", "Ma psy était une stalagmite. Elle ne répondait jamais."],
		"pat": ["Snif. Merci.", "Tu as les mains douces. Et sales."],
		"hurt": ["JE LE SAVAIS !", "Même toi !"], "drop": ["Voilà. Comme les autres."], "cage": ["Tu reviens, hein ?"],
	},
	"oeuf": {
		"name": "Œuf de dragon", "color": Color("e8694a"), "light": Color("ffc39a"), "value": 80, "weight": 1.5, "row": 8, "open": "doux", "stone": "braise",
		"trait": "Chauffe quand tu creuses. S'il éclot, écarte-toi.",
		"found": ["toc.", "…toc toc ?"], "carry": ["toc.", "toc toc.", "TOC TOC TOC."], "pat": ["ronron", "(il refroidit)"],
		"hurt": ["GRRR."], "drop": ["toc ?"], "cage": ["toc."],
	},
	"perle": {
		"name": "Perle du Vide", "color": Color("6a4fb0"), "light": Color("d9b8ff"), "value": 105, "weight": 1.4, "row": 16, "open": "doux", "stone": "vide",
		"trait": "Aspire tout ce qui traîne, ton casque compris.",
		"found": ["Slurp.", "Tu sens bon le métal."],
		"carry": ["J'ai encore faim.", "C'était à toi, ce casque ?", "Un petit caillou pour la route ?", "J'ai avalé un stagiaire, une fois. Fade."],
		"pat": ["BUUUURP.", "Pardon. Ça va mieux."],
		"hurt": ["Je m'en souviendrai. J'avale tout, même ça."], "drop": ["Je vais grignoter le sol."], "cage": ["Miam, une cage."],
	},
	"jarder": {
		"name": "Roche Jarder", "color": Color("9ed36a"), "light": Color("d2f5a0"), "value": 120, "weight": 1.8, "row": 10, "open": "negocie", "stone": "doigt",
		"trait": "Donne des conseils. Un sur trois est faux.",
		"found": ["Ah. Te voilà. Tu creuses mal.", "Quatre cents millions d'années que j'attends un stagiaire."],
		"carry": ["À gauche. Non, l'autre gauche.", "J'ai connu cette mine toute petite.", "Ta posture. Ton dos. Tes choix de vie.", "De mon temps, on creusait avec les dents.", "Je dis ça, je dis rien. Mais je le dis.", "Tu tiens ta pioche comme un manche. Ah, c'en est un."],
		"pat": ["Creuse là. Fais-moi confiance.", "Ici. Je suis formel. Plus ou moins."],
		"hurt": ["C'est noté dans ton dossier.", "Vise la roche. Pas LA Roche, abruti."], "drop": ["Je resterai donc ici. À juger."], "cage": ["Cet ascenseur manque de moi."],
	},
	"dragon": {
		"name": "Bébé dragon endormi", "color": Color("ff9a5a"), "light": Color("ffe2b0"), "value": 190, "weight": 1.7, "row": 999, "open": "doux", "stone": "braise",
		"trait": "Il a tout cassé, puis il s'est endormi. Vaut une fortune.",
		"found": ["zzz"], "carry": ["zzz", "zzz… miam… zzz"], "pat": ["zzz (sourire)"], "hurt": ["zz?!"], "drop": ["zzz"], "cage": ["zzz"],
	},
	"petomane": {
		"name": "Le Pétomane", "color": Color("a8a04a"), "light": Color("e8e29a"), "value": 70, "weight": 1.0, "row": 0, "open": "doux", "stone": "gaz",
		"trait": "Pète. Console-le pour un pet dirigé : ça te propulse vers le haut.",
		"found": ["Ah, de l'air frais ! Plus pour longtemps.", "C'est pas moi. C'était déjà là."],
		"carry": ["Prout.", "Oups.", "Celui-là, il venait du cœur.", "Ne te retourne pas.", "Un artiste ne s'excuse pas.", "Tire sur mon doigt. Ah non, j'ai pas de doigt.", "Quarante mille ans de fermentation, mon pote."],
		"pat": ["ATTENTION DERRIÈRE !", "Décollage !", "Serre les fesses, ça part !"],
		"hurt": ["Tu m'as fait lâcher !", "Ça, ça va se payer en méthane."], "drop": ["Je vais parfumer le coin."], "cage": ["Ferme pas la porte, tu vas le regretter."],
	},
	"mytho": {
		"name": "Le Mytho", "color": Color("d8b84a"), "light": Color("fff0a0"), "value": 60, "weight": 1.0, "row": 0, "open": "jauge", "stone": "pyrite",
		"trait": "Annonce un prix. Le vrai se découvre à la vente : du cinquième au triple.",
		"found": ["Je suis un diamant. Quarante carats.", "Tu tombes bien, je suis le roi de cette mine."],
		"carry": ["J'ai connu Beyoncé. Intimement.", "Je vaux dix mille. Minimum.", "C'est moi qui ai creusé le tunnel sous la Manche.", "J'ai un cousin à la Bourse. Il est la Bourse.", "Dans une autre version du jeu, je suis le héros.", "J'ai déjà fini ce jeu. Deux fois. Sans pioche.", "Je pisse de l'or. Mais pas là, j'ai pas envie."],
		"pat": ["Je t'aime bien. Je te mettrai sur mon testament.", "Promis, juré, craché. Ptoui."],
		"hurt": ["Même pas mal. Je suis en titane.", "J'ai fait la guerre, moi."], "drop": ["C'est moi qui te quitte."], "cage": ["Classe affaires, j'espère ?"],
	},
	"merguez": {
		"name": "Tonton Merguez", "color": Color("c2543a"), "light": Color("ffb08a"), "value": 85, "weight": 1.4, "row": 0, "open": "doux", "stone": "merguez",
		"trait": "Allume le barbecue : met le feu autour de toi et grille les bestioles.",
		"found": ["Ah ! Le p'tit jeune ! Viens goûter ça.", "C'est qui qu'a touché à mes braises ?"],
		"carry": ["Tu sais ce qu'il lui faudrait, à cette mine ? Un bon barbecue.", "De mon temps, les cailloux, on les respectait.", "Tire sur mon doigt.", "C'est pas du diesel, ça. Dommage.", "Tu veux une merguez ? Elle a que deux millions d'années.", "Je dis pas que c'était mieux avant. Je dis que c'est pire maintenant.", "T'as pas une copine ? Un copain ? Un caillou ?"],
		"pat": ["Allez, une petite bière et j'me calme.", "Bon, bon. J'éteins."],
		"hurt": ["Oh ! On respecte les anciens !", "Fais gaffe, gamin, j'ai les braises fragiles."], "drop": ["Je reste près du feu."], "cage": ["Y a pas de clim, dans ta bétaillère ?"],
	},
	"stresse": {
		"name": "Le Burn-out", "color": Color("d86a6a"), "light": Color("ffc8c8"), "value": 75, "weight": 0.9, "row": 0, "open": "doux", "stone": "xanax",
		"trait": "Panique au moindre bruit et réveille la mine. Calme, sa valeur grimpe.",
		"found": ["AH ! Pardon. Tu m'as fait peur.", "Je suis en arrêt maladie, normalement."],
		"carry": ["On va tous mourir.", "J'ai trois cents mails non lus.", "C'était quoi, ce bruit ? C'ÉTAIT QUOI ?", "Je gère. Je gère. Je gère pas.", "Mon médecin m'a dit d'éviter les mines. Et les médecins.", "Tu respires fort. Arrête de respirer.", "Je sens que le niveau va planter."],
		"pat": ["Inspire… expire… ok.", "Merci. Tu es mon lieu sûr."],
		"hurt": ["JE LE SAVAIS JE LE SAVAIS JE LE SAVAIS", "AAAAAAH !"], "drop": ["NE ME LAISSE PAS !"], "cage": ["C'est fermé ? C'est bien fermé ?"],
	},
	"hibernatus": {
		"name": "Hibernatus", "color": Color("8fc8e8"), "light": Color("e0f6ff"), "value": 90, "weight": 2.6, "row": 0, "open": "jauge", "stone": "givre",
		"trait": "Congelé : il pèse un âne mort. Réchauffe-le (feu ou frictions) et il vaut le double.",
		"found": ["…glglgl…", "B-b-bonjour. On est en q-quelle année ?"],
		"carry": ["Giscard est toujours président ?", "C'est quoi, un internet ?", "T'aurais pas des francs ?", "J'ai laissé le gaz allumé en 1974.", "Mon Minitel me manque.", "Vous avez toujours la télé en noir et blanc ?", "De mon temps, les jeux vidéo, c'était deux barres et un carré. C'était mieux."],
		"pat": ["Ah oui, frotte, frotte.", "Ça revient. Je sens mes facettes."],
		"hurt": ["Aïe. Enfin, je crois. Je sens plus rien."], "drop": ["Je me recongèle, alors."], "cage": ["Chouette, un monte-charge. Moderne !"],
	},
	"silex": {
		"name": "Camarade Silex", "color": Color("b8483a"), "light": Color("ff9a8a"), "value": 80, "weight": 1.2, "row": 0, "open": "negocie", "stone": "piquet",
		"trait": "Lance des grèves : tout ton sac pèse double. Négocie à temps et tout le monde prend de la valeur.",
		"found": ["Camarade ! Tu tombes bien, on manquait de bras.", "Tu es syndiqué, au moins ?"],
		"carry": ["Les géodes ne sont pas une marchandise !", "Tu es payé combien pour me porter ? C'est du vol.", "On lâche rien !", "Le patronat, c'est comme le grisou : ça pue et ça finit par péter.", "Ce jeu n'a même pas de convention collective.", "Trente-cinq heures ? On en fait trente-cinq par nuit, oui !", "Le joueur, là, derrière l'écran, il cotise ?"],
		"pat": ["Bon. On reprend le travail. Sous conditions.", "Accord signé. Provisoirement."],
		"hurt": ["Violence patronale !", "Ce sera dans le tract de demain !"], "drop": ["Occupation des lieux !"], "cage": ["Je monte, mais je n'approuve pas."],
	},
	"perche": {
		"name": "Le Perché", "color": Color("9a7ad8"), "light": Color("e0d0ff"), "value": 80, "weight": 0.6, "row": 0, "open": "doux", "stone": "champi",
		"trait": "A goûté les champignons. Avec lui tu flottes : sauts plus hauts, chutes sans bobo.",
		"found": ["Wooow. T'es vrai, toi ?", "Chut. Écoute. Les murs respirent."],
		"carry": ["Et si c'était nous, la roche ?", "T'as déjà regardé tes mains ? Genre, VRAIMENT regardé ?", "Le haut, le bas… c'est politique, mec.", "Je sens qu'on nous observe. À travers un genre de… vitre.", "On est des pixels, frère. Des pixels qui creusent.", "J'ai parlé à un champignon. Il a dit de te dire bonjour.", "Tout est connecté. Sauf le wifi."],
		"pat": ["T'en veux ?", "Ça monte, ça monte…"],
		"hurt": ["Hé… doucement… la violence c'est… c'est quoi déjà ?"], "drop": ["Je vais rester là. Devenir un avec le sol."], "cage": ["On décolle ? On a déjà décollé ?"],
	},
	"influenceuse": {
		"name": "L'Influenceuse", "color": Color("ff8ac8"), "light": Color("ffd8f0"), "value": 60, "weight": 0.9, "row": 0, "open": "rythme", "stone": "buzz",
		"trait": "Veut du contenu : explosions, réactions en chaîne et bestioles écrasées font grimper sa valeur.",
		"found": ["Coucou les cailloux ! On se retrouve pour un nouveau vlog !", "Ohlala, l'ambiance DARK, j'adore."],
		"carry": ["N'oubliez pas de vous abonner !", "Code promo PIOCHE10, lien en bio.", "Fais un truc. N'importe quoi. Tombe, au pire.", "C'est mou, là. Mon engagement s'effondre.", "Cette vidéo est sponsorisée par Gravats & Fils. Hélas.", "Tu peux recreuser ça ? J'avais pas le bon angle.", "On dit pas « caillou », on dit « créateur de minéral »."],
		"pat": ["Selfie ! Souris. Non, pas comme ça.", "Story ! Fais genre t'es content de bosser."],
		"hurt": ["MON MEILLEUR PROFIL !", "Ça va faire des vues, remarque."], "drop": ["Unfollow."], "cage": ["Unboxing dans dix minutes, les amis !"],
	},
	"glitch": {
		"name": "Le Glitch", "color": Color("e04ae0"), "light": Color("ffc0ff"), "value": 95, "weight": 1.0, "row": 0, "open": "croise", "stone": "overflow",
		"trait": "Console-le pour traverser la roche d'un bond. Duplique parfois les pépites.",
		"found": ["T̷e̴x̶t̵u̷r̸e̵ introuvable.", "Bonjour. Je suis un objet de test. Ne me livrez pas."],
		"carry": ["Erreur 404 : dignité non trouvée.", "Je suis à la fois dans ton sac et à l'atelier. C'est rien, c'est quantique.", "undefined undefined undefined", "Ton score est de NaN. Bravo ?", "J'ai vu le code. T'es une capsule avec un casque.", "Le dev a écrit « à corriger plus tard » en 2026. On est plus tard.", "Appuie sur Alt+F4 pour un bonus. Non je déconne. Ou pas."],
		"pat": ["Saut de mémoire !", "Je te téléporte. Probablement en un seul morceau."],
		"hurt": ["Segfault !", "Core dumped. Dans ton sac."], "drop": ["Désalloué."], "cage": ["Sauvegarde en cours… ne pas éteindre le caillou."],
	},
	"cube": {
		"name": "Cube.001", "color": Color("9a9a9a"), "light": Color("e8e8e8"), "value": 30, "weight": 1.0, "row": 0, "open": "jauge", "stone": "defaut",
		"trait": "Le cube par défaut. Ne sait rien faire. Sa pierre, en revanche…",
		"found": ["Ne me supprime pas. Tout le monde me supprime.", "Je suis le cube par défaut. Enchanté. Désolé."],
		"carry": ["J'étais là avant tout le monde, tu sais.", "On devait me remplacer par un vrai modèle. On ne l'a jamais fait.", "Je n'ai même pas de texture. Je suis gris de naissance.", "Un jour, je serai une sphère.", "Tu me gardes, hein ? Dis ?", "Même le Pétomane a une personnalité."],
		"pat": ["Oh. Personne ne m'avait jamais sélectionné gentiment.", "Merci. Vraiment."],
		"hurt": ["C'est mérité, sans doute."], "drop": ["Ah. Voilà. Supprimé."], "cage": ["Une scène ! Je suis dans une scène !"],
	},
	"complotiste": {
		"name": "Le Complotiste", "color": Color("5a8a5a"), "light": Color("b8f0b8"), "value": 100, "weight": 1.1, "row": 0, "open": "negocie", "stone": "alu",
		"trait": "Sait où sont les choses cachées : géodes et vitrines secrètes. Enfin, deux fois sur trois.",
		"found": ["Chut. Ils nous écoutent.", "Tu as mis longtemps. Suspect."],
		"carry": ["La surface n'existe pas. T'as déjà vu la surface ? Non. Un fond peint.", "Le quota, c'est pour financer les reptiliens.", "Fais tes propres recherches. Dans la roche.", "Quelqu'un nous contrôle. Avec un clavier. Je le SENS.", "Le Chef et le Fils, c'est la même personne. Réfléchis.", "Les Grignotes, c'est le gouvernement.", "On n'a jamais marché sur la Lune. On a creusé dessous."],
		"pat": ["Je te le dis à toi : c'est par là.", "Suis la flèche. Ne dis rien à personne."],
		"hurt": ["Tu bosses pour EUX !", "C'est exactement ce qu'ILS voudraient."], "drop": ["Ils m'ont eu."], "cage": ["Une cage de Faraday ? Parfait."],
	},
	"drh": {
		"name": "Le DRH", "color": Color("5a6a8a"), "light": Color("c8d8f0"), "value": 150, "weight": 1.3, "row": 0, "open": "negocie", "stone": "plansocial",
		"trait": "Licencie la géode du dessus de ton sac. Console-le à temps pour annuler la procédure.",
		"found": ["Asseyez-vous. Ah, vous n'avez pas de chaise.", "On va faire un point sur votre savoir-être."],
		"carry": ["On est une grande famille. Une famille qui licencie.", "Votre attitude n'est pas alignée avec nos valeurs.", "C'est pas un licenciement, c'est une libération de potentiel.", "Je note. Je note tout.", "Il faut savoir sortir de sa zone de confort. Par la fenêtre, par exemple.", "Vous êtes où, sur une échelle de un à viré ?", "Bienveillance. Voilà. C'est dit. On peut reprendre."],
		"pat": ["Procédure suspendue. Pour l'instant.", "Soit. Je range le recommandé."],
		"hurt": ["Faute grave.", "Entretien préalable. Demain, 8 h."], "drop": ["Vous recevrez un courrier."], "cage": ["Ce n'est pas aux normes. Je note."],
	},
	"actionnaire": {
		"name": "L'Actionnaire", "color": Color("d8b040"), "light": Color("fff0b0"), "value": 110, "weight": 1.6, "row": 0, "open": "croise", "stone": "dividende",
		"trait": "Prend de la valeur à chaque seconde portée, mais se sert sur tes pépites.",
		"found": ["Combien tu rapportes, toi ?", "Ne me touche pas avec des mains de salarié."],
		"carry": ["Le temps, c'est mon argent.", "Tu creuses, je touche. C'est beau, le capitalisme.", "J'ai optimisé mes impôts dans un caillou aux Caïmans.", "Va plus vite, tu coûtes.", "Je ne travaille pas. Je « détiens ».", "Ruisselle, ruisselle… ah non, ça ruisselle pas.", "Cette pépite était à moi. Celle-là aussi."],
		"pat": ["Flatte-moi encore.", "Bien. Le cours remonte."],
		"hurt": ["Mon portefeuille !", "Je vends tout !"], "drop": ["Délocalisé."], "cage": ["Pas de première classe ? Scandaleux."],
	},
	"coach": {
		"name": "Le Coach", "color": Color("4ac8a0"), "light": Color("c0ffe8"), "value": 95, "weight": 0.9, "row": 0, "open": "rythme", "stone": "hustle",
		"trait": "Te motive : tu vas plus vite et tu pioches comme un sourd. Il ne se tait jamais.",
		"found": ["Salut champion ! Prêt à devenir la meilleure version de toi-même ?", "Tu n'as pas trouvé une géode. Tu as trouvé une OPPORTUNITÉ."],
		"carry": ["On lâche rien ! Mindset !", "Je me lève à quatre heures pour méditer sur mon chiffre d'affaires.", "L'échec n'existe pas. Sauf pour toi, là, tout à l'heure.", "Ta zone de confort, c'est une prison. Ta mine aussi, remarque.", "J'ai une formation à 1 997 G. Lien en bio.", "Le sommeil, c'est pour les pauvres.", "Répète après moi : JE SUIS UN GAGNANT. Plus fort, t'es dans un jeu, personne t'entend."],
		"pat": ["Ok, ok, je me tais. Deux minutes.", "Silence stratégique. J'intègre."],
		"hurt": ["La douleur, c'est de la faiblesse qui s'en va !", "Feedback reçu !"], "drop": ["Tu m'abandonnes ? Mentalité de perdant."], "cage": ["Ascenseur social ! Tu vois, ça marche !"],
	},
}

## Comment on parle d'elles dans une phrase.
const CALLED := {
	"ordinaire": "une géode", "diva": "la Diva", "couple": "la moitié d'un couple", "pleureuse": "la Pleureuse",
	"oeuf": "l'œuf", "perle": "la Perle", "jarder": "la Roche Jarder", "dragon": "le bébé dragon",
	"petomane": "le Pétomane", "mytho": "le Mytho", "merguez": "Tonton Merguez", "stresse": "le Burn-out",
	"hibernatus": "Hibernatus", "silex": "le Camarade Silex", "perche": "le Perché", "influenceuse": "l'Influenceuse",
	"glitch": "le Glitch", "cube": "Cube.001", "complotiste": "le Complotiste", "drh": "le DRH",
	"actionnaire": "l'Actionnaire", "coach": "le Coach",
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
	"gaz": { "name": "Gaz noble", "color": Color("d8d27a"), "text": "Un bloc cassé sur huit lâche un pet explosif. Noble, mais explosif." },
	"pyrite": { "name": "Or des fous", "color": Color("ffe27a"), "text": "Les veines d'or donnent moitié plus de pépites. Certaines sont même vraies." },
	"merguez": { "name": "Pierre à barbecue", "color": Color("e0603a"), "text": "Le feu fait deux fois plus mal, et les bestioles qui t'approchent grillent." },
	"xanax": { "name": "Cristal zen", "color": Color("ffb0b0"), "text": "Quand la mine gronde, toi tu restes calme : +50 % de dégâts au-dessus de la moitié du bruit." },
	"givre": { "name": "Éclat de givre", "color": Color("b8e8ff"), "text": "Un coup sur quatre gèle la roche et frappe trois fois plus fort." },
	"piquet": { "name": "Piquet de grève", "color": Color("ff7a6a"), "text": "Reste immobile une seconde : ton prochain coup frappe quatre fois plus fort." },
	"champi": { "name": "Spore rebondie", "color": Color("c8a8ff"), "text": "Chaque coup rebondit sur un bloc voisin au hasard." },
	"buzz": { "name": "Pierre virale", "color": Color("ff9ad8"), "text": "Une réaction en chaîne de cinq blocs ou plus rapporte de l'or. Ça fait le buzz." },
	"overflow": { "name": "Dépassement d'entier", "color": Color("f070f0"), "text": "Un coup sur douze déborde et frappe dix fois plus fort. C'est un bug. On le garde." },
	"defaut": { "name": "Valeur par défaut", "color": Color("c8c8c8"), "text": "Chacune de tes autres pierres compte comme si tu en avais une de plus." },
	"alu": { "name": "Chapeau en alu", "color": Color("d0e0d0"), "text": "Les explosions ne te blessent plus. ILS ne peuvent plus t'atteindre." },
	"plansocial": { "name": "Plan social", "color": Color("8a9ac0"), "text": "Un bloc tombé sous le tiers de sa solidité est remercié sur-le-champ." },
	"dividende": { "name": "Dividende", "color": Color("ffd070"), "text": "Tes ventes à l'atelier rapportent 8 % de plus." },
	"hustle": { "name": "Mindset", "color": Color("70e0b8"), "text": "Tu pioches 12 % plus vite. Tu n'as plus de vie, mais tu pioches." },
}

## Équipement : coût = base × croissance ^ niveau.
const GEAR := {
	"pioche": { "name": "Pioche", "base": 80.0, "growth": 1.42, "max": 80, "text": "Frappe plus fort (×1,25 par niveau)" },
	"lampe": { "name": "Lampe", "base": 50.0, "growth": 2.3, "max": 5, "text": "Éclaire plus loin et tient plus longtemps" },
	"sac": { "name": "Sac", "base": 70.0, "growth": 2.6, "max": 5, "text": "+1 géode portée, charge mieux répartie" },
	"bottes": { "name": "Bottes", "base": 60.0, "growth": 2.5, "max": 5, "text": "Marche, saut et escalade plus rapides" },
	"casque": { "name": "Casque", "base": 80.0, "growth": 3.0, "max": 4, "text": "+1 point de vie" },
	"treuil": { "name": "Treuil", "base": 150.0, "growth": 3.0, "max": 3, "text": "Ascenseur plus rapide, et il t'attend 5 s de plus" },
	"detecteur": { "name": "Détecteur", "base": 220.0, "growth": 3.4, "max": 3, "text": "Bipe et montre la géode la plus proche" },
	"gants": { "name": "Gants", "base": 260.0, "growth": 4.0, "max": 2, "text": "Extraction avec un seul côté dégagé, puis sac 15 % plus léger" },
}

## Objets à usage unique. Le prix suit la richesse du site.
const ITEMS := {
	"dynamite": { "name": "Dynamite", "cost": 40, "key": "objet1", "text": "Gros boum là où tu vises. Recule." },
	"sandwich": { "name": "Sandwich", "cost": 60, "key": "objet2", "text": "Rend un point de vie. Jambon d'origine inconnue." },
	"cafe": { "name": "Café", "cost": 45, "key": "objet3", "text": "Douze secondes à courir et piocher comme un damné." },
	"fusee": { "name": "Fusée de détresse", "cost": 35, "key": "objet4", "text": "Un câble de secours te hisse d'un coup dans l'ascenseur, sac compris." },
	"canari": { "name": "Jean-Canari", "cost": 30, "key": "", "text": "Repère le grisou pour toute la nuit. Il meurt à la fin. Il revient. On ne pose pas de questions." },
	"pq": { "name": "Rouleau de PQ", "cost": 15, "key": "", "text": "Triple épaisseur. La boue ne te ralentit plus pendant une nuit." },
}
const ITEM_STACK := 3

const CONTRACTS := [
	{ "id": "court", "name": "Petit poste", "minutes": 5.0, "quota": 0.75, "text": "Pour ceux qui ont une vie. Donc pas toi." },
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
	"greve": { "name": "Préavis de grève", "text": "Les géodes traînent des pieds : elles pèsent un tiers de plus.", "prime": 0.35 },
	"arrivage": { "name": "Arrivage", "text": "Moitié plus de géodes. Ne cherche pas d'où elles viennent.", "prime": 0.0 },
	"huissier": { "name": "Visite de l'huissier", "text": "Maître Saisie te suit toute la nuit et se sert dans ton sac.", "prime": 0.4 },
	"kevin": { "name": "Kévin t'accompagne", "text": "Il creuse au hasard. Souvent là où il ne faut pas.", "prime": 0.15 },
	"pot": { "name": "Pot de départ", "text": "Les Grignotes sont bourrées : nombreuses, mais lentes.", "prime": 0.15 },
}

## Bestioles. "mode" : voleur, fonceur, tireur, diviseur.
const CRITTERS := {
	"grignote": { "name": "Grignote", "mode": "voleur", "hp": 1.5, "speed": 3.1, "color": Color("7a3f8f"), "digs": true, "text": "Vole une géode et part la manger." },
	"huissier": { "name": "Maître Saisie", "mode": "voleur", "hp": 4.0, "speed": 2.2, "color": Color("3a3a4a"), "digs": true, "text": "Huissier. Saisit tes géodes au nom de ta dette." },
	"residu": { "name": "Le Résidu", "mode": "diviseur", "hp": 2.5, "speed": 1.6, "color": Color("7a6a2a"), "digs": false, "text": "Tas de boue vivant. Se coupe en deux quand on le frappe." },
	"braisillon": { "name": "Braisillon", "mode": "fonceur", "hp": 1.5, "speed": 3.4, "color": Color("ff6a2a"), "digs": true, "text": "Petit diable qui met le feu partout où il passe." },
	"pipistrelle": { "name": "Pipistrelle relou", "mode": "fonceur", "hp": 1.0, "speed": 4.4, "color": Color("5a6a9a"), "digs": false, "text": "Chauve-souris. Te fonce dessus et te fait lâcher ton or." },
	"champi": { "name": "Champi-cracheur", "mode": "tireur", "hp": 2.0, "speed": 0.0, "color": Color("c86ad8"), "digs": false, "text": "Crache des spores qui te font voir flou." },
	"bogue": { "name": "Bogue", "mode": "fonceur", "hp": 1.5, "speed": 3.0, "color": Color("e04ae0"), "digs": true, "text": "Se téléporte. Ce n'est pas voulu. Rien ici n'est voulu." },
	"manager": { "name": "Manager", "mode": "tireur", "hp": 3.0, "speed": 1.2, "color": Color("4a5a7a"), "digs": false, "text": "Lance des réunions. Si l'une te touche, tu es bloqué dedans." },
}

## Installations de la base : elles rapportent chaque nuit, et un peu quand le jeu est fermé.
const SITES := {
	"kevin": { "name": "Stagiaires", "who": "kevin", "cost": 110.0, "yield": 14.0, "from": 3, "text": "Des Kévins. Ils creusent, ils se perdent, ils coûtent une misère." },
	"elevage": { "name": "Élevage de Grignotes", "who": "kevin", "cost": 550.0, "yield": 52.0, "from": 6, "text": "Elles font des crottes dorées. On ne veut pas savoir pourquoi." },
	"musee": { "name": "Musée des Trucs Trouvés", "who": "jeu", "cost": 1800.0, "yield": 60.0, "from": 8, "text": "Rapporte davantage pour chaque vitrine secrète découverte." },
	"buvette": { "name": "Buvette clandestine", "who": "dede", "cost": 4200.0, "yield": 330.0, "from": 11, "text": "Gnôle de Pleureuse. Tout le monde y passe, même l'huissier." },
	"onlycailloux": { "name": "Compte OnlyCailloux", "who": "diva", "cost": 16000.0, "yield": 1150.0, "from": 16, "text": "La Diva montre ses facettes. Contenu réservé aux abonnés." },
	"crypto": { "name": "Ferme à GravatCoins", "who": "jeanmi", "cost": 60000.0, "yield": 4200.0, "from": 21, "text": "Rapporte entre rien du tout et beaucoup trop. Selon l'humeur de Jean-Mi." },
	"secte": { "name": "Secte de la Machine à Café", "who": "josiane", "cost": 240000.0, "yield": 15000.0, "from": 26, "text": "Les fidèles donnent tout. La machine ne rend jamais la monnaie." },
	"tourisme": { "name": "Tourisme spatial low-cost", "who": "chef", "cost": 950000.0, "yield": 56000.0, "from": 31, "text": "On envoie des touristes dans le Vide. L'aller est compris." },
}
const SITE_GROWTH := 1.5
const SITE_MAX := 30

## Avantages définitifs achetés en tickets resto au comité d'entreprise.
const PERKS := {
	"nego": { "name": "Bagout", "costs": [2, 3, 4, 6, 8], "text": "+6 % sur toutes tes ventes par niveau" },
	"piston": { "name": "Pistonné", "costs": [2, 3, 5, 7], "text": "Quotas réduits de 5 % par niveau" },
	"slot": { "name": "Monture élargie", "costs": [6, 14], "text": "+1 emplacement de pierre sur la pioche" },
	"mutuelle": { "name": "Mutuelle", "costs": [4, 9], "text": "+1 point de vie" },
	"poches": { "name": "Grandes poches", "costs": [3, 6], "text": "+1 exemplaire de chaque objet" },
	"syndique": { "name": "Syndiqué", "costs": [2, 4, 6], "text": "Les intérêts de ta dette baissent d'un tiers par niveau" },
	"coffre": { "name": "Coffre agrandi", "costs": [2, 3, 5, 7], "text": "+4 places dans le coffre" },
	"flair": { "name": "Flair", "costs": [3, 6, 9], "text": "Davantage de géodes rares, moins d'ordinaires" },
	"rab": { "name": "Rab de nuit", "costs": [3, 5, 8], "text": "+25 secondes à chaque poste" },
}

## Médailles du travail. "stat" est un compteur de carrière, "at" le seuil.
const MEDALS := [
	{ "id": "blocs1", "name": "Petit bras", "stat": "blocks", "at": 500, "text": "Casser 500 blocs." },
	{ "id": "blocs2", "name": "Marteau-piqueur", "stat": "blocks", "at": 5000, "text": "Casser 5 000 blocs." },
	{ "id": "blocs3", "name": "Catastrophe géologique", "stat": "blocks", "at": 25000, "text": "Casser 25 000 blocs. La planète a porté plainte." },
	{ "id": "ventes1", "name": "Camelot", "stat": "sold", "at": 40, "text": "Vendre 40 géodes." },
	{ "id": "ventes2", "name": "Trafiquant", "stat": "sold", "at": 250, "text": "Vendre 250 géodes." },
	{ "id": "ko1", "name": "Carte de fidélité de l'infirmerie", "stat": "kos", "at": 5, "text": "Finir 5 fois sur un brancard." },
	{ "id": "ko2", "name": "Increvable (non)", "stat": "kos", "at": 20, "text": "Finir 20 fois sur un brancard. À ce stade c'est un choix." },
	{ "id": "pat1", "name": "Tactile", "stat": "patted", "at": 60, "text": "Consoler 60 fois une géode." },
	{ "id": "chain1", "name": "Effet domino", "stat": "best_chain", "at": 40, "text": "Une réaction en chaîne de 40 blocs." },
	{ "id": "chain2", "name": "Fin du monde", "stat": "best_chain", "at": 110, "text": "Une réaction en chaîne de 110 blocs." },
	{ "id": "vol1", "name": "Dératiseur", "stat": "critters", "at": 30, "text": "Écraser 30 bestioles." },
	{ "id": "vol2", "name": "Extinction de masse", "stat": "critters", "at": 200, "text": "Écraser 200 bestioles." },
	{ "id": "trouve1", "name": "Curieux", "stat": "finds", "at": 5, "text": "Découvrir 5 vitrines secrètes." },
	{ "id": "trouve2", "name": "Fouille-merde", "stat": "finds", "at": 15, "text": "Découvrir 15 vitrines secrètes." },
	{ "id": "trouve3", "name": "Conservateur du musée", "stat": "finds", "at": 28, "text": "Découvrir toutes les vitrines secrètes." },
	{ "id": "prout1", "name": "Vent arrière", "stat": "farts", "at": 25, "text": "Décoller 25 fois grâce au Pétomane." },
	{ "id": "boss1", "name": "Tueur de patronnes", "stat": "bosses", "at": 1, "text": "Battre un premier boss." },
	{ "id": "boss2", "name": "Plan de carrière", "stat": "bosses", "at": 4, "text": "Battre quatre boss." },
	{ "id": "boss3", "name": "Fin de contrat", "stat": "bosses", "at": 8, "text": "Battre les huit boss." },
	{ "id": "nuits1", "name": "Insomniaque", "stat": "nights", "at": 10, "text": "Travailler 10 nuits." },
	{ "id": "nuits2", "name": "Meuble de la boîte", "stat": "nights", "at": 40, "text": "Travailler 40 nuits." },
	{ "id": "nuits3", "name": "Il habite ici", "stat": "nights", "at": 100, "text": "Travailler 100 nuits. Appelle ta mère." },
	{ "id": "or1", "name": "Premier million (de centimes)", "stat": "earned", "at": 10000, "text": "Gagner 10 000 G au total." },
	{ "id": "or2", "name": "Nouveau riche", "stat": "earned", "at": 500000, "text": "Gagner 500 000 G au total." },
	{ "id": "or3", "name": "Oligarque du gravier", "stat": "earned", "at": 20000000, "text": "Gagner 20 millions de G au total." },
	{ "id": "temps1", "name": "Juste cinq minutes", "stat": "seconds", "at": 3600, "text": "Jouer une heure. Tu avais dit cinq minutes." },
	{ "id": "temps2", "name": "Va te coucher", "stat": "seconds", "at": 18000, "text": "Jouer cinq heures. Sérieusement." },
	{ "id": "wagon1", "name": "Sans les mains", "stat": "clean_rides", "at": 1, "text": "Finir une descente en wagonnet sans un choc." },
	{ "id": "libre", "name": "Libre !", "stat": "", "at": 0, "text": "Rembourser toute ta dette." },
	{ "id": "grec", "name": "Modèle grec", "stat": "", "at": 0, "text": "Devoir deux fois plus que ce que la banque tolère." },
	{ "id": "faillite", "name": "Faillite frauduleuse", "stat": "bankruptcies", "at": 1, "text": "Déclarer faillite. C'est légal. Enfin, c'est toléré." },
	{ "id": "nuit", "name": "Oiseau de nuit", "stat": "", "at": 0, "text": "Jouer entre 2 h et 5 h du matin. Pour de vrai." },
	{ "id": "noel", "name": "Joyeux Noël", "stat": "", "at": 0, "text": "Jouer un 25 décembre. Ta famille te cherche." },
	{ "id": "patron", "name": "C'est qui le patron ?", "stat": "", "at": 0, "text": "Détenir 51 parts de Gravats & Fils." },
	{ "id": "tout", "name": "Seul maître à bord", "stat": "", "at": 0, "text": "Détenir les 100 parts." },
]

const CAUSES := {
	"roche": "un caillou tombé de haut", "chute": "une chute sans grâce", "grisou": "une étincelle dans le grisou",
	"vapeur": "un bain de vapeur", "dragon": "un bébé dragon", "prout": "un pet mal négocié", "bestiole": "une bestiole mal lunée",
	"reunion": "une réunion qui aurait pu être un mail", "dynamite": "ta propre dynamite, bravo", "": "la fatigue",
}

const START_DEBT := 800
const INTEREST := 0.03
const SHARES := 100

static var chapter := 0
static var _strata: Array = []


## À appeler avant de fabriquer une mine : fixe le site et la richesse de ses couches.
static func enter(new_chapter: int) -> void:
	chapter = maxi(0, new_chapter)
	_strata.clear()
	var site: Dictionary = biome()
	for i in range(ROWS.size()):
		_strata.append({
			"row": ROWS[i], "name": site.strata[i][0], "color": site.strata[i][1],
			"hp": BASE_HP[i] * hp_scale(chapter), "gold": maxi(1, roundi(BASE_GOLD[i] * value_scale(chapter))),
		})


static func biome(of_chapter: int = -1) -> Dictionary:
	return BIOMES[(chapter if of_chapter < 0 else of_chapter) % BIOMES.size()]


static func strata() -> Array:
	if _strata.is_empty():
		enter(chapter)
	return _strata


static func stratum_index(row: int) -> int:
	for i in range(ROWS.size() - 1, -1, -1):
		if row >= ROWS[i]:
			return i
	return 0


static func stratum(row: int) -> Dictionary:
	return strata()[stratum_index(row)]


## La roche durcit et l'argent enfle de chapitre en chapitre : les nombres montent, c'est le plaisir du métier.
## Au-delà du 45e chapitre les nombres ne grossissent plus : ils ne tiendraient plus dans la mémoire.
static func hp_scale(of_chapter: int) -> float:
	return pow(1.6, mini(of_chapter, 45))


static func value_scale(of_chapter: int) -> float:
	return pow(1.9, mini(of_chapter, 45))


static func lift_depth(step: int) -> int:
	return mini(16 + (step - 1) * 12, 66)


static func quota(of_chapter: int, step: int, contract: Dictionary, cut: float = 0.0) -> int:
	var table: Array = QUOTAS if of_chapter == 0 else LATER_QUOTAS
	var base: float = table[clampi(step - 1, 0, STEPS - 1)] * value_scale(of_chapter)
	return maxi(5, roundi(base * float(contract.quota) * (1.0 - cut) / 5.0) * 5)


static func pick_power(level: int) -> float:
	return snappedf(pow(1.25, level), 0.01)


static func gear_cost(id: String, level: int) -> int:
	return roundi(GEAR[id].base * pow(GEAR[id].growth, level) / 5.0) * 5


static func item_cost(id: String, of_chapter: int) -> int:
	return roundi(ITEMS[id].cost * value_scale(of_chapter) / 5.0) * 5


static func site_cost(id: String, level: int) -> int:
	return roundi(SITES[id].cost * pow(SITE_GROWTH, level) / 5.0) * 5


static func site_yield(id: String, level: int) -> float:
	return 0.0 if level <= 0 else SITES[id].yield * pow(level, 1.22)


static func share_price(owned: int) -> int:
	return roundi(450.0 * pow(1.085, owned) / 10.0) * 10


## Écrit un montant lisible : 1 250, 38,4 k, 2,1 M, puis Md (milliard), Bn (billion), Bd (billiard).
static func money(amount: float) -> String:
	var value := absf(amount)
	var text := ""
	if value >= 1000000000000000.0:
		text = ("%.2f" % (value / 1000000000000000.0)).replace(".", ",") + " Bd"
	elif value >= 1000000000000.0:
		text = ("%.2f" % (value / 1000000000000.0)).replace(".", ",") + " Bn"
	elif value >= 1000000000.0:
		text = ("%.2f" % (value / 1000000000.0)).replace(".", ",") + " Md"
	elif value >= 1000000.0:
		text = ("%.2f" % (value / 1000000.0)).replace(".", ",") + " M"
	elif value >= 100000.0:
		text = ("%.0f" % (value / 1000.0)) + " k"
	elif value >= 10000.0:
		text = ("%.1f" % (value / 1000.0)).replace(".", ",") + " k"
	else:
		text = str(roundi(value))
		if text.length() > 3:
			text = text.insert(text.length() - 3, " ")
	return ("-" if amount < 0.0 else "") + text
