class_name MatchSetup
extends RefCounted
## What kind of game starts: the map, the villages that play and the rules. The menu makes one,
## World.start() reads it, and the same data goes over the network and into a saved game.

enum Mode { MISSION, SKIRMISH }
enum Level { EASY, NORMAL, HARD }

const PERSON := -1  # instead of a level: somebody at a keyboard

var mode := Mode.MISSION
var map_path := ""
var seed_value := 698
var bandits := true  # in a skirmish the camp of the bandits may stay out
var fog := false
## In a mission of the campaign: which one, the people who come along (Campaign.remember), the
## faces of everybody whom the player has met on the way and what they have decided there.
var chapter := ""
var party: Array = []
var known: Array = []
var choices: Array = []
## One entry for each village: "side", "level" (or PERSON), "team", "name", "start" (which place of
## the map), "peer" (whose keyboard, in a game over the network).
var seats: Array[Dictionary] = []


static func mission(path: String, seed_number := 698) -> MatchSetup:
	var setup := MatchSetup.new()
	setup.map_path = path
	setup.seed_value = seed_number
	setup.add_seat(PERSON)
	return setup


## One person against computer players of these levels.
static func skirmish(path: String, rivals: Array, with_bandits := false, seed_number := 698) -> MatchSetup:
	var setup := MatchSetup.new()
	setup.mode = Mode.SKIRMISH
	setup.map_path = path
	setup.seed_value = seed_number
	setup.bandits = with_bandits
	setup.add_seat(PERSON)
	for level: int in rivals:
		setup.add_seat(level)
	return setup


func add_seat(level: int, team := -1, seat_name := "") -> Dictionary:
	var number := seats.size()
	var side := World.VILLAGES[number]
	var seat := {"side": side, "level": level, "team": team if team >= 0 else number, "name": seat_name, "start": number, "peer": 0}
	seats.append(seat)
	return seat


func is_skirmish() -> bool:
	return mode == Mode.SKIRMISH


func is_campaign() -> bool:
	return chapter != ""


func to_data() -> Dictionary:
	return {"mode": mode, "map": map_path, "seed": seed_value, "bandits": bandits, "fog": fog, "seats": seats.duplicate(true),
		"chapter": chapter, "party": party.duplicate(true), "known": known.duplicate(), "choices": choices.duplicate()}


static func from_data(data: Dictionary) -> MatchSetup:
	var setup := MatchSetup.new()
	setup.mode = int(data["mode"]) as Mode
	setup.map_path = data["map"]
	setup.seed_value = int(data["seed"])
	setup.bandits = data["bandits"]
	setup.fog = data["fog"]
	setup.chapter = data.get("chapter", "")
	setup.party = (data.get("party", []) as Array).duplicate(true)
	setup.known = (data.get("known", []) as Array).duplicate()
	setup.choices = (data.get("choices", []) as Array).duplicate()
	setup.seats.assign((data["seats"] as Array).duplicate(true))
	return setup
