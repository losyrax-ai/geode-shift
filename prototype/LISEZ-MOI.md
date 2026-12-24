# Geode Shift, prototype

Une semaine de cinq nuits dans une mine. À jouer seul pour l'instant.

## Lancer

Double-clique sur `Jouer.bat` dans le dossier au-dessus, ou ouvre ce dossier dans Godot 4.8 et appuie sur F5.

## Touches (clavier AZERTY)

| Action | Clavier et souris | Manette |
| --- | --- | --- |
| Bouger, grimper, piloter l'ascenseur | ZQSD ou flèches | Stick gauche |
| Viser et creuser | Souris, clic gauche | Stick droit, gâchette droite ou X |
| Sauter | Espace | A |
| Prendre, poser une géode | E | B |
| Consoler une géode | F | Y |
| Siffler l'ascenseur | R | LB |
| Pause | Échap | Start |

## Où se trouve quoi

- `data.gd` : tout le contenu et tous les réglages (géodes, répliques, prix, quotas, pierres).
- `mine_model.gd`, `pick.gd` : règles de la mine et de la pioche, sans image.
- `shift.gd` : déroulement d'une nuit. `geode.gd`, `grignote.gd`, `miner.gd` : les personnages.
- `workshop.gd`, `crack_game.gd` : l'atelier et les jeux d'ouverture.
- `main.gd` : enchaînement des écrans et sauvegarde.
- `outils/make_audio.mjs` : fabrique tous les sons (`node make_audio.mjs ../audio`).

## Vérifier après une modification

```
sh tests/tout.sh chemin/vers/Godot_console.exe dossier_de_sortie
```

Ce script teste les règles, le parcours complet du joueur, et fait jouer sept semaines à un robot.

## Fabriquer l'exécutable Windows

```
Godot_console.exe --headless --path prototype --export-pack Windows chemin/complet/jeu.pck
node prototype/outils/faire_exe.mjs Godot.exe jeu.pck "Geode Shift Prototype.exe"
```
