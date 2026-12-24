extends SceneTree
## Vérifie que chaque script se compile.

func _init() -> void:
	var bad := 0
	for file in ["data", "mine_model", "pick", "sfx", "shapes", "mine_view", "miner", "geode", "grignote", "fx", "ui", "hud", "shift", "crack_game", "workshop", "save_store", "main"]:
		var script: GDScript = load("res://%s.gd" % file)
		if script == null or not script.can_instantiate():
			bad += 1
			printerr("ÉCHEC de compilation : ", file)
	print("scripts en erreur : ", bad)
	quit(bad)
