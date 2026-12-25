extends Node3D
## Combat de boss de fin de chapitre : le jeu quitte la coupe pour une arène en vraie 3D, vue de trois quarts.
## tick() contient toutes les règles et tourne sans image (le robot testeur s'en sert) ; _process ne fait que montrer.
## Au sol, une position est un Vector2 : x vers la droite, y vers la caméra. Un angle part de +x et tourne vers +y.

const Data = preload("res://data.gd")
const Shapes = preload("res://shapes.gd")
const Ui = preload("res://ui.gd")
const Defs = preload("res://boss_defs.gd")

signal finished(result: Dictionary)

const ARENA := 10.5
const REACH := 1.8
const SWING := 0.3
const SPEED := 6.0
const ROLL_TIME := 0.35
const ROLL_WAIT := 0.8
const ROLL_SPEED := 13.0
const SAFE_TIME := 1.0
const INTRO := 2.5
const BEAT := 0.75
const BEAT_WINDOW := 0.1
const BOMB_RADIUS := 3.0
const BOMB_DAMAGE := 8.0
const COFFEE_TIME := 8.0
const COFFEE_BOOST := 1.35
const END_WIN := 2.7
const END_SLOW := 0.3 # durée simulée du ralenti final, jouée quatre fois plus lentement
const END_LOSE := 2.4
const MINIONS := 6
const BITE_TIME := 0.5
const LOCK := 0.35 # les marques qui suivent le mineur se figent ce temps-là avant le coup
const ITEMS := ["dynamite", "sandwich", "cafe", "fusee"]
const ITEM_NAMES := { "dynamite": "Dynamite", "sandwich": "Sandwich", "cafe": "Café", "fusee": "Fusée" }
const FLARE_TIME := 2.6 # la fusée de détresse en pleine poire : le boss lâche son attaque et reste sonné ce temps-là
const FLARE_LINES := ["MES YEUX ! Enfin, mes trucs, là !", "C'est pour appeler l'ascenseur, ça, pas pour… AÏE.", "Ah bravo. Très malin. Je vois des géodes partout.", "Qui a allumé ? QUI A ALLUMÉ ?"]
const PHASE_AT := [0.66, 0.33]
const HURRY := [1.0, 0.9, 0.82]
const STRIKE_CAP := 12.0 # un seul coup ne vaut jamais plus que douze coups de pioche nus, quelles que soient les pierres
const GEAR_RANGE := [0.75, 1.25] # pioche en avance ou en retard sur le site : le boss encaisse moins ou plus de coups, dans ces bornes
const OVERTIME_HP := 0.08 # par tour complet des huit boss déjà fait, trois tours comptés au plus
const OVERTIME_HURRY := 0.07
const OVERTIME_LINES := [
	"Réembauché en CDD. Ne pose pas de questions.",
	"Tu croyais m'avoir viré ? J'ai fait appel. Et j'ai gagné.",
	"Heures sup. Non payées. Comme les tiennes.",
	"Le jeu n'avait plus de boss, alors il recycle. C'est moi le recyclage.",
	"Rebonjour. Même combat, plus de PV, zéro budget. Bienvenue dans une suite.",
]
const DANGER := Color(1.0, 0.33, 0.22)
const STONE_COLORS := {
	"echo": Color("bfe9f2"), "fer": Color("7ce8e0"), "cupide": Color("ffd45e"), "trilobite": Color("d1d9ff"), "metronome": Color("ff8fc4"),
	"miroir": Color("ffb45e"), "larme": Color("6fcdf0"), "braise": Color("ff7b4a"), "vide": Color("a884ff"), "doigt": Color("b6ea7c"),
	"gaz": Color("d8d27a"), "pyrite": Color("ffe27a"), "merguez": Color("e0603a"), "xanax": Color("ffb0b0"), "givre": Color("b8e8ff"),
	"piquet": Color("ff7a6a"), "champi": Color("c8a8ff"), "buzz": Color("ff9ad8"), "overflow": Color("f070f0"), "defaut": Color("c8c8c8"),
	"alu": Color("d0e0d0"), "plansocial": Color("8a9ac0"), "dividende": Color("ffd070"), "hustle": Color("70e0b8"),
}
const LOOK_COLORS := {
	"mud": Color("9a7a34"), "fire": Color("ff7a2a"), "snow": Color("dff4ff"), "ice": Color("bfe8ff"), "rock": Color("8aaa6a"), "paper": Color("f6f2e6"),
	"glitch": Color("ff40ff"), "gold": Color("ffcf6b"), "search": Color("fff6c0"), "gas": Color("b8e84a"), "sound": Color("fff6ea"), "bite": Color("fff6ea"),
	"root": Color("7a5a34"), "needle": Color("e6eef4"), "stamp": Color("c9304a"), "wool": Color("ff7ab0"), "hole": Color("c88aff"), "water": Color("8ac8e8"),
	"push": Color("ffffff"),
}

var over := false
var bot: Callable

# --- État du combat : tout ce que lisent le robot testeur et l'affichage -----------
var id := ""
var info: Dictionary = { }
var attacks: Dictionary = { }
var rng := RandomNumberGenerator.new()
var power := 1.0
var agility := 1.0
var tries := 0
var chapter := 0
var overtime := 0 # tours complets des huit boss déjà faits : le boss revient plus solide et plus pressé
var toughness := 1.0
var stones: Dictionary = { }
var items: Dictionary = { }
var used: Dictionary = { }
var won := false
var intro := INTRO
var ending := 0.0
var elapsed := 0.0
var freeze := 0.0
var freezes := 0
var hurt_count := 0
var hurt_log: Array[Dictionary] = [] # chaque coup reçu : quand, par quoi, pendant quelle attaque
var gold := 0

var hp := 3
var max_hp := 3
var p_pos := Vector2(0, 6.5)
var p_vel := Vector2.ZERO
var p_push := Vector2.ZERO
var p_face := Vector2.UP
var p_safe := 0.0
var p_roll := 0.0
var p_roll_wait := 0.0
var p_roll_dir := Vector2.UP
var p_cool := 0.0
var p_swing := 0.0
var p_coffee := 0.0
var p_still := 0.0
var swings := 0
var strikes := 0
var beat_clock := 0.0

var b_pos := Vector2.ZERO
var b_face := PI / 2.0
var b_hp := 1.0
var b_max := 1.0
var b_radius := 1.5
var phase := 0
var b_state := "intro"
var b_time := 0.0
var b_total := 1.0
var b_attack: Dictionary = { }
var b_work: Dictionary = { }
var b_last := ""
var b_shield := true
var b_hidden := false
var b_lift := 0.0
var b_grit := 0.0
var b_burn := 0.0
var b_chill := 0.0
var b_flash := 0.0
var b_side := 1.0
var pull: Dictionary = { }

var shots: Array[Dictionary] = []
var rings: Array[Dictionary] = []
var marks: Array[Dictionary] = []
var beams: Array[Dictionary] = []
var zones: Array[Dictionary] = []
var minions: Array[Dictionary] = []
var bolts: Array[Dictionary] = []
var bombs: Array[Dictionary] = []
var coins: Array[Dictionary] = []
var pet: Dictionary = { }
var speech := ""
var speech_time := 0.0
var speech_count := 0

var _done := false
var _swept := false
var _next := 0
var _clock := 0.0
var _burn_acc := 0.0
var _grill_acc := 0.0
var _taunt_wait := 1.2
var _taunts: Array = []
var _sounded: Dictionary = { }

# --- Image -------------------------------------------------------------------------
var sfx: Node
var stage: Node3D
var hud: Hud
var camera: Camera3D
var environment: Environment
var boss_node: Node3D
var parts: Dictionary = { }
var live: Dictionary = { }
var hero: Node3D
var hero_body: Node3D
var hero_arm: Node3D
var hero_arc: MeshInstance3D
var hero_legs: Array[MeshInstance3D] = []
var hero_lamp: OmniLight3D
var trauma := 0.0
var fx_red := 0.0
var fx_white := 0.0

var _nodes: Dictionary = { }
var _seen: Dictionary = { }
var _chips: Array[Dictionary] = []
var _chip_mesh: MultiMesh
var _lights: Array[OmniLight3D] = []
var _light_next := 0
var _labels: Array[Label3D] = []
var _label_next := 0
var _flash_queue: Array = []
var _number_queue: Array = []
var _plane_mesh: PlaneMesh
var _time := 0.0
var _mouse_time := -9.0
var _queued: Dictionary = { }
var _cam_focus := Vector3(0, 0.6, 2.0)
var _cam_far := 20.0
var _sink := 0.0
var _pop := 0.0
var _jitter_base: Array = []
var _jitter_time := 0.0
var _b_prev := Vector2.ZERO
var _b_speed := 0.0
var _flashing := false
var _hero_turn := 0.0
var _pet_node: Node3D


# --- Mise en route -----------------------------------------------------------------

func begin(setup: Dictionary, sound: Node) -> void:
	_reset()
	sfx = sound
	id = str(setup.get("boss", "reine"))
	if not Defs.BOSSES.has(id):
		id = "reine"
	info = Defs.BOSSES[id]
	for key: String in info.attacks:
		attacks[key] = Defs.attack(id, key)
	rng.seed = int(setup.get("seed", 1))
	power = maxf(0.05, float(setup.get("power", 1.0)))
	agility = clampf(float(setup.get("agility", 1.0)), 0.5, 2.5)
	tries = int(setup.get("tries", 0))
	max_hp = maxi(1, int(setup.get("hp", 3)))
	hp = max_hp
	for stone in setup.get("stones", []):
		stones[str(stone)] = int(stones.get(str(stone), 0)) + 1
	var given: Dictionary = setup.get("items", { })
	for item: String in ITEMS:
		items[item] = maxi(0, int(given.get(item, 0)))
		used[item] = 0
	b_radius = info.radius
	chapter = maxi(0, int(setup.get("chapter", Defs.ORDER.find(id))))
	overtime = mini(3, chapter / Defs.ORDER.size())
	var expected := maxf(0.01, float(setup.get("scale", power)))
	toughness = clampf(sqrt(expected / power), float(GEAR_RANGE[0]), float(GEAR_RANGE[1])) * (1.0 + OVERTIME_HP * overtime)
	b_max = power * float(info.hits) * toughness * (0.75 if tries >= 2 else 1.0)
	b_hp = b_max
	b_pos = Vector2(0, -float(info.get("orbit", 0.0)))
	_b_prev = b_pos
	if info.has("hole"):
		zones.append({ "id": _uid(), "p": Vector2.ZERO, "r": float(info.hole), "arm": 0.0, "total": 0.0, "life": INF, "hurt": true, "slow": 1.0, "look": "none" })
	if count("trilobite") > 0:
		pet = { "p": p_pos + Vector2(0.9, 0.4), "wait": 1.0, "bite": 0.0 }
	_build()
	if sfx and sfx.has_method("music"):
		sfx.music("boss", 0.7)


func _reset() -> void:
	if stage:
		stage.queue_free()
		stage = null
	if hud:
		hud.queue_free()
		hud = null
	_nodes.clear()
	_chips.clear()
	_lights.clear()
	_labels.clear()
	_flash_queue.clear()
	_number_queue.clear()
	hero_legs.clear()
	_pet_node = null
	over = false
	won = false
	_done = false
	_swept = false
	intro = INTRO
	ending = 0.0
	elapsed = 0.0
	freeze = 0.0
	freezes = 0
	hurt_count = 0
	hurt_log.clear()
	gold = 0
	stones.clear()
	items.clear()
	used.clear()
	attacks.clear()
	p_pos = Vector2(0, 6.5)
	p_vel = Vector2.ZERO
	p_push = Vector2.ZERO
	p_face = Vector2.UP
	p_safe = 0.0
	p_roll = 0.0
	p_roll_wait = 0.0
	p_cool = 0.0
	p_swing = 0.0
	p_coffee = 0.0
	p_still = 0.0
	swings = 0
	strikes = 0
	beat_clock = 0.0
	b_face = PI / 2.0
	phase = 0
	b_state = "intro"
	b_time = 0.0
	b_total = 1.0
	b_attack = { }
	b_work = { }
	b_last = ""
	b_shield = true
	b_hidden = false
	b_lift = 0.0
	b_grit = 0.0
	b_burn = 0.0
	b_chill = 0.0
	b_flash = 0.0
	pull = { }
	for list: Array in [shots, rings, marks, beams, zones, minions, bolts, bombs, coins]:
		list.clear()
	pet = { }
	speech = ""
	speech_time = 0.0
	_taunt_wait = 1.2
	_taunts.clear()
	_sounded.clear()
	_clock = 0.0
	trauma = 0.0
	fx_red = 0.0
	fx_white = 0.0
	_sink = 0.0
	_pop = 0.0
	_cam_focus = Vector3(0, 0.6, 2.0)
	_cam_far = 20.0


## Nombre de pierres de cette sorte. La « valeur par défaut » en ajoute une à chaque pierre déjà sertie.
func count(stone: String) -> int:
	var amount := int(stones.get(stone, 0))
	return amount + (int(stones.get("defaut", 0)) if amount > 0 and stone != "defaut" else 0)


func beat_error() -> float:
	return absf(fposmod(beat_clock + BEAT * 0.5, BEAT) - BEAT * 0.5)


func result() -> Dictionary:
	return { "won": won, "time": elapsed, "hurt": hurt_count, "used": used.duplicate(), "gold": gold, "boss": id, "phase": phase + 1 }


func _uid() -> int:
	_next += 1
	return _next


func _at(point: Vector2, high: float = 0.0) -> Vector3:
	return Vector3(point.x, high, point.y)


# --- Règles ------------------------------------------------------------------------

func tick(dt: float, inp: Dictionary) -> void:
	if _done or info.is_empty():
		return
	_clock += dt
	if over:
		_tick_end(dt)
		return
	if intro > 0.0:
		intro -= dt
		if inp.get("dodge", false) and intro < INTRO - 0.25:
			intro = 0.0
		if intro <= 0.0:
			intro = 0.0
			b_shield = false
			_idle(1.5)
			if tries >= 2:
				_say(info.lines.pity, 3.6)
				_snd("rimshot", 0.5)
				_taunt_wait = 8.0
			elif overtime > 0:
				_say(OVERTIME_LINES[rng.randi_range(0, OVERTIME_LINES.size() - 1)], 3.6)
				_taunt_wait = 8.0
		return
	if freeze > 0.0:
		freeze -= dt
		return
	elapsed += dt
	_tick_player(dt, inp)
	if not over:
		_tick_boss(dt)
	if not over:
		_tick_hazards(dt)
	if not over:
		_tick_minions(dt)
	if not over:
		_tick_allies(dt)
	_tick_talk(dt)


func _tick_end(dt: float) -> void:
	if not _swept:
		_swept = true
		beams.clear()
		marks.clear()
		rings.clear()
		bombs.clear()
		pull = { }
		if won:
			for shot in shots:
				_burst(_at(shot.p, 0.7), LOOK_COLORS.get(shot.look, DANGER), 3, 2.0, 0.1)
			shots.clear()
			for minion in minions:
				_burst(_at(minion.p, 0.5), info.color, 8)
			minions.clear()
			for i in range(zones.size() - 1, -1, -1):
				if zones[i].look != "none":
					zones.remove_at(i)
	var before := ending
	ending -= dt
	b_flash = maxf(0.0, b_flash - dt)
	p_swing = maxf(0.0, p_swing - dt)
	var burst_at := END_WIN - END_SLOW
	if won and before > burst_at and ending <= burst_at:
		b_hidden = true
		for i in range(4):
			_burst(_at(b_pos, 0.6 + i * float(info.height) * 0.25), Color(info.color).lightened(i * 0.15), 26, 9.0, 0.3)
		_burst(_at(b_pos, 1.5), Color.WHITE, 30, 12.0, 0.2)
		_flash(_at(b_pos, 2.0), info.color, 14.0, 22.0)
		_snd("boom", 0.9, 0.8)
		_snd("win", 0.7)
		_shake(1.0)
		fx_white = 0.9
	if ending <= 0.0:
		_done = true
		finished.emit(result())


func _tick_player(dt: float, inp: Dictionary) -> void:
	var move: Vector2 = inp.get("move", Vector2.ZERO)
	move = move.limit_length(1.0)
	var aim: Vector2 = inp.get("aim", Vector2.ZERO)
	p_safe = maxf(0.0, p_safe - dt)
	p_cool -= dt
	p_roll_wait -= dt
	p_swing = maxf(0.0, p_swing - dt)
	p_coffee = maxf(0.0, p_coffee - dt)
	beat_clock += dt
	if aim.length() > 0.05 and p_roll <= 0.0:
		p_face = aim.normalized()
	var item: String = inp.get("use", "")
	if item != "":
		use_item(item, aim)
	if inp.get("dodge", false) and p_roll <= 0.0 and p_roll_wait <= 0.0:
		p_roll = ROLL_TIME
		p_roll_wait = ROLL_WAIT
		p_roll_dir = move.normalized() if move.length() > 0.2 else p_face
		_snd("whoosh", 0.3, 1.35)
		_burst(_at(p_pos, 0.2), Color("efe6dc"), 5, 2.0, 0.1)
	var fast := COFFEE_BOOST if p_coffee > 0.0 else 1.0
	if p_roll > 0.0:
		p_roll -= dt
		p_vel = p_roll_dir * ROLL_SPEED
	else:
		p_vel = p_vel.move_toward(move * SPEED * agility * fast * slow_at(p_pos), dt * 70.0)
	p_push = p_push.move_toward(Vector2.ZERO, dt * 30.0)
	p_pos += (p_vel + p_push + pull_at(p_pos)) * dt
	_keep_in()
	p_still = p_still + dt if move.length() < 0.2 and p_roll <= 0.0 else 0.0
	if inp.get("attack", false) and p_cool <= 0.0 and p_roll <= 0.0:
		_swing()


## Le mineur reste dans l'arène et ne traverse pas le corps du boss.
func _keep_in() -> void:
	var limit := ARENA - 0.45
	if b_solid():
		var gap := p_pos - b_pos
		var need := b_radius + 0.35
		if gap.length() < need:
			p_pos = b_pos + (gap.normalized() if gap.length() > 0.01 else Vector2.DOWN) * need
			if p_pos.length() > limit:
				# Coincé contre le bord : on glisse le long du mur plutôt que d'entrer dans le boss.
				var along := b_pos.orthogonal().normalized() * (1.0 if gap.dot(b_pos.orthogonal()) >= 0.0 else -1.0)
				p_pos = (p_pos + along * 0.2).normalized() * limit
	if p_pos.length() > limit:
		p_pos = p_pos.normalized() * limit


func b_solid() -> bool:
	return not b_hidden and b_lift < 0.6 and not (over and won and ending <= END_WIN - END_SLOW)


func slow_at(point: Vector2) -> float:
	var factor := 1.0
	for zone in zones:
		if zone.arm <= 0.0 and float(zone.slow) < factor and point.distance_to(zone.p) < float(zone.r):
			factor = zone.slow
	return factor


func pull_at(point: Vector2) -> Vector2:
	if pull.is_empty():
		return Vector2.ZERO
	var to: Vector2 = pull.c - point
	return to.normalized() * float(pull.force) if to.length() > 0.3 else Vector2.ZERO


func use_item(item: String, aim: Vector2) -> bool:
	if int(items.get(item, 0)) <= 0:
		return false
	match item:
		"sandwich":
			if hp >= max_hp:
				_number(_at(p_pos, 1.8), "Pas faim.", Data.SOFT)
				return false
			hp += 1
			_snd("munch", 0.6)
			_snd("heal", 0.5)
			_burst(_at(p_pos, 0.9), Data.MINT, 12, 3.0, 0.12)
			_number(_at(p_pos, 1.8), "+1 casque", Data.MINT, true)
		"cafe":
			p_coffee = COFFEE_TIME
			_snd("steam", 0.45, 1.3)
			_number(_at(p_pos, 1.8), "CAFÉ !", Data.GOLD, true)
		"dynamite":
			var reach := clampf(aim.length(), 3.0, 8.0) if aim.length() > 1.01 else 5.0
			var dir := aim.normalized() if aim.length() > 0.05 else p_face
			var target := p_pos + dir * reach
			if target.length() > ARENA - 0.5:
				target = target.normalized() * (ARENA - 0.5)
			bombs.append({ "id": _uid(), "from": p_pos, "to": target, "t": 0.0 })
			_snd("whoosh", 0.4, 0.8)
		"fusee":
			# Ici pas d'ascenseur à appeler : on la tire dans la figure du boss, qui en oublie ce qu'il faisait.
			if b_shield or b_hidden or not (b_state in ["idle", "windup", "act", "rest"]):
				_number(_at(p_pos, 1.8), "Pas maintenant.", Data.SOFT)
				return false
			_drop_marks()
			beams.clear()
			pull = { }
			b_attack = { "rest": FLARE_TIME }
			b_work = { "marks": [] }
			_rest()
			_say(FLARE_LINES[rng.randi_range(0, FLARE_LINES.size() - 1)], 2.4)
			_taunt_wait = maxf(_taunt_wait, 5.0)
			_snd("fire", 0.6, 1.5)
			_snd("zap", 0.4, 0.7)
			_flash(head_point(), Color("ff9a4a"), 16.0, 26.0)
			_burst(head_point(), Color("ffb060"), 26, 8.0, 0.18)
			_shake(0.5)
			fx_white = 0.55
			_number(head_point() + Vector3(0, 0.6, 0), "SONNÉ", Data.GOLD, true)
		_:
			return false
	items[item] -= 1
	used[item] += 1
	return true


func _swing() -> void:
	p_cool = SWING / ((COFFEE_BOOST if p_coffee > 0.0 else 1.0) * (1.0 + 0.12 * count("hustle")))
	p_swing = 0.2
	swings += 1
	var landed := _arc(p_face, 1.0, true)
	if over:
		return
	if count("miroir") > 0:
		_arc(-p_face, 1.0 + 0.5 * (count("miroir") - 1), false)
	if count("echo") > 0 and swings % 3 == 0:
		bolts.append({ "id": _uid(), "p": p_pos + p_face * 0.8, "v": p_face * 17.0, "life": 0.7, "age": 0.0, "dmg": power * 0.8 * count("echo"), "r": 0.7, "look": "echo", "home": false, "done": { } })
		_snd("zap", 0.2, 1.6)
	if count("vide") > 0:
		var eye := p_pos + p_face * REACH * 0.8
		for minion in minions:
			var to: Vector2 = eye - minion.p
			if to.length() < 5.5:
				minion.push += to.limit_length(1.0) * 7.0 * count("vide")
		for coin in coins:
			var to: Vector2 = p_pos - coin.p
			coin.v += to.limit_length(1.0) * 6.0
	if not landed:
		_snd("whoosh", 0.2, 1.0)


## Un arc de pioche. "main" : le vrai coup du joueur, celui qui déclenche les pierres.
func _arc(dir: Vector2, scale: float, main: bool) -> bool:
	var hit_boss := false
	if not b_shield and not b_hidden:
		var to := b_pos - p_pos
		var gap := to.length()
		if gap - b_radius <= REACH and absf(dir.angle_to(to)) <= 1.1 + asin(clampf(b_radius / maxf(gap, b_radius + 0.01), 0.0, 1.0)):
			hit_boss = true
	var victims: Array[Dictionary] = []
	for minion in minions:
		var to: Vector2 = minion.p - p_pos
		if to.length() - float(minion.r) <= REACH and (to.length() < 0.9 or absf(dir.angle_to(to)) <= 1.25):
			victims.append(minion)
	if not hit_boss and victims.is_empty():
		return false
	var amount := power * scale
	var crit := false
	if main:
		strikes += 1
		if count("metronome") > 0 and beat_error() <= BEAT_WINDOW:
			amount *= 1.0 + count("metronome")
			crit = true
			_snd("crack", 0.4, 1.4)
		if count("doigt") > 0 and strikes % 5 == 0:
			amount *= 1.0 + 2.0 * count("doigt")
			crit = true
			_snd("jackpot", 0.35)
		if count("givre") > 0 and strikes % 4 == 0:
			amount *= 1.0 + 2.0 * count("givre")
			crit = true
			_snd("ice", 0.4)
		if count("piquet") > 0 and p_still >= 1.0:
			amount *= 1.0 + 3.0 * count("piquet")
			crit = true
			p_still = 0.0
			_number(_at(p_pos, 2.0), "GRÈVE !", STONE_COLORS.piquet, true)
		if count("xanax") > 0 and phase >= 1:
			amount *= 1.0 + 0.5 * count("xanax")
		if count("overflow") > 0 and strikes % 12 == 0:
			amount *= 10.0
			crit = true
			_snd("glitch", 0.5)
			_number(_at(p_pos, 2.0), "DÉPASSEMENT D'ENTIER", STONE_COLORS.overflow, true)
	_snd("hit", 0.45, 0.9 + 0.07 * (strikes % 4))
	_shake(0.3 if crit else 0.1)
	for minion in victims:
		_damage_minion(minion, amount)
	if hit_boss:
		var at := p_pos + (b_pos - p_pos).normalized() * maxf(0.2, p_pos.distance_to(b_pos) - b_radius)
		damage_boss(amount, at, crit)
		if main and not over:
			_stones_on_hit(at, amount)
	return true


func _stones_on_hit(at: Vector2, amount: float) -> void:
	if count("fer") > 0:
		bolts.append({ "id": _uid(), "p": at, "v": p_face.rotated(rng.randf_range(-1.2, 1.2)) * -9.0, "life": 1.4, "age": 0.0, "dmg": power * 0.25 * count("fer"), "r": 0.35, "look": "fer", "home": true, "done": { } })
	if count("braise") > 0:
		b_burn = 2.6
	if count("larme") > 0:
		b_chill = 2.6
	if count("cupide") > 0:
		var out := (at - b_pos).normalized().rotated(rng.randf_range(-1.0, 1.0))
		coins.append({ "id": _uid(), "p": at, "v": out * rng.randf_range(3.0, 6.0), "life": 8.0, "worth": ceili(count("cupide") * (1.0 + 0.5 * count("pyrite"))) })
		_snd("nugget", 0.22, 1.0, 0.12)
	if count("miroir") > 0:
		damage_boss(amount * 0.35 * count("miroir"), b_pos + (b_pos - p_pos).normalized() * b_radius, false, STONE_COLORS.miroir)
	if over:
		return
	if count("champi") > 0 and not minions.is_empty():
		var victim: Dictionary = minions[rng.randi_range(0, minions.size() - 1)]
		_burst(_at(victim.p, 0.8), STONE_COLORS.champi, 6, 3.0, 0.12)
		_damage_minion(victim, amount * 0.6 * count("champi"))
	if count("gaz") > 0 and strikes % 8 == 0:
		# Le pet explosif. Noble, mais explosif.
		_snd("prout", 0.6)
		_burst(_at(at, 0.8), STONE_COLORS.gaz, 18, 6.0, 0.2)
		_flash(_at(at, 1.0), STONE_COLORS.gaz, 5.0, 7.0)
		for minion in minions.duplicate():
			if at.distance_to(minion.p) < 2.6:
				_damage_minion(minion, 2.0 * power * count("gaz"))
		damage_boss(2.0 * power * count("gaz"), at, true, STONE_COLORS.gaz)


## Renvoie vrai si le coup a porté : le boss est intouchable en l'air, sous terre et pendant ses numéros.
func damage_boss(amount: float, at: Vector2, crit: bool = false, color: Color = Color.WHITE) -> bool:
	if over or b_shield or b_hidden or amount <= 0.0:
		return false
	if b_chill > 0.0:
		# Boss mouillé par la Larme : tout lui fait plus mal.
		amount *= 1.0 + 0.2 * count("larme")
	# Un coup, même énorme, ne saute jamais une phase : le boss tient à faire tous ses numéros.
	amount = minf(amount, STRIKE_CAP * power)
	if phase < 2:
		amount = minf(amount, maxf(0.01, b_hp - b_max * float(PHASE_AT[phase]) + 0.001))
	b_hp -= amount
	b_flash = 0.09
	b_grit += amount / power
	_number(_at(at, 1.6), figure(amount * 10.0) + ("!" if crit else ""), Data.GOLD if crit else color, crit)
	_burst(_at(at, 1.1), Color(info.color).lightened(0.3), 9 if crit else 4, 4.0, 0.13)
	if b_hp > 0.0 and count("plansocial") > 0 and b_hp <= b_max * 0.025 * count("plansocial"):
		# Plan social : sous un certain seuil, on ne discute plus, on remercie.
		b_hp = 0.0
		_number(_at(b_pos, float(info.height) + 0.8), "REMERCIÉ", STONE_COLORS.plansocial, true)
	if b_hp <= 0.0:
		b_hp = 0.0
		over = true
		won = true
		ending = END_WIN
		b_state = "dead"
		_say(info.lines.death, 9.0)
		_snd("crack", 0.8, 0.6)
		_shake(0.7)
		fx_white = 0.5
	elif phase < 2 and b_hp <= b_max * float(PHASE_AT[phase]):
		_phase_up()
	return true


## Un nombre de dégâts lisible quelle que soit la pioche : 10, 480, 12,5 k, 3,2 M.
static func figure(value: float) -> String:
	if value >= 1000000.0:
		return ("%.1f M" % (value / 1000000.0)).replace(".", ",")
	if value >= 10000.0:
		return ("%.1f k" % (value / 1000.0)).replace(".", ",")
	return str(maxi(1, roundi(value)))


func _phase_up() -> void:
	phase += 1
	marks.clear()
	beams.clear()
	pull = { }
	b_state = "phase"
	b_time = 1.9
	b_total = 1.9
	b_shield = true
	b_grit = 0.0
	b_attack = { }
	b_work = { }
	_say(info.lines.phase[phase - 1], 2.8)
	_taunt_wait = 9.0
	var away := p_pos - b_pos
	if away.length() < 7.0:
		p_push = (away.normalized() if away.length() > 0.05 else Vector2.DOWN) * 17.0
	rings.append({ "id": _uid(), "c": b_pos, "r": b_radius, "speed": 18.0, "max": 9.0, "width": 0.4, "harmless": true, "done": true, "look": "push" })
	_snd("roar", 0.8, 1.0 - 0.1 * phase)
	_snd("quake", 0.5)
	_shake(0.8)
	_flash(_at(b_pos, 2.5), info.color, 10.0, 18.0)
	fx_white = 0.45
	_pop = 0.35


func _hurt(from: Vector2, push: float, cause: String = "") -> bool:
	if over or p_safe > 0.0 or p_roll > 0.0:
		return false
	hp -= 1
	hurt_count += 1
	hurt_log.append({ "t": elapsed, "by": cause, "attack": b_last, "state": b_state, "phase": phase + 1 })
	p_safe = SAFE_TIME
	var away := p_pos - from
	p_push = (away.normalized() if away.length() > 0.05 else -p_face) * push
	_snd("hurt", 0.7)
	_shake(0.55)
	_flash(_at(p_pos, 1.0), Data.HOT, 4.0, 5.0)
	_burst(_at(p_pos, 0.8), Data.HOT, 10, 4.0, 0.12)
	fx_red = 1.0
	if hp <= 0:
		hp = 0
		over = true
		won = false
		ending = END_LOSE
		b_state = "gloat"
		var lines: Array = info.lines.win
		_say(lines[rng.randi_range(0, lines.size() - 1)], 9.0)
		_snd("fail", 0.7)
		_snd("laugh", 0.5)
	return true


# --- Le boss -----------------------------------------------------------------------

func _tick_boss(dt: float) -> void:
	b_flash = maxf(0.0, b_flash - dt)
	b_chill = maxf(0.0, b_chill - dt)
	var step := dt
	match b_state:
		"idle":
			_boss_move(step)
			b_time -= step
			if b_grit >= float(info.grit):
				_escape()
			elif b_time <= 0.0:
				_choose()
		"windup":
			b_time -= step
			_track()
			if b_time <= 0.0:
				_launch()
		"act":
			_act(step)
		"rest":
			b_time -= step
			if b_time <= 0.0:
				if b_attack.has("then"):
					_announce(b_attack.then, true)
				elif b_grit >= float(info.grit):
					_escape()
				else:
					_idle()
		"phase":
			b_time -= dt
			if b_time <= 0.0:
				b_shield = false
				_idle(0.5)
		"flight":
			_tick_flight(step)


func _boss_move(step: float) -> void:
	var to := p_pos - b_pos
	var want := Vector2.ZERO
	match info.move:
		"chase":
			if to.length() > b_radius + 1.4:
				want = to.normalized()
		"strafe":
			want = to.orthogonal().normalized() * b_side * 0.8 + to.normalized() * clampf((to.length() - 5.0) * 0.5, -0.3, 1.0)
			if b_pos.length() > ARENA - b_radius - 0.8:
				want -= b_pos.normalized() * 0.9
		"orbit":
			var out := b_pos.normalized() if b_pos.length() > 0.1 else Vector2.UP
			want = out.orthogonal() * b_side + out * clampf(float(info.orbit) - b_pos.length(), -1.0, 1.0)
	b_pos += want.limit_length(1.0) * float(info.speed) * step
	_keep_boss()
	if to.length() > 0.05:
		b_face = lerp_angle(b_face, to.angle(), minf(1.0, step * 5.0))


func _keep_boss() -> void:
	var limit := ARENA - b_radius - 0.1
	if b_pos.length() > limit:
		b_pos = b_pos.normalized() * limit


func _idle(wait: float = -1.0) -> void:
	b_state = "idle"
	b_attack = { }
	b_work = { }
	b_time = wait if wait >= 0.0 else float(info.pause[phase]) * rng.randf_range(0.85, 1.15) * (1.0 - OVERTIME_HURRY * overtime)
	if rng.randf() < 0.35:
		b_side = -b_side


func _rest() -> void:
	b_state = "rest"
	b_time = float(b_attack.get("rest", 1.2))
	b_total = b_time


func _choose() -> void:
	var gap := p_pos.distance_to(b_pos)
	var options: Array = []
	for key: String in info.phases[phase]:
		var spec: Dictionary = attacks[key]
		var wants: String = spec.get("range", "any")
		if (wants == "near" and gap > b_radius + 3.6) or (wants == "far" and gap < b_radius + 2.2):
			continue
		if spec.kind == "summon" and minions.size() >= MINIONS - 1:
			continue
		if key != b_last:
			options.append(key)
	if options.is_empty():
		options = [info.phases[phase][0]]
	_announce(options[rng.randi_range(0, options.size() - 1)])


## Une marque suivie par l'attaque en cours : elle disparaît quand le coup part.
func _mark(fields: Dictionary) -> Dictionary:
	var mark := { "id": _uid(), "shape": "disc", "p": Vector2.ZERO, "r": 1.0, "t": b_time, "total": b_total, "hurt": false, "threat": true, "manual": true, "look": "", "push": 8.0 }
	mark.merge(fields, true)
	marks.append(mark)
	b_work.marks.append(mark)
	return mark


func _drop_marks() -> void:
	for mark: Dictionary in b_work.get("marks", []):
		for i in range(marks.size() - 1, -1, -1):
			if marks[i].id == mark.id:
				marks.remove_at(i)
	b_work.marks = []


func _announce(key: String, quick: bool = false) -> void:
	b_attack = attacks[key]
	b_last = key
	b_state = "windup"
	b_time = float(b_attack.get("windup", 0.8)) * float(HURRY[phase]) * (0.75 if quick else 1.0)
	b_total = b_time
	b_work = { "marks": [] }
	_snd("charge", 0.45, 1.0 + 0.1 * phase)
	if b_attack.has("say") and speech_time <= 0.3 and rng.randf() < 0.55:
		var lines: Array = b_attack.say
		_say(lines[rng.randi_range(0, lines.size() - 1)], 1.7)
	var aim := (p_pos - b_pos).angle()
	match b_attack.kind:
		"charge":
			b_work.left = int(b_attack.get("count", 1))
			_plan_charge()
		"ring":
			_mark({ "shape": "ring", "p": b_pos, "r": b_radius + 1.3, "threat": false, "warn": true })
		"volley":
			if b_attack.get("aimed", false):
				_mark({ "shape": "sector", "p": b_pos, "r": 6.5, "dir": aim, "half": float(b_attack.get("spread", 0.4)) + 0.14, "threat": false, "warn": true })
			else:
				_mark({ "shape": "ring", "p": b_pos, "r": b_radius + 1.0, "threat": false, "warn": true })
		"cone":
			b_work.sweeps = int(b_attack.get("sweeps", 1))
			b_work.cone = _mark({ "shape": "sector", "p": b_pos, "r": float(b_attack.reach), "dir": aim, "half": float(b_attack.half) })
		"beam":
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			var amount := int(b_attack.get("beams", 1))
			var start := aim + side * (float(b_attack.get("lead", 0.95)) if amount < 3 else PI / amount)
			for i in range(amount):
				beams.append({ "id": _uid(), "angle": start + i * TAU / amount, "turn": -side * float(b_attack.turn) * (1.0 + 0.08 * phase), "width": float(b_attack.get("width", 0.7)), "warn": true, "look": b_attack.get("look", "fire") })
		"summon":
			var amount := mini(int(b_attack.count), MINIONS - minions.size())
			var start := rng.randf() * TAU
			b_work.spots = []
			for i in range(amount):
				var spot := b_pos + Vector2.from_angle(start + i * TAU / amount) * (b_radius + 1.7)
				if spot.length() > ARENA - 1.0:
					spot = spot.normalized() * (ARENA - 1.0)
				if spot.distance_to(p_pos) < 1.6:
					spot = p_pos + (spot - p_pos + Vector2(0.01, 0)).normalized() * 1.6
				b_work.spots.append(spot)
				_mark({ "shape": "disc", "p": spot, "r": 0.75, "threat": false })
		"zone":
			for i in range(int(b_attack.count)):
				var spot := p_pos + p_vel * 0.3
				if i > 0:
					spot = p_pos + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.6, float(b_attack.get("spread", 4.0)))
				_add_zone(spot, b_attack, b_time + float(b_attack.get("arm", 0.8)))
		"line":
			_plan_lines()
		"teleport":
			b_work.to = _teleport_spot(b_attack.get("where", "far"))
			_mark({ "shape": "disc", "p": b_work.to, "r": b_radius + 0.3, "threat": false })
		"pull":
			var center: Vector2 = Vector2.ZERO if b_attack.get("center", "boss") == "arena" else b_pos
			_mark({ "shape": "ring", "p": center, "r": maxf(3.2, float(b_attack.get("core", 0.0)) + 0.4), "threat": false, "warn": true })
		"slam":
			b_work.to = p_pos


## Pendant l'élan, les marques suivent le joueur, puis se figent : il reste toujours le temps d'esquiver.
func _track() -> void:
	for mark: Dictionary in b_work.get("marks", []):
		mark.t = maxf(0.0, b_time)
	var loose := b_time > float(b_attack.get("lock", 0.45 if b_attack.kind == "cone" else LOCK))
	var aim := (p_pos - b_pos).angle()
	match b_attack.kind:
		"charge":
			if loose:
				_plan_charge()
		"cone", "volley":
			if loose and p_pos.distance_to(b_pos) > 0.1:
				b_face = aim
				for mark: Dictionary in b_work.marks:
					if mark.shape == "sector":
						mark.dir = aim
		"slam":
			if loose:
				b_work.to = p_pos
		"beam":
			if not beams.is_empty():
				b_face = lerp_angle(b_face, beams[0].angle, 0.2)
		_:
			b_face = lerp_angle(b_face, aim, 0.1)


func _launch() -> void:
	_drop_marks()
	var sound: String = b_attack.get("sound", "")
	if b_attack.get("freeze", false):
		freeze = 0.2
		freezes += 1
		_snd("glitch", 0.6)
	b_state = "act"
	b_work.t = 0.0
	b_work.next = 0.0
	match b_attack.kind:
		"charge":
			b_work.i = 0
			_snd(sound if sound != "" else "roar", 0.6)
		"ring":
			b_work.left = int(b_attack.get("count", 1))
		"volley":
			b_work.left = int(b_attack.get("waves", 1))
			b_work.wave = 0
			b_work.base = rng.randf() * TAU
		"rain":
			b_work.left = int(b_attack.count)
			_snd("roar", 0.4, 1.3)
		"lob":
			var flight: float = b_attack.get("flight", 1.0)
			for i in range(int(b_attack.count)):
				var target := p_pos + p_vel * 0.3
				if i > 0:
					target = p_pos + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.8, float(b_attack.get("spread", 4.0)))
				_add_fall(target, b_attack, flight + i * 0.12, true)
			_snd(sound, 0.6)
			_rest()
		"beam":
			for beam in beams:
				beam.warn = false
			b_work.t = float(b_attack.duration)
			_snd(sound, 0.6)
			_shake(0.3)
		"summon":
			for spot: Vector2 in b_work.get("spots", []):
				var spec: Dictionary = b_attack.minion
				minions.append({ "id": _uid(), "p": spot, "push": Vector2.ZERO, "hp": float(spec.hp) * power, "r": 0.5, "speed": float(spec.speed), "look": spec.look, "daze": 0.8, "face": PI / 2.0, "flash": 0.0, "bite": 0.0 })
				_burst(_at(spot, 0.4), info.color, 8, 3.0)
			_snd(sound if sound != "" else "squeak", 0.5)
			_rest()
		"zone":
			_snd(sound, 0.5)
			_rest()
		"cone":
			_cone_hit()
		"line":
			b_work.t = float(b_work.get("wait", 0.5))
		"pull":
			var center: Vector2 = Vector2.ZERO if b_attack.get("center", "boss") == "arena" else b_pos
			pull = { "c": center, "force": float(b_attack.force), "core": float(b_attack.get("core", 0.0)), "look": b_attack.get("look", "hole") }
			b_work.t = float(b_attack.duration)
			b_work.next = 0.7
			_snd(sound, 0.6)
		"teleport":
			_blink(b_work.to)
			if b_attack.has("then"):
				_announce(b_attack.then, true)
			else:
				_rest()
		"dive":
			b_shield = true
			b_hidden = true
			b_work.t = float(b_attack.track)
			b_work.lock = float(b_attack.lock)
			b_work.marks = []
			b_work.spot = _mark({ "shape": "disc", "p": b_pos, "r": float(b_attack.radius), "t": 1.0, "total": 1.0 })
			_snd("quake", 0.5)
			_burst(_at(b_pos, 0.3), info.arena.floor[0], 18, 5.0, 0.2)
		"slam":
			var target: Vector2 = b_work.to
			var limit := ARENA - b_radius - 0.2
			if target.length() > limit:
				target = target.normalized() * limit
			_fly(target, float(b_attack.get("flight", 0.9)), 4.5, true)
			_snd("whoosh", 0.5, 0.7)
		_:
			_rest()


func _act(step: float) -> void:
	match b_attack.kind:
		"charge":
			_act_charge(step)
		"ring":
			b_work.next -= step
			if b_work.next <= 0.0:
				# L'onde naît sous le boss : même collé à lui, on a le temps de rouler quand il tape du pied.
				_add_ring(b_pos, 0.2, float(b_attack.speed), b_attack.get("look", ""))
				_snd(b_attack.get("sound", "stomp"), 0.6, 1.0, 0.2)
				_pop = 0.22
				b_work.left -= 1
				b_work.next = float(b_attack.get("gap", 0.6))
				if b_work.left <= 0:
					_rest()
				else:
					marks.append({ "id": _uid(), "shape": "ring", "p": b_pos, "r": b_radius + 1.3, "t": b_work.next, "total": b_work.next, "hurt": false, "threat": false, "warn": true, "manual": false, "quiet": true, "look": "", "push": 0.0 })
		"volley":
			b_work.next -= step
			if b_work.next <= 0.0:
				_volley(b_attack, b_work.wave, b_work.base)
				b_work.wave += 1
				b_work.left -= 1
				b_work.next = float(b_attack.get("gap", 0.5))
				if b_work.left <= 0:
					_rest()
		"rain":
			b_work.next -= step
			while b_work.next <= 0.0 and b_work.left > 0:
				var target := p_pos + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * float(b_attack.get("spread", 6.0))
				if rng.randf() < float(b_attack.get("on_player", 0.5)):
					target = p_pos + p_vel * 0.35 + Vector2.from_angle(rng.randf() * TAU) * rng.randf() * 0.7
				_add_fall(target, b_attack, float(b_attack.get("delay", 1.1)), false)
				b_work.left -= 1
				b_work.next += float(b_attack.get("interval", 0.25))
			if b_work.left <= 0:
				_rest()
		"beam":
			b_work.t -= step
			if not beams.is_empty():
				b_face = beams[0].angle
			if b_work.t <= 0.0:
				beams.clear()
				_rest()
			elif b_grit >= float(info.grit) * 1.4:
				# Se faire piocher les fesses pendant qu'on crache un rayon, ça va un moment.
				beams.clear()
				_escape()
		"line":
			b_work.t -= step
			if b_work.t <= 0.0:
				_rest()
		"pull":
			b_work.t -= step
			if not pull.is_empty() and float(pull.core) > 0.0 and p_pos.distance_to(pull.c) < float(pull.core):
				_hurt(pull.c, 16.0, "aspiration")
			if b_attack.has("shots"):
				b_work.next -= step
				if b_work.next <= 0.0:
					var spec: Dictionary = b_attack.shots
					b_work.next = float(spec.every)
					var extra := spec.duplicate()
					extra["aimed"] = true
					_volley(extra, 0, 0.0)
			if b_work.t <= 0.0:
				pull = { }
				_rest()
		"dive":
			var mark: Dictionary = b_work.spot
			if b_work.t > 0.0:
				b_work.t -= step
				b_pos = b_pos.move_toward(p_pos, 5.4 * step)
				_keep_boss()
				mark.p = b_pos
				mark.t = 1.0
			else:
				b_work.lock -= step
				mark.total = float(b_attack.lock)
				mark.t = maxf(0.0, b_work.lock)
				if b_work.lock <= 0.0:
					b_hidden = false
					b_shield = false
					_drop_marks()
					_slam_at(b_pos, float(b_attack.radius), 0.0)
					_rest()
		_:
			_rest()


func _plan_charge() -> void:
	var dir := (p_pos - b_pos).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.DOWN
	var path := charge_path(b_pos, dir, int(b_attack.get("bounces", 0)))
	b_work.path = path
	b_face = dir.angle()
	if b_work.marks.size() != path.size() - 1:
		_drop_marks()
		for i in range(path.size() - 1):
			_mark({ "shape": "band", "a": path[i], "b": path[i + 1], "w": b_radius * 1.8 })
	else:
		for i in range(path.size() - 1):
			b_work.marks[i].a = path[i]
			b_work.marks[i].b = path[i + 1]


## Trajet d'une charge jusqu'au mur, avec ses rebonds. Chaque rebond se rabat vers le joueur.
func charge_path(from: Vector2, dir: Vector2, bounces: int) -> Array[Vector2]:
	var limit := ARENA - b_radius - 0.15
	var at := from
	if at.length() > limit - 0.05:
		at = at.normalized() * (limit - 0.05)
	var points: Array[Vector2] = [at]
	for i in range(bounces + 1):
		var along := at.dot(dir)
		var reach := -along + sqrt(maxf(0.0, along * along - (at.length_squared() - limit * limit)))
		var hit := at + dir * maxf(0.5, reach)
		if hit.length() > limit:
			hit = hit.normalized() * limit
		points.append(hit)
		var normal := -hit.normalized()
		var toward := (p_pos - hit).normalized()
		dir = (dir.bounce(normal) + toward * 0.9).normalized()
		if dir.dot(normal) < 0.25:
			dir = (dir + normal * 0.6).normalized()
		at = hit
	return points


func _act_charge(step: float) -> void:
	var path: Array = b_work.path
	var index: int = b_work.i
	var goal: Vector2 = path[index + 1]
	var start: Vector2 = path[index]
	b_pos = b_pos.move_toward(goal, float(b_attack.speed) * step)
	if goal.distance_to(start) > 0.05:
		b_face = (goal - start).angle()
	if p_pos.distance_to(b_pos) < b_radius + 0.5:
		_hurt(b_pos, 15.0, "charge")
	if b_pos.distance_to(goal) > 0.01:
		return
	_shake(0.5)
	_snd("stomp", 0.7, 1.0, 0.15)
	_burst(_at(b_pos + Vector2.from_angle(b_face) * b_radius, 0.8), info.arena.floor[0], 14, 6.0, 0.2)
	b_work.i = index + 1
	if b_work.i < path.size() - 1:
		return
	b_work.left -= 1
	if b_work.left > 0:
		b_state = "windup"
		b_time = float(b_attack.get("gap", 0.5))
		b_total = b_time
		_plan_charge()
	else:
		_rest()


func _plan_lines() -> void:
	var amount := int(b_attack.get("count", 3))
	var gap: float = b_attack.get("gap", 0.2)
	var aim := (p_pos - b_pos).angle()
	for i in range(amount):
		var a := Vector2.ZERO
		var b := Vector2.ZERO
		if b_attack.get("from", "boss") == "boss":
			var dir := Vector2.from_angle(aim + (i - (amount - 1) * 0.5) * float(b_attack.get("fan", 0.35)))
			a = b_pos + dir * b_radius * 0.8
			b = b_pos + dir * float(b_attack.get("length", 11.0))
		else:
			var through := p_pos + p_vel * 0.3
			if i > 0:
				through += Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.6, 3.2)
			through = through.limit_length(ARENA - 1.0)
			var dir := Vector2.from_angle(rng.randf() * PI)
			var along := through.dot(dir)
			var half := sqrt(maxf(0.0, along * along - (through.length_squared() - ARENA * ARENA)))
			a = through + dir * (-along - half)
			b = through + dir * (-along + half)
		var delay := b_time + i * gap
		marks.append({ "id": _uid(), "shape": "band", "a": a, "b": b, "w": float(b_attack.get("width", 0.9)), "t": delay, "total": delay, "hurt": true, "threat": true, "manual": false, "look": b_attack.get("look", ""), "push": 9.0, "sound": b_attack.get("sound", "") })
	b_work.wait = (amount - 1) * gap + 0.15


func _cone_hit() -> void:
	var mark: Dictionary = b_work.cone
	var dir: float = mark.dir
	var reach: float = b_attack.reach
	var half: float = b_attack.half
	var look: String = b_attack.get("look", "")
	if in_sector(p_pos, b_pos, dir, half, reach):
		_hurt(b_pos, float(b_attack.get("push", 10.0)), "cône")
	marks.append({ "id": _uid(), "shape": "sector", "p": b_pos, "r": reach, "dir": dir, "half": half, "t": 0.22, "total": 0.22, "hurt": false, "threat": false, "manual": false, "blast": true, "look": look, "push": 0.0 })
	for i in range(5):
		var spot := b_pos + Vector2.from_angle(dir + rng.randf_range(-half, half)) * rng.randf_range(b_radius, reach)
		_burst(_at(spot, 0.6), LOOK_COLORS.get(look, DANGER), 5, 4.0, 0.16)
	if b_attack.has("leave"):
		var spec: Dictionary = b_attack.leave
		var amount := int(spec.get("count", 1))
		for i in range(amount):
			_add_zone(b_pos + Vector2.from_angle(dir + rng.randf_range(-half, half) * 0.7) * lerpf(b_radius + 1.5, reach - 0.8, (i + 0.5) / amount), spec, 0.35)
	_snd(b_attack.get("sound", "roar"), 0.7)
	_shake(0.4)
	b_work.sweeps -= 1
	if over:
		return
	if b_work.sweeps > 0:
		b_state = "windup"
		b_time = float(b_attack.get("gap", 0.5))
		b_total = b_time
		b_work.marks = []
		b_work.cone = _mark({ "shape": "sector", "p": b_pos, "r": reach, "dir": (p_pos - b_pos).angle(), "half": half })
	else:
		_rest()


func in_sector(point: Vector2, apex: Vector2, dir: float, half: float, reach: float) -> bool:
	var to := point - apex
	if to.length() > reach + 0.25:
		return false
	return to.length() < 0.6 or absf(wrapf(to.angle() - dir, -PI, PI)) <= half + 0.06


func _volley(spec: Dictionary, wave: int, base: float) -> void:
	var amount := int(spec.get("bullets", 8))
	var aim := (p_pos - b_pos).angle()
	for i in range(amount):
		var angle := base + i * TAU / amount + wave * float(spec.get("spin", 0.0))
		if spec.get("aimed", false):
			var spread: float = spec.get("spread", 0.4)
			angle = aim + (lerpf(-spread, spread, i / float(amount - 1)) if amount > 1 else 0.0)
		var dir := Vector2.from_angle(angle)
		shots.append({ "id": _uid(), "p": b_pos + dir * (b_radius + 0.1), "v": dir * float(spec.get("speed", 6.0)), "r": float(spec.get("size", 0.32)), "life": float(spec.get("life", 5.0)), "age": 0.0,
			"look": spec.get("look", ""), "bounce": int(spec.get("bounce", 0)), "split": float(spec.get("split", 0.0)), "back": float(spec.get("back", 0.0)) })
	_snd(spec.get("sound", "whoosh"), 0.4, 1.0 + 0.05 * wave, 0.1)


func _add_ring(center: Vector2, start: float, speed: float, look: String) -> void:
	rings.append({ "id": _uid(), "c": center, "r": start, "speed": speed, "max": center.length() + ARENA + 0.5, "width": 0.55, "harmless": false, "done": false, "look": look })
	_shake(0.35)


## Un objet qui tombe sur une marque. "lobbed" : il part du boss en cloche au lieu de tomber du ciel.
func _add_fall(target: Vector2, spec: Dictionary, delay: float, lobbed: bool) -> void:
	target = target.limit_length(ARENA - 0.6)
	var labels: Array = spec.get("labels", [])
	var mark := { "id": _uid(), "shape": "disc", "p": target, "r": float(spec.get("radius", 1.4)), "t": delay, "total": delay, "hurt": true, "threat": true, "manual": false, "drop": true,
		"look": spec.get("look", ""), "push": 8.0, "leave": spec.get("leave", { }), "label": labels[rng.randi_range(0, labels.size() - 1)] if not labels.is_empty() else "", "sound": spec.get("sound", "") }
	if lobbed:
		mark["from"] = b_pos
	marks.append(mark)


func _add_zone(center: Vector2, spec: Dictionary, arm: float) -> void:
	zones.append({ "id": _uid(), "p": center.limit_length(ARENA - 0.4), "r": float(spec.get("radius", 1.5)), "arm": arm, "total": arm, "life": float(spec.get("life", 4.0)),
		"hurt": spec.get("hurt", true), "slow": float(spec.get("slow", 1.0)), "look": spec.get("look", "") })


func _teleport_spot(where: String) -> Vector2:
	if where == "behind":
		return (p_pos - p_face * (b_radius + 2.4)).limit_length(ARENA - b_radius - 0.3)
	return _far_spot()


func _far_spot() -> Vector2:
	if info.move == "orbit":
		return (-p_pos.normalized() if p_pos.length() > 0.5 else Vector2.UP) * float(info.orbit)
	var away := -p_pos.normalized() if p_pos.length() > 1.0 else (b_pos - p_pos + Vector2(0, -0.01)).normalized()
	return away.rotated(rng.randf_range(-0.6, 0.6)) * (ARENA - b_radius - 2.0)


func _blink(to: Vector2) -> void:
	_burst(_at(b_pos, 1.5), info.color, 16, 5.0)
	b_pos = to
	_keep_boss()
	_burst(_at(b_pos, 1.5), info.color, 16, 5.0)
	_flash(_at(b_pos, 2.0), info.color, 5.0, 8.0)
	_snd("glitch", 0.5)
	_keep_in()


## Le boss en a pris plein la tête : il repousse le mineur et va se placer ailleurs.
func _escape() -> void:
	b_grit = 0.0
	b_attack = { }
	var gap := p_pos - b_pos
	if gap.length() < b_radius + 3.5:
		p_push = (gap.normalized() if gap.length() > 0.05 else Vector2.DOWN) * (20.0 if info.escape == "shove" else 14.0)
	rings.append({ "id": _uid(), "c": b_pos, "r": b_radius, "speed": 16.0, "max": b_radius + 5.0, "width": 0.4, "harmless": true, "done": true, "look": "push" })
	_snd("whoosh", 0.5, 0.7)
	_shake(0.25)
	match info.escape:
		"shove":
			_choose()
		"teleport":
			_blink(_far_spot())
			_choose()
		"dash":
			var to := _far_spot()
			_fly(to, clampf(b_pos.distance_to(to) / 24.0, 0.25, 0.7), 0.0, false)
		_:
			_fly(_far_spot(), 0.8, 3.4, false)


func _fly(to: Vector2, time: float, high: float, slam: bool) -> void:
	b_state = "flight"
	b_shield = true
	b_work = { "from": b_pos, "to": to, "t": 0.0, "time": maxf(0.05, time), "high": high, "slam": slam, "marks": [] }
	b_time = time
	b_total = time
	if slam:
		_mark({ "shape": "disc", "p": to, "r": float(b_attack.radius) })
	elif high > 0.0:
		_mark({ "shape": "disc", "p": to, "r": b_radius + 0.4, "threat": false })


func _tick_flight(step: float) -> void:
	b_work.t += step
	var k := clampf(float(b_work.t) / float(b_work.time), 0.0, 1.0)
	var from: Vector2 = b_work.from
	var to: Vector2 = b_work.to
	b_pos = from.lerp(to, k)
	b_lift = sin(k * PI) * float(b_work.high)
	if to.distance_to(from) > 0.1:
		b_face = lerp_angle(b_face, (p_pos - b_pos).angle(), 0.1)
	for mark: Dictionary in b_work.marks:
		mark.t = (1.0 - k) * float(b_work.time)
	if k < 1.0:
		return
	b_lift = 0.0
	b_shield = false
	var slam: bool = b_work.slam
	var high: float = b_work.high
	_drop_marks()
	if slam:
		_slam_at(b_pos, float(b_attack.radius), float(b_attack.get("ring", 0.0)))
		_rest()
	else:
		if high > 0.0:
			_shake(0.35)
			_snd("stomp", 0.5, 1.1)
			_burst(_at(b_pos, 0.3), info.arena.floor[0], 12, 4.0, 0.18)
		_keep_in()
		_choose()


func _slam_at(center: Vector2, radius: float, ring: float) -> void:
	marks.append({ "id": _uid(), "shape": "disc", "p": center, "r": radius, "t": 0.25, "total": 0.25, "hurt": false, "threat": false, "manual": false, "blast": true, "look": "", "push": 0.0 })
	if p_pos.distance_to(center) < radius + 0.2:
		_hurt(center, 14.0, "écrasement")
	_keep_in()
	_shake(0.7)
	_snd("stomp", 0.8, 0.8)
	_snd("quake", 0.4)
	_burst(_at(center, 0.4), info.arena.floor[0], 26, 7.0, 0.24)
	_flash(_at(center, 1.0), info.color, 5.0, 9.0)
	if ring > 0.0 and not over:
		_add_ring(center, b_radius, ring, "rock")


# --- Dangers -----------------------------------------------------------------------

func _tick_hazards(dt: float) -> void:
	for i in range(shots.size() - 1, -1, -1):
		var shot := shots[i]
		shot.age += dt
		shot.life -= dt
		var p: Vector2 = shot.p
		var v: Vector2 = shot.v
		if float(shot.split) > 0.0 and float(shot.age) >= float(shot.split):
			for side: float in [-0.32, 0.32]:
				var twin := shot.duplicate()
				twin.id = _uid()
				twin.v = v.rotated(side)
				twin.split = 0.0
				shots.append(twin)
			_burst(_at(p, 0.7), LOOK_COLORS.get(shot.look, DANGER), 3, 2.0, 0.1)
			shots.remove_at(i)
			continue
		if float(shot.back) > 0.0 and float(shot.age) >= float(shot.back):
			var home := b_pos - p
			v = v.move_toward(home.normalized() * 11.0, dt * 34.0)
			if float(shot.age) > float(shot.back) + 0.3 and home.length() < b_radius + 0.4:
				shots.remove_at(i)
				continue
		p += v * dt
		if p.length() > ARENA - float(shot.r) and v.dot(p) > 0.0 and int(shot.bounce) > 0:
			v = v.bounce(p.normalized())
			shot.bounce -= 1
			_snd("land", 0.2, 1.4, 0.1)
		shot.p = p
		shot.v = v
		if p.distance_to(p_pos) < float(shot.r) + 0.32 and _hurt(p - v * 0.1, 7.0, "projectile") and float(shot.back) <= 0.0:
			shots.remove_at(i)
		elif float(shot.life) <= 0.0 or p.length() > ARENA + 1.2:
			shots.remove_at(i)
		if over:
			return
	for i in range(rings.size() - 1, -1, -1):
		var ring := rings[i]
		ring.r += float(ring.speed) * dt
		if not ring.done and absf(p_pos.distance_to(ring.c) - float(ring.r)) < float(ring.width) * 0.5 + 0.3 and _hurt(ring.c, 6.0, "onde"):
			ring.done = true
		if float(ring.r) > float(ring.max):
			rings.remove_at(i)
		if over:
			return
	for i in range(marks.size() - 1, -1, -1):
		var mark := marks[i]
		if mark.manual:
			continue
		mark.t -= dt
		if float(mark.t) <= 0.0:
			marks.remove_at(i)
			_impact(mark)
			if over:
				return
	for beam in beams:
		if beam.warn:
			continue
		beam.angle += float(beam.turn) * dt
		if beam_hits(p_pos, beam, 0.28):
			_hurt(b_pos, 9.0, "rayon")
			if over:
				return
	for i in range(zones.size() - 1, -1, -1):
		var zone := zones[i]
		if float(zone.arm) > 0.0:
			zone.arm -= dt
			continue
		zone.life -= dt
		if float(zone.life) <= 0.0:
			zones.remove_at(i)
		elif zone.hurt and p_pos.distance_to(zone.p) < float(zone.r) - 0.1:
			_hurt(zone.p, 8.0, "zone")
			if over:
				return


func beam_hits(point: Vector2, beam: Dictionary, margin: float) -> bool:
	var dir := Vector2.from_angle(beam.angle)
	var to := point - b_pos
	var along := to.dot(dir)
	return along > b_radius * 0.6 and along < ARENA * 2.2 and absf(to.dot(dir.orthogonal())) < float(beam.width) * 0.5 + margin


func inside_mark(mark: Dictionary, point: Vector2, margin: float = 0.0) -> bool:
	match mark.shape:
		"band":
			var a: Vector2 = mark.a
			var b: Vector2 = mark.b
			var along := b - a
			var length := along.length()
			if length < 0.01:
				return false
			var dir := along / length
			var to := point - a
			var s := to.dot(dir)
			return s > -margin and s < length + margin and absf(to.dot(dir.orthogonal())) < float(mark.w) * 0.5 + margin
		"sector":
			return in_sector(point, mark.p, mark.dir, float(mark.half) + margin * 0.15, float(mark.r) + margin)
		_:
			return point.distance_to(mark.p) < float(mark.r) + margin


func _impact(mark: Dictionary) -> void:
	if mark.get("blast", false) or mark.get("quiet", false):
		return
	var look: String = mark.get("look", "")
	var color: Color = LOOK_COLORS.get(look, DANGER)
	var center: Vector2 = mark.p if mark.shape != "band" else ((mark.a as Vector2) + (mark.b as Vector2)) * 0.5
	if mark.hurt and inside_mark(mark, p_pos, 0.2):
		_hurt(center if mark.shape != "band" else p_pos + (mark.b - mark.a).orthogonal().normalized(), float(mark.push), mark.get("cause", "chute" if mark.shape == "disc" else "ligne"))
	var gone := mark.duplicate()
	gone.id = _uid()
	gone.t = 0.2
	gone.total = 0.2
	gone.hurt = false
	gone.threat = false
	gone.blast = true
	gone.drop = false
	gone.label = ""
	marks.append(gone)
	if mark.shape == "band":
		for k in range(6):
			_burst(_at((mark.a as Vector2).lerp(mark.b, (k + 0.5) / 6.0), 0.5), color, 4, 4.0, 0.16)
	else:
		_burst(_at(center, 0.5), color, 12, 5.0, 0.2)
		if look == "fire":
			_flash(_at(center, 1.0), color, 4.0, 6.0)
	_shake(0.18)
	_snd(mark.get("sound", "land"), 0.45 * clampf(1.3 - p_pos.distance_to(center) / 12.0, 0.3, 1.0), 1.0, 0.1, 0.12)
	var leave: Dictionary = mark.get("leave", { })
	if not leave.is_empty() and mark.shape == "disc":
		_add_zone(center, leave, 0.3)


func _tick_minions(dt: float) -> void:
	for i in range(minions.size() - 1, -1, -1):
		var minion := minions[i]
		minion.flash = maxf(0.0, float(minion.flash) - dt)
		minion.bite = maxf(0.0, float(minion.bite) - dt)
		var push: Vector2 = minion.push
		push = push.move_toward(Vector2.ZERO, dt * 25.0)
		minion.push = push
		var p: Vector2 = minion.p
		p += push * dt
		if float(minion.daze) > 0.0:
			minion.daze -= dt
		else:
			var to := p_pos - p
			var want := to.normalized()
			for other in minions:
				var apart: Vector2 = p - other.p
				if other.id != minion.id and apart.length() < 1.1 and apart.length() > 0.001:
					want += apart.normalized() * 0.8
			p += want.limit_length(1.0) * float(minion.speed) * dt
			minion.face = to.angle()
			if to.length() < float(minion.r) + 0.75:
				# Elle se ramasse, mord là où elle visait, puis reprend son souffle : le temps de la taper ou de s'écarter.
				minion.daze = BITE_TIME + 0.8
				minion.bite = BITE_TIME
				marks.append({ "id": _uid(), "shape": "disc", "p": p + to.limit_length(0.45), "r": float(minion.r) + 0.5, "t": BITE_TIME, "total": BITE_TIME, "hurt": true, "threat": true, "manual": false,
					"look": "bite", "push": 9.0, "sound": "munch", "owner": minion.id, "cause": "bestiole" })
		var off := p - b_pos
		if b_solid() and off.length() < b_radius + float(minion.r):
			p = b_pos + (off.normalized() if off.length() > 0.01 else Vector2.DOWN) * (b_radius + float(minion.r))
		minion.p = p.limit_length(ARENA - 0.5)
		if over:
			return


func _damage_minion(minion: Dictionary, amount: float) -> void:
	minion.hp -= amount
	minion.flash = 0.12
	minion.daze = maxf(float(minion.daze), 0.25)
	var away: Vector2 = minion.p - p_pos
	minion.push += away.normalized() * 5.0
	_burst(_at(minion.p, 0.5), info.color, 4, 3.0, 0.1)
	if float(minion.hp) > 0.0:
		return
	for i in range(minions.size() - 1, -1, -1):
		if minions[i].id == minion.id:
			minions.remove_at(i)
	for i in range(marks.size() - 1, -1, -1):
		if marks[i].get("owner", 0) == minion.id:
			marks.remove_at(i)
	_burst(_at(minion.p, 0.5), info.color, 12, 5.0, 0.16)
	_snd("squeak", 0.45, 1.3, 0.1)


# --- Ce que le mineur a apporté : pierres et objets -----------------------------------

func _tick_allies(dt: float) -> void:
	for i in range(bolts.size() - 1, -1, -1):
		var bolt := bolts[i]
		bolt.life -= dt
		bolt.age += dt
		var p: Vector2 = bolt.p
		var v: Vector2 = bolt.v
		var armed: bool = not bolt.home or float(bolt.age) > 0.25
		if bolt.home and armed:
			v = v.move_toward((b_pos - p).normalized() * 16.0, dt * 90.0)
		p += v * dt
		bolt.p = p
		bolt.v = v
		var gone: bool = float(bolt.life) <= 0.0
		for minion in minions.duplicate():
			if not bolt.done.has(minion.id) and p.distance_to(minion.p) < float(minion.r) + float(bolt.r):
				bolt.done[minion.id] = true
				_damage_minion(minion, bolt.dmg)
		if armed and not bolt.done.has(0) and b_solid() and p.distance_to(b_pos) < b_radius + float(bolt.r):
			bolt.done[0] = true
			damage_boss(bolt.dmg, p, false, STONE_COLORS.get(bolt.look, Color.WHITE))
			gone = gone or bolt.home
		if gone:
			bolts.remove_at(i)
		if over:
			return
	for i in range(bombs.size() - 1, -1, -1):
		var bomb := bombs[i]
		bomb.t += dt
		if float(bomb.t) >= 1.0:
			bombs.remove_at(i)
			_explode(bomb.to)
			if over:
				return
	if not pet.is_empty():
		_tick_pet(dt)
		if over:
			return
	for i in range(coins.size() - 1, -1, -1):
		var coin := coins[i]
		coin.life -= dt
		var v: Vector2 = coin.v
		var p: Vector2 = coin.p
		var to := p_pos - p
		v = v.move_toward(Vector2.ZERO, dt * 9.0)
		if to.length() < 2.4:
			v += to.normalized() * dt * 45.0
		p = (p + v * dt).limit_length(ARENA - 0.4)
		coin.v = v
		coin.p = p
		if to.length() < 0.7:
			gold += int(coin.worth)
			_snd("coin", 0.28, 1.0 + (gold % 5) * 0.06, 0.06, 0.05)
			coins.remove_at(i)
		elif float(coin.life) <= 0.0:
			coins.remove_at(i)
	if b_burn > 0.0 and not b_shield:
		b_burn -= dt
		_burn_acc += dt
		if _burn_acc >= 0.5:
			_burn_acc -= 0.5
			var steam := b_chill > 0.0 and count("larme") > 0
			if steam:
				# Feu sur boss mouillé : la vapeur.
				_snd("steam", 0.3, 1.2, 0.1, 0.3)
				_burst(_at(b_pos, float(info.height) * 0.6), Color("f2fbff"), 8, 3.0, 0.2)
			damage_boss(0.225 * count("braise") * (1.0 + count("merguez")) * (2.0 if steam else 1.0) * power, b_pos + Vector2.from_angle(rng.randf() * TAU) * b_radius * 0.8, false, STONE_COLORS.braise)
	if over or count("merguez") <= 0:
		return
	_grill_acc += dt
	if _grill_acc >= 0.5:
		_grill_acc -= 0.5
		for minion in minions.duplicate():
			if p_pos.distance_to(minion.p) < 1.7:
				_burst(_at(minion.p, 0.6), STONE_COLORS.merguez, 4, 2.0, 0.1)
				_damage_minion(minion, 0.4 * power * count("merguez"))


func _explode(at: Vector2) -> void:
	_burst(_at(at, 0.6), Data.GOLD, 30, 9.0, 0.26)
	_burst(_at(at, 0.6), Color("ff7a2a"), 24, 7.0, 0.3)
	_flash(_at(at, 1.2), Color("ffb45e"), 12.0, 14.0)
	_shake(0.8)
	_snd("boom", 0.85)
	marks.append({ "id": _uid(), "shape": "disc", "p": at, "r": BOMB_RADIUS, "t": 0.25, "total": 0.25, "hurt": false, "threat": false, "manual": false, "blast": true, "look": "fire", "push": 0.0 })
	for minion in minions.duplicate():
		if at.distance_to(minion.p) < BOMB_RADIUS + float(minion.r):
			_damage_minion(minion, BOMB_DAMAGE * power)
	if b_solid() and at.distance_to(b_pos) < BOMB_RADIUS + b_radius:
		damage_boss(BOMB_DAMAGE * power, b_pos + (at - b_pos).limit_length(b_radius), true)
	if at.distance_to(p_pos) < BOMB_RADIUS * 0.9:
		if count("alu") > 0:
			_number(_at(p_pos, 1.8), "ILS ne m'auront pas.", STONE_COLORS.alu)
		else:
			_hurt(at, 14.0, "dynamite")


func _tick_pet(dt: float) -> void:
	pet.wait -= dt
	pet.bite = maxf(0.0, float(pet.bite) - dt)
	var p: Vector2 = pet.p
	var goal := p_pos - p_face * 0.9 + p_face.orthogonal() * 0.5
	var radius := 0.0
	var victim: Dictionary = { }
	var best := 8.0
	for minion in minions:
		if p.distance_to(minion.p) < best:
			best = p.distance_to(minion.p)
			victim = minion
	if not victim.is_empty():
		goal = victim.p
		radius = victim.r
	elif not b_shield and b_solid():
		goal = b_pos
		radius = b_radius
	else:
		radius = -1.0
	var gap := p.distance_to(goal) - maxf(0.0, radius)
	if gap > 0.35:
		p = p.move_toward(goal, minf(gap - 0.3, 7.5 * dt))
	pet.p = p
	if radius >= 0.0 and gap <= 0.6 and float(pet.wait) <= 0.0:
		pet.wait = 1.1 / count("trilobite")
		pet.bite = 0.2
		_snd("munch", 0.25, 1.5, 0.1, 0.2)
		if not victim.is_empty():
			_damage_minion(victim, 0.5 * power)
		else:
			damage_boss(0.5 * power, p, false, STONE_COLORS.trilobite)


# --- Parole --------------------------------------------------------------------------

func _say(text: String, hold: float = 0.0) -> void:
	speech = text
	speech_time = hold if hold > 0.0 else 1.8 + text.length() * 0.055
	speech_count += 1
	_snd("blabla", 0.3, 0.8 + 0.07 * Defs.ORDER.find(id), 0.1, 0.5)


func _tick_talk(dt: float) -> void:
	if over:
		return
	speech_time = maxf(0.0, speech_time - dt)
	_taunt_wait -= dt
	if _taunt_wait > 0.0 or speech_time > 0.0 or not (b_state in ["idle", "rest", "windup"]):
		return
	_taunt_wait = rng.randf_range(7.0, 10.5)
	if _taunts.is_empty():
		_taunts = info.lines.taunt.duplicate()
		for i in range(_taunts.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var swap = _taunts[i]
			_taunts[i] = _taunts[j]
			_taunts[j] = swap
		if elapsed < 3.0:
			# La première réplique est toujours la plus connue du boss.
			_taunts.erase(info.lines.taunt[0])
			_taunts.append(info.lines.taunt[0])
	_say(_taunts.pop_back())


# --- Effets : appelés par les règles, joués seulement s'il y a une image -------------------

func _snd(sound: String, level: float = 1.0, pitch: float = 1.0, spread: float = 0.06, gap: float = 0.07) -> void:
	if sound == "" or sfx == null or _clock - float(_sounded.get(sound, -9.0)) < gap:
		return
	_sounded[sound] = _clock
	sfx.play(sound, level, pitch * (1.0 + rng.randf_range(-spread, spread)))


func _shake(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


func _burst(at: Vector3, color: Color, amount: int, force: float = 4.0, size: float = 0.16) -> void:
	for i in range(amount):
		if _chips.size() >= 360:
			_chips.pop_front()
		var angle := randf() * TAU
		_chips.append({
			"p": at + Vector3(randf_range(-0.2, 0.2), randf_range(-0.1, 0.3), randf_range(-0.2, 0.2)),
			"v": Vector3(cos(angle), randf_range(0.5, 1.6), sin(angle)) * force * randf_range(0.35, 1.0),
			"s": size * randf_range(0.5, 1.25), "t": randf_range(0.45, 1.0), "r": randf() * TAU, "c": color.lightened(randf() * 0.25),
		})


func _flash(at: Vector3, color: Color, energy: float, reach: float) -> void:
	if _flash_queue.size() < 8:
		_flash_queue.append([at, color, energy, reach])


func _number(at: Vector3, text: String, color: Color, big: bool = false) -> void:
	if _number_queue.size() < 16:
		_number_queue.append([at, text, color, big])


# --- Commandes -----------------------------------------------------------------------

func read_input() -> Dictionary:
	var move := Vector2.ZERO
	if InputMap.has_action("gauche") and InputMap.has_action("droite") and InputMap.has_action("haut") and InputMap.has_action("bas"):
		move = Input.get_vector("gauche", "droite", "haut", "bas")
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	var aim := p_face
	if stick.length() > 0.35:
		aim = stick
	elif _time - _mouse_time < 3.0 or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		aim = mouse_ground() - p_pos
	elif move.length() > 0.3:
		aim = move
	var item := ""
	for i in range(ITEMS.size()):
		if _queued.has("objet%d" % (i + 1)):
			item = ITEMS[i]
	var out := {
		"move": move, "aim": aim, "use": item, "dodge": _queued.has("sauter"),
		"attack": Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or (InputMap.has_action("creuser") and Input.is_action_pressed("creuser")),
	}
	_queued.clear()
	return out


## Point du sol sous le curseur.
func mouse_ground() -> Vector2:
	if camera == null or not is_inside_tree():
		return p_pos + p_face
	var point := get_viewport().get_mouse_position()
	var origin := camera.project_ray_origin(point)
	var ray := camera.project_ray_normal(point)
	if absf(ray.y) < 0.001:
		return p_pos + p_face
	var hit := origin - ray * (origin.y / ray.y)
	return Vector2(hit.x, hit.z)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse_time = _time
	if InputMap.has_action("sauter") and event.is_action_pressed("sauter"):
		_queued["sauter"] = true
	for i in range(ITEMS.size()):
		var action := "objet%d" % (i + 1)
		if InputMap.has_action(action):
			if event.is_action_pressed(action):
				_queued[action] = true
		elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_1 + i:
			_queued[action] = true


func _pace() -> float:
	return 0.25 if over and won and ending > END_WIN - END_SLOW else 1.0


func _physics_process(delta: float) -> void:
	if not _done and stage != null:
		tick(delta * _pace(), bot.call(self, delta) if bot.is_valid() else read_input())


# --- Image -----------------------------------------------------------------------------

func _build() -> void:
	stage = Node3D.new()
	add_child(stage)
	live = Defs.build_arena(id, stage, ARENA)
	boss_node = Node3D.new()
	stage.add_child(boss_node)
	parts = Defs.build_body(id, boss_node)
	_jitter_base.clear()
	for cube: Node3D in parts.get("jitter", []):
		_jitter_base.append(cube.position)
	_build_hero()
	_build_fx()
	var look: Dictionary = info.arena
	var sun := DirectionalLight3D.new()
	sun.light_color = look.sun
	sun.light_energy = look.sun_energy
	sun.rotation_degrees = Vector3(-54, -38, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	sun.shadow_blur = 1.4
	stage.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.light_color = look.fill
	fill.light_energy = 0.4
	fill.rotation_degrees = Vector3(-28, 145, 0)
	stage.add_child(fill)
	environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = look.sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = look.ambient
	environment.ambient_light_energy = look.ambient_energy
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.0
	environment.tonemap_white = 6.0
	environment.glow_enabled = true
	environment.glow_intensity = 0.6
	environment.glow_bloom = 0.02
	environment.glow_hdr_threshold = 1.15
	environment.ssao_enabled = true
	environment.ssao_radius = 0.8
	environment.ssao_intensity = 1.6
	environment.fog_enabled = true
	environment.fog_light_color = look.fog
	environment.fog_density = look.fog_density
	environment.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = environment
	stage.add_child(world)
	camera = Camera3D.new()
	camera.fov = 40.0
	camera.far = 300.0
	stage.add_child(camera)
	camera.current = true
	_update_camera(1.0)
	hud = Hud.new()
	add_child(hud)
	hud.setup(self)


func _build_hero() -> void:
	hero = Node3D.new()
	stage.add_child(hero)
	hero_body = Node3D.new()
	hero_body.position.y = 0.67
	hero_body.scale = Vector3.ONE * 1.5
	hero.add_child(hero_body)
	var suit := Shapes.material(Color("2b8a8f"))
	var skin := Shapes.material(Color("ffd2b0"), 0.7)
	var dark := Shapes.material(Color("2a1a30"))
	var wood := Shapes.material(Color("8a5a3c"))
	Shapes.pill(hero_body, 0.19, 0.46, Vector3(0, -0.1, 0), suit)
	Shapes.box(hero_body, Vector3(0.4, 0.07, 0.3), Vector3(0, -0.2, 0), wood)
	Shapes.ball(hero_body, 0.2, Vector3(0, 0.19, 0), skin)
	for x: float in [-0.075, 0.075]:
		Shapes.ball(hero_body, 0.032, Vector3(x, 0.2, 0.185), dark)
	Shapes.ball(hero_body, 0.045, Vector3(0, 0.145, 0.2), Shapes.material(Color("f0a988"), 0.7))
	var shell := Shapes.material(Data.HOT.darkened(0.12), 0.45)
	Defs.dome(hero_body, 0.23, Vector3(0, 0.25, 0), shell)
	Defs.cyl(hero_body, 0.27, 0.28, 0.03, Vector3(0, 0.25, 0), shell)
	Shapes.ball(hero_body, 0.05, Vector3(0, 0.35, 0.21), Shapes.material(Color("fff2c4"), 0.3, 1.0))
	for x: float in [-0.09, 0.09]:
		hero_legs.append(Shapes.box(hero_body, Vector3(0.11, 0.16, 0.14), Vector3(x, -0.36, 0), dark))
	hero_arm = Node3D.new()
	hero_arm.position = Vector3(0, -0.02, 0)
	hero_body.add_child(hero_arm)
	Shapes.ball(hero_arm, 0.07, Vector3(0.22, 0, 0.16), skin)
	Shapes.box(hero_arm, Vector3(0.05, 0.05, 0.72), Vector3(0.22, 0, 0.48), wood)
	var steel := Shapes.material(Color("dfeef2"), 0.25, 0.3, 0.4)
	for side: float in [-1.0, 1.0]:
		var blade := Shapes.box(hero_arm, Vector3(0.3, 0.07, 0.09), Vector3(0.22 + side * 0.14, 0, 0.84), steel)
		blade.rotation.y = side * 0.4
	var ring := Defs.torus(hero, 0.5, 0.58, Vector3(0, 0.05, 0), Defs.glow(Data.MINT, 1.3))
	ring.scale.y = 0.2
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hero_arc = _plane(2, Data.MINT)
	hero_arc.position.y = 0.07
	hero_arc.scale = Vector3(REACH, 1.0, REACH)
	hero_arc.rotation.y = -PI / 2.0
	(hero_arc.material_override as ShaderMaterial).set_shader_parameter("half_angle", 1.1)
	hero.add_child(hero_arc)
	hero_lamp = OmniLight3D.new()
	hero_lamp.light_color = Color("ffe6c0")
	hero_lamp.light_energy = 0.6
	hero_lamp.omni_range = 6.0
	hero_lamp.position = Vector3(0, 2.6, 0.6)
	hero.add_child(hero_lamp)
	if not pet.is_empty():
		_pet_node = Node3D.new()
		stage.add_child(_pet_node)
		var plate := Shapes.material(STONE_COLORS.trilobite, 0.4, 0.5)
		for i in range(4):
			Shapes.ball(_pet_node, 0.26 - i * 0.04, Vector3(0, 0.2, 0.2 - i * 0.19), plate, 0.3)


func _plane(shape: int, color: Color) -> MeshInstance3D:
	if _plane_mesh == null:
		_plane_mesh = PlaneMesh.new()
		_plane_mesh.size = Vector2(2, 2)
	var node := MeshInstance3D.new()
	node.mesh = _plane_mesh
	node.material_override = Defs.mark_material(shape, color)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func _build_fx() -> void:
	var surface := Shapes.material(Color.WHITE, 0.7)
	surface.vertex_color_use_as_albedo = true
	surface.emission_enabled = true
	surface.emission = Color.WHITE
	surface.emission_energy_multiplier = 0.25
	_chip_mesh = MultiMesh.new()
	_chip_mesh.transform_format = MultiMesh.TRANSFORM_3D
	_chip_mesh.use_colors = true
	_chip_mesh.mesh = Shapes.gem_mesh(3, 0.5)
	_chip_mesh.instance_count = 360
	_chip_mesh.visible_instance_count = 0
	var chips := MultiMeshInstance3D.new()
	chips.multimesh = _chip_mesh
	chips.material_override = surface
	chips.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chips.custom_aabb = AABB(Vector3(-40, -10, -40), Vector3(80, 50, 80))
	stage.add_child(chips)
	for i in range(6):
		var light := OmniLight3D.new()
		light.light_energy = 0.0
		light.visible = false
		stage.add_child(light)
		_lights.append(light)
	for i in range(16):
		var label := Label3D.new()
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.font = Defs.font()
		label.font_size = 72
		label.outline_size = 22
		label.outline_modulate = Data.NIGHT
		label.pixel_size = 0.0085
		label.render_priority = 3
		label.visible = false
		stage.add_child(label)
		_labels.append(label)


func head_point() -> Vector3:
	return Vector3(b_pos.x, float(info.height) + b_lift + float(info.get("hover", 0.0)) - _sink * float(info.height), b_pos.y)


func _process(delta: float) -> void:
	if stage == null or info.is_empty():
		return
	_time += delta
	fx_red = move_toward(fx_red, 0.0, delta * 2.2)
	fx_white = move_toward(fx_white, 0.0, delta * 1.6)
	trauma = move_toward(trauma, 0.0, delta * 1.6)
	var dt := 0.0 if freeze > 0.0 else delta * _pace()
	_animate_hero(dt)
	_animate_boss(dt)
	_animate_arena(dt)
	_sync(dt)
	_update_fx(dt)
	_update_camera(delta)


func _animate_hero(dt: float) -> void:
	hero.position = _at(p_pos)
	var turn := atan2(p_roll_dir.x, p_roll_dir.y) if p_roll > 0.0 else atan2(p_face.x, p_face.y)
	_hero_turn = lerp_angle(_hero_turn, turn, minf(1.0, dt * 22.0))
	hero_body.rotation.y = _hero_turn
	var down := over and not won
	if down:
		hero_body.rotation.x = move_toward(hero_body.rotation.x, -PI / 2.0, dt * 7.0)
		hero_body.position.y = move_toward(hero_body.position.y, 0.3, dt * 2.0)
	elif p_roll > 0.0:
		hero_body.rotation.x = (1.0 - p_roll / ROLL_TIME) * TAU
		hero_body.position.y = 0.5
	else:
		hero_body.rotation.x = 0.0
		hero_body.position.y = 0.67 + absf(sin(_time * 13.0)) * 0.06 * clampf(p_vel.length() / 4.0, 0.0, 1.0)
	var walk := clampf(p_vel.length() / 4.0, 0.0, 1.0) if p_roll <= 0.0 else 0.0
	for i in range(hero_legs.size()):
		var stride := sin(_time * 15.0 + i * PI)
		hero_legs[i].position.z = stride * 0.11 * walk
		hero_legs[i].position.y = -0.36 + maxf(0.0, stride) * 0.06 * walk
	var k := p_swing / 0.2
	hero_arm.rotation.y = lerpf(-1.5, 1.5, k) if k > 0.0 else lerp_angle(hero_arm.rotation.y, 0.55, minf(1.0, dt * 12.0))
	hero_arm.rotation.x = -0.25 if k > 0.0 else 0.0
	hero_body.visible = p_safe <= 0.0 or over or fmod(_time, 0.14) < 0.09
	var arc := hero_arc.material_override as ShaderMaterial
	hero_arc.rotation.y = -p_face.angle()
	hero_arc.visible = not over and p_roll <= 0.0
	arc.set_shader_parameter("fill", 1.0 if k > 0.3 else 0.0)
	arc.set_shader_parameter("tint", Color(1, 1, 1, 0.9) if k > 0.3 else Color(Data.MINT, 0.22))
	hero_lamp.light_energy = 0.6 + (0.7 if p_coffee > 0.0 else 0.0)
	if p_coffee > 0.0 and randf() < dt * 14.0:
		_burst(_at(p_pos, 1.4), Color("fff6ea"), 1, 1.2, 0.08)
	if _pet_node:
		var at: Vector2 = pet.p
		_pet_node.position = _at(at, absf(sin(_time * 9.0)) * 0.08)
		var ahead := (b_pos - at) if at.distance_to(b_pos) > 0.1 else Vector2.UP
		_pet_node.rotation.y = atan2(ahead.x, ahead.y)
		_pet_node.scale = Vector3.ONE * (1.0 + float(pet.bite) * 2.5)


func _animate_boss(dt: float) -> void:
	var kind: String = b_attack.get("kind", "")
	var wind := clampf(1.0 - b_time / maxf(0.01, b_total), 0.0, 1.0) if b_state == "windup" else 0.0
	var resting := b_state == "rest"
	var hover: float = info.get("hover", 0.0)
	var sink := 0.0
	if kind == "dive":
		sink = wind if b_state == "windup" else (1.0 if b_hidden else 0.0)
	_sink = move_toward(_sink, sink, dt * 5.0)
	_pop = move_toward(_pop, 0.0, dt * 1.6)
	if b_state == "gloat":
		_pop = absf(sin(_time * 9.0)) * 0.12
	var dying := over and won
	boss_node.visible = not (dying and b_hidden)
	var shake := Vector3.ZERO
	if b_flash > 0.0 or dying:
		shake = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * (0.16 if dying else 0.07)
	elif wind > 0.6:
		shake = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * 0.035
	boss_node.position = _at(b_pos, b_lift + (hover + sin(_time * 2.0) * 0.12 if hover > 0.0 else 0.0) - _sink * (float(info.height) + 0.6)) + shake
	boss_node.rotation.y = lerp_angle(boss_node.rotation.y, PI / 2.0 - b_face, minf(1.0, dt * 10.0))
	var breath := sin(_time * (8.0 if resting else 2.3)) * (0.035 if resting else 0.022)
	var tall := 1.0 + breath - wind * 0.14 + _pop + (0.12 if b_state == "act" and kind in ["cone", "ring", "volley"] else 0.0)
	var wide := 1.0 - breath * 0.5 + wind * 0.1 + _pop * 0.5
	boss_node.scale = boss_node.scale.lerp(Vector3(wide, tall, wide), minf(1.0, dt * 14.0))
	if dt > 0.0:
		_b_speed = lerpf(_b_speed, b_pos.distance_to(_b_prev) / dt, 0.2)
	_b_prev = b_pos
	var moving := clampf(_b_speed / 3.0, 0.0, 1.0)
	var body: Node3D = parts.body
	var lean := -0.16 * wind + (0.16 if b_state == "act" else 0.0) + (0.13 if resting else 0.0)
	if not parts.has("spin"):
		body.rotation.x = lerpf(body.rotation.x, lean, minf(1.0, dt * 8.0))
		body.rotation.z = sin(_time * 1.3) * 0.02 + (sin(_time * 30.0) * 0.05 if b_flash > 0.0 else 0.0)
	var talking := speech_time > 0.0 and fmod(_time, 0.5) < 0.38
	var open := (0.2 + absf(sin(_time * 15.0)) * 0.35) if talking else 0.0
	if kind in ["cone", "volley", "beam", "lob"] and b_state in ["windup", "act"]:
		open = maxf(open, 0.25 + wind * 0.5)
	if parts.has("jaw"):
		var jaw: Node3D = parts.jaw
		jaw.rotation.x = lerpf(jaw.rotation.x, open, minf(1.0, dt * 20.0))
	if parts.has("head"):
		var head: Node3D = parts.head
		head.rotation.x = lerpf(head.rotation.x, -0.22 * wind + sin(_time * 1.7) * 0.04 + (0.2 if resting else 0.0), minf(1.0, dt * 8.0))
	var arms: Array = parts.get("arms", [])
	for i in range(arms.size()):
		var arm: Node3D = arms[i]
		arm.rotation.x = lerpf(arm.rotation.x, -1.5 * wind - (0.5 if b_state == "act" else 0.0) + sin(_time * 2.0 + i * 2.0) * 0.06, minf(1.0, dt * 12.0))
	var arms_t: Array = parts.get("arms_t", [])
	for i in range(arms_t.size()):
		var arm: Node3D = arms_t[i]
		arm.rotation.z = sin(_time * 3.0 + i * PI) * 0.1 + (1.0 if i == 0 else -1.0) * wind * 0.7
	var arms_z: Array = parts.get("arms_z", [])
	for i in range(arms_z.size()):
		var arm: Node3D = arms_z[i]
		var thrust := -0.5 * wind + (0.9 if b_state == "act" and kind == "line" else 0.0)
		arm.position.z = lerpf(arm.position.z, 0.1 + thrust, minf(1.0, dt * 18.0))
		arm.rotation.x = sin(_time * 6.0 + i * PI) * 0.1 * (1.0 - wind)
	var legs: Array = parts.get("legs", [])
	for i in range(legs.size()):
		var leg: Node3D = legs[i]
		leg.rotation.x = sin(_time * 17.0 + i * 2.1) * 0.5 * moving
	var wings: Array = parts.get("wings", [])
	for i in range(wings.size()):
		var wing: Node3D = wings[i]
		var side := -1.0 if i == 0 else 1.0
		wing.rotation.z = side * (0.2 + sin(_time * (10.0 if b_lift > 0.3 else 3.0)) * 0.2 + wind * 0.45)
	if parts.has("spin"):
		var spin: Node3D = parts.spin
		if b_state == "act" and kind == "charge":
			spin.rotation.x += float(b_attack.speed) * dt / b_radius
		elif b_state == "flight":
			spin.rotation.x += dt * 7.0
		else:
			spin.rotation.x = lerp_angle(spin.rotation.x, lean, minf(1.0, dt * 5.0))
	for node: Node3D in parts.get("orbit", []):
		node.rotation.y += dt * 1.6
	var cubes: Array = parts.get("jitter", [])
	if not cubes.is_empty():
		_jitter_time -= dt
		if _jitter_time <= 0.0:
			_jitter_time = 0.09
			var wild := 0.5 if b_state in ["windup", "phase"] or dying else 0.12
			for i in range(cubes.size()):
				var cube: Node3D = cubes[i]
				var base: Vector3 = _jitter_base[i]
				cube.position = base + (Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.35 if randf() < wild else Vector3.ZERO)
	var lit := b_flash > 0.0 or (dying and fmod(_time, 0.16) < 0.08)
	if lit or _flashing:
		_flashing = lit
		var k := 1.0 if lit else 0.0
		for entry: Array in parts.mats:
			var surface: StandardMaterial3D = entry[0]
			surface.emission_enabled = entry[1] or lit
			surface.emission = (entry[2] as Color).lerp(Color.WHITE, k * 0.8)
			surface.emission_energy_multiplier = lerpf(float(entry[3]), maxf(float(entry[3]), 0.45), k)
	if b_burn > 0.0 and randf() < dt * 16.0:
		_burst(head_point() + Vector3(randf_range(-1, 1), -randf() * 2.0, randf_range(-1, 1)) * b_radius * 0.7, STONE_COLORS.braise, 1, 1.5, 0.12)
	if b_chill > 0.0 and randf() < dt * 10.0:
		_burst(head_point() + Vector3(randf_range(-1, 1), -randf() * 2.0, randf_range(-1, 1)) * b_radius * 0.7, STONE_COLORS.larme, 1, 1.0, 0.1)


func _animate_arena(dt: float) -> void:
	for entry: Array in live.get("spin", []):
		(entry[0] as Node3D).rotation.y += float(entry[1]) * dt
	for entry: Array in live.get("bob", []):
		var node: Node3D = entry[0]
		if not node.has_meta("base"):
			node.set_meta("base", node.position.y)
		if entry.size() > 3:
			node.rotation.z = sin(_time * float(entry[2])) * 0.35
		else:
			node.position.y = float(node.get_meta("base")) + absf(sin(_time * float(entry[2]) + node.position.x)) * float(entry[1])
	for entry: Array in live.get("flicker", []):
		var light: OmniLight3D = entry[0]
		light.light_energy = float(entry[1]) * (0.85 + 0.15 * sin(_time * 7.0 + light.position.x * 3.0) + randf_range(-0.04, 0.04))
	for entry: Array in live.get("orbit", []):
		var node: Node3D = entry[0]
		var angle := _time * float(entry[2])
		node.position = Vector3(cos(angle) * float(entry[1]), float(entry[3]) + sin(_time * 2.0) * 0.05, sin(angle) * float(entry[1]))
		node.rotation.y = -angle - PI


func _adopt(key: int, node: Node3D) -> Node3D:
	stage.add_child(node)
	_nodes[key] = node
	return node


## Fait correspondre un nœud à chaque projectile, marque, zone ou petit ennemi des règles.
func _sync(dt: float) -> void:
	_seen.clear()
	for shot in shots:
		var node: Node3D = _nodes.get(shot.id)
		if node == null:
			node = Node3D.new()
			Defs.build_shot(shot.look, shot.r, node)
			_adopt(shot.id, node)
		_seen[shot.id] = true
		node.position = _at(shot.p, 0.8 + (absf(sin(float(shot.age) * 7.0)) * 0.5 if int(shot.bounce) > 0 or shot.look == "wool" else 0.0))
		if shot.look == "paper":
			node.rotation.y += dt * 9.0
		elif shot.look == "teeth":
			node.rotation.y = atan2(shot.v.x, shot.v.y)
			node.scale.y = 0.7 + absf(sin(_time * 22.0)) * 0.5
		else:
			node.rotation += Vector3(4.0, 6.0, 2.0) * dt
	for ring in rings:
		var node: Node3D = _nodes.get(ring.id)
		if node == null:
			node = _make_ring(ring)
		_seen[ring.id] = true
		var r: float = ring.r
		node.position = _at(ring.c, 0.0)
		var wall: MeshInstance3D = node.get_child(0)
		wall.scale = Vector3(r, 1.0, r)
		var ground: MeshInstance3D = node.get_child(1)
		ground.scale = Vector3(r + 0.3, 1.0, r + 0.3)
		(ground.material_override as ShaderMaterial).set_shader_parameter("inner", 1.0 - 0.75 / maxf(1.0, r + 0.3))
		var fade := clampf((float(ring.max) - r) / 2.0, 0.0, 1.0)
		wall.transparency = 1.0 - fade
		ground.transparency = 1.0 - fade
	for mark in marks:
		var node: Node3D = _nodes.get(mark.id)
		if node == null:
			node = _make_mark(mark)
		_seen[mark.id] = true
		_show_mark(mark, node)
	for beam in beams:
		var node: Node3D = _nodes.get(beam.id)
		if node == null:
			node = _make_beam(beam)
		_seen[beam.id] = true
		node.position = _at(b_pos, 0.0)
		node.rotation.y = -float(beam.angle)
		var warn: bool = beam.warn
		(node.get_child(1) as Node3D).visible = not warn
		(node.get_child(2) as Node3D).visible = not warn
		(node.get_child(1) as Node3D).scale = Vector3(1.0, 0.85 + randf() * 0.3, 0.85 + randf() * 0.3)
		var ground := (node.get_child(0) as MeshInstance3D).material_override as ShaderMaterial
		ground.set_shader_parameter("fill", 0.0 if warn else 1.0)
		ground.set_shader_parameter("tint", Color(DANGER, 0.55 + 0.3 * sin(_time * 18.0)) if warn else Color(DANGER, 0.9))
	for zone in zones:
		if zone.look == "none":
			continue
		var node: Node3D = _nodes.get(zone.id)
		if node == null:
			node = _make_zone(zone)
		_seen[zone.id] = true
		var armed: bool = float(zone.arm) <= 0.0
		var warn: MeshInstance3D = node.get_child(0)
		var body: Node3D = node.get_child(1)
		warn.visible = not armed
		(warn.material_override as ShaderMaterial).set_shader_parameter("fill", 1.0 - float(zone.arm) / maxf(0.01, float(zone.total)))
		body.visible = armed
		var size := clampf(float(zone.life) * 2.0, 0.0, 1.0)
		body.scale = body.scale.lerp(Vector3.ONE * size, minf(1.0, dt * 10.0)) if armed else Vector3.ONE * 0.2
		var gear: Dictionary = node.get_meta("parts")
		for i in range(gear.flames.size()):
			(gear.flames[i] as Node3D).scale.y = 0.8 + 0.4 * sin(_time * 12.0 + i * 1.7)
		for ring: Node3D in gear.spin:
			ring.rotation.y += dt * 3.0
	for minion in minions:
		var node: Node3D = _nodes.get(minion.id)
		if node == null:
			node = Node3D.new()
			node.set_meta("parts", Defs.build_minion(minion.look, node))
			node.scale = Vector3.ONE * 0.1
			_adopt(minion.id, node)
		_seen[minion.id] = true
		var dazed: bool = float(minion.daze) > 0.0
		node.position = _at(minion.p, 0.0 if dazed else absf(sin(_time * 11.0 + float(minion.id))) * 0.16)
		node.rotation.y = lerp_angle(node.rotation.y, PI / 2.0 - float(minion.face), minf(1.0, dt * 10.0))
		var biting: bool = float(minion.bite) > 0.0
		node.scale = node.scale.lerp(Vector3(1.45, 0.9, 1.45) if biting else Vector3.ONE * 1.25, minf(1.0, dt * (16.0 if biting else 8.0)))
		var gear: Dictionary = node.get_meta("parts")
		for i in range(gear.legs.size()):
			(gear.legs[i] as Node3D).rotation.x = sin(_time * 22.0 + i * 1.8) * (0.0 if dazed else 0.6)
		var lit: bool = float(minion.flash) > 0.0
		if lit != node.get_meta("lit", false):
			node.set_meta("lit", lit)
			for entry: Array in gear.mats:
				var surface: StandardMaterial3D = entry[0]
				surface.emission_enabled = entry[1] or lit
				surface.emission = Color.WHITE if lit else entry[2]
				surface.emission_energy_multiplier = 0.6 if lit else float(entry[3])
	for bolt in bolts:
		var node: Node3D = _nodes.get(bolt.id)
		if node == null:
			node = Node3D.new()
			var color: Color = STONE_COLORS.get(bolt.look, Color.WHITE)
			if bolt.look == "echo":
				var wave := Shapes.ball(node, 0.7, Vector3.ZERO, Defs.glow(color, 2.2, 0.75))
				wave.scale = Vector3(1.3, 0.25, 0.35)
			else:
				Defs.gem(node, 4, 0.22, Vector3.ZERO, Defs.glow(color, 2.4))
			_adopt(bolt.id, node)
		_seen[bolt.id] = true
		node.position = _at(bolt.p, 0.9)
		node.rotation.y = atan2(bolt.v.x, bolt.v.y)
	for bomb in bombs:
		var node: Node3D = _nodes.get(bomb.id)
		if node == null:
			node = _make_bomb(bomb)
		_seen[bomb.id] = true
		var k := clampf(float(bomb.t) / 0.5, 0.0, 1.0)
		var from: Vector2 = bomb.from
		var stick: Node3D = node.get_child(1)
		stick.position = _at(from.lerp(bomb.to, k) - (bomb.to as Vector2), 0.25 + sin(k * PI) * 2.6 + (1.0 - k) * 0.8)
		stick.rotation.z += dt * 9.0 * (1.0 - k)
		var area := (node.get_child(0) as MeshInstance3D).material_override as ShaderMaterial
		area.set_shader_parameter("fill", float(bomb.t))
		(stick.get_child(1) as Node3D).scale = Vector3.ONE * (0.7 + 0.6 * absf(sin(_time * 30.0)))
	for coin in coins:
		var node: Node3D = _nodes.get(coin.id)
		if node == null:
			node = Node3D.new()
			Defs.gem(node, 8, 0.17, Vector3.ZERO, Shapes.material(Color("ffc94f"), 0.2, 0.9, 0.5))
			_adopt(coin.id, node)
		_seen[coin.id] = true
		node.position = _at(coin.p, 0.3 + absf(sin(float(coin.life) * 6.0)) * 0.25)
		node.rotation.y += dt * 6.0
	for key: int in _nodes.keys():
		if not _seen.has(key):
			(_nodes[key] as Node3D).queue_free()
			_nodes.erase(key)


func _make_ring(ring: Dictionary) -> Node3D:
	var node := Node3D.new()
	var harmless: bool = ring.harmless
	var color: Color = LOOK_COLORS.get(ring.look, DANGER)
	var wall := CylinderMesh.new()
	wall.top_radius = 1.0
	wall.bottom_radius = 1.0
	wall.height = 0.35 if harmless else 0.9
	wall.radial_segments = 72
	wall.rings = 1
	wall.cap_top = false
	wall.cap_bottom = false
	var surface := Defs.glow(color.lerp(DANGER, 0.0 if harmless else 0.45), 1.8, 0.4 if harmless else 0.7)
	var side := Shapes.piece(node, wall, Vector3(0, wall.height * 0.5, 0), surface)
	side.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ground := _plane(1, Color.WHITE if harmless else DANGER)
	ground.position.y = 0.06
	node.add_child(ground)
	return _adopt(ring.id, node)


func _make_mark(mark: Dictionary) -> Node3D:
	var node := Node3D.new()
	var shape: int = { "disc": 0, "ring": 1, "sector": 2, "band": 3 }[mark.shape]
	node.add_child(_plane(shape, DANGER))
	if mark.get("drop", false):
		var drop := Node3D.new()
		Defs.build_drop(mark.look, mark.r, drop)
		node.add_child(drop)
		node.set_meta("drop", drop)
	var words: String = mark.get("label", "")
	if words != "":
		var label := Defs.text(node, words, Vector3(0, 1.3, 0), 0.4, Color("fff6ea"))
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.render_priority = 2
	return _adopt(mark.id, node)


func _show_mark(mark: Dictionary, node: Node3D) -> void:
	var plane: MeshInstance3D = node.get_child(0)
	var surface := plane.material_override as ShaderMaterial
	var k := clampf(1.0 - float(mark.t) / maxf(0.01, float(mark.total)), 0.0, 1.0)
	var blast: bool = mark.get("blast", false)
	var color := DANGER if mark.threat else (DANGER.lerp(Data.GOLD, 0.55) if mark.get("warn", false) else Color(info.color).lerp(Color.WHITE, 0.5))
	if blast:
		color = Color(LOOK_COLORS.get(mark.look, Color("fff2d8"))).lerp(Color.WHITE, 0.5)
	surface.set_shader_parameter("fill", 1.0 if blast else k)
	surface.set_shader_parameter("tint", Color(color, (1.0 - k) if blast else (0.7 if mark.threat else 0.5) + 0.3 * k))
	surface.set_shader_parameter("boost", 3.0 if blast else 1.7)
	match mark.shape:
		"band":
			var a: Vector2 = mark.a
			var b: Vector2 = mark.b
			var along := b - a
			node.position = _at((a + b) * 0.5, 0.05)
			node.rotation.y = -along.angle()
			plane.scale = Vector3(maxf(0.1, along.length() * 0.5), 1.0, float(mark.w) * 0.5)
			surface.set_shader_parameter("aspect", along.length() / maxf(0.1, float(mark.w)))
		"sector":
			node.position = _at(mark.p, 0.05)
			node.rotation.y = -float(mark.dir)
			plane.scale = Vector3(float(mark.r), 1.0, float(mark.r))
			surface.set_shader_parameter("half_angle", float(mark.half))
		_:
			var r: float = float(mark.r) * (1.0 + (0.07 * sin(_time * 12.0) if mark.shape == "ring" else 0.0))
			node.position = _at(mark.p, 0.05)
			plane.scale = Vector3(r, 1.0, r)
	if node.has_meta("drop"):
		var drop: Node3D = node.get_meta("drop")
		var left := 1.0 - k
		if mark.has("from"):
			var from: Vector2 = mark.from
			var here := from.lerp(mark.p, k) - (mark.p as Vector2)
			drop.position = Vector3(here.x, 2.2 * left + sin(k * PI) * 5.0, here.y)
		else:
			drop.position = Vector3(0, left * left * 22.0, 0)
		drop.rotation.y += 0.05


func _make_beam(beam: Dictionary) -> Node3D:
	var node := Node3D.new()
	var length := ARENA * 2.2
	var width: float = beam.width
	var start := b_radius * 0.6
	var color: Color = LOOK_COLORS.get(beam.look, DANGER)
	var ground := _plane(3, DANGER)
	ground.position = Vector3(start + length * 0.5, 0.05, 0)
	ground.scale = Vector3(length * 0.5, 1.0, width * 0.5)
	(ground.material_override as ShaderMaterial).set_shader_parameter("aspect", length / width)
	node.add_child(ground)
	var mouth: Vector3 = parts.get("mouth", Vector3(0, 1.5, 1.0))
	var high := minf(1.3, mouth.y)
	var core := Shapes.box(node, Vector3(length, 0.4, width * 0.5), Vector3(start + length * 0.5, high, 0), Defs.glow(color.lerp(Color.WHITE, 0.5), 3.0))
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var halo := Shapes.box(node, Vector3(length, 0.9, width), Vector3(start + length * 0.5, high, 0), Defs.glow(color, 1.0, 0.35))
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return _adopt(beam.id, node)


func _make_zone(zone: Dictionary) -> Node3D:
	var node := Node3D.new()
	var warn := _plane(0, DANGER if zone.hurt else Color(LOOK_COLORS.get(zone.look, Color.WHITE)))
	warn.position.y = 0.05
	warn.scale = Vector3(float(zone.r), 1.0, float(zone.r))
	node.add_child(warn)
	var body := Node3D.new()
	node.add_child(body)
	node.set_meta("parts", Defs.build_zone(zone.look, zone.r, body))
	node.position = _at(zone.p, 0.0)
	return _adopt(zone.id, node)


func _make_bomb(bomb: Dictionary) -> Node3D:
	var node := Node3D.new()
	node.position = _at(bomb.to, 0.0)
	var area := _plane(0, Data.GOLD)
	area.position.y = 0.06
	area.scale = Vector3(BOMB_RADIUS, 1.0, BOMB_RADIUS)
	node.add_child(area)
	var stick := Node3D.new()
	node.add_child(stick)
	Defs.cyl(stick, 0.14, 0.14, 0.6, Vector3.ZERO, Shapes.material(Color("d8322a"), 0.5, 0.3), 10)
	Shapes.ball(stick, 0.12, Vector3(0, 0.42, 0), Defs.glow(Color("ffe27a"), 3.0))
	return _adopt(bomb.id, node)


func _update_fx(dt: float) -> void:
	var k := 0
	for i in range(_chips.size() - 1, -1, -1):
		var chip := _chips[i]
		chip.t -= dt
		if float(chip.t) <= 0.0:
			_chips.remove_at(i)
			continue
		var v: Vector3 = chip.v
		var p: Vector3 = chip.p
		v.y -= 16.0 * dt
		p += v * dt
		if p.y < 0.08 and v.y < 0.0 and Vector2(p.x, p.z).length() < ARENA:
			p.y = 0.08
			v = Vector3(v.x * 0.5, -v.y * 0.35, v.z * 0.5)
		chip.v = v
		chip.p = p
		chip.r += dt * 7.0
	for chip in _chips:
		var size: float = float(chip.s) * minf(1.0, float(chip.t) * 4.0)
		_chip_mesh.set_instance_transform(k, Transform3D(Basis(Vector3(0.6, 0.64, 0.48).normalized(), chip.r).scaled(Vector3.ONE * size), chip.p))
		_chip_mesh.set_instance_color(k, chip.c)
		k += 1
	_chip_mesh.visible_instance_count = k
	for entry: Array in _flash_queue:
		var light := _lights[_light_next]
		_light_next = (_light_next + 1) % _lights.size()
		light.position = entry[0]
		light.light_color = entry[1]
		light.light_energy = entry[2]
		light.omni_range = entry[3]
		light.visible = true
	_flash_queue.clear()
	for light in _lights:
		if light.visible:
			light.light_energy = move_toward(light.light_energy, 0.0, dt * maxf(6.0, light.light_energy * 6.0))
			light.visible = light.light_energy > 0.02
	for entry: Array in _number_queue:
		var label := _labels[_label_next]
		_label_next = (_label_next + 1) % _labels.size()
		label.text = entry[1]
		label.modulate = entry[2]
		label.position = (entry[0] as Vector3) + Vector3(randf_range(-0.55, 0.55), randf_range(0.0, 0.7), 0.0)
		label.scale = Vector3.ONE * (1.7 if entry[3] else 1.0)
		label.set_meta("life", 1.2 if entry[3] else 0.75)
		label.visible = true
	_number_queue.clear()
	for label in _labels:
		if label.visible:
			var life: float = float(label.get_meta("life")) - dt
			label.set_meta("life", life)
			label.position.y += dt * 1.6
			label.modulate.a = clampf(life * 3.0, 0.0, 1.0)
			label.outline_modulate.a = label.modulate.a
			label.visible = life > 0.0


func _update_camera(delta: float) -> void:
	var middle := p_pos.lerp(b_pos, 0.44).limit_length(6.0)
	var far := 19.5 + clampf(p_pos.distance_to(b_pos) - 6.0, 0.0, 12.0) * 0.62
	if over and won:
		middle = p_pos.lerp(b_pos, 0.8)
		far = 15.0
	_cam_focus = _cam_focus.lerp(Vector3(middle.x, 0.6, middle.y), 1.0 - exp(-delta * 4.0))
	_cam_far = lerpf(_cam_far, far, 1.0 - exp(-delta * 2.5))
	var pitch := deg_to_rad(55.0)
	var at := _cam_focus + Vector3(0, sin(pitch), cos(pitch)) * _cam_far
	var look := _cam_focus
	if intro > 0.0:
		var k := 1.0 - intro / INTRO
		var angle := lerpf(-0.95, 0.6, k)
		var heart := Vector3(b_pos.x, float(info.height) * 0.55, b_pos.y)
		var orbit := heart + Vector3(sin(angle), 0.2, cos(angle)) * (b_radius * 2.4 + 5.5)
		var blend := smoothstep(0.76, 1.0, k)
		at = orbit.lerp(at, blend)
		look = heart.lerp(look, blend)
	var jolt := trauma * trauma
	camera.transform = Transform3D(Basis.looking_at(look - at, Vector3.UP), at)
	camera.rotate_object_local(Vector3.BACK, randf_range(-1.0, 1.0) * jolt * 0.035)
	camera.h_offset = randf_range(-1.0, 1.0) * jolt * 0.5
	camera.v_offset = randf_range(-1.0, 1.0) * jolt * 0.5


# --- Affichage par-dessus : barre du boss, casques, objets, répliques ----------------------

class Hud extends CanvasLayer:
	const Data = preload("res://data.gd")
	const Ui = preload("res://ui.gd")
	const LIES := ["999 %", "-12 %", "NaN", "undefined", "∞ %", "0x7F %", "null"]

	var fight: Node3D
	var root: Control
	var paint: Control
	var boss_name: Label
	var boss_note: Label
	var card_name: Label
	var card_title: Label
	var card_skip: Label
	var card_extra: Label
	var bubble: PanelContainer
	var bubble_text: Label
	var hint: Label
	var banner: Label
	var banner_sub: Label
	var dialog: PanelContainer
	var heavy: Font # gardée ici : une police créée pendant le dessin serait libérée avant d'être affichée
	var shown := 1.0
	var _time := 0.0
	var _said := -1
	var _froze := 0
	var _dialog_time := 0.0
	var _lie := "999 %"
	var _lie_time := 0.0
	var _lie_fill := 1.0
	var _card := 1.0

	func setup(owner_fight: Node3D) -> void:
		fight = owner_fight
		heavy = Ui.font(true)
		root = Control.new()
		root.theme = Ui.theme()
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(root)
		root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		paint = Control.new()
		paint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(paint)
		paint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		paint.draw.connect(_draw_all)
		boss_name = _text(22, Control.PRESET_CENTER_TOP, Vector2(-324, 8), 440, true)
		boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		boss_name.text = str(fight.info.name).to_upper()
		boss_name.add_theme_color_override("font_color", Color(fight.info.color).lightened(0.35))
		boss_note = _text(17, Control.PRESET_CENTER_TOP, Vector2(84, 12), 240)
		boss_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		hint = _text(18, Control.PRESET_CENTER_BOTTOM, Vector2(-420, -128), 840)
		hint.text = "Clic gauche : pioche      %s : roulade      %s %s %s %s : objets" % [_key("sauter", "Espace"), _key("objet1", "1"), _key("objet2", "2"), _key("objet3", "3"), _key("objet4", "4")]
		hint.add_theme_color_override("font_color", Data.SOFT)
		card_name = _text(78, Control.PRESET_CENTER, Vector2(-620, 60), 1240, true)
		card_name.text = str(fight.info.name).to_upper()
		card_name.add_theme_color_override("font_color", Color(fight.info.color).lightened(0.3))
		card_name.add_theme_constant_override("outline_size", 22)
		card_title = _text(28, Control.PRESET_CENTER, Vector2(-620, 168), 1240)
		card_title.text = fight.info.title
		card_title.add_theme_constant_override("outline_size", 12)
		card_extra = _text(20, Control.PRESET_CENTER, Vector2(-620, 214), 1240)
		card_extra.add_theme_color_override("font_color", Data.GOLD)
		if fight.overtime > 0:
			card_extra.text = "Heures sup n° %d : plus solide, plus pressé, toujours pas augmenté." % fight.overtime
		elif fight.tries >= 2:
			card_extra.text = "Tentative n° %d. Il a pitié. C'est vexant." % (fight.tries + 1)
		card_skip = _text(16, Control.PRESET_BOTTOM_RIGHT, Vector2(-330, -34), 310)
		card_skip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		card_skip.text = "%s : passer" % _key("sauter", "Espace")
		card_skip.add_theme_color_override("font_color", Data.SOFT)
		banner = _text(72, Control.PRESET_CENTER, Vector2(-620, -150), 1240, true)
		banner.add_theme_constant_override("outline_size", 22)
		banner.visible = false
		banner_sub = _text(26, Control.PRESET_CENTER, Vector2(-620, -44), 1240)
		banner_sub.visible = false
		bubble = PanelContainer.new()
		bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bubble.add_theme_stylebox_override("panel", Ui.box(Color(1, 0.98, 0.95, 0.97), 14, 12, Color(fight.info.color).darkened(0.1)))
		bubble.visible = false
		root.add_child(bubble)
		bubble_text = Ui.label(bubble, "", 19, Data.NIGHT)
		bubble_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dialog = PanelContainer.new()
		dialog.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dialog.add_theme_stylebox_override("panel", Ui.box(Color("f0f0f0"), 4, 14, Color("7a7a7a")))
		dialog.visible = false
		root.add_child(dialog)
		var lines := Ui.stack(dialog, 6)
		Ui.label(lines, "Geode Shift ne répond pas", 17, Color("101010"), true)
		Ui.label(lines, "Si vous fermez le programme, le boss gagne.", 15, Color("303030"))
		var buttons := Ui.stack(lines, 8, true)
		buttons.alignment = BoxContainer.ALIGNMENT_END
		for word: String in ["Attendre", "Pleurer"]:
			var fake := PanelContainer.new()
			fake.add_theme_stylebox_override("panel", Ui.box(Color("e0e0e0"), 3, 6, Color("8a8a8a")))
			buttons.add_child(fake)
			Ui.label(fake, word, 14, Color("101010"))

	func _key(action: String, fallback: String) -> String:
		return Ui.key(action) if InputMap.has_action(action) else fallback

	func _text(size: int, preset: int, offset: Vector2, width: float, heavy: bool = false) -> Label:
		var label := Ui.label(root, "", size, Data.INK, heavy)
		label.set_anchors_preset(preset)
		label.offset_left = offset.x
		label.offset_top = offset.y
		label.offset_right = offset.x + width
		label.offset_bottom = offset.y + size * 1.5
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_constant_override("outline_size", 8)
		label.add_theme_color_override("font_outline_color", Color(Data.DEEP, 0.9))
		return label

	func _process(delta: float) -> void:
		if fight == null or fight.info.is_empty() or fight.camera == null:
			return
		_time += delta
		var part := clampf(fight.b_hp / fight.b_max, 0.0, 1.0)
		shown = maxf(part, move_toward(shown, part, delta * 0.35))
		var opening: bool = fight.intro > 0.0
		_card = move_toward(_card, 1.0 if opening and fight.intro > 0.35 else 0.0, delta * 4.0)
		card_name.modulate.a = _card
		card_title.modulate.a = clampf(_card * 2.0 - (1.0 if fight.intro > fight.INTRO - 0.5 else 0.0), 0.0, 1.0)
		card_skip.modulate.a = _card
		card_extra.modulate.a = card_title.modulate.a
		card_name.scale = Vector2.ONE * (1.0 + 0.25 * clampf((fight.intro - (fight.INTRO - 0.25)) * 4.0, 0.0, 1.0))
		card_name.pivot_offset = card_name.size * 0.5
		var playing: bool = not opening and not fight.over
		boss_name.visible = not opening
		boss_note.visible = not opening
		hint.visible = playing and fight.elapsed < 7.0
		hint.modulate.a = clampf(7.0 - fight.elapsed, 0.0, 1.0)
		if fight.info.get("liar", false):
			_lie_time -= delta
			if _lie_time <= 0.0:
				_lie_time = randf_range(0.5, 1.6)
				_lie = LIES[randi_range(0, LIES.size() - 1)]
				_lie_fill = randf_range(-0.3, 1.5) if randf() < 0.45 else part
			boss_note.text = _lie
		else:
			boss_note.text = "Phase %d sur 3" % (fight.phase + 1)
		if fight.speech_count != _said:
			_said = fight.speech_count
			bubble_text.text = fight.speech
			bubble_text.custom_minimum_size.x = clampf(fight.speech.length() * 10.5, 110.0, 420.0)
		bubble.visible = fight.speech_time > 0.0 and not opening
		if bubble.visible:
			# Chaque image : la hauteur du texte n'est connue qu'une image après son changement.
			bubble.size = Vector2.ZERO
			var head: Vector2 = fight.camera.unproject_position(fight.head_point() + Vector3(0, 0.5, 0)) * _ratio()
			var goal := head - Vector2(bubble.size.x * 0.5, bubble.size.y + 8.0)
			goal = goal.clamp(Vector2(14, 76), root.size - bubble.size - Vector2(14, 110))
			var me: Vector2 = fight.camera.unproject_position(fight.hero.global_position + Vector3(0, 0.8, 0)) * _ratio()
			if Rect2(goal, bubble.size).grow(34.0).has_point(me):
				# Le mineur est dessous : la bulle se pousse, au-dessus de lui si elle peut, sinon en dessous.
				goal.y = me.y - bubble.size.y - 60.0 if me.y - bubble.size.y - 60.0 > 76.0 else me.y + 70.0
			bubble.position = goal if bubble.position == Vector2.ZERO else bubble.position.lerp(goal, minf(1.0, delta * 14.0))
			bubble.modulate.a = clampf(fight.speech_time * 4.0, 0.0, 1.0)
		if fight.freezes != _froze:
			_froze = fight.freezes
			_dialog_time = 1.5
			dialog.position = Vector2(randf_range(0.2, 0.6) * root.size.x, randf_range(0.25, 0.55) * root.size.y)
		_dialog_time -= delta
		dialog.visible = _dialog_time > 0.0 and playing
		if fight.over and not banner.visible and fight.ending < (fight.END_WIN - fight.END_SLOW if fight.won else fight.END_LOSE - 0.5):
			banner.visible = true
			banner_sub.visible = true
			banner.text = "LICENCIÉ POUR FAUTE GRAVE" if fight.won else "ACCIDENT DU TRAVAIL"
			banner.add_theme_color_override("font_color", Data.MINT if fight.won else Data.HOT)
			banner.add_theme_font_size_override("font_size", 62 if fight.won else 72)
			banner_sub.text = "%s quitte l'entreprise." % fight.info.name if fight.won else "%s garde son poste. Pas toi." % fight.info.name
		paint.queue_redraw()

	func _ratio() -> Vector2:
		return root.size / Vector2(fight.get_viewport().get_visible_rect().size)

	func _helmet(center: Vector2, full: bool, unit: float = 1.0) -> void:
		var color := Data.HOT if full else Color("4a3a55")
		var dome := PackedVector2Array()
		for k in range(13):
			dome.append(center + Vector2(cos(PI + k * PI / 12.0), sin(PI + k * PI / 12.0)) * 15.0 * unit)
		paint.draw_colored_polygon(dome, color)
		paint.draw_rect(Rect2(center + Vector2(-18, 0) * unit, Vector2(36, 5) * unit), color.lightened(0.15))
		if full:
			paint.draw_circle(center + Vector2(0, -7) * unit, 4.0 * unit, Color("fff2c4"))

	func _draw_all() -> void:
		var wide := paint.size.x
		var high := paint.size.y
		var font := Ui.theme().default_font
		var opening: bool = fight.intro > 0.0
		# Bandes de cinéma pendant la présentation.
		if _card > 0.01:
			paint.draw_rect(Rect2(0, 0, wide, 74.0 * _card), Color(Data.DEEP, 0.96))
			paint.draw_rect(Rect2(0, high - 74.0 * _card, wide, 74.0 * _card), Color(Data.DEEP, 0.96))
			paint.draw_rect(Rect2(0, high * 0.5 + 40.0, wide, 190.0), Color(Data.DEEP, 0.5 * _card))
		if opening:
			return
		# Barre du boss.
		var bar := Rect2(wide * 0.5 - 320.0, 40.0, 640.0, 22.0)
		var color: Color = Color(fight.info.color)
		var part := clampf(fight.b_hp / fight.b_max, 0.0, 1.0)
		var lying: bool = fight.info.get("liar", false) and _lie_fill != part and not fight.over
		paint.draw_style_box(Ui.box(Color(Data.DEEP, 0.88), 8, 0, color.darkened(0.3)), bar.grow(5.0))
		if lying:
			var fake := Rect2(bar.position + Vector2(minf(0.0, _lie_fill) * bar.size.x, 0), Vector2(absf(_lie_fill) * bar.size.x, bar.size.y))
			paint.draw_rect(fake, Color("ff40ff") if _lie_fill >= 0.0 else Color("40ffff"))
			for k in range(5):
				paint.draw_rect(Rect2(bar.position + Vector2(randf() * bar.size.x, randf_range(-8, 20)), Vector2(randf_range(20, 90), 5)), Color(randf(), randf(), randf(), 0.8))
		else:
			if shown > part:
				paint.draw_style_box(Ui.box(Color.WHITE, 5), Rect2(bar.position, Vector2(bar.size.x * shown, bar.size.y)))
			if part > 0.0:
				paint.draw_style_box(Ui.box(color.lerp(Data.HOT, 0.25 * fight.phase), 5), Rect2(bar.position, Vector2(maxf(8.0, bar.size.x * part), bar.size.y)))
				paint.draw_rect(Rect2(bar.position + Vector2(4, 3), Vector2(maxf(0.0, bar.size.x * part - 8.0), 5)), Color(1, 1, 1, 0.28))
		for mark: float in fight.PHASE_AT:
			paint.draw_rect(Rect2(bar.position.x + bar.size.x * mark - 1.5, bar.position.y - 4.0, 3.0, bar.size.y + 8.0), Color(Data.DEEP, 0.95))
		if fight.b_shield and not fight.over:
			paint.draw_style_box(Ui.box(Color(1, 1, 1, 0.16 + 0.1 * sin(_time * 12.0)), 5), bar)
		# Casques, sur une plaque sombre : sur la lave ou la neige on ne les voyait plus.
		var plate_wide: float = 24.0 + (fight.max_hp * 40.0 if fight.max_hp <= 7 else 96.0)
		paint.draw_style_box(Ui.box(Color(Data.DEEP, 0.72), 12), Rect2(14.0, 18.0, plate_wide, 42.0))
		if fight.max_hp <= 7:
			for i in range(fight.max_hp):
				var full: bool = i < fight.hp
				_helmet(Vector2(46 + i * 40, 44 + (sin(_time * 40.0) * 4.0 * fight.fx_red if full else 0.0)), full)
		else:
			_helmet(Vector2(46, 44), fight.hp > 0)
			paint.draw_string(heavy, Vector2(74, 52), "× %d" % fight.hp, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Data.INK)
		# Objets et leur touche.
		for i in range(fight.ITEMS.size()):
			var item: String = fight.ITEMS[i]
			var amount: int = fight.items.get(item, 0)
			var slot := Rect2(24.0 + i * 172.0, high - 80.0, 164.0, 56.0)
			var active: bool = item == "cafe" and fight.p_coffee > 0.0
			paint.draw_style_box(Ui.box(Color(Data.DEEP, 0.8), 10, 0, Data.GOLD if active else Color(1, 1, 1, 0.14)), slot)
			var ink := Data.INK if amount > 0 else Color("6a5c72")
			_icon(item, slot.position + Vector2(28, 28), amount > 0)
			paint.draw_string(font, slot.position + Vector2(54, 24), fight.ITEM_NAMES[item], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
			paint.draw_string(heavy, slot.position + Vector2(54, 46), "× %d" % amount, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Data.GOLD if amount > 0 else ink)
			var key := _key("objet%d" % (i + 1), str(i + 1))
			paint.draw_style_box(Ui.box(Color(1, 1, 1, 0.92 if amount > 0 else 0.3), 5), Rect2(slot.position + Vector2(slot.size.x - 30, 8), Vector2(22, 22)))
			paint.draw_string(heavy, slot.position + Vector2(slot.size.x - 30, 25), key, HORIZONTAL_ALIGNMENT_CENTER, 22, 15, Data.NIGHT)
			if active:
				paint.draw_rect(Rect2(slot.position + Vector2(8, slot.size.y - 7), Vector2((slot.size.x - 16) * fight.p_coffee / fight.COFFEE_TIME, 3)), Data.GOLD)
		# Pierres serties.
		var k := 0
		for stone: String in fight.stones:
			for copy in range(int(fight.stones[stone])):
				if k >= 12:
					break
				var center := Vector2(wide - 44.0 - k * 40.0, high - 48.0)
				var tone: Color = fight.STONE_COLORS.get(stone, Color("8a8f9a"))
				var gem := PackedVector2Array()
				for corner in range(6):
					gem.append(center + Vector2.from_angle(corner * TAU / 6 - PI / 2) * 15.0)
				paint.draw_colored_polygon(gem, tone.darkened(0.3))
				paint.draw_colored_polygon(PackedVector2Array([gem[0], gem[1], center, gem[5]]), tone.lightened(0.35))
				paint.draw_colored_polygon(PackedVector2Array([gem[1], gem[2], center]), tone)
				k += 1
		# Autour du mineur : recharge de la roulade, battement du métronome.
		var at: Vector2 = fight.camera.unproject_position(fight.hero.global_position + Vector3(0, 0.3, 0)) * _ratio()
		if not fight.over:
			var ready := clampf(1.0 - fight.p_roll_wait / fight.ROLL_WAIT, 0.0, 1.0)
			if ready < 1.0:
				paint.draw_arc(at, 30.0, -PI / 2.0, -PI / 2.0 + TAU * ready, 32, Color(Data.MINT, 0.8), 3.0, true)
			if fight.count("metronome") > 0:
				var beat: float = fposmod(fight.beat_clock, fight.BEAT) / fight.BEAT
				paint.draw_arc(at, 38.0 + 40.0 * (1.0 - beat), 0, TAU, 48, Color(1.0, 0.56, 0.77, 0.15 + beat * 0.5), 2.5, true)
				paint.draw_arc(at, 38.0, 0, TAU, 48, Color(1.0, 0.56, 0.77, 0.55), 1.5, true)
		# Voiles : coup reçu, éclair, faux gel du Bug.
		if fight.fx_red > 0.0:
			paint.draw_rect(Rect2(Vector2.ZERO, paint.size), Color(0.9, 0.15, 0.1, fight.fx_red * 0.28))
		if fight.fx_white > 0.0:
			paint.draw_rect(Rect2(Vector2.ZERO, paint.size), Color(1, 1, 1, fight.fx_white * 0.7))
		if fight.freeze > 0.0:
			for i in range(9):
				paint.draw_rect(Rect2(randf() * wide - 200.0, randf() * high, randf_range(200, 700), randf_range(4, 30)), Color(1.0, 0.25, 1.0, 0.5) if i % 2 == 0 else Color(0.2, 1.0, 1.0, 0.4))

	func _icon(item: String, center: Vector2, lit: bool) -> void:
		var dim := 1.0 if lit else 0.35
		match item:
			"dynamite":
				paint.draw_rect(Rect2(center + Vector2(-7, -12), Vector2(14, 28)), Color(0.85, 0.2, 0.16, dim))
				paint.draw_line(center + Vector2(0, -12), center + Vector2(7, -20), Color(0.9, 0.85, 0.7, dim), 2.0, true)
				paint.draw_circle(center + Vector2(8, -21), 3.5, Color(1.0, 0.85, 0.3, dim))
			"sandwich":
				var slice := PackedVector2Array([center + Vector2(-16, 12), center + Vector2(16, 12), center + Vector2(0, -15)])
				paint.draw_colored_polygon(slice, Color(0.95, 0.85, 0.6, dim))
				paint.draw_line(center + Vector2(-11, 5), center + Vector2(11, 5), Color(0.45, 0.8, 0.35, dim), 4.0)
				paint.draw_line(center + Vector2(-8, -1), center + Vector2(8, -1), Color(0.9, 0.4, 0.4, dim), 3.0)
			"fusee":
				var tube := PackedVector2Array([center + Vector2(-10, 12), center + Vector2(-2, 16), center + Vector2(10, -6), center + Vector2(2, -10)])
				paint.draw_colored_polygon(tube, Color(1.0, 0.6, 0.29, dim))
				paint.draw_colored_polygon(PackedVector2Array([center + Vector2(2, -10), center + Vector2(10, -6), center + Vector2(12, -17)]), Color(0.85, 0.2, 0.16, dim))
				for k in range(5):
					paint.draw_line(center + Vector2(-8, 15), center + Vector2(-8, 15) + Vector2.from_angle(PI * 0.5 + (k - 2) * 0.4) * 9.0, Color(1.0, 0.88, 0.4, dim), 2.0, true)
			_:
				paint.draw_rect(Rect2(center + Vector2(-11, -8), Vector2(20, 20)), Color(0.96, 0.94, 0.9, dim))
				paint.draw_arc(center + Vector2(11, 2), 6.0, -PI / 2.0, PI / 2.0, 12, Color(0.96, 0.94, 0.9, dim), 3.0)
				paint.draw_rect(Rect2(center + Vector2(-8, -5), Vector2(14, 5)), Color(0.35, 0.2, 0.12, dim))
				for x: float in [-5.0, 2.0]:
					paint.draw_line(center + Vector2(x, -12), center + Vector2(x + 2.0, -19), Color(1, 1, 1, 0.6 * dim), 1.5, true)
