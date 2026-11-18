class_name Attributes
extends RefCounted
## The six attributes every person has, 1-10, average 5 (GDD §7).

enum Id { STRENGTH, DEXTERITY, ENDURANCE, PERCEPTION, INTELLECT, CHARISMA }

const COUNT := 6
const NAMES := ["Strength", "Dexterity", "Endurance", "Perception", "Intellect", "Charisma"]
const SHORT := ["Str", "Dex", "End", "Per", "Int", "Cha"]


static func name_of(attribute: int) -> String:
	if attribute < 0 or attribute >= COUNT:
		return "?"
	return NAMES[attribute]
