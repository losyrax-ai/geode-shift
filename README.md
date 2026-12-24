# Geode Shift

Prototype d'un jeu de mine en 3D vue en coupe, fait avec Godot 4.8. Tu tiens cinq nuits chez Gravats & Fils : descends, ramène des géodes qui parlent, remonte avant la fin du chrono, puis ouvre-les à l'atelier pour en sertir les pierres sur ta pioche.

Le concept de départ vient d'un jeu du même nom fait par un ami.

## Jouer

Sous Windows, sans rien installer : télécharge l'exécutable dans les [Releases](../../releases).

Depuis le code :

1. Installe [Godot 4.8](https://godotengine.org/download).
2. Dans Godot, importe `prototype/project.godot`, puis appuie sur F5.

Sous Windows, `Jouer.bat` lance directement le jeu si Godot est dans `Téléchargements\Godot_v4.8-stable_win64.exe\`.

Les touches, l'organisation du code et les tests sont décrits dans [prototype/LISEZ-MOI.md](prototype/LISEZ-MOI.md).

## État

Jouable en solo. L'équilibrage n'a été mesuré qu'avec un robot testeur, et les sons sont synthétisés par `prototype/outils/make_audio.mjs`.
