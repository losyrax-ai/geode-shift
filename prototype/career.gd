extends RefCounted
## La carrière : tout ce qui survit d'une nuit à l'autre, et toute l'économie de la boîte.
## Aucune image ici : le robot testeur joue des centaines de nuits avec ce seul fichier.
## L'état tient dans le dictionnaire "s", écrit tel quel dans la sauvegarde.

const Data = preload("res://data.gd")
const Story = preload("res://story.gd")

const VERSION := 2
const CLOSED_PRICE := 0.6 # une géode vendue sans l'ouvrir
const VAULT_PRICE := 0.85 # une géode vendue depuis le coffre : Jean-Mi prend sa commission
const MARKET_FLOOR := 0.35
const MARKET_CEIL := 2.8
const SATURATION := 0.94 # chaque vente fait baisser le cours de cette géode
const VAULT_BASE := 6
const PENALTY := 1.25 # un quota raté part sur l'ardoise, majoré
const FEE := 0.08 # frais d'infirmerie ou de dépannage, en part du quota
const AWAY_RATE := 0.15 # part du revenu d'une nuit gagnée par heure d'absence
const AWAY_HOURS := 8.0
## Numéro d'étape (chapitre × 5 + nuit) à partir duquel chaque service ouvre.
const FEATURES := { "magasin": 2, "sites": 3, "bourse": 4, "banque": 5, "noir": 6, "ce": 6, "commandes": 7, "parts": 11 }
## Scènes d'histoire jouées en arrivant à la base, par numéro d'étape.
const BEATS := {
	1: "intro", 2: "nuit_2", 3: "nuit_3", 4: "nuit_4", 5: "nuit_5", 6: "chapitre_1", 7: "nuit_7", 8: "nuit_8", 10: "nuit_10",
	11: "chapitre_2", 13: "nuit_13", 16: "chapitre_3", 18: "nuit_18", 21: "chapitre_4", 23: "nuit_23", 26: "chapitre_5", 28: "nuit_28",
	31: "chapitre_6", 33: "nuit_33", 36: "chapitre_7", 38: "nuit_38",
}
const STATS := ["blocks", "sold", "kos", "patted", "best_chain", "critters", "finds", "farts", "bosses", "nights", "earned", "seconds", "clean_rides", "missed", "rides", "delivered", "bankruptcies"]

var s: Dictionary = { }
var rng := RandomNumberGenerator.new()


func _init(state: Dictionary = { }) -> void:
	s = clean(state) if not state.is_empty() else fresh(randi_range(1, 2000000000))
	rng.seed = int(s.seed) + int(s.night) * 104729


static func fresh(seed_value: int) -> Dictionary:
	var stats := { }
	for key: String in STATS:
		stats[key] = 0
	return {
		"v": VERSION, "seed": seed_value, "night": 1, "chapter": 0, "step": 1, "boss_ready": false, "boss_tries": 0,
		"gold": 0, "tr": 0, "debt": Data.START_DEBT, "stones": [], "gear": { }, "items": { }, "vault": [],
		"market": { }, "history": { }, "news": [], "orders": [], "sites": { }, "shares": 0, "perks": { },
		"flags": { }, "seen": [], "medals": [], "finds": [], "known": [], "stats": stats,
		"last_seen": 0, "warnings": 0, "bonus_hp": 0, "event": -1, "events_seen": [], "bought": [], "report": { },
	}


## Les identifiants inconnus sont ignorés, les manquants prennent leur valeur de départ :
## une sauvegarde ancienne survit à l'ajout ou au retrait de contenu.
static func clean(data: Variant) -> Dictionary:
	var state := fresh(1)
	if not data is Dictionary:
		return state
	for key: String in ["seed", "night", "chapter", "step", "boss_tries", "gold", "tr", "debt", "shares", "last_seen", "warnings", "bonus_hp", "event"]:
		if data.has(key):
			state[key] = int(data[key])
	state.night = maxi(1, state.night)
	state.chapter = maxi(0, state.chapter)
	state.step = clampi(state.step, 1, Data.STEPS)
	state.gold = maxi(0, state.gold)
	state.debt = maxi(0, state.debt)
	state.shares = clampi(state.shares, 0, Data.SHARES)
	state.boss_ready = bool(data.get("boss_ready", false))
	for id in data.get("stones", []):
		if Data.STONES.has(id) and state.stones.size() < Data.MAX_SLOTS:
			state.stones.append(id)
	_levels(state.gear, data.get("gear", { }), Data.GEAR, func(id: String) -> int: return Data.GEAR[id].max)
	_levels(state.items, data.get("items", { }), Data.ITEMS, func(_id: String) -> int: return 9)
	_levels(state.sites, data.get("sites", { }), Data.SITES, func(_id: String) -> int: return Data.SITE_MAX)
	_levels(state.perks, data.get("perks", { }), Data.PERKS, func(id: String) -> int: return Data.PERKS[id].costs.size())
	for entry in data.get("vault", []):
		if entry is Dictionary and Data.GEODES.has(entry.get("id", "")):
			state.vault.append({ "id": entry.id, "value": maxi(1, int(entry.get("value", 1))), "health": float(entry.get("health", 1.0)) })
	var market: Variant = data.get("market", { })
	if market is Dictionary:
		for id in market:
			if Data.GEODES.has(id):
				state.market[id] = clampf(float(market[id]), MARKET_FLOOR, MARKET_CEIL)
	var history: Variant = data.get("history", { })
	if history is Dictionary:
		for id in history:
			if Data.GEODES.has(id) and history[id] is Array:
				state.history[id] = history[id].slice(-10)
	for order in data.get("orders", []):
		if order is Dictionary and Data.GEODES.has(order.get("id", "")):
			state.orders.append({ "id": order.id, "count": int(order.get("count", 1)), "got": int(order.get("got", 0)), "pay": int(order.get("pay", 10)), "tr": int(order.get("tr", 0)), "left": int(order.get("left", 3)) })
	for key: String in ["seen", "medals", "finds", "known", "events_seen", "bought", "news"]:
		for entry in data.get(key, []):
			if entry is String and not state[key].has(entry) or key == "news" or key == "events_seen":
				state[key].append(entry)
	var flags: Variant = data.get("flags", { })
	if flags is Dictionary:
		state.flags = flags.duplicate()
	var stats: Variant = data.get("stats", { })
	if stats is Dictionary:
		for key: String in STATS:
			state.stats[key] = int(stats.get(key, 0))
	return state


static func _levels(into: Dictionary, from: Variant, known: Dictionary, limit: Callable) -> void:
	if from is Dictionary:
		for id in from:
			if known.has(id):
				into[id] = clampi(int(from[id]), 0, limit.call(id))


# --- Où en est-on -----------------------------------------------------------------

func progress() -> int:
	return int(s.chapter) * Data.STEPS + int(s.step)


func unlocked(feature: String) -> bool:
	return progress() >= FEATURES.get(feature, 0)


func endless() -> bool:
	return s.chapter >= Data.BIOMES.size()


func site() -> Dictionary:
	return Data.biome(s.chapter)


func scale() -> float:
	return Data.value_scale(s.chapter)


func perk(id: String) -> int:
	return s.perks.get(id, 0)


func gear(id: String) -> int:
	return s.gear.get(id, 0)


func slots() -> int:
	return mini(Data.MAX_SLOTS, Data.SLOTS + perk("slot"))


func max_hp() -> int:
	return 3 + gear("casque") + perk("mutuelle")


func stone_count(id: String) -> int:
	var amount: int = s.stones.count(id)
	return amount + (s.stones.count("defaut") if amount > 0 and id != "defaut" else 0)


## Les scènes à jouer en arrivant à la base. Chacune ne passe qu'une fois.
func pending_scenes() -> Array[String]:
	var result: Array[String] = []
	var beat: String = BEATS.get(progress(), "")
	if endless() and s.step == 1:
		beat = "heures_sup"
	var key := beat if not endless() else "heures_sup_%d" % s.chapter
	if beat != "" and Story.SCENES.has(beat) and not s.seen.has(key):
		result.append(beat)
	if s.debt <= 0 and not s.seen.has("dette_zero") and s.night > 1:
		result.append("dette_zero")
	if bailiff() and not s.seen.has("huissier"):
		result.append("huissier")
	if s.shares >= 51 and not s.seen.has("patron"):
		result.append("patron")
	if s.shares >= Data.SHARES and not s.seen.has("tout"):
		result.append("tout")
	return result


func mark_seen(scene: String) -> void:
	var key := scene if scene != "heures_sup" else "heures_sup_%d" % s.chapter
	if not s.seen.has(key):
		s.seen.append(key)


# --- Contrats -----------------------------------------------------------------------

func base_quota() -> int:
	return Data.quota(s.chapter, s.step, Data.CONTRACTS[1], 0.05 * perk("piston"))


func offers() -> Array[Dictionary]:
	var dice := RandomNumberGenerator.new()
	dice.seed = int(s.seed) + int(s.night) * 7919
	var twists: Array = []
	for id: String in Data.TWISTS:
		# On ne croise personne avant de l'avoir rencontré dans l'histoire.
		if id == "huissier" and (s.debt <= 0 or progress() < 6) or id == "kevin" and progress() < 4 or id == "pot" and progress() < 3:
			continue
		twists.append(id)
	var result: Array[Dictionary] = []
	var used: Array = []
	for contract: Dictionary in Data.CONTRACTS:
		var twist := "rien"
		if not (s.night == 1 and contract.id == "court"):
			for attempt in range(20):
				twist = twists[dice.randi_range(0, twists.size() - 1)]
				if not used.has(twist):
					break
		used.append(twist)
		result.append({
			"id": contract.id, "name": contract.name, "text": contract.text, "minutes": contract.minutes,
			"quota": Data.quota(s.chapter, s.step, contract, 0.05 * perk("piston")), "twist": twist,
			"prime": Data.TWISTS[twist].prime, "seed": dice.randi_range(1, 2000000000),
		})
	return result


## Tout ce qu'un poste a besoin de savoir sur le mineur.
func shift_setup(offer: Dictionary) -> Dictionary:
	var hp_bonus: int = s.bonus_hp
	return {
		"chapter": s.chapter, "step": s.step, "night": s.night, "quota": offer.quota, "twist": offer.twist,
		"gear": s.gear.duplicate(), "minutes": offer.minutes, "seed": offer.seed, "stones": s.stones.duplicate(),
		"items": s.items.duplicate(), "perks": s.perks.duplicate(), "hp": max_hp() + hp_bonus,
		"bailiff": bailiff(), "found": s.finds.duplicate(), "extra_seconds": 25.0 * perk("rab"),
	}


## Un quota raté ne vaut pas la porte : il part sur l'ardoise, majoré.
func pay_quota(quota: int) -> Dictionary:
	if s.gold >= quota:
		s.gold -= quota
		return { "paid": true, "short": 0, "added": 0 }
	var short: int = quota - int(s.gold)
	var added := ceili(short * PENALTY)
	s.gold = 0
	s.debt += added
	s.warnings += 1
	s.stats.missed += 1
	return { "paid": false, "short": short, "added": added }


func fee() -> int:
	return maxi(10, roundi(base_quota() * FEE / 5.0) * 5)


# --- Vendre -------------------------------------------------------------------------

func market(id: String) -> float:
	return s.market.get(id, 1.0)


func sale_bonus() -> float:
	return 1.0 + 0.06 * perk("nego") + 0.08 * stone_count("dividende") + 0.01 * int(s.shares)


func price(geode: Dictionary, quality: float, prime: float = 0.0) -> int:
	return maxi(1, roundi(float(geode.value) * quality * market(geode.id) * (1.0 + prime) * sale_bonus()))


func earn(amount: int) -> void:
	s.gold += amount
	s.stats.earned += maxi(0, amount)


func sell(geode: Dictionary, quality: float, prime: float = 0.0) -> int:
	var amount := price(geode, quality, prime)
	earn(amount)
	s.stats.sold += 1
	s.market[geode.id] = maxf(MARKET_FLOOR, market(geode.id) * SATURATION)
	fill_order(geode.id, false)
	return amount


func vault_size() -> int:
	return VAULT_BASE + 4 * perk("coffre")


func store(geode: Dictionary) -> bool:
	if s.vault.size() >= vault_size():
		return false
	s.vault.append({ "id": geode.id, "value": int(geode.value), "health": float(geode.get("health", 1.0)) })
	return true


func sell_from_vault(index: int) -> int:
	if index < 0 or index >= s.vault.size():
		return 0
	var geode: Dictionary = s.vault[index]
	s.vault.remove_at(index)
	return sell(geode, VAULT_PRICE)


## Fait vivre la Bourse : retour vers le cours normal, hasard, et deux dépêches.
func market_tick() -> Array:
	var headlines: Array = []
	for id: String in Data.GEODES:
		if id == "dragon":
			continue
		var value := lerpf(market(id), 1.0, 0.22) * exp(rng.randf_range(-0.16, 0.16))
		s.market[id] = clampf(value, MARKET_FLOOR + 0.1, MARKET_CEIL - 0.6)
	var tradable: Array = site().geodes.keys()
	for i in range(2):
		var news: Dictionary = Story.NEWS[rng.randi_range(0, Story.NEWS.size() - 1)]
		var id: String = news.id
		if id == "":
			id = tradable[rng.randi_range(0, tradable.size() - 1)]
		var text: String = news.text.replace("{g}", Data.CALLED.get(id, "une géode"))
		if headlines.has(text):
			continue
		headlines.append(text)
		if id != "-" and Data.GEODES.has(id):
			s.market[id] = clampf(market(id) * float(news.mult), MARKET_FLOOR, MARKET_CEIL)
	for id: String in s.market:
		var past: Array = s.history.get(id, [])
		past.append(snappedf(s.market[id], 0.01))
		s.history[id] = past.slice(-10)
	s.news = headlines
	return headlines


# --- Commandes de Mamie ---------------------------------------------------------------

func new_order() -> Dictionary:
	var options: Array = site().geodes.keys()
	options.append("ordinaire")
	var id: String = options[rng.randi_range(0, options.size() - 1)]
	var amount := 1 if id in ["couple", "jarder", "drh", "actionnaire"] else rng.randi_range(1, 3)
	var pay := roundi(Data.GEODES[id].value * scale() * amount * 2.6 / 5.0) * 5
	return { "id": id, "count": amount, "got": 0, "pay": pay, "tr": 1 if rng.randf() < 0.35 else 0, "left": 3 + amount }


## Une géode vendue ou livrée compte pour la commande en cours. Renvoie la commande honorée, s'il y en a une.
func fill_order(id: String, from_delivery: bool) -> Dictionary:
	for order: Dictionary in s.orders:
		if order.id == id and order.got < order.count and (from_delivery or order.get("any_sale", false)):
			order.got += 1
			if order.got >= order.count:
				s.orders.erase(order)
				earn(int(order.pay))
				s.tr += int(order.tr)
				s.stats.delivered += 1
				return order
			return { }
	return { }


func wants(id: String) -> bool:
	for order: Dictionary in s.orders:
		if order.id == id and order.got < order.count:
			return true
	return false


## Livrer à Mamie : la géode part sans passer par la Bourse, la prime tombe quand la commande est complète.
func deliver(geode: Dictionary) -> Dictionary:
	if not wants(geode.id):
		return { }
	var order := fill_order(geode.id, true)
	return order if not order.is_empty() else { "partial": true }


# --- Achats ---------------------------------------------------------------------------

func buy_gear(id: String) -> bool:
	var level := gear(id)
	if level >= Data.GEAR[id].max or s.gold < Data.gear_cost(id, level):
		return false
	s.gold -= Data.gear_cost(id, level)
	s.gear[id] = level + 1
	return true


func item_limit() -> int:
	return Data.ITEM_STACK + perk("poches")


func buy_item(id: String, discount: float = 0.0) -> bool:
	var cost := roundi(Data.item_cost(id, s.chapter) * (1.0 - discount))
	if s.items.get(id, 0) >= item_limit() or s.gold < cost:
		return false
	s.gold -= cost
	s.items[id] = s.items.get(id, 0) + 1
	return true


func give_item(id: String) -> void:
	s.items[id] = mini(item_limit(), s.items.get(id, 0) + 1)


func site_income(id: String) -> float:
	var amount := Data.site_yield(id, s.sites.get(id, 0))
	if id == "musee":
		amount *= 1.0 + 0.25 * s.finds.size()
	return amount


func income() -> int:
	var total := 0.0
	for id: String in s.sites:
		total += site_income(id)
	return roundi(total)


func site_open(id: String) -> bool:
	return progress() >= int(Data.SITES[id].from) or s.sites.get(id, 0) > 0


func buy_site(id: String) -> bool:
	var level: int = s.sites.get(id, 0)
	if level >= Data.SITE_MAX or not site_open(id) or s.gold < Data.site_cost(id, level):
		return false
	s.gold -= Data.site_cost(id, level)
	s.sites[id] = level + 1
	return true


func buy_perk(id: String) -> bool:
	var level := perk(id)
	var costs: Array = Data.PERKS[id].costs
	if level >= costs.size() or s.tr < costs[level]:
		return false
	s.tr -= costs[level]
	s.perks[id] = level + 1
	return true


func share_cost() -> int:
	return Data.share_price(s.shares)


func buy_share() -> bool:
	if s.shares >= Data.SHARES or s.debt > 0 or s.gold < share_cost():
		return false
	s.gold -= share_cost()
	s.shares += 1
	return true


## Ce que Dédé a sous le manteau cette nuit : une pierre, un objet bradé, une géode d'origine douteuse.
func deals() -> Array[Dictionary]:
	var dice := RandomNumberGenerator.new()
	dice.seed = int(s.seed) + int(s.night) * 31337
	var result: Array[Dictionary] = []
	var stones: Array = Data.STONES.keys()
	for i in range(2):
		var stone: String = stones[dice.randi_range(0, stones.size() - 1)]
		result.append({ "key": "pierre%d" % i, "kind": "stone", "id": stone, "cost": roundi((120 + dice.randi_range(0, 80)) * scale() / 5.0) * 5 })
	var items: Array = ["dynamite", "sandwich", "cafe", "fusee"]
	var item: String = items[dice.randi_range(0, items.size() - 1)]
	result.append({ "key": "objet", "kind": "item", "id": item, "cost": roundi(Data.item_cost(item, s.chapter) * 0.6 / 5.0) * 5 })
	var geodes: Array = Data.GEODES.keys()
	geodes.erase("dragon")
	var geode: String = geodes[dice.randi_range(0, geodes.size() - 1)]
	result.append({ "key": "geode", "kind": "geode", "id": geode, "cost": roundi(Data.GEODES[geode].value * scale() * 0.7 / 5.0) * 5 })
	return result


func buy_deal(deal: Dictionary, slot: int = -1) -> bool:
	if s.bought.has(deal.key) or s.gold < deal.cost:
		return false
	match deal.kind:
		"stone":
			if s.stones.size() < slots():
				s.stones.append(deal.id)
			elif slot >= 0 and slot < s.stones.size():
				s.stones[slot] = deal.id
			else:
				return false
		"item":
			if s.items.get(deal.id, 0) >= item_limit():
				return false
			give_item(deal.id)
		"geode":
			if not store({ "id": deal.id, "value": roundi(Data.GEODES[deal.id].value * scale()), "health": 1.0 }):
				return false
	s.gold -= deal.cost
	s.bought.append(deal.key)
	return true


## Dédé rachète les pierres serties : pratique pour faire de la place, ou pour boucler un quota.
func stone_resale() -> int:
	return roundi(25 * scale() / 5.0) * 5


func sell_stone(index: int) -> int:
	if index < 0 or index >= s.stones.size():
		return 0
	s.stones.remove_at(index)
	earn(stone_resale())
	return stone_resale()


# --- Banque ---------------------------------------------------------------------------

func interest_rate() -> float:
	return Data.INTEREST * maxf(0.0, 1.0 - perk("syndique") / 3.0)


## Ce que la banque tolère sur ce site : trois fois le plus gros quota du chapitre.
func debt_limit() -> int:
	return Data.quota(s.chapter, Data.STEPS, Data.CONTRACTS[1]) * 3


func credit() -> int:
	return maxi(0, debt_limit() - int(s.debt))


func loan_step() -> int:
	return maxi(50, roundi(base_quota() * 1.5 / 50.0) * 50)


func borrow(amount: int) -> int:
	amount = mini(amount, credit())
	if amount <= 0:
		return 0
	s.debt += amount
	s.gold += amount
	return amount


func repay(amount: int) -> int:
	amount = mini(mini(amount, int(s.gold)), int(s.debt))
	if amount <= 0:
		return 0
	s.gold -= amount
	s.debt -= amount
	return amount


## Au-delà du plafond, l'huissier descend dans la mine.
func bailiff() -> bool:
	return s.debt > debt_limit()


## La faillite personnelle : pour qui est enfoncé au point de ne plus jamais remonter.
func can_bankrupt() -> bool:
	return s.debt > debt_limit() * 2


## La dette retombe à celle d'un débutant, mais la boîte saisit tout ce qui se saisit.
func bankrupt() -> bool:
	if not can_bankrupt():
		return false
	s.debt = roundi(Data.START_DEBT * scale() / 5.0) * 5
	s.gold = 0
	s.shares = 0
	s.vault.clear()
	for id: String in s.sites:
		s.sites[id] = int(s.sites[id]) / 2
	s.stats.bankruptcies += 1
	return true


# --- Fin de nuit ----------------------------------------------------------------------

## À appeler quand le poste est fini et l'atelier fermé : la boîte tourne, la nuit avance.
func end_night() -> Dictionary:
	var report := { "interest": 0, "income": 0, "news": [], "expired": [], "kevin": "", "order": { } }
	s.stats.nights += 1
	s.bonus_hp = 0
	# Passé dix fois le plafond, M. Agios arrête de compter : il a mal au poignet.
	if s.debt > 0 and s.debt < debt_limit() * 10:
		report.interest = ceili(s.debt * interest_rate())
		s.debt += report.interest
	var earned := income()
	if s.sites.get("crypto", 0) > 0:
		earned += roundi(site_income("crypto") * (rng.randf_range(0.0, 2.2) - 1.0))
	report.income = maxi(0, earned)
	earn(report.income)
	if s.sites.get("kevin", 0) > 0:
		report.kevin = Story.KEVIN_NEWS[rng.randi_range(0, Story.KEVIN_NEWS.size() - 1)] % rng.randi_range(1, maxi(1, int(s.sites.kevin) * 3))
	report.news = market_tick()
	for order: Dictionary in s.orders.duplicate():
		order.left -= 1
		if order.left <= 0:
			s.orders.erase(order)
			report.expired.append(order)
	if s.step >= Data.STEPS:
		s.boss_ready = true
	s.night += 1
	s.step = mini(Data.STEPS, int(s.step) + 1)
	if unlocked("commandes") and s.orders.size() < 2:
		report.order = new_order()
		s.orders.append(report.order)
	s.bought.clear()
	s.event = _roll_event()
	rng.seed = int(s.seed) + int(s.night) * 104729
	s.report = report
	return report


## Ce qu'un poste laisse dans le dossier : compteurs, objets consommés, vitrines trouvées, saisies de l'huissier.
## Renvoie les frais de remontée s'il a fallu aller chercher le mineur.
func record(result: Dictionary) -> int:
	earn(int(result.get("gold", 0)))
	var used: Dictionary = result.get("used", { })
	for id in used:
		if Data.ITEMS.has(id):
			s.items[id] = clampi(int(s.items.get(id, 0)) - int(used[id]), 0, item_limit())
	s.debt = maxi(0, int(s.debt) - int(result.get("seized", 0)))
	var stats: Dictionary = result.get("stats", { })
	s.stats.blocks += int(stats.get("blocks", 0))
	s.stats.patted += int(stats.get("patted", 0))
	s.stats.critters += int(stats.get("thieves", 0))
	s.stats.farts += int(stats.get("farts", 0))
	s.stats.best_chain = maxi(s.stats.best_chain, int(stats.get("chain", 0)))
	s.stats.seconds += int(result.get("elapsed", 0.0))
	if result.get("reason", "") == "ko":
		s.stats.kos += 1
	for id in result.get("found", []):
		found(id)
	if result.get("reason", "remonte") == "remonte":
		return 0
	var cost := fee()
	var paid := mini(cost, int(s.gold))
	s.gold -= paid
	s.debt += cost - paid
	return cost


func found(vitrine: String) -> bool:
	if s.finds.has(vitrine):
		return false
	s.finds.append(vitrine)
	s.stats.finds = s.finds.size()
	return true


func _roll_event() -> int:
	if progress() < 3 or rng.randf() > 0.6:
		return -1
	var options: Array = []
	for i in range(Story.EVENTS.size()):
		if not s.events_seen.slice(-8).has(i):
			options.append(i)
	if options.is_empty():
		return -1
	var chosen: int = options[rng.randi_range(0, options.size() - 1)]
	s.events_seen.append(chosen)
	s.events_seen = s.events_seen.slice(-10)
	return chosen


## Applique le choix d'un événement de la base et renvoie ce qu'il faut raconter.
func choose(event_index: int, choice_index: int) -> String:
	var choice: Dictionary = Story.EVENTS[event_index].choices[choice_index]
	var text: String = choice.get("text", "")
	var unit := scale()
	if choice.has("gold"):
		var amount := roundi(float(choice.gold) * unit)
		if amount < 0:
			s.gold = maxi(0, int(s.gold) + amount)
		else:
			earn(amount)
	if choice.has("debt"):
		s.debt += roundi(float(choice.debt) * unit)
	if choice.has("tr"):
		s.tr += int(choice.tr)
	if choice.has("item"):
		give_item(choice.item)
	if choice.has("hp"):
		s.bonus_hp += int(choice.hp)
	if choice.has("gamble"):
		var bet := mini(int(s.gold), roundi(float(choice.gamble) * unit))
		if rng.randf() < 0.5:
			earn(roundi(bet * 1.3))
			text = "Gagné ! %s G de mieux. Ne t'y habitue pas, c'était de la chance pure." % Data.money(bet * 1.3)
		else:
			s.gold -= bet
			text = "Perdu. %s G partis en fumée. Quelqu'un transpire encore plus qu'avant." % Data.money(bet)
	if choice.has("lottery"):
		var roll := rng.randi_range(0, 3)
		if roll == 0:
			s.tr += 2
			text = "Tu gagnes deux tickets resto. Dédé jure qu'ils sont vrais."
		elif roll == 1:
			give_item("dynamite")
			give_item("cafe")
			text = "Tu gagnes un panier garni : de la dynamite et un café. Ne les mélange pas."
		elif roll == 2:
			earn(roundi(120 * unit))
			text = "Tu gagnes %s G. Dédé a l'air aussi surpris que toi." % Data.money(120 * unit)
		else:
			text = "Tu gagnes « une surprise ». C'est un caillou. Un vrai. Il ne parle même pas."
	s.event = -1
	return text


## L'or gagné pendant que le jeu était fermé. À appeler une fois au lancement.
func welcome_back(now: int) -> Dictionary:
	var before: int = s.last_seen
	s.last_seen = now
	if before <= 0 or now <= before:
		return { "hours": 0.0, "gain": 0 }
	var hours := (now - before) / 3600.0
	var gain := roundi(income() * AWAY_RATE * minf(hours, AWAY_HOURS))
	if gain > 0:
		earn(gain)
	return { "hours": hours, "gain": gain }


# --- Boss, chapitres, médailles ---------------------------------------------------------

func boss_id() -> String:
	return site().boss


func boss_setup() -> Dictionary:
	return {
		"boss": boss_id(), "hp": max_hp(), "power": Data.pick_power(gear("pioche")), "stones": s.stones.duplicate(),
		"items": s.items.duplicate(), "agility": 1.0 + 0.11 * gear("bottes"), "seed": int(s.seed) + int(s.chapter) * 977 + int(s.boss_tries),
		"tries": s.boss_tries, "chapter": s.chapter, "scale": Data.hp_scale(s.chapter),
	}


func boss_reward() -> int:
	return 4 + floori(int(s.chapter) / 2.0)


func boss_done(won: bool, used: Dictionary = { }) -> int:
	for id in used:
		if s.items.has(id):
			s.items[id] = maxi(0, int(s.items[id]) - int(used[id]))
	if not won:
		s.boss_tries += 1
		return 0
	s.stats.bosses += 1
	s.boss_tries = 0
	s.tr += boss_reward()
	s.flags["wagon"] = true
	return boss_reward()


## Ce que le wagonnet doit savoir pour mener au site suivant. Les géodes du coffre font le voyage et commentent.
func ride_setup() -> Dictionary:
	var next: Dictionary = Data.biome(int(s.chapter) + 1)
	var guests: Array = []
	for geode: Dictionary in s.vault:
		if not guests.has(geode.id) and guests.size() < 2:
			guests.append(geode.id)
	if guests.is_empty():
		guests.append("jarder" if s.known.has("jarder") else "ordinaire")
	return {
		"theme": next.id, "seed": int(s.seed) + int(s.chapter) * 4409, "seconds": 62.0, "hp": max_hp(),
		"difficulty": minf(2.0, 1.0 + 0.08 * int(s.chapter)), "value": maxi(1, roundi(3.0 * Data.value_scale(s.chapter))), "passengers": guests,
	}


## Après la descente en wagonnet : nouveau site, la nuit repart de un.
func next_chapter(ride: Dictionary = { }) -> void:
	earn(int(ride.get("gold", 0)))
	s.stats.rides += 1
	if ride.has("hits") and int(ride.hits) == 0:
		s.stats.clean_rides += 1
	s.flags.erase("wagon")
	s.boss_ready = false
	s.chapter += 1
	s.step = 1


## Renvoie les médailles tout juste gagnées. Chacune vaut un ticket resto.
func check_medals(extra: Array = []) -> Array[Dictionary]:
	var won: Array[Dictionary] = []
	for medal: Dictionary in Data.MEDALS:
		if s.medals.has(medal.id):
			continue
		var earned := false
		if medal.stat != "":
			earned = int(s.stats.get(medal.stat, 0)) >= int(medal.at)
		else:
			match medal.id:
				"libre": earned = s.debt <= 0
				"grec": earned = s.debt > debt_limit() * 2
				"patron": earned = s.shares >= 51
				"tout": earned = s.shares >= Data.SHARES
				_: earned = extra.has(medal.id)
		if earned:
			s.medals.append(medal.id)
			s.tr += 1
			won.append(medal)
	return won
