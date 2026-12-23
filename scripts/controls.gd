class_name Controls
## All the buttons in one place. Xbox pad, plus keyboard and mouse.

const PAD := {
	"hit": JOY_BUTTON_A,
	"free_shot": JOY_BUTTON_B,
	"swap_club": JOY_BUTTON_X,
	"move_ball": JOY_BUTTON_Y,
	"extra_ball": JOY_BUTTON_RIGHT_SHOULDER,
	"fine": JOY_BUTTON_LEFT_SHOULDER,
	"power_up": JOY_BUTTON_DPAD_UP,
	"power_down": JOY_BUTTON_DPAD_DOWN,
	"section_up": JOY_BUTTON_DPAD_RIGHT,
	"section_down": JOY_BUTTON_DPAD_LEFT,
	"tuning": JOY_BUTTON_START,
	"rebuild": JOY_BUTTON_BACK,
}

const KEYS := {
	"hit": KEY_SPACE,
	"free_shot": KEY_R,
	"swap_club": KEY_C,
	"move_ball": KEY_F,
	"extra_ball": KEY_B,
	"fine": KEY_SHIFT,
	"power_up": KEY_UP,
	"power_down": KEY_DOWN,
	"section_up": KEY_RIGHT,
	"section_down": KEY_LEFT,
	"tuning": KEY_TAB,
	"rebuild": KEY_BACKSPACE,
	"aim_left": KEY_A,
	"aim_right": KEY_D,
	"aim_up": KEY_W,
	"aim_down": KEY_S,
}

const STICKS := {
	"aim_left": [JOY_AXIS_LEFT_X, -1.0],
	"aim_right": [JOY_AXIS_LEFT_X, 1.0],
	"aim_up": [JOY_AXIS_LEFT_Y, -1.0],
	"aim_down": [JOY_AXIS_LEFT_Y, 1.0],
	"look_left": [JOY_AXIS_RIGHT_X, -1.0],
	"look_right": [JOY_AXIS_RIGHT_X, 1.0],
	"look_up": [JOY_AXIS_RIGHT_Y, -1.0],
	"look_down": [JOY_AXIS_RIGHT_Y, 1.0],
	"zoom_in": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
	"zoom_out": [JOY_AXIS_TRIGGER_LEFT, 1.0],
}


static func setup() -> void:
	for action in PAD.keys() + KEYS.keys() + STICKS.keys():
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.18)
	for action in PAD:
		var button := InputEventJoypadButton.new()
		button.device = -1
		button.button_index = PAD[action]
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
