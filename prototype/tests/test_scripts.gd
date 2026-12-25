extends SceneTree
## Vérifie que chaque script du jeu et des tests se compile.
## godot --headless --path prototype -s tests/test_scripts.gd

func _init() -> void:
	var bad := 0
	var count := 0
	for folder: String in ["res://", "res://tests/"]:
		for file: String in DirAccess.get_files_at(folder):
			if not file.ends_with(".gd"):
				continue
			count += 1
			var script: GDScript = load(folder + file)
			if script == null or not script.can_instantiate():
				bad += 1
				printerr("ÉCHEC de compilation : ", folder + file)
	for file: String in DirAccess.get_files_at("res://shaders/"):
		if file.ends_with(".gdshader") and load("res://shaders/" + file) == null:
			bad += 1
			printerr("ÉCHEC de chargement : ", file)
	print("scripts vérifiés : %d, scripts en erreur : %d" % [count, bad])
	quit(bad)
