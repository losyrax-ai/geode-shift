extends SceneTree
## Construit chaque vitrine sans image et vérifie qu'elle respecte son contrat.
## Usage : godot --headless --path . -s tests/test_vitrines.gd

const Vitrine = preload("res://vitrine.gd")
const BIOMES := ["carriere", "egouts", "fournaise", "glace", "jardin", "bug", "vide", "siege"]
const SOUNDS := ["laugh", "prout", "burp", "snore", "honk", "rimshot", "crickets", "blabla", "squeak", "munch", "glitch", "applause", "boo", "slide_down", "ding", "phone", "stamp", "paper", "error"]
const EXPECTED := {
	"carriere": ["salle_pause", "dino_poker", "kevin_fossile"], "egouts": ["metro", "trone", "crocodile"],
	"fournaise": ["sauna", "barbecue", "enfer_admin"], "glace": ["mammouth", "pingouins", "pere_noel"],
	"jardin": ["rave", "nains", "famille_jarder"], "bug": ["bureau_dev", "tpose", "cube"],
	"vide": ["vache", "chaussettes", "urssaf"], "siege": ["reunion", "autel_cafe", "stock_kevin"],
	"partout": ["oeil", "joueur", "ikea", "double"],
}

var checks := 0
var fails := 0


## Faux haut-parleur : il note ce qu'on lui demande de jouer.
class Ears extends Node:
	var heard: Array[String] = []

	func play(id: String, _level: float = 1.0, _pitch: float = 1.0, _spread: float = 0.06, _gap: float = 0.035) -> void:
		heard.append(id)


func _init() -> void:
	_go.call_deferred()


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("ÉCHEC : ", what)


func _go() -> void:
	for biome: String in EXPECTED:
		for id: String in EXPECTED[biome]:
			check(Vitrine.LIST.has(id), "%s manque dans LIST" % id)
			check(Vitrine.LIST.get(id, { }).get("biome", "") == biome, "%s n'est pas rangée dans %s" % [id, biome])
	check(Vitrine.LIST.size() == 28, "LIST contient %d vitrines au lieu de 28" % Vitrine.LIST.size())
	for biome: String in BIOMES:
		var ids: Array[String] = Vitrine.ids_for(biome)
		check(ids.size() >= 3, "ids_for(%s) ne renvoie que %d identifiants" % [biome, ids.size()])
		check(ids.slice(0, 3) == EXPECTED[biome], "ids_for(%s) ne commence pas par les vitrines du biome" % biome)
		check(ids.slice(3) == EXPECTED.partout, "ids_for(%s) ne finit pas par les vitrines de partout" % biome)
		for id in ids:
			check(Vitrine.LIST.has(id), "ids_for(%s) renvoie l'inconnue %s" % [biome, id])
	check(Vitrine.ids_for("partout") == EXPECTED.partout, "ids_for(partout) se répète")
	var ears := Ears.new()
	root.add_child(ears)
	var busiest := 0
	for id: String in Vitrine.LIST:
		var info: Dictionary = Vitrine.LIST[id]
		for field: String in ["name", "biome", "quip", "caption"]:
			check(str(info.get(field, "")).strip_edges() != "", "%s : champ « %s » vide" % [id, field])
		var scene: Node3D = Vitrine.new()
		check(scene.has_method("_v_" + id), "%s : pas de constructeur" % id)
		scene.sfx = ears
		scene.setup(id) # avant d'entrer dans l'arbre : c'est le cas le plus sévère
		scene.position = Vector3(31, -40, -0.62)
		root.add_child(scene)
		check(scene.id == id, "%s : setup a construit « %s »" % [id, scene.id])
		busiest = maxi(busiest, _measure(scene, id, "au repos"))
		for frame in range(20):
			scene._process(1.0 / 60.0)
		ears.heard.clear()
		scene.look_at_point = Vector3(40, -38, 0.7)
		scene.wake()
		scene.wake()
		check(scene.awake, "%s : wake() ne réveille rien" % id)
		check(ears.heard.size() <= 1, "%s : wake() joue %d sons" % [id, ears.heard.size()])
		for sound in ears.heard:
			check(sound in SOUNDS, "%s : son inconnu « %s »" % [id, sound])
		for frame in range(200): # un peu plus de trois secondes après la découverte
			scene._process(1.0 / 60.0)
			if frame % 40 == 39:
				_measure(scene, id, "à l'image %d" % (frame + 1))
		for step in range(80): # puis vingt secondes à grands pas, pour les boucles lentes
			scene._process(0.25)
			if step % 8 == 7:
				_measure(scene, id, "après %d s" % (4 + (step + 1) / 4))
		root.remove_child(scene)
		scene.free()
	print("vitrine la plus chargée : %d maillages" % busiest)
	print("%s : %d vérifications, %d échec(s)" % ["RÉUSSI" if fails == 0 else "ÉCHEC", checks, fails])
	quit(mini(fails, 1))


func _measure(scene: Node3D, id: String, when: String) -> int:
	var meshes := scene.find_children("*", "MeshInstance3D", true, false)
	check(meshes.size() < 80, "%s %s : %d maillages" % [id, when, meshes.size()])
	check(meshes.size() >= 3, "%s %s : seulement %d maillages, la scène est vide" % [id, when, meshes.size()])
	var inward := scene.global_transform.affine_inverse()
	for node: MeshInstance3D in meshes:
		check(node.mesh != null and node.mesh.get_surface_count() > 0, "%s %s : maillage vide (%s)" % [id, when, node.get_path()])
		if node.mesh == null:
			continue
		var box: AABB = (inward * node.global_transform) * node.mesh.get_aabb()
		check(box.end.z <= -0.15, "%s %s : un maillage avance jusqu'à z = %.2f" % [id, when, box.end.z])
		check(box.position.z >= -9.5, "%s %s : un maillage recule jusqu'à z = %.2f" % [id, when, box.position.z])
	for node: GeometryInstance3D in scene.find_children("*", "GeometryInstance3D", true, false):
		check(node.layers == 4, "%s %s : %s est sur les calques %d" % [id, when, node.get_class(), node.layers])
		if node is Label3D:
			var z: float = (inward * node.global_transform).origin.z
			check(z <= -0.15 and z >= -9.5, "%s %s : texte « %s » à z = %.2f" % [id, when, node.text.left(20), z])
	var lights := scene.find_children("*", "Light3D", true, false)
	check(lights.size() >= 1 and lights.size() <= 2, "%s %s : %d lumières" % [id, when, lights.size()])
	for light: Light3D in lights:
		check(light is OmniLight3D, "%s %s : lumière de type %s" % [id, when, light.get_class()])
		check(light.light_cull_mask == 4, "%s %s : lumière en masque %d" % [id, when, light.light_cull_mask])
		check(not light.shadow_enabled, "%s %s : une lumière porte des ombres" % [id, when])
	return meshes.size()
