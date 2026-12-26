class_name Daylight
extends CanvasModulate
## The time of the day. Days go by while the game is played: the light turns from white to gold,
## shadows get long, and in the short night lamps burn in the houses. It is only something to look
## at: nobody sees less at night, and it is never dark. Two lands have an hour that never passes.

const DAY := 600.0      # seconds of the game from one dawn to the next
const START := 0.12     # a game begins in the morning
const FIXED := {"dusk": 0.70, "night": 0.84}
const NOON := 0.35      # for somebody who has switched the hours off
## hour: colour of the light, how long shadows are, how dark they are, how much lamps shine
const HOURS := [
	[0.00, Color(1.0, 0.90, 0.86), 0.95, 0.34, 0.45],
	[0.08, Color(1.0, 0.97, 0.93), 0.76, 0.38, 0.0],
	[0.30, Color(1.0, 1.0, 1.0), 0.52, 0.40, 0.0],
	[0.48, Color(1.0, 0.98, 0.93), 0.70, 0.40, 0.0],
	[0.60, Color(1.0, 0.89, 0.72), 1.05, 0.40, 0.1],
	[0.68, Color(0.98, 0.83, 0.77), 1.25, 0.34, 0.75],
	[0.75, Color(0.63, 0.72, 0.90), 0.95, 0.26, 1.0],
	[0.92, Color(0.58, 0.69, 0.89), 0.75, 0.26, 1.0],
	[1.00, Color(1.0, 0.90, 0.86), 0.95, 0.34, 0.45],
]

var hour := START
var lead := 0.0   # how much later it is here than the time of the game says
var lamps := 0.0  # 0..1, how much the lamps shine
var world: World
var _fixed := ""
static var held := -1.0  # an hour from the command line, for pictures


func setup(game_world: World) -> void:
	world = game_world
	_fixed = String(world.terrain.look["sky"])
	if world.quest != null:
		lead = world.quest.first_hour() - START
	_process(0.0)


static func days_go_by() -> bool:
	return Settings.get_value("days", true)


## The hour of a moment of the game, 0..1.
static func hour_at(time: float) -> float:
	return fposmod(START + time / DAY, 1.0)


func _process(_delta: float) -> void:
	hour = held if held >= 0.0 else (fposmod(hour_at(world.time) + lead, 1.0) if days_go_by() or lead != 0.0 else NOON)
	var now := light_at(FIXED.get(_fixed, hour) if held < 0.0 else hour)
	# The pictures of the two evening lands are painted for the evening already.
	color = now[0] if _fixed == "" else Color.WHITE
	lamps = now[3]
	RenderingServer.global_shader_parameter_set(&"sun_lean", now[1])
	world.shades.self_modulate.a = now[2]


## [colour, length of shadows, their strength, lamps] at an hour.
static func light_at(at: float) -> Array:
	for i in range(1, HOURS.size()):
		if at <= HOURS[i][0]:
			var a: Array = HOURS[i - 1]
			var b: Array = HOURS[i]
			var part := smoothstep(0.0, 1.0, (at - a[0]) / (b[0] - a[0]))
			return [a[1].lerp(b[1], part), lerpf(a[2], b[2], part), lerpf(a[3], b[3], part), lerpf(a[4], b[4], part)]
	return HOURS[-1].slice(1)


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"sun_lean", Shades.LEAN)
