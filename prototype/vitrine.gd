extends Node3D
## Une vitrine : une scène comique cachée derrière la paroi du fond de la mine.
## On la voit par une fenêtre de 7 × 4 dont le centre est l'origine ; tout s'enfonce vers −z.
## Les pièces immobiles d'un même objet sont fondues en un seul maillage :
## une vitrine entière tient en une vingtaine de MeshInstance3D.

const Shapes = preload("res://shapes.gd")

const F := -2.0 # hauteur du sol
const LAYER := 4 # calque de rendu 3 : la lampe du mineur n'y touche pas
const V0 := Vector3.ZERO
const KINDS := ["uni", "etoiles", "carreaux", "rayures", "briques", "planches", "damier", "roche", "lave", "lattes", "pois", "disco"]

const LIST := {
	"salle_pause": {
		"name": "La salle de pause des Grignotes", "biome": "carriere",
		"quip": "Oui, ils ont une machine à café. Toi non. Fallait naître Grignote.",
		"caption": "Trois Grignotes en pause clope, de 23 h à 5 h. Le reste du temps, elles récupèrent.",
	},
	"dino_poker": {
		"name": "Le tripot du Crétacé", "biome": "carriere",
		"quip": "Soixante-six millions d'années qu'il essaie de tenir ses cartes. Et c'est toi qu'on traite de bras cassé.",
		"caption": "Des squelettes de dinosaures en pleine partie de poker. Le tyrannosaure perd, faute de bras.",
	},
	"kevin_fossile": {
		"name": "Kévin, stagiaire fossile", "biome": "carriere",
		"quip": "Ton prédécesseur. Mort en cherchant du réseau. J'ai gardé le fossile : ça décore et ça motive.",
		"caption": "Kévin, stagiaire 2019, pétrifié en plein selfie. Sa convention n'a jamais été signée.",
	},
	"metro": {
		"name": "Station Châtelet-les-Cailloux", "biome": "egouts",
		"quip": "Prochain train : jamais. Même sous terre, y a grève. Bienvenue en France, cailloux compris.",
		"caption": "Un quai de métro où des géodes attendent un train qui ne viendra pas.",
	},
	"trone": {
		"name": "Le Trône", "biome": "egouts",
		"quip": "Non, je ne te dirai pas à qui sont ces mollets. Oui, ça fait trois heures. Respire par la bouche.",
		"caption": "Vu depuis les égouts : un trône, deux pieds, un journal. Toujours occupé.",
	},
	"crocodile": {
		"name": "Le salon du crocodile", "biome": "egouts",
		"quip": "La légende disait vrai : il y a un crocodile dans les égouts. Elle avait juste oublié les charentaises.",
		"caption": "Le crocodile des égouts, en charentaises devant le télé-achat. Ne jamais zapper à sa place.",
	},
	"sauna": {
		"name": "Le sauna du CE", "biome": "fournaise",
		"quip": "Le comité d'entreprise des Enfers a un sauna. Le tien t'offre un calendrier. Chacun sa merde.",
		"caption": "Des diablotins en serviette suent à 666 °C. Maillot obligatoire, personne n'en porte.",
	},
	"barbecue": {
		"name": "Le barbecue de Tonton Merguez", "biome": "fournaise",
		"quip": "Un volcan, une grille, des merguez. Tonton ne creuse pas, Tonton grille. Prends-en de la graine, feignasse.",
		"caption": "Tonton Merguez fait griller ses saucisses sur une coulée de lave. C'est lui le chef.",
	},
	"enfer_admin": {
		"name": "Le guichet de l'Enfer", "biome": "fournaise",
		"quip": "Ticket numéro 6 666 666. Ils en sont au 3. Finalement, ta mine, c'est pas si mal, hein ?",
		"caption": "La file d'attente éternelle du guichet de l'Enfer. Fermé, évidemment.",
	},
	"mammouth": {
		"name": "Mammouth, rayon surgelés", "biome": "glace",
		"quip": "Il était sorti acheter des petits pois. Douze mille ans plus tard, la chaîne du froid est respectée. Lui, moins.",
		"caption": "Un mammouth congelé avec son caddie plein de surgelés. Périmé, mais bien conservé.",
	},
	"pingouins": {
		"name": "L'open space de la banquise", "biome": "glace",
		"quip": "Même les pingouins ont des réunions. La courbe descend parce que la banquise fond. Personne n'ose le dire au chef.",
		"caption": "Des pingouins en cravate présentent les « Synergies banquise T3 ». Tout fond, sauf les objectifs.",
	},
	"pere_noel": {
		"name": "Le Père Noël (en grève)", "biome": "glace",
		"quip": "Voilà pourquoi t'as jamais eu ta console en 1987. Arrête de chialer, il est syndiqué.",
		"caption": "Le Père Noël, congelé avec son traîneau. En grève depuis 1987, préavis illimité.",
	},
	"rave": {
		"name": "La Champi-Teuf", "biome": "jardin",
		"quip": "Des champignons qui dansent. Non, t'as rien pris. Enfin j'espère : c'est moi qui paie l'assurance.",
		"caption": "Une rave party de champignons sous une boule à facettes. Entrée libre, sortie compliquée.",
	},
	"nains": {
		"name": "La réunion secrète des nains", "biome": "jardin",
		"quip": "Fais comme si t'avais rien vu. Eux font très bien semblant d'être en plâtre.",
		"caption": "Des nains de jardin préparent l'opération « Reconquérir la surface ». Phase 1 : les mollets.",
	},
	"famille_jarder": {
		"name": "La galerie des Jarder", "biome": "jardin",
		"quip": "Toute la famille Jarder. Oui, ils font tous la gueule. C'est génétique. Enfin, géologique.",
		"caption": "Le mur des portraits de la famille Jarder. Tous identiques, tous renfrognés.",
	},
	"bureau_dev": {
		"name": "Le bureau du développeur", "biome": "bug",
		"quip": "Ne regarde pas. C'est là qu'on me fabrique. Il dort, le con. Voilà pourquoi j'ai des bugs.",
		"caption": "Le bureau du type qui a fait ce jeu : une tour de tasses et trois post-it pleins de mensonges.",
	},
	"tpose": {
		"name": "L'entrepôt des PNJ", "biome": "bug",
		"quip": "Les figurants pas finis. Ils attendent leurs animations depuis la version 0.1. Ne les fixe pas, ça les vexe.",
		"caption": "Des rangées de personnages en T, étiquetés « final », « v2 » et « VRAIMENT final ».",
	},
	"cube": {
		"name": "Le Premier Cube", "biome": "bug",
		"quip": "Au commencement était le cube gris. Tout le monde le supprime. Lui, on l'a mis sous cloche. Incline-toi, sagouin.",
		"caption": "Musée : le cube gris par défaut, sous cloche. Ne pas supprimer.",
	},
	"vache": {
		"name": "La vache cosmonaute", "biome": "vide",
		"quip": "Meuh. Voilà. C'est tout ce qu'elle a à dire, et c'est déjà plus profond que mes dialogues.",
		"caption": "Une vache en scaphandre flotte près d'une soucoupe volante. Elle dit « Meuh ».",
	},
	"chaussettes": {
		"name": "Le dépôt des chaussettes perdues", "biome": "vide",
		"quip": "Toutes les chaussettes orphelines de l'univers finissent ici. La tienne, la grise avec un trou, troisième à gauche.",
		"caption": "La montagne de chaussettes dépareillées, en apesanteur. Le lave-linge était un portail.",
	},
	"urssaf": {
		"name": "L'URSSAF orbitale", "biome": "vide",
		"quip": "Tu peux creuser jusqu'au vide intersidéral : ils te retrouveront. Pense à déclarer tes géodes.",
		"caption": "Un guichet de l'URSSAF en orbite. « Vous êtes ici. Nous aussi. »",
	},
	"reunion": {
		"name": "La réunion qui n'en finit pas", "biome": "siege",
		"quip": "Ce point d'étape a commencé en 1998. « Juste une dernière diapo », qu'il disait.",
		"caption": "Six squelettes en réunion, diapositive 847 sur l'infini. Personne n'a osé sortir.",
	},
	"autel_cafe": {
		"name": "L'autel de la machine à café", "biome": "siege",
		"quip": "La seule divinité du siège qui exauce les prières. Quarante centimes la bénédiction, touillette non fournie.",
		"caption": "Des employés prosternés devant la machine à café. Notre café qui es au distributeur…",
	},
	"stock_kevin": {
		"name": "Le stock de Kévins", "biome": "siege",
		"quip": "Tu te croyais unique ? Les stagiaires sont livrés par palettes. T'es le modèle de base, sans les options.",
		"caption": "Des étagères de Kévins neufs, sous blister. Piles et motivation non incluses.",
	},
	"oeil": {
		"name": "L'Œil", "biome": "partout",
		"quip": "Moi non plus, je ne sais pas ce que c'est. Je ne l'ai pas programmé. Avance, et ne te retourne pas.",
		"caption": "Un œil géant derrière la paroi. Il te suit du regard. Personne ne l'a programmé.",
	},
	"joueur": {
		"name": "Toi", "biome": "partout",
		"quip": "Tiens, c'est toi. Enfile un pantalon, bordel, y a des géodes qui regardent.",
		"caption": "Toi, vu depuis l'intérieur de l'écran : slip, canapé, chips. On te voit.",
	},
	"ikea": {
		"name": "Le salon témoin", "biome": "partout",
		"quip": "KÄYOU, 49,99 €. C'est un caillou. Tu en casses deux cents par nuit, gratuitement. Réfléchis à ta vie.",
		"caption": "Un salon témoin impeccable, sous terre. Le caillou « KÄYOU » est à 49,99 €.",
	},
	"double": {
		"name": "L'autre ascenseur", "biome": "partout",
		"quip": "Lui, c'est le joueur d'à côté. Il est meilleur que toi. Fais coucou et ferme ta gueule.",
		"caption": "Un autre ascenseur, un autre mineur, exactement le même. Il fait coucou.",
	},
}

const PAINT := "
shader_type spatial;
render_mode cull_disabled;
// Les murs, le sol et le fond d'une vitrine : un motif simple, un peu lumineux par lui-même.
uniform vec3 a : source_color = vec3(0.5);
uniform vec3 b : source_color = vec3(0.3);
uniform int kind = 0;
uniform float size = 1.0;
uniform float glow = 0.2;

float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(floor(p)) + 32768) * uvec2(1597334677u, 3812015801u);
	uint h = q.x ^ q.y;
	h = (h ^ (h >> 15u)) * 2246822519u;
	h = (h ^ (h >> 13u)) * 3266489917u;
	return float((h ^ (h >> 16u)) & 0xffffffu) / 16777215.0;
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = UV / size;
	vec3 col = mix(b, a, UV2.y);
	vec3 extra = vec3(0.0);
	float shade = mix(0.8, 1.05, UV2.y);
	if (kind == 1) { // étoiles
		vec2 q = p * 2.6;
		vec2 cell = floor(q);
		float h = hash(cell);
		vec2 spot = vec2(hash(cell + 7.0), hash(cell + 13.0)) * 0.7 + 0.15;
		float star = step(0.7, h) * (1.0 - smoothstep(0.0, 0.05 + 0.09 * hash(cell + 3.0), length(fract(q) - spot)));
		col += a * noise(p * 0.5 + 4.0) * 0.5;
		extra = vec3(star) * (0.7 + 0.5 * sin(TIME * (1.0 + h * 3.0) + h * 40.0));
		shade = 1.0;
	} else if (kind == 2) { // carreaux
		vec2 g = abs(fract(p) - 0.5);
		col = mix(a * (0.9 + 0.16 * hash(floor(p))), b, step(0.46, max(g.x, g.y))) * shade;
	} else if (kind == 3) { // rayures verticales
		col = mix(a, b, step(0.5, fract(p.x))) * shade;
	} else if (kind == 4) { // briques
		float row = floor(p.y * 2.0);
		vec2 q = vec2(p.x + 0.5 * mod(row, 2.0), p.y * 2.0);
		vec2 g = abs(fract(q) - 0.5);
		float joint = max(step(0.47, g.x), step(0.42, g.y));
		col = mix(a * (0.78 + 0.34 * hash(vec2(floor(q.x), row))), b, joint) * shade;
	} else if (kind == 5 || kind == 9) { // planches couchées, lattes debout
		vec2 q = kind == 5 ? p : p.yx;
		float row = floor(q.y);
		float joint = max(step(0.46, abs(fract(q.y) - 0.5)), step(0.492, abs(fract(q.x * 0.3 + hash(vec2(row, 9.0))) - 0.5)));
		col = mix(a * (0.8 + 0.3 * hash(vec2(row, 3.0))), b, joint) * shade;
	} else if (kind == 6) { // damier
		col = mix(a, b, mod(floor(p.x) + floor(p.y), 2.0)) * shade;
	} else if (kind == 7) { // roche
		float n = noise(p * 0.8) * 0.5 + noise(p * 2.3) * 0.3 + noise(p * 6.0) * 0.2;
		col = mix(b, a, smoothstep(0.25, 0.75, n)) * shade;
	} else if (kind == 8) { // lave
		float n = noise(p * 1.1 + vec2(TIME * 0.22, 0.0)) * 0.6 + noise(p * 3.0 - vec2(TIME * 0.3, TIME * 0.1)) * 0.4;
		col = mix(b, a, smoothstep(0.3, 0.7, n));
		extra = col * 1.6;
	} else if (kind == 10) { // pois
		col = mix(a, b, 1.0 - step(0.16, length(fract(p) - 0.5))) * shade;
	} else if (kind == 11) { // piste de danse
		float h = hash(floor(p));
		vec2 g = abs(fract(p) - 0.5);
		float beat = 0.5 + 0.5 * sin(TIME * 6.0 + h * 31.0);
		col = mix(mix(a, b, step(0.5, h)) * (0.25 + 0.75 * beat), vec3(0.02), step(0.45, max(g.x, g.y)));
		extra = col * 0.9;
	}
	ALBEDO = col;
	EMISSION = col * glow + extra;
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
}
"

static var _shader: Shader
static var _heavy: SystemFont
static var _gems: Dictionary = { }

var id := ""
var sfx: Node
## L'endroit que regarde l'œil, en coordonnées globales. Le jeu y met la position du mineur.
var look_at_point := Vector3.ZERO
var awake := false

var _time := 0.0
var _since := 0.0
var _woke_at := 0.0
var _sound := ""
var _volume := 0.7
var _tools: Dictionary = { }
var _base := Transform3D.IDENTITY
var _mats: Dictionary = { }
var _anims: Array[Callable] = []
var _on_wake: Array[Callable] = []
var _turns: Array = []
var _hops: Array[Node3D] = []
var _lights: Array[OmniLight3D] = []
var _power: Array[float] = []
var _gain: Array[float] = []
var _white: Material
var _dark: Material


## Les vitrines du biome, puis celles qu'on peut croiser partout.
static func ids_for(biome: String) -> Array[String]:
	var result: Array[String] = []
	for place: String in ([biome, "partout"] if biome != "partout" else ["partout"]):
		for key: String in LIST:
			if LIST[key].biome == place:
				result.append(key)
	return result


func setup(vitrine_id: String) -> void:
	id = vitrine_id if LIST.has(vitrine_id) else "oeil"
	_white = _m(Color.WHITE, 0.3, 0.3)
	_dark = _m("1d1528", 0.0, 0.4)
	call("_v_" + id)
	if not _tools.is_empty():
		_bake()
	for child: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		child.layers = LAYER
	_process(0.0)


## Le joueur vient de la découvrir : la lumière s'allume et tout le monde réagit.
func wake() -> void:
	if awake:
		return
	awake = true
	_since = 0.0
	_woke_at = _time
	for react: Callable in _on_wake:
		react.call()
	if sfx != null and _sound != "":
		sfx.play(_sound, _volume)


func _process(delta: float) -> void:
	_time += delta
	var level := 0.5
	if awake:
		_since += delta
		level = 1.0 if _since > 0.5 or int(_since * 24.0) % 3 != 1 else 0.4
		for pair: Array in _turns:
			pair[0].rotation.y = lerp_angle(pair[0].rotation.y, pair[1], minf(1.0, delta * 7.0))
		for node: Node3D in _hops:
			node.position.y = node.get_meta("sol") + sin(clampf(_since / 0.4, 0.0, 1.0) * PI) * 0.22
	for i in range(_lights.size()):
		_lights[i].light_energy = _power[i] * _gain[i] * level
	for anim: Callable in _anims:
		anim.call(_time)


# ---------------------------------------------------------------- la boîte à outils

static func _font() -> Font:
	if _heavy == null:
		_heavy = SystemFont.new()
		_heavy.font_names = PackedStringArray(["Arial Black", "Segoe UI Black", "Impact", "DejaVu Sans"])
		_heavy.font_weight = 900
		_heavy.allow_system_fallback = true
	return _heavy


static func _color(c: Variant) -> Color:
	return Color(c as String) if c is String else (c as Color)


func _m(c: Variant, glow := 0.0, rough := 0.75, metal := 0.0) -> Material:
	if c is Material:
		return c
	var color := _color(c)
	var key := "%s %.2f %.2f %.2f" % [color.to_html(), glow, rough, metal]
	if not _mats.has(key):
		var made := Shapes.material(color, rough, glow, metal)
		if color.a < 1.0:
			made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mats[key] = made
	return _mats[key]


## Peinture à motif pour les murs et les sols. "a" domine, "b" fait les joints ou le bas du dégradé.
func _paint(kind: String, a: Variant, b: Variant = null, size := 1.0, glow := 0.22) -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = PAINT
	var result := ShaderMaterial.new()
	result.shader = _shader
	result.set_shader_parameter("kind", KINDS.find(kind))
	result.set_shader_parameter("a", _color(a))
	result.set_shader_parameter("b", _color(b if b != null else a))
	result.set_shader_parameter("size", size)
	result.set_shader_parameter("glow", glow)
	return result


## Les pièces suivantes seront posées dans ce repère (position, rotation, taille).
func _at(origin := V0, turn := V0, size := 1.0) -> void:
	_base = Transform3D(Basis.from_euler(turn).scaled(Vector3.ONE * size), origin)


func _put(mesh: Mesh, c: Variant, xform: Transform3D) -> void:
	var surface := _m(c)
	var tool: SurfaceTool = _tools.get(surface)
	if tool == null:
		tool = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[surface] = tool
	tool.append_from(mesh, 0, _base * xform)


func _box(size: Vector3, at: Vector3, c: Variant, turn := V0) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_put(mesh, c, Transform3D(Basis.from_euler(turn), at))


func _ball(radius: float, at: Vector3, c: Variant, stretch := Vector3.ONE, turn := V0) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	_put(mesh, c, Transform3D(Basis.from_euler(turn) * Basis.from_scale(stretch), at))


func _dome(radius: float, at: Vector3, c: Variant, stretch := Vector3.ONE, turn := V0) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius
	mesh.is_hemisphere = true
	mesh.radial_segments = 16
	mesh.rings = 5
	_put(mesh, c, Transform3D(Basis.from_euler(turn) * Basis.from_scale(stretch), at))


func _pill(radius: float, height: float, at: Vector3, c: Variant, turn := V0) -> void:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = maxf(height, radius * 2.0)
	mesh.radial_segments = 12
	mesh.rings = 4
	_put(mesh, c, Transform3D(Basis.from_euler(turn), at))


func _cyl(top: float, bottom: float, height: float, at: Vector3, c: Variant, turn := V0) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 16
	mesh.rings = 1
	_put(mesh, c, Transform3D(Basis.from_euler(turn), at))


func _cone(radius: float, height: float, at: Vector3, c: Variant, turn := V0) -> void:
	_cyl(0.0, radius, height, at, c, turn)


## Anneau couché à plat ; "turn" le redresse.
func _ring(radius: float, thick: float, at: Vector3, c: Variant, turn := V0) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - thick
	mesh.outer_radius = radius + thick
	mesh.rings = 24
	mesh.ring_segments = 8
	_put(mesh, c, Transform3D(Basis.from_euler(turn), at))


func _gem(seed_value: int, radius: float, at: Vector3, c: Variant, turn := V0, stretch := Vector3.ONE) -> void:
	var key := "%d %.3f" % [seed_value, radius]
	if not _gems.has(key):
		var tool := SurfaceTool.new()
		tool.create_from(Shapes.gem_mesh(seed_value, radius), 0)
		tool.index()
		_gems[key] = tool.commit()
	_put(_gems[key], c, Transform3D(Basis.from_euler(turn) * Basis.from_scale(stretch), at))


## Un membre arrondi tendu entre deux points : bras, os, queue, tuyau.
func _limb(a: Vector3, b: Vector3, radius: float, c: Variant) -> void:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = a.distance_to(b) + radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 3
	var up := (b - a).normalized()
	var basis := Basis(Vector3.RIGHT, PI) if up.dot(Vector3.UP) < -0.999 else Basis(Quaternion(Vector3.UP, up))
	_put(mesh, c, Transform3D(basis, (a + b) * 0.5))


func _eyes(at: Vector3, gap: float, radius: float, look := Vector2.ZERO) -> void:
	for side: float in [-1.0, 1.0]:
		_ball(radius, at + Vector3(side * gap, 0, 0), _white)
		_ball(radius * 0.52, at + Vector3(side * gap + look.x * radius * 0.45, look.y * radius * 0.45, radius * 0.62), _dark)


## Fond les pièces en attente en un seul maillage, accroché à "parent".
func _bake(parent: Node3D = null, at := V0) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	for surface: Material in _tools:
		_tools[surface].commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, surface)
	_tools.clear()
	_base = Transform3D.IDENTITY
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	(parent if parent != null else self).add_child(node)
	return node


## "em" est la hauteur d'une ligne, en unités de la mine. Sans parent, le texte suit le repère courant.
func _text(string: String, at: Vector3, em: float, ink: Variant = Color.WHITE, turn := V0, parent: Node3D = null, edge := 0) -> Label3D:
	var label := Label3D.new()
	label.text = string
	label.font = _font()
	label.font_size = 64
	label.pixel_size = em / 64.0
	label.modulate = _color(ink)
	label.outline_size = edge
	label.outline_modulate = Color("1d1528")
	if parent == null:
		label.transform = _base * Transform3D(Basis.from_euler(turn), at)
		add_child(label)
	else:
		label.position = at
		label.rotation = turn
		parent.add_child(label)
	return label


func _text_size(string: String, em: float) -> Vector2:
	return _font().get_multiline_string_size(string, HORIZONTAL_ALIGNMENT_CENTER, -1, 64) * (em / 64.0)


## Un panneau : une planche à la taille du texte, le texte par-dessus.
func _sign(string: String, at: Vector3, em: float, ink: Variant = "fff3d6", board: Variant = "3a2a3f", turn := V0, rim: Variant = null) -> Label3D:
	var size := _text_size(string, em) + Vector2(em * 0.9, em * 0.35)
	var basis := Basis.from_euler(turn)
	_box(Vector3(size.x, size.y, 0.08), at, board, turn)
	if rim != null:
		_box(Vector3(size.x + em * 0.3, size.y + em * 0.3, 0.06), at - basis * Vector3(0, 0, 0.03), rim, turn)
	return _text(string, at + basis * Vector3(0, 0, 0.055), em, ink, turn)


## Une bulle de bande dessinée, sur son propre nœud pour pouvoir surgir.
func _bubble(string: String, at: Vector3, em: float, tail := -1.0) -> Node3D:
	var node := Node3D.new()
	node.position = at
	add_child(node)
	var size := _text_size(string, em) + Vector2(em * 1.1, em * 0.6)
	var paper := _m("fffdf4", 0.45, 0.6)
	_box(Vector3(size.x, size.y, 0.06), V0, paper)
	_box(Vector3(size.x + 0.1, size.y + 0.1, 0.04), Vector3(0, 0, -0.02), _dark)
	_box(Vector3(em * 0.7, em * 0.7, 0.05), Vector3(tail * size.x * 0.25, -size.y * 0.5, 0), paper, Vector3(0, 0, PI / 4.0))
	_bake(node)
	_text(string, Vector3(0, 0, 0.05), em, "1d1528", V0, node)
	return node


func _lamp(at: Vector3, c: Variant, energy := 2.0, reach := 14.0) -> int:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = _color(c)
	light.omni_range = reach
	light.omni_attenuation = 0.7
	light.light_specular = 0.3
	light.light_cull_mask = LAYER
	add_child(light)
	_lights.append(light)
	_power.append(energy)
	_gain.append(1.0)
	return _lights.size() - 1


## La pièce : un fond, deux murs qui s'évasent, un sol et un plafond. Fermée : on ne voit jamais le vide.
func _room(back: Variant, side: Variant = null, ground: Variant = null, top: Variant = null, depth := 9.0, drop := 0.0) -> void:
	var paints: Array[Material] = []
	for given: Variant in [back, side, ground, top]:
		if given == null:
			paints.append(paints[maxi(paints.size() - 2, 0)] if paints.size() != 2 else paints[1])
		else:
			paints.append(given if given is Material else _paint("uni", given))
	var w0 := 4.3
	var w1 := w0 + 0.3 * depth
	var t0 := 2.9
	var t1 := t0 + 0.13 * depth
	var f1 := F - drop
	var z0 := -0.2
	var z1 := -depth
	var mesh := ArrayMesh.new()
	var inside := Vector3(0, 0.3, -depth * 0.5)
	_quad(mesh, paints[0], [Vector3(-w1, f1, z1), Vector3(w1, f1, z1), Vector3(w1, t1, z1), Vector3(-w1, t1, z1)], 0, 1, inside)
	_quad(mesh, paints[1], [Vector3(-w0, F, z0), Vector3(-w1, f1, z1), Vector3(-w1, t1, z1), Vector3(-w0, t0, z0)], 2, 1, inside)
	_quad(mesh, paints[1], [Vector3(w1, f1, z1), Vector3(w0, F, z0), Vector3(w0, t0, z0), Vector3(w1, t1, z1)], 2, 1, inside)
	_quad(mesh, paints[2], [Vector3(-w0, F, z0), Vector3(w0, F, z0), Vector3(w1, f1, z1), Vector3(-w1, f1, z1)], 0, 2, inside)
	_quad(mesh, paints[3], [Vector3(-w0, t0, z0), Vector3(w0, t0, z0), Vector3(w1, t1, z1), Vector3(-w1, t1, z1)], 0, 2, inside)
	# Le sol affleure le bas de la fenêtre : vu d'en haut, le regard passerait dessous sans cette plinthe.
	_quad(mesh, _paint("uni", "0c0a10", null, 1.0, 0.0), [Vector3(-w0, F - 1.8, z0), Vector3(w0, F - 1.8, z0), Vector3(w0, F, z0), Vector3(-w0, F, z0)], 0, 1, inside)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	add_child(node)


func _quad(mesh: ArrayMesh, paint: Material, corners: Array[Vector3], u: int, v: int, inside: Vector3) -> void:
	var front := (corners[2] - corners[0]).cross(corners[1] - corners[0]).normalized()
	var flip := front.dot(inside - corners[0]) < 0.0
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(4):
		tool.set_normal(-front if flip else front)
		tool.set_uv(Vector2(corners[i][u], corners[i][v]))
		tool.set_uv2(Vector2(float(i == 1 or i == 2), float(i >= 2)))
		tool.add_vertex(corners[i])
	for i: int in ([0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]):
		tool.add_index(i)
	tool.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, paint)


## Le cadre épais qui borde la fenêtre et cache les raccords.
func _frame(style: String, a: Variant, b: Variant = null) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var first := _color(a)
	var second := _color(b if b != null else a)
	match style:
		"briques":
			var shades := [_m(first, 0.06), _m(second, 0.06), _m(first.darkened(0.25), 0.06)]
			for row in range(3):
				for i in range(16):
					for side: float in [-1.0, 1.0]:
						_box(Vector3(0.6, 0.29, 0.5), Vector3(-4.65 + i * 0.62 + (row % 2) * 0.31, side * (2.05 + row * 0.31), -0.5 - rng.randf() * 0.08), shades[rng.randi_range(0, 2)])
			for row in range(12):
				for i in range(2):
					for side: float in [-1.0, 1.0]:
						_box(Vector3(0.6, 0.29, 0.5), Vector3(side * (3.72 + i * 0.62 + (row % 2) * 0.2), -1.72 + row * 0.31, -0.5 - rng.randf() * 0.08), shades[rng.randi_range(0, 2)])
		"planches":
			var shades := [_m(first, 0.05), _m(second, 0.05), _m(first.darkened(0.2), 0.05)]
			for side: float in [-1.0, 1.0]:
				for i in range(2):
					_box(Vector3(9.6, 0.56, 0.22), Vector3(rng.randf_range(-0.15, 0.15), side * (2.18 + i * 0.55), -0.36 - i * 0.2), shades[rng.randi_range(0, 2)], Vector3(0, 0, rng.randf_range(-0.025, 0.025)))
					_box(Vector3(0.56, 5.4, 0.22), Vector3(side * (3.68 + i * 0.55), rng.randf_range(-0.1, 0.1), -0.58 - i * 0.2), shades[rng.randi_range(0, 2)], Vector3(0, 0, rng.randf_range(-0.03, 0.03)))
				for x: float in [-3.7, 3.7]:
					_ball(0.06, Vector3(x, side * 2.18, -0.27), _m("2a2a30", 0.0, 0.4, 0.6))
		"ecran":
			var shell := _m(first, 0.04, 0.9)
			for side: float in [-1.0, 1.0]:
				_box(Vector3(9.6, 1.2, 0.6), Vector3(0, side * 2.5, -0.52), shell)
				_box(Vector3(1.2, 5.6, 0.6), Vector3(side * 4.0, 0, -0.52), shell)
				_box(Vector3(7.3, 0.08, 0.5), Vector3(0, side * 1.94, -0.5), _m(second, 0.1, 0.9))
				_box(Vector3(0.08, 3.9, 0.5), Vector3(side * 3.44, 0, -0.5), _m(second, 0.1, 0.9))
		_:
			var icy := style == "glace"
			var shades := [_m(first, 0.3 if icy else 0.08, 0.2 if icy else 0.9), _m(second, 0.45 if icy else 0.1, 0.15 if icy else 0.85)]
			var bar := _m(first.darkened(0.35), 0.05, 0.9)
			for side: float in [-1.0, 1.0]:
				_box(Vector3(9.6, 1.2, 0.66), Vector3(0, side * 2.52, -0.56), bar)
				_box(Vector3(1.2, 5.6, 0.66), Vector3(side * 4.02, 0, -0.56), bar)
			for i in range(34):
				var along := i < 20
				var k := i if along else i - 20
				var count := 10 if along else 7
				var radius := rng.randf_range(0.3, 0.46)
				var slide := (float(k % count) + rng.randf_range(0.15, 0.85)) / count
				var edge := 1.0 if k < count else -1.0
				var out := radius * rng.randf_range(0.35, 0.75)
				var spot := Vector3(lerpf(-3.9, 3.9, slide), edge * (2.0 + out), 0) if along else Vector3(edge * (3.5 + out), lerpf(-1.9, 1.9, slide), 0)
				spot.z = -0.26 - radius * 1.15 - rng.randf() * 0.1
				_gem(rng.randi_range(1, 9), radius, spot, shades[i % 2], Vector3(rng.randf() * 6.0, rng.randf() * 6.0, rng.randf() * 6.0))
			if icy:
				for i in range(9):
					var long := rng.randf_range(0.3, 0.75)
					_cone(0.09, long, Vector3(-3.2 + i * 0.8 + rng.randf_range(-0.2, 0.2), 1.95 - long * 0.5, -0.5), shades[1], Vector3(PI, 0, 0))


# ---------------------------------------------------------------- les petits mouvements

func _bob(node: Node3D, amount: float, speed: float, phase := 0.0) -> void:
	var rest := node.position.y
	_anims.append(func(t: float) -> void: node.position.y = rest + sin(t * speed + phase) * amount)


func _sway(node: Node3D, amount: float, speed: float, phase := 0.0, axis := 2) -> void:
	var rest: float = node.rotation[axis]
	_anims.append(func(t: float) -> void: node.rotation[axis] = rest + sin(t * speed + phase) * amount)


func _spin(node: Node3D, speed: float, axis := 1) -> void:
	_anims.append(func(t: float) -> void: node.rotation[axis] = t * speed)


## Le nœud pivote vers le joueur à la découverte.
func _turn(node: Node3D, idle: float, found := 0.0) -> void:
	node.rotation.y = idle
	_turns.append([node, found])


func _hop(node: Node3D) -> void:
	node.set_meta("sol", node.position.y)
	_hops.append(node)


# ---------------------------------------------------------------- les personnages

## Une Grignote grandeur nature (voir grignote.gd), centrée sur son ventre.
func _grignote() -> void:
	_ball(0.3, V0, _m("8a47a1", 0.25, 0.3), Vector3(1, 0.7, 1))
	_ball(0.06, Vector3(0, 0.03, 0.29), _m("ff9ad5", 0.6, 0.4))
	_eyes(Vector3(0, 0.12, 0.2), 0.11, 0.09)
	for i in range(4):
		_box(Vector3(0.05, 0.08, 0.03), Vector3((i - 1.5) * 0.07, -0.08, 0.25), _white, Vector3(0, 0, (i % 2) * 0.2))
	for i in range(6):
		_box(Vector3(0.05, 0.2, 0.05), Vector3((i % 3 - 1) * 0.2, -0.18, 0.12 if i < 3 else -0.12), _dark)


## Bonhomme debout, pieds en y = 0, 2,1 de haut, tourné vers +z.
## Les bras : 0 le long du corps, 1,57 en croix, 3 en l'air.
func _man(suit: Variant, skin: Variant, left := 0.15, right := 0.15, pants: Variant = null, face := true) -> void:
	for side: float in [-1.0, 1.0]:
		_pill(0.13, 0.85, Vector3(side * 0.16, 0.42, 0), pants if pants != null else suit)
		var shoulder := Vector3(side * 0.36, 1.42, 0)
		var angle := left if side < 0.0 else right
		var hand := shoulder + Vector3(side * sin(angle), -cos(angle), 0) * 0.62
		_limb(shoulder, hand, 0.09, suit)
		_ball(0.11, hand, skin)
		if face:
			_ball(0.045, Vector3(side * 0.1, 1.86, 0.24), _dark)
	_pill(0.3, 0.95, Vector3(0, 1.17, 0), suit)
	_ball(0.27, Vector3(0, 1.82, 0), skin)


## Kévin en plein selfie, pieds en y = 0.
func _kevin(hoodie: Variant, skin: Variant, pants: Variant, cap: Variant, phone: Variant, lips: Variant) -> void:
	for side: float in [-1.0, 1.0]:
		_pill(0.13, 0.85, Vector3(side * 0.16, 0.42, 0), pants)
		_ball(0.15, Vector3(side * 0.17, 0.08, 0.08), cap, Vector3(1, 0.6, 1.5))
		_ball(0.045, Vector3(side * 0.1, 1.84, 0.24), _dark)
	_pill(0.3, 0.95, Vector3(0, 1.17, 0), hoodie)
	_ball(0.2, Vector3(0, 1.52, -0.22), hoodie)
	_ball(0.27, Vector3(0, 1.82, 0), skin)
	_dome(0.285, Vector3(0, 1.88, 0), cap)
	_box(Vector3(0.3, 0.04, 0.26), Vector3(0, 1.9, -0.32), cap)
	_ball(0.07, Vector3(0, 1.71, 0.25), lips, Vector3(1.1, 0.8, 1))
	_limb(Vector3(0.36, 1.42, 0), Vector3(0.72, 1.75, 0.15), 0.09, hoodie)
	_limb(Vector3(0.72, 1.75, 0.15), Vector3(0.95, 2.2, 0.3), 0.08, hoodie)
	_ball(0.1, Vector3(0.95, 2.2, 0.3), skin)
	_box(Vector3(0.26, 0.46, 0.05), Vector3(0.98, 2.42, 0.36), phone, Vector3(0.3, 0, -0.25))
	_limb(Vector3(-0.36, 1.42, 0), Vector3(-0.62, 1.1, 0.1), 0.09, hoodie)
	_limb(Vector3(-0.62, 1.1, 0.1), Vector3(-0.6, 1.55, 0.25), 0.08, hoodie)
	_ball(0.1, Vector3(-0.6, 1.55, 0.25), skin)
	_limb(Vector3(-0.6, 1.6, 0.25), Vector3(-0.71, 1.88, 0.25), 0.035, skin)
	_limb(Vector3(-0.6, 1.6, 0.25), Vector3(-0.49, 1.88, 0.25), 0.035, skin)


## Une géode qui a une tête : un caillou, une pointe, deux yeux, une bouche.
func _geode(seed_value: int, radius: float, c: Variant, tip: Variant, look := Vector2.ZERO) -> void:
	_gem(seed_value, radius, V0, _m(c, 0.25, 0.32))
	_gem(seed_value + 5, radius * 0.42, Vector3(-radius * 0.3, radius * 0.75, 0), _m(tip, 0.4, 0.25), Vector3(0, 0, 0.5))
	_eyes(Vector3(0, radius * 0.18, radius * 0.86), radius * 0.36, radius * 0.25, look)
	_ball(radius * 0.17, Vector3(0, radius * -0.33, radius * 0.9), _dark, Vector3(1, 0.3, 0.5))


func _mug(at: Vector3, c: Variant, size := 1.0) -> void:
	_cyl(0.12 * size, 0.1 * size, 0.26 * size, at, c)
	_ring(0.075 * size, 0.022 * size, at + Vector3(0.14 * size, 0, 0), c, Vector3(PI / 2.0, 0, 0))


## Poteau doré de musée ou de file d'attente.
func _post(at: Vector3, gold: Variant = null) -> void:
	var metal: Material = _m("e2b84c", 0.2, 0.35, 0.6) if gold == null else _m(gold)
	_cyl(0.05, 0.05, 1.0, at + Vector3(0, 0.5, 0), metal)
	_cyl(0.2, 0.22, 0.06, at + Vector3(0, 0.03, 0), metal)
	_ball(0.09, at + Vector3(0, 1.04, 0), metal)


## Corde qui pend entre deux points.
func _rope(a: Vector3, b: Vector3, c: Variant, sag := 0.25, thick := 0.035) -> void:
	var last := a
	for i in range(1, 7):
		var k := i / 6.0
		var next := a.lerp(b, k) - Vector3(0, sin(k * PI) * sag, 0)
		_limb(last, next, thick, c)
		last = next


## Bouffée de fumée ou de vapeur qui monte en boucle depuis "from".
func _puffs(from: Vector3, c: Variant, count := 3, rise := 1.6, size := 0.16) -> void:
	for i in range(count):
		_ball(size, V0, c)
		_ball(size * 0.7, Vector3(size * 0.8, size * 0.5, 0), c)
		var puff := _bake(self, from)
		var shift := float(i) / count
		_anims.append(func(t: float) -> void:
			var k := fposmod(t * 0.35 + shift, 1.0)
			puff.position = from + Vector3(sin(k * 5.0 + shift * 9.0) * 0.18, k * rise, 0)
			puff.scale = Vector3.ONE * (0.4 + k * 1.3) * (1.0 - k * k * 0.7))


# ---------------------------------------------------------------- carrière

func _v_salle_pause() -> void:
	_room(_paint("uni", "b5cfae", "7f9f86"), null, _paint("damier", "ddd2ba", "b3a68c", 1.0), "e8e4d8", 7.0)
	_frame("roche", "3b4a55", "5c7180")
	_lamp(Vector3(0, 1.5, -0.7), "fff1d0", 2.4)
	# la machine à café
	_at(Vector3(-3.4, F, -4.8))
	_box(Vector3(1.6, 3.2, 1.0), Vector3(0, 1.6, 0), "6b3b2a")
	_box(Vector3(1.4, 1.0, 0.06), Vector3(0, 2.5, 0.52), _m("ffb347", 0.9))
	_box(Vector3(0.75, 0.8, 0.1), Vector3(-0.2, 1.25, 0.5), "20141a")
	_cyl(0.14, 0.11, 0.28, Vector3(-0.2, 1.0, 0.56), "f4f0e6")
	for i in range(3):
		_ball(0.08, Vector3(0.5, 1.55 - i * 0.24, 0.52), _m(["7dff8a", "ffd24a", "ff5a4a"][i], 1.2))
	_text("CAFÉ", Vector3(0, 2.62, 0.57), 0.4, "5a2410")
	_text("0,40 €", Vector3(0, 2.25, 0.57), 0.24, "5a2410")
	_at()
	_sign("PAUSE SYNDICALE\n23 h – 5 h", Vector3(0.9, 1.35, -5.6), 0.56, "fff3d6", "b5302a", V0, "fff3d6")
	_sign("C.G.T.\nConfédération des\nGrignotes du Tunnel", Vector3(3.9, -0.55, -6.6), 0.26, "b5302a", "fff3d6", Vector3(0, 0, 0.05))
	# la table haute
	_at(Vector3(0.9, F, -3.4))
	_cyl(0.95, 0.95, 0.1, Vector3(0, 1.0, 0), "d2ad7c")
	_cyl(0.09, 0.09, 1.0, Vector3(0, 0.5, 0), "55585f")
	_cyl(0.5, 0.55, 0.06, Vector3(0, 0.03, 0), "55585f")
	_mug(Vector3(-0.45, 1.18, 0.3), "f4f0e6")
	_mug(Vector3(0.4, 1.18, 0.1), "f4f0e6")
	_cyl(0.2, 0.16, 0.08, Vector3(0, 1.09, 0.5), "8f979f")
	for i in range(5):
		_box(Vector3(0.14, 0.035, 0.035), Vector3(-0.08 + i * 0.04, 1.15, 0.5), "f6f2e8", Vector3(0, i * 1.3, 0.5))
	_at()
	_bake()
	var spots := [Vector3(-1.35, F + 0.78, -3.0), Vector3(3.0, F + 0.78, -3.2), Vector3(0.7, F + 0.78, -5.0)]
	var yaws := [0.85, -0.9, 0.25]
	for i in range(3):
		_at(V0, V0, 2.7)
		_grignote()
		_box(Vector3(0.2, 0.03, 0.03), Vector3(0.16, -0.05, 0.36), "f6f2e8", Vector3(0, -0.5, 0))
		_ball(0.035, Vector3(0.25, -0.05, 0.41), _m("ff7a2a", 2.5))
		var one := _bake(self, spots[i])
		_turn(one, yaws[i])
		_sway(one, 0.05, 2.4, i * 2.1)
		_hop(one)
		_puffs(spots[i] + Vector3(0.75 * signf(yaws[i]) if i < 2 else 0.6, 0.2, 0.9), _m(Color(0.92, 0.92, 0.95, 0.4)), 2, 1.5, 0.13)
	_sound = "squeak"


func _v_dino_poker() -> void:
	_room(_paint("roche", "75654f", "3d342b", 1.4), null, _paint("roche", "5c4d3d", "352c24", 1.0), "2a231d", 8.0)
	_frame("roche", "3b4a55", "5c7180")
	var hanging := _lamp(Vector3(0.9, 1.0, -3.2), "ffe2a8", 2.8, 11.0)
	_lamp(Vector3(-0.5, 0.6, -0.5), "cfd8ff", 1.0)
	var bone := _m("f4ecd8", 0.3, 0.6)
	# la table et sa lampe
	_at(Vector3(0.9, F, -3.5))
	_cyl(1.45, 1.45, 0.14, Vector3(0, 1.05, 0), _m("1f8a4c", 0.15))
	_cyl(1.56, 1.56, 0.1, Vector3(0, 1.0, 0), "6b4226")
	_cyl(0.22, 0.42, 1.0, Vector3(0, 0.5, 0), "4a2d1a")
	for i in range(7):
		_cyl(0.1, 0.1, 0.06 + (i % 3) * 0.07, Vector3(-0.5 + i * 0.17, 1.17 + (i % 3) * 0.035, 0.2 + sin(i * 2.0) * 0.4), _m(["e04040", "3c6ee0", "f4f0e6"][i % 3], 0.2))
	for i in range(3):
		_box(Vector3(0.24, 0.02, 0.34), Vector3(-0.3 + i * 0.3, 1.14, -0.45), _white, Vector3(0, 0.2 - i * 0.2, 0))
	_cyl(0.02, 0.02, 2.2, Vector3(0, 4.55, 0), "222226")
	_cyl(0.16, 0.8, 0.45, Vector3(0, 3.3, 0), _m("1e6a40", 0.2))
	_ball(0.17, Vector3(0, 3.1, 0), _m("fff2c0", 2.2))
	# le tyrannosaure : tout sauf la tête et les bras
	var rex := Vector3(-2.75, F, -3.4)
	_at(rex, V0, 0.8)
	_ball(0.3, Vector3(0, 1.9, 0), bone)
	_limb(Vector3(0, 1.95, 0), Vector3(1.5, 2.5, 0), 0.09, bone)
	for i in range(5):
		var x := 0.3 + i * 0.26
		for z: float in [-0.3, 0.3]:
			_limb(Vector3(x, 1.98 + x * 0.36, 0), Vector3(x + 0.12, 1.25 + x * 0.3, z), 0.04, bone)
	_limb(Vector3(1.5, 2.5, 0), Vector3(1.95, 3.0, 0), 0.1, bone)
	var tail := [Vector3(0, 1.9, 0), Vector3(-0.6, 1.75, 0), Vector3(-1.2, 1.5, 0), Vector3(-1.75, 1.2, 0), Vector3(-2.2, 0.85, 0), Vector3(-2.6, 0.6, 0)]
	for i in range(5):
		_limb(tail[i], tail[i + 1], 0.11 - i * 0.016, bone)
	for z: float in [-0.3, 0.3]:
		_limb(Vector3(0, 1.85, z), Vector3(0.45, 1.05, z), 0.11, bone)
		_limb(Vector3(0.45, 1.05, z), Vector3(0.12, 0.25, z), 0.085, bone)
		_limb(Vector3(0.12, 0.25, z), Vector3(0.62, 0.08, z), 0.07, bone)
	# le tricératops, lunettes noires, cartes bien en main
	_at(Vector3(3.55, F, -3.7), Vector3(0, PI, 0), 0.8)
	_cyl(0.36, 0.42, 0.9, Vector3(-0.5, 0.45, 0), "5a3a22")
	_ball(0.28, Vector3(-0.5, 1.1, 0), bone)
	_limb(Vector3(-0.5, 1.15, 0), Vector3(-0.1, 2.0, 0), 0.09, bone)
	for i in range(4):
		var y := 1.35 + i * 0.17
		for z: float in [-0.28, 0.28]:
			_limb(Vector3(-0.42 + i * 0.08, y, 0), Vector3(-0.05 + i * 0.08, y - 0.14, z), 0.04, bone)
	_ball(0.78, Vector3(-0.28, 2.5, 0), bone, Vector3(0.28, 1, 0.95))
	_box(Vector3(0.9, 0.52, 0.46), Vector3(0.3, 2.25, 0), bone)
	_cone(0.2, 0.42, Vector3(0.9, 2.1, 0), bone, Vector3(0, 0, -PI / 2.0 - 0.3))
	for z: float in [-0.16, 0.16]:
		_cone(0.08, 0.75, Vector3(0.52, 2.78, z), bone, Vector3(0, 0, -0.9))
	_cone(0.07, 0.3, Vector3(0.72, 2.6, 0), bone, Vector3(0, 0, -0.3))
	_box(Vector3(0.36, 0.17, 0.52), Vector3(0.24, 2.36, 0), _dark)
	_limb(Vector3(-0.1, 1.9, 0.26), Vector3(0.35, 1.5, 0.3), 0.055, bone)
	_limb(Vector3(0.35, 1.5, 0.3), Vector3(0.82, 1.58, 0.3), 0.05, bone)
	for i in range(5):
		_box(Vector3(0.26, 0.4, 0.02), Vector3(0.92 + (i - 2) * 0.1, 1.86 - absf(i - 2) * 0.03, 0.3 + i * 0.012), _m("c8323a" if i % 2 == 0 else "e8dfd0", 0.25), Vector3(0, 0, (2 - i) * 0.22))
	# les cartes déjà tombées
	_at()
	for i in range(4):
		_box(Vector3(0.3, 0.02, 0.42), Vector3(-1.9 + i * 0.42, F + 0.02, -2.6 + sin(i * 3.0) * 0.3), _white, Vector3(0, i * 1.1, 0))
	_bake()
	# la tête du tyrannosaure
	_at(V0, V0, 0.8)
	_box(Vector3(0.95, 0.62, 0.5), Vector3(0.35, 0.2, 0), bone)
	_box(Vector3(0.75, 0.44, 0.44), Vector3(1.05, 0.12, 0), bone)
	_box(Vector3(1.3, 0.15, 0.4), Vector3(0.78, -0.42, 0), bone, Vector3(0, 0, -0.2))
	for z: float in [-0.26, 0.26]:
		_ball(0.14, Vector3(0.3, 0.3, z), _dark)
		_ball(0.05, Vector3(1.32, 0.24, z * 0.8), _dark)
	for i in range(6):
		_cone(0.055, 0.18, Vector3(0.4 + i * 0.19, -0.16, 0.2), _white, Vector3(PI, 0, 0))
		_cone(0.05, 0.15, Vector3(0.5 + i * 0.17, -0.3 - i * 0.035, 0.18), _white)
	var head := _bake(self, rex + Vector3(1.95, 3.0, 0) * 0.8)
	_sway(head, 0.07, 2.6)
	# ses tout petits bras, qui moulinent
	_at(V0, V0, 0.8)
	for z: float in [-0.22, 0.22]:
		_limb(Vector3(0, 0, z), Vector3(0.3, -0.12, z), 0.045, bone)
		_limb(Vector3(0.3, -0.12, z), Vector3(0.46, 0.02, z), 0.04, bone)
		_limb(Vector3(0.46, 0.02, z), Vector3(0.56, 0.08, z), 0.025, bone)
	var arms := _bake(self, rex + Vector3(1.38, 2.12, 0) * 0.8)
	_sway(arms, 0.45, 11.0)
	# la carte qui lui échappe, encore et encore
	for i in range(2):
		_box(Vector3(0.3, 0.42, 0.02), V0, _white)
		_box(Vector3(0.14, 0.2, 0.025), V0, _m("c8323a", 0.3))
		var card := _bake()
		var from := rex + Vector3(1.75, 2.0, 0.3) * 0.8
		_anims.append(func(t: float) -> void:
			var k := fposmod(t * 0.55 + i * 0.5, 1.0)
			card.position = from + Vector3(0.25 * sin(k * 9.0 + i), -k * 1.55, 0.2)
			card.rotation = Vector3(k * 7.0, i * 2.0, k * 5.0))
	_bubble("PUTAIN DE BRAS !", Vector3(-1.75, 1.42, -3.0), 0.36, 0.6)
	_anims.append(func(t: float) -> void: _gain[hanging] = 1.0 + sin(t * 1.3) * 0.08)
	_sound = "rimshot"


func _v_kevin_fossile() -> void:
	_room(_paint("roche", "8d7c66", "5a4d3e", 1.6), null, _paint("carreaux", "9a8f80", "6f6557", 1.2), "3a322a", 6.5)
	_frame("roche", "3b4a55", "5c7180")
	_lamp(Vector3(0, 1.6, -0.8), "fff0d8", 2.6)
	var flash := _lamp(Vector3(1.0, 1.6, -3.0), "dff4ff", 3.0, 6.0)
	var stone := _m("e2cda4", 0.16, 0.9)
	var crack := _m("6f5a40", 0.0, 0.95)
	# la dalle, fendue
	_gem(7, 2.35, Vector3(-0.45, F + 2.0, -4.3), _m("a88d68", 0.05, 0.95), Vector3(0, 0, 0.1), Vector3(1.0, 0.95, 0.2))
	_limb(Vector3(-2.1, 1.1, -3.85), Vector3(-1.5, 0.3, -3.8), 0.03, crack)
	_limb(Vector3(-1.5, 0.3, -3.8), Vector3(-1.9, -0.5, -3.82), 0.03, crack)
	_limb(Vector3(1.2, -0.9, -3.82), Vector3(0.8, -1.5, -3.85), 0.03, crack)
	# Kévin, pour l'éternité
	_at(Vector3(-0.5, F + 0.12, -3.72), Vector3(0, 0, -0.05), 1.55)
	_kevin(stone, stone, stone, stone, _m("b8a888", 0.05), crack)
	_ball(0.05, Vector3(-0.08, 1.1, 0.3), crack)
	_box(Vector3(0.2, 0.26, 0.03), Vector3(0.08, 1.05, 0.31), _m("f4f0e6", 0.3))
	_limb(Vector3(-0.1, 1.5, 0.27), Vector3(0.08, 1.18, 0.31), 0.015, crack)
	_limb(Vector3(0.2, 1.5, 0.27), Vector3(0.08, 1.18, 0.31), 0.015, crack)
	_text("STAGIAIRE", Vector3(0.08, 1.05, 0.33), 0.036, "b5302a")
	_at()
	# le cordon et la plaque du musée
	_post(Vector3(-3.0, F, -2.1))
	_post(Vector3(0.75, F, -2.1))
	_rope(Vector3(-3.0, F + 0.95, -2.1), Vector3(0.75, F + 0.95, -2.1), _m("b3262e", 0.15), 0.3)
	_box(Vector3(0.08, 1.3, 0.08), Vector3(2.35, F + 0.65, -2.4), "55585f")
	_sign("STAGIAIRE 2019\nNe pas nourrir.", Vector3(2.35, -0.45, -2.35), 0.4, "2a1c0a", _m("e0bb5c", 0.3, 0.4, 0.5), Vector3(-0.12, -0.12, 0), "6b4a1c")
	_bake()
	# le flash du téléphone, qui essaie encore
	_ball(0.1, V0, _m("ffffff", 3.0))
	var spark := _bake(self, Vector3(-0.5, F + 0.12, -3.72) + Vector3(0.93, 2.52, 0.42) * 1.55)
	_gain[flash] = 0.0
	_anims.append(func(t: float) -> void:
		var k := fposmod(t, 2.8)
		var burst := maxf(0.0, 1.0 - k * 6.0) + (maxf(0.0, 1.0 - _since * 2.0) if awake else 0.0)
		spark.scale = Vector3.ONE * (0.35 + burst * 2.2)
		_gain[flash] = burst)
	_sound = "phone"


# ---------------------------------------------------------------- égouts

func _v_metro() -> void:
	_room(_paint("carreaux", "ece9dc", "9aa3a3", 0.5), null, _paint("uni", "8b8d93", "6f7177"), "2c2f38", 6.5)
	_frame("briques", "4b5a45", "5d5340")
	_lamp(Vector3(0, 1.6, -0.9), "f2f6ff", 2.5)
	_sign("CHÂTELET-LES-CAILLOUX", Vector3(-1.3, 0.3, -6.3), 0.62, "ffffff", "1b3f94", V0, "ffffff")
	_box(Vector3(16.0, 0.03, 0.3), Vector3(0, F + 0.02, -1.9), _m("ffd23a", 0.4))
	# l'écran d'information
	_box(Vector3(3.7, 0.95, 0.2), Vector3(2.0, 1.32, -2.9), "16161c")
	for x: float in [0.6, 3.4]:
		_box(Vector3(0.06, 1.6, 0.06), Vector3(x, 2.5, -2.9), "55585f")
	# le banc
	_at(Vector3(-3.3, F, -5.4))
	_box(Vector3(2.6, 0.12, 0.7), Vector3(0, 0.65, 0), "2f6f8f")
	_box(Vector3(2.6, 0.6, 0.1), Vector3(0, 1.1, -0.3), "2f6f8f")
	for x: float in [-1.1, 1.1]:
		_box(Vector3(0.1, 0.65, 0.6), Vector3(x, 0.32, 0), "55585f")
	_at()
	_sign("GRÈVE : jour 4 380 000", Vector3(3.75, 0.3, -6.3), 0.26, "1d1528", _m("ffd23a", 0.3), Vector3(0, 0, -0.04))
	_bake()
	var screen := _text("Prochain train : JAMAIS\n(mouvement social)", Vector3(2.0, 1.32, -2.78), 0.3, "ffb52e")
	_anims.append(func(t: float) -> void: screen.modulate.a = 1.0 if fposmod(t, 2.2) > 0.25 else 0.25)
	# les voyageurs
	var crowd := [
		["9fb4bd", "e4f1f4", 0.62, Vector3(-2.5, F + 0.6, -2.9)], ["d86fa8", "ffc0dc", 0.68, Vector3(-0.7, F + 0.66, -3.6)],
		["5fb8d8", "c8f0ff", 0.55, Vector3(0.9, F + 0.53, -2.7)], ["6f9a45", "c9f08a", 0.78, Vector3(2.7, F + 0.76, -3.5)],
		["f0a04b", "ffe0a8", 0.45, Vector3(-3.5, F + 1.15, -5.3)],
	]
	for i in range(crowd.size()):
		var who: Array = crowd[i]
		var radius: float = who[2]
		_geode(11 + i * 3, radius, who[0], who[1], Vector2(0, -0.2) if i == 4 else Vector2.ZERO)
		if i == 0:
			_box(Vector3(0.6, 0.42, 0.16), Vector3(0.75, -0.38, 0.2), "6b4226")
			_box(Vector3(0.24, 0.1, 0.05), Vector3(0.75, -0.12, 0.2), "3a2414")
		elif i == 1:
			for k in range(7):
				_ball(radius * 0.11, Vector3((k - 3) * radius * 0.27, radius * (-0.7 + absf(k - 3) * 0.08), radius * 0.62), _m("ffe9f4", 0.5))
		elif i == 3:
			for x: float in [-0.27, 0.27]:
				_box(Vector3(0.38, 0.1, 0.08), Vector3(x, radius * 0.5, radius * 0.9), "33581f", Vector3(0, 0, -0.3 * signf(x)))
			_box(Vector3(1.25, 0.85, 0.03), Vector3(0, -0.55, 0.85), _m("efeadb", 0.25), Vector3(-0.35, 0, 0))
		var one := _bake(self, who[3])
		if i == 3:
			_text("20 CAILLOUTES", Vector3(0, -0.28, 0.98), 0.14, "1d1528", Vector3(-0.35, 0, 0), one)
			_text("Encore une grève", Vector3(0, -0.62, 0.86), 0.1, "1d1528", Vector3(-0.35, 0, 0), one)
		_turn(one, -0.95 if i != 4 else 0.3, 0.0 if i != 4 else 0.3)
		_sway(one, 0.04 + (i % 2) * 0.03, 2.2 + i * 0.7, i * 1.7)
		if i != 4:
			_hop(one)
	_sound = "blabla"


func _v_trone() -> void:
	_room(_paint("carreaux", "c6e6ec", "7fa9b3", 0.7), null, _paint("damier", "e9edf0", "4f6d7a", 0.9), "dfe9ec", 6.5)
	_frame("briques", "4b5a45", "5d5340")
	_lamp(Vector3(0, 0.6, -0.6), "f6fbff", 2.0)
	var china := _m("fbfbf6", 0.22, 0.15)
	var skin := _m("efb590", 0.12, 0.7)
	# le trône
	_cyl(1.15, 0.85, 2.1, Vector3(0, F + 1.05, -4.6), china)
	_cyl(1.0, 1.05, 0.2, Vector3(0, F + 0.1, -4.6), china)
	_ball(1.9, Vector3(0, F + 3.1, -4.4), china, Vector3(1, 0.62, 0.75))
	_box(Vector3(3.4, 3.0, 1.0), Vector3(0, F + 4.6, -5.8), china)
	# le papier, qui a bien vécu
	_cyl(0.3, 0.3, 0.5, Vector3(3.7, -0.2, -4.4), _white, Vector3(0, 0, PI / 2.0))
	_box(Vector3(0.44, 1.5, 0.03), Vector3(3.7, -1.0, -4.12), _white)
	_box(Vector3(0.44, 0.03, 0.9), Vector3(3.7, F + 0.03, -3.7), _white)
	# la balayette
	_cyl(0.2, 0.26, 0.5, Vector3(-3.6, F + 0.25, -4.6), china)
	_cyl(0.035, 0.035, 1.1, Vector3(-3.6, F + 0.9, -4.6), "3c7fb0")
	# le slip tendu entre les chevilles
	_box(Vector3(2.5, 0.55, 0.08), Vector3(0, F + 0.95, -2.95), _m("fdfdfd", 0.3))
	for i in range(6):
		_ball(0.1, Vector3(-0.95 + i * 0.38, F + 0.95 + (i % 2) * 0.14 - 0.07, -2.9), _m("ff4f7b", 0.5))
	_box(Vector3(2.5, 0.1, 0.1), Vector3(0, F + 1.25, -2.95), _m("3c7fb0", 0.2))
	# panneau jaune de sol mouillé
	_at(Vector3(-3.3, F, -2.4))
	_box(Vector3(1.45, 1.3, 0.06), Vector3(0, 0.68, 0), _m("ffd21f", 0.35), Vector3(-0.18, 0, 0))
	_box(Vector3(1.45, 1.3, 0.06), Vector3(0, 0.68, -0.26), _m("d9ae0a", 0.1), Vector3(0.18, 0, 0))
	_text("ENCORE\nOCCUPÉ", Vector3(0, 0.68, 0.045), 0.36, "1d1528", Vector3(-0.18, 0, 0))
	_at()
	_bake()
	# les deux jambes : mollet poilu, pantalon en accordéon, soulier
	var feet: Array[MeshInstance3D] = []
	for side: float in [-1.0, 1.0]:
		_cyl(0.5, 0.42, 3.6, Vector3(0, 2.6, -0.5), skin, Vector3(0.2, 0, 0))
		for i in range(9):
			_box(Vector3(0.025, 0.2, 0.025), Vector3(-0.3 + (i % 3) * 0.3, 1.5 + i * 0.22, 0.02 - i * 0.045), "5a3a22", Vector3(0, 0, sin(i * 4.0) * 0.5))
		for i in range(3):
			_ring(0.62 - i * 0.04, 0.2, Vector3(0, 0.62 + i * 0.26, -0.15), _m("3b5ea8", 0.1), Vector3(0.1 * (i - 1), 0, 0.12 * (1 - i) * side))
		_ball(0.62, Vector3(0, 0.3, 0.42), _m("5a3423", 0.05, 0.35), Vector3(0.95, 0.52, 1.7))
		_box(Vector3(1.2, 0.1, 2.15), Vector3(0, 0.05, 0.4), _m("2a1a14"))
		var foot := _bake(self, Vector3(side * 2.1, F, -3.2))
		foot.rotation.y = side * -0.18
		feet.append(foot)
	_anims.append(func(t: float) -> void: feet[0].rotation.x = -maxf(0.0, sin(t * 7.0)) * 0.09)
	# le journal
	_box(Vector3(4.6, 1.8, 0.04), V0, _m("d6d1c0", 0.06, 0.95))
	_box(Vector3(0.03, 1.8, 0.06), V0, "9a968c")
	for side: float in [-1.0, 1.0]:
		_ball(0.3, Vector3(side * 2.2, -0.5, 0.1), skin, Vector3(0.8, 1.2, 0.8))
		for i in range(4):
			_box(Vector3(1.7, 0.06, 0.02), Vector3(side * 1.15, -0.1 - i * 0.19, 0.03), "9a968c")
	var paper := _bake(self, Vector3(0, 1.15, -2.6))
	_text("LE CAILLOU DÉCHAÎNÉ", Vector3(0, 0.55, 0.04), 0.36, "1d1528", V0, paper)
	_text("« Ça sent le gaz », alerte un mineur", Vector3(0, 0.2, 0.04), 0.19, "1d1528", V0, paper)
	paper.rotation.x = -0.12
	_anims.append(func(t: float) -> void:
		paper.rotation.z = sin(t * 0.9) * 0.02
		paper.position.y = 1.15 + sin(t * 1.7) * 0.03 - (maxf(0.0, 1.0 - _since * 0.8) * 0.5 if awake else 0.0))
	_sound = "prout"
	_volume = 0.8


func _v_crocodile() -> void:
	_room(_paint("rayures", "d7a3a0", "ecd3ba", 0.8), null, _paint("planches", "9a6a40", "5a3a20", 0.7), "efe6d6", 6.5)
	_frame("briques", "4b5a45", "5d5340")
	_lamp(Vector3(-0.5, 1.5, -0.8), "ffe8c4", 2.0)
	var telly := _lamp(Vector3(2.0, -0.2, -2.8), "9fd0ff", 1.6, 7.0)
	var green := _m("4f9a3e", 0.14, 0.55)
	var belly := _m("cfe08a", 0.14, 0.6)
	var plaid := _m("a3323a", 0.15)
	# le tapis, le lampadaire, le cadre de Maman
	_cyl(2.6, 2.6, 0.04, Vector3(-0.2, F + 0.02, -3.5), _m("3f7f8f", 0.1))
	_cyl(1.9, 1.9, 0.05, Vector3(-0.2, F + 0.02, -3.5), _m("e8d9a8", 0.1))
	_cyl(0.04, 0.04, 3.0, Vector3(-3.6, F + 1.5, -4.8), "55585f")
	_cyl(0.3, 0.55, 0.7, Vector3(-3.6, F + 3.2, -4.8), _m("ffe2a0", 1.3))
	_box(Vector3(1.9, 1.6, 0.1), Vector3(1.3, 1.1, -6.35), _m("e2b84c", 0.2, 0.4, 0.5))
	_box(Vector3(1.6, 1.3, 0.1), Vector3(1.3, 1.1, -6.31), "efe6d6")
	_box(Vector3(0.75, 0.5, 0.12), Vector3(1.3, 0.92, -6.25), green)
	_ring(0.26, 0.04, Vector3(1.3, 1.2, -6.25), green, Vector3(PI / 2.0, 0, 0))
	_ball(0.06, Vector3(1.3, 1.0, -6.17), _m("e2b84c", 0.3, 0.4, 0.5))
	_text("MAMAN", Vector3(1.3, 0.12, -6.3), 0.26, "3a2414")
	# le fauteuil
	var seat := Vector3(-1.0, F, -3.7)
	_at(seat, Vector3(0, -0.35, 0))
	var velvet := _m("7b2d3b", 0.1)
	_box(Vector3(1.6, 0.6, 1.7), Vector3(0, 0.5, 0), velvet)
	_box(Vector3(0.4, 2.0, 1.7), Vector3(-0.75, 1.3, 0), velvet)
	for z: float in [-0.85, 0.85]:
		_box(Vector3(1.6, 0.5, 0.32), Vector3(0, 1.05, z), velvet)
	_box(Vector3(0.44, 0.5, 1.1), Vector3(-0.75, 2.15, 0), _m("f6f0e0", 0.2))
	# le corps, la queue, les pattes
	_pill(0.52, 1.7, Vector3(-0.1, 1.5, 0), green, Vector3(0, 0, 0.18))
	_ball(0.42, Vector3(0.18, 1.4, 0), belly, Vector3(0.8, 1.5, 0.95))
	var tail := [Vector3(-0.2, 0.8, 0.5), Vector3(0.2, 0.5, 1.1), Vector3(0.9, 0.22, 1.5), Vector3(1.7, 0.14, 1.55), Vector3(2.4, 0.1, 1.3)]
	for i in range(4):
		_limb(tail[i], tail[i + 1], 0.3 - i * 0.065, green)
	for z: float in [-0.3, 0.3]:
		_limb(Vector3(0.2, 0.95, z), Vector3(1.2, 0.85, z), 0.19, green)
		_limb(Vector3(1.2, 0.85, z), Vector3(1.9, 0.75, z), 0.16, green)
		_ball(0.3, Vector3(2.05, 0.82, z), plaid, Vector3(0.75, 1.15, 0.8))
		_ball(0.1, Vector3(2.22, 1.05, z), _m("f6e7c8", 0.3))
		_box(Vector3(0.06, 0.5, 0.4), Vector3(2.24, 0.8, z), _m("e8c9a0", 0.2))
	_limb(Vector3(0.1, 1.9, 0.5), Vector3(0.6, 1.4, 0.75), 0.13, green)
	_box(Vector3(0.45, 0.1, 0.16), Vector3(0.85, 1.36, 0.78), _dark)
	_ball(0.035, Vector3(1.0, 1.42, 0.78), _m("ff4a3a", 1.5))
	# le pouf
	_cyl(0.5, 0.55, 0.5, Vector3(2.0, 0.25, 0), _m("c99a3a", 0.1))
	_at()
	# la télé
	var set_at := Vector3(2.8, F, -3.0)
	_at(set_at, Vector3(0, -0.55, 0))
	_box(Vector3(1.4, 0.9, 1.0), Vector3(0, 0.45, 0), "6b4226")
	_box(Vector3(2.5, 1.7, 1.1), Vector3(0, 1.75, 0), "7a5230")
	_box(Vector3(2.1, 1.35, 0.1), Vector3(-0.1, 1.78, 0.52), _m("16284a", 0.5))
	for i in range(2):
		_ball(0.07, Vector3(1.08, 2.1 - i * 0.3, 0.56), _m("e2b84c", 0.2, 0.4, 0.5))
		_limb(Vector3(0, 2.6, 0), Vector3(-0.6 + i * 1.2, 3.5, 0), 0.02, "c8ccd4")
	_text("TÉLÉ-ACHAT\nSAC EN CROCO\n−50 %", Vector3(-0.1, 1.78, 0.59), 0.27, "ffe23a")
	_at()
	_bake()
	# la tête, toute en mâchoire
	_at(V0, Vector3(0, -0.35, 0))
	_ball(0.46, V0, green)
	_box(Vector3(1.5, 0.3, 0.6), Vector3(0.95, 0.02, 0), green)
	_ball(0.3, Vector3(1.7, 0.02, 0), green, Vector3(1, 0.5, 1))
	_box(Vector3(1.4, 0.14, 0.5), Vector3(0.9, -0.3, 0), belly, Vector3(0, 0, -0.1))
	for z: float in [-0.22, 0.22]:
		_ball(0.17, Vector3(0.12, 0.42, z), green)
		_ball(0.11, Vector3(0.2, 0.46, z * 1.15), _white)
		_ball(0.055, Vector3(0.29, 0.47, z * 1.2), _dark)
		_ball(0.05, Vector3(1.85, 0.16, z * 0.6), _dark)
		for i in range(7):
			_cone(0.05, 0.16, Vector3(0.45 + i * 0.2, -0.16, z * 1.25), _white, Vector3(PI, 0, 0))
	var head := _bake(self, seat + Basis.from_euler(Vector3(0, -0.35, 0)) * Vector3(0.3, 2.45, 0))
	_turn(head, 0.0, -0.8)
	_sway(head, 0.04, 1.1)
	_anims.append(func(t: float) -> void: _gain[telly] = 0.75 + 0.25 * sin(t * 13.0) * sin(t * 5.3))
	_sound = "munch"


# ---------------------------------------------------------------- fournaise

## Diablotin assis, fesses en y = 0, tourné vers +z.
func _imp(turban := false, towel := true, eyes := true) -> void:
	var red := _m("e03a2e", 0.25, 0.5)
	var horn := _m("f6e7c8", 0.2)
	_ball(0.5, Vector3(0, 0.55, 0), red, Vector3(1, 1.15, 0.9))
	_ball(0.4, Vector3(0, 1.35, 0.05), red)
	for side: float in [-1.0, 1.0]:
		_cone(0.09, 0.32, Vector3(side * 0.24, 1.78, 0), horn, Vector3(0, 0, -side * 0.35))
		_cone(0.1, 0.3, Vector3(side * 0.44, 1.4, 0), red, Vector3(0, 0, -side * 1.3))
		_limb(Vector3(side * 0.25, 0.25, 0.2), Vector3(side * 0.3, 0.2, 0.78), 0.13, red)
		_limb(Vector3(side * 0.3, 0.2, 0.78), Vector3(side * 0.3, -0.45, 0.82), 0.11, red)
	if eyes:
		_eyes(Vector3(0, 1.42, 0.33), 0.15, 0.11)
	_box(Vector3(0.32, 0.08, 0.05), Vector3(0, 1.17, 0.38), _white)
	_limb(Vector3(0, 0.2, -0.4), Vector3(0.6, 0.3, -0.5), 0.05, red)
	_limb(Vector3(0.6, 0.3, -0.5), Vector3(0.85, 0.8, -0.4), 0.05, red)
	_cone(0.12, 0.26, Vector3(0.87, 0.95, -0.4), red)
	if towel:
		_cyl(0.53, 0.5, 0.45, Vector3(0, 0.3, 0.02), _white)
	if turban:
		_ball(0.38, Vector3(0, 1.75, 0), _white, Vector3(1, 0.8, 1))
		_ball(0.17, Vector3(0, 2.05, 0), _white)


func _v_sauna() -> void:
	_room(_paint("planches", "dba05a", "7a4a20", 0.55), null, _paint("lattes", "c08748", "6b3f1a", 0.6), _paint("planches", "a8733a", "6b3f1a", 0.6), 5.8)
	_frame("roche", "5a2a22", "c2441e")
	_lamp(Vector3(-0.3, 1.4, -0.7), "ffdcb0", 2.3)
	var stove := _lamp(Vector3(3.0, -0.4, -2.2), "ff5a1e", 1.8, 6.0)
	var wood := _m("c98f50", 0.08)
	var shade := _m("8a5a2c", 0.05)
	_box(Vector3(12, 0.22, 1.3), Vector3(0, F + 0.85, -3.7), wood)
	_box(Vector3(12, 0.85, 0.1), Vector3(0, F + 0.42, -3.1), shade)
	_box(Vector3(12, 0.22, 1.2), Vector3(0, F + 1.75, -4.9), wood)
	_box(Vector3(12, 0.9, 0.1), Vector3(0, F + 1.3, -4.35), shade)
	_sign("SAUNA DU CE\nMaillot obligatoire (non).", Vector3(-2.45, 1.92, -5.7), 0.36, "fff3d6", "6b2a1a", V0, "e2b84c")
	# le thermomètre
	_box(Vector3(0.5, 1.6, 0.06), Vector3(3.5, 1.2, -5.72), _m("f6f0e0", 0.3))
	_box(Vector3(0.12, 1.25, 0.07), Vector3(3.5, 1.3, -5.7), _m("ff3a2a", 0.8))
	_ball(0.16, Vector3(3.5, 0.6, -5.68), _m("ff3a2a", 0.8))
	_sign("666 °C", Vector3(3.5, 0.02, -5.7), 0.36, "ff3a2a", "1d1528")
	# le poêle et ses pierres
	_at(Vector3(3.3, F, -2.5))
	_box(Vector3(1.1, 1.1, 1.0), Vector3(0, 0.55, 0), "2a2a30")
	_box(Vector3(0.7, 0.3, 0.06), Vector3(0, 0.45, 0.5), _m("ff7a2a", 1.6))
	for i in range(6):
		_gem(i + 2, 0.24, Vector3(-0.32 + (i % 3) * 0.32, 1.2 + (i / 3) * 0.14, -0.15 + (i / 3) * 0.3), _m("ff8a3a" if i % 2 == 0 else "6a3a2a", 1.2 if i % 2 == 0 else 0.1))
	_at()
	# le seau et sa louche
	_cyl(0.3, 0.24, 0.45, Vector3(-0.6, F + 1.2, -3.5), wood)
	_limb(Vector3(-0.6, F + 1.3, -3.5), Vector3(-0.2, F + 1.75, -3.4), 0.03, shade)
	# deux baigneurs tranquilles
	_at(Vector3(-2.6, F + 0.98, -3.55), V0, 1.25)
	_imp()
	for side: float in [-1.0, 1.0]:
		_limb(Vector3(side * 0.45, 0.95, 0), Vector3(side * 1.05, 1.0, -0.1), 0.1, _m("e03a2e", 0.25, 0.5))
	_at(Vector3(1.0, F + 1.88, -4.75), V0, 1.25)
	_imp(true, true, false)
	for side: float in [-1.0, 1.0]:
		_cyl(0.13, 0.13, 0.04, Vector3(side * 0.15, 1.42, 0.42), _m("9fe06a", 0.4), Vector3(PI / 2.0, 0, 0))
		_limb(Vector3(side * 0.45, 0.95, 0), Vector3(side * 0.7, 0.35, 0.3), 0.1, _m("e03a2e", 0.25, 0.5))
	_at()
	_bake()
	# le troisième, pudique jusqu'à ce qu'on le regarde
	var third := Vector3(1.7, F + 0.98, -3.5)
	_at(V0, V0, 1.25)
	_imp(false, false)
	_limb(Vector3(0.45, 0.95, 0), Vector3(1.0, 1.35, 0.3), 0.1, _m("e03a2e", 0.25, 0.5))
	_limb(Vector3(1.0, 1.35, 0.3), Vector3(1.45, 1.1, 0.5), 0.03, shade)
	_dome(0.14, Vector3(1.48, 1.0, 0.52), wood, Vector3.ONE, Vector3(PI, 0, 0))
	_limb(Vector3(-0.45, 0.95, 0), Vector3(-0.6, 0.4, 0.3), 0.1, _m("e03a2e", 0.25, 0.5))
	var imp := _bake(self, third)
	_sway(imp, 0.03, 1.8)
	_at(V0, V0, 1.25)
	_cyl(0.55, 0.52, 0.46, V0, _white)
	var towel := _bake(self, third + Vector3(0, 0.38, 0.03))
	_box(Vector3(0.8, 0.26, 0.05), V0, _dark)
	var bar := _bake(self, third + Vector3(0, 0.3, 0.72))
	_text("CENSURÉ", Vector3(0, 0, 0.03), 0.17, "ffffff", V0, bar)
	bar.visible = false
	_anims.append(func(t: float) -> void:
		var fall := clampf((_since - 0.5) * 2.2, 0.0, 1.0) if awake else 0.0
		towel.position.y = third.y + 0.38 - fall * fall * 0.98
		towel.scale.y = 1.0 - fall * 0.6
		bar.visible = fall >= 1.0
		_gain[stove] = 0.85 + 0.15 * sin(t * 9.0))
	_puffs(Vector3(3.3, F + 1.4, -2.5), _m(Color(1, 1, 1, 0.4)), 3, 2.2, 0.22)
	_sound = "slide_down"


func _v_barbecue() -> void:
	_room(_paint("roche", "7a2e24", "2e1512", 1.5, 0.3), null, _paint("roche", "4a2420", "1e0f0d", 1.2), "1a0c0a", 8.0)
	_frame("roche", "5a2a22", "c2441e")
	_lamp(Vector3(-0.5, 1.5, -0.8), "ffd9b0", 2.3)
	var ember := _lamp(Vector3(1.0, F + 0.7, -2.2), "ff6a1e", 2.2, 7.0)
	var lava := _paint("lave", "ffd23a", "e0381a", 0.07, 1.0)
	var skin := _m("f0a884", 0.14, 0.7)
	_box(Vector3(17, 0.08, 1.7), Vector3(0, F + 0.04, -2.5), lava)
	_box(Vector3(1.3, 9, 0.1), Vector3(-4.4, 1.0, -7.9), lava)
	for i in range(12):
		_gem(i + 1, 0.4, Vector3(-5.5 + i * 1.0, F + 0.05, -1.55 if i % 2 == 0 else -3.5), "3a1c18", Vector3(i, i * 2.0, 0))
	# la grille et les merguez
	_at(Vector3(1.25, F, -2.5))
	for x: float in [-1.25, 1.25]:
		for z: float in [-0.75, 0.75]:
			_gem(3, 0.34, Vector3(x, 0.3, z), "2a1614")
	_box(Vector3(2.8, 0.05, 1.5), Vector3(0, 0.64, 0), _m("3a3a40", 0.0, 0.4, 0.6))
	for i in range(10):
		_box(Vector3(0.04, 0.04, 1.5), Vector3(-1.3 + i * 0.29, 0.68, 0), _m("8f979f", 0.1, 0.4, 0.6))
	for i in range(6):
		_limb(Vector3(-1.05 + i * 0.38, 0.8, -0.4), Vector3(-1.05 + i * 0.38, 0.8, 0.45), 0.1, _m("a8321e" if i % 2 == 0 else "d1783a", 0.3, 0.5))
	_at()
	# la glacière et le parasol
	_at(Vector3(3.4, F, -4.6))
	_box(Vector3(1.5, 0.8, 0.9), Vector3(0, 0.4, 0), _m("2f7fd0", 0.15))
	_box(Vector3(1.56, 0.2, 0.96), Vector3(0, 0.9, 0), _m("f4f4f0", 0.2))
	_text("BIÈRES", Vector3(0, 0.42, 0.47), 0.34, "ffffff")
	_cyl(0.04, 0.04, 3.9, Vector3(0.9, 1.95, -0.6), "c8ccd4")
	_cone(2.1, 0.75, Vector3(0.9, 3.9, -0.6), _m("f4f4f0", 0.2))
	for i in range(4):
		_box(Vector3(0.5, 0.76, 0.5), Vector3(0.9 + cos(i * PI / 2.0 + 0.4) * 1.3, 3.72, -0.6 + sin(i * PI / 2.0 + 0.4) * 1.3), _m("e04040", 0.2), Vector3(0, -i * PI / 2.0 - 0.4, -0.34))
	_at()
	_sign("1 ÂME\nLA MERGUEZ", Vector3(3.05, -0.3, -3.6), 0.3, "fff3d6", "6b2a1a", Vector3(0, -0.3, 0.05))
	# Tonton Merguez
	var uncle := Vector3(-1.8, F, -3.9)
	_at(uncle)
	for side: float in [-1.0, 1.0]:
		_limb(Vector3(side * 0.42, 1.1, 0), Vector3(side * 0.47, 0.3, 0), 0.2, skin)
		_cyl(0.22, 0.22, 0.42, Vector3(side * 0.47, 0.32, 0), _white)
		_box(Vector3(0.48, 0.1, 0.85), Vector3(side * 0.47, 0.05, 0.12), "6b4226")
		_ball(0.07, Vector3(side * 0.18, 3.33, 0.46), _dark)
		_ball(0.2, Vector3(side * 0.2, 3.02, 0.44), _m("2a1a14", 0.0, 0.5), Vector3(1.5, 0.55, 0.6), Vector3(0, 0, -side * 0.3))
	_cyl(0.88, 0.82, 0.62, Vector3(0, 1.25, 0), "2f6fb0")
	_ball(1.0, Vector3(0, 2.0, 0), _m("f4f4f0", 0.12), Vector3(1, 1.05, 0.9))
	_box(Vector3(1.55, 1.75, 0.08), Vector3(0, 1.82, 0.88), _m("fdfdfd", 0.3), Vector3(-0.06, 0, 0))
	_limb(Vector3(-0.7, 2.65, 0.85), Vector3(-0.3, 3.0, 0.3), 0.04, _white)
	_limb(Vector3(0.7, 2.65, 0.85), Vector3(0.3, 3.0, 0.3), 0.04, _white)
	_text("C'EST MOI\nLE CHEF", Vector3(0, 1.9, 0.94), 0.36, "c8323a", Vector3(-0.06, 0, 0))
	_ball(0.5, Vector3(0, 3.22, 0.05), skin)
	_ball(0.15, Vector3(0, 3.18, 0.52), "e58a6a")
	_dome(0.52, Vector3(0, 3.48, 0.05), _m("ffd23a", 0.25))
	_cyl(0.72, 0.8, 0.07, Vector3(0, 3.48, 0.05), _m("ffd23a", 0.25))
	_limb(Vector3(-0.95, 2.5, 0), Vector3(-1.35, 1.8, 0.3), 0.2, skin)
	_cyl(0.14, 0.14, 0.4, Vector3(-1.42, 1.7, 0.5), _m("3fae5a", 0.3, 0.3, 0.4))
	_at()
	_bake()
	# le bras qui manie la fourchette
	_limb(V0, Vector3(0.55, -0.45, 0.4), 0.2, skin)
	_limb(Vector3(0.55, -0.45, 0.4), Vector3(1.05, -0.35, 0.85), 0.17, skin)
	_limb(Vector3(1.05, -0.35, 0.85), Vector3(2.0, -0.75, 1.25), 0.03, "c8ccd4")
	_limb(Vector3(1.95, -0.85, 1.05), Vector3(2.1, -0.75, 1.5), 0.09, _m("a8321e", 0.3, 0.5))
	var arm := _bake(self, uncle + Vector3(0.95, 2.5, 0))
	_anims.append(func(t: float) -> void:
		var hello := sin(clampf(_since / 1.6, 0.0, 1.0) * PI) if awake else 0.0
		arm.rotation.z = sin(t * 1.7) * 0.1 + hello * 0.9
		_gain[ember] = 0.85 + 0.15 * sin(t * 7.0))
	# la merguez qui saute
	_limb(Vector3(0, 0, -0.4), Vector3(0, 0, 0.45), 0.1, _m("a8321e", 0.3, 0.5))
	var sausage := _bake(self, Vector3(2.6, F + 0.8, -2.5))
	_anims.append(func(t: float) -> void:
		var k := fposmod(t * 0.6, 1.0)
		sausage.position.y = F + 0.8 + sin(minf(k * 2.5, 1.0) * PI) * 0.9
		sausage.rotation.z = minf(k * 2.5, 1.0) * TAU)
	_puffs(Vector3(1.2, F + 1.0, -2.5), _m(Color(0.75, 0.72, 0.7, 0.35)), 3, 2.4, 0.22)
	_sound = "burp"


func _v_enfer_admin() -> void:
	_room(_paint("uni", "d2c296", "8f7a55"), null, _paint("damier", "7a2e2a", "4a1a18", 1.0), "d9d0b8", 9.0)
	_frame("roche", "5a2a22", "c2441e")
	_lamp(Vector3(0, 1.6, -0.8), "ffe9c8", 2.5)
	_lamp(Vector3(-1.5, 0.6, -2.4), "ff3a2a", 0.9, 5.0)
	var wood := _m("5a4a34")
	# le guichet
	_at(Vector3(2.75, F, -2.9), Vector3(0, -0.3, 0))
	_box(Vector3(2.7, 1.15, 0.9), Vector3(0, 0.57, 0), "8a7a58")
	_box(Vector3(2.9, 0.1, 1.1), Vector3(0, 1.18, 0), wood)
	_box(Vector3(2.7, 1.8, 0.12), Vector3(0, 2.15, -0.2), _m("8f979f", 0.1, 0.4, 0.5))
	for i in range(8):
		_box(Vector3(2.7, 0.04, 0.14), Vector3(0, 1.35 + i * 0.22, -0.19), "5c636b")
	for x: float in [-1.4, 1.4]:
		_box(Vector3(0.14, 2.0, 0.3), Vector3(x, 2.2, -0.15), wood)
	_box(Vector3(3.0, 0.3, 0.4), Vector3(0, 3.3, -0.15), wood)
	_sign("GUICHET FERMÉ", Vector3(0, 2.5, -0.08), 0.4, "ffffff", "b3262e", Vector3(0, 0, -0.05))
	_sign("Retour dans 5 minutes\n(depuis l'an 1347)", Vector3(0, 1.72, -0.08), 0.2, "1d1528", "fff3d6", Vector3(0, 0, 0.04))
	_at()
	# l'afficheur
	_box(Vector3(4.2, 1.75, 0.2), Vector3(-1.5, 1.05, -3.2), "16161c")
	for x: float in [-3.0, 0.0]:
		_box(Vector3(0.06, 2.0, 0.06), Vector3(x, 2.9, -3.2), "55585f")
	_text("VOTRE TICKET", Vector3(-1.5, 1.66, -3.08), 0.24, "c8ccd4")
	_text("N° 6 666 666", Vector3(-1.5, 1.14, -3.08), 0.56, "ff3a2a")
	var called := _text("ON APPELLE LE N° 3", Vector3(-1.5, 0.5, -3.08), 0.3, "ffb52e")
	_sign("LA FILE CONTINUE  →", Vector3(2.9, 2.6, -8.9), 0.5, "fff3d6", "6b2a1a")
	# la file : un serpentin qui se perd au fond
	var corners: Array[Vector2] = [Vector2(1.1, -2.7), Vector2(-3.7, -2.7), Vector2(-3.7, -4.1), Vector2(4.0, -4.1), Vector2(4.0, -5.5), Vector2(-4.8, -5.5), Vector2(-4.8, -6.9), Vector2(5.3, -6.9), Vector2(5.3, -8.3), Vector2(-6.0, -8.3)]
	var spots: Array[Vector2] = []
	for i in range(corners.size() - 1):
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[i + 1]
		var steps := maxi(1, roundi(a.distance_to(b) / 0.85))
		for k in range(steps):
			spots.append(a.lerp(b, float(k) / steps))
		if i % 2 == 0 and i < 7:
			var z := (a.y + corners[i + 2].y) * 0.5
			for x: float in [minf(a.x, b.x) + 0.6, maxf(a.x, b.x) - 0.6]:
				_post(Vector3(x, F, z))
			_limb(Vector3(minf(a.x, b.x) + 0.6, F + 0.95, z), Vector3(maxf(a.x, b.x) - 0.6, F + 0.95, z), 0.035, _m("b3262e", 0.15))
	var souls := ["cfd8e8", "b8c4d8", "e0d8c8", "c8d8c8"]
	for i in range(spots.size() - 1, -1, -1):
		if i == 2:
			_bake() # tout le fond d'abord ; les trois premiers de la file bougent à part
		var ghost := _m(souls[i % 4], 0.2, 0.6)
		var tall := 0.9 + fposmod(i * 0.37, 0.3)
		_at(Vector3(spots[i].x, F, spots[i].y) if i >= 3 else V0, V0, tall)
		_pill(0.26, 1.2, Vector3(0, 0.6, 0), ghost)
		_ball(0.25, Vector3(0, 1.4, 0), ghost)
		for side: float in [-1.0, 1.0]:
			_ball(0.045, Vector3(side * 0.09, 1.42, 0.22), _dark, Vector3(1, 1.5, 1))
		_box(Vector3(0.14, 0.2, 0.02), Vector3(0.22, 0.85, 0.24), _white, Vector3(0, 0, 0.3))
		if i < 3:
			var one := _bake(self, Vector3(spots[i].x, F, spots[i].y))
			_sway(one, 0.06, 1.3 + i * 0.4, i * 2.0)
			_hop(one)
	_at()
	_on_wake.append(func() -> void: called.text = "ON APPELLE LE N° 4")
	_anims.append(func(t: float) -> void: called.modulate.a = 1.0 if not awake or _since > 2.0 or fposmod(t, 0.3) > 0.12 else 0.2)
	_sound = "ding"


# ---------------------------------------------------------------- glace

## Pingouin de bureau, pieds en y = 0, 1,5 de haut.
func _penguin(tie: Variant = "c8323a", flippers := true) -> void:
	var black := _m("262a34", 0.06, 0.5)
	var orange := _m("ff9a2a", 0.4)
	_pill(0.42, 1.45, Vector3(0, 0.75, 0), black)
	_ball(0.34, Vector3(0, 0.66, 0.16), _white, Vector3(1, 1.35, 0.75))
	_eyes(Vector3(0, 1.2, 0.33), 0.14, 0.09)
	_cone(0.1, 0.3, Vector3(0, 1.07, 0.5), orange, Vector3(PI / 2.0, 0, 0))
	for side: float in [-1.0, 1.0]:
		_ball(0.17, Vector3(side * 0.2, 0.05, 0.2), orange, Vector3(1, 0.4, 1.6))
		if flippers:
			_ball(0.13, Vector3(side * 0.47, 0.75, 0), black, Vector3(0.5, 2.6, 1), Vector3(0, 0, side * 0.2))
	if tie != null:
		_box(Vector3(0.13, 0.12, 0.05), Vector3(0, 0.92, 0.42), tie)
		_box(Vector3(0.11, 0.42, 0.04), Vector3(0, 0.66, 0.45), tie, Vector3(-0.12, 0, 0))


func _v_mammouth() -> void:
	_room(_paint("roche", "b4e2f2", "5a9fc4", 1.6, 0.35), null, _paint("uni", "e8f6fb", "bfe3f2", 1.0, 0.3), "7fbfe0", 7.5)
	_frame("glace", "7fc4e6", "d8f3ff")
	_lamp(Vector3(0, 1.6, -0.8), "eef8ff", 2.6)
	_lamp(Vector3(2.5, 0, -1.6), "ffffff", 0.8, 6.0)
	var fur := _m("8f5c34", 0.14, 0.9)
	var deep := _m("6b4226", 0.1, 0.9)
	var ivory := _m("fff6dc", 0.35, 0.4)
	var beast := Vector3(-1.45, F, -3.9)
	_at(beast, V0, 0.86)
	_ball(1.35, Vector3(0, 2.05, 0), fur, Vector3(1.3, 1.0, 0.85))
	_ball(0.6, Vector3(-0.3, 3.05, 0), deep, Vector3(1.4, 0.6, 0.8))
	_ball(0.9, Vector3(1.75, 2.75, 0), fur, Vector3(0.95, 1.1, 0.85))
	_ball(0.4, Vector3(1.7, 3.62, 0), deep, Vector3(1, 0.7, 0.9))
	_ball(0.45, Vector3(1.3, 2.9, 0.62), deep, Vector3(0.5, 1.0, 0.4))
	var steps := [Vector3(-1.1, 0.25, 0.35), Vector3(-0.5, -0.2, -0.35), Vector3(0.6, 0.25, -0.35), Vector3(1.15, -0.2, 0.35)]
	for step: Vector3 in steps:
		_limb(Vector3(step.x, 1.4, step.z), Vector3(step.x + step.y, 0.32, step.z), 0.36, fur)
		_cyl(0.4, 0.42, 0.24, Vector3(step.x + step.y, 0.12, step.z), deep)
	var trunk := [Vector3(2.45, 2.5, 0.1), Vector3(2.95, 2.0, 0.2), Vector3(3.12, 1.55, 0.25), Vector3(3.45, 1.5, 0.3)]
	for i in range(3):
		_limb(trunk[i], trunk[i + 1], 0.3 - i * 0.06, fur)
	for z: float in [-0.42, 0.45]:
		var tusk := [Vector3(2.2, 2.2, z), Vector3(2.75, 1.75, z * 1.2), Vector3(3.3, 1.8, z * 1.3), Vector3(3.62, 2.2, z * 1.3), Vector3(3.66, 2.6, z * 1.2)]
		for i in range(4):
			_limb(tusk[i], tusk[i + 1], 0.14 - i * 0.025, ivory)
	_ball(0.16, Vector3(2.28, 2.98, 0.52), _white)
	_limb(Vector3(-1.75, 2.3, 0), Vector3(-2.1, 1.7, 0), 0.07, deep)
	# le caddie
	var wire := _m("d0d4dc", 0.3, 0.3, 0.6)
	_at(Vector3(3.0, F, -3.5))
	_box(Vector3(1.6, 0.06, 1.0), Vector3(0, 0.75, 0), wire)
	for x: float in [-0.8, 0.8]:
		for z: float in [-0.5, 0.5]:
			_limb(Vector3(x * 0.9, 0.75, z * 0.9), Vector3(x, 1.65, z), 0.035, wire)
			_limb(Vector3(x * 0.8, 0.2, z * 0.8), Vector3(x * 0.9, 0.75, z * 0.9), 0.03, wire)
			_ball(0.14, Vector3(x * 0.8, 0.14, z * 0.8), _dark)
		_limb(Vector3(x, 1.65, -0.5), Vector3(x, 1.65, 0.5), 0.035, wire)
	for z: float in [-0.5, 0.5]:
		for y: float in [1.05, 1.35, 1.65]:
			_limb(Vector3(-0.8, y, z), Vector3(0.8, y, z), 0.03, wire)
		for i in range(7):
			_limb(Vector3(-0.75 + i * 0.25, 0.75, z * 0.9), Vector3(-0.8 + i * 0.267, 1.65, z), 0.02, wire)
		_limb(Vector3(-0.8, 1.65, z), Vector3(-1.1, 1.85, z), 0.035, wire)
	_limb(Vector3(-1.1, 1.85, -0.5), Vector3(-1.1, 1.85, 0.5), 0.06, _m("e04040", 0.3))
	_box(Vector3(1.1, 0.14, 0.9), Vector3(0.1, 1.82, 0), _m("e04040", 0.25), Vector3(0, 0, 0.12))
	_box(Vector3(0.6, 0.75, 0.3), Vector3(-0.4, 1.3, 0.2), _m("3fae5a", 0.25))
	_box(Vector3(0.75, 0.45, 0.5), Vector3(0.35, 1.05, 0.1), _m("3c6ee0", 0.25))
	_cyl(0.26, 0.22, 0.42, Vector3(0.5, 2.1, -0.1), _m("ff9ad5", 0.3))
	_ball(0.3, Vector3(-0.3, 2.15, -0.1), _m("9fb4bd", 0.2, 0.3), Vector3(1.8, 0.55, 0.3), Vector3(0, 0, 0.9))
	_cone(0.2, 0.3, Vector3(-0.62, 2.62, -0.1), _m("9fb4bd", 0.2, 0.3), Vector3(0, 0, 0.9 + PI))
	_text("PIZZA", Vector3(0.1, 1.83, 0.47), 0.13, "ffffff", Vector3(0, 0, 0.12))
	_text("PETITS\nPOIS", Vector3(-0.4, 1.3, 0.36), 0.15, "ffffff")
	_text("POISSON\nCARRÉ", Vector3(0.35, 1.05, 0.36), 0.13, "ffffff")
	_at()
	# l'enseigne du rayon
	for x: float in [-1.8, 2.2]:
		_limb(Vector3(x, 1.85, -1.9), Vector3(x, 3.2, -1.9), 0.02, "c8ccd4")
	_sign("RAYON SURGELÉS", Vector3(0.2, 1.52, -1.9), 0.48, "ffffff", "1c6fb5", V0, "ffffff")
	_sign("PÉRIMÉ DEPUIS\n12 000 ANS", Vector3(-2.7, -1.1, -2.32), 0.28, "b3262e", _m("ffe23a", 0.35), Vector3(0, 0, 0.12))
	_bake()
	# le bloc de glace, givré sur le dessus
	var ice := _m(Color(0.72, 0.9, 1.0, 0.2), 0.2, 0.05)
	_box(Vector3(7.6, 3.85, 2.5), Vector3(0.55, F + 1.95, -3.75), ice)
	_box(Vector3(7.7, 0.18, 2.6), Vector3(0.55, F + 3.95, -3.75), _m("f4fbff", 0.4))
	for i in range(8):
		var long := 0.3 + fposmod(i * 0.37, 0.4)
		_cone(0.1, long, Vector3(-2.9 + i * 0.98, F + 3.86 - long * 0.5, -2.52), _m("d8f3ff", 0.4, 0.15), Vector3(PI, 0, 0))
	_bake()
	# l'œil, lui, bouge encore
	_ball(0.09, V0, _dark)
	var pupil := _bake(self, beast + Vector3(2.36, 2.98, 0.66) * 0.86)
	var rest := pupil.position
	_anims.append(func(t: float) -> void:
		var look := Vector2(0.03, 0.02) if awake and _since < 2.5 else Vector2(sin(t * 0.9) * 0.05, cos(t * 0.6) * 0.025)
		pupil.position = rest + Vector3(look.x, look.y, 0)
		pupil.scale = Vector3.ONE * (1.0 if fposmod(t, 3.1) > 0.12 else 0.1))
	_sound = "ding"


func _v_pingouins() -> void:
	_room(_paint("uni", "d4eef8", "8fc4dc"), null, _paint("carreaux", "7594ae", "5a7790", 1.0), "eef8fc", 6.5)
	_frame("glace", "7fc4e6", "d8f3ff")
	_lamp(Vector3(0, 1.6, -0.8), "f2faff", 2.6)
	# le tableau et sa courbe qui dégringole
	_box(Vector3(5.5, 3.1, 0.1), Vector3(-1.3, 0.75, -6.4), "55585f")
	_box(Vector3(5.2, 2.8, 0.1), Vector3(-1.3, 0.75, -6.36), _m("f8fbfc", 0.35))
	_text("SYNERGIES BANQUISE T3", Vector3(-1.3, 1.78, -6.28), 0.46, "1c3f94")
	var heights := [1.5, 1.1, 0.6, 0.18]
	for i in range(4):
		_box(Vector3(0.55, heights[i], 0.06), Vector3(-3.3 + i * 0.85, -0.4 + heights[i] * 0.5, -6.3), _m("3fa0e0", 0.3))
	_limb(Vector3(-3.5, 1.35, -6.24), Vector3(-0.75, 0.0, -6.24), 0.05, _m("e03a2e", 0.5))
	_cone(0.16, 0.34, Vector3(-0.6, -0.08, -6.24), _m("e03a2e", 0.5), Vector3(0, 0, -PI / 2.0 - 0.46))
	_text("(ça fond)", Vector3(0.35, 0.75, -6.28), 0.34, "e03a2e")
	_sign("ENSEMBLE, GLISSONS\nVERS L'EXCELLENCE", Vector3(3.6, 1.55, -6.38), 0.26, "ffffff", "1c6fb5")
	# la fontaine à glaçons
	_at(Vector3(4.3, F, -5.4))
	_box(Vector3(0.8, 1.5, 0.8), Vector3(0, 0.75, 0), "e8eef2")
	_cyl(0.36, 0.36, 0.9, Vector3(0, 1.95, 0), _m(Color(0.6, 0.85, 1.0, 0.5), 0.3, 0.1))
	_at()
	# deux bureaux
	for side: float in [-1.0, 1.0]:
		_box(Vector3(1.5, 0.1, 1.2), Vector3(side * 2.35, F + 1.0, -2.8), "d2ad7c")
		for z: float in [-0.5, 0.5]:
			_box(Vector3(0.1, 1.0, 0.1), Vector3(side * 1.75, F + 0.5, -2.8 + z), "8f979f")
		_box(Vector3(0.7, 0.05, 0.5), Vector3(side * 2.3, F + 1.08, -2.8), "8f979f")
		_box(Vector3(0.05, 0.5, 0.7), Vector3(side * 1.98, F + 1.3, -2.8), _m("bfe4ff", 0.8), Vector3(0, 0, side * -0.25))
	_mug(Vector3(-2.2, F + 1.2, -2.35), _m("e03a2e", 0.2))
	_bake()
	# l'orateur et sa baguette
	_at(V0, V0, 1.5)
	_penguin("c8323a", false)
	_ball(0.13, Vector3(0.47, 0.75, 0), _m("262a34", 0.06, 0.5), Vector3(0.5, 2.6, 1), Vector3(0, 0, 0.2))
	var speaker := _bake(self, Vector3(2.55, F, -5.0))
	_turn(speaker, -0.5, 0.0)
	_at(V0, V0, 1.5)
	_ball(0.13, Vector3(-0.1, -0.3, 0), _m("262a34", 0.06, 0.5), Vector3(0.5, 2.6, 1))
	_limb(Vector3(-0.1, -0.55, 0.05), Vector3(-0.1, -1.6, 0.05), 0.02, "6b4226")
	var wing := _bake(speaker, Vector3(-0.66, 1.5, 0.05))
	_anims.append(func(t: float) -> void: wing.rotation.z = -1.95 + sin(t * 2.2) * 0.18)
	# le bosseur, le dormeur, celui qui prend sa pause
	_at(V0, V0, 1.3)
	_penguin("3c6ee0")
	var keen := _bake(self, Vector3(-3.5, F, -2.8))
	_turn(keen, 1.35, 0.5)
	_sway(keen, 0.05, 3.0, 0.0, 0)
	_at(V0, V0, 1.3)
	_penguin("3fae5a")
	var sleeper := _bake(self, Vector3(3.55, F, -2.8))
	sleeper.rotation = Vector3(0.95, -1.45, 0)
	_anims.append(func(t: float) -> void: sleeper.scale = Vector3.ONE * (1.0 + sin(t * 1.4) * 0.025))
	var snore := _text("Zzz", Vector3(2.6, 0.2, -2.6), 0.4, "1c3f94")
	_anims.append(func(t: float) -> void:
		var k := fposmod(t * 0.4, 1.0)
		snore.position = Vector3(2.6 - k * 0.5, 0.05 + k * 0.9, -2.6)
		snore.modulate.a = 1.0 - k)
	_at(V0, V0, 1.3)
	_penguin("e0a020")
	_mug(Vector3(0.52, 0.8, 0.3), _white)
	var idler := _bake(self, Vector3(3.35, F, -5.1))
	_turn(idler, -0.9, -0.2)
	_sway(idler, 0.04, 1.6, 1.0)
	_sound = "blabla"


func _v_pere_noel() -> void:
	var night := _paint("etoiles", "101a3c", "35589a", 1.0, 0.5)
	_room(night, null, _paint("uni", "f4fbff", "d2e8f6", 1.0, 0.35), night, 8.5)
	_frame("glace", "7fc4e6", "d8f3ff")
	_lamp(Vector3(0, 1.6, -0.8), "eaf4ff", 2.5)
	var fire := _lamp(Vector3(3.0, F + 1.7, -2.1), "ff8a2a", 2.0, 6.0)
	var red := _m("d8302c", 0.2, 0.6)
	var gold := _m("e2b84c", 0.25, 0.4, 0.5)
	var snow := _m("f4fbff", 0.35)
	var skin := _m("f2b896", 0.15, 0.7)
	_ball(2.6, Vector3(-4.5, F - 1.3, -6.8), snow, Vector3(1.6, 0.8, 1))
	_ball(2.2, Vector3(4.6, F - 1.2, -7.0), snow, Vector3(1.6, 0.8, 1))
	for i in range(3):
		var tree := Vector3(-4.6 + i * 2.1, F, -7.6 + (i % 2) * 0.5)
		_cyl(0.12, 0.12, 0.6, tree + Vector3(0, 0.3, 0), "6b4226")
		_cone(0.8, 1.5, tree + Vector3(0, 1.25, 0), _m("2f6f4a", 0.15))
		_cone(0.55, 1.1, tree + Vector3(0, 2.1, 0), _m("2f6f4a", 0.15))
		_cone(0.25, 0.4, tree + Vector3(0, 2.5, 0), snow)
	# le traîneau, son sac et ses cadeaux
	_at(Vector3(2.65, F, -4.8))
	_box(Vector3(2.7, 0.95, 1.3), Vector3(0, 0.95, 0), red)
	_ball(0.68, Vector3(1.35, 1.15, 0), red, Vector3(0.8, 1.3, 1.0))
	_box(Vector3(0.3, 1.6, 1.3), Vector3(-1.3, 1.4, 0), red)
	_box(Vector3(2.8, 0.1, 1.36), Vector3(0, 1.45, 0), gold)
	for z: float in [-0.55, 0.55]:
		_limb(Vector3(-1.6, 0.1, z), Vector3(1.7, 0.1, z), 0.06, gold)
		_limb(Vector3(1.7, 0.1, z), Vector3(2.1, 0.65, z), 0.06, gold)
		for x: float in [-1.0, 1.0]:
			_limb(Vector3(x, 0.1, z), Vector3(x, 0.5, z), 0.04, gold)
	_ball(0.8, Vector3(-0.45, 1.95, 0), "8a5a3c", Vector3(1, 1.1, 0.9))
	_box(Vector3(0.6, 0.6, 0.6), Vector3(0.55, 1.8, 0.1), _m("3fae5a", 0.25), Vector3(0, 0.4, 0.1))
	_box(Vector3(0.62, 0.12, 0.62), Vector3(0.55, 1.8, 0.1), gold, Vector3(0, 0.4, 0.1))
	_box(Vector3(0.45, 0.45, 0.45), Vector3(1.05, 1.7, -0.1), _m("3c6ee0", 0.25), Vector3(0, -0.3, -0.15))
	_text("35 H OU RIEN", Vector3(0, 0.95, 0.67), 0.32, "fff3d6")
	_at()
	# le Père Noël, bras croisés
	var santa := Vector3(-2.0, F, -3.4)
	_at(santa)
	for side: float in [-1.0, 1.0]:
		_ball(0.24, Vector3(side * 0.3, 0.15, 0.1), _dark, Vector3(1, 0.65, 1.5))
		_pill(0.2, 0.7, Vector3(side * 0.28, 0.5, 0), red)
		_ball(0.09, Vector3(side * 0.15, 2.52, 0.4), _white)
		_box(Vector3(0.26, 0.08, 0.06), Vector3(side * 0.16, 2.67, 0.42), _white, Vector3(0, 0, side * -0.45))
		_ball(0.2, Vector3(side * 0.17, 2.3, 0.44), _white, Vector3(1.3, 0.6, 0.6))
		_limb(Vector3(side * 0.75, 1.75, 0.15), Vector3(side * -0.35, 1.48, 0.78), 0.17, red)
		_ball(0.2, Vector3(side * -0.38, 1.47, 0.8), _white)
	_ball(0.8, Vector3(0, 1.35, 0), red, Vector3(1, 1.05, 0.9))
	_cyl(0.8, 0.8, 0.18, Vector3(0, 1.0, 0), _dark)
	_box(Vector3(0.3, 0.26, 0.06), Vector3(0, 1.0, 0.72), gold)
	_ball(0.42, Vector3(0, 2.4, 0.05), skin)
	_ball(0.5, Vector3(0, 2.06, 0.25), _white, Vector3(1, 1.1, 0.7))
	_ball(0.09, Vector3(0, 2.42, 0.47), "e58a6a")
	_cyl(0.45, 0.45, 0.17, Vector3(0, 2.76, 0.02), _white)
	_cone(0.42, 0.95, Vector3(0.12, 3.25, 0), red, Vector3(0, 0, -0.35))
	_ball(0.15, Vector3(0.32, 3.72, 0), _white)
	_at()
	# le piquet de grève
	_box(Vector3(0.1, 2.8, 0.1), Vector3(0.75, F + 1.4, -2.75), "8a5a3c")
	_sign("EN GRÈVE\nDEPUIS 1987", Vector3(0.75, 0.42, -2.68), 0.48, "c8201c", _m("fffdf4", 0.35), Vector3(0, 0, -0.05), "8a5a3c")
	# le brasero
	_cyl(0.46, 0.42, 1.1, Vector3(3.0, F + 0.55, -2.3), "5a4a42")
	for i in range(5):
		_ball(0.06, Vector3(3.0 + cos(i * 1.2 - 2.4) * 0.44, F + 0.5 + (i % 2) * 0.25, -2.3 + sin(i * 1.2 + 0.7) * 0.44), _m("ff8a2a", 2.0))
	_bake()
	# le glaçon
	_box(Vector3(2.6, 4.05, 2.0), santa + Vector3(0, 1.98, 0), _m(Color(0.72, 0.9, 1.0, 0.22), 0.2, 0.05))
	_box(Vector3(2.7, 0.18, 2.1), santa + Vector3(0, 4.08, 0), snow)
	for i in range(4):
		_cone(0.1, 0.4 + (i % 2) * 0.25, santa + Vector3(-0.95 + i * 0.63, 3.75 - (i % 2) * 0.12, 1.0), _m("d8f3ff", 0.4, 0.15), Vector3(PI, 0, 0))
	_bake()
	# son regard noir
	for side: float in [-1.0, 1.0]:
		_ball(0.05, Vector3(side * 0.15, 0, 0), _dark)
	var glare := _bake(self, santa + Vector3(0, 2.52, 0.47))
	var rest := glare.position
	_anims.append(func(t: float) -> void:
		glare.position.x = rest.x + (0.03 if awake else sin(t * 0.8) * 0.04))
	# les flammes
	for i in range(3):
		_cone(0.22 - i * 0.04, 0.7 - i * 0.1, Vector3((i - 1) * 0.2, 0.3, 0), _m(["ff7a1e", "ffc23a", "ff9a2a"][i], 2.0))
	var flames := _bake(self, Vector3(3.0, F + 1.1, -2.3))
	_anims.append(func(t: float) -> void:
		flames.scale = Vector3(1.0 + sin(t * 13.0) * 0.12, 1.0 + sin(t * 17.0) * 0.25, 1.0)
		_gain[fire] = 0.8 + 0.2 * sin(t * 11.0))
	# la neige
	for k in range(2):
		for i in range(12):
			_ball(0.05, Vector3(-5.0 + fposmod(i * 3.7 + k * 1.9, 10.0), fposmod(i * 1.3, 3.0), -2.0 - fposmod(i * 2.3 + k, 5.0)), snow)
		var flakes := _bake()
		_anims.append(func(t: float) -> void: flakes.position.y = 2.5 - fposmod(t * 0.5 + k * 0.5, 1.0) * 6.0)
	_sound = "boo"


# ---------------------------------------------------------------- jardin

## Champignon fêtard, pied en y = 0, 1,6 de haut.
func _mushroom(cap: Variant, dots := true) -> void:
	var stem := _m("f6eedc", 0.3, 0.6)
	_pill(0.3, 1.0, Vector3(0, 0.5, 0), stem)
	_cyl(0.75, 0.6, 0.08, Vector3(0, 0.84, 0), stem)
	_dome(0.75, Vector3(0, 0.86, 0), _m(cap, 0.5, 0.4))
	if dots:
		for i in range(6):
			var turn := i * 1.05
			_ball(0.12, Vector3(cos(turn) * 0.55, 1.33, sin(turn) * 0.55), _white)
		_ball(0.13, Vector3(0, 1.58, 0), _white)
	_eyes(Vector3(0, 0.6, 0.27), 0.12, 0.09)
	_ball(0.08, Vector3(0, 0.38, 0.3), _dark, Vector3(1.6, 0.9, 0.5))
	for side: float in [-1.0, 1.0]:
		_limb(Vector3(side * 0.28, 0.5, 0.05), Vector3(side * 0.62, 0.98, 0.15), 0.05, stem)


## Nain de jardin, pieds en y = 0, 2,2 de haut bonnet compris.
func _gnome(coat: Variant, hat: Variant = "d8302c") -> void:
	var skin := _m("f2b896", 0.15, 0.7)
	var cloth := _m(coat, 0.15)
	_pill(0.38, 0.95, Vector3(0, 0.5, 0), cloth)
	_cyl(0.4, 0.4, 0.1, Vector3(0, 0.42, 0), _dark)
	for side: float in [-1.0, 1.0]:
		_ball(0.17, Vector3(side * 0.2, 0.08, 0.12), _dark, Vector3(1, 0.6, 1.5))
		_limb(Vector3(side * 0.36, 0.72, 0), Vector3(side * 0.5, 0.35, 0.15), 0.1, cloth)
		_ball(0.1, Vector3(side * 0.5, 0.33, 0.16), skin)
		_ball(0.04, Vector3(side * 0.12, 1.18, 0.27), _dark)
	_ball(0.3, Vector3(0, 1.08, 0.02), skin)
	_ball(0.3, Vector3(0, 0.93, 0.17), _white, Vector3(1.0, 0.8, 0.7))
	_cone(0.3, 0.55, Vector3(0, 0.62, 0.24), _white, Vector3(PI, 0, 0))
	_ball(0.1, Vector3(0, 1.1, 0.31), "e58a6a")
	_cone(0.36, 0.98, Vector3(0, 1.74, 0), _m(hat, 0.22))


func _v_rave() -> void:
	_room(_paint("uni", "2e1858", "140a2a", 1.0, 0.5), null, _paint("disco", "ff3fa4", "3fd0ff", 0.9, 0.4), "0c0618", 7.5)
	_frame("planches", "5a4028", "6f5234")
	var house := _lamp(Vector3(0, 1.4, -0.8), "ffffff", 1.3)
	var spot := _lamp(Vector3(0, 0.6, -3.0), "ff3fa4", 2.6, 9.0)
	_text("CHAMPI-TEUF", Vector3(0, 1.75, -7.3), 1.0, "ff5ac8")
	_text("Entrée libre. Sortie compliquée.", Vector3(0, 0.85, -7.3), 0.4, "5fe0ff")
	for side: float in [-1.0, 1.0]:
		_at(Vector3(side * 4.5, F, -5.7))
		_box(Vector3(1.6, 3.3, 1.0), Vector3(0, 1.65, 0), "16161c")
		for y: float in [0.9, 2.35]:
			_cyl(0.55, 0.55, 0.06, Vector3(0, y, 0.52), "3a3a44", Vector3(PI / 2.0, 0, 0))
			_ball(0.26, Vector3(0, y, 0.5), "0c0c10")
	_at()
	_box(Vector3(2.8, 1.1, 0.8), Vector3(0, F + 0.55, -5.9), "2a1a3a")
	_box(Vector3(2.8, 0.08, 0.84), Vector3(0, F + 1.0, -5.88), _m("5fe0ff", 1.5))
	for x: float in [-0.7, 0.7]:
		_cyl(0.42, 0.42, 0.05, Vector3(x, F + 1.14, -5.9), "101014")
		_cyl(0.12, 0.12, 0.06, Vector3(x, F + 1.15, -5.9), _m("ff5ac8", 1.0))
	_cyl(0.015, 0.015, 2.5, Vector3(2.9, 3.2, -2.6), "c8ccd4")
	_bake()
	_gem(3, 0.5, V0, _m("eef2ff", 0.5, 0.15, 0.3))
	var ball := _bake(self, Vector3(2.9, 1.5, -2.6))
	# les danseurs, puis le DJ et son casque
	var looks := [["e03a2e", 1.35, Vector3(-2.8, F, -3.0)], ["a45ae0", 1.0, Vector3(-1.2, F, -4.3)], ["ff9a2a", 1.15, Vector3(1.0, F, -2.9)], ["3fa0e0", 1.45, Vector3(2.8, F, -3.9)], ["7dff8a", 1.2, Vector3(0, F + 0.2, -6.6)]]
	var dancers: Array[MeshInstance3D] = []
	for i in range(looks.size()):
		_at(V0, V0, looks[i][1])
		_mushroom(looks[i][0], i != 1)
		if i == 2:
			_box(Vector3(0.6, 0.13, 0.08), Vector3(0, 0.62, 0.38), _dark)
		elif i == 3:
			for side: float in [-1.0, 1.0]:
				_limb(Vector3(side * 0.62, 0.98, 0.15), Vector3(side * 0.75, 1.4, 0.2), 0.04, _m("7dff8a", 2.0))
		elif i == 4:
			_ring(0.78, 0.05, Vector3(0, 0.9, 0), _dark, Vector3(PI / 2.0, 0, 0))
			for side: float in [-1.0, 1.0]:
				_ball(0.2, Vector3(side * 0.42, 0.62, 0.05), _dark)
		dancers.append(_bake(self, looks[i][2]))
	var beams: Array[MeshInstance3D] = []
	for i in range(3):
		_box(Vector3(0.035, 0.035, 6.5), Vector3(0, 0, 3.25), _m(["ff3fa4", "7dff8a", "3fd0ff"][i], 3.0))
		beams.append(_bake(self, Vector3((i - 1) * 2.4, 3.0, -7.4)))
	var lights := _lights
	_anims.append(func(t: float) -> void:
		var stunned := awake and _since < 1.5
		var beat := _woke_at if stunned else t
		ball.rotation.y = beat * 0.8
		for i in range(dancers.size()):
			var bounce := absf(sin(beat * 5.0 + i * 0.9))
			dancers[i].scale = Vector3(1.08 - bounce * 0.12, 0.88 + bounce * 0.2, 1.08 - bounce * 0.12)
			dancers[i].rotation.z = 0.0 if stunned else sin(beat * 2.5 + i * 1.7) * 0.2
		for i in range(3):
			beams[i].rotation = Vector3(0.42 + sin(beat * 1.3 + i * 2.0) * 0.1, sin(beat * 0.9 + i * 2.1) * 0.5, 0)
			beams[i].visible = not stunned
		lights[spot].light_color = Color.WHITE if stunned else Color.from_hsv(fposmod(beat * 0.2, 1.0), 0.75, 1.0)
		lights[spot].position.x = sin(beat * 1.1) * 2.5
		_gain[house] = 2.2 if stunned else 1.0)
	_sound = "glitch"


func _v_nains() -> void:
	_room(_paint("lattes", "75593a", "3a2c1c", 0.6), null, _paint("roche", "5f4a33", "3a2c1e", 1.0), _paint("planches", "4a3826", "2a2014", 0.6), 6.5)
	_frame("planches", "5a4028", "6f5234")
	var bulb := _lamp(Vector3(-1.6, 1.4, -2.4), "ffe2a0", 2.6, 11.0)
	_lamp(Vector3(0, 0.3, -0.6), "b8c8ff", 0.8)
	var ink := _m("c8201c", 0.4)
	# le plan de bataille
	_box(Vector3(5.5, 3.2, 0.1), Vector3(0, 0.6, -5.8), "6b4226")
	_box(Vector3(5.2, 2.9, 0.06), Vector3(0, 0.6, -5.73), _m("efe2c0", 0.12, 0.95))
	_text("OPÉRATION :", Vector3(0, 1.72, -5.68), 0.34, "1d1528")
	_text("RECONQUÉRIR LA SURFACE", Vector3(0, 1.28, -5.68), 0.42, "c8201c")
	_box(Vector3(4.6, 0.08, 0.02), Vector3(0, 0.5, -5.69), _m("3fae5a", 0.4))
	_box(Vector3(0.75, 0.5, 0.02), Vector3(1.4, 0.8, -5.69), "8a5a3c")
	_box(Vector3(0.6, 0.6, 0.02), Vector3(1.4, 1.02, -5.7), ink, Vector3(0, 0, PI / 4.0))
	for i in range(3):
		var x := -1.6 + i * 1.1
		_limb(Vector3(x, -0.35, -5.68), Vector3(x + 0.35, 0.3, -5.68), 0.035, ink)
		_cone(0.12, 0.26, Vector3(x + 0.4, 0.4, -5.68), ink, Vector3(0, 0, -0.5))
		_cone(0.13, 0.3, Vector3(x - 0.05, -0.5, -5.68), ink)
	_text("Phase 1 : mordre les mollets", Vector3(0, -0.72, -5.68), 0.26, "1d1528")
	# l'otage
	var pink := _m("ff7ab0", 0.3)
	_at(Vector3(-3.95, F, -4.4))
	_limb(Vector3(0, 0, 0), Vector3(0, 1.2, 0), 0.03, pink)
	_ball(0.45, Vector3(0, 1.5, 0), pink, Vector3(1.2, 0.8, 0.8))
	_limb(Vector3(0.4, 1.6, 0), Vector3(0.7, 2.1, 0), 0.08, pink)
	_limb(Vector3(0.7, 2.1, 0), Vector3(0.45, 2.55, 0), 0.08, pink)
	_ball(0.16, Vector3(0.5, 2.65, 0), pink)
	_cone(0.08, 0.3, Vector3(0.72, 2.58, 0), _dark, Vector3(0, 0, -1.9))
	for y: float in [1.35, 1.6]:
		_ring(0.5, 0.03, Vector3(0, y, 0), _white, Vector3(0, 0, 0.15))
	_sign("OTAGE", Vector3(0.1, 0.75, 0.3), 0.3, "c8201c", "fffdf4")
	_at()
	_bake()
	# l'ampoule nue
	_cyl(0.012, 0.012, 2.0, Vector3(0, 1.0, 0), "222226")
	_ball(0.12, V0, _m("fff2c0", 1.8))
	var hanging := _bake(self, Vector3(-3.0, 1.5, -2.9))
	# les conjurés
	var coats := ["3c6ee0", "3fae5a", "e0a020", "8a4ac8", "2a9ab0"]
	var spots := [Vector3(-2.5, F, -2.9), Vector3(-1.4, F, -3.9), Vector3(1.9, F, -2.8), Vector3(3.2, F, -3.7), Vector3(2.6, F, -5.0)]
	var yaws := [0.9, 1.1, -0.9, -1.0, -0.6]
	var plotters: Array[MeshInstance3D] = []
	for i in range(5):
		_at(V0, V0, 1.3 - (i % 2) * 0.12)
		_gnome(coats[i])
		if i == 4:
			_limb(Vector3(-0.5, 0.35, 0.15), Vector3(-1.5, 1.25, -0.3), 0.025, "6b4226")
			_box(Vector3(0.3, 0.14, 0.06), Vector3(0.12, 1.2, 0.29), _dark)
		elif i == 0:
			_limb(Vector3(0.5, 0.35, 0.15), Vector3(0.75, 1.9, 0.1), 0.02, "6b4226")
			_limb(Vector3(0.75, 1.9, 0.1), Vector3(1.0, 1.3, 0.1), 0.008, _white)
		var one := _bake(self, spots[i])
		one.rotation.y = yaws[i]
		plotters.append(one)
	_anims.append(func(t: float) -> void:
		hanging.rotation.z = sin(t * 1.3) * 0.12
		_lights[bulb].position.x = -1.6 - sin(t * 1.3) * 0.25
		for i in range(5):
			# découverts, ils se figent face au joueur : de simples nains en plâtre
			var one := plotters[i]
			one.rotation.z = lerpf(one.rotation.z, 0.0 if awake else sin(t * 3.0 + i * 1.3) * 0.07, 0.3)
			one.rotation.y = lerp_angle(one.rotation.y, 0.0 if awake else yaws[i] + sin(t * 1.7 + i * 2.0) * 0.2, 0.3))
	_sound = "crickets"


func _v_famille_jarder() -> void:
	_room(_paint("rayures", "33523a", "3f6447", 0.5), null, _paint("planches", "7a5230", "4a2f18", 0.6), "241c14", 4.8)
	_frame("planches", "5a4028", "6f5234")
	_lamp(Vector3(0, 0.8, -0.6), "fff0d0", 2.4)
	var gold := _m("e2b84c", 0.25, 0.4, 0.5)
	var rock := _m("6f9a45", 0.25, 0.4)
	var brow := _m("33581f", 0.1)
	_sign("LA FAMILLE JARDER", Vector3(0, 2.3, -4.7), 0.46, "f3d98a", "2a1c12", V0, gold)
	var names := ["Papy", "Mamie", "Tonton", "Tata", "Le petit", "Médor"]
	var pupils: Array[MeshInstance3D] = []
	var homes: Array[Vector3] = []
	for i in range(6):
		var spot := Vector3(-3.05 + (i % 3) * 3.05, 0.95 if i < 3 else -1.0, -4.72)
		var size := 0.72 if i == 4 else 1.0
		_box(Vector3(2.5, 1.8, 0.12), spot, gold)
		_box(Vector3(2.2, 1.5, 0.1), spot + Vector3(0, 0, 0.04), ["3a3040", "40303a", "303a40"][i % 3])
		_at(spot + Vector3(0, 0.12 - (1.0 - size) * 0.3, 0.26), V0, size)
		_gem(21, 0.55, V0, rock, V0, Vector3(1, 1, 0.45))
		_gem(26, 0.23, Vector3(-0.18, 0.42, 0), _m("c9f08a", 0.4, 0.25), Vector3(0, 0, 0.5), Vector3(1, 1, 0.5))
		for side: float in [-1.0, 1.0]:
			_ball(0.12, Vector3(side * 0.17, 0.1, 0.25), _white, Vector3(1, 1, 0.6))
			_box(Vector3(0.27, 0.075, 0.06), Vector3(side * 0.18, 0.28, 0.3), _white if i == 0 else brow, Vector3(0, 0, side * -0.38))
			_box(Vector3(0.12, 0.05, 0.04), Vector3(side * 0.16, -0.27, 0.27), _dark, Vector3(0, 0, side * 0.5))
		_box(Vector3(0.26, 0.05, 0.04), Vector3(0, -0.23, 0.27), _dark)
		match i:
			0:
				_ring(0.15, 0.02, Vector3(0.17, 0.1, 0.33), gold, Vector3(PI / 2.0, 0, 0))
				_limb(Vector3(0.3, 0.02, 0.32), Vector3(0.42, -0.4, 0.25), 0.01, gold)
			1:
				for k in range(7):
					_ball(0.17, Vector3(-0.42 + k * 0.14, 0.5 - absf(k - 3) * 0.07, 0.05), _m("e8e0f4", 0.3))
				for k in range(6):
					_ball(0.045, Vector3(-0.25 + k * 0.1, -0.44 - sin(k * PI / 5.0) * 0.06, 0.24), _white)
			2:
				for side: float in [-1.0, 1.0]:
					_ball(0.17, Vector3(side * 0.17, -0.11, 0.3), _dark, Vector3(1.4, 0.5, 0.4), Vector3(0, 0, side * -0.3))
			3:
				for k in range(4):
					_cyl(0.09, 0.09, 0.3, Vector3(-0.3 + k * 0.2, 0.52, 0.05), _m("ff9ad5", 0.3), Vector3(PI / 2.0, 0, 0))
				_ball(0.1, Vector3(0, -0.23, 0.28), _m("e02040", 0.4), Vector3(1.5, 0.6, 0.5))
			4:
				_ball(0.11, Vector3(0, -0.24, 0.32), _m("ff9ad5", 0.4))
				_ring(0.1, 0.02, Vector3(0, -0.36, 0.34), _m("3fa0e0", 0.4), Vector3(PI / 2.0, 0, 0))
			5:
				_box(Vector3(0.9, 0.1, 0.1), Vector3(0, -0.47, 0.2), _m("e02040", 0.3))
				_ball(0.07, Vector3(0, -0.52, 0.27), gold)
				_limb(Vector3(-0.3, -0.25, 0.36), Vector3(0.3, -0.25, 0.36), 0.045, _white)
				for side: float in [-1.0, 1.0]:
					_ball(0.07, Vector3(side * 0.33, -0.21, 0.36), _white)
					_ball(0.07, Vector3(side * 0.33, -0.29, 0.36), _white)
		_at()
		_sign(names[i], spot + Vector3(0, -0.74, 0.12), 0.22, "2a1c12", gold)
		_bake()
		for side: float in [-1.0, 1.0]:
			_ball(0.062 * size, Vector3(side * 0.17 * size, 0, 0), _dark, Vector3(1, 1, 0.5))
		homes.append(spot + Vector3(0, 0.12 - (1.0 - size) * 0.3 + 0.1 * size, 0.26 + 0.31 * size))
		pupils.append(_bake(self, homes[i]))
	# comme dans tous les manoirs, les portraits suivent le visiteur des yeux
	_anims.append(func(t: float) -> void:
		var target := Vector3(sin(t * 0.5) * 9.0, 0, 9.0)
		if look_at_point != Vector3.ZERO and is_inside_tree():
			target = to_local(look_at_point)
		for i in range(6):
			var aim := (target - homes[i]) * 0.012
			pupils[i].position = homes[i] + Vector3(clampf(aim.x, -0.055, 0.055), clampf(aim.y, -0.04, 0.04), 0)
			pupils[i].scale = Vector3.ONE * (0.6 if awake and _since < 2.0 else 1.0))
	_sound = "boo"


## Le nœud n'apparaît qu'à la découverte, en rebondissant.
func _pop(node: Node3D, delay := 0.0) -> void:
	node.visible = false
	_anims.append(func(_t: float) -> void:
		var k := clampf((_since - delay) / 0.35, 0.0, 1.0) if awake else 0.0
		node.visible = k > 0.0
		node.scale = Vector3.ONE * maxf(0.001, 1.0 + 2.7 * pow(k - 1.0, 3.0) + 1.7 * pow(k - 1.0, 2.0)))


# ---------------------------------------------------------------- bug

func _v_bureau_dev() -> void:
	_room(_paint("damier", "4a1450", "1a1424", 0.8, 0.3), _paint("uni", "2a2838", "17141f"), _paint("carreaux", "2c2a3a", "3c3a52", 1.0), "14121c", 5.2)
	_frame("briques", "ff2fd0", "101014")
	_lamp(Vector3(0.5, 1.5, -0.8), "d8dcff", 2.0)
	var glare := _lamp(Vector3(-1.7, 0.5, -2.7), "7fb0ff", 1.8, 6.0)
	var hoodie := _m("4a5a9a", 0.12)
	_box(Vector3(8.6, 0.14, 1.8), Vector3(0, F + 1.3, -3.5), "6b4a2e")
	for x: float in [-4.0, 4.0]:
		_box(Vector3(0.12, 1.3, 1.6), Vector3(x, F + 0.65, -3.5), "3a2a1c")
	# l'écran, où tourne une version minuscule du jeu
	var screen := Vector3(-1.9, F + 2.6, -3.8)
	_box(Vector3(3.4, 2.2, 0.14), screen, "16161c")
	_box(Vector3(0.3, 0.5, 0.2), screen + Vector3(0, -1.2, 0), "16161c")
	_box(Vector3(1.2, 0.06, 0.6), screen + Vector3(0, -1.24, 0.1), "16161c")
	_box(Vector3(3.15, 1.95, 0.05), screen + Vector3(0, 0, 0.06), _m("120c1c", 0.3))
	var strata := ["6d8ea0", "6d8ea0", "7d68ab", "7d68ab", "a4545a", "a4545a", "45877b", "6f9a45"]
	for row in range(8):
		for column in range(15):
			var hollow := (column == 7 and row < 6) or (row == 3 and column >= 2 and column < 7) or (row == 5 and column > 7 and column < 13)
			if not hollow:
				_box(Vector3(0.185, 0.185, 0.04), screen + Vector3(-1.4 + column * 0.2, 0.62 - row * 0.2, 0.1), _m(strata[row], 0.55))
	_box(Vector3(0.18, 0.04, 0.05), screen + Vector3(0, -0.07, 0.1), _m("ff7a66", 1.2))
	_ball(0.07, screen + Vector3(-0.8, 0.02, 0.12), _m("d86fa8", 1.5))
	_text("GEODE SHIFT  v0.0.0.1", screen + Vector3(0, 0.86, 0.1), 0.15, "8ff0d2")
	# le canard de débogage et les canettes
	_ball(0.17, Vector3(-3.6, F + 1.52, -3.2), _m("ffd23a", 0.3))
	_ball(0.12, Vector3(-3.5, F + 1.74, -3.15), _m("ffd23a", 0.3))
	_cone(0.05, 0.12, Vector3(-3.38, F + 1.73, -3.1), _m("ff7a2a", 0.3), Vector3(0, 0, -PI / 2.0))
	for i in range(3):
		_cyl(0.11, 0.11, 0.36, Vector3(-3.3 + i * 0.45, F + (0.11 if i == 1 else 0.18), -2.1 - (i % 2) * 0.35), _m("7dff8a", 0.4, 0.3, 0.4), Vector3(0, i * 0.8, PI / 2.0 if i == 1 else 0.0))
	# les post-it
	var notes := [["TODO :\nfinir le jeu", Vector3(0.65, 1.4, -5.1), "ffe95a", 0.05], ["TODO :\ndormir", Vector3(2.9, 1.4, -5.1), "ff9ad5", -0.06], ["TODO : les sons\n(insupportables,\nparaît-il)", Vector3(1.95, 0.08, -5.1), "b6ea7c", 0.03]]
	for note: Array in notes:
		_sign(note[0], note[1], 0.3, "1d1528", _m(note[2], 0.45), Vector3(0, 0, note[3]))
		_ball(0.07, note[1] + Vector3(0, _text_size(note[0], 0.3).y * 0.5, 0.07), _m("e02040", 0.5))
	# la tour de tasses
	var cups := ["f4f0e6", "e04040", "3c6ee0", "ffd23a", "3fae5a"]
	for i in range(7):
		_mug(Vector3(3.72 + sin(i * 2.3) * 0.07 + i * 0.02, F + 1.52 + i * 0.3, -3.6), _m(cups[i % 5], 0.2), 1.15)
	_bake()
	# le développeur, vu de dos, affalé sur son clavier
	var dev := Vector3(0.1, F, -2.6)
	_cyl(0.05, 0.05, 0.7, Vector3(0, 0.35, 0.25), "55585f")
	_cyl(0.45, 0.45, 0.1, Vector3(0, 0.75, 0.25), "2a2a34")
	_box(Vector3(1.3, 0.06, 0.45), Vector3(0, 1.4, -0.85), "2a2a34")
	_pill(0.46, 1.35, Vector3(0, 1.3, -0.2), hoodie, Vector3(-0.75, 0, 0))
	_ball(0.3, Vector3(0, 1.62, -0.45), hoodie)
	_ball(0.34, Vector3(0, 1.72, -0.85), _m("3a2a1c", 0.05, 0.9))
	_ring(0.36, 0.045, Vector3(0, 1.74, -0.85), _dark, Vector3(PI / 2.0, 0, 0))
	for side: float in [-1.0, 1.0]:
		_limb(Vector3(side * 0.45, 1.55, -0.45), Vector3(side * 0.78, 1.5, -1.0), 0.13, hoodie)
		_ball(0.12, Vector3(side * 0.78, 1.5, -1.12), "f0b48e")
		_ball(0.15, Vector3(side * 0.36, 1.72, -0.85), _m("7dff8a", 0.8))
		_limb(Vector3(side * 0.2, 0.85, 0.1), Vector3(side * 0.25, 0.8, -0.5), 0.15, "2a2a34")
	var body := _bake(self, dev)
	_hop(body)
	_anims.append(func(t: float) -> void: body.scale = Vector3(1.0, 1.0 + sin(t * 1.5) * 0.02, 1.0))
	# le petit mineur de l'écran
	_box(Vector3(0.1, 0.13, 0.04), V0, _m("2b8a8f", 1.2))
	_box(Vector3(0.12, 0.05, 0.05), Vector3(0, 0.08, 0), _m("ff7a66", 1.4))
	var tiny := _bake(self, screen + Vector3(0.2, -0.4, 0.12))
	_anims.append(func(t: float) -> void:
		tiny.position.x = screen.x + 0.2 + pingpong(t * 0.3, 0.8)
		tiny.position.y = screen.y - 0.4 + absf(sin(t * 9.0)) * 0.03
		_gain[glare] = 0.9 + 0.1 * sin(t * 15.0))
	for i in range(3):
		var snore := _text("Z", V0, 0.32 + i * 0.1, "bfe4ff", V0, null, 10)
		_anims.append(func(t: float) -> void:
			var k := fposmod(t * 0.3 + i / 3.0, 1.0)
			snore.position = dev + Vector3(0.5 + k * 0.9, 2.1 + k * 1.3, -0.6)
			snore.modulate.a = sin(k * PI)
			snore.outline_modulate.a = sin(k * PI))
	_sound = "snore"


func _v_tpose() -> void:
	_room(_paint("uni", "8e93a0", "5a5e6a"), null, _paint("carreaux", "9ea4b0", "6a6f7c", 1.0), "3a3d48", 9.0)
	_frame("briques", "ff2fd0", "101014")
	_lamp(Vector3(0, 1.7, -0.8), "ffffff", 2.5)
	var clay := _m("b9bdc6", 0.12, 0.8)
	var rows := [[-4.9, [-4.2, -1.4, 1.4, 4.2]], [-6.7, [-5.6, -2.8, 0.0, 2.8, 5.6]], [-8.4, [-7.0, -4.2, -1.4, 1.4, 4.2, 7.0]]]
	for row: Array in rows:
		for k in range(row[1].size()):
			var spot := Vector3(row[1][k], F, row[0])
			var turn := V0
			if row[0] == -4.9 and k == 1:
				spot.y -= 1.5 # celui-ci est passé à travers le sol
			elif row[0] == -4.9 and k == 2:
				spot.y += 3.3 # celui-là a la tête en bas
				turn = Vector3(0, 0, PI)
			_at(spot, turn, 1.25)
			_man(clay, clay, PI / 2.0, PI / 2.0, null, false)
	_at()
	for x: float in [-1.6, 1.6]:
		_limb(Vector3(x, 1.9, -3.7), Vector3(x, 3.3, -3.7), 0.02, "55585f")
	_sign("ENTREPÔT DES PNJ", Vector3(0, 1.6, -3.7), 0.42, "1d1528", _m("ffd23a", 0.3), V0, "1d1528")
	_sign("PNJ_final_v2_VRAIMENT_final", Vector3(0, -0.55, -2.0), 0.26, "1d1528", _m("fff3d6", 0.3), Vector3(0, 0, -0.03))
	_sign("Copie de PNJ (7)", Vector3(-2.75, -1.45, -2.0), 0.24, "1d1528", _m("fff3d6", 0.3), Vector3(0, 0, 0.04))
	_sign("texture_manquante.png", Vector3(2.6, -1.45, -2.0), 0.2, "ff2fd0", "101014", Vector3(0, 0, -0.03))
	_bake()
	var front: Array[MeshInstance3D] = []
	for i in range(3):
		_at(V0, V0, 1.35)
		if i == 2:
			_man(_m("ff2fd0", 0.5), "101014", PI / 2.0, PI / 2.0, "101014", false)
		else:
			_man(clay, clay, PI / 2.0, PI / 2.0, null, false)
		front.append(_bake(self, Vector3((i - 1) * 2.65, F, -3.2)))
	_anims.append(func(t: float) -> void:
		# découverts, ils se tournent tous vers le joueur et avancent d'un pas, sans plier un genou
		var step := clampf(_since * 0.5, 0.0, 0.35) if awake else 0.0
		for i in range(3):
			front[i].position.z = -3.2 + step
			front[i].position.x = (i - 1) * 2.65 + (sin(t * 47.0) * 0.03 if i == 2 and fposmod(t, 2.3) < 0.2 else 0.0)
		front[1].rotation.y = lerp_angle(front[1].rotation.y, 0.0, 0.2) if awake else t * 0.6)
	_sound = "glitch"


func _v_cube() -> void:
	_room(_paint("uni", "40344f", "221a2e"), null, _paint("damier", "d8d2c4", "b8b0a0", 1.0), "17121f", 6.5)
	_frame("briques", "ff2fd0", "101014")
	var spot := _lamp(Vector3(0.6, 1.7, -1.6), "fff6e0", 2.2, 9.0)
	_lamp(Vector3(0, 0.2, -0.6), "b8b0ff", 0.8)
	var cream := _m("efe9da", 0.15)
	var gold := _m("e2b84c", 0.25, 0.4, 0.5)
	var heart := Vector3(0, F + 2.75, -3.6)
	_box(Vector3(1.6, 0.2, 1.6), Vector3(0, F + 0.1, -3.6), cream)
	_box(Vector3(1.25, 1.5, 1.25), Vector3(0, F + 0.95, -3.6), cream)
	_box(Vector3(1.6, 0.16, 1.6), Vector3(0, F + 1.78, -3.6), cream)
	_cyl(1.05, 1.05, 0.08, Vector3(0, F + 1.9, -3.6), gold)
	# le repère de l'éditeur, resté planté dedans
	var axes := [[Vector3(1.25, 0, 0), "ff3a4a", Vector3(0, 0, -PI / 2.0)], [Vector3(0, 1.25, 0), "7dff5a", V0], [Vector3(0, 0, 1.25), "3a8aff", Vector3(PI / 2.0, 0, 0)]]
	for axis: Array in axes:
		_limb(heart, heart + axis[0], 0.03, _m(axis[1], 1.5))
		_cone(0.1, 0.26, heart + axis[0], _m(axis[1], 1.5), axis[2])
	# le cartel, le cordon, la plaque
	_sign("« Cube », vers l'an 0\nAuteur : par défaut\nSupprimé 4 milliards de fois", Vector3(3.3, -0.1, -5.6), 0.24, "1d1528", _m("f3ead8", 0.3))
	_post(Vector3(-2.3, F, -2.4))
	_post(Vector3(2.3, F, -2.4))
	_rope(Vector3(-2.3, F + 0.95, -2.4), Vector3(2.3, F + 0.95, -2.4), _m("b3262e", 0.15), 0.3)
	_sign("MUSÉE : LE PREMIER CUBE\nNe pas supprimer.", Vector3(0, -1.22, -2.05), 0.34, "2a1c0a", _m("e0bb5c", 0.3, 0.4, 0.5), Vector3(-0.2, 0, 0), "6b4a1c")
	# le gardien n'a jamais reçu ses animations
	_at(Vector3(-3.5, F, -4.8), V0, 1.2)
	_man("2a3a6a", "b9bdc6", PI / 2.0, PI / 2.0, "23262e", false)
	_cyl(0.3, 0.3, 0.14, Vector3(0, 2.1, 0), "2a3a6a")
	_box(Vector3(0.4, 0.04, 0.3), Vector3(0, 2.05, 0.3), "23262e")
	_at()
	_bake()
	_box(Vector3(1.05, 1.05, 1.05), V0, _m("7f8288", 0.08, 0.7))
	var cube := _bake(self, heart)
	cube.rotation = Vector3(0.3, 0, 0.2)
	_spin(cube, 0.5)
	var glass := _m(Color(0.8, 0.95, 1.0, 0.1), 0.05, 0.45)
	_cyl(1.0, 1.0, 1.3, heart + Vector3(0, -0.2, 0), glass)
	_dome(1.0, heart + Vector3(0, 0.45, 0), glass)
	_bake()
	_anims.append(func(t: float) -> void: _gain[spot] = 1.0 + sin(t * 1.2) * 0.1)
	_sound = "ding"


# ---------------------------------------------------------------- vide

## Chaussette orpheline, centrée sur le talon.
func _sock(c: Variant, band: Variant) -> void:
	_pill(0.14, 0.62, Vector3(0, 0.25, 0), c)
	_pill(0.14, 0.52, Vector3(0.16, -0.02, 0), c, Vector3(0, 0, PI / 2.0))
	_cyl(0.155, 0.155, 0.14, Vector3(0, 0.48, 0), band)
	_ball(0.15, Vector3(0.36, -0.02, 0), band, Vector3(0.8, 1, 1))


func _space() -> void:
	var sky := _paint("etoiles", "0a0820", "1c1244", 1.0, 0.6)
	_room(sky, null, null, null, 9.0, 3.0)
	_frame("roche", "2a2140", "5a4a8a")


func _v_vache() -> void:
	_space()
	_lamp(Vector3(-1.0, 1.5, -0.6), "ffffff", 2.5)
	var beam := _lamp(Vector3(2.5, -0.9, -4.0), "8affc0", 1.3, 6.0)
	var suit := _m("f6f6f2", 0.2, 0.5)
	var pink := _m("ff9ab8", 0.25, 0.5)
	var steel := _m("b8c0cc", 0.2, 0.3, 0.6)
	# une planète à anneau, au loin
	_ball(1.7, Vector3(-4.3, -2.4, -7.2), _m("d8884a", 0.35))
	_ring(2.5, 0.1, Vector3(-4.3, -2.4, -7.2), _m("f0d8a8", 0.4), Vector3(1.25, 0, 0.3))
	_rope(Vector3(-1.5, 0.3, -3.2), Vector3(2.55, -0.45, -4.6), "c8ccd4", 0.6, 0.05)
	_bake()
	# la soucoupe et son pilote
	_ball(1.5, V0, steel, Vector3(1, 0.22, 1))
	_cyl(0.5, 0.3, 0.2, Vector3(0, -0.3, 0), "8f979f")
	_ball(0.3, Vector3(0, 0.38, 0), _m("7dff8a", 0.5))
	for side: float in [-1.0, 1.0]:
		_ball(0.09, Vector3(side * 0.12, 0.44, 0.24), _dark, Vector3(1, 1.4, 0.6))
	for i in range(8):
		_ball(0.1, Vector3(cos(i * PI / 4.0) * 1.25, -0.02, sin(i * PI / 4.0) * 1.25), _m("ffe23a" if i % 2 == 0 else "ff4a4a", 2.0))
	_dome(0.72, Vector3(0, 0.12, 0), _m(Color(0.55, 0.95, 1.0, 0.4), 0.5, 0.1))
	var saucer := _bake(self, Vector3(2.55, -0.35, -4.6))
	saucer.rotation.z = 0.18
	_bob(saucer, 0.12, 1.4)
	_spin(saucer, 0.9)
	# la vache
	_at(V0, V0, 1.3)
	_pill(0.52, 1.9, V0, suit, Vector3(0, 0, PI / 2.0))
	_ball(0.3, Vector3(-0.3, 0.3, 0.33), _dark, Vector3(1.2, 0.8, 0.5))
	_ball(0.22, Vector3(0.35, -0.1, 0.42), _dark, Vector3(1, 1.2, 0.5))
	_ball(0.25, Vector3(-0.65, -0.15, 0.36), _dark, Vector3(1, 1, 0.5))
	var legs := [Vector3(-0.65, -0.25, 0.2), Vector3(-0.35, 0.1, -0.2), Vector3(0.4, -0.1, -0.2), Vector3(0.7, 0.25, 0.2)]
	for leg: Vector3 in legs:
		_limb(Vector3(leg.x, -0.35, leg.z), Vector3(leg.x + leg.y, -1.05, leg.z), 0.14, suit)
		_ball(0.18, Vector3(leg.x + leg.y, -1.1, leg.z), "55585f")
	_ball(0.26, Vector3(-0.35, -0.55, 0.1), pink)
	for i in range(3):
		_limb(Vector3(-0.5 + i * 0.15, -0.72, 0.15), Vector3(-0.52 + i * 0.16, -0.9, 0.18), 0.045, pink)
	_box(Vector3(0.75, 0.36, 0.5), Vector3(-0.15, 0.64, 0), "c8ccd4")
	_limb(Vector3(-0.4, 0.8, 0), Vector3(-0.4, 1.25, 0), 0.015, "c8ccd4")
	for i in range(3):
		_box(Vector3(0.1, 0.2, 0.02), Vector3(-0.34 + i * 0.1, 1.15, 0), _m(["2f55d0", "ffffff", "e03a2e"][i], 0.5))
	_limb(Vector3(-0.95, 0.2, 0), Vector3(-1.45, 0.5, 0), 0.04, suit)
	_ball(0.1, Vector3(-1.48, 0.52, 0), _dark)
	var head := Vector3(1.22, 0.38, 0.05)
	_ball(0.38, head, _m("fdfdfd", 0.25))
	_ball(0.25, head + Vector3(0.22, -0.14, 0.16), pink, Vector3(1, 0.8, 1))
	_eyes(head + Vector3(0.02, 0.12, 0.3), 0.14, 0.085)
	for side: float in [-1.0, 1.0]:
		_ball(0.035, head + Vector3(0.3 + side * 0.07, -0.14, 0.38), _dark)
		_ball(0.14, head + Vector3(-0.12, 0.26, side * 0.34), pink, Vector3(0.6, 0.8, 1.2))
		_cone(0.06, 0.2, head + Vector3(0, 0.44, side * 0.16), _m("f6e7c8", 0.2))
	_ring(0.46, 0.07, head + Vector3(-0.36, -0.08, 0), "c8ccd4", Vector3(0, 0, PI / 2.0))
	_ball(0.64, head, _m(Color(0.75, 0.92, 1.0, 0.12), 0.1, 0.4))
	var cow := _bake(self, Vector3(-1.3, -0.6, -3.2))
	_anims.append(func(t: float) -> void:
		cow.rotation.z = sin(t * 0.5) * 0.22
		cow.position.y = -0.6 + sin(t * 0.8) * 0.12
		_gain[beam] = 0.7 + 0.3 * sin(t * 4.0))
	_pop(_bubble("Meuh.", Vector3(0.7, 1.4, -2.8), 0.56, -0.5), 0.25)
	_sound = "honk"


func _v_chaussettes() -> void:
	_space()
	_lamp(Vector3(0, 1.5, -0.6), "ffffff", 2.7)
	_lamp(Vector3(2.9, 0.9, -3.2), "7fd0ff", 1.0, 5.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1987
	var dyes := ["e04040", "3c6ee0", "ffd23a", "3fae5a", "ff9ad5", "f4f0e6", "a45ae0", "ff8a2a", "2a9ab0", "8f979f"]
	for x: float in [-1.7, -0.1]:
		_limb(Vector3(x, 1.75, -2.3), Vector3(x, 3.2, -2.3), 0.015, "c8ccd4")
	_sign("DÉPÔT GALACTIQUE\nDES CHAUSSETTES PERDUES", Vector3(-0.9, 1.3, -2.3), 0.36, "fff3d6", _m("3a2a6a", 0.2), Vector3(0, 0, 0.03), "e2b84c")
	_bake()
	# l'astéroïde : un noyau sombre hérissé de chaussettes
	_ball(1.0, V0, "2a2140", Vector3(2.4, 1.15, 1.15))
	for i in range(72):
		var way := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		_at(way * Vector3(2.6, 1.3, 1.3), Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU), rng.randf_range(0.9, 1.5))
		_sock(_m(dyes[i % 10], 0.2), _m(dyes[(i * 7 + 3) % 10], 0.2))
	var heap := _bake(self, Vector3(-0.5, -0.85, -5.0))
	_anims.append(func(t: float) -> void: heap.rotation = Vector3(sin(t * 0.21) * 0.15, t * 0.13, sin(t * 0.17) * 0.12))
	# celles qui dérivent encore
	for k in range(2):
		for i in range(7):
			var turn := i * TAU / 7.0 + k * 0.5
			_at(Vector3(cos(turn) * (3.2 + k * 1.2), sin(turn) * (1.9 + k * 0.5), -0.8 + fposmod(i * 0.7, 1.6)), Vector3(i * 1.1, i * 2.3, i * 0.7), 1.25)
			_sock(_m(dyes[(i + k * 3) % 10], 0.2), _m(dyes[(i * 3 + k) % 10], 0.2))
		var drift := _bake(self, Vector3(0, 0, -3.4 - k * 1.5))
		_anims.append(func(t: float) -> void: drift.rotation.z = t * (0.07 if k == 0 else -0.05))
	# le lave-linge, d'où elles viennent toutes
	_box(Vector3(1.6, 1.8, 1.3), V0, _m("f4f4f0", 0.2))
	_box(Vector3(1.6, 0.3, 0.06), Vector3(0, 0.72, 0.66), "c8ccd4")
	_ring(0.52, 0.07, Vector3(0, -0.12, 0.66), "8f979f", Vector3(PI / 2.0, 0, 0))
	_cyl(0.5, 0.5, 0.05, Vector3(0, -0.12, 0.64), _m("3fd0ff", 1.6), Vector3(PI / 2.0, 0, 0))
	for i in range(3):
		_ball(0.06, Vector3(-0.55 + i * 0.2, 0.72, 0.7), _m(["7dff8a", "ffd23a", "ff5a4a"][i], 1.0))
	for i in range(4):
		_at(Vector3(-0.5 - i * 0.55, -0.3 - i * 0.28, 0.9 + i * 0.1), Vector3(i * 1.3, i * 0.8, i * 2.0), 1.1)
		_sock(_m(dyes[(i * 3 + 1) % 10], 0.25), _m(dyes[(i + 5) % 10], 0.25))
	var washer := _bake(self, Vector3(3.1, 0.75, -4.0))
	washer.rotation = Vector3(0.1, -0.5, 0.25)
	_sway(washer, 0.06, 0.6)
	# celle qui cherche encore
	_at(V0, Vector3(0, 0, -0.2), 2.3)
	_sock(_m("ff8a2a", 0.3), _m("f4f0e6", 0.3))
	_eyes(Vector3(0.02, 0.3, 0.13), 0.07, 0.055)
	var lonely := _bake(self, Vector3(-3.0, -0.95, -2.3))
	_bob(lonely, 0.1, 1.3)
	_sign("CHERCHE\nMA MOITIÉ", Vector3(-1.05, -1.42, -2.0), 0.26, "1d1528", _m("fffdf4", 0.4), Vector3(0, 0, 0.08))
	_sound = "squeak"


func _v_urssaf() -> void:
	_space()
	_lamp(Vector3(0, 1.3, -0.6), "ffffff", 2.0)
	var desk := _lamp(Vector3(0, 0.1, -2.8), "ffe9b0", 1.0, 4.5)
	var blue := "1c3f94"
	# la Terre, tout en bas
	_ball(2.6, Vector3(3.9, -4.3, -6.5), _m("3f7fd8", 0.4))
	for i in range(5):
		_gem(i + 4, 0.9, Vector3(3.9, -4.3, -6.5) + Vector3(sin(i * 1.9) * 1.3, 1.5 + cos(i * 2.3) * 0.5, 1.6 + cos(i * 1.9) * 0.4), _m("4fae5a", 0.35), Vector3(i, i * 2.0, 0), Vector3(1, 0.5, 0.5))
	_bake()
	# le guichet
	_box(Vector3(4.2, 2.6, 1.5), V0, _m("d8d2c4", 0.12))
	_box(Vector3(2.7, 1.15, 0.1), Vector3(-0.35, 0.05, 0.72), _m("2a3348", 0.25))
	_box(Vector3(3.7, 0.14, 0.6), Vector3(-0.2, -0.6, 0.95), "8a8f9c")
	_box(Vector3(3.7, 0.72, 0.1), Vector3(-0.2, -0.98, 1.15), _m("c4beb0", 0.1))
	_box(Vector3(4.5, 0.85, 1.6), Vector3(0, 1.4, 0.03), _m("ecece6", 0.1, 0.95))
	_ball(0.17, Vector3(1.8, 1.55, 0.86), _m("e02040", 0.6))
	_cone(0.13, 0.32, Vector3(1.8, 1.26, 0.86), _m("e02040", 0.6), Vector3(PI, 0, 0))
	_box(Vector3(0.7, 0.36, 0.06), Vector3(1.55, 0.35, 0.78), _m("ffd23a", 0.3))
	for side: float in [-1.0, 1.0]:
		_limb(Vector3(side * 2.1, 0.3, 0), Vector3(side * 2.5, 0.3, 0), 0.05, "8f979f")
		_box(Vector3(1.8, 0.95, 0.06), Vector3(side * 3.4, 0.3, 0), _m("2f55b0", 0.35, 0.3, 0.5), Vector3(0.35, 0, 0))
		for i in range(3):
			_box(Vector3(0.03, 0.95, 0.07), Vector3(side * 3.4 - 0.45 + i * 0.45, 0.3, 0.01), "c8ccd4", Vector3(0.35, 0, 0))
	_limb(Vector3(-1.5, 1.8, 0), Vector3(-1.5, 2.5, 0), 0.03, "8f979f")
	_cone(0.45, 0.3, Vector3(-1.5, 2.55, 0), "c8ccd4", Vector3(PI + 0.4, 0, 0.3))
	# l'agent, derrière sa vitre
	_at(Vector3(-0.35, -1.3, 0.92), V0, 0.82)
	_man("5a6070", "f0b48e", 0.5, 0.5)
	_box(Vector3(0.42, 0.1, 0.06), Vector3(0, 1.87, 0.26), _dark)
	_box(Vector3(0.09, 0.4, 0.04), Vector3(0, 1.3, 0.3), _m(blue, 0.2))
	_at()
	var booth := _bake(self, Vector3(0, -0.2, -4.0))
	_text("URSSAF", Vector3(-0.5, 1.4, 0.86), 0.72, blue, V0, booth)
	_text("Vous êtes ici. Nous aussi.", Vector3(-0.2, -0.98, 1.21), 0.27, blue, V0, booth)
	_text("N° 1", Vector3(1.55, 0.35, 0.83), 0.2, "1d1528", V0, booth)
	_bob(booth, 0.1, 0.7)
	_sway(booth, 0.03, 0.5)
	# les courriers recommandés qui viennent vers nous
	var words := ["RAPPEL", "URGENT", "DERNIER AVIS"]
	for i in range(3):
		_box(Vector3(1.0, 0.6, 0.03), V0, _m("fdfdfd", 0.35))
		_box(Vector3(0.2, 0.24, 0.035), Vector3(0.34, 0.12, 0), _m("3c6ee0", 0.3))
		var letter := _bake()
		_text(words[i], Vector3(-0.12, -0.05, 0.03), 0.15, "e02040", Vector3(0, 0, 0.15), letter)
		var goal := Vector3([-2.7, 2.8, -3.0][i], [1.0, -0.4, -1.5][i], -0.9)
		_anims.append(func(t: float) -> void:
			var k := fposmod(t * 0.13 + i / 3.0, 1.0)
			letter.position = Vector3(-0.35, -0.55, -2.85).lerp(goal, k)
			letter.rotation = Vector3(sin(t + i) * 0.3, sin(t * 0.7 + i * 2.0) * 0.4, k * 3.0 + i)
			letter.scale = Vector3.ONE * minf(1.0, minf(k * 6.0, (1.0 - k) * 8.0)))
	_anims.append(func(t: float) -> void: _gain[desk] = (1.6 if awake and _since < 1.5 else 1.0) + sin(t * 3.0) * 0.05)
	_sound = "stamp"


# ---------------------------------------------------------------- siège

func _skull(bone: Variant) -> void:
	_ball(0.22, V0, bone, Vector3(1, 1.05, 1.1))
	_box(Vector3(0.24, 0.14, 0.22), Vector3(0, -0.2, 0.04), bone)
	for side: float in [-1.0, 1.0]:
		_ball(0.075, Vector3(side * 0.085, 0.02, 0.19), _dark)
	_box(Vector3(0.04, 0.06, 0.03), Vector3(0, -0.07, 0.23), _dark)
	_box(Vector3(0.2, 0.025, 0.02), Vector3(0, -0.2, 0.16), _dark)


## Squelette assis sur sa chaise de bureau, pieds en y = 0, tourné vers +z. Sans la tête.
func _bones(bone: Variant, raised := false) -> void:
	_box(Vector3(0.62, 0.08, 0.6), Vector3(0, 0.72, -0.05), "2a2a34")
	_box(Vector3(0.62, 0.95, 0.08), Vector3(0, 1.25, -0.36), "2a2a34")
	_cyl(0.04, 0.04, 0.7, Vector3(0, 0.35, -0.05), "55585f")
	_ball(0.17, Vector3(0, 0.85, 0), bone, Vector3(1.3, 0.7, 0.8))
	_limb(Vector3(0, 0.9, 0), Vector3(0, 1.66, 0), 0.045, bone)
	for i in range(3):
		_ring(0.2, 0.03, Vector3(0, 1.2 + i * 0.14, 0.03), bone)
	_limb(Vector3(-0.27, 1.58, 0), Vector3(0.27, 1.58, 0), 0.04, bone)
	for side: float in [-1.0, 1.0]:
		_limb(Vector3(side * 0.13, 0.85, 0), Vector3(side * 0.15, 0.85, 0.5), 0.05, bone)
		_limb(Vector3(side * 0.15, 0.85, 0.5), Vector3(side * 0.15, 0.1, 0.55), 0.045, bone)
		_limb(Vector3(side * 0.15, 0.06, 0.5), Vector3(side * 0.15, 0.06, 0.72), 0.04, bone)
		if raised and side > 0.0:
			_limb(Vector3(0.27, 1.58, 0), Vector3(0.4, 2.0, 0), 0.04, bone)
			_limb(Vector3(0.4, 2.0, 0), Vector3(0.36, 2.45, 0), 0.035, bone)
		else:
			_limb(Vector3(side * 0.27, 1.58, 0), Vector3(side * 0.3, 1.2, 0.1), 0.04, bone)
			_limb(Vector3(side * 0.3, 1.2, 0.1), Vector3(side * 0.22, 1.13, 0.52), 0.035, bone)


func _v_reunion() -> void:
	_room(_paint("uni", "97a2b2", "6b7684"), null, _paint("carreaux", "3f4a66", "36405a", 0.8), "c9ced6", 7.0)
	_frame("ecran", "4a4f5c", "8a8f9c")
	_lamp(Vector3(0, 1.1, -0.8), "eef2ff", 2.1)
	_lamp(Vector3(0, 1.7, -3.8), "dfe9ff", 0.9, 7.0)
	var bone := _m("f4ecd8", 0.3, 0.6)
	# la diapositive
	_box(Vector3(6.1, 3.3, 0.08), Vector3(0, 0.9, -6.9), "2a2a34")
	_box(Vector3(5.8, 3.0, 0.08), Vector3(0, 0.9, -6.86), _m("e9eef0", 0.15, 0.95))
	_text("POINT D'ÉTAPE (suite)", Vector3(0, 1.95, -6.8), 0.5, "1c3f94")
	_text("DIAPO 847 / ∞", Vector3(0, 1.12, -6.8), 0.56, "e03a2e")
	for i in range(2):
		_ball(0.07, Vector3(-1.3, 0.42 - i * 0.36, -6.8), _dark)
		_box(Vector3(2.2 - i * 0.6, 0.12, 0.02), Vector3(0 - i * 0.3, 0.42 - i * 0.36, -6.8), "a8b0bc")
	# la table, plus étroite au fond pour que l'on voie les six convives
	var slant := 0.41
	var top := BoxMesh.new()
	top.size = Vector3(2.5, 0.12, 4.4)
	for side: float in [-1.0, 1.0]:
		_put(top, "7a5230", Transform3D(Basis(Vector3.RIGHT, Vector3.UP, Vector3(side * slant, 0, 1)), Vector3(side * 0.35, F + 1.4, -3.9)))
	_box(Vector3(4.0, 1.4, 0.12), Vector3(0, F + 0.7, -1.95), "5a3a20")
	_box(Vector3(1.1, 1.4, 0.12), Vector3(0, F + 0.7, -5.85), "5a3a20")
	_box(Vector3(0.6, 0.3, 0.5), Vector3(0, F + 1.62, -4.9), "c8ccd4")
	_ball(0.12, Vector3(0, F + 1.62, -5.18), _m("eaf2ff", 1.0))
	_mug(Vector3(-0.9, F + 1.6, -2.5), _white)
	_mug(Vector3(0.8, F + 1.6, -3.4), _m("e04040", 0.2))
	_box(Vector3(0.7, 0.03, 0.5), Vector3(0.3, F + 1.48, -2.3), _white, Vector3(0, 0.3, 0))
	_box(Vector3(0.7, 0.03, 0.5), Vector3(-0.4, F + 1.48, -3.5), _white, Vector3(0, -0.5, 0))
	# la plante, morte aussi
	_cyl(0.35, 0.28, 0.6, Vector3(-4.6, F + 0.3, -6.0), "b3562e")
	for i in range(4):
		_limb(Vector3(-4.6, F + 0.6, -6.0), Vector3(-4.6 + (i - 1.5) * 0.4, F + 1.6 - absf(i - 1.5) * 0.25, -6.0), 0.025, "6b4a2e")
	var seats: Array[Vector3] = []
	for i in range(6):
		var side := -1.0 if i < 3 else 1.0
		var z := -2.7 - (i % 3) * 1.3
		var seat := Vector3(side * (1.6 + slant * (z + 3.9) + 0.78), F, z)
		seats.append(seat)
		_at(seat, Vector3(0, -side * PI / 2.0, 0), 1.35)
		_bones(bone, i == 4)
		if i == 0 or i == 5:
			_box(Vector3(0.09, 0.48, 0.03), Vector3(0, 1.3, 0.24), _m("c8323a" if i == 0 else "2f55d0", 0.2))
	_at()
	_bake()
	# les six têtes : découvertes, elles se tournent toutes vers le joueur ; l'une est déjà tombée
	for i in range(6):
		var side := -1.0 if i < 3 else 1.0
		_at(V0, V0, 1.35)
		_skull(bone)
		if i == 1:
			var fallen := _bake(self, seats[i] + Vector3(-side * 1.0, 1.74, 0.1))
			fallen.rotation = Vector3(0, 0.3, 1.35)
			continue
		var head := _bake(self, seats[i] + Vector3(0, 2.52, 0))
		_turn(head, -side * 1.0, -side * 0.12)
		_sway(head, 0.05, 0.9 + i * 0.2, i * 1.4, 0)
	_sound = "snore"


func _v_autel_cafe() -> void:
	_room(_paint("briques", "514366", "2a2238", 0.9), null, _paint("carreaux", "5f5570", "3a3248", 1.2), "1a1424", 7.5)
	_frame("ecran", "4a4f5c", "8a8f9c")
	_lamp(Vector3(0, 1.2, -0.7), "ffe2b8", 1.6)
	var holy := _lamp(Vector3(0, 1.3, -3.9), "ffd87a", 1.9, 8.0)
	var gold := _m("f0c85a", 0.6, 0.4, 0.5)
	var stone := _m("8a8296", 0.05)
	_box(Vector3(2.6, 0.04, 8.0), Vector3(0, F + 0.02, -4.4), _m("a3262e", 0.15))
	_box(Vector3(4.8, 0.3, 2.0), Vector3(0, F + 0.15, -5.7), stone)
	_box(Vector3(3.8, 0.3, 1.6), Vector3(0, F + 0.45, -5.8), stone)
	_box(Vector3(2.9, 1.0, 1.1), Vector3(0, F + 1.1, -5.9), _m("fbf7ee", 0.25))
	_box(Vector3(2.95, 0.12, 1.15), Vector3(0, F + 1.56, -5.9), gold)
	_text("0,40 € LA BÉNÉDICTION", Vector3(0, F + 1.08, -5.32), 0.22, "8a6a1c")
	# la machine
	var machine := Vector3(0, F + 1.62, -5.9)
	_box(Vector3(1.35, 1.95, 0.9), machine + Vector3(0, 0.98, 0), _m("6a3a26", 0.15, 0.6))
	_box(Vector3(1.2, 0.56, 0.06), machine + Vector3(0, 1.55, 0.46), _m("ffc060", 0.45))
	_text("CAFÉ", machine + Vector3(0, 1.55, 0.5), 0.44, "3a1408")
	_box(Vector3(0.6, 0.62, 0.1), machine + Vector3(0, 0.6, 0.44), "0c0c10")
	_cyl(0.13, 0.1, 0.26, machine + Vector3(0, 0.44, 0.5), _white)
	for i in range(3):
		_ball(0.07, machine + Vector3(-0.3 + i * 0.3, 1.12, 0.47), _m(["7dff8a", "ffd24a", "ff5a4a"][i], 1.4))
	# les cierges
	var wicks: Array[Vector3] = []
	for i in range(4):
		var x: float = [-2.7, -1.9, 1.9, 2.7][i]
		var tall := 1.5 if i == 1 or i == 2 else 1.1
		_cyl(0.05, 0.12, tall, Vector3(x, F + 0.6 + tall * 0.5, -5.5), gold)
		_cyl(0.1, 0.1, 0.6, Vector3(x, F + 0.9 + tall, -5.5), _m("fbf7ee", 0.3))
		wicks.append(Vector3(x, F + 1.32 + tall, -5.5))
	for x: float in [-2.6, 2.6]:
		_limb(Vector3(x, 2.1, -2.5), Vector3(x, 3.3, -2.5), 0.02, gold)
	_sign("NOTRE CAFÉ QUI ES\nAU DISTRIBUTEUR", Vector3(0, 1.66, -2.5), 0.38, "f3d98a", _m("4a2a6a", 0.2), V0, gold)
	_bake()
	# l'auréole
	_ring(1.2, 0.07, V0, _m("ffd87a", 0.9), Vector3(PI / 2.0, 0, 0))
	for i in range(12):
		var turn := i * TAU / 12.0
		_box(Vector3(0.07, 0.45, 0.04), Vector3(cos(turn), sin(turn), 0) * 1.6, _m("ffd87a", 0.9), Vector3(0, 0, turn - PI / 2.0))
	var halo := _bake(self, machine + Vector3(0, 1.0, -0.55))
	_spin(halo, 0.25, 2)
	for i in range(4):
		_cone(0.09, 0.3, V0, _m("ffb52e", 1.5))
		var flame := _bake(self, wicks[i])
		_anims.append(func(t: float) -> void: flame.scale = Vector3(1.0, 1.0 + sin(t * (11.0 + i * 2.0) + i) * 0.25, 1.0))
	# les fidèles, vus de dos, qui se prosternent
	var pews := [Vector3(-1.75, F, -2.6), Vector3(0, F, -3.0), Vector3(1.75, F, -2.6), Vector3(-0.95, F, -4.1), Vector3(0.95, F, -4.1)]
	var suits := ["2a3a6a", "55585f", "3a3a44", "6b4a2e", "23262e"]
	var hairs := ["3a2a1c", "c9a77a", "1d1528", "8f979f", "a8562e"]
	var flock: Array[MeshInstance3D] = []
	for i in range(5):
		_at(V0, V0, 1.3)
		var suit := _m(suits[i], 0.1)
		_pill(0.3, 0.95, Vector3(0, 0.55, -0.28), suit, Vector3(-1.0, 0, 0))
		_ball(0.37, Vector3(0, 0.48, 0.25), suit, Vector3(1.1, 0.9, 1))
		_ball(0.24, Vector3(0, 0.42, -0.9), _m(hairs[i], 0.1))
		for side: float in [-1.0, 1.0]:
			_limb(Vector3(side * 0.18, 0.2, 0.2), Vector3(side * 0.2, 0.12, 0.75), 0.12, suit)
			_ball(0.13, Vector3(side * 0.2, 0.15, 0.86), _dark, Vector3(1, 1.3, 0.6))
			_limb(Vector3(side * 0.3, 0.75, -0.5), Vector3(side * 0.32, 0.12, -1.2), 0.08, suit)
		flock.append(_bake(self, pews[i]))
	_anims.append(func(t: float) -> void:
		var glory := sin(clampf(_since / 2.0, 0.0, 1.0) * PI) if awake else 0.0
		for i in range(5):
			flock[i].rotation.x = 0.22 + 0.22 * sin(t * 1.6 + (i / 3) * 0.6) + glory * 0.5
		_gain[holy] = 1.0 + 0.12 * sin(t * 2.0) + glory * 0.8)
	_sound = "ding"


func _v_stock_kevin() -> void:
	_room(_paint("pois", "dccda8", "a8966c", 0.35), _paint("uni", "8a8d94", "6a6d74"), _paint("uni", "7a7d84", "6a6d74"), "4a4d54", 4.6)
	_frame("ecran", "4a4f5c", "8a8f9c")
	_lamp(Vector3(0, 1.3, -0.6), "ffffff", 2.6)
	_sign("STOCK DE KÉVINS (NEUFS)", Vector3(0, 1.84, -3.3), 0.4, "1d1528", _m("ffd23a", 0.3), V0, "1d1528")
	var hoodies := ["3fae5a", "c8323a", "6a4ac8", "e0a020", "2a9ab0", "e06a9a", "55585f"]
	var cards: Array[Vector3] = []
	for i in range(8):
		var card := Vector3(-3.3 + (i % 4) * 2.2, 0.68 if i < 4 else -1.08, -4.3)
		cards.append(card)
		_box(Vector3(1.4, 1.66, 0.05), card, _m("ff8a2a" if i % 2 == 0 else "2a8aff", 0.25))
		_ball(0.06, card + Vector3(0, 0.72, 0.03), _dark)
		_cyl(0.025, 0.025, 0.5, card + Vector3(0, 0.72, 0.2), "c8ccd4", Vector3(PI / 2.0, 0, 0))
		_ball(0.2, card + Vector3(-0.45, 0.55, 0.04), _m("ffe23a", 0.5), Vector3(1, 1, 0.2))
		_text("NEUF", card + Vector3(-0.45, 0.55, 0.09), 0.11, "e02040", Vector3(0, 0, 0.3))
		_text("KÉVIN™" if i != 7 else "ÉVADÉ", card + Vector3(0, -0.68, 0.04), 0.2, "ffffff" if i != 7 else "ffe23a")
	_bake()
	var plastic := _m(Color(0.85, 0.95, 1.0, 0.13), 0.06, 0.4)
	for i in range(8):
		if i != 7:
			_box(Vector3(1.0, 1.18, 0.5), cards[i] + Vector3(0, 0.02, 0.28), plastic)
		else:
			for k in range(5):
				_gem(k + 2, 0.2, cards[i] + Vector3(-0.45 + k * 0.22, -0.4 + sin(k * 2.0) * 0.12, 0.2), plastic, Vector3(k, k * 2.0, 0), Vector3(1, 1, 0.3))
	_bake()
	# les Kévins : sages dans leur coque, sauf le dernier
	for i in range(8):
		_at(V0, V0, 0.41)
		_kevin(_m(hoodies[i % 7], 0.2), _m("f0b48e", 0.15), "3a4a7a", _m(hoodies[(i + 3) % 7], 0.2), _dark, "e77a8a")
		if i < 7:
			var kevin := _bake(self, cards[i] + Vector3(-0.1, -0.52, 0.28))
			_sway(kevin, 0.05, 1.2 + i * 0.3, i * 1.9)
			_hop(kevin)
		else:
			var runaway := _bake(self, Vector3(2.9, F, -2.4))
			_anims.append(func(t: float) -> void:
				runaway.position.x = 2.9 - pingpong(t * 0.9, 2.2)
				runaway.position.y = F + absf(sin(t * 11.0)) * 0.12
				runaway.rotation.y = 0.9 if fposmod(t * 0.9, 4.4) > 2.2 else -0.9)
	_sound = "phone"


# ---------------------------------------------------------------- partout

func _v_oeil() -> void:
	_room(_paint("roche", "8a2430", "3a0c14", 1.2, 0.25), null, null, null, 9.0)
	_frame("roche", "3a2a30", "5a3a40")
	_lamp(Vector3(0, 0.4, -0.4), "fff0e8", 2.7)
	var radius := 3.6
	var heart := Vector3(0, 0, -5.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	# le globe et ses veines ne bougent pas : une sphère qui tourne ne se voit pas tourner
	_ball(radius, heart, _m("f6f1ea", 0.3, 0.25))
	for i in range(14):
		var turn := i * TAU / 14.0 + rng.randf() * 0.3
		var from := 0.62 + rng.randf() * 0.1
		var last := heart + Vector3(sin(from) * cos(turn), sin(from) * sin(turn), cos(from)) * (radius + 0.01)
		for k in range(1, 4):
			var tilt := from + k * 0.14
			var bend := turn + rng.randf_range(-0.12, 0.12)
			var next := heart + Vector3(sin(tilt) * cos(bend), sin(tilt) * sin(bend), cos(tilt)) * (radius + 0.01)
			_limb(last, next, 0.05 - k * 0.008, _m("d8404a", 0.3))
			last = next
	_bake()
	# l'iris, lui, pivote autour du centre du globe
	_ball(1.5, Vector3(0, 0, radius - 0.35), _m("1f4a30", 0.3), Vector3(1, 1, 0.3))
	_ball(1.27, Vector3(0, 0, radius - 0.25), _m("5fd08a", 0.7), Vector3(1, 1, 0.3))
	for i in range(16):
		var turn := i * TAU / 16.0
		_box(Vector3(0.06, 0.55, 0.02), Vector3(cos(turn) * 0.88, sin(turn) * 0.88, radius + 0.05), _m("2f8a55", 0.5), Vector3(0, 0, turn - PI / 2.0))
	_ball(0.17, Vector3(0.42, 0.46, radius + 0.16), _m("ffffff", 2.0))
	var iris := _bake(self, heart)
	_ball(0.63, V0, _m("08060c", 0.0, 0.2), Vector3(1, 1, 0.22))
	var pupil := _bake(iris, Vector3(0, 0, radius + 0.03))
	# les paupières
	var lids: Array[MeshInstance3D] = []
	for side: float in [1.0, -1.0]:
		_box(Vector3(9.6, 4.6, 0.25), V0, _m("c9777a", 0.12))
		_box(Vector3(9.6, 0.16, 0.3), Vector3(0, -side * 2.3, 0), _m("3a1a20"))
		lids.append(_bake(self, Vector3(0, side * 2.3, -1.3)))
	_anims.append(func(t: float) -> void:
		var target := Vector3(sin(t * 0.7) * 4.0, sin(t * 0.45) * 2.0, 8.0)
		if look_at_point != Vector3.ZERO and is_inside_tree():
			target = to_local(look_at_point)
		var way := target - heart
		iris.rotation.y = lerp_angle(iris.rotation.y, clampf(atan2(way.x, way.z), -0.42, 0.42), 0.12)
		iris.rotation.x = lerp_angle(iris.rotation.x, clampf(-atan2(way.y, Vector2(way.x, way.z).length()), -0.25, 0.25), 0.12)
		# fermé tant qu'on ne l'a pas découvert ; ensuite il s'ouvre d'un coup et cligne de temps en temps
		var open := clampf(_since * 5.0, 0.04, 1.0) if awake else 0.04 + 0.01 * sin(t * 9.0)
		var blink := fposmod(t, 4.7)
		if awake and _since > 1.5 and blink < 0.18:
			open = absf(blink - 0.09) / 0.09
		lids[0].position.y = 2.3 + open * 2.1
		lids[1].position.y = -2.3 - open * 2.1
		pupil.scale = Vector3.ONE * (1.0 + 0.07 * sin(t * 1.3) - (0.4 * maxf(0.0, 1.0 - _since * 0.7) if awake else 0.0)))


func _v_joueur() -> void:
	_room(_paint("uni", "39425a", "202636"), null, _paint("planches", "4f3e33", "2a201a", 0.7), "181c28", 6.5)
	_frame("ecran", "101014", "2a2a34")
	var screen := _lamp(Vector3(0, 0.2, -0.5), "a8caff", 2.4)
	_lamp(Vector3(3.4, 1.0, -4.6), "ffb070", 1.0, 6.0)
	var sofa := _m("6a5a9a", 0.1)
	var skin := _m("f0b48e", 0.14, 0.7)
	var seat := Vector3(0, F, -3.9)
	# le canapé, la lampe, la boîte à pizza
	_box(Vector3(5.4, 0.8, 1.6), seat + Vector3(0, 0.5, 0), sofa)
	_box(Vector3(5.4, 1.7, 0.5), seat + Vector3(0, 1.2, -0.7), sofa)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.6, 1.25, 1.7), seat + Vector3(side * 2.7, 0.75, 0), _m("5a4a8a", 0.1))
	_cyl(0.04, 0.04, 2.8, Vector3(4.2, F + 1.4, -4.8), "55585f")
	_cyl(0.3, 0.55, 0.6, Vector3(4.2, F + 3.0, -4.8), _m("ffcf8a", 1.2))
	_box(Vector3(1.3, 0.12, 1.3), seat + Vector3(1.75, 0.97, 0.1), "c9a77a", Vector3(0, 0.3, 0))
	for i in range(3):
		_cyl(0.1, 0.1, 0.32, Vector3(-3.6 + i * 0.35, F + 0.16, -2.6 - (i % 2) * 0.3), _m("e04040", 0.25, 0.3, 0.4), Vector3(0, 0, PI / 2.0 if i == 1 else 0.0))
	# lui : le ventre, le slip, les cuisses
	_ball(0.82, seat + Vector3(0, 1.6, 0.25), skin, Vector3(1.05, 1.0, 0.9))
	_ball(0.62, seat + Vector3(0, 2.25, 0.12), skin, Vector3(1.25, 0.8, 0.8))
	_ball(0.04, seat + Vector3(0, 1.45, 0.98), "c98a6a")
	for side: float in [-1.0, 1.0]:
		_ball(0.05, seat + Vector3(side * 0.36, 2.32, 0.58), "e58a6a")
		_limb(seat + Vector3(side * 0.45, 1.05, 0.4), seat + Vector3(side * 0.62, 1.0, 1.3), 0.27, skin)
		_limb(seat + Vector3(side * 0.62, 1.0, 1.3), seat + Vector3(side * 0.62, 0.22, 1.45), 0.2, skin)
		_ball(0.22, seat + Vector3(side * 0.62, 0.12, 1.6), _white if side < 0.0 else skin, Vector3(0.9, 0.6, 1.5))
	_ball(0.62, seat + Vector3(0, 1.08, 0.42), _m("fdfdfd", 0.35), Vector3(1.2, 0.55, 0.95))
	_box(Vector3(1.3, 0.1, 0.5), seat + Vector3(0, 1.3, 0.6), _m("3c6ee0", 0.3))
	for i in range(6):
		_ball(0.035, seat + Vector3(-0.3 + i * 0.13, 1.9 + sin(i * 2.0) * 0.2, 0.95 - absf(i - 2.5) * 0.03), _m("ffcf2a", 0.5))
	# une main dans les chips, l'autre sur le clavier
	_limb(seat + Vector3(-0.78, 2.3, 0.1), seat + Vector3(-1.35, 1.65, 0.4), 0.17, skin)
	_limb(seat + Vector3(-1.35, 1.65, 0.4), seat + Vector3(-1.7, 1.75, 0.6), 0.15, skin)
	_box(Vector3(0.8, 1.05, 0.42), seat + Vector3(-1.85, 1.4, 0.55), _m("ffcf2a", 0.35), Vector3(0, 0.2, 0.12))
	_box(Vector3(0.82, 0.3, 0.44), seat + Vector3(-1.86, 1.3, 0.56), _m("e03a2e", 0.3), Vector3(0, 0.2, 0.12))
	_text("CHIPS", seat + Vector3(-1.88, 1.3, 0.79), 0.2, "ffffff", Vector3(0, 0.2, 0.12))
	_limb(seat + Vector3(0.78, 2.3, 0.1), seat + Vector3(1.05, 1.65, 0.7), 0.17, skin)
	_limb(seat + Vector3(1.05, 1.65, 0.7), seat + Vector3(0.5, 1.42, 1.2), 0.15, skin)
	# le clavier sur les genoux
	_at(seat + Vector3(0, 1.36, 1.2), Vector3(0.55, 0, 0))
	_box(Vector3(1.75, 0.1, 0.62), V0, "23232b")
	for i in range(3):
		_box(Vector3(1.6, 0.03, 0.12), Vector3(0, 0.06, -0.2 + i * 0.19), "55585f")
	_box(Vector3(1.75, 0.03, 0.04), Vector3(0, 0.06, 0.3), _m("7dff8a", 1.6))
	_at()
	_sign("C'EST TOI. ON TE VOIT.", Vector3(0, 1.82, -2.3), 0.44, "ff4a3a", "101014", V0, "ff4a3a")
	_bake()
	# la tête : casque, cernes, bouche pleine
	_ball(0.5, V0, skin)
	for i in range(6):
		_gem(i + 3, 0.2, Vector3(-0.3 + i * 0.12, 0.42 - absf(i - 2.5) * 0.05, 0.05 + (i % 2) * 0.12), _m("3a2a1c", 0.05, 0.9), Vector3(i, i, i))
	_eyes(Vector3(0, 0.1, 0.4), 0.18, 0.13)
	for side: float in [-1.0, 1.0]:
		_ball(0.14, Vector3(side * 0.18, -0.06, 0.41), _m("b87a8a", 0.1), Vector3(1, 0.35, 0.5))
		_ball(0.16, Vector3(side * 0.52, 0.02, 0), _dark)
	_ball(0.13, Vector3(0, -0.24, 0.43), _dark, Vector3(1.2, 0.8, 0.5))
	_ring(0.53, 0.05, Vector3(0, 0.08, 0), _dark, Vector3(PI / 2.0, 0, 0))
	_limb(Vector3(-0.52, -0.05, 0.05), Vector3(-0.3, -0.3, 0.42), 0.02, _dark)
	var head := _bake(self, seat + Vector3(0, 2.95, 0.15))
	_anims.append(func(t: float) -> void:
		# il mâche, jusqu'au moment où il comprend qu'on le regarde
		var caught := awake and _since < 3.0
		head.rotation.z = 0.0 if caught else sin(t * 1.1) * 0.05
		head.scale = Vector3.ONE * (1.12 if caught else 1.0) * Vector3(1.0, 1.0 if caught else 1.0 + sin(t * 7.0) * 0.03, 1.0)
		_gain[screen] = 0.92 + 0.08 * sin(t * 13.0) * sin(t * 3.1))
	var live := _text("● REC", Vector3(-2.5, 1.1, -1.1), 0.32, "ff3a2a", V0, null, 10)
	_anims.append(func(t: float) -> void: live.visible = fposmod(t, 1.2) < 0.75)
	_pop(_bubble("Euh… salut ?", Vector3(2.1, 0.75, -3.0), 0.3, -0.7), 0.5)
	_sound = "error"


func _v_ikea() -> void:
	_room(_paint("uni", "e6dfcf", "c9c2b0", 1.0, 0.1), _paint("uni", "ffd84a", "e0b020", 1.0, 0.18), _paint("planches", "dcbc86", "b08e58", 0.6, 0.12), "cfcabb", 6.5)
	_frame("planches", "e0c08a", "d2b078")
	_lamp(Vector3(0, 1.2, -0.8), "fffaf0", 1.9)
	_lamp(Vector3(3.6, 1.0, -4.0), "ffe2a0", 0.7, 5.0)
	var blond := _m("e3c48e", 0.12)
	var linen := _m("8f8a9c", 0.08)
	_box(Vector3(5.0, 0.04, 2.8), Vector3(-0.4, F + 0.02, -3.5), _m("2f7f8f", 0.12))
	# le canapé et ses coussins
	_at(Vector3(-1.7, F, -5.0))
	_box(Vector3(3.8, 0.6, 1.3), Vector3(0, 0.5, 0), linen)
	_box(Vector3(3.8, 1.2, 0.35), Vector3(0, 1.1, -0.5), linen)
	for x: float in [-1.9, 1.9]:
		_box(Vector3(0.35, 1.0, 1.3), Vector3(x, 0.7, 0), linen)
	_box(Vector3(0.8, 0.8, 0.25), Vector3(-1.1, 1.2, -0.1), _m("e0a020", 0.2), Vector3(-0.25, 0, 0.2))
	_box(Vector3(0.8, 0.8, 0.25), Vector3(1.0, 1.2, -0.1), _m("2a9ab0", 0.2), Vector3(-0.25, 0, -0.15))
	# la bibliothèque
	_at(Vector3(3.2, F, -5.9))
	for x: float in [-0.95, 0.95]:
		_box(Vector3(0.08, 3.4, 0.6), Vector3(x, 1.7, 0), blond)
	for i in range(5):
		_box(Vector3(1.9, 0.08, 0.6), Vector3(0, 0.05 + i * 0.83, 0), blond)
	for i in range(11):
		_box(Vector3(0.16, 0.5 + (i % 3) * 0.08, 0.4), Vector3(-0.75 + (i % 6) * 0.19, 1.17 + (i / 6) * 0.83 + (i % 3) * 0.04, 0), _m(["e04040", "3c6ee0", "ffd23a", "3fae5a", "f4f0e6"][i % 5], 0.2))
	_gem(5, 0.24, Vector3(0.45, 0.35, 0.05), "8f979f")
	# le lampadaire, la plante, le tableau
	_at()
	_cyl(0.03, 0.03, 2.8, Vector3(4.5, F + 1.4, -4.6), "c8ccd4")
	_cyl(0.3, 0.5, 0.6, Vector3(4.5, F + 3.0, -4.6), _m("fff2c8", 1.3))
	_cyl(0.4, 0.3, 0.6, Vector3(-4.4, F + 0.3, -4.4), _white)
	for i in range(6):
		_limb(Vector3(-4.4, F + 0.6, -4.4), Vector3(-4.4 + sin(i * 1.1) * 0.7, F + 1.5 + (i % 3) * 0.4, -4.4 + cos(i * 1.1) * 0.3), 0.03, "3f8a4a")
		_ball(0.3, Vector3(-4.4 + sin(i * 1.1) * 0.75, F + 1.6 + (i % 3) * 0.4, -4.4 + cos(i * 1.1) * 0.3), _m("4fae5a", 0.2), Vector3(1, 0.25, 0.8), Vector3(0, i, 0.4))
	_box(Vector3(1.5, 1.2, 0.08), Vector3(-1.7, 1.25, -6.4), "23262e")
	_box(Vector3(1.3, 1.0, 0.08), Vector3(-1.7, 1.25, -6.37), _white)
	_gem(4, 0.3, Vector3(-1.7, 1.2, -6.3), "8f979f", V0, Vector3(1, 1, 0.3))
	# la table basse
	_at(Vector3(-0.6, F, -3.3))
	_box(Vector3(2.0, 0.1, 1.1), Vector3(0, 0.72, 0), blond)
	for x: float in [-0.85, 0.85]:
		for z: float in [-0.42, 0.42]:
			_box(Vector3(0.1, 0.7, 0.1), Vector3(x, 0.35, z), blond)
	_box(Vector3(0.6, 0.12, 0.6), Vector3(0, 0.83, 0), _white)
	_at()
	# l'étiquette
	var tag := Vector3(2.15, -0.55, -2.6)
	_box(Vector3(2.5, 1.9, 0.06), tag, _m("fdfdfd", 0.4), Vector3(0, 0, -0.05))
	_box(Vector3(2.62, 2.02, 0.04), tag + Vector3(0, 0, -0.02), "1d1528", Vector3(0, 0, -0.05))
	_box(Vector3(2.1, 0.62, 0.07), tag + Vector3(0, -0.12, 0.01), _m("ffd84a", 0.5), Vector3(0, 0, -0.05))
	_text("KÄYOU", tag + Vector3(0.03, 0.55, 0.05), 0.56, "1d1528", Vector3(0, 0, -0.05))
	_text("49,99 €", tag + Vector3(0, -0.12, 0.06), 0.52, "1d1528", Vector3(0, 0, -0.05))
	_text("Caillou. Montage : 3 h.", tag + Vector3(-0.03, -0.68, 0.05), 0.19, "55585f", Vector3(0, 0, -0.05))
	_limb(tag + Vector3(-1.1, 0.8, 0), Vector3(-0.5, F + 1.3, -3.3), 0.012, "1d1528")
	# la flèche du parcours et le panneau du rayon
	_box(Vector3(1.5, 0.03, 0.3), Vector3(-2.4, F + 0.04, -1.9), _white)
	_box(Vector3(0.5, 0.03, 0.5), Vector3(-1.6, F + 0.04, -1.9), _white, Vector3(0, PI / 4.0, 0))
	for x: float in [-3.3, -1.1]:
		_limb(Vector3(x, 1.9, -2.8), Vector3(x, 3.2, -2.8), 0.015, "c8ccd4")
	_sign("SALON TÉMOIN", Vector3(-2.2, 1.62, -2.8), 0.34, "ffd84a", _m("1c4fa0", 0.2))
	_bake()
	# le caillou, sur son présentoir tournant
	_gem(4, 0.4, V0, _m("9aa2aa", 0.15, 0.7))
	var pebble := _bake(self, Vector3(-0.6, F + 1.3, -3.3))
	_spin(pebble, 0.6)
	_sound = "ding"


func _v_double() -> void:
	_room(_paint("roche", "4f6878", "26323a", 1.2), null, _paint("roche", "3c4f5a", "1e282e", 1.0), "141a1e", 4.8)
	_frame("roche", "3b4a55", "5c7180")
	var lantern := _lamp(Vector3(-1.8, 1.2, -0.9), "ffe0a0", 1.9, 9.0)
	_lamp(Vector3(0, -0.5, -0.5), "cfd8ff", 0.7)
	var iron := _m("ff7a66", 0.12, 0.45)
	var wood := _m("8a5a3c", 0.05)
	var suit := _m("2b8a8f", 0.15)
	var skin := _m("ffd2b0", 0.15, 0.7)
	# des blocs comme ceux de la mine, de part et d'autre du puits
	var rock := Shapes.rock_mesh()
	for i in range(20):
		var column := i % 4
		var x := (3.3 + (column / 2) * 1.0) * (1.0 if column % 2 == 0 else -1.0)
		var shade := Color("6d8ea0").darkened(0.25 + fposmod(i * 0.37, 0.3))
		_put(rock, _m(shade, 0.05, 0.9), Transform3D(Basis.IDENTITY, Vector3(x, -1.5 + (i / 4) * 1.0, -3.2)))
	# la cage
	var cage := Vector3(0, F + 0.95, -2.7)
	_at(cage, V0, 1.45)
	_box(Vector3(2.7, 0.12, 0.95), Vector3(0, -0.56, 0), wood)
	_box(Vector3(2.7, 0.1, 0.95), Vector3(0, 1.5, 0), iron)
	for x: float in [-1.32, 1.32]:
		for z: float in [-0.42, 0.42]:
			_box(Vector3(0.08, 2.05, 0.08), Vector3(x, 0.47, z), iron)
	_box(Vector3(0.05, 3.0, 0.05), Vector3(0, 3.0, -0.1), "b9a99c")
	_ball(0.08, Vector3(0, 1.38, 0.2), _m("fff0c0", 1.1))
	_at()
	_bake()
	# le mineur : le même que le tien, pièce pour pièce (voir miner.gd)
	_at(V0, V0, 2.6)
	_pill(0.19, 0.46, Vector3(0, -0.1, 0), suit)
	_box(Vector3(0.4, 0.07, 0.3), Vector3(0, -0.2, 0), wood)
	_ball(0.2, Vector3(0, 0.19, 0), skin)
	for x: float in [-0.075, 0.075]:
		_ball(0.032, Vector3(x, 0.2, 0.185), _dark)
		_box(Vector3(0.11, 0.16, 0.14), Vector3(x * 1.2, -0.36, 0), _dark)
	_ball(0.045, Vector3(0, 0.145, 0.2), _m("f0a988", 0.1, 0.7))
	_dome(0.23, Vector3(0, 0.25, 0), _m("ff7a66", 0.15, 0.35))
	_cyl(0.27, 0.28, 0.03, Vector3(0, 0.25, 0), _m("ff7a66", 0.15, 0.35))
	_ball(0.055, Vector3(0, 0.35, 0.21), _m("fff2c4", 0.9))
	_box(Vector3(0.5, 0.045, 0.045), Vector3(0.36, -0.2, 0.24), wood, Vector3(0, 0, -0.9))
	_ball(0.07, Vector3(0.24, -0.06, 0.24), skin)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.07, 0.24, 0.06), Vector3(0.5, -0.38, 0.24) + Vector3(side * 0.09, side * 0.07, 0), _m("dfeef2", 0.2, 0.25, 0.4), Vector3(0, 0, -0.9 + side * 0.42))
	var twin := _bake(self, cage + Vector3(-0.2, -0.81 + 0.09 + 0.44 * 2.6, 0.1))
	_turn(twin, 0.75)
	_bob(twin, 0.03, 2.0)
	_at(V0, V0, 2.6)
	_limb(V0, Vector3(-0.02, 0.26, 0), 0.055, suit)
	_ball(0.075, Vector3(-0.02, 0.34, 0), skin)
	var arm := _bake(twin, Vector3(-0.5, 0.05, 0.1))
	_anims.append(func(t: float) -> void:
		arm.rotation.z = (0.35 + sin(t * 9.0) * 0.45) if awake else 2.7
		_gain[lantern] = 1.0 + sin(t * 2.3) * 0.06)
	_pop(_bubble("Coucou !", Vector3(2.35, 1.2, -1.6), 0.4, -0.7), 0.6)
	_sound = "ding"
