class_name TraitDef
extends Resource
## A personality trait (GDD §7: traits shape AI weights). Each modifier
## multiplies the matching number wherever the game looks it up for this person;
## several traits multiply together.

## Numbers a trait can modify.
const MODIFIERS := [
	"ask_price_mult",  # asking price on the board and at the counter (GDD §34: Greedy +15%)
	"savings_mult",  # savings target before spending on comforts (GDD C3: Greedy x2)
	"work_day_mult",  # length of the working day (Industrious / Lazy)
	"comfort_spend_mult",  # share of spare coin spent on comforts (Frugal / Spendthrift)
	"xp_mult",  # skill XP gained (Quick / Slow learner)
	"hunger_mult",  # how fast Hunger drains (Big / Light eater)
]

@export var id: String = ""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var modifiers: Dictionary[String, float] = {}
