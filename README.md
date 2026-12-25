# Geode Shift

Prototype d'un jeu de mine en 3D vue en coupe, fait avec Godot 4.8. Tu fais carrière, endetté, chez Gravats & Fils : chaque nuit tu descends, tu ramènes des géodes qui parlent, tu remontes avant la fin du chrono, puis tu les ouvres à l'atelier pour payer ton quota et sertir leurs pierres sur ta pioche.

Huit sites, un boss en arène 3D au bout de chacun, un trajet en wagonnet entre deux, une base avec sa Bourse, sa banque et son marché noir, et une histoire qui ne respecte ni le joueur ni le quatrième mur. On ne perd jamais : on s'endette.

Le concept de départ vient d'un jeu du même nom fait par un ami.

## Jouer

Sous Windows, sans rien installer : télécharge l'exécutable dans les [Releases](../../releases).

Depuis le code :

1. Installe [Godot 4.8](https://godotengine.org/download).
2. Dans Godot, importe `prototype/project.godot`, puis appuie sur F5.

Sous Windows, `Jouer.bat` lance directement le jeu si Godot est dans `Téléchargements\Godot_v4.8-stable_win64.exe\`.

Les touches, l'organisation du code et les tests sont décrits dans [prototype/LISEZ-MOI.md](prototype/LISEZ-MOI.md).

## État

Jouable en solo. L'équilibrage n'a été mesuré qu'avec des robots testeurs, et les sons comme la musique sont synthétisés par `prototype/outils/make_audio.mjs`.
