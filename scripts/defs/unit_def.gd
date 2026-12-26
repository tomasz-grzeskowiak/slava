class_name UnitDef
extends Resource
## Definition of one unit type. Edit the .tres files in data/units/.

@export var id: StringName
## Translation key of the unit type, e.g. "UNIT_WOODCUTTER".
@export var name_key: String
## Translation key of a one-line role description.
@export var role_key: String
## People: one outfit per gender (actors in assets/people/people.json).
## Animals: skins in assets/animals/animals.json, one of them for each animal.
@export var visual_ids: PackedStringArray
## Gender of each entry of visual_ids ("m" / "f"); also picks the name list.
@export var visual_genders: PackedStringArray
## List of faces in data/faces.json that a new person's face comes from.
@export var face_pool := "village"
@export var is_animal := false
## How much larger than others these people are drawn.
@export var stature := 1.0
## A leader: gives up instead of dying when only this part of the health is left (0 = fights to
## the end), and wounds do not heal.
@export var yields := 0.0
@export var max_hp := 40
## Speed in map cells per second.
@export var speed := 2.0
## Body radius in cells, used to keep units apart.
@export var radius := 0.28
@export var sight := 6
## Cost of recruiting, e.g. {"milk": 30}.
@export var cost: Dictionary = {}
@export var recruit_time := 6.0
## Building that recruits and houses this unit.
@export var building: StringName
## Level 1 units list their two specialisations; level 2 units list none.
@export var tier := 1
@export var specializations: Array[StringName] = []
## Cost of promoting a level 1 unit into this one, e.g. {"honey": 10}.
@export var upgrade_cost: Dictionary = {}

@export_group("Combat")
## Damage per hit. 0 = the unit does not fight (cows).
@export var damage := 0
## Reach in cells, measured between body edges (melee about 0.45).
@export var attack_range := 0.45
## Seconds between hits.
@export var attack_cooldown := 1.2
## Ranged units shoot arrows that fly to the target.
@export var ranged := false
## A shooter who is best at a distance: a target at least this far away (cells) is hit for
## far_damage instead. 0 = the same damage everywhere.
@export var far_from := 0.0
@export var far_damage := 0
## Motion clips of the attack, used in turn. The damage comes at the moment of the
## blow in the clip, so these also set the timing of a fight.
@export var attack_clips: PackedStringArray
## The attack clip in which a weapon in each hand comes down at once. The second one hits
## another enemy in reach, or the same one when there is nobody else.
@export var double_clip := ""
## Playback speed of the attack clips (1 = as recorded).
@export var attack_rate := 1.0
## What flies to the target of a ranged unit: a layer of the motion library, see Arrow.
@export var missile := "arrow"
## A ranged unit that also fights hand to hand: closer than this (cells) it uses the clips
## below and hits like everybody else. 0 = always shoots.
@export var melee_to := 0.0
@export var melee_clips: PackedStringArray
@export var melee_cooldown := 1.2
## A wide cut: this attack clip also hits so many other enemies in reach.
@export var sweep_clip := ""
@export var sweep_targets := 0
## A blow with the shield: whoever is hit can neither walk nor fight for so many seconds.
@export var bash_clip := ""
@export var bash_time := 0.0
## The part of every blow that a shield stops.
@export var armour := 0.0
## What a hit looks like on this person.
@export var flinch_clip := "Hit"

@export_group("Care")
## Cows of the same side this near (cells) graze so many times faster, give so many times more
## milk from the same grass, and beehives make so many times more honey.
@export var aura_radius := 0.0
@export var aura_appetite := 1.0
@export var aura_milk := 1.0
@export var aura_honey := 1.0
## Can call wild animals and the cows of bandits, from this far (cells) and so many times faster.
@export var tames := false
@export var call_reach := 1.6
@export var call_rate := 1.0

@export_group("Healing and curses")
## Health given back by each of the two touches of a treatment (0 = does not heal), from how far
## (cells), to how many at once, and seconds of rest between two treatments.
@export var heal := 0
@export var heal_reach := 0.0
@export var heal_targets := 1
@export var heal_rest := 1.0
## A curse reaches so far and falls on every enemy this near (cells) to the first one. For
## curse_time seconds they hit weaker and walk slower by these parts.
@export var curse_reach := 0.0
@export var curse_radius := 0.0
@export var curse_weaken := 0.0
@export var curse_slow := 0.0
@export var curse_time := 0.0
@export var curse_rest := 0.0

@export_group("Lightning")
## An attack that calls lightning (0 = an ordinary one): every enemy this near (cells) to the
## target gets `damage`, every building of theirs bolt_house.
@export var bolt_radius := 0.0
@export var bolt_house := 0
## What the target itself gets instead, a person or a building (0 = the same as the others).
@export var bolt_centre := 0
@export var bolt_centre_house := 0
## More strikes on the same place after the first one, and the damage of each.
@export var bolt_more := 0
@export var bolt_more_damage := 0
@export var bolt_more_house := 0

@export_group("Music")
## People of the same side this near (cells) hit and walk so many times faster and take less
## damage by this part. The songs of several musicians do not add up.
@export var song_radius := 0.0
@export var song_rate := 1.0
@export var song_pace := 1.0
@export var song_guard := 0.0
## What a person who stands still does all the time instead of looking around.
@export var idle_clip := ""

@export_group("Traps and companions")
## Traps one person can have on the ground at a time (0 = does not set traps).
@export var trap_limit := 0
@export var trap_damage := 0
## Seconds a trap holds whoever stepped into it.
@export var trap_hold := 0.0
## How much harder this person's animal companion hits.
@export var companion_bonus := 1.0

@export_group("Work")
## Building work per second (0 = cannot build). Construction needs BuildingDef.build_time work.
@export var build_rate := 0.0
@export var work_clip := "Work_Hammer"


## Damage of one hit on a target that is `gap` cells away (negative when bodies overlap).
func damage_at(gap: float) -> int:
	return far_damage if far_from > 0.0 and gap >= far_from else damage


## Reach and time between blows hand to hand; for a unit that only shoots, of its shots.
func melee_reach() -> float:
	return melee_to if melee_to > 0.0 else attack_range


func shortest_cooldown() -> float:
	return minf(attack_cooldown, melee_cooldown) if melee_to > 0.0 else attack_cooldown


## The outfit for a person of this gender.
func outfit_for(gender: String) -> String:
	return visual_ids[maxi(0, visual_genders.find(gender))]
