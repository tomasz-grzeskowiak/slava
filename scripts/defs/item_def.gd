class_name ItemDef
extends Resource
## Definition of an artefact. Edit the .tres files in data/items/.
## It lies somewhere on the map; whoever knows how to use it picks it up. A person carries
## one at a time. Everything it does happens by itself, there is nothing to press.

@export var id: StringName
@export var name_key: String
@export var effect_key: String
## Trades that can use it (ids from data/units). A trade counts together with its two
## specialists, so a promotion never takes an artefact away.
@export var trades: Array[StringName] = []
## 1 to 3. People change a weaker artefact for a stronger one without being told, so of two
## that fit the same person the stronger one really has to be better.
@export_range(1, 3) var power := 1

@export_group("Shooting")
## After standing still for so many seconds the person shoots farther and harder by these parts.
@export var still_time := 0.0
@export var still_range := 0.0
@export var still_damage := 0.0
## Every so many arrows one slows its target down by this part, for so many seconds.
@export var slow_every := 0
@export var slow_share := 0.0
@export var slow_time := 0.0

@export_group("Hand to hand")
## Every so many blows one also reaches other enemies around, for this part of the damage.
@export var cleave_every := 0
@export var cleave_targets := 0
@export var cleave_share := 0.0
## A blow calls lightning on the nearest enemies, for this part of the damage; then the
## artefact rests for so many seconds.
@export var storm_targets := 0
@export var storm_share := 0.0
@export var storm_reach := 0.0
@export var storm_rest := 0.0

@export_group("Work")
## Roads are laid, buildings are repaired this much faster (0.4 = 40%).
@export var road_bonus := 0.0
@export var repair_bonus := 0.0
## An own building under attack this near (cells) takes less damage for a while.
@export var ward_share := 0.0
@export var ward_time := 0.0
@export var ward_reach := 0.0
@export var ward_rest := 0.0


## What it does, with the numbers from this definition.
func effect_text() -> String:
	var numbers := {}
	for property in get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and property["type"] in [TYPE_INT, TYPE_FLOAT]:
			var value: float = get(property["name"])
			var share: bool = property["name"].ends_with("_share") or property["name"].ends_with("_bonus") or property["name"] in ["still_range", "still_damage"]
			numbers[property["name"]] = "%d%%" % roundi(value * 100.0) if share else String.num(value, 1).trim_suffix(".0")
	return TranslationServer.translate(effect_key).format(numbers)


## True when somebody of this trade knows how to use it.
func fits(unit: UnitDef) -> bool:
	return unit.id in trades or Library.trade(unit) in trades
