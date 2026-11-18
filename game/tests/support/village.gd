extends RefCounted
## A small test world: the Barony of Hale with three households.
##   household 1 "Tiller" (hamlet): Alice (1) and Bert (2), married, their son Cole (3),
##                                  and Lena (4), a lodger (same household, not family)
##   household 2 "Wood" (hamlet):    Dena (5)
##   household 3 "Smith" (hale_market): Edda (6)
##   Finn (7) belongs to no household or faction (a stranger passing through).

const BARONY := "barony_of_hale"
const YEAR := SimClock.DAYS_PER_YEAR


static func build(seed_value: int = 1) -> WorldState:
	var w := WorldState.new(seed_value)
	w.add_faction(BARONY, "Barony of Hale", "hale_market")
	var tiller := w.add_household("Tiller", "hamlet", BARONY)
	var wood := w.add_household("Wood", "hamlet", BARONY)
	var smith := w.add_household("Smith", "hale_market", BARONY)
	var alice := w.add_pawn("Alice", "Tiller", tiller.id, Pawn.Sex.FEMALE, -34 * YEAR)
	var bert := w.add_pawn("Bert", "Tiller", tiller.id, Pawn.Sex.MALE, -36 * YEAR)
	var cole := w.add_pawn("Cole", "Tiller", tiller.id, Pawn.Sex.MALE, -14 * YEAR)
	w.add_pawn("Lena", "Ash", tiller.id, Pawn.Sex.FEMALE, -20 * YEAR)
	w.add_pawn("Dena", "Wood", wood.id, Pawn.Sex.FEMALE, -40 * YEAR)
	w.add_pawn("Edda", "Smith", smith.id, Pawn.Sex.FEMALE, -30 * YEAR)
	w.add_pawn("Finn", "Rover", 0, Pawn.Sex.MALE, -25 * YEAR)
	alice.family[bert.id] = "spouse"
	bert.family[alice.id] = "spouse"
	alice.family[cole.id] = "child"
	bert.family[cole.id] = "child"
	cole.family[alice.id] = "parent"
	cole.family[bert.id] = "parent"
	return w


static func pawn(w: WorldState, pawn_id: int) -> Pawn:
	return w.people[pawn_id]
