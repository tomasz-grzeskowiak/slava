class_name BuildingDef
extends Resource
## Definition of one building type. Edit the .tres files in data/buildings/.

## The side of the plot where the door is, clockwise on the screen: lower right (x grows),
## lower left (y grows), upper left, upper right. The last two face away from the player and
## show the back of the building, see picture().
enum Front { RIGHT, LEFT, FAR_LEFT, FAR_RIGHT }

## Ends of the picture names of a building that is painted from all four sides.
const VIEWS: Array[String] = ["_se", "_sw", "_nw", "_ne"]

@export var id: StringName
@export var name_key: String
@export var role_key: String
## Sprite id in assets/manifest.json. Four pictures (barn_se, barn_sw, ...), or one with its
## mirror image and, if there is one, a picture of the back.
@export var visual_id: String
## Pictures of the building site from the first day to the last. Without them the lower part
## of the finished building grows out of the ground.
@export var sites: Array[String] = []
## What stays on the plot for a while after the building is destroyed.
@export var ruins := ""
## Size on the map in cells (x, y) when the front is on the side given below. A long building
## turned the other way takes the same plot lying across, see plot().
@export var footprint := Vector2i(2, 2)
## Where the front is in the picture, and which cell of the front edge has the door
## (0 = nearest to the lower corner of the plot).
@export var front := Front.RIGHT
@export var door := 0
## The front must touch a road. A barn and an apiary may stand away from it.
@export var needs_road := true
## Unit places: four in a building that recruits, none in the others.
@export var slots := 4
## Unit types this building can recruit.
@export var recruits: Array[StringName] = []
## Animal companions sold here, and how many of them the building can keep.
@export var companions: Array[StringName] = []
@export var companion_slots := 0
@export var max_hp := 300
## The player can place this building (woodcutters build it).
@export var buildable := false
## Price of a construction site, e.g. {"milk": 60}.
@export var cost: Dictionary = {}
## Work needed to finish: one woodcutter gives 1 work per second.
@export var build_time := 20.0
## Part of a palisade: takes no notice of roads and buildings, see World.plan_wall().
@export var wall := false
## People who can stand in the building, and how much farther they shoot and see from there.
@export var garrison := 0
@export var garrison_range := 0.0
@export var garrison_sight := 0
## Bees: the building makes honey and can stand only on a flower meadow (see Apiary).
@export var makes_honey := false
## A well or a trough: stands in the village from the start and only looks nice. It does not
## need builders, so it can be put somewhere else at once.
@export var decor := false


## The cells along the front of a building that stands at `origin`, outside its plot. The
## first one is nearest to the lower corner.
func front_cells(origin: Vector2i, side: Front) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var size := plot(side)
	if side == Front.RIGHT or side == Front.FAR_LEFT:
		for y in range(size.y - 1, -1, -1):
			out.append(origin + Vector2i(size.x if side == Front.RIGHT else -1, y))
	else:
		for x in range(size.x - 1, -1, -1):
			out.append(origin + Vector2i(x, size.y if side == Front.LEFT else -1))
	return out


## Size of the plot with the front on the given side.
func plot(side: Front) -> Vector2i:
	return footprint if along_picture(side) else Vector2i(footprint.y, footprint.x)


## True when the front lies in the direction of `front`, forwards or backwards; on the other two
## sides the plot lies across.
func along_picture(side: Front) -> bool:
	return side % 2 == front % 2


## The sides this building can face. A gate looks the same from the front and from the back, and
## of a well there is one picture and its mirror image.
func sides() -> Array:
	return [Front.RIGHT, Front.LEFT] if wall or decor else Front.values()


## The next side, clockwise.
func next_front(side: Front) -> Front:
	return (side + 1) % sides().size() as Front


## The picture for a side.
func picture(side: Front) -> String:
	if Library.visual(visual_id + VIEWS[side]).has("path"):
		return visual_id + VIEWS[side]
	return visual_id + "_back" if is_far(side) and Library.visual(visual_id + "_back").has("path") else visual_id


## True when the picture for a side has to be mirrored.
func is_mirrored(side: Front) -> bool:
	return picture(side) != visual_id + VIEWS[side] and not along_picture(side)


## True when the player sees the building from behind.
static func is_far(side: Front) -> bool:
	return side >= Front.FAR_LEFT
