class_name Browser
## What is different when the game runs on a web page (tools/export_web.py makes that version):
## no game over the network, because a page cannot open the ports it needs, no button to quit, and
## the whole picture grows or shrinks with the window, because pages and screens have all sizes.

## Where the page puts the animals that it fetches after the start, see tools/web/page.js.
const LATE := "/herd/"
const DESIGN := Vector2i(1600, 900)  # the panels are laid out for a window of this size

static var here := OS.has_feature("web")  # a variable, so that a test can say otherwise


static func fit(window: Window) -> void:
	window.content_scale_size = DESIGN
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND


## A page may fill the screen only right after a click or a key.
static func toggle_full_screen() -> void:
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
