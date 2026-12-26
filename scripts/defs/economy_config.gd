class_name EconomyConfig
extends Resource
## Numbers of the milk and honey economy. Edit data/economy.tres to rebalance.

## Grass units on a full meadow cell.
@export var grass_max := 100.0
## Grass units that grow back per second on ordinary grass / on a flower meadow.
@export var meadow_regrow := 0.8
@export var flowers_regrow := 1.6
## Grass units a cow eats per second.
@export var graze_rate := 8.0
## Milk made from one grass unit.
@export var milk_per_grass := 0.1
## Milk a cow carries before it walks back to the barn.
@export var udder_capacity := 10.0
## Seconds a cow spends at the barn door to give milk.
@export var deliver_time := 1.5
## Cows look for grass within this many cells of their pasture point.
@export var graze_radius := 9
## Cells with less grass than this are ignored when looking for food.
@export var min_grass := 25.0
## Bees visit flowers within this many cells of the middle of their apiary.
@export var honey_radius := 4.0
## Honey per minute from one cell in bloom.
@export var honey_per_flower := 0.3
## Work one road cell takes. A woodcutter gives 1 work per second. Roads cost no milk, but
## no grass grows on them.
@export var road_work := 1.2
## How much faster people walk on a road (1.0 = as on grass). At 1.4 a road with a bend
## takes as long as the straight way across the field. Animals do not hurry.
@export var road_speed := 1.4
## People and animals who have not fought for `heal_after` seconds slowly get well: this part
## of their full health comes back every second.
@export var heal_after := 8.0
@export var heal_share := 0.01
## Somebody with nothing to do goes this far (cells) for a useful thing on the ground, and a
## woodcutter goes this far to a damaged building.
@export var notice_things := 8.0
@export var notice_damage := 12.0
## Resources at the start of a mission.
@export var start_resources: Dictionary = {"milk": 40, "honey": 0, "amber": 0}
