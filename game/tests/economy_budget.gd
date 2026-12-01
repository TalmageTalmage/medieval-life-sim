extends SceneTree
## Yearly household budgets on paper (step 14a, D42): a dev tool for the balance pass.
##
## It models one normal year for every household in the hamlet and Hale Market (GDD §23-26,
## §32-33) with the recipes from the content data and the rules the planner follows today, and
## reports each household's coin income, coin costs and work hours. Every coin paid is recorded
## as someone else's income, so all households together must net to zero. It's an estimate built
## on the assumptions below, not the simulation: no stock changes, no price movement within the
## year, one normal year.
##
## It runs the model twice: at base prices (the economy as designed), and at the prices the
## simulation actually settles at (each board's median reference price over a few short runs),
## so the report shows which trades can't pay by design and which can't at the prices they get.
##
## Usage: Godot_console.exe --headless --path game -s res://tests/economy_budget.gd -- [options]
##   --md=report.md            also write the report to a file
##   --observe=1-4             seeds whose runs give today's prices (default 1-4)
##   --observe-days=32         days each of those runs (default 32: two years)
##   --base-only               base prices only (no runs; quick)
##   --price=firewood:0.25     try other base values (farthings per piece or per kg)
##   --no-comforts             leave out the spending on wants or comforts (GDD §33, §C3)
##   --no-wants                Phase 1's comforts in place of wants: tools mended at 20%, not 40%
##                             (D30), and the runs for today's prices with the comforts
##   --summary                 print only the tables and the economy notes

# --- Assumptions -------------------------------------------------------------
const DAYS := SimClock.DAYS_PER_YEAR
const MEALS_PER_PERSON := 2.0 * DAYS  # GDD §32: ~2 meals a day
const WORK_HOURS_PER_PERSON := 10.0 * DAYS
const RETAIL := Shops.RETAIL_MARKUP  # counter price = reference x 1.25 (GDD §34)
const FREIGHT_F_PER_20KG := 1.0
const RIDE_F := 1.0
const STALL_F := 1.0
const INN_MEAL_F := 2.0
const OVEN_FEE_F := 1.0  # per batch, for people baking their own dough
const REPAIR_F := 4.0
const REPAIR_RESTORES := 0.5  # of the tool's maximum
const REPAIR_MAX_LOSS := 0.2  # each repair lowers the maximum by 20% (GDD §30)
const MARKET_DAYS := 8  # every 2 days of the 16
## Hamlet folk (farmer, woodward, hunter) who ride to each market day, rent a stall and eat at the inn.
const VISITORS_PER_MARKET_DAY := 2
## Share of the town's counter bread the hamlet baker sells from his market-day stall (GDD §23).
const HAMLET_BAKER_TOWN_SHARE := 1.0 / 3.0
const DEER_PER_YEAR := 4.0  # GDD §32 (the survey sees nearer 3)
const HUNTER_OWN_MEALS := 16.0  # half his meals, roasted fresh
const SALTED_SHARE := 0.25  # of preserved venison; the rest is smoked
const HUNT_HOURS_PER_DEER := 4.0
const ARROWS_LOST_PER_DEER := 2.0
## Venison meals bought by everyone but the hunter (GDD §32: ~80 hamlet incl. the hunter, ~40 town).
const VENISON_MEALS_BOUGHT := {"hamlet": 64.0, "town": 40.0}
const REEVE_POTTAGE_MEALS := 10.0  # from his 5 kg grain pay
const CART_HOURS := 2.0 * 2.0 * 1.65 * DAYS  # two round trips a day, ~1.65 h each way
const MULE_WINTER_STRAW := 3.0 * SimClock.DAYS_PER_SEASON  # 3 a day for the winter days
const LORDS_SHARE := 0.10
const REEVE_KEEPS_F := 40.0  # 10d a year from the rents he collects
const REEVE_GRAIN_KG := 5.0
const LORDS_RESERVE_KG := 20.0
const SUSTAINABLE_TREES := 120.0  # GDD §31
const TREES := 250.0
## How the spending on wants (or comforts) is split (GDD §33 order: clothes, inn meals, a better tool).
const COMFORT_SHARES := {"shop": 0.4, "inn": 0.4, "smith": 0.2}
const COMFORT_LABELS := {"shop": "clothes", "inn": "inn meals", "smith": "a better tool"}
## Clothes a person wears out in a year (GDD §28: a tunic lasts 80 days, a hood 96, shoes 48, a
## cloak 160), which sets what the shop's clothes money buys. Cloaks are imported (from stock).
const CLOTHES := {"tunic": 80.0, "hood": 96.0, "shoes": 48.0, "cloak": 160.0}
## What each piece takes: flax fibre (g) for the linen, leather for the shoes (a hide's leather
## makes two pairs), and the shop's hours to make it (spinning 10 h a kg, weaving 4 h a bolt).
const FIBRE_G := {"tunic": 1000.0, "hood": 500.0}
const LEATHER_PER_PAIR := 0.5
const SHOP_HOURS := {"tunic": 10.0 + 4.0 + 3.0, "hood": (10.0 + 4.0 + 2.0) / 2.0, "shoes": 1.0}
## Each farm's flax plot (D38): 25 tiles, 1 kg of straw a tile, 5 kg of straw to a kg of fibre.
const FLAX_TILES := 25.0
## A pot lasts this many batches of pottage (D39), and its making takes about this long:
## throwing (30 min), digging its clay (2 kg of 10 kg in 30 min) and the shelf and kiln.
const POT_HOURS := 0.5 + 0.1 + 0.05

var db: ContentDB
var households: Array[Dictionary] = []
var by_id: Dictionary = {}
var facts: Array[String] = []
## What the woodward must supply this year (item -> quantity).
var wood_out := {}
## Tool uses: tool id -> {household id: uses}
var tool_uses := {}
var stock_used := {}
var comforts := true
## Wants (§C3, D30) or Phase 1's comforts (--no-wants): which tools are mended when, and the label.
var wants := true
var scenario := PackedStringArray()
## "base" or "observed": which prices the model uses.
var price_mode := "base"
## Today's prices: "hamlet|item" / "town|item" -> farthings per base unit (median reference price).
var observed := {}
var observe_note := ""
## Grain sold from each farm (kg) and grain no one could supply, per settlement.
var grain_short := {}
var fibre_sold := {}
var bark_used_kg := 0.0
## Venison meals GDD §32 counts on that the buyers' ready food has no room for.
var venison_unsold := 0.0


func _initialize() -> void:
	var args := CmdArgs.parse(OS.get_cmdline_user_args())
	db = ContentDB.shared()
	for pair in str(args.get("price", "")).split(",", false):
		var parts := pair.split(":")
		if parts.size() == 2 and db.item(parts[0]) != null:
			db.item(parts[0]).base_value_f = parts[1].to_float()
			scenario.append("%s at %sf" % [parts[0], parts[1]])
		else:
			print("Ignoring --price entry '%s' (use item_id:value)" % pair)
	comforts = not args.has("no-comforts")
	wants = not args.has("no-wants")
	if not wants:
		scenario.append("the comforts in place of wants")
	if not comforts:
		scenario.append("no spending on %s" % _spend_word())
	if not args.has("base-only"):
		_observe(_parse_seeds(str(args.get("observe", "1-4"))), str(args.get("observe-days", "32")).to_int())
	var base := _model("base")
	var today: Dictionary = _model("observed") if not observed.is_empty() else {}
	var report := _report(base, today)
	if args.has("summary"):
		print(report.split("## Each household")[0])
	else:
		print(report)
	if args.has("md"):
		var file := FileAccess.open(str(args["md"]), FileAccess.WRITE)
		if file:
			file.store_string(report)
			file.close()
			print("Report written: %s" % args["md"])
		else:
			print("Could not write %s" % args["md"])
	quit()


static func _parse_seeds(text: String) -> Array[int]:
	var out: Array[int] = []
	for part in text.split(",", false):
		if part.contains("-"):
			for s in range(part.get_slice("-", 0).to_int(), part.get_slice("-", 1).to_int() + 1):
				out.append(s)
		else:
			out.append(part.to_int())
	return out


# --- Today's prices: the boards' median reference prices over a few runs ----------

func _observe(seeds: Array[int], days: int) -> void:
	var samples := {}
	var t0 := Time.get_ticks_msec()
	for seed_value in seeds:
		var w := WorldState.new(seed_value)
		w.wants = wants  # before its households' first plan
		StartingPeople.populate(w, StartingVillage.build(w))
		for d in days:
			w.run_ticks(w.ticks_until_next_day())
			for board in w.market.settlements():
				var settlement := "hamlet" if str(board) == "hamlet" else "town"
				for item_id in db.items:
					var key := "%s|%s" % [settlement, item_id]
					if not samples.has(key):
						samples[key] = []
					(samples[key] as Array).append(w.market.ref_price(str(board), str(item_id)))
	for key in samples:
		var values: Array = samples[key]
		values.sort()
		observed[key] = values[values.size() >> 1]
	observe_note = "the median of each board's reference price over %d days on seeds %s (%.0f s)" % [days,
		", ".join(seeds.map(func(s: int) -> String: return str(s))), (Time.get_ticks_msec() - t0) / 1000.0]


## Farthings per base unit of an item on a settlement's board, by the model's prices.
func _price(item_id: String, settlement: String) -> float:
	if price_mode == "observed":
		return float(observed.get("%s|%s" % [settlement, item_id], db.item(item_id).base_price_per_unit()))
	return db.item(item_id).base_price_per_unit()


# --- One run of the model -----------------------------------------------------------

func _model(mode: String) -> Dictionary:
	price_mode = mode
	households = []
	by_id = {}
	facts = []
	wood_out = {"firewood": 0.0, "plank": 0.0, "charcoal": 0.0, "arrow": 0.0, "flail": 0.0}
	tool_uses = {}
	stock_used = {}
	grain_short = {"hamlet": 0.0, "town": 0.0}
	fibre_sold = {}
	bark_used_kg = 0.0
	_define_households()
	var hearth_fuel := _hearth_fuel_per_year()
	_farming()
	_food()
	_venison()
	_bread()
	_pottage_grain()
	_firewood(hearth_fuel)
	_market_trips()
	var first_pass := _woodward_volumes()
	_smithing(first_pass)
	_pots()
	_woodward_sales()
	_dues()
	_record_net_before_comforts()
	if comforts:
		_comforts()
	_woodward_work()
	_leftovers()
	return {"households": households.duplicate(true), "facts": facts.duplicate(), "stock": stock_used.duplicate(),
		"hearth": hearth_fuel}


# --- Households (GDD §23-26) --------------------------------------------------

func _define_households() -> void:
	# id, name, settlement, people, dues {label: f}, starting coin in f, role, extra
	_hh("h_farmer", "Hamlet farmer", "hamlet", 3, {"Rent": 24}, 120, "farmer", {"fields": 300})
	_hh("h_baker", "Hamlet baker", "hamlet", 2, {"Oven & mill lease": 8}, 120, "baker")  # no rent (D49)
	_hh("woodward", "Woodward", "hamlet", 2, {"Rent": 16, "Cutting licence": 16}, 100, "woodward")
	_hh("hunter", "Hunter", "hamlet", 1, {"Rent": 16, "Hunting licence": 12}, 60, "hunter")
	_hh("reeve", "Reeve", "hamlet", 1, {}, 80, "reeve")
	_hh("manor", "Manor", "town", 5, {}, 1200, "manor", {"hearths": 2})
	_hh("smith", "Smith", "town", 3, {"Rent": 16}, 160, "smith")
	_hh("shop", "General shop", "town", 2, {"Rent": 16}, 240, "shop")
	_hh("inn", "Inn", "town", 3, {"Rent": 32}, 160, "inn")
	_hh("t_baker", "Town baker", "town", 2, {"Rent": 16, "Oven & mill lease": 8}, 120, "baker")
	_hh("carter", "Carter", "town", 2, {"Rent": 16}, 80, "carter")
	_hh("t_farm_a", "Town farmers A", "town", 4, {"Rent": 24}, 80, "farmer", {"fields": 200})
	_hh("t_farm_b", "Town farmers B", "town", 3, {"Rent": 24}, 80, "farmer", {"fields": 200})
	_hh("t_farm_c", "Town farmers C", "town", 3, {"Rent": 24}, 80, "farmer", {"fields": 200})


func _hh(id: String, name: String, settlement: String, people: int, dues: Dictionary, coin_f: float,
		role: String, extra: Dictionary = {}) -> void:
	var h := {"id": id, "name": name, "settlement": settlement, "people": people, "dues": dues, "coin": coin_f,
		"role": role, "hearths": 1, "fields": 0, "income": {}, "cost": {}, "hours": {}, "bread_meals": 0.0,
		"pottage_meals": 0.0, "venison_meals": 0.0, "deadwood": 0.0, "net_before": 0.0, "batches": 0.0}
	h.merge(extra, true)
	households.append(h)
	by_id[id] = h


func _in(settlement: String, role: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for h in households:
		if h["settlement"] == settlement and (role == "" or h["role"] == role):
			out.append(h)
	return out


func _baker_of(settlement: String) -> Dictionary:
	return by_id["h_baker"] if settlement == "hamlet" else by_id["t_baker"]


# --- Money and work -------------------------------------------------------------

func _line(table: Dictionary, label: String, amount: float) -> void:
	table[label] = float(table.get(label, 0.0)) + amount


func _pay(payer: Dictionary, payee: Dictionary, amount: float, cost_label: String, income_label: String) -> void:
	if amount <= 0.0 or payer["id"] == payee["id"]:
		return
	_line(payer["cost"], cost_label, amount)
	_line(payee["income"], income_label, amount)


func _net(h: Dictionary) -> float:
	return _sum(h["income"]) - _sum(h["cost"])


func _kg(item_id: String, qty: float) -> float:
	var d := db.item(item_id)
	return qty / 1000.0 if d.measure == ItemDef.Measure.GRAMS else qty * d.piece_mass_kg


## Buyer pays seller for qty base units (grams or pieces), at the seller's board price (x1.25 at
## a counter). Goods crossing between the settlements pay the carter's freight (the buyer, unless
## the seller carries them).
## `at_buyers_board`: sold on the buyer's board at its price (the woodward's woodpile in town, D45).
func _sell(seller: Dictionary, buyer: Dictionary, item_id: String, qty: float, retail: bool, seller_pays_freight := false,
		at_buyers_board := false) -> void:
	if qty <= 0.0:
		return
	var name := db.item(item_id).display_name
	var board: String = buyer["settlement"] if at_buyers_board else seller["settlement"]
	_pay(buyer, seller, _price(item_id, board) * qty * (RETAIL if retail else 1.0), name, name)
	if seller["settlement"] != buyer["settlement"]:
		var freight := _kg(item_id, qty) / 20.0 * FREIGHT_F_PER_20KG
		_pay(seller if seller_pays_freight else buyer, by_id["carter"], freight, "Freight", "Freight")


func _work(h: Dictionary, label: String, hours: float) -> void:
	if hours > 0.0:
		_line(h["hours"], label, hours)


func _use_tool(tool_id: String, h: Dictionary, uses: float) -> void:
	if not tool_uses.has(tool_id):
		tool_uses[tool_id] = {}
	var t: Dictionary = tool_uses[tool_id]
	t[h["id"]] = float(t.get(h["id"], 0.0)) + uses


func _recipe_hours(recipe_id: String) -> float:
	return db.recipe(recipe_id).work_minutes / 60.0


# --- Farming: harvest, the lord's share, seed, surplus; flax -------------------

func _farming() -> void:
	var fibre_per_tile: float = 1000.0 / db.recipe("scutch_flax").inputs["retted_flax"] * db.recipe("scutch_flax").outputs["flax_fibre"]
	for h in households:
		if h["role"] != "farmer":
			continue
		var tiles: float = h["fields"]
		var grain_kg: float = tiles * db.recipe("thresh").outputs["grain"] / 1000.0
		h["grain_kg"] = grain_kg
		h["share_kg"] = grain_kg * LORDS_SHARE
		h["seed_kg"] = tiles * db.plant("wheat").seed_per_tile / 1000.0
		h["surplus_kg"] = grain_kg - h["share_kg"] - h["seed_kg"]
		h["sold_kg"] = 0.0
		h["straw"] = tiles * db.recipe("thresh").outputs["straw"]
		_work(h, "Sow, harvest, thresh", tiles * (_recipe_hours("sow_wheat") + _recipe_hours("harvest_wheat") + _recipe_hours("thresh")))
		_use_tool("sickle", h, tiles)
		_use_tool("flail", h, tiles)
		# The flax plot (D38): sown, pulled, retted, scutched; the fibre is sold to the shop (below).
		h["fibre_g"] = FLAX_TILES * fibre_per_tile
		_work(h, "Flax: sow, pull, ret, scutch", FLAX_TILES * (_recipe_hours("sow_flax") + _recipe_hours("pull_flax")
			+ _recipe_hours("ret_flax") + _recipe_hours("scutch_flax")))


# --- Food: who eats what (the planner's rules, GDD §33) ---------------------------

## Farm households cook their own grain as pottage; the bakers eat their own bread; the hunter
## eats half his meals as fresh venison (GDD §23, §33). Everyone else (the buyers) buys ready food
## for half its meals (HouseholdPlanner.BREAD_SHARE) and grain to cook the other half. Their ready
## food is the hunter's venison as far as GDD §32's meals go (about 64 in the hamlet, 40 in town,
## shared by the people of the buyers' households, but no more than a household's ready half),
## and bread for the rest.
func _food() -> void:
	var pottage: RecipeDef = db.recipe("cook_pottage")
	var per_batch: float = pottage.outputs["pottage"]
	venison_unsold = 0.0
	for settlement in ["hamlet", "town"]:
		var buyers_people := 0.0
		for h in _in(settlement):
			if not h["role"] in ["farmer", "baker", "hunter"]:
				buyers_people += h["people"]
		var venison_left: float = VENISON_MEALS_BOUGHT[settlement]
		for h in _in(settlement):
			var meals: float = h["people"] * MEALS_PER_PERSON
			var other := meals
			if h["role"] == "hunter":
				h["venison_meals"] = HUNTER_OWN_MEALS
				other -= HUNTER_OWN_MEALS
			if h["role"] == "reeve":
				other -= REEVE_POTTAGE_MEALS
				h["batches"] += REEVE_POTTAGE_MEALS / per_batch
			if h["role"] == "farmer":
				var batches: float = other / per_batch
				h["surplus_kg"] -= batches * pottage.inputs["grain"] / 1000.0
				h["batches"] += batches
				_work(h, "Cook pottage", batches * pottage.work_minutes / 60.0)
			elif h["role"] == "baker":
				h["own_loaves"] = other
			else:
				var ready: float = other * HouseholdPlanner.BREAD_SHARE
				if h["role"] != "hunter":
					var venison := minf(VENISON_MEALS_BOUGHT[settlement] * h["people"] / buyers_people, ready)
					h["venison_meals"] = venison
					venison_left -= venison
					ready -= venison
				h["bread_meals"] = ready
				h["pottage_meals"] = other * (1.0 - HouseholdPlanner.BREAD_SHARE)
				h["batches"] += h["pottage_meals"] / per_batch
				_work(h, "Cook pottage", h["pottage_meals"] / per_batch * pottage.work_minutes / 60.0)
		venison_unsold += maxf(venison_left, 0.0)


## Grain from the board for a buyer: the local farms' surplus first, then the other settlement's
## (with freight). What no farm has left is short.
func _buy_grain(buyer: Dictionary, kg: float, label_short := true) -> float:
	var settlement: String = buyer["settlement"]
	var other := "town" if settlement == "hamlet" else "hamlet"
	var remaining := kg
	for source in [settlement, other]:
		for farmer in _in(source, "farmer"):
			var take := minf(remaining, float(farmer["surplus_kg"]) - float(farmer["sold_kg"]))
			if take <= 0.0:
				continue
			_sell(farmer, buyer, "grain", take * 1000.0, false)
			farmer["sold_kg"] = float(farmer["sold_kg"]) + take
			remaining -= take
	if label_short:
		grain_short[settlement] = float(grain_short[settlement]) + remaining
	return kg - remaining


func _pottage_grain() -> void:
	var per_batch_kg: float = db.recipe("cook_pottage").inputs["grain"] / 1000.0
	for h in households:
		if float(h["pottage_meals"]) > 0.0:
			_buy_grain(h, h["pottage_meals"] / db.recipe("cook_pottage").outputs["pottage"] * per_batch_kg)


# --- The hunter: deer, venison, hides tanned (D35) -------------------------------

func _venison() -> void:
	var hunter: Dictionary = by_id["hunter"]
	var raw_kg: float = DEER_PER_YEAR * db.recipe("butcher_deer").outputs["venison_raw"] / 1000.0
	var own_kg: float = HUNTER_OWN_MEALS / db.recipe("roast_venison").outputs["venison_roast"]
	var preserved_kg := raw_kg - own_kg
	var salted_kg := preserved_kg * SALTED_SHARE
	var smoked_kg := preserved_kg - salted_kg
	_work(hunter, "Hunt and butcher", DEER_PER_YEAR * (HUNT_HOURS_PER_DEER + _recipe_hours("butcher_deer")))
	_work(hunter, "Smoke, salt, roast", smoked_kg / 4.0 * _recipe_hours("smoke_venison")
		+ salted_kg / 4.0 * _recipe_hours("salt_venison") + own_kg * _recipe_hours("roast_venison"))
	_use_tool("knife", hunter, DEER_PER_YEAR + salted_kg / 4.0)
	# Inputs: salt from the shop, firewood for the smokehouse, arrows from the woodward.
	var salt_g: float = salted_kg / 4.0 * db.recipe("salt_venison").inputs["salt"]
	_sell(by_id["shop"], hunter, "salt", salt_g, true)
	stock_used["salt (kg)"] = salt_g / 1000.0
	hunter["oven_firewood"] = smoked_kg / 4.0 * db.recipe("smoke_venison").inputs["firewood"]
	_sell(by_id["woodward"], hunter, "arrow", DEER_PER_YEAR * ARROWS_LOST_PER_DEER, true)
	wood_out["arrow"] += DEER_PER_YEAR * ARROWS_LOST_PER_DEER
	# Sales: preserved venison (2 meals per kg) to everyone else, at the counter.
	for h in households:
		if h["role"] == "hunter":
			continue
		var kg: float = h["venison_meals"] / db.item("venison_smoked").meals
		_sell(hunter, h, "venison_smoked", kg * 1000.0, true)
	# Tanning: each hide with 2 kg of bark from the woodward, the leather sold to the shop (below).
	var tan := db.recipe("tan_hide")
	var hides: float = DEER_PER_YEAR * db.recipe("butcher_deer").outputs["hide"]
	bark_used_kg = hides * tan.inputs["bark"] / 1000.0
	_sell(by_id["woodward"], hunter, "bark", hides * tan.inputs["bark"], false)
	hunter["leather"] = hides * tan.outputs["leather"]
	_work(hunter, "Tan hides", hides * _recipe_hours("tan_hide"))
	facts.append("Venison: %d deer give %.0f kg; the hunter eats %.0f kg fresh and sells %.0f kg smoked and %.0f kg salted (%.0f meals of it find no buyer: farms and bakers eat their own), and tans %.0f hides." % [
		DEER_PER_YEAR, raw_kg, own_kg, smoked_kg, salted_kg, venison_unsold, hides])


# --- Bread ---------------------------------------------------------------------

func _bread() -> void:
	var dough_per_kg_flour: float = db.recipe("knead_dough").outputs["dough"] / (db.recipe("knead_dough").inputs["flour"] / 1000.0)
	var loaves_per_dough: float = float(db.recipe("bake_bread").outputs["bread"]) / db.recipe("bake_bread").inputs["dough"]
	var flour_per_kg_grain: float = db.recipe("mill_flour").outputs["flour"] / float(db.recipe("mill_flour").inputs["grain"])
	var loaves_per_kg_grain := flour_per_kg_grain * dough_per_kg_flour * loaves_per_dough
	var loaves_per_batch: float = db.recipe("bake_bread").outputs["bread"]
	var firewood_per_batch: float = db.recipe("bake_bread").inputs["firewood"]

	# The manor eats the town's lord's share as bread: the baker mills it for a 1/16 toll in
	# grain, and the manor's servants bake it in the lord's oven.
	var manor: Dictionary = by_id["manor"]
	var share_kg := 0.0
	for h in _in("town", "farmer"):
		share_kg += h["share_kg"]
	var manor_loaves := minf(share_kg * 15.0 / 16.0 * loaves_per_kg_grain, manor["bread_meals"] + manor["pottage_meals"])
	_pay(manor, by_id["t_baker"], manor_loaves / loaves_per_batch * OVEN_FEE_F, "Oven fees", "Oven fees")
	_work(by_id["t_baker"], "Mill for the toll", share_kg * _recipe_hours("mill_flour"))
	manor["oven_firewood"] = manor_loaves / loaves_per_batch * firewood_per_batch
	# The lord's bread covers the manor's bread first, then its pottage.
	var from_bread := minf(manor_loaves, manor["bread_meals"])
	manor["bread_meals"] -= from_bread
	var from_pottage: float = manor_loaves - from_bread
	manor["batches"] -= from_pottage / db.recipe("cook_pottage").outputs["pottage"]
	manor["pottage_meals"] -= from_pottage
	var toll_received := {"hamlet": 0.0, "town": share_kg / 16.0}

	# Counter sales. Town buyers get a share from the hamlet baker's market-day stall.
	var h_baker: Dictionary = by_id["h_baker"]
	var t_baker: Dictionary = by_id["t_baker"]
	var baked_by := {"hamlet": h_baker["own_loaves"], "town": t_baker["own_loaves"]}
	var town_counter := 0.0
	for h in households:
		if h["role"] == "baker" or h["bread_meals"] <= 0.0:
			continue
		var loaves: float = h["bread_meals"]
		if h["settlement"] == "hamlet":
			_sell(h_baker, h, "bread", loaves, true)
			baked_by["hamlet"] += loaves
		else:
			var from_hamlet := loaves * HAMLET_BAKER_TOWN_SHARE
			_sell(h_baker, h, "bread", from_hamlet, true, true)
			_sell(t_baker, h, "bread", loaves - from_hamlet, true)
			baked_by["hamlet"] += from_hamlet
			baked_by["town"] += loaves - from_hamlet
			town_counter += loaves
	_pay(h_baker, manor, MARKET_DAYS * STALL_F, "Stall fees", "Stall fees")
	_pay(h_baker, by_id["carter"], MARKET_DAYS * 2.0 * RIDE_F, "Cart rides", "Rides")
	_work(h_baker, "Market-day stall", MARKET_DAYS * 6.0)

	# Each baker mills, kneads and bakes; its grain comes from the toll and the board.
	var need := {}
	for settlement in ["hamlet", "town"]:
		var baker := _baker_of(settlement)
		var to_bake: float = baked_by[settlement]
		need[settlement] = to_bake / loaves_per_kg_grain - toll_received[settlement]
		baker["oven_firewood"] = to_bake / loaves_per_batch * firewood_per_batch
		_work(baker, "Mill, knead, bake", to_bake / loaves_per_kg_grain * _recipe_hours("mill_flour")
			+ to_bake / loaves_per_dough * _recipe_hours("knead_dough")
			+ to_bake / loaves_per_batch * _recipe_hours("bake_bread"))

	# The reeve's 5 kg pay and the lord's reserve stay in the hamlet barn; the rest of the share is sold.
	var hamlet_share := 0.0
	for h in _in("hamlet", "farmer"):
		hamlet_share += h["share_kg"]
	var lord_sells_kg := maxf(hamlet_share - REEVE_GRAIN_KG - LORDS_RESERVE_KG, 0.0)
	_pay(h_baker, manor, lord_sells_kg * 1000.0 * _price("grain", "hamlet"), "Grain", "Lord's grain sold")
	need["hamlet"] -= lord_sells_kg
	for settlement in ["hamlet", "town"]:
		_buy_grain(_baker_of(settlement), maxf(need[settlement], 0.0))
	facts.append("Bread: the hamlet baker bakes %.0f loaves a year (%.0f of them sold at Hale Market's stall) and the town baker %.0f." % [
		baked_by["hamlet"], town_counter * HAMLET_BAKER_TOWN_SHARE, baked_by["town"]])


# --- Firewood: hearths, ovens, smokehouse, kiln ------------------------------------

func _hearth_fuel_per_year() -> float:
	var hearth := db.workstation("hearth")
	var per_day := StationSystem.HEARTH_HOURS_PER_DAY / hearth.fuel_hours_per_unit
	var winter_days := float(SimClock.DAYS_PER_SEASON)
	return per_day * (DAYS - winter_days) + per_day * hearth.winter_fuel_multiplier * winter_days


func _firewood(hearth_fuel: float) -> void:
	var deadwood := TREES * db.plant("tree").deadwood_per_day * DAYS
	var gatherers: Array[Dictionary] = []
	for h in _in("hamlet"):
		if h["role"] != "woodward":
			gatherers.append(h)
	for h in gatherers:
		h["deadwood"] = deadwood / gatherers.size()
		_work(h, "Gather deadwood", h["deadwood"] * _recipe_hours("gather_deadwood"))
	var total := 0.0
	for h in households:
		var need: float = h["hearths"] * hearth_fuel + float(h.get("oven_firewood", 0.0)) - h["deadwood"]
		total += need + h["deadwood"]
		wood_out["firewood"] += need
		if h["role"] != "woodward":  # the woodward burns his own
			# Town households buy it at his woodpile there, at the town's price; he pays the freight (D45).
			var away: bool = h["settlement"] != by_id["woodward"]["settlement"]
			_sell(by_id["woodward"], h, "firewood", need, false, away, away)
	facts.append("Firewood: each hearth burns %.0f bundles a year (%.0ff at base). All households burn %.0f; deadwood covers %.0f and the woodward cuts the rest, selling the town's from his woodpile there and paying the freight (D45)." % [
		hearth_fuel, hearth_fuel * db.item("firewood").base_value_f, total, deadwood])


# --- Market days: rides, stalls, inn meals ------------------------------------

func _market_trips() -> void:
	var trips := VISITORS_PER_MARKET_DAY * MARKET_DAYS
	var travellers := [by_id["h_farmer"], by_id["woodward"], by_id["hunter"]]
	for h in travellers:
		var share := float(trips) / travellers.size()
		_pay(h, by_id["carter"], share * 2.0 * RIDE_F, "Cart rides", "Rides")
		_pay(h, by_id["manor"], share * STALL_F, "Stall fees", "Stall fees")
		_pay(h, by_id["inn"], share * INN_MEAL_F, "Inn meals", "Meals served")
		_work(h, "Market days", share * 6.0)
	_inn_meals(trips)
	_work(by_id["carter"], "Cart runs", CART_HOURS)
	# The mule's winter straw, from the town's farmers.
	_sell(by_id["t_farm_a"], by_id["carter"], "straw", MULE_WINTER_STRAW, false)
	var straw := 0.0
	for h in households:
		straw += float(h.get("straw", 0.0))
	facts.append("Straw: threshing gives %.0f bundles a year; the mule eats %.0f. Thatch and bedding are not modelled." % [straw, MULE_WINTER_STRAW])


## Meals the inn serves: pottage it cooks from grain off the board (half a kg a meal).
func _inn_meals(meals: float) -> void:
	var inn: Dictionary = by_id["inn"]
	var pottage := db.recipe("cook_pottage")
	_buy_grain(inn, meals / pottage.outputs["pottage"] * pottage.inputs["grain"] / 1000.0)
	inn["batches"] += meals / pottage.outputs["pottage"]
	_work(inn, "Cooking and serving", meals * 0.5)


# --- The woodward ----------------------------------------------------------------

func _woodward_volumes() -> Dictionary:
	var planks: float = wood_out["plank"] + wood_out["arrow"] / 8.0 + wood_out["flail"]
	var split: float = wood_out["firewood"] / db.recipe("split_firewood").outputs["firewood"]
	var logs: float = split + planks / db.recipe("saw_planks").outputs["plank"] \
		+ wood_out["charcoal"] / db.recipe("burn_charcoal").outputs["charcoal"] * db.recipe("burn_charcoal").inputs["log"]
	var trees: float = logs / db.recipe("fell_tree").outputs["log"]
	return {"logs": logs, "trees": trees, "split": split, "planks": planks, "axe_uses": trees + split}


func _woodward_sales() -> void:
	# Flails wear out on the threshing floor; the woodward makes new ones.
	var flail: ItemDef = db.item("flail")
	var uses: Dictionary = tool_uses.get("flail", {})
	for hid in uses:
		var new_flails: float = uses[hid] / flail.max_durability
		_sell(by_id["woodward"], by_id[hid], "flail", new_flails, true)
		wood_out["flail"] += new_flails


func _woodward_work() -> void:
	var w: Dictionary = by_id["woodward"]
	var v := _woodward_volumes()
	var saw_logs: float = v["planks"] / db.recipe("saw_planks").outputs["plank"]
	var charcoal_logs: float = wood_out["charcoal"] / db.recipe("burn_charcoal").outputs["charcoal"] * db.recipe("burn_charcoal").inputs["log"]
	_work(w, "Fell trees", v["trees"] * _recipe_hours("fell_tree"))
	_work(w, "Split firewood", v["split"] * _recipe_hours("split_firewood"))
	_work(w, "Saw, burn charcoal, make arrows and flails", saw_logs * _recipe_hours("saw_planks")
		+ charcoal_logs / 4.0 * _recipe_hours("burn_charcoal") + wood_out["arrow"] / 8.0 * _recipe_hours("make_arrows")
		+ wood_out["flail"] * _recipe_hours("make_flail"))
	var bark_kg: float = v["trees"] * db.recipe("fell_tree").outputs.get("bark", 0) / 1000.0
	facts.append("Timber: the woodward fells %.0f trees a year (the forest can sustain about %.0f), stripping %.0f kg of bark; the hunter's tanning takes %.0f kg." % [
		v["trees"], SUSTAINABLE_TREES, bark_kg, bark_used_kg])


# --- The smith: new tools, repairs, pots -----------------------------------------

## A tool's life as the planner keeps it: [its uses as a share of a new one's, its repairs]. It's
## mended when worn below the threshold (HouseholdPlanner: 40% with wants, once the savings are
## met, as in a steady year, unless the mend would leave its maximum below half a new one's, when
## it waits for 20%; 20% with the comforts) while its maximum is at least half a new one's
## (Services.REPAIRABLE_ABOVE); each repair lowers the maximum 20% and restores half the new
## maximum, up to it. Past mending, a new one is bought and the old one worn out first.
func _tool_life() -> Array:
	var life := 1.0
	var top := 1.0
	var repairs := 0
	while top >= Services.REPAIRABLE_ABOVE and repairs < 20:
		top *= 1.0 - REPAIR_MAX_LOSS
		var t := HouseholdPlanner.TOOL_WANTED_BELOW if wants and top >= HouseholdPlanner.MEND_LEAVES \
			else HouseholdPlanner.TOOL_REPLACE_BELOW
		life += maxf(minf(t + REPAIR_RESTORES * top, top) - t, 0.0)
		repairs += 1
	return [life, repairs]


## "wants" or "comforts".
func _spend_word() -> String:
	return "wants" if wants else "comforts"


func _smithing(woodward_pass: Dictionary) -> void:
	var smith: Dictionary = by_id["smith"]
	_use_tool("axe", by_id["woodward"], woodward_pass["axe_uses"])
	_use_tool("knife", by_id["woodward"], wood_out["arrow"] / 8.0)
	var forge := {"axe": "forge_axe", "sickle": "forge_sickle", "knife": "forge_knives"}
	var lines := PackedStringArray()
	for tool_id in ["axe", "sickle", "knife"]:
		var d: ItemDef = db.item(tool_id)
		var r: RecipeDef = db.recipe(forge[tool_id])
		var per_batch: float = r.outputs[tool_id]
		var tool_life := _tool_life()
		var repairs_each := int(tool_life[1])
		var life_uses := d.max_durability * float(tool_life[0])
		var uses: Dictionary = tool_uses.get(tool_id, {})
		var total_new := 0.0
		var total_repairs := 0.0
		var total_uses := 0.0
		for hid in uses:
			var new_tools: float = uses[hid] / life_uses
			var repairs := new_tools * repairs_each
			_sell(smith, by_id[hid], tool_id, new_tools, true)
			_pay(by_id[hid], smith, repairs * REPAIR_F, "Tool repairs", "Repairs")
			total_new += new_tools
			total_repairs += repairs
			total_uses += uses[hid]
		_forge(smith, r, total_new / per_batch)
		_work(smith, "Forge and repair", total_repairs * _recipe_hours("repair_tool"))
		var charcoal: float = total_repairs * db.recipe("repair_tool").inputs["charcoal"]
		_sell(by_id["woodward"], smith, "charcoal", charcoal, false)
		wood_out["charcoal"] += charcoal
		lines.append("%.1f %s (%.0f uses, repaired up to %d times each)" % [total_new, d.display_name.to_lower() + "s", total_uses, repairs_each])
	facts.append("Tools: a year wears out " + ", ".join(lines) + ".")


## The smith forges `batches` of a recipe, buying charcoal and planks from the woodward.
func _forge(smith: Dictionary, r: RecipeDef, batches: float) -> void:
	_work(smith, "Forge and repair", batches * r.work_minutes / 60.0)
	var charcoal: float = batches * r.inputs.get("charcoal", 0)
	var planks: float = batches * r.inputs.get("plank", 0)
	_sell(by_id["woodward"], smith, "charcoal", charcoal, false)
	_sell(by_id["woodward"], smith, "plank", planks, false)
	wood_out["charcoal"] += charcoal
	wood_out["plank"] += planks
	stock_used["iron bars"] = float(stock_used.get("iron bars", 0.0)) + batches * r.inputs["iron_bar"]


## Cooking pots (D39): every batch of pottage wears a pot; each household buys new ones at the
## smith's counter, and the smith fires them with firewood from the woodward (a bundle for two).
func _pots() -> void:
	var smith: Dictionary = by_id["smith"]
	var per_pot: float = db.item("pot").max_durability
	var fire := db.recipe("fire_pots")
	var total := 0.0
	for h in households:
		var pots: float = maxf(float(h["batches"]), 0.0) / per_pot
		total += pots
		_sell(smith, h, "pot", pots, true)
	var firewood: float = total / fire.outputs["pot"] * fire.inputs["firewood"]
	_sell(by_id["woodward"], smith, "firewood", firewood, false)
	wood_out["firewood"] += firewood
	_work(smith, "Pottery", total * POT_HOURS)
	facts.append("Pots: households cook %.0f batches of pottage a year and wear out %.1f pots (%.0f batches each); the smith fires them with %.0f firewood." % [
		_total_batches(), total, per_pot, firewood])


func _total_batches() -> float:
	var n := 0.0
	for h in households:
		n += maxf(float(h["batches"]), 0.0)
	return n


# --- Dues: rents, leases, licences ----------------------------------------------

func _dues() -> void:
	var reeve: Dictionary = by_id["reeve"]
	var manor: Dictionary = by_id["manor"]
	var hamlet_dues := 0.0
	for h in households:
		for label in h["dues"]:
			var amount: float = h["dues"][label]
			if h["settlement"] == "hamlet":
				_pay(h, reeve, amount, label, "Dues collected")
				hamlet_dues += amount
			else:
				_pay(h, manor, amount, label, "Rents and leases")
	_pay(reeve, manor, hamlet_dues - REEVE_KEEPS_F, "Dues passed to the steward", "Hamlet dues")


# --- Comforts (GDD §33) ------------------------------------------------------------

func _record_net_before_comforts() -> void:
	for h in households:
		h["net_before"] = _net(h)


## Households above their savings target spend the excess on comforts. In a steady year that is
## their whole surplus. The shop, inn and smith then spend what they earn the same way, so this
## repeats until the money stops reaching anyone still in deficit. The shop's clothes are made
## from the farms' flax fibre and the hunter's leather (D35, D38), as far as they go; cloaks and
## what's left come from its imported stock.
func _comforts() -> void:
	var axe: ItemDef = db.item("axe")
	var clothes_value := 0.0
	var meals := 0.0
	var tools := 0.0
	var wear := 0.0
	for item_id: String in CLOTHES:
		wear += db.item(item_id).base_value_f / CLOTHES[item_id]
	for round_index in 200:
		var spent_this_round := 0.0
		for h in households:
			var surplus := _net(h)
			if surplus <= 0.01:
				continue
			var shares := {}
			var share_total := 0.0
			for dest in COMFORT_SHARES:
				if dest != h["id"]:
					shares[dest] = COMFORT_SHARES[dest]
					share_total += COMFORT_SHARES[dest]
			for dest in shares:
				var amount: float = surplus * shares[dest] / share_total
				var seller: Dictionary = by_id[dest]
				_pay(h, seller, amount, "%s: %s" % [_spend_word().capitalize(), COMFORT_LABELS[dest]], "Sold: " + str(COMFORT_LABELS[dest]))
				if dest == "shop":
					clothes_value += amount
					_make_clothes(seller, amount, wear)
				elif dest == "inn":
					var n := amount / INN_MEAL_F
					meals += n
					_inn_meals(n)
				else:
					var n := amount / (_price("axe", "town") * RETAIL)
					tools += n
					_forge(seller, db.recipe("forge_axe"), n)
			spent_this_round += surplus
		var deficits_reached := true
		for dest in COMFORT_SHARES:
			if _net(by_id[dest]) < -0.01:
				deficits_reached = false
		if spent_this_round < 0.01 or (deficits_reached and round_index > 2):
			break
	facts.append("%s: households spend their surplus on %.0ff of clothes, %.0f inn meals and %.1f better tools a year." % [
		_spend_word().capitalize(), clothes_value, meals, tools])


## The shop makes the clothes `amount` (at the counter) buys, in the mix people wear them out,
## buying fibre from the farms and leather from the hunter while they have them.
func _make_clothes(shop: Dictionary, amount: float, wear: float) -> void:
	var base_value: float = amount / RETAIL
	var hunter: Dictionary = by_id["hunter"]
	for item_id: String in CLOTHES:
		var d := db.item(item_id)
		var pieces: float = base_value * (d.base_value_f / CLOTHES[item_id]) / wear / d.base_value_f
		if item_id == "shoes":
			var leather := minf(pieces * LEATHER_PER_PAIR, float(hunter.get("leather", 0.0)) - float(hunter.get("leather_sold", 0.0)))
			_sell(hunter, shop, "leather", leather, false)
			hunter["leather_sold"] = float(hunter.get("leather_sold", 0.0)) + leather
			stock_used["shoes (pairs)"] = float(stock_used.get("shoes (pairs)", 0.0)) + pieces - leather / LEATHER_PER_PAIR
		elif FIBRE_G.has(item_id):
			var need: float = pieces * FIBRE_G[item_id]
			for farmer in households:
				if farmer["role"] != "farmer" or need <= 0.0:
					continue
				var have: float = float(farmer["fibre_g"]) - float(fibre_sold.get(farmer["id"], 0.0))
				var take := minf(need, have)
				if take > 0.0:
					_sell(farmer, shop, "flax_fibre", take, false)
					fibre_sold[farmer["id"]] = float(fibre_sold.get(farmer["id"], 0.0)) + take
					need -= take
			if need > 0.0:
				stock_used["%ss" % item_id] = float(stock_used.get("%ss" % item_id, 0.0)) + need / FIBRE_G[item_id]
		else:
			stock_used["%ss" % item_id] = float(stock_used.get("%ss" % item_id, 0.0)) + pieces
		_work(shop, "Spin, weave, sew, make shoes", pieces * float(SHOP_HOURS.get(item_id, 0.0)))


## What's made and goes unsold: flax fibre, bark, leather; and grain no farm could supply.
func _leftovers() -> void:
	var fibre := 0.0
	var sold := 0.0
	for h in households:
		if h["role"] == "farmer":
			fibre += float(h["fibre_g"])
			sold += float(fibre_sold.get(h["id"], 0.0))
	facts.append("Flax: the farms scutch %.0f kg of fibre a year; the shop's clothes take %.1f kg of it." % [fibre / 1000.0, sold / 1000.0])
	var hunter: Dictionary = by_id["hunter"]
	facts.append("Leather: the hunter tans %.0f a year; the shop's shoes take %.1f." % [float(hunter.get("leather", 0.0)), float(hunter.get("leather_sold", 0.0))])
	var unsold := 0.0
	for h in households:
		if h["role"] == "farmer":
			unsold += float(h["surplus_kg"]) - float(h["sold_kg"])
	var short: float = float(grain_short["hamlet"]) + float(grain_short["town"])
	if short > 0.5:
		facts.append("**Grain: the region is %.0f kg short in a normal year** (hamlet %.0f, town %.0f): stores would shrink every year." % [
			short, grain_short["hamlet"], grain_short["town"]])
	else:
		facts.append("Grain: after seed, the lord's share, the farms' own pottage, everyone's bread and bought grain and the inn's meals, the region has %.0f kg to spare a year." % unsold)


# --- Report -------------------------------------------------------------------

func _sum(table: Dictionary) -> float:
	var total := 0.0
	for k in table:
		total += table[k]
	return total


func _report(base: Dictionary, today: Dictionary) -> String:
	var word := _spend_word()
	var main: Dictionary = today if not today.is_empty() else base
	var out := PackedStringArray()
	out.append("# Household budgets for one normal year")
	out.append("")
	out.append("Generated by `tools\\budget.cmd` (`game/tests/economy_budget.gd`) from the content data and the households in GDD §23-26, with the rules the planner follows today (step 14a, D42). Amounts are in farthings (4f = 1d). It counts coin only: food a household grows or bakes for itself isn't income or cost. Work hours compare with about %d hours a year per person (10 a day)." % int(WORK_HOURS_PER_PERSON))
	out.append("")
	if not today.is_empty():
		out.append("**Two sets of prices**: base prices (the economy as designed) and today's: %s, as in a new world: the labour board on, NPC theft on, pots needed and %s. The detailed sections below use today's prices." % [observe_note, word])
	else:
		out.append("**Prices**: base prices only.")
	out.append("")
	if not scenario.is_empty():
		out.append("**Scenario:** %s." % ", ".join(scenario))
		out.append("")
	var base_by := {}
	for h: Dictionary in base["households"]:
		base_by[h["id"]] = h
	out.append("| Household | People | Net at base prices, before / after %s | Net at today's prices, before / after %s | Coin at start | Years until broke (today) | Work hours per person |" % [word, word])
	out.append("|---|---|---|---|---|---|---|")
	var net_total := 0.0
	var cant_pay := PackedStringArray()
	for h: Dictionary in main["households"]:
		var b: Dictionary = base_by[h["id"]]
		var net := _net(h)
		net_total += net
		var years := "—" if net >= -0.5 else "%.1f" % (h["coin"] / -net)
		var hours: float = _sum(h["hours"]) / h["people"]
		var today_cell := "—" if today.is_empty() else "%+.0f / **%+.0f**" % [h["net_before"], net]
		out.append("| %s | %d | %+.0f / %+.0f | %s | %.0f | %s | %.0f |" % [h["name"], h["people"], b["net_before"], _net(b),
			today_cell, h["coin"], years, hours])
		if float(h["net_before"]) < -0.5:
			cant_pay.append("%s (%+.0ff a year before %s, %+.0ff after)" % [h["name"], h["net_before"], word, net])
	out.append("")
	out.append("Check: all households together net %+.2ff (should be 0, since every coin paid is someone's income)." % net_total)
	out.append("")
	out.append("**Can't pay their way%s**: %s." % [" at today's prices" if not today.is_empty() else "",
		", ".join(cant_pay) if not cant_pay.is_empty() else "none"])
	if not today.is_empty():
		out.append("")
		out.append("## Today's prices")
		out.append("")
		out.append("| Good | Base | Hamlet | Town |")
		out.append("|---|---|---|---|")
		for item_id in ["grain", "bread", "flour", "firewood", "charcoal", "plank", "venison_smoked", "straw", "bark",
				"leather", "flax_fibre", "salt", "axe", "sickle", "knife", "pot", "tunic", "shoes"]:
			var d := db.item(item_id)
			var unit := d.units_per_display_unit()
			var b := d.base_price_per_unit() * unit
			out.append("| %s | %.2f | %.2f (%.2fx) | %.2f (%.2fx) |" % [d.display_name, b,
				float(observed.get("hamlet|" + item_id, 0.0)) * unit, float(observed.get("hamlet|" + item_id, 0.0)) * unit / b,
				float(observed.get("town|" + item_id, 0.0)) * unit, float(observed.get("town|" + item_id, 0.0)) * unit / b])
	out.append("")
	out.append("## The economy%s" % (" at today's prices" if not today.is_empty() else ""))
	out.append("")
	for f in main["facts"]:
		out.append("- " + f)
	for k in main["stock"]:
		out.append("- Stock used from world creation: %.1f %s a year." % [main["stock"][k], k])
	out.append("")
	out.append("## Each household%s" % (" at today's prices" if not today.is_empty() else ""))
	for h: Dictionary in main["households"]:
		out.append("")
		out.append("### %s (%d)" % [h["name"], h["people"]])
		out.append("")
		out.append("| Income | f | | Costs | f |")
		out.append("|---|---|---|---|---|")
		var inc := _sorted_lines(h["income"])
		var cst := _sorted_lines(h["cost"])
		for i in maxi(inc.size(), cst.size()):
			var a: Array = inc[i] if i < inc.size() else ["", 0.0]
			var b: Array = cst[i] if i < cst.size() else ["", 0.0]
			out.append("| %s | %s | | %s | %s |" % [a[0], "" if a[0] == "" else "%.1f" % a[1], b[0], "" if b[0] == "" else "%.1f" % b[1]])
		var work := PackedStringArray()
		for line in _sorted_lines(h["hours"]):
			work.append("%s %.0f h" % [str(line[0]).to_lower(), line[1]])
		if not work.is_empty():
			out.append("")
			out.append("Work: " + ", ".join(work) + ".")
	out.append("")
	out.append("## Assumptions")
	out.append("")
	out.append("- Everyone eats 2 meals a day (%d a year). Farm households cook their own grain as pottage, the bakers eat their own bread, the hunter eats 16 meals of venison fresh, the reeve eats his 5 kg of grain pay, and everyone else buys ready food for half its other meals (the planner's BREAD_SHARE) and grain to cook the rest as pottage. Their ready food is venison as far as GDD §32's meals go (about 64 in the hamlet, 40 in town, no more than a household's ready half) and bread for the rest." % int(MEALS_PER_PERSON))
	out.append("- The manor's lord's share is milled by the town baker for a 1/16 toll and baked by its servants in the lord's oven for 1f a batch; it covers the manor's bread first.")
	out.append("- The hamlet baker sells a third of the town's counter bread from a stall on each market day, riding the cart and paying the freight and stall fee.")
	out.append("- Grain, firewood, charcoal, planks, bark, leather and flax fibre are bought in bulk at the seller's board price; bread, venison, tools, pots, salt and arrows at the counter (1.25x). Goods crossing between the settlements pay the carter 1f per 20 kg.")
	out.append("- Each hearth burns %.0f bundles a year (banked at night). Fallen deadwood is gathered by the hamlet households other than the woodward." % main["hearth"])
	out.append("- %d deer a year; the hunter eats 16 meals of it fresh, salts a quarter of the rest and smokes the remainder, and tans every hide with 2 kg of the woodward's bark. 2 arrows lost per deer." % int(DEER_PER_YEAR))
	out.append("- Tools are mended when worn below %d%% (%s), while their maximum is at least half a new one's: each repair lowers the maximum 20%% and restores half of it, so a tool is mended %d times and does %.2f times a new one's work. Every batch of pottage wears a pot (60 batches); pots are bought at the smith's counter, made from free clay and fired with a bundle of firewood for two." % [
		roundi((HouseholdPlanner.TOOL_WANTED_BELOW if wants else HouseholdPlanner.TOOL_REPLACE_BELOW) * 100),
		"wants, once the savings are met; a last mend that would leave the maximum below half a new one's waits for 20%" if wants else "the comforts", int(_tool_life()[1]), float(_tool_life()[0])])
	out.append("- Each farm grows a 25-tile flax plot (5 kg of fibre); the shop buys what its clothes take.")
	out.append("- %d hamlet folk (farmer, woodward, hunter in turn) go to each market day: they ride the cart both ways, rent a stall and eat at the inn. The inn's meals are pottage from grain off the board." % VISITORS_PER_MARKET_DAY)
	out.append("- %s (GDD §33, §C3): every household spends its yearly surplus, %d%% on clothes, %d%% on inn meals and %d%% on a better tool. The clothes are made in the mix people wear them out (tunics, hoods, shoes, cloaks), from the farms' fibre and the hunter's leather while they last, and from stock." % [
		word.capitalize(), int(COMFORT_SHARES["shop"] * 100), int(COMFORT_SHARES["inn"] * 100), int(COMFORT_SHARES["smith"] * 100)])
	out.append("- Not modelled: the labour board's wages, loans, alms, theft, the carter's own trading, and the lord's reserve rule; the player (the lodger) is left out.")
	return "\n".join(out) + "\n"


func _sorted_lines(table: Dictionary) -> Array:
	var lines := []
	for k in table:
		lines.append([k, table[k]])
	lines.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) > float(b[1]))
	return lines
