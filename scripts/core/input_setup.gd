class_name InputSetup
## Registers the game's input actions in code, so project.godot stays short.

const ACTIONS := {
	&"cam_left": [KEY_A, KEY_LEFT],
	&"cam_right": [KEY_D, KEY_RIGHT],
	&"cam_up": [KEY_W, KEY_UP],
	&"cam_down": [KEY_S, KEY_DOWN],
	&"deselect": [KEY_ESCAPE],
	&"turn": [KEY_R],
	&"attack": [KEY_F],
	&"move_building": [KEY_M],
	&"demolish": [KEY_DELETE],
	&"pause": [KEY_P, KEY_PAUSE],
	&"idle": [KEY_N],
	&"alarm": [KEY_SPACE],
	&"home": [KEY_H, KEY_HOME],
	&"faster": [KEY_EQUAL, KEY_KP_ADD],
	&"slower": [KEY_MINUS, KEY_KP_SUBTRACT],
	&"save": [KEY_F5],
	&"load": [KEY_F9],
	&"help": [KEY_F1],
	&"mute": [KEY_K],
}


static func register() -> void:
	for action in ACTIONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key in ACTIONS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
