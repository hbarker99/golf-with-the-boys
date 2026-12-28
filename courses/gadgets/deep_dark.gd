extends Node3D
## The bottom of the sea, where the only light is what glows. Every ball is a lamp here,
## `lamp` metres of light round it. `weeds` are little glowing plants that show where the
## edge is, [x, y, z] each. They can't be hit, and they bend away from a ball that passes.

const COLORS := ["ff9ad8", "9affea", "b7a2ff"]

var _lamp := 15.0
var _lamps := {}
var _weeds: Array[Node3D] = []


func setup(piece: Piece) -> void:
	_lamp = piece.number("lamp", 15.0)
	var stalk := Build.material(Color("2b6f8f"))
	var looks := []
	for color: String in COLORS:
		looks.append(Build.material(Color(color), 0.45))
	var dice := RandomNumberGenerator.new()
	dice.seed = 6
	for at: Array in piece.data.get("weeds", []):
		var weed := Node3D.new()
		weed.position = Vector3(at[0], at[1], at[2])
		add_child(weed)
		var high := dice.randf_range(0.35, 0.85)
		Build.mesh(weed, Build.cylinder_mesh(0.045, high), Vector3.UP * high / 2.0, stalk)
		Build.mesh(weed, Build.sphere_mesh(dice.randf_range(0.09, 0.15), 8), Vector3.UP * high, looks[dice.randi() % 3])
		_weeds.append(weed)


func _process(delta: float) -> void:
	var balls := get_tree().get_nodes_in_group("balls")
	for ball: Ball in balls:
		if not _lamps.has(ball):
			var light := OmniLight3D.new()
			light.light_color = Color("fff0c8")
			light.light_energy = 3.4
			light.omni_range = _lamp
			# Water eats it up quickly.
			light.omni_attenuation = 1.7
			add_child(light)
			_lamps[ball] = light
	for ball: Variant in _lamps.keys():
		var light: OmniLight3D = _lamps[ball]
		if not is_instance_valid(ball) or not ball.is_inside_tree():
			light.queue_free()
			_lamps.erase(ball)
			continue
		# Above it, so that it lights the ground and not only itself.
		light.global_position = ball.global_position + Vector3.UP * 1.5
		light.visible = ball.visible
	for weed in _weeds:
		var lean := Vector3.ZERO
		for ball: Ball in balls:
			var away := weed.global_position - ball.global_position
			if away.length() < 1.6:
				lean += Vector3(away.x, 0, away.z).normalized() * (1.6 - away.length()) * 0.6
		weed.rotation = weed.rotation.lerp(Vector3(lean.z, 0, -lean.x), 1.0 - exp(-6.0 * delta))
