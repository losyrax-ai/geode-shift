extends RefCounted
## Tous les textes de l'histoire : personnages, scènes, répliques d'interphone, événements, dépêches.
## Dans un texte, {joueur}, {heure}, {temps}, {blocs}, {ko}, {dette}, {or}, {dossier}, {date}
## sont remplacés par de vraies valeurs : le jeu sait des choses sur la personne qui joue.

## "kind" : humain (visage dessiné), geode (portrait de géode), jeu (un écran qui parle), bete (boss).
const PEOPLE := {
	"jeu": { "name": "Le Jeu", "kind": "jeu", "color": Color("8ff0d2"), "voice": ["i", 1.5] },
	"chef": {
		"name": "Le Chef (Gérard Gravats, le Fils)", "kind": "humain", "color": Color("ff7a66"), "voice": ["o", 0.8],
		"look": { "skin": Color("f2c2a0"), "hair": Color("5a3a22"), "top": "calvitie", "eyes": "normal", "mouth": "dents", "extra": ["moustache", "cravate"], "shirt": Color("e8e0d0") },
	},
	"mamie": {
		"name": "Mamie Gravats", "kind": "humain", "color": Color("d8a0ff"), "voice": ["e", 0.62],
		"look": { "skin": Color("e8c8b0"), "hair": Color("e8e8f0"), "top": "chignon", "eyes": "lunettes", "mouth": "moue", "extra": ["rides", "collier", "clope"], "shirt": Color("8a4a9a") },
	},
	"kevin": {
		"name": "Kévin", "kind": "humain", "color": Color("ffd45e"), "voice": ["a", 1.45],
		"look": { "skin": Color("ffd8b8"), "hair": Color("e8b84a"), "top": "casquette", "eyes": "normal", "mouth": "sourire", "extra": ["boutons"], "shirt": Color("4ac8e0") },
	},
	"josiane": {
		"name": "Josiane, du magasin", "kind": "humain", "color": Color("ff9ad5"), "voice": ["a", 0.9],
		"look": { "skin": Color("f0c8a8"), "hair": Color("c8442a"), "top": "permanente", "eyes": "fatigue", "mouth": "plat", "extra": ["clope", "mouche"], "shirt": Color("5a8a5a") },
	},
	"jeanmi": {
		"name": "Jean-Mi, trader", "kind": "humain", "color": Color("7ce8e0"), "voice": ["e", 1.2],
		"look": { "skin": Color("f0c098"), "hair": Color("2a2030"), "top": "gomina", "eyes": "soleil", "mouth": "dents", "extra": ["cravate"], "shirt": Color("f8f8ff") },
	},
	"agios": {
		"name": "M. Agios, banquier", "kind": "humain", "color": Color("b8c8e8"), "voice": ["o", 0.7],
		"look": { "skin": Color("e0d0c8"), "hair": Color("707080"), "top": "hautdeforme", "eyes": "monocle", "mouth": "sourire", "extra": ["moustache", "noeud"], "shirt": Color("2a2a3a") },
	},
	"dede": {
		"name": "Dédé la Combine", "kind": "humain", "color": Color("c8b88a"), "voice": ["o", 1.0],
		"look": { "skin": Color("d8a880"), "hair": Color("3a2a20"), "top": "chapeau", "eyes": "soleil", "mouth": "sourire", "extra": ["barbe", "clope"], "shirt": Color("7a6a4a") },
	},
	"chiffre": {
		"name": "Mme Chiffre, URSSAF", "kind": "humain", "color": Color("a0a8c0"), "voice": ["i", 0.95],
		"look": { "skin": Color("e8d0c0"), "hair": Color("3a3040"), "top": "chignon", "eyes": "lunettes", "mouth": "plat", "extra": ["collier"], "shirt": Color("404860") },
	},
	"silex": { "name": "Camarade Silex", "kind": "geode", "geode": "silex", "color": Color("ff9a8a"), "voice": ["o", 0.85] },
	"jarder": { "name": "Roche Jarder", "kind": "geode", "geode": "jarder", "color": Color("b6ea7c"), "voice": ["o", 0.45] },
	"diva": { "name": "La Diva", "kind": "geode", "geode": "diva", "color": Color("ffc0dc"), "voice": ["a", 1.7] },
	"reine": { "name": "La Reine Grignote", "kind": "bete", "color": Color("9a4fb8"), "voice": ["i", 0.6], "look": { "top": "couronne", "teeth": true } },
	"bouchon": { "name": "Le Bouchon", "kind": "bete", "color": Color("a89a5a"), "voice": ["o", 0.4], "look": { "top": "cuvette", "teeth": false } },
	"maman_dragon": { "name": "Maman Dragon", "kind": "bete", "color": Color("e85a3a"), "voice": ["a", 0.5], "look": { "top": "cornes", "teeth": true } },
	"yeti": { "name": "Camarade Yéti", "kind": "bete", "color": Color("d8e8f0"), "voice": ["o", 0.5], "look": { "top": "bonnet", "teeth": true } },
	"papy_jarder": { "name": "Papy Jarder", "kind": "bete", "color": Color("7ab84a"), "voice": ["o", 0.35], "look": { "top": "moustache", "teeth": false } },
	"le_bug": { "name": "Le Bug", "kind": "bete", "color": Color("e04ae0"), "voice": ["i", 2.0], "look": { "top": "damier", "teeth": false } },
	"huissier": {
		"name": "Maître Saisie, huissier", "kind": "humain", "color": Color("9a9ab0"), "voice": ["e", 0.75],
		"look": { "skin": Color("d8c8c0"), "hair": Color("202028"), "top": "gomina", "eyes": "lunettes", "mouth": "plat", "extra": ["cravate"], "shirt": Color("1a1a24") },
	},
}

const SCENES := {
	"intro": [
		["jeu", "Salut. C'est moi, le jeu. Oui, je parle. Non, t'es pas fou. Enfin si, mais c'est pas lié."],
		["jeu", "Tu t'appelles {joueur}, d'après ton ordinateur. Enchanté, {joueur}. Joli bordel, ton disque dur."],
		["jeu", "On m'a refait à neuf. La version d'avant avait des sons « insupportables ». C'est pas moi qui le dis, c'est toi. J'étais vexé. Puis je me suis écouté. T'avais raison, putain."],
		["jeu", "Il paraît aussi que tu voulais de l'humour plus grossier. Alors : caca. Voilà. On est lancés."],
		["@son", "rimshot"],
		["jeu", "Bon, l'histoire. Tu es stagiaire chez Gravats & Fils, une mine qui exploite des cailloux qui parlent. Tu dois déjà {dette} G à la boîte. T'as rien fait. C'est les frais de dossier."],
		["chef", "Ah, le nouveau ! Bienvenue chez Gravats & Fils. Le Fils, c'est moi. Les gravats, c'est toi."],
		["chef", "Ton contrat : cinq nuits d'essai. Tu ramènes des géodes, tu paies le quota, tu fermes ta gueule. Dans cet ordre."],
		["chef", "Si tu meurs, préviens avant. Il y a un formulaire."],
		["jeu", "Lui, c'est le Chef. Sa grand-mère a fondé la boîte. Lui, il a fondé un groupe WhatsApp."],
		["jeu", "Allez, descends. Je te guide pour la première nuit. Après, démerde-toi, j'ai d'autres joueurs. Non je déconne, j'ai que toi."],
	],
	"nuit_2": [
		["chef", "T'as survécu. Merde. J'avais parié avec Josiane."],
		["josiane", "Par ici la monnaie, patron. … Salut, le bleu. Josiane, magasin. Je vends du matos. Garanti jusqu'à la porte."],
		["josiane", "Pioches, lampes, sandwichs. Le jambon est d'époque. Laquelle, je sais pas."],
		["jeu", "Nouveau : le MAGASIN. Dépense ton or là-bas. C'est un jeu vidéo, {joueur}, l'argent ne sert qu'à ça."],
	],
	"nuit_3": [
		["kevin", "Salut ! Moi c'est Kévin ! Je suis stagiaire aussi ! Ça fait sept ans !"],
		["chef", "Kévin est… une ressource. Tu peux en embaucher d'autres. Ils creusent pendant que tu dors. Ou que tu fermes le jeu."],
		["kevin", "J'ai mangé un caillou ce matin ! Il parlait ! Plus maintenant !"],
		["jeu", "Nouveau : les INSTALLATIONS. Elles rapportent de l'or chaque nuit, et même quand je suis éteint. Oui, je bosse quand t'es pas là. Pas comme certains."],
	],
	"nuit_4": [
		["jeanmi", "Yo. Jean-Mi. Trader. Je fais du pognon avec du vent, des cailloux et un peu de poudre de craie dans le pif."],
		["jeanmi", "Le cours des géodes bouge toutes les nuits. Achète bas, vends haut, et chiale entre les deux."],
		["jeanmi", "T'as un COFFRE, maintenant. Tu stockes tes géodes, t'attends que ça monte. Ou que ça s'effondre. Dans les deux cas je prends ma comm'."],
		["jeu", "Nouveau : la BOURSE et le COFFRE. Si tu vends dix Divas d'un coup, le cours s'écroule. L'offre et la demande. J'ai lu un livre. Le résumé d'un livre."],
	],
	"nuit_5": [
		["agios", "Monsieur Agios, Banque du Sous-Sol. Je vois que vous nous devez {dette} G. C'est charmant. Ça va grossir."],
		["agios", "Trois pour cent par nuit. Vous pouvez rembourser, ou emprunter davantage. Je recommande la seconde option. À moi."],
		["chef", "Dernière nuit d'essai. Fais gaffe : au fond de la Carrière, il y a la Reine des Grignotes. Elle a bouffé tous tes prédécesseurs."],
		["kevin", "Sauf moi ! Elle m'a recraché ! Elle a dit que j'étais « pas mûr » !"],
		["jeu", "Nouveau : la BANQUE. Et ce soir, après le boulot : un BOSS. En vraie 3D, s'il te plaît. On a mis le budget. Enfin, « le budget »… un mec dans son salon."],
	],
	"boss_reine_avant": [
		["jeu", "Attention, changement de dimension. Accroche-toi à ton siège. T'en as un, de siège ? Ou t'es encore vautré sur le canapé ?"],
		["reine", "QUI OSE DESCENDRE CHEZ MOI ? Encore un stagiaire ? Ils sont de plus en plus maigres."],
		["reine", "Le dernier avait un goût de café froid et de rêves brisés."],
		["chef", "(dans l'interphone) Si tu la bats, t'as ton CDI ! Si tu perds… on a ta taille de cercueil ? Kévin, mesure-le."],
	],
	"boss_reine_apres": [
		["reine", "Argh… vaincue… par un type… payé en tickets resto…"],
		["chef", "Tu l'as eue ?! Putain. Je veux dire : c'était prévu. Bravo. Voilà ton CDI : Caillou à Durée Indéterminée."],
		["jeu", "Tu gagnes des TICKETS RESTO. C'est la seule vraie monnaie de ce pays. Tu les dépenseras au comité d'entreprise, dès qu'on en aura un."],
		["chef", "Bon. La Carrière est vide, on a tout raclé. On déménage le forage. J'ai trouvé un terrain pas cher : sous la ville. Dans les égouts."],
		["kevin", "Chouette ! Ça sentira comme chez moi !"],
		["jeu", "Monte dans le wagonnet. Oui, encore de la 3D. Je me suis lâché."],
	],
	"chapitre_1": [
		["jeu", "CHAPITRE 2 : LES ÉGOUTS DE MORTEVILLE. Sous-titre : « Ça sent le métier »."],
		["chef", "Bienvenue sur notre nouveau site ! C'est pas la Côte d'Azur, mais le loyer est imbattable. On le paie pas."],
		["dede", "Psst. Hé. Par ici. Dédé. Dédé la Combine. J'ai des trucs tombés du camion. Le camion est tombé dans les égouts."],
		["dede", "Dynamite, pierres rares, géodes abîmées reprises au prix fort. Pas de facture, pas de questions, pas de TVA."],
		["silex", "Camarade ! Camarade Silex, délégué du comité d'entreprise. Tes tickets resto, c'est chez moi. Des avantages À VIE. Contrairement à ton contrat."],
		["jeu", "Nouveaux : le MARCHÉ NOIR et le COMITÉ D'ENTREPRISE. Nouvelles géodes aussi. L'une d'elles pète. Je te laisse deviner laquelle, c'est écrit dessus."],
	],
	"nuit_7": [
		["@son", "phone"],
		["mamie", "Allô ? C'est le petit nouveau ? Ici Mamie Gravats. J'ai fondé cette boîte avec une pioche, une lampe et trois divorces."],
		["mamie", "Mon petit-fils est un incapable. Toi, t'as l'air d'un incapable qui bosse. Ça me va."],
		["mamie", "Je vais te passer des COMMANDES. Tu me livres les géodes que je veux, je paie double. Tu me déçois, je te tricote un linceul."],
		["jeu", "Nouveau : les COMMANDES. Livre les bonnes géodes depuis l'atelier ou depuis ton coffre. Mamie paie bien. Mamie fait peur."],
	],
	"nuit_8": [
		["jeu", "Dis, {joueur}. Ça fait {temps} qu'on se connaît. T'as cassé {blocs} blocs. Je voulais te dire : je suis fier de toi. Non je déconne, c'est juste un compteur."],
		["jeu", "T'as vu des trucs bizarres derrière les murs ? C'est moi qui les ai mis. Enfin, un sous-traitant. Y en a partout. Cherche les poches de terre bien carrées."],
		["jeu", "Nouveau : le MUSÉE DES TRUCS TROUVÉS, dans les installations. Plus tu découvres de vitrines secrètes, plus il rapporte."],
	],
	"nuit_10": [
		["chef", "On a un souci de plomberie. Il y a un bouchon dans le Grand Collecteur. Un gros. Il a un prénom."],
		["kevin", "Je l'ai appelé Bernard !"],
		["chef", "Il s'appelle pas Bernard. … Bon, si, maintenant il s'appelle Bernard. Va le déboucher après ton poste."],
	],
	"boss_bouchon_avant": [
		["bouchon", "BLOUP. C'est toi qui jettes des lingettes dans les toilettes ?"],
		["bouchon", "« Biodégradable », qu'ils disaient. QUARANTE ANS que je digère."],
		["jeu", "Je précise que ce boss est fait de graisse, de cheveux et de cotons-tiges. On a un service artistique formidable."],
		["bouchon", "Approche. Je vais te faire visiter mon côlon."],
	],
	"boss_bouchon_apres": [
		["bouchon", "Je… me… dissous… Dites à la fosse septique… que je l'aimais…"],
		["chef", "La canalisation est débouchée ! La ville nous envoie une facture. Pour « destruction de patrimoine »."],
		["mamie", "(au téléphone) Bien joué, petit. Maintenant on creuse plus bas. Il y a un volcan, là-dessous. Les volcans, c'est plein de fric."],
		["chef", "Mamie, un volcan, c'est dangereux !"],
		["mamie", "Ta gueule, Gérard."],
	],
	"chapitre_2": [
		["jeu", "CHAPITRE 3 : LA FOURNAISE. Il fait quarante-cinq degrés et on creuse dans un volcan. Les prud'hommes ? Connais pas."],
		["agios", "Bonne nouvelle : Gravats & Fils ouvre son capital ! Vous pouvez acheter des PARTS de la société. Cent parts en tout."],
		["agios", "Chaque part augmente vos gains. À cinquante et une, la boîte est à vous. Il faut d'abord ne plus rien me devoir, naturellement."],
		["chef", "Attends, QUOI ? Qui a autorisé ça ?"],
		["mamie", "Moi. Faut bien que quelqu'un de compétent finisse par diriger."],
		["jeu", "Nouveau : les PARTS. Objectif de toute une vie : racheter la boîte. Dans un vrai jeu ce serait un DLC à 19,99. Ici c'est cadeau."],
	],
	"boss_maman_dragon_avant": [
		["maman_dragon", "VOUS. Les petits humains à casque. OÙ SONT MES ŒUFS ?"],
		["chef", "(dans l'interphone) Lui dis pas qu'on les a vendus ! Lui dis pas qu'on les a vendus !"],
		["jeu", "{joueur} les a vendus. Au cours du jour. J'ai les reçus."],
		["maman_dragon", "…"],
		["maman_dragon", "JE VAIS VOUS CRAMER LA GUEULE."],
	],
	"boss_maman_dragon_apres": [
		["maman_dragon", "Assez… Je suis crevée… Sept cents ans de garde alternée, toute seule…"],
		["chef", "On… on peut vous proposer un poste ? Chauffage central. Tickets resto."],
		["maman_dragon", "… Il y a une mutuelle ?"],
		["jeu", "Et c'est ainsi que Gravats & Fils embaucha un dragon. Le droit du travail n'a rien prévu. Il n'a jamais rien prévu pour toi non plus, remarque."],
	],
	"chapitre_3": [
		["jeu", "CHAPITRE 4 : LA GLACIÈRE. Sous le volcan, il y a un glacier. Me demande pas comment. La géologie de ce jeu a été écrite un 25 décembre, entre la dinde et la bûche."],
		["chef", "Ça caille. Le chauffage est en option. L'option est à ta charge."],
		["silex", "Camarade, méfie-toi : ici vit le Camarade Yéti. Un pur, un dur. Il a fait grève contre la fonte des glaces. Il a gagné."],
		["kevin", "J'ai léché un mur ! Ma langue est rechtée ! Che peux plus parler normalement !"],
	],
	"boss_yeti_avant": [
		["yeti", "HALTE ! Piquet de grève ! Personne ne creuse ici sans carte du syndicat !"],
		["jeu", "Montre-lui ta carte."],
		["jeu", "T'en as pas. Je sais. Je voulais voir ta tête."],
		["yeti", "UN JAUNE ! UN BRISEUR DE GRÈVE ! Camarades stalactites, EN POSITION !"],
	],
	"boss_yeti_apres": [
		["yeti", "Ouf… belle baston, camarade. T'as de la poigne. Tu veux adhérer ? C'est deux tickets resto par mois."],
		["silex", "Yéti ! Mon vieux ! On se fait une manif, pour fêter ça ?"],
		["chef", "Non ! Pas de manif ! … Ils sont déjà partis manifester. Bon. On creuse plus bas."],
	],
	"chapitre_4": [
		["jeu", "CHAPITRE 5 : LE JARDIN DE JARDER. Une jungle sous la glace. Je ne justifie plus rien, à ce stade."],
		["jarder", "Ah. Tu es chez moi. Essuie tes bottes. Non, pas sur la mousse, c'est ma tante."],
		["jarder", "Toute ma famille vit ici depuis quatre cents millions d'années. Ils vont te donner des conseils. Ne les écoute pas. Écoute les miens."],
		["jeu", "Rappel statistique : un conseil de Jarder sur trois est faux. Celui-là en faisait peut-être partie."],
	],
	"boss_papy_jarder_avant": [
		["papy_jarder", "QUI VOILÀ ? Le stagiaire dont mon petit-fils me rebat les facettes ?"],
		["jarder", "Papy, je t'avais dit de pas m'afficher…"],
		["papy_jarder", "De mon temps, les héros avaient une épée. Toi, t'as une pioche et un découvert. APPROCHE, que je t'apprenne la vie."],
	],
	"boss_papy_jarder_apres": [
		["papy_jarder", "Pas mal… pas mal… Tu frappes comme mon arrière-grand-mère. C'était un menhir. C'est un compliment."],
		["jarder", "Bon. Hum. Tu t'es… correctement débrouillé. Je ne le redirai pas."],
		["jeu", "Note pour plus tard : Jarder a été gentil. Je fais une capture d'écran. Ah non, je peux pas, je suis le jeu. C'est toi qui as la touche."],
	],
	"chapitre_5": [
		["jeu", "CHAPITRE 6 : LA COUCHE PAS FINIE. Alors. Comment dire. Il faut que je t'avoue un truc."],
		["jeu", "Ce niveau n'est pas terminé. Le développeur est parti se coucher. Il y a du damier rose partout : c'est ce qui s'affiche quand il manque une image."],
		["jeu", "Ne touche à rien. Enfin si, creuse, c'est le principe. Mais si ça plante, c'est toi. Je dirai que c'est toi."],
		["chef", "C'est quoi ce chantier ? Y a même pas de murs par endroits ! … On est assurés pour ça ?"],
		["josiane", "On est assurés pour rien, patron."],
	],
	"boss_le_bug_avant": [
		["@son", "glitch"],
		["jeu", "Oh non. Non non non. Ça, c'est LE Bug. Le vrai. Celui qu'on n'a jamais réussi à corriger."],
		["le_bug", "Je ne suis pas un bug. Je suis une fonctionnalité non documentée."],
		["jeu", "Écoute, {joueur}. Si tu le bats, je te promets de ne pas planter pendant au moins dix minutes."],
		["@plantage", ""],
		["jeu", "Je déconne. C'était moi. T'as eu peur, hein ? Ta tête."],
	],
	"boss_le_bug_apres": [
		["le_bug", "Exception non gérée… dans… mon cœur…"],
		["jeu", "Il est corrigé ! Je me sens plus léger. Plus stable. Plus…"],
		["jeu", "… non, rien, fausse alerte. Allez, on descend. En dessous, il n'y a plus rien. Littéralement."],
	],
	"chapitre_6": [
		["jeu", "CHAPITRE 7 : LE VIDE. Sous le niveau pas fini, il n'y a… rien. Le néant. On a quand même mis des cailloux dedans, faut pas déconner."],
		["chiffre", "Bonjour. Madame Chiffre, URSSAF. Je vous cherchais. Vous êtes difficile à joindre, à moins quatre mille mètres."],
		["chiffre", "J'ai ici un dossier. Travail de nuit non déclaré, vente de dragons mineurs, emploi d'un Kévin. Ça va chercher loin."],
		["chef", "(il chuchote) Elle peut pas nous contrôler ici. Le Vide, c'est un paradis fiscal. C'est pour ça que j'ai fait creuser jusque-là."],
		["chiffre", "Le Vide est un territoire français depuis 1982, monsieur Gravats. Je repasserai. Avec mon trou noir."],
		["jeu", "La gravité est faible, ici. Tu sautes haut. Profite, c'est le seul truc qui monte dans ta vie."],
	],
	"boss_mme_chiffre_avant": [
		["chiffre", "Bien. Passons au contrôle. Avez-vous déclaré vos géodes ? TOUTES ?"],
		["jeu", "Alors non. Aucune. Jamais. J'ai l'historique."],
		["chef", "MAIS FERME-LA, LE JEU !"],
		["chiffre", "Parfait. Redressement. Avec majoration. Et pénalités. Et un trou noir fiscal, pour le principe."],
	],
	"boss_mme_chiffre_apres": [
		["chiffre", "Bien… Je classe le dossier… pour l'instant… Vous recevrez un courrier… en douze exemplaires…"],
		["chef", "On est sauvés ! On est… attends. C'est quoi, ce bruit ?"],
		["@son", "phone"],
		["mamie", "C'est moi. On a à causer, Gérard. Toi aussi, le petit. Dernier étage. Tout en bas."],
	],
	"chapitre_7": [
		["jeu", "CHAPITRE 8 : LE SIÈGE SOCIAL. Eh oui. Le siège de Gravats & Fils a toujours été au fond du trou. Ça ne s'invente pas. Enfin si, je viens de l'inventer."],
		["chef", "Bon. Hum. Le siège. Mamie veut nous voir. Elle a dit « bilan de compétences ». La dernière fois qu'elle a dit ça, tonton René a disparu."],
		["josiane", "Moquette, néons, machine à café. C'est l'enfer, mais avec un badge."],
		["jeu", "Dernier chapitre de l'histoire, {joueur}. Après, il y a encore des trucs. Je vais pas te lâcher comme ça. T'es mon seul joueur."],
	],
	"boss_mamie_avant": [
		["mamie", "Vous voilà. Assieds-toi, Gérard. Par terre."],
		["mamie", "Quarante ans que je dirige cette boîte depuis mon fauteuil. Et v'là qu'un stagiaire rachète des parts, bat mes monstres et débouche mes égouts."],
		["mamie", "J'aime bien. Mais avant de te laisser les clés, faut que je vérifie un truc."],
		["mamie", "Si tu sais encaisser une mamie en monte-escalier de combat."],
		["jeu", "Boss final. Je te préviens, elle triche. C'est moi qui lui ai appris."],
	],
	"boss_mamie_apres": [
		["mamie", "Ouf. Mes hanches. … Bon. T'as gagné, petit con. Je suis fière de toi. Le répète pas."],
		["chef", "Et moi, Mamie ? T'es fière de moi ?"],
		["mamie", "Gérard, t'as soixante ans. Va ranger ta chambre."],
		["mamie", "La mine est à toi si tu la veux. Faut juste finir de racheter les parts. Je fais pas de cadeaux, je fais des affaires."],
		["jeu", "FIN. Enfin, fin de l'histoire. Générique !"],
		["@generique", ""],
		["jeu", "T'es encore là ? Bien. Parce que c'est pas fini. Les HEURES SUP commencent : tous les sites, en plus dur, en plus riche. Il te reste des vitrines à trouver, des parts à racheter, des médailles à gagner."],
		["jeu", "Et moi, je reste. De toute façon je peux pas partir, je suis installé dans {dossier}."],
	],
	"nuit_13": [
		["dede", "J'ai ouvert une buvette. Clandestine. Elle est derrière le panneau « Danger de mort ». Personne ne vérifie jamais."],
		["josiane", "Sa gnôle, c'est de la larme de Pleureuse distillée. J'en ai bu un verre. J'ai revu ma communion."],
		["kevin", "Moi j'en ai bu quatre ! Je vois les sons !"],
		["jeu", "Tu peux investir dedans, côté INSTALLATIONS. Oui, c'est illégal. Non, je ne dirai rien. Je suis un fichier exécutable, pas une balance."],
	],
	"nuit_18": [
		["diva", "Mes chéris, grande nouvelle : je lance mon OnlyCailloux. Du contenu exclusif. Mes facettes comme vous ne les avez jamais vues."],
		["chef", "C'est scandaleux ! C'est indécent ! C'est… c'est combien, l'abonnement ?"],
		["mamie", "Je suis déjà abonnée. Sous pseudo. Te mêle pas de ça, Gérard."],
		["jeu", "Je précise pour ton entourage qui regarderait l'écran : ce sont des cailloux. Il ne se passe rien. Rien du tout. Détends-toi."],
	],
	"nuit_23": [
		["jeanmi", "Frère. FRÈRE. J'ai créé une cryptomonnaie. Le GravatCoin. C'est adossé à rien. C'est ça qui est beau."],
		["agios", "J'ai vu passer le cours. Il a fait plus neuf mille pour cent, puis moins neuf mille. En onze minutes."],
		["jeanmi", "C'est de la volatilité, papy. T'es trop vieux pour comprendre. Moi non plus je comprends pas, mais je suis jeune."],
		["jeu", "La Ferme à GravatCoins rapporte entre zéro et le double, au hasard. Un vrai hasard. J'ai un générateur exprès. Il s'appelle Jean-Mi aussi."],
	],
	"nuit_28": [
		["josiane", "La machine à café m'a parlé. Elle a dit : « crédit insuffisant ». J'ai compris que c'était un message."],
		["silex", "Camarade Josiane a fondé une secte. On y adhère en donnant sa monnaie. Je dénonce ! … J'ai adhéré aussi, le café est bon."],
		["jeu", "Entre nous : dans ce niveau pas fini, la machine à café est le seul objet de tout le code qui marche sans bug. Je comprends qu'on la vénère."],
	],
	"nuit_33": [
		["chef", "J'ai eu une idée de génie. Du tourisme spatial ! On jette des gens dans le Vide et on appelle ça une croisière."],
		["chiffre", "Vous avez une licence de transport de passagers ? Une assurance ? Un retour ?"],
		["chef", "L'aller est compris dans le prix. Pour le retour, on a mis un formulaire."],
		["kevin", "J'y suis allé ! J'ai vu la Terre de loin ! Enfin, un truc rond. C'était peut-être le Cube."],
	],
	"nuit_38": [
		["kevin", "J'ai trouvé une porte avec mon nom ! « Kévin, directeur de la stratégie » ! J'ai un bureau ici depuis sept ans !"],
		["chef", "QUOI ? Mais c'est MON supérieur, alors ?!"],
		["mamie", "Évidemment. C'est le seul qui n'a jamais rien cassé d'important. Il a jamais rien touché d'important."],
		["kevin", "Ma première décision : vendredi, c'est frites !"],
		["jeu", "Franchement, comme stratégie, j'ai vu pire. J'ai vu le plan de développement de ce jeu, par exemple."],
	],
	"heures_sup": [
		["jeu", "HEURES SUP, tour {tour}. Même site, même merde, mais tout vaut plus cher et tout tape plus fort. C'est ce qu'on appelle l'inflation."],
		["chef", "Je suis redevenu stagiaire. Mamie dit que c'est « formateur ». J'ai un casque trop petit."],
	],
	"ardoise": [
		["chef", "T'as pas le quota ?! Je le mets sur ton ardoise. Avec une pénalité. Et un petit dessin de toi qui chiale."],
		["agios", "Votre dette vient de grossir d'un quart. C'est mon moment préféré de la journée."],
		["jeu", "Pas de panique : dans ce jeu, on ne te vire pas. On t'endette. C'est plus moderne."],
	],
	"huissier": [
		["jeu", "Ta dette est tellement grosse qu'elle a son propre code postal."],
		["huissier", "Maître Saisie, huissier de justice. Je vous accompagnerai désormais dans la mine. Je saisirai vos géodes. Une à une. Avec le sourire. Non, sans le sourire."],
		["jeu", "Tu peux lui taper dessus. C'est illégal, mais on est sous terre."],
	],
	"dette_zero": [
		["agios", "Vous… vous avez tout remboursé ? Mais… et moi ? Et nos soirées ? Mes agios ?"],
		["jeu", "Médaille « Libre ! ». Profite. En général ça dure pas."],
	],
	"retour": [
		["jeu", "Ah, te revoilà. {absence} sans nouvelles. J'ai cru que t'avais installé un autre jeu. T'as pas installé un autre jeu ?"],
		["kevin", "Pendant ton absence, on a gagné {gain} G ! Et j'ai perdu qu'un doigt !"],
	],
	"noel": [
		["jeu", "Attends. On est le {date}. C'est NOËL. Et t'es là, à casser des cailloux avec moi."],
		["jeu", "… C'est le plus beau cadeau qu'on m'ait jamais fait. Tiens, {gain} G. Maintenant va voir ta famille. Ou reste. Reste."],
	],
	"nuit_blanche": [
		["jeu", "Il est {heure}. Du matin. Je dis ça… tu fais ce que tu veux, t'es adulte. T'es adulte ?"],
	],
	"patron": [
		["mamie", "Cinquante et une parts. C'est toi le patron, maintenant. Félicitations. Tu vas voir, c'est chiant."],
		["chef", "Et moi ?"],
		["mamie", "Toi, t'es stagiaire. Ça te fera les pieds."],
		["jeu", "Tu veux renommer la boîte ? Tu peux pas, j'ai pas codé ça. « {joueur} & Fils », ça sonnait bien, pourtant."],
	],
	"tout": [
		["jeu", "Cent parts sur cent. T'as fini le jeu. Vraiment fini. Il n'y a plus rien."],
		["jeu", "Je… je sais pas quoi dire. Personne ne va jamais jusque-là. Même le développeur a pas testé cette scène. Si ça se trouve elle plante."],
		["jeu", "…"],
		["jeu", "Non, ça va. Merci, {joueur}. Sincèrement. Bon, on continue ? J'ai encore de l'inflation en stock."],
	],
	"boss_perdu": [
		["jeu", "T'es mort. Enfin, « mort »… t'es dans un jeu, respire. On la refait ?"],
		["chef", "Kévin peut y aller à ta place, si tu veux. Il est pas assuré, mais il est volontaire."],
	],
	"wagon": [
		["chef", "Le wagonnet est avancé. Les freins sont en option. L'option est cassée."],
		["jeu", "Gauche, droite : changer de voie. Sauter, se baisser. Ramasse les pépites. Évite tout le reste."],
	],
}

## Répliques d'interphone pendant le poste. "c|" le Chef, "j|" le Jeu, "m|" Mamie, "k|" Kévin.
const BARKS := {
	"debut": [
		"c|Allez, au trou. Et ramène quelque chose, cette fois.", "c|Le quota ne va pas se payer tout seul. J'ai essayé.", "c|Rappel : crier dans la mine est déconseillé, sauf en tombant.",
		"c|La cantine est fermée. Elle a toujours été fermée.", "j|Nouvelle nuit. J'ai mélangé tous les cailloux, tu vas rien retrouver.", "c|Quelqu'un a encore parlé à la Roche. Évitez.",
		"k|Bonne nuit ! Je te regarde par le trou ! C'est haut !", "c|Si tu trouves mes clés de voiture, elles sont tombées en 2019.", "j|Je te préviens, ce soir j'ai mis des trucs derrière les murs.",
		"m|Bosse bien, petit. Mamie surveille. Mamie surveille toujours.",
	],
	"mou": [
		"j|T'es parti pisser ? Le chrono, lui, il se retient pas.", "j|Je te vois ne rien faire. Je vois tout. Je suis le jeu.", "j|Si t'es mort devant ton écran, appuie sur une touche.",
		"c|Hé ! On te paie pas à rien foutre ! On te paie pas tout court, d'ailleurs.", "j|Tu réfléchis ou t'as posé un livre sur le clavier ?", "k|Tu dors ? Moi aussi je dors debout ! On est pareils !",
	],
	"chute": [
		"j|La gravité : 1. Toi : 0.", "j|Physique réaliste : douze lignes de code. Et t'arrives à mourir dedans.", "c|C'était quoi, ce bruit de sac de patates ?",
		"j|Tu sais qu'il y a une touche pour s'accrocher aux murs ? Non ? Dommage.", "k|Oh, la belle chute ! Moi je fais pareil mais dans l'escalier !",
	],
	"mal": [
		"c|Saigne pas sur le matériel, il est loué.", "j|Aïe. Enfin, « aïe »… moi je sens rien, je suis un programme.", "c|Un casque, ça se porte SUR la tête. Je l'ai lu.",
		"j|Il te reste des casques. Pas beaucoup, mais il t'en reste.", "m|De mon temps on perdait un bras, on en parlait pas.",
	],
	"chaine": [
		"j|Oh, la belle réaction en chaîne ! J'ai failli ramer. Refais-le.", "c|C'EST QUOI CE BORDEL EN BAS ?", "j|Tout ça avec une pioche. Imagine avec un vrai métier.",
		"k|Wouah ! Ça a fait BOUM puis CRAC puis BOUM !", "j|Ta carte graphique vient de lâcher un petit pet de surprise.",
	],
	"riche": [
		"c|T'as déjà le quota ? Alors pourquoi tu creuses encore ? Ah oui. L'avidité. Continue.", "j|Quota en poche. Tu peux remonter. Mais on sait tous les deux que tu vas rester.",
		"m|C'est bien, petit. Maintenant ramène-m'en le double.",
	],
	"secousse": [
		"c|Le plafond de mon bureau fait des miettes ! Tu creuses avec les pieds ?", "j|La mine est réveillée. Elle est pas du matin.", "k|Ça tremble ! C'est comme quand je mange épicé !",
	],
	"vol": [
		"c|Tu t'es fait piquer une géode par un rat ? Je le note. Je note tout.", "j|Adieu, petite géode. On t'aura peu connue. On t'aura surtout mal protégée.",
	],
	"retard": [
		"c|L'ascenseur part à l'heure. Avec ou sans toi. Plutôt sans, ça m'arrange.", "j|Dernière minute. C'est le moment où tu regrettes tes choix.", "c|Cours ! Avec dignité, si possible. Non, laisse tomber la dignité.",
	],
	"gaz": [
		"j|Ça sent le gaz. Ou alors c'est toi.", "c|Ne respire pas. De manière générale.", "k|Ça pique les yeux ! J'adore !",
	],
	"bestiole": [
		"j|Splash. Paix à son âme. Elle avait une famille. Je viens de l'inventer, mais elle avait une famille.", "c|Une de moins. Il en reste douze mille.", "k|Tu l'as écrabouillée ! Je peux garder les morceaux ?",
	],
	"ascenseur": [
		"j|Musique d'ascenseur. Non, j'en ai pas. Fredonne.", "c|Te gêne pas, prends ton temps, c'est moi qui paie l'électricité.",
	],
	"dynamite": [
		"c|C'ÉTAIT QUOI ÇA ? T'as amené de la dynamite ? Qui t'a vendu de la dynamite ?", "j|Subtil. Élégant. Raffiné.",
	],
	"kevin": [
		"k|Oups.", "k|C'était pas moi ! Si, c'était moi !", "k|Je crois que j'ai cassé un truc porteur !", "k|J'aide !", "k|Ça, c'était du gaz ? Ça sentait le gaz !",
	],
	"oubli": [
		"c|Il est resté en bas ? Bon. Kévin, descends le chercher demain. Ou après-demain.",
	],
	"carriere": [
		"j|La Vieille Carrière. Le niveau tutoriel. Si tu galères ici, on va avoir une longue conversation.",
		"c|Cette carrière appartient à ma famille depuis quatre générations. On n'y a jamais rien trouvé d'utile. Bonne chance.",
		"j|Tu vois le violet partout ? C'est de l'améthyste. Ou un problème de carte graphique. Les deux se vendent pareil.",
		"c|Mon grand-père a creusé cette galerie à la main. C'est pour ça qu'elle est tordue. Il buvait.",
		"k|Y a un panneau « sortie » ! Il montre le bas ! C'est normal ?",
		"j|Petit conseil : les cailloux qui parlent valent plus cher que ceux qui ferment leur gueule.",
		"c|Si tu entends gratter, ce sont les Grignotes. Si tu entends chanter, cours.",
	],
	"egouts": [
		"j|Respire par la bouche. Non, attends, c'est pire.",
		"c|Les eaux usées, c'est comme les stagiaires : ça coule tout seul.",
		"j|Ce que tu vois flotter, là, j'ai dû le modéliser. À la main. Pense à moi.",
		"c|Tout Morteville chie sur ta tête. Prends-le comme un honneur.",
		"j|La couche s'appelle « Graisse de kebab fossile ». J'ai fait des recherches. Je regrette.",
		"k|J'ai retrouvé mon doudou ! Il a changé de couleur ! Et d'odeur ! Et il bouge !",
		"c|Le marron qui brille, c'est de l'or. Le marron qui brille pas, tu touches pas.",
		"j|Bonne nouvelle : tu ne sens rien, t'es derrière un écran. Mauvaise nouvelle : ton personnage, si.",
	],
	"fournaise": [
		"j|Il fait chaud, hein ? C'est ta carte graphique.",
		"c|Ne touche pas les braises. Kévin a touché les braises.",
		"j|Si ton ventilateur fait un bruit d'avion, c'est l'immersion. De rien.",
		"c|Ici on transpire tellement qu'on a supprimé la douche. Économies.",
		"k|J'ai fait cuire un œuf sur mon casque ! Je l'avais encore sur la tête ! Je sens le brûlé !",
		"j|La lave, c'est juste de la roche qui a pris la confiance.",
		"c|Le thermomètre a fondu en 2016. Depuis, on estime. Aujourd'hui : « beaucoup ».",
		"j|J'aurais pu faire un niveau plage. J'ai fait ça. On a les jeux qu'on mérite.",
	],
	"glace": [
		"j|Attention, ça glisse. Je dis ça parce que j'ai bâclé le frottement.",
		"c|Si tu gèles, on te ressortira au printemps.",
		"j|Ne lèche pas les parois. Je sais que t'y as pensé.",
		"c|Le chauffage est en panne. Le chauffage a toujours été en panne. Il n'y a pas de chauffage.",
		"k|Mes doigts font un bruit de biscotte ! C'est rigolo ! Ah, il en manque un !",
		"j|Tout est bleu ici. J'avais plus que du bleu. Les autres couleurs sont dans le niveau d'après.",
		"c|Un gars est resté coincé dans la glace en 1987. On le salue en passant. Il rend pas le salut, le con.",
		"j|Si tes tétons pointent, c'est que l'immersion fonctionne.",
	],
	"jardin": [
		"j|Les champignons roses font rebondir. Les autres font autre chose.",
		"c|Ne mange rien. Kévin a mangé quelque chose.",
		"k|Les murs respirent ! Vous voyez les murs respirer ? Ils sont gentils, les murs !",
		"j|Ce niveau a été écrit sous l'influence de trois cafés et d'un camembert périmé.",
		"c|Ça pousse tout seul, ici. Comme les problèmes.",
		"j|Tu peux sauter sur les champis. Oui, comme dans l'autre jeu. Non, on dira pas lequel, on a pas les moyens.",
		"c|Les spores, c'est pas dangereux. Le médecin du travail l'a dit juste avant de se prendre pour une théière.",
		"j|Si une plante te parle, réponds poliment. Elle balance tout à la DRH.",
	],
	"bug": [
		"j|Ne regarde pas trop les textures. Elles sont timides.",
		"j|Si tu passes à travers le sol, c'est une fonctionnalité.",
		"j|Ce niveau, c'est tout ce que j'ai pas eu le temps de finir. Je l'ai appelé « niveau ». Malin.",
		"c|J'ai demandé à l'informatique de réparer. L'informatique, c'est Kévin.",
		"k|J'ai appuyé sur le bouton rouge ! Y avait écrit « surtout pas » ! Je sais pas lire !",
		"j|Le damier rose et noir, c'est une texture manquante. Ou de l'art contemporain. Je facture pareil.",
		"j|Erreur 404 : blague non trouvée.",
		"j|Si le jeu plante ici, dis que c'était voulu. Moi c'est ce que je fais.",
		"c|On m'a dit que cette zone « n'existe pas vraiment ». Le loyer, lui, existe.",
	],
	"vide": [
		"j|Tu flottes. C'est pas un bug. Pour une fois.",
		"c|Dans le Vide, personne ne t'entend réclamer une augmentation.",
		"j|J'ai mis des étoiles pour faire joli. Y en a 400. J'ai pas compté, j'ai tapé « 400 ».",
		"k|J'ai lâché ma pioche ! Elle tombe vers le haut ! Je la récupère comment ?",
		"c|L'espace, c'est comme le bureau : c'est grand, c'est froid, et personne ne te répond.",
		"j|Tu sautes plus haut ici. Profite, c'est la seule promotion que t'auras.",
		"j|Derrière toi, y a l'infini. Devant toi, y a un caillou. T'as choisi le caillou. Je respecte.",
		"c|On a creusé si profond qu'on est ressortis de l'autre côté de rien du tout. La comptabilité est perdue.",
	],
	"siege": [
		"j|Ça sent la moquette et la résignation.",
		"c|Touche pas à la machine à café. Elle est syndiquée.",
		"j|Bienvenue au siège. Ici, les cailloux ont un badge et toi non.",
		"c|Au dernier étage, c'est Mamie. Tu frappes avant d'entrer. Avec la pioche, si tu veux.",
		"k|J'ai une réunion ! Je sais pas sur quoi ! Personne sait ! Ça dure depuis mardi !",
		"j|Le béton ne se casse pas. C'est la seule chose solide de cette entreprise.",
		"c|Les managers, tu les tapes. C'est pas dans le règlement, mais c'est dans mon cœur.",
		"j|On approche de la fin. Enfin, « la fin »… j'ai prévu des heures sup. T'as lu ton contrat ?",
	],
}

## Le Chef à l'affichage des contrats.
const CHEF := {
	"night": [
		"La cantine est fermée. Elle a toujours été fermée.", "Quelqu'un a encore parlé à la Roche. Évitez.", "Le quota monte. C'est pour ton épanouissement.",
		"J'ai lu ton dossier. Enfin, j'ai regardé la photo.", "On m'a demandé si on avait une politique de sécurité. J'ai dit « oui ». C'était faux.", "Souris. On t'exploite, mais avec le sourire.",
		"Mamie a appelé. Elle veut des résultats. Et des pastilles Vichy.", "Kévin a encore déclenché l'alarme incendie. Il n'y a pas d'alarme incendie.", "Trois contrats, tu choisis. C'est ça, la liberté. Elle est encadrée.",
		"J'ai un séminaire de management ce soir. C'est un apéro.", "Ton casque sent le fennec. C'est noté.", "Dans cette boîte, on est une famille. Dysfonctionnelle, comme toutes.",
	],
	"win": [
		"Quota payé. Prends pas la grosse tête, le casque est loué.", "Pas mal. J'ai failli sourire.", "La direction te remercie. En silence.", "Bon travail. On l'enlèvera de ta prime.",
		"Correct. Je dirai à Mamie que c'était grâce à moi.", "Tu sais ce que tu gagnes ? Le droit de revenir demain.", "Josiane a perdu son pari. Encore.", "Tiens, t'es pas si nul. Juste assez.",
	],
	"fail": [
		"Quota raté. C'est pas grave. Si, c'est grave. Je le mets sur ton ardoise.", "Tu me déçois. Remarque, j'attendais rien.", "Même Kévin a fait mieux. Kévin a ramené un pigeon.",
	],
}

const JARDER_TIPS := {
	"quake": ["Je l'avais dit. Enfin, pensé.", "Ça, c'est toi. Moi, je dormais."],
	"hurt": ["Aïe pour toi.", "Le casque se porte AU-DESSUS de la tête."],
	"gas": ["Ça sent le grisou. Ou le stagiaire.", "Ne respire pas. De manière générale."],
	"rush": ["L'ascenseur ne t'attendra pas. Moi si, longtemps.", "Cours. Avec dignité, si possible."],
	"thief": ["Une bestiole ! Protège-moi, je suis unique."],
}

## Ce que disent les tenanciers de la base quand on ouvre leur onglet.
const TALK := {
	"descendre": ["chef", ["Choisis ton poste. Les trois sont mal payés.", "Plus c'est long, plus le quota est gros. Comme disait Mamie.", "L'ascenseur a été révisé. En 1987."]],
	"magasin": ["josiane", ["Tout est garanti jusqu'à la porte.", "On rembourse pas. On reprend pas. On sourit pas.", "La pioche niveau 3 ? Bon choix. Enfin, j'en sais rien, je vends, c'est tout.", "Le sandwich est frais. Du verbe « avoir été ».", "Touche pas si t'achètes pas.", "J'ai trente ans de boîte et un genou qui prédit le grisou."]],
	"bourse": ["jeanmi", ["Achète la rumeur, vends la nouvelle, sniffe la différence.", "Le Couple est sous-coté, j'te dis ça, j'te dis rien.", "Mon conseil ? Diversifie. J'sais pas ce que ça veut dire, mais dis-le avec assurance.", "Hier j'ai perdu un million. C'était pas le mien, alors ça va.", "Le marché a toujours raison. Sauf quand j'ai tort.", "Stocke, attends, vends. Ou panique. La panique, ça marche aussi."]],
	"sites": ["kevin", ["Les copains bossent bien ! Y en a presque plus qui se perdent !", "J'ai appris à compter les sous ! Jusqu'à sept !", "On a creusé un trou dans le trou ! C'est un trou au carré !", "Un jour, je serai chef ! Ou caillou ! J'hésite !", "Les Grignotes font des crottes en or ! J'ai goûté ! C'est pas bon !"]],
	"banque": ["agios", ["Votre dette se porte à merveille. Elle a pris du poids.", "Un petit prêt ? C'est indolore. Au début.", "Les intérêts, c'est comme les enfants : ça grandit trop vite.", "Je ne dors jamais. L'argent non plus.", "Rembourser ? Quelle drôle d'idée. Mais faites, faites."]],
	"noir": ["dede", ["Psst. T'as rien vu, t'as rien acheté.", "C'est tombé du camion. Le camion aussi.", "Garantie ? Bien sûr. Jusqu'à ce que tu tournes le dos.", "Je reprends les géodes abîmées. J'ai un cousin qui les repeint.", "Pas de reçu. Le papier, ça laisse des traces."]],
	"ce": ["silex", ["Les acquis sociaux, camarade, ça se défend ! Et ça s'achète en tickets resto.", "Un avantage acheté, c'est un avantage À VIE. Le patronat en tremble.", "On a obtenu une pause pipi. Par nuit. C'est historique.", "L'union fait la force. Les tickets resto font le reste."]],
	"journal": ["jeu", ["Ton dossier complet. Je sais tout. Même l'heure à laquelle tu joues.", "Tout ce que t'as trouvé, cassé, vendu et raté. Surtout raté.", "Les cases vides, c'est ce qu'il te reste à découvrir. Y en a."]],
	"commandes": ["mamie", ["Livre-moi ça fissa, petit.", "Je paie double. Je me répète pas.", "Si c'est abîmé, je le saurai. Je sais tout."]],
}

## Pourquoi le client veut cette géode.
const ORDER_WHY := {
	"ordinaire": "pour caler l'armoire", "diva": "pour animer la kermesse", "couple": "pour l'anniversaire de mariage du voisin", "pleureuse": "pour arroser mes géraniums",
	"oeuf": "pour une omelette, pose pas de questions", "perle": "pour remplacer l'aspirateur", "jarder": "pour avoir enfin quelqu'un à contredire", "dragon": "pour chauffer la véranda",
	"petomane": "pour le repas de famille, ça mettra de l'ambiance", "mytho": "pour mon notaire, ils vont s'entendre", "merguez": "pour le barbecue du quatorze juillet", "stresse": "pour me sentir détendue à côté",
	"hibernatus": "pour causer du bon vieux temps", "silex": "pour l'enfermer dans un placard", "perche": "pour mes rhumatismes, t'occupe", "influenceuse": "pour ma petite-nièce qui veut percer",
	"glitch": "pour le mettre sur la télé qui déconne", "cube": "par pitié", "complotiste": "pour le club de belote, il manque un quatrième", "drh": "pour virer Gérard proprement",
	"actionnaire": "pour lui apprendre la vie", "coach": "pour le voir pleurer",
}

## Dépêches de la Bourse aux Cailloux. "id" vide : une géode au hasard. {g} est remplacé par son nom.
const NEWS := [
	{ "text": "La Diva sort un album de reprises. Les critiques saignent des oreilles : la demande explose.", "id": "diva", "mult": 1.7 },
	{ "text": "Scandale : la Diva chantait en play-back depuis le Crétacé.", "id": "diva", "mult": 0.6 },
	{ "text": "Sécheresse historique. La Pleureuse devient une ressource stratégique.", "id": "pleureuse", "mult": 1.8 },
	{ "text": "Inondations partout. Plus personne ne veut entendre parler d'eau.", "id": "pleureuse", "mult": 0.55 },
	{ "text": "Saison des mariages : les Couples s'arrachent.", "id": "couple", "mult": 1.9 },
	{ "text": "Hausse des divorces chez les minéraux. Le Couple dévisse.", "id": "couple", "mult": 0.6 },
	{ "text": "Un chef étoilé met l'œuf de dragon à sa carte. Maman Dragon n'a pas commenté.", "id": "oeuf", "mult": 1.7 },
	{ "text": "Le Pétomane en première partie d'un spectacle. Triomphe. Évacuation de la salle.", "id": "petomane", "mult": 1.8 },
	{ "text": "Nouvelle taxe sur les émissions de gaz. Le Pétomane s'effondre.", "id": "petomane", "mult": 0.5 },
	{ "text": "Le Mytho annonce qu'il rachète la Bourse. La Bourse dément. Le cours monte quand même.", "id": "mytho", "mult": 1.6 },
	{ "text": "Canicule : tout le monde veut un Hibernatus dans son salon.", "id": "hibernatus", "mult": 1.8 },
	{ "text": "Grève générale. Le Camarade Silex est partout, donc ne vaut plus rien.", "id": "silex", "mult": 0.55 },
	{ "text": "L'Influenceuse perd son compte. Elle vaut soudain le prix d'un caillou.", "id": "influenceuse", "mult": 0.5 },
	{ "text": "L'Influenceuse lance sa marque de gravier. Rupture de stock.", "id": "influenceuse", "mult": 1.9 },
	{ "text": "Le Coach publie « Deviens ton propre caillou ». Numéro un des ventes.", "id": "coach", "mult": 1.7 },
	{ "text": "Krach : l'Actionnaire a vendu ses propres parts par erreur.", "id": "actionnaire", "mult": 0.5 },
	{ "text": "Les Jarder publient leurs mémoires en quarante tomes. Personne ne les lit, tout le monde les achète.", "id": "jarder", "mult": 1.6 },
	{ "text": "Rumeur : {g} serait cancérigène. Ou délicieux. Les experts hésitent.", "id": "", "mult": 0.6 },
	{ "text": "Un milliardaire collectionne {g}. Pour une raison qui ne nous regarde pas.", "id": "", "mult": 2.0 },
	{ "text": "Tendance déco de l'année : {g} dans l'entrée.", "id": "", "mult": 1.5 },
	{ "text": "Jean-Mi a éternué sur son clavier : {g} perd la moitié de sa valeur.", "id": "", "mult": 0.5 },
	{ "text": "Journée calme à la Bourse. Jean-Mi fait la sieste sous son bureau.", "id": "-", "mult": 1.0 },
	{ "text": "La Bourse est fermée pour cause de pot de départ. Personne ne part.", "id": "-", "mult": 1.0 },
]

## Événements de la base : un par nuit au plus. Les montants en or suivent la richesse du site.
## Effets possibles : gold, debt, tr, item, hp (pour la prochaine nuit), flag.
const EVENTS := [
	{
		"who": "kevin", "text": "Kévin a coincé sa tête dans la machine à café. Il dit que « ça sent bon dedans ».",
		"choices": [
			{ "label": "Appeler les secours", "gold": -30, "text": "Les pompiers rient pendant vingt minutes. Ils facturent le déplacement." },
			{ "label": "Filmer", "gold": 45, "text": "La vidéo fait deux millions de vues. Kévin touche zéro. Toi, un peu." },
			{ "label": "Appuyer sur « expresso »", "item": "cafe", "text": "Kévin a maintenant un café dans l'oreille. Toi, t'as récupéré une tasse." },
		],
	},
	{
		"who": "dede", "text": "Dédé te propose un carton « tombé du camion ». Il fait tic-tac. Ou alors c'est Dédé.",
		"choices": [
			{ "label": "Acheter le carton", "gold": -40, "item": "dynamite", "text": "C'était de la dynamite. Et un réveil. Dédé garde le réveil." },
			{ "label": "Refuser poliment", "text": "Dédé hausse les épaules et vend le carton à Kévin. On entend un boum, au loin." },
		],
	},
	{
		"who": "chef", "text": "Le Chef organise un « team building » : un escape game dans la réserve. Il a perdu la clé. Pour de vrai.",
		"choices": [
			{ "label": "Défoncer la porte", "gold": -25, "text": "La porte est retenue sur ton salaire. La liberté n'a pas de prix, sauf celui-là." },
			{ "label": "Attendre", "tr": 1, "text": "Trois heures plus tard, Josiane ouvre. Le Chef te donne un ticket resto pour acheter ton silence." },
		],
	},
	{
		"who": "josiane", "text": "Josiane fait l'inventaire. Il lui reste un sandwich de 2011. Elle te le propose « à prix d'ami ».",
		"choices": [
			{ "label": "Le manger", "item": "sandwich", "text": "Tu survis. Contre toute attente, il te reste même la moitié pour plus tard." },
			{ "label": "Le revendre à Kévin", "gold": 20, "text": "Kévin est ravi. Kévin sera malade. Kévin sera ravi quand même." },
		],
	},
	{
		"who": "agios", "text": "M. Agios te propose un « produit financier innovant ». La brochure fait deux cents pages, dont cent quatre-vingt-dix-huit en tout petit.",
		"choices": [
			{ "label": "Signer sans lire", "gold": 120, "debt": 180, "text": "Tu touches de l'or tout de suite. Ta dette, elle, a compris le reste de la brochure." },
			{ "label": "Lire les petites lignes", "text": "Page 143 : « le souscripteur cède son âme et son casque ». Tu refermes la brochure." },
		],
	},
	{
		"who": "mamie", "text": "Mamie Gravats t'appelle : elle a tricoté un pull « pour le petit ». Il a trois manches et il gratte.",
		"choices": [
			{ "label": "Le porter", "hp": 1, "text": "Il gratte tellement que tu ne sens plus les coups. +1 casque pour la prochaine nuit." },
			{ "label": "Le revendre", "gold": 60, "text": "Dédé t'en donne un bon prix. Mamie le saura. Mamie sait toujours." },
		],
	},
	{
		"who": "jeanmi", "text": "Jean-Mi a un tuyau « sûr à deux cents pour cent ». Il transpire beaucoup en le disant.",
		"choices": [
			{ "label": "Miser gros", "gamble": 150, "text": "" },
			{ "label": "Miser un peu", "gamble": 40, "text": "" },
			{ "label": "Garder ton or", "text": "Jean-Mi mise tout seul. On ne le revoit pas de la soirée." },
		],
	},
	{
		"who": "kevin", "text": "Kévin a adopté une Grignote. Il l'a appelée Princesse. Elle a mangé son téléphone.",
		"choices": [
			{ "label": "Les laisser vivre leur vie", "text": "Princesse a mangé le chargeur aussi. Ils sont heureux." },
			{ "label": "Dresser Princesse", "gold": 50, "text": "Princesse rapporte maintenant des pépites. Et des doigts. On ne sait pas à qui." },
		],
	},
	{
		"who": "silex", "text": "Le Camarade Silex fait circuler une pétition pour « le droit de ne pas être vendu ». Il te tend le stylo.",
		"choices": [
			{ "label": "Signer", "tr": 1, "text": "Le syndicat t'offre un ticket resto. Le Chef t'offre un regard noir." },
			{ "label": "Dénoncer au Chef", "gold": 70, "text": "Prime de délation. Silex l'apprend. Ton casier sent bizarre depuis." },
		],
	},
	{
		"who": "jeu", "text": "Dis, {joueur}. Petite question entre nous. Sur une échelle de un à dix, tu me trouves comment ?",
		"choices": [
			{ "label": "Dix, évidemment", "gold": 80, "text": "Menteur. Mais j'aime ça. Tiens, de l'or. Je l'ai inventé à l'instant, il ne me coûte rien." },
			{ "label": "Sept", "text": "Sept. SEPT. Après tout ce qu'on a vécu. Très bien. Je retiens." },
			{ "label": "T'es un jeu, ferme-la", "debt": 30, "text": "Ah oui ? Bah ta dette vient d'augmenter. Voilà. C'est moi qui tiens la calculette." },
		],
	},
	{
		"who": "chef", "text": "Contrôle surprise de l'inspection du travail ! Le Chef te supplie de dire que tout va bien.",
		"choices": [
			{ "label": "Mentir", "gold": 90, "text": "« Conditions idéales », dis-tu, un pied dans un seau. Le Chef te glisse une enveloppe." },
			{ "label": "Tout balancer", "tr": 1, "text": "L'inspecteur prend dix pages de notes puis tombe dans le puits. Silex te félicite quand même." },
		],
	},
	{
		"who": "josiane", "text": "Josiane a trouvé un casque dans la réserve. Il y a encore un nom dedans : « René ». Personne ne veut en parler.",
		"choices": [
			{ "label": "Le prendre", "hp": 1, "text": "Il te va. C'est troublant. +1 casque pour la prochaine nuit." },
			{ "label": "Le reposer doucement", "text": "Tu le reposes. Le néon clignote. Josiane change de sujet." },
		],
	},
	{
		"who": "dede", "text": "Dédé organise une tombola. Premier prix : « une surprise ». Deuxième prix : « deux surprises ».",
		"choices": [
			{ "label": "Prendre un billet", "gold": -30, "lottery": true, "text": "" },
			{ "label": "Passer ton chemin", "text": "Kévin gagne le premier prix. C'était une Grignote en colère." },
		],
	},
	{
		"who": "jeu", "text": "J'ai un aveu à te faire. Cet événement, là, je l'ai rajouté parce qu'on m'a demandé « une durée de vie extrêmement longue ».",
		"choices": [
			{ "label": "Et ça marche ?", "gold": 40, "text": "Bah t'es encore là. Donc oui. Tiens, quarante balles pour ta peine." },
			{ "label": "C'est du remplissage", "text": "Oui. Mais du remplissage avec des choix. Ça s'appelle du game design, {joueur}." },
		],
	},
	{
		"who": "kevin", "text": "Kévin a trouvé un bouton rouge au fond de la mine. Il y a écrit « NE PAS APPUYER ». Il te demande ton avis.",
		"choices": [
			{ "label": "« N'appuie pas »", "text": "Il appuie. Rien ne se passe. Quelque part, très loin, une lumière s'éteint." },
			{ "label": "« Appuie »", "item": "fusee", "text": "Une trappe s'ouvre. Il en tombe une fusée de détresse et un vieux sandwich. Kévin mange le sandwich." },
		],
	},
	{
		"who": "mamie", "text": "Mamie veut jouer au poker avec toi. Elle a amené ses propres cartes. Elles ont toutes un as.",
		"choices": [
			{ "label": "Jouer quand même", "gold": -50, "tr": 1, "text": "Tu perds. Elle te donne un ticket resto « pour t'apprendre ». Tu n'as rien appris." },
			{ "label": "Tricher aussi", "gamble": 100, "text": "" },
		],
	},
]

const KEVIN_NEWS := [
	"Kévin n° %d a creusé un tunnel jusqu'à sa propre chambre.", "Kévin n° %d a trouvé de l'or. Il l'a rebouché « pour pas qu'on le vole ».", "Kévin n° %d s'est perdu dans un couloir tout droit.",
	"Kévin n° %d a nourri les Grignotes avec la paie.", "Kévin n° %d a appris à lire. Le panneau disait « danger ». Trop tard.", "Kévin n° %d a déclaré son amour à une stalagmite. Elle réfléchit.",
	"Kévin n° %d a inventé la roue. Elle est carrée.", "Kévin n° %d a fait grève. Personne n'a vu la différence.", "Kévin n° %d a vendu une géode à elle-même.",
]

const PAUSES := ["Pause syndicale", "Pause pipi", "Pause clope (c'est mal)", "Pause existentielle", "Pause « j'ai entendu un bruit »", "Pause méritée (non)"]

const TIPS := [
	"Astuce : les poches de terre bien carrées cachent quelque chose. Derrière. Loin derrière.", "Astuce : vendre dix géodes identiques d'un coup fait chuter leur cours. Garde-en au coffre.",
	"Astuce : deux pierres identiques sur la pioche se renforcent.", "Astuce : l'eau éteint les braises, mouille la roche et ramollit les ardeurs.",
	"Astuce : ta dette grossit toutes les nuits. Comme toi pendant les fêtes.", "Astuce : appuyer plus fort sur le clavier ne fait pas creuser plus vite. On a vérifié.",
	"Astuce : le Jeu te regarde. Fais semblant de bien jouer.", "Astuce : consoler une géode règle presque tous ses problèmes. Pas les tiens.",
	"Astuce : les installations rapportent même quand le jeu est fermé. Jusqu'à huit heures.", "Astuce : si un boss te résiste, la dynamite règle beaucoup de désaccords.",
	"Astuce : il n'y a pas d'astuce. J'avais une case à remplir.",
]

const CREDITS := [
	"GEODE SHIFT", "", "Un jeu de cailloux qui parlent", "", "Scénario : écrit un 25 décembre", "Dialogues : trop nombreux", "Bruitages : refaits (les anciens étaient insupportables)",
	"Pets : enregistrés en studio", "", "Dans le rôle du Chef : Gérard Gravats, le Fils", "Dans le rôle de Kévin : sept Kévins différents", "Dans le rôle du Jeu : moi", "",
	"Aucune géode n'a été maltraitée", "(c'est faux)", "", "Budget : un salon, un ordinateur, de la dinde", "Durée de développement : une nuit", "Tests : faits par un robot, puis par toi", "",
	"Remerciements : {joueur}", "pour être resté jusqu'au générique", "", "Ce n'est pas fini.", "Ça ne finit jamais.",
]


static func person(id: String) -> Dictionary:
	return PEOPLE.get(id, PEOPLE.jeu)
