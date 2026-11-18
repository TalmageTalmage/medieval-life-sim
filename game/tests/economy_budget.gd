extends SceneTree
## Yearly household budgets at base prices: a dev tool for balancing the
## Phase 1 economy before the household planner is built on it.
##
## It models one normal year for every household in the hamlet and Hale Market
## (GDD §23-26, §32-33) with the prices and recipes from the content data, and
## reports each household's coin income, coin costs and work hours. Every coin
## paid is recorded as someone else's income, so all households together must
## net to zero. It is an estimate built on the assumptions below, not the
## simulation: no stock changes, no price movement, one normal year.
##
## Usage: Godot_console.exe --headless --path game -s res://tests/economy_budget.gd -- [options]
##   --md=report.md                       also write the report to a file
##   --price=firewood:0.25,log:0.5        try other base values (farthings per piece or per kg)
##   --farmers-eat=pottage|own-bread|bread  what farm households eat (default: pottage, GDD §23)
##   --no-comforts                        leave out comfort spending (GDD §33)
##   --summary                            print only the table and the economy notes

# --- Assumptions -------------------------------------------------------------
const DAYS := 16
const MEALS_PER_PERSON := 2.0 * DAYS  # GDD §32: ~2 meals a day
const WORK_HOURS_PER_PERSON := 10.0 * DAYS
const RETAIL := 1.25  # counter price = reference x 1.25 (GDD §34)
const FREIGHT_F_PER_20KG := 1.0
const RIDE_F := 1.0
const STALL_F := 1.0
const INN_MEAL_F := 2.0
const OVEN_FEE_F := 1.0  # per batch, for people baking their own dough
const REPAIR_F := 4.0
const REPAIR_RESTORES := 0.5  # of the tool's maximum
const REPAIR_MAX_LOSS := 0.2  # each repair lowers the maximum by 20% (GDD §30)
const MARKET_DAYS := 8  # every 2 days
## Hamlet folk (farmer, woodward, hunter) who ride to each market day, rent a stall and eat at the inn.
const VISITORS_PER_MARKET_DAY := 2
## Share of the town's counter bread the hamlet baker sells from his market-day stall (GDD §23).
const HAMLET_BAKER_TOWN_SHARE := 1.0 / 3.0
const DEER_PER_YEAR := 4.0  # GDD §32
const HUNTER_OWN_MEALS := 16.0  # half his meals, roasted fresh
const SALTED_SHARE := 0.25  # of preserved venison; the rest is smoked
const HUNT_HOURS_PER_DEER := 4.0
const ARROWS_LOST_PER_DEER := 2.0
## Venison meals bought by everyone but the hunter (GDD §32: ~80 hamlet incl. the hunter, ~40 town).
const VENISON_MEALS_BOUGHT := {"hamlet": 64.0, "town": 40.0}
const REEVE_POTTAGE_MEALS := 10.0  # from his 5 kg grain pay
const CART_HOURS := 2.0 * 2.0 * 1.65 * DAYS  # two round trips a day, ~1.65 h each way
const MULE_WINTER_STRAW := 3.0 * 4.0  # 3 a day for the 4 winter days
const LORDS_SHARE := 0.10
const REEVE_KEEPS_F := 40.0  # 10d a year from the rents he collects
const REEVE_GRAIN_KG := 5.0
const LORDS_RESERVE_KG := 20.0
const SUSTAINABLE_TREES := 120.0  # GDD §31
const TREES := 250.0
## How comfort spending is split (GDD §33 order: clothes, inn meals, a better tool).
const COMFORT_SHARES := {"shop": 0.4, "inn": 0.4, "smith": 0.2}
const COMFORT_LABELS := {"shop": "Comforts: clothes", "inn": "Comforts: inn meals", "smith": "Comforts: a better tool"}

var db: ContentDB
var households: Array[Dictionary] = []
var by_id: Dictionary = {}
var facts: Array[String] = []
## What the woodward must supply this year (item -> quantity).
var wood_out := {"firewood": 0.0, "plank": 0.0, "charcoal": 0.0, "arrow": 0.0, "flail": 0.0}
## Tool uses: tool id -> {household id: uses}
var tool_uses := {}
var stock_used := {}
var farm_diet := "pottage"
var comforts := true
var scenario := PackedStringArray()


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
	farm_diet = str(args.get("farmers-eat", "pottage"))
	if farm_diet != "pottage":
		scenario.append("farmers eat " + farm_diet)
	comforts = not args.has("no-comforts")
	if not comforts:
		scenario.append("no comfort spending")
	_define_households()
	var hearth_fuel := _hearth_fuel_per_year()
	_farming()
	_food()
	_venison()
	_bread()
	_firewood(hearth_fuel)
	_market_trips()
	var first_pass := _woodward_volumes()
	_smithing(first_pass)
	_woodward_sales()
	_dues()
	_record_net_before_comforts()
	if comforts:
		_comforts()
	_woodward_work()
	var report := _report(hearth_fuel)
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


# --- Households (GDD §23-26) --------------------------------------------------

func _define_households() -> void:
	# id, name, settlement, people, dues {label: f}, starting coin in f, role, extra
	_hh("h_farmer", "Hamlet farmer", "hamlet", 3, {"Rent": 24}, 120, "farmer", {"fields": 351})
	_hh("h_baker", "Hamlet baker", "hamlet", 2, {"Rent": 16, "Oven & mill lease": 24}, 120, "baker")
	_hh("woodward", "Woodward", "hamlet", 2, {"Rent": 16, "Cutting licence": 16}, 100, "woodward")
	_hh("hunter", "Hunter", "hamlet", 1, {"Rent": 16, "Hunting licence": 12}, 60, "hunter")
	_hh("reeve", "Reeve", "hamlet", 1, {}, 80, "reeve")
	_hh("manor", "Manor", "town", 5, {}, 1200, "manor", {"hearths": 2})
	_hh("smith", "Smith", "town", 3, {"Rent": 16}, 160, "smith")
	_hh("shop", "General shop", "town", 2, {"Rent": 16}, 240, "shop")
	_hh("inn", "Inn", "town", 3, {"Rent": 32}, 160, "inn")
	_hh("t_baker", "Town baker", "town", 2, {"Rent": 16, "Oven & mill lease": 24}, 120, "baker")
	_hh("carter", "Carter", "town", 2, {"Rent": 16}, 80, "carter")
	_hh("t_farm_a", "Town farmers A", "town", 4, {"Rent": 24}, 80, "farmer", {"fields": 233})
	_hh("t_farm_b", "Town farmers B", "town", 3, {"Rent": 24}, 80, "farmer", {"fields": 232})
	_hh("t_farm_c", "Town farmers C", "town", 3, {"Rent": 24}, 80, "farmer", {"fields": 232})


func _hh(id: String, name: String, settlement: String, people: int, dues: Dictionary, coin_f: float,
		role: String, extra: Dictionary = {}) -> void:
	var h := {"id": id, "name": name, "settlement": settlement, "people": people, "dues": dues, "coin": coin_f,
		"role": role, "hearths": 1, "fields": 0, "income": {}, "cost": {}, "hours": {}, "bread_meals": 0.0,
		"venison_meals": 0.0, "deadwood": 0.0, "net_before": 0.0}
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


## Buyer pays seller for qty base units (grams or pieces). Goods crossing between
## the settlements pay the carter's freight (the buyer, unless the seller carries them).
func _sell(seller: Dictionary, buyer: Dictionary, item_id: String, qty: float, retail: bool, seller_pays_freight := false) -> void:
	if qty <= 0.0:
		return
	var d := db.item(item_id)
	var name := d.display_name
	_pay(buyer, seller, d.base_price_per_unit() * qty * (RETAIL if retail else 1.0), name, name)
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


# --- Farming: harvest, the lord's share, seed, surplus -----------------------

func _farming() -> void:
	for h in households:
		if h["role"] != "farmer":
			continue
		var tiles: float = h["fields"]
		var grain_kg: float = tiles * db.recipe("thresh").outputs["grain"] / 1000.0
		h["grain_kg"] = grain_kg
		h["share_kg"] = grain_kg * LORDS_SHARE
		h["seed_kg"] = tiles * db.plant("wheat").seed_per_tile / 1000.0
		h["surplus_kg"] = grain_kg - h["share_kg"] - h["seed_kg"]
		h["straw"] = tiles * db.recipe("thresh").outputs["straw"]
		_work(h, "Sow, harvest, thresh", tiles * (_recipe_hours("sow_wheat") + _recipe_hours("harvest_wheat") + _recipe_hours("thresh")))
		_use_tool("sickle", h, tiles)
		_use_tool("flail", h, tiles)


# --- Food: who eats what -------------------------------------------------------

func _food() -> void:
	var pottage: RecipeDef = db.recipe("cook_pottage")
	for settlement in ["hamlet", "town"]:
		var eaters := 0.0
		for h in _in(settlement):
			if h["role"] != "hunter":
				eaters += h["people"]
		for h in _in(settlement):
			var meals: float = h["people"] * MEALS_PER_PERSON
			if h["role"] == "hunter":
				h["venison_meals"] = HUNTER_OWN_MEALS
			else:
				h["venison_meals"] = VENISON_MEALS_BOUGHT[settlement] * h["people"] / eaters
			var other: float = meals - h["venison_meals"]
			if h["role"] == "reeve":
				other -= REEVE_POTTAGE_MEALS
			if h["role"] == "farmer" and farm_diet == "pottage":
				var batches: float = other / pottage.outputs["pottage"]
				h["surplus_kg"] -= batches * pottage.inputs["grain"] / 1000.0
				_work(h, "Cook pottage", batches * pottage.work_minutes / 60.0)
				other = 0.0
			h["bread_meals"] = other


# --- The hunter: 4 deer a year ---------------------------------------------------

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
	facts.append("Venison: %d deer give %.0f kg; the hunter eats %.0f kg fresh and sells %.0f kg smoked and %.0f kg salted." % [
		DEER_PER_YEAR, raw_kg, own_kg, smoked_kg, salted_kg])


# --- Bread ---------------------------------------------------------------------

func _bread() -> void:
	var dough_per_kg_flour: float = db.recipe("knead_dough").outputs["dough"] / (db.recipe("knead_dough").inputs["flour"] / 1000.0)
	var loaves_per_dough: float = float(db.recipe("bake_bread").outputs["bread"]) / db.recipe("bake_bread").inputs["dough"]
	var flour_per_kg_grain: float = db.recipe("mill_flour").outputs["flour"] / float(db.recipe("mill_flour").inputs["grain"])
	var loaves_per_kg_grain := flour_per_kg_grain * dough_per_kg_flour * loaves_per_dough
	var loaves_per_batch: float = db.recipe("bake_bread").outputs["bread"]
	var firewood_per_batch: float = db.recipe("bake_bread").inputs["firewood"]

	# The manor eats the town's lord's share as bread: the baker mills it for a
	# 1/16 toll in grain, and the manor's servants bake it in the lord's oven.
	var manor: Dictionary = by_id["manor"]
	var share_kg := 0.0
	for h in _in("town", "farmer"):
		share_kg += h["share_kg"]
	var manor_loaves := share_kg * 15.0 / 16.0 * loaves_per_kg_grain
	_pay(manor, by_id["t_baker"], manor_loaves / loaves_per_batch * OVEN_FEE_F, "Oven fees", "Oven fees")
	_work(by_id["t_baker"], "Mill for the toll", share_kg * _recipe_hours("mill_flour"))
	manor["oven_firewood"] = manor_loaves / loaves_per_batch * firewood_per_batch
	manor["bread_meals"] -= manor_loaves
	var toll_received := {"hamlet": 0.0, "town": share_kg / 16.0}
	var fee_loaves := {"hamlet": 0.0, "town": 0.0}

	# Farmers who bake their own: the baker mills their grain for a 1/16 toll and
	# they bake at the lord's oven for 1 loaf in 8 (GDD §25). The baker sells the
	# toll grain and fee loaves on, so he bakes and buys less himself.
	if farm_diet == "own-bread":
		for h in households:
			if h["role"] != "farmer":
				continue
			var baked: float = h["bread_meals"] * 8.0 / 7.0
			var grain_milled := baked / (loaves_per_kg_grain * 15.0 / 16.0)
			h["surplus_kg"] -= grain_milled
			h["bread_meals"] = 0.0
			h["oven_firewood"] = baked / loaves_per_batch * firewood_per_batch
			_work(h, "Knead and bake at the lord's oven", baked / loaves_per_dough * _recipe_hours("knead_dough")
				+ baked / loaves_per_batch * _recipe_hours("bake_bread"))
			_work(_baker_of(h["settlement"]), "Mill for the toll", grain_milled * _recipe_hours("mill_flour"))
			toll_received[h["settlement"]] += grain_milled / 16.0
			fee_loaves[h["settlement"]] += baked / 8.0

	# Counter sales. Town buyers get a share from the hamlet baker's market-day stall.
	var h_baker: Dictionary = by_id["h_baker"]
	var t_baker: Dictionary = by_id["t_baker"]
	var inn_loaves := VISITORS_PER_MARKET_DAY * MARKET_DAYS  # bread for market-day visitors' inn meals
	var baked_by := {"hamlet": h_baker["bread_meals"], "town": t_baker["bread_meals"] + inn_loaves}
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
	_sell(t_baker, by_id["inn"], "bread", inn_loaves, false)
	_pay(h_baker, manor, MARKET_DAYS * STALL_F, "Stall fees", "Stall fees")
	_pay(h_baker, by_id["carter"], MARKET_DAYS * 2.0 * RIDE_F, "Cart rides", "Rides")
	_work(h_baker, "Market-day stall", MARKET_DAYS * 6.0)

	# Each baker mills, kneads and bakes what isn't covered by fee loaves and toll grain.
	var need := {}
	for settlement in ["hamlet", "town"]:
		var baker := _baker_of(settlement)
		var to_bake := maxf(baked_by[settlement] - fee_loaves[settlement], 0.0)
		var grain_kg: float = to_bake / loaves_per_kg_grain - toll_received[settlement]
		need[settlement] = grain_kg
		baker["oven_firewood"] = to_bake / loaves_per_batch * firewood_per_batch
		_work(baker, "Mill, knead, bake", to_bake / loaves_per_kg_grain * _recipe_hours("mill_flour")
			+ to_bake / loaves_per_dough * _recipe_hours("knead_dough")
			+ to_bake / loaves_per_batch * _recipe_hours("bake_bread"))

	# The reeve's 5 kg pay and the lord's reserve stay in the hamlet barn; the rest of the share is sold.
	var hamlet_share := 0.0
	for h in _in("hamlet", "farmer"):
		hamlet_share += h["share_kg"]
	var lord_sells_kg := maxf(hamlet_share - REEVE_GRAIN_KG - LORDS_RESERVE_KG, 0.0)
	_pay(h_baker, manor, lord_sells_kg * db.item("grain").base_value_f, "Grain", "Lord's grain sold")
	need["hamlet"] -= lord_sells_kg

	# Bakers buy grain in bulk: local farmers first, then the other settlement.
	var supply := {"hamlet": 0.0, "town": 0.0}
	for h in households:
		if h["role"] == "farmer":
			supply[h["settlement"]] += h["surplus_kg"]
	for settlement in ["hamlet", "town"]:
		var baker := _baker_of(settlement)
		var other := "town" if settlement == "hamlet" else "hamlet"
		var remaining: float = need[settlement]
		for source in [settlement, other]:
			for farmer in _in(source, "farmer"):
				var take := minf(remaining, farmer["surplus_kg"] - float(farmer.get("sold_kg", 0.0)))
				if take <= 0.0:
					continue
				_sell(farmer, baker, "grain", take * 1000.0, false)
				farmer["sold_kg"] = float(farmer.get("sold_kg", 0.0)) + take
				remaining -= take
		baker["grain_short_kg"] = remaining
	var unsold := 0.0
	for h in households:
		if h["role"] == "farmer":
			unsold += h["surplus_kg"] - float(h.get("sold_kg", 0.0))
	var short: float = h_baker["grain_short_kg"] + t_baker["grain_short_kg"]
	facts.append("Bread: the hamlet baker bakes %.0f loaves a year (%.0f of them sold at Hale Market's stall) and the town baker %.0f." % [
		baked_by["hamlet"], town_counter * HAMLET_BAKER_TOWN_SHARE, baked_by["town"]])
	if short > 0.5:
		facts.append("**The region is %.0f kg of grain short in a normal year**; stores would shrink every year." % short)
	else:
		facts.append("Grain: after seed, the lord's share, the farmers' own pottage and all the bread, the region has %.0f kg to spare a year." % unsold)


# --- Firewood: hearths, ovens, smokehouse ------------------------------------

func _hearth_fuel_per_year() -> float:
	var hearth := db.workstation("hearth")
	var per_day := 24.0 / hearth.fuel_hours_per_unit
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
			_sell(by_id["woodward"], h, "firewood", need, false)
	var price: float = db.item("firewood").base_value_f
	facts.append("Firewood: each hearth burns %.0f bundles a year (%.0ff at base). All households burn %.0f; deadwood covers %.0f and the woodward cuts the rest." % [
		hearth_fuel, hearth_fuel * price, total, deadwood])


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
	_work(by_id["inn"], "Cooking and serving", trips * 0.5)
	_work(by_id["carter"], "Cart runs", CART_HOURS)
	# The mule's winter straw, from the town's farmers.
	_sell(by_id["t_farm_a"], by_id["carter"], "straw", MULE_WINTER_STRAW, false)
	var straw := 0.0
	for h in households:
		straw += float(h.get("straw", 0.0))
	facts.append("Straw: threshing gives %.0f bundles a year; the mule eats %.0f. Thatch and bedding are not modelled." % [straw, MULE_WINTER_STRAW])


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
	facts.append("Timber: the woodward fells %.0f trees a year (the forest can sustain about %.0f)." % [v["trees"], SUSTAINABLE_TREES])


# --- The smith: new tools and repairs -----------------------------------------

## Repairs worth making before buying new: repair k restores REPAIR_RESTORES x 0.8^k
## of the original durability for REPAIR_F, which must cost less per use than a new tool.
func _repairs_worth_making(new_price: float) -> int:
	var k := 0
	while k < 20 and REPAIR_F / (REPAIR_RESTORES * pow(1.0 - REPAIR_MAX_LOSS, k + 1)) <= new_price:
		k += 1
	return k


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
		var repairs_each := _repairs_worth_making(d.base_value_f * RETAIL)
		var life := 1.0
		for k in range(1, repairs_each + 1):
			life += REPAIR_RESTORES * pow(1.0 - REPAIR_MAX_LOSS, k)
		var life_uses := d.max_durability * life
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


## Households above their savings target spend the excess on comforts. In a
## steady year that is their whole surplus. The shop, inn and smith then spend
## what they earn the same way, so this repeats until the money stops reaching
## anyone still in deficit.
func _comforts() -> void:
	var axe: ItemDef = db.item("axe")
	var clothes_value := 0.0
	var meals := 0.0
	var tools := 0.0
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
				_pay(h, seller, amount, COMFORT_LABELS[dest], COMFORT_LABELS[dest].replace("Comforts: ", "Sold: "))
				if dest == "shop":
					clothes_value += amount / RETAIL
				elif dest == "inn":
					var n := amount / INN_MEAL_F
					meals += n
					_sell(by_id["t_baker"], seller, "bread", n, false)
					_work(seller, "Cooking and serving", n * 0.5)
				else:
					var n := amount / (axe.base_value_f * RETAIL)
					tools += n
					_forge(seller, db.recipe("forge_axe"), n)
			spent_this_round += surplus
		var deficits_reached := true
		for dest in COMFORT_SHARES:
			if _net(by_id[dest]) < -0.01:
				deficits_reached = false
		if spent_this_round < 0.01 or (deficits_reached and round_index > 2):
			break
	stock_used["clothing (f at base value)"] = clothes_value
	facts.append("Comforts: households spend their surplus on %.0ff of clothes, %.0f inn meals and %.1f better tools a year." % [
		clothes_value * RETAIL, meals, tools])


# --- Report -------------------------------------------------------------------

func _sum(table: Dictionary) -> float:
	var total := 0.0
	for k in table:
		total += table[k]
	return total


func _report(hearth_fuel: float) -> String:
	var out := PackedStringArray()
	out.append("# Household budgets for one normal year, at base prices")
	out.append("")
	out.append("Generated by `tools\\budget.cmd` from the content data (`game/data`) and the households in GDD §23-26. Amounts are in farthings (4f = 1d). It counts coin only: food a household grows or bakes for itself isn't income or cost. Work hours compare with about %d hours a year per person (10 a day)." % int(WORK_HOURS_PER_PERSON))
	out.append("")
	if not scenario.is_empty():
		out.append("**Scenario:** %s." % ", ".join(scenario))
		out.append("")
	out.append("| Household | People | Coin income | Coin costs | Net before comforts | Net after comforts | Coin at start | Years until broke | Work hours per person |")
	out.append("|---|---|---|---|---|---|---|---|---|")
	var net_total := 0.0
	var circulating := 0.0
	for h in households:
		var income := _sum(h["income"])
		var cost := _sum(h["cost"])
		var net := income - cost
		net_total += net
		if net > 0.0:
			circulating += net
		var years := "—" if net >= -0.5 else "%.1f" % (h["coin"] / -net)
		var hours: float = _sum(h["hours"]) / h["people"]
		out.append("| %s | %d | %.0f | %.0f | %+.0f | **%+.0f** | %.0f | %s | %.0f |" % [h["name"], h["people"], income, cost,
			h["net_before"], net, h["coin"], years, hours])
	out.append("")
	out.append("Check: all households together net %+.2ff (should be 0, since every coin paid is someone's income)." % net_total)
	if comforts:
		out.append("")
		out.append("After comfort spending, %.0ff a year is still looking for somewhere to go: it equals what the households left in deficit lose, because they sell nothing that comforts buy." % circulating)
	out.append("")
	out.append("## The economy")
	out.append("")
	for f in facts:
		out.append("- " + f)
	for k in stock_used:
		out.append("- Stock used from world creation: %.1f %s a year." % [stock_used[k], k])
	out.append("")
	out.append("## Each household")
	for h in households:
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
			work.append("%s %.0f h" % [line[0].to_lower(), line[1]])
		if not work.is_empty():
			out.append("")
			out.append("Work: " + ", ".join(work) + ".")
	out.append("")
	out.append("## Assumptions")
	out.append("")
	out.append("- Everyone eats 2 meals a day (%d a year): venison (GDD §32: about 80 meals in the hamlet including the hunter, 40 in town), and otherwise bread from the counter, except that farm households cook their own grain as pottage (GDD §23), the bakers eat their own bread and the reeve eats his 5 kg of grain pay." % int(MEALS_PER_PERSON))
	out.append("- The manor's lord's share is milled by the town baker for a 1/16 toll and baked by its servants in the lord's oven for 1f a batch.")
	out.append("- The hamlet baker sells a third of the town's counter bread from a stall on each market day, riding the cart and paying the freight and stall fee.")
	out.append("- Households buy firewood and grain in bulk at base price, and bread, venison, tools, salt and arrows at the counter (1.25x). Goods crossing between the settlements pay the carter 1f per 20 kg.")
	out.append("- Each hearth burns %.0f bundles a year. Fallen deadwood is gathered by the hamlet households other than the woodward." % hearth_fuel)
	out.append("- 4 deer a year; the hunter eats 16 meals of it fresh, salts a quarter of the rest and smokes the remainder. 2 arrows lost per deer.")
	out.append("- Tools are repaired while a repair costs less per use than a new tool; each repair restores half the original durability times 0.8 per earlier repair.")
	out.append("- %d hamlet folk (farmer, woodward, hunter in turn) go to each market day: they ride the cart both ways, rent a stall and eat at the inn." % VISITORS_PER_MARKET_DAY)
	out.append("- Comforts (GDD §33): every household spends its yearly surplus, %d%% on clothes, %d%% on inn meals and %d%% on a better tool. The inn's meals use a loaf of bread each." % [
		int(COMFORT_SHARES["shop"] * 100), int(COMFORT_SHARES["inn"] * 100), int(COMFORT_SHARES["smith"] * 100)])
	out.append("- The lord's reserve is held all year, and the player (the lodger) is left out.")
	return "\n".join(out) + "\n"


func _sorted_lines(table: Dictionary) -> Array:
	var lines := []
	for k in table:
		lines.append([k, table[k]])
	lines.sort_custom(func(a, b): return a[1] > b[1])
	return lines
