class_name CompanionDef
extends Resource
## Definition of an animal companion. Edit the .tres files in data/companions/.
## A companion is bought in a building, waits next to it, and any person can pick it up.

@export var id: StringName
@export var name_key: String
@export var role_key: String
## The animal of assets/animals that walks beside its person. Empty: a bird that flies.
@export var skin := ""
## Picture for the panel (an id in assets/manifest.json). Empty: from the motion library.
@export var portrait := ""
## Trades that take it without being told (ids from data/units, with their specialists).
## On an order anybody can have it.
@export var trades: Array[StringName] = []
## Price, e.g. {"milk": 40}.
@export var cost: Dictionary = {}
@export var recruit_time := 8.0
## Cells added to the sight of the person it belongs to.
@export var sight_bonus := 0
## Damage of one strike. A hunter's animal hits harder (UnitDef.companion_bonus).
@export var damage := 0
## It goes for enemies this close (in cells) to its person.
@export var reach := 6.0
## Seconds of rest between two strikes.
@export var cooldown := 5.0
## Cells per second on the way to a target and back.
@export var speed := 9.0
## A bite slows the victim down by this part for some seconds.
@export var slow_share := 0.0
@export var slow_time := 0.0
## With a shepherd: cells added to the reach of their care, and how much faster cows walk in it.
@export var aura_bonus := 0.0
@export var herd_speed := 1.0


## True when somebody of this trade has a use for it.
func suits(unit: UnitDef) -> bool:
	return unit.id in trades or Library.trade(unit) in trades
