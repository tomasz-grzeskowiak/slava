class_name UnitView
extends Node2D
## What the player sees of a unit. The unit runs the simulation and knows nothing
## about pictures; once per frame its view reads the unit's state and shows it.
## PersonView animates people, AnimalView animals.

var unit: Unit
var shadow: Sprite2D
var _flash := 0.0


static func create(for_unit: Unit) -> UnitView:
	var view: UnitView = AnimalView.new() if for_unit.def.is_animal else PersonView.new()
	view.unit = for_unit
	view.build()
	return view


## Makes the child nodes. Called once, when the unit's data is ready.
func build() -> void:
	pass


## Advances the picture by `delta` seconds. Called every rendered frame.
func animate(delta: float) -> void:
	if _flash > 0.0:
		_flash -= delta
		self_flash(_flash > 0.0)


## Size of the body on the map in pixels, for picking and for the health bar.
func body_size() -> Vector2:
	return Vector2(48.0, 100.0)


## Where an arrow leaves the weapon, relative to the unit's feet.
func muzzle() -> Vector2:
	return Vector2(0.0, -46.0)


## Where an animal sits on the person, relative to the feet.
func shoulder() -> Vector2:
	return Vector2(0.0, -90.0)


func hurt() -> void:
	_flash = 0.08
	self_flash(true)


## The unit has a new trade.
func promoted() -> void:
	pass


## The unit belongs to somebody else now.
func change_side() -> void:
	pass


func self_flash(_on: bool) -> void:
	pass


## The unit leaves for good, alive.
func fade_away() -> void:
	var tween := create_tween()
	tween.tween_property(unit, "modulate:a", 0.0, 1.6)
	tween.tween_callback(unit.queue_free)


## True when a dead unit has been shown long enough and can be removed.
func is_gone() -> bool:
	return true
