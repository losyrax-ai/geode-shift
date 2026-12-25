# Geode Shift, prototype

Une carrière de mineur endetté chez Gravats & Fils. À jouer seul.

Chaque nuit : choisis un contrat à la base, descends, ramène des géodes qui parlent, remonte avant la fin du chrono, ouvre-les à l'atelier, paie le quota. Toutes les cinq nuits, un boss en 3D garde le site suivant, puis un wagonnet t'y emmène. Huit sites, puis des heures supplémentaires sans fin.

On ne perd jamais la partie : un quota raté part sur l'ardoise, avec intérêts.

## Lancer

Double-clique sur `Jouer.bat` dans le dossier au-dessus, ou ouvre ce dossier dans Godot 4.8 et appuie sur F5.

## Touches (clavier AZERTY)

| Action | Clavier et souris | Manette |
| --- | --- | --- |
| Bouger, grimper, piloter l'ascenseur | ZQSD ou flèches | Stick gauche ou croix |
| Viser et creuser | Souris, clic gauche ou Ctrl | Stick droit, gâchette droite ou X |
| Sauter | Espace | A |
| Prendre, poser une géode | E | B |
| Consoler une géode | F | Y |
| Siffler l'ascenseur | R | LB |
| Dynamite, sandwich, café, fusée | 1, 2, 3, 4 | RB, Select, clic stick gauche, clic stick droit |
| Pause | Échap | Start |

Contre un boss : bouger, viser, frapper avec les mêmes touches, et Espace pour la roulade. Dans le wagonnet : gauche et droite pour changer de voie, Espace pour sauter, bas pour se baisser.

## Ce qu'il y a dans le jeu

- **8 sites** aux règles différentes (carrière, égouts, fournaise, glacier, jardin, zone buggée, vide, siège), 22 géodes à caractère, 24 pierres à sertir sur la pioche.
- **8 boss** en arène 3D et **8 trajets en wagonnet** en vue 3D.
- **Une base** qui s'ouvre peu à peu : magasin, Bourse et coffre, installations qui rapportent une rente, banque, commandes de Mamie, marché noir, comité d'entreprise, 100 parts de la boîte à racheter.
- **Une histoire** en 48 scènes, des événements à choix entre deux nuits, 35 médailles.
- **28 décors cachés** derrière les parois des salles secrètes.
- Le jeu lit le nom de la session Windows, l'heure et la date de l'ordinateur pour ses blagues. Rien ne sort de la machine.

## Où se trouve quoi

- `data.gd` : contenu et réglages de la mine (sites, géodes, pierres, objets, prix, quotas, médailles).
- `story.gd` : tous les textes de l'histoire (personnages, scènes, interphone, événements, dépêches de la Bourse).
- `career.gd` : la carrière et toute l'économie, sans image. C'est aussi ce qui est sauvegardé.
- `main.gd` : enchaînement des écrans, sauvegarde, gags d'horloge.
- `hub.gd` : la base. `scene_player.gd` : les scènes d'histoire. `workshop.gd`, `crack_game.gd` : l'atelier et les jeux d'ouverture.
- `shift.gd` : déroulement d'une nuit. `mine_model.gd`, `pick.gd` : règles de la mine et de la pioche, sans image. `geode.gd`, `critter.gd`, `miner.gd` : les personnages. `hud.gd` : l'affichage en jeu.
- `boss.gd`, `boss_defs.gd` : les combats. `wagon.gd` : le wagonnet. `vitrine.gd` : les décors cachés.
- `sfx.gd` : sons et musique par couches. `outils/make_audio.mjs` fabrique tous les sons (`node outils/make_audio.mjs audio`), `outils/analyse_audio.mjs` les mesure.

Toutes les règles tournent dans des fonctions `tick(dt, commandes)` sans image : c'est ce qui permet aux robots de jouer.

## Vérifier après une modification

```
sh tests/tout.sh chemin/vers/Godot_console.exe dossier_de_sortie
```

Ce script lance en parallèle : la compilation de tous les scripts, les règles et l'économie (`test_logic.gd`), le parcours complet d'un joueur du titre au deuxième site (`test_flow.gd`), les boss, le wagonnet, les décors cachés, et huit carrières jouées par un robot. Compter une minute.

À la main :

- `tests/bot.gd -- graine nuits niveau [chapitre]` : un robot joue une carrière et écrit une ligne par nuit (niveau 0 débutant, 1 correct, 2 bon).
- `tests/shots.gd -- dossier scène [chapitre] [nuit]` : captures d'écran (`menus`, `base`, `atelier`, `histoire`, `site`, `salle`, `boss`, `wagon`), dans une vraie fenêtre.
- `tests/perf.gd -- chapitre fichier.wav` : fluidité et enregistrement du son, dans une vraie fenêtre.

## Fabriquer l'exécutable Windows

```
Godot_console.exe --headless --path prototype --export-pack Windows chemin/complet/jeu.pck
node prototype/outils/faire_exe.mjs Godot.exe jeu.pck "Geode Shift Prototype.exe"
```
