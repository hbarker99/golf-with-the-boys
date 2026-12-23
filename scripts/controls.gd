class_name Controls
## All the buttons in one place. Xbox pad, plus keyboard and mouse.

const PAD := {
	"hit": JOY_BUTTON_A,
	"free_shot": JOY_BUTTON_B,
	"swap_club": JOY_BUTTON_X,
	"move_ball": JOY_BUTTON_Y,
	"extra_ball": JOY_BUTTON_RIGHT_SHOULDER,
	"fine": JOY_BUTTON_LEFT_SHOULDER,
	"tilt_up": JOY_BUTTON_DPAD_UP,
	"tilt_down": JOY_BUTTON_DPAD_DOWN,
	"orbit_right": JOY_BUTTON_DPAD_RIGHT,
	"orbit_left": JOY_BUTTON_DPAD_LEFT,
	"tuning": JOY_BUTTON_START,
	"rebuild": JOY_BUTTON_BACK,
	"note": JOY_BUTTON_LEFT_STICK,
	"editor": JOY_BUTTON_RIGHT_STICK,
}

## Godot's own menu actions know the D-pad and stick, but not these.
const MENU_PAD := {
	"ui_accept": JOY_BUTTON_A,
	"ui_cancel": JOY_BUTTON_B,
}

const KEYS := {
	"hit": KEY_SPACE,
	"free_shot": KEY_R,
	"swap_club": KEY_C,
	"move_ball": KEY_F,
	"extra_ball": KEY_B,
	"fine": KEY_SHIFT,
	"tuning": KEY_TAB,
	"rebuild": KEY_BACKSPACE,
	"note": KEY_N,
	"editor": KEY_V,
	"save_note": KEY_ENTER,
	"leave": KEY_ESCAPE,
	"restart": KEY_F5,
	"tilt_up": KEY_T,
	"tilt_down": KEY_G,
	"climb": KEY_PAGEUP,
	"sink": KEY_PAGEDOWN,
	"move_left": KEY_A,
	"move_right": KEY_D,
	"move_forward": KEY_W,
	"move_back": KEY_S,
	"power_up": KEY_D,
	"power_down": KEY_A,
	"aim_left": KEY_LEFT,
	"aim_right": KEY_RIGHT,
	"aim_up": KEY_UP,
	"aim_down": KEY_DOWN,
	"orbit_left": KEY_Q,
	"orbit_right": KEY_E,
}

const STICKS := {
	"move_left": [JOY_AXIS_LEFT_X, -1.0],
	"move_right": [JOY_AXIS_LEFT_X, 1.0],
	"move_forward": [JOY_AXIS_LEFT_Y, -1.0],
	"move_back": [JOY_AXIS_LEFT_Y, 1.0],
	"power_up": [JOY_AXIS_LEFT_X, 1.0],
	"power_down": [JOY_AXIS_LEFT_X, -1.0],
	"aim_left": [JOY_AXIS_RIGHT_X, -1.0],
	"aim_right": [JOY_AXIS_RIGHT_X, 1.0],
	"aim_up": [JOY_AXIS_RIGHT_Y, -1.0],
	"aim_down": [JOY_AXIS_RIGHT_Y, 1.0],
	"zoom_in": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
	"zoom_out": [JOY_AXIS_TRIGGER_LEFT, 1.0],
	"climb": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
	"sink": [JOY_AXIS_TRIGGER_LEFT, 1.0],
}


static func setup() -> void:
	for action in PAD.keys() + KEYS.keys() + STICKS.keys():
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.18)
	var buttons := PAD.merged(MENU_PAD)
	for action in buttons:
		var button := InputEventJoypadButton.new()
		button.device = -1
		button.button_index = buttons[action]
		InputMap.action_add_event(action, button)
	for action in KEYS:
		var key := InputEventKey.new()
		key.physical_keycode = KEYS[action]
		InputMap.action_add_event(action, key)
	for action in STICKS:
		var stick := InputEventJoypadMotion.new()
		stick.device = -1
		stick.axis = STICKS[action][0]
		stick.axis_value = STICKS[action][1]
		InputMap.action_add_event(action, stick)
