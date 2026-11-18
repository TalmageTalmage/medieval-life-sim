class_name SkillDef
extends Resource
## One of the 19 skills (GDD §7). Skills run 0-20, grow with use and decay slowly
## when unused; the primary attribute speeds up learning.

enum Group { LAND_AND_ANIMALS, CRAFTS, PEOPLE_AND_MIND, CONFLICT }

@export var id: String = ""
@export var display_name: String = ""
@export var group: Group = Group.LAND_AND_ANIMALS
@export var primary_attribute: Attributes.Id = Attributes.Id.STRENGTH
@export_multiline var description: String = ""
