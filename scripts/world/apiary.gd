class_name Apiary
extends Building
## Beehives. They stand only on a flower meadow and make honey on their own from the
## cells in bloom around them. Cows eat the same meadow, and a grazed cell has no
## flowers, so a herd nearby means less honey. A beekeeper nearby means more.

const COUNT_EVERY := 0.5  # seconds between two looks at the meadow

var flowers := 0  # cells in bloom that feed this apiary
var honey := 0.0  # the part of the next unit of honey that is ready, 0..1

var _count := 0.0


func tick(delta: float) -> void:
	super.tick(delta)
	if dead or not constructed:
		return
	_count -= delta
	if _count <= 0.0:
		_count = COUNT_EVERY
		flowers = world.flowers_near(center_grid(), self).size()
	honey += honey_per_minute() / 60.0 * delta
	if honey >= 1.0:
		honey -= 1.0
		world.collect_honey(self, 1)


func honey_per_minute() -> float:
	return flowers * world.economy.honey_per_flower * world.honey_care(self)


func status_text() -> String:
	if not constructed:
		return super.status_text()
	return "%s\n%s" % [tr(def.role_key), tr("HUD_FLOWERS") % [flowers, rate_text(honey_per_minute())]]


static func rate_text(honey_a_minute: float) -> String:
	return ("%.1f" % honey_a_minute).replace(".", TranslationServer.translate("DECIMAL_MARK"))
