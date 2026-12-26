class_name Village
extends RefCounted
## One side that lives on the map: the person at this computer, somebody on the network or a
## computer player. Everything that belongs to a village and not to one of its people is here.
## Bandits and wild animals have no village.

var side := 0
var name := ""
var bank: ResourceBank
var road_plan: Dictionary = {}  # cell where the village wants a road -> work done so far
var mind: VillageMind  # decides for a computer player, null for a person
var start := Vector2.ZERO  # the middle of the village on the first day
var is_over := false  # its last house is gone

# For the end screen.
var milk_total := 0
var honey_total := 0
var healed_total := 0
var enemies_killed := 0
var recruited := 0
var built := 0
var razed := 0
var fallen: PackedStringArray = []


func _init(owner := 0, start: Dictionary = {}) -> void:
	side = owner
	bank = ResourceBank.new(start)


func is_computer() -> bool:
	return mind != null
