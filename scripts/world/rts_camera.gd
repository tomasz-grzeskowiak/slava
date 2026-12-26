class_name RtsCamera
extends Camera2D
## Strategy camera: WASD / arrows, screen-edge scrolling, middle-mouse drag
## and mouse-wheel zoom towards the cursor. Stays inside `bounds`: with its middle, or
## with everything it shows (`keep_inside`, for a map that is one picture). For a player the view
## glides (`smooth`); in tests and demos it is at once where it should be.

const PAN_SPEED := 900.0
const EDGE := 14.0
const ZOOM_MIN := 0.45
const ZOOM_MAX := 1.8
const ZOOM_STEP := 1.12
const GLIDE := 14.0  # how fast a gliding view gets there

var bounds := Rect2()
var keep_inside := false
## Height of the panel at the bottom of the screen: the view may go this far below the map.
var panel_height := 0.0
var edge_scroll := true
var smooth := false
var _dragging := false
## The pointer has left the window, or a web page does not know yet where it is.
var _outside := Browser.here
var _shaking := 0.0
var _speed := Vector2.ZERO  # of the view, pixels of the screen in a second
var _goal := 0.0            # the zoom that the view glides to, 0 = none
var _around := Vector2.ZERO # the point of the screen that stays in its place


func _ready() -> void:
	InputSetup.register()


## The ground trembles for a moment.
func shake(strength: float) -> void:
	_shaking = maxf(_shaking, strength)


## The last place of a pointer that has left the window may be at its edge; the view must not
## go on moving then.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		_outside = true
	elif what == NOTIFICATION_WM_MOUSE_ENTER:
		_outside = false


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_outside = false


func _process(delta: float) -> void:
	if _shaking > 0.0:
		_shaking = maxf(0.0, _shaking - delta * 16.0)
		offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shaking
	var dir := Input.get_vector(&"cam_left", &"cam_right", &"cam_up", &"cam_down")
	if edge_scroll and not _dragging and not _outside and DisplayServer.window_is_focused():
		var vp := get_viewport()
		var mouse := vp.get_mouse_position()
		var size := vp.get_visible_rect().size
		if Rect2(Vector2.ZERO, size).has_point(mouse):
			if mouse.x < EDGE:
				dir.x = -1.0
			elif mouse.x > size.x - EDGE:
				dir.x = 1.0
			if mouse.y < EDGE:
				dir.y = -1.0
			elif mouse.y > size.y - EDGE:
				dir.y = 1.0
	var near := 1.0 - exp(-GLIDE * delta) if smooth else 1.0
	_speed = _speed.lerp(dir.normalized() * PAN_SPEED, near)
	if _speed.length() > 4.0:
		position += _speed * delta / zoom.x
		_clamp()
	if _goal > 0.0:
		var now := lerpf(zoom.x, _goal, near)
		if absf(now - _goal) < 0.002:
			now = _goal
			_goal = 0.0
		_zoom_to(now, _around)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_at(ZOOM_STEP, mb.position)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_at(1.0 / ZOOM_STEP, mb.position)
	elif event is InputEventMouseMotion and _dragging:
		position -= (event as InputEventMouseMotion).relative / zoom.x
		_clamp()


func _zoom_at(factor: float, screen_point: Vector2) -> void:
	var goal := clampf((_goal if _goal > 0.0 else zoom.x) * factor, ZOOM_MIN, ZOOM_MAX)
	if smooth:
		_goal = goal
		_around = screen_point
	else:
		_zoom_to(goal, screen_point)


func _zoom_to(z: float, screen_point: Vector2) -> void:
	var before := get_canvas_transform().affine_inverse() * screen_point
	zoom = Vector2(z, z)
	force_update_scroll()
	var after := get_canvas_transform().affine_inverse() * screen_point
	position += before - after
	_clamp()


func _clamp() -> void:
	if not bounds.has_area():
		return
	if not keep_inside:
		position = position.clamp(bounds.position, bounds.end)
		return
	position = inside(position, bounds, get_viewport_rect().size * 0.5 / zoom.x, panel_height / zoom.x)


## The middle of a view (`half` = half its size) moved so that it shows nothing outside the
## area, except behind the panel at the bottom. An area smaller than the view stays in the middle.
static func inside(point: Vector2, area: Rect2, half: Vector2, below := 0.0) -> Vector2:
	var low := area.position + half
	var high := area.end - half + Vector2(0, below)
	return Vector2(
			clampf(point.x, low.x, high.x) if low.x < high.x else area.get_center().x,
			clampf(point.y, low.y, high.y) if low.y < high.y else area.get_center().y)


func look_at_point(point: Vector2) -> void:
	position = point
	_clamp()


func screen_to_world(screen_point: Vector2) -> Vector2:
	return get_canvas_transform().affine_inverse() * screen_point


## The part of the map on the screen, in world coordinates.
func visible_rect() -> Rect2:
	return get_canvas_transform().affine_inverse() * Rect2(Vector2.ZERO, get_viewport_rect().size)
