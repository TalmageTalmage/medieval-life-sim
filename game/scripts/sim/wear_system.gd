class_name WearSystem
extends SimSystem
## Clothes wear out (GDD §33): each day, everything a person wears loses 1 durability
## (a tunic lasts 80 days, shoes 48). Worn-out clothes can still be worn until Warmth and
## Mood exist; replacing them is a comfort. Tools wear with use instead (JobSystem).

const RUN_HOUR := 5


func get_id() -> StringName:
	return &"wear"


func run(world: WorldState, _tick: int) -> void:
	for pawn_id in world.people_ids():
		var p: Pawn = world.people[pawn_id]
		if not p.alive:
			continue
		for stack in p.worn_clothing():
			if stack.durability > 0:
				stack.durability -= 1
