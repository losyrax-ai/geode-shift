#!/bin/sh
# Lance les vérifications en parallèle. Usage : sh tests/tout.sh chemin/vers/godot dossier_de_sortie
G="$1"; O="$2"; mkdir -p "$O"
run() { n="$1"; shift; timeout 90 "$G" --headless --path . "$@" > "$O/$n.txt" 2>&1; }
run scripts -s tests/test_scripts.gd &
run regles -s tests/test_logic.gd &
run parcours --fixed-fps 60 -s tests/test_flow.gd &
for a in "11 5 0" "12 5 0" "21 5 1" "22 5 1" "23 5 1" "31 5 2" "32 5 2"; do run "bot_$(echo $a | tr ' ' _)" -s tests/bot.gd -- $a & done
wait
grep -hE 'scripts en erreur|vérifications|^ÉCHEC' "$O/scripts.txt" "$O/regles.txt" "$O/parcours.txt"
grep -hE -A2 'SCRIPT ERROR|^ERROR|SANS FIN' "$O"/*.txt | sort | uniq -c | sort -rn | head -12
grep -hE '^graine' "$O"/bot_*.txt
