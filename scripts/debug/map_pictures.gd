extends SceneTree
## Draws the small pictures of all maps for the menu and the corner of the screen, each one with
## the village and the camp of the mission and once more as empty land:
##   godot --path . -s scripts/debug/map_pictures.gd [-- map_01 ...]
## They come from the game itself, so they always look like the maps. Run it, without --headless,
## after tools/make_maps.py; then import the project again.

const WIDTH := 768
const FINER := 2  # drawn larger first, so that thin lines survive


func _initialize() -> void:
	_run()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/maps")
	var only := OS.get_cmdline_user_args()
	for path in ["res://data/maps/meadow_01.json"] + Array(MapMenu.maps()):
		var id := String(path).get_file().get_basename()
		if only.is_empty() or id in only:
			await _draw_map(MatchSetup.mission(path), id)
			var empty := MatchSetup.skirmish(path, [])  # the land alone, for a skirmish
			empty.seats.clear()
			await _draw_map(empty, id + "_land")
	quit()


func _draw_map(setup: MatchSetup, id: String) -> void:
	var view := SubViewport.new()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var world := World.new()
	world.auto_tick = false
	view.add_child(world)
	world.start(setup)
	world.terrain.keep_still()
	world.woods.keep_still()
	var area := world.world_bounds()
	view.size = Vector2i(WIDTH, roundi(WIDTH * area.size.y / area.size.x)) * FINER
	for u in world.units:
		u.visible = false
	var camera := RtsCamera.new()
	camera.edge_scroll = false
	world.add_child(camera)
	camera.zoom = Vector2.ONE * view.size.x / area.size.x
	camera.position = area.get_center()
	camera.make_current()
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	image.resize(view.size.x / FINER, view.size.y / FINER, Image.INTERPOLATE_LANCZOS)
	image.save_webp("res://assets/maps/%s.webp" % id, true, 0.86)
	print(id, " ", image.get_size())
	view.free()
