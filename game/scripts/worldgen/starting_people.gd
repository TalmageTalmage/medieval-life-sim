class_name StartingPeople
extends RefCounted
## The people of the starting village (GDD §23-24, §26): who lives in each
## household, their ages and family ties, free/serf/noble status and rank,
## attributes and skills suited to their trade, 1-2 traits, their clothes, and
## their household's tools. Seeded, so the same world always has the same people.

const YEAR := SimClock.DAYS_PER_YEAR
const MALE_NAMES := ["Alan", "Bartholomew", "Cuthbert", "Edmund", "Geoffrey", "Gilbert", "Hugh", "John", "Martin",
	"Nicholas", "Osbert", "Piers", "Ralph", "Richard", "Robert", "Roger", "Simon", "Thomas", "Walter", "William",
	"Hamo", "Ivo", "Reginald", "Stephen", "Adam", "Laurence"]
const FEMALE_NAMES := ["Agnes", "Alice", "Avice", "Beatrice", "Cecily", "Christina", "Edith", "Emma", "Isabel", "Joan",
	"Juliana", "Mabel", "Margery", "Matilda", "Rose", "Sybil", "Agatha", "Amice", "Denise", "Lettice", "Felicia", "Hawise"]
## Trait pairs that can't go together.
const OPPOSITES := {"industrious": "lazy", "lazy": "industrious", "frugal": "spendthrift", "spendthrift": "frugal",
	"quick_learner": "slow_learner", "slow_learner": "quick_learner", "big_eater": "light_eater", "light_eater": "big_eater"}
const TRAITS := ["greedy", "industrious", "lazy", "frugal", "spendthrift", "quick_learner", "slow_learner", "big_eater", "light_eater"]

## Each household's people: [sex, age, kind, rank, skills {id: [min, max]}, attribute bonuses {Attributes.Id: +n}]
## kind: "head", "spouse", "child", "worker" (apprentice, journeyman, servant, steward).
static func _roster() -> Dictionary:
	var A := Attributes.Id
	return {
		"h_farmer": [["m", 36, "head", "subject", {"farming": [5, 8], "animal_handling": [1, 3]}, {A.ENDURANCE: 2, A.STRENGTH: 1}],
			["f", 33, "spouse", "subject", {"farming": [4, 6], "cooking": [2, 4]}, {A.ENDURANCE: 1}],
			["m", 14, "child", "subject", {"farming": [2, 4]}, {}]],
		"h_baker": [["f", 38, "head", "subject", {"cooking": [6, 8]}, {A.PERCEPTION: 2}],
			["m", 15, "worker", "subject", {"cooking": [2, 4]}, {}]],
		"woodward": [["m", 34, "head", "subject", {"woodcutting": [6, 8], "carpentry": [4, 6], "foraging_fishing": [2, 4]}, {A.STRENGTH: 3, A.ENDURANCE: 1}],
			["f", 31, "spouse", "subject", {"foraging_fishing": [3, 5], "cooking": [2, 4], "woodcutting": [2, 4]}, {A.STRENGTH: 1}]],
		"hunter": [["m", 29, "head", "subject", {"hunting": [6, 8], "archery": [5, 7], "foraging_fishing": [3, 5], "cooking": [2, 4], "stealth": [3, 5]}, {A.PERCEPTION: 2, A.DEXTERITY: 1}]],
		"reeve": [["m", 56, "head", "officer", {"literacy": [4, 6], "speech": [4, 6], "farming": [3, 5], "leadership": [3, 5]}, {A.INTELLECT: 2}]],
		"manor": [["m", 42, "head", "lord", {"leadership": [5, 7], "melee": [4, 6], "literacy": [3, 5], "speech": [4, 6]}, {A.CHARISMA: 2}],
			["f", 37, "spouse", "noble", {"speech": [4, 6], "literacy": [3, 5]}, {A.CHARISMA: 1}],
			["m", 45, "worker", "officer", {"literacy": [5, 7], "leadership": [3, 5]}, {A.INTELLECT: 2}],
			["f", 24, "worker", "subject", {"cooking": [3, 5]}, {}],
			["m", 19, "worker", "subject", {"cooking": [2, 4], "animal_handling": [2, 4]}, {A.STRENGTH: 1}]],
		"smith": [["m", 40, "head", "subject", {"smithing": [6, 8]}, {A.STRENGTH: 3, A.ENDURANCE: 1}],
			["f", 36, "spouse", "subject", {"cooking": [3, 5]}, {}],
			["m", 21, "worker", "subject", {"smithing": [3, 5]}, {A.STRENGTH: 2}]],
		"shop": [["m", 44, "head", "subject", {"speech": [4, 6], "literacy": [2, 4]}, {A.CHARISMA: 2}],
			["f", 41, "spouse", "subject", {"speech": [3, 5], "cooking": [2, 4]}, {}]],
		"inn": [["f", 39, "head", "subject", {"cooking": [4, 6], "speech": [3, 5]}, {A.CHARISMA: 2}],
			["m", 42, "spouse", "subject", {"cooking": [2, 4], "speech": [2, 4]}, {A.STRENGTH: 1}],
			["f", 17, "child", "subject", {"cooking": [2, 4]}, {}]],
		"t_baker": [["m", 35, "head", "subject", {"cooking": [6, 8]}, {A.PERCEPTION: 2}],
			["f", 32, "spouse", "subject", {"cooking": [3, 5]}, {}]],
		"carter": [["m", 33, "head", "subject", {"animal_handling": [5, 7]}, {A.CHARISMA: 1, A.ENDURANCE: 1}],
			["f", 30, "spouse", "subject", {"cooking": [2, 4]}, {}]],
		"t_farm_a": [["m", 38, "head", "subject", {"farming": [5, 8]}, {A.ENDURANCE: 2, A.STRENGTH: 1}],
			["f", 35, "spouse", "subject", {"farming": [4, 6], "cooking": [2, 4]}, {A.ENDURANCE: 1}],
			["f", 15, "child", "subject", {"farming": [2, 4]}, {}],
			["m", 9, "child", "subject", {}, {}]],
		"t_farm_b": [["m", 30, "head", "subject", {"farming": [4, 7]}, {A.ENDURANCE: 2}],
			["f", 28, "spouse", "subject", {"farming": [3, 6], "cooking": [2, 4]}, {}],
			["m", 7, "child", "subject", {}, {}]],
		"t_farm_c": [["m", 45, "head", "subject", {"farming": [5, 8]}, {A.ENDURANCE: 2, A.STRENGTH: 1}],
			["f", 44, "spouse", "subject", {"farming": [4, 6], "cooking": [2, 4]}, {}],
			["m", 16, "child", "subject", {"farming": [2, 5]}, {A.STRENGTH: 1}]],
	}


## Serf households (GDD §23-24); everyone else is free, and the lord's family noble.
const SERF_HOUSEHOLDS := ["h_farmer", "t_farm_a", "t_farm_b"]
## Tools each household starts with (held by the household), and which to put in hand.
const HOUSEHOLD_TOOLS := {
	"h_farmer": {"sickle": 2, "flail": 1, "knife": 1}, "t_farm_a": {"sickle": 2, "flail": 1, "knife": 1},
	"t_farm_b": {"sickle": 2, "flail": 1, "knife": 1}, "t_farm_c": {"sickle": 2, "flail": 1, "knife": 1},
	"woodward": {"axe": 1, "knife": 1}, "hunter": {"hunting_bow": 1, "knife": 1, "arrow": 24},
	"h_baker": {"knife": 1}, "t_baker": {"knife": 1}, "smith": {"knife": 1}, "carter": {"knife": 1},
	"inn": {"knife": 1}, "manor": {"knife": 1}, "shop": {"knife": 1}, "reeve": {"knife": 1},
}
## Tools a household's head carries from the start.
const HEAD_CARRIES := {"woodward": ["axe"], "hunter": ["hunting_bow", "knife", "arrow"], "h_farmer": ["sickle"],
	"t_farm_a": ["sickle"], "t_farm_b": ["sickle"], "t_farm_c": ["sickle"]}


## Creates everyone. `households` is what StartingVillage.build returned. Returns pawns by household key.
static func populate(world: WorldState, households: Dictionary) -> Dictionary:
	var rng := world.rng.stream("people")
	var male := MALE_NAMES.duplicate()
	var female := FEMALE_NAMES.duplicate()
	var out := {}
	var keys := households.keys()
	keys.sort()
	for key in keys:
		var h: Household = households[key]
		var members: Array[Pawn] = []
		var head: Pawn = null
		var spouse: Pawn = null
		for entry in _roster()[key]:
			var is_male: bool = entry[0] == "m"
			var names: Array = male if is_male else female
			var given: String = names.pop_at(rng.randi_range(0, names.size() - 1))
			var p := world.add_pawn(given, h.name, h.id, Pawn.Sex.MALE if is_male else Pawn.Sex.FEMALE,
				-int(entry[1]) * YEAR - rng.randi_range(0, YEAR - 1))
			p.rank = entry[3]
			p.status = Pawn.Status.SERF if SERF_HOUSEHOLDS.has(key) else Pawn.Status.FREE
			if key == "manor" and entry[2] != "worker":
				p.status = Pawn.Status.NOBLE
			p.tile = h.home_tile
			_roll_attributes(p, rng, entry[5])
			for skill_id in entry[4]:
				var span: Array = entry[4][skill_id]
				p.set_skill_level(skill_id, rng.randi_range(span[0], span[1]), 0)
			_roll_traits(p, rng, 1 if int(entry[1]) < 14 else rng.randi_range(1, 2))
			match str(entry[2]):
				"head":
					head = p
				"spouse":
					spouse = p
			members.append(p)
		# Family ties: the head and spouse are married; children belong to both.
		if head != null and spouse != null:
			_relate(head, spouse, "spouse", "spouse")
		var i := 0
		for entry in _roster()[key]:
			if str(entry[2]) == "child":
				for parent in [head, spouse]:
					if parent != null:
						_relate(parent, members[i], "child", "parent")
			i += 1
		if key == "manor":
			(world.factions[StartingVillage.BARONY] as Faction).leader_id = head.id
		if key == "woodward":
			head.attributes[Attributes.Id.STRENGTH] = maxi(head.attributes[Attributes.Id.STRENGTH], 7)  # a log and an axe
		if key == "hunter":
			head.attributes[Attributes.Id.STRENGTH] = maxi(head.attributes[Attributes.Id.STRENGTH], 6)  # a carcass, his bow and arrows
		_dress(world, members, rng, key == "manor")
		_equip_household(world, h, key, head)
		out[key] = members
	HouseholdPlanner.plan_all(world)  # the first plans, before the first dawn
	return out


static func _roll_attributes(p: Pawn, rng: RandomNumberGenerator, bonuses: Dictionary) -> void:
	for a in Attributes.COUNT:
		var v := clampi(roundi(rng.randfn(5.0, 1.3)), 2, 8) + int(bonuses.get(a, 0))
		p.attributes[a] = clampi(v, 1, 10)


static func _roll_traits(p: Pawn, rng: RandomNumberGenerator, count: int) -> void:
	var tries := 0
	while p.traits.size() < count and tries < 20:
		tries += 1
		var t: String = TRAITS[rng.randi_range(0, TRAITS.size() - 1)]
		if p.traits.has(t) or (OPPOSITES.has(t) and p.traits.has(OPPOSITES[t])):
			continue
		p.traits.append(t)


static func _relate(a: Pawn, b: Pawn, a_to_b: String, b_to_a: String) -> void:
	a.family[b.id] = a_to_b
	b.family[a.id] = b_to_a


## Everyone owns and wears a tunic and shoes; some a hood; the lord's family cloaks.
static func _dress(world: WorldState, members: Array[Pawn], rng: RandomNumberGenerator, gentry: bool) -> void:
	for p in members:
		var clothes := ["tunic", "shoes"]
		if rng.randf() < 0.5:
			clothes.append("hood")
		if gentry and p.status == Pawn.Status.NOBLE:
			clothes.append("cloak")
		for item_id in clothes:
			var stack := world.create_items(p.inventory, item_id, 1, Ownership.person(p.id), "worldgen")[0]
			# Last year's clothes: 15-100% of their life left (from their own stream, so the people stay the same).
			stack.durability = maxi(roundi(stack.max_durability * world.rng.stream("clothes").randf_range(0.15, 1.0)), 1)
			p.equip(stack, world.content)


## The household's tools go in its stores, except what the head carries.
static func _equip_household(world: WorldState, h: Household, key: String, head: Pawn) -> void:
	var tools: Dictionary = HOUSEHOLD_TOOLS.get(key, {})
	var carried: Array = HEAD_CARRIES.get(key, [])
	for item_id in tools:
		var qty: int = tools[item_id]
		if carried.has(item_id) and head != null:
			var in_hand := world.content.item(item_id).is_stackable()
			var take := qty if in_hand else 1
			var stacks := world.create_items(head.inventory, item_id, take, h.owner_key(), "worldgen")
			head.equip(stacks[0], world.content)
			qty -= take
		if qty > 0:
			world.create_items(h.stores, item_id, qty, h.owner_key(), "worldgen")
