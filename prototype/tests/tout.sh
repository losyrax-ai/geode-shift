#!/bin/sh
# Lance toutes les vérifications en parallèle. Usage : sh tests/tout.sh chemin/vers/godot dossier_de_sortie
# Robots joueurs : « graine nuits niveau [chapitre de départ] ».
G="$1"; O="$2"; mkdir -p "$O"
run() { n="$1"; shift; timeout 900 "$G" --headless --path . "$@" > "$O/$n.txt" 2>&1; }
run scripts -s tests/test_scripts.gd &
run regles -s tests/test_logic.gd &
run parcours --fixed-fps 60 -s tests/test_flow.gd &
run boss -s tests/test_boss.gd &
run wagonnet -s tests/test_wagon.gd &
run vitrines -s tests/test_vitrines.gd &
for a in "11 6 0" "12 6 0" "21 12 1" "22 12 1" "31 12 2" "44 3 1 4" "46 3 1 6" "49 3 2 9"; do run "bot_$(echo $a | tr ' ' _)" -s tests/bot.gd -- $a & done
wait
grep -hE 'scripts en erreur|vérifications|^ÉCHEC|RATÉ' "$O/scripts.txt" "$O/regles.txt" "$O/parcours.txt" "$O/boss.txt" "$O/wagonnet.txt" "$O/vitrines.txt"
grep -hE -A2 'SCRIPT ERROR|^ERROR|SANS FIN' "$O"/*.txt | sort | uniq -c | sort -rn | head -12
grep -hE '^graine [0-9]+ (BOSS|FIN)' "$O"/bot_*.txt | cut -c1-170
