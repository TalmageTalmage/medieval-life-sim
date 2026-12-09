class_name CartSystem
extends SimSystem
## The cart route (GDD §24.1), every tick. A cart standing at a stop leaves at its
## scheduled hour once its driver is aboard (late if the driver is), and drives the
## road to the other stop; whoever rides it moves with it. In winter the mule eats 3
## straw a day from the carter's stores at dawn; with none, the cart stays put that day.

const MULE_HOUR := 5


func get_id() -> StringName:
	return &"carts"


func run(world: WorldState, tick: int) -> void:
	if world.carts.is_empty():
		return
	var day_tick := tick % SimClock.TICKS_PER_DAY
	var hour := world.clock.hour_of_day()
	var ids := world.carts.keys()
	ids.sort()
	for cart_id in ids:
		var cart: Cart = world.carts[cart_id]
		if day_tick == 0:
			cart.last_departure_hour = -1.0
		if day_tick == MULE_HOUR * SimClock.TICKS_PER_HOUR:
			_feed_mule(world, cart)
		if cart.at != "":
			var departure := cart.next_departure()
			if not departure.is_empty() and hour >= float(departure[1]) and cart.driver_id != 0 and cart.mule_fed:
				depart(world, cart, str(departure[0]), float(departure[1]))
		else:
			_advance(world, cart)
		for pawn_id in cart.riders():
			var p: Pawn = world.people[pawn_id]
			p.tile = cart.tile
			p.move_next = cart.move_next
			p.move_progress = cart.move_progress


static func depart(world: WorldState, cart: Cart, to: String, hour: float) -> void:
	var path := world.find_path(cart.tile, cart.stops[to])
	cart.last_departure_hour = hour
	if path.size() < 2:
		return
	Woodpiles.load_cart(world, cart, to)  # the woodward's firewood, or his takings (D45)
	cart.path = path
	cart.path_index = 1
	cart.heading = to
	cart.came_from = cart.at
	cart.at = ""


## Drives the cart somewhere within the settlement it stands in (to load at a seller's
## door): it's on the road until it gets there, then stands there, still "at" that settlement.
static func move_to(world: WorldState, cart: Cart, tile: Vector2i) -> bool:
	if cart.at == "" or cart.tile == tile:
		return cart.tile == tile
	var path := world.find_path(cart.tile, tile)
	if path.size() < 2:
		return false
	cart.path = path
	cart.path_index = 1
	cart.heading = cart.at
	cart.came_from = ""
	cart.at = ""
	return true


## Where a cart can stand to load from a place: outside the door of a home, or by a station.
static func parking(world: WorldState, place: String) -> Vector2i:
	var tile := world.place_tile(place)
	var b := world.building_at(tile)
	return b.door_outside if b != null else tile


static func _advance(world: WorldState, cart: Cart) -> void:
	var budget := Cart.TILES_PER_SECOND * SimClock.TICK_REAL_SECONDS
	while budget > 0.0 and cart.path_index < cart.path.size():
		var next: Vector2i = cart.path[cart.path_index]
		var step := JobSystem.DIAGONAL if (next.x != cart.tile.x and next.y != cart.tile.y) else 1.0
		var cost := step * world.pathfinder().cost_at(next)
		var needed := (1.0 - cart.move_progress) * cost
		cart.move_next = next
		if budget >= needed:
			budget -= needed
			cart.tile = next
			cart.move_progress = 0.0
			cart.path_index += 1
		else:
			cart.move_progress += budget / cost
			budget = 0.0
	if cart.path_index >= cart.path.size():
		cart.move_progress = 0.0
		cart.at = cart.heading
		cart.heading = ""
		cart.path = []
		cart.path_index = 0
		var from := cart.came_from
		cart.came_from = ""
		Woodpiles.unload_cart(world, cart, from)


static func _feed_mule(world: WorldState, cart: Cart) -> void:
	if world.clock.season() != SimClock.Season.WINTER:
		cart.mule_fed = true
		return
	var h: Household = world.households.get(cart.household_id)
	var mule := world.content.animal("mule")
	var need := mule.winter_fodder_per_day
	if h == null or h.stores.count(mule.winter_fodder_item, h.owner_key()) < need:
		cart.mule_fed = false
		return
	var left := need
	for stack in h.stores.stacks.duplicate():
		if left <= 0:
			break
		if stack.item_id == mule.winter_fodder_item and stack.owner == h.owner_key():
			var n := mini(left, stack.quantity)
			world.consume_items(h.stores, stack, n, "eaten:mule")
			left -= n
	cart.mule_fed = true


# --- Riding ------------------------------------------------------------------------------

## Boards the pawn (as driver or passenger, paying the fare). "" or why not.
static func board(world: WorldState, p: Pawn, cart: Cart, driver: bool) -> String:
	if cart.at == "" or not world.near(p.tile, cart.tile):
		return "the cart isn't here"
	if cart.riders().has(p.id):
		return ""
	if driver:
		if cart.driver_id != 0:
			return "someone else is driving"
		cart.driver_id = p.id
	else:
		if cart.passenger_ids.size() >= Cart.SEATS:
			return "the cart is full"
		if p.household_id != cart.household_id:
			if p.inventory.count("coin", p.owner_key()) < Cart.FARE_F:
				return "can't pay the fare"
			Shops._hand_over(world, p.inventory, cart.inventory, "coin", Cart.FARE_F, p.owner_key(), cart.owner_key())
		cart.passenger_ids.append(p.id)
	p.tile = cart.tile
	return ""


static func alight(world: WorldState, p: Pawn) -> void:
	for cart_id in world.carts:
		var cart: Cart = world.carts[cart_id]
		if cart.driver_id == p.id:
			cart.driver_id = 0
		cart.passenger_ids.erase(p.id)
	p.move_progress = 0.0


## A passenger whose cart didn't leave gets their fare back (D68 a): from the coin on the cart,
## or else from its driver's purse, as far as either has it.
static func refund(world: WorldState, p: Pawn, cart: Cart, fare: int) -> void:
	if fare <= 0:
		return
	var key := cart.owner_key()
	var back := mini(fare, cart.inventory.count("coin", key))
	if back > 0:
		Shops._hand_over(world, cart.inventory, p.inventory, "coin", back, key, p.owner_key())
	var driver: Pawn = world.people.get(cart.driver_id)
	if back < fare and driver != null:
		var more := mini(fare - back, driver.inventory.count("coin", key))
		if more > 0:
			Shops._hand_over(world, driver.inventory, p.inventory, "coin", more, key, p.owner_key())


## The cart a pawn rides, or null.
static func riding(world: WorldState, p: Pawn) -> Cart:
	for cart_id in world.carts:
		var cart: Cart = world.carts[cart_id]
		if cart.riders().has(p.id):
			return cart
	return null


## The household's cart (the carter's), or null.
static func cart_of(world: WorldState, household_id: int) -> Cart:
	var ids := world.carts.keys()
	ids.sort()
	for cart_id in ids:
		var cart: Cart = world.carts[cart_id]
		if cart.household_id == household_id:
			return cart
	return null
