extends Node3D
## Asteroids floating round the mine, only to look at. `count` of them, spread out by
## `spread` either way from `around`, and at least `keep` metres from every place on `path`.
## `big` adds some by hand, `[x, y, z, radius]`.


func setup(piece: Piece) -> void:
	top_level = true
	var dice := RandomNumberGenerator.new()
	dice.seed = int(piece.number("seed", 1.0))
	var around := Piece.to_vector(piece.data.get("around"), Vector3.ZERO)
	var spread := Piece.to_vector(piece.data.get("spread"), Vector3.ONE * 60.0)
	var keep := piece.number("keep", 12.0)
	var path: Array[Vector3] = []
	for each: Variant in piece.data.get("path", []):
		path.append(Piece.to_vector(each, Vector3.ZERO))
	for each: Array in piece.data.get("big", []):
		_rock(Vector3(each[0], each[1], each[2]), each[3], dice)
	for i in int(piece.number("count", 30.0)):
		var at := around + Vector3(dice.randf_range(-1, 1), dice.randf_range(-1, 1), dice.randf_range(-1, 1)) * spread
		var size := dice.randf_range(1.2, 6.5)
		var clear := path.all(func(place: Vector3) -> bool: return place.distance_to(at) > keep + size)
		if clear:
			_rock(at, size, dice)


func _rock(at: Vector3, size: float, dice: RandomNumberGenerator) -> void:
	var shades := [Color("9a7f78"), Color("83707c"), Color("b09482"), Color("74798c")]
	var look := Build.material(shades[dice.randi() % 4])
	var rock := Node3D.new()
	add_child(rock)
	rock.position = at
	rock.basis = Basis.from_euler(Vector3(dice.randf() * 6.0, dice.randf() * 6.0, 0))
	for i in 3:
		var lump := Build.mesh(rock, Build.sphere_mesh(size * [1.0, 0.7, 0.55][i], 24), Vector3(dice.randf_range(-0.6, 0.6), dice.randf_range(-0.6, 0.6), dice.randf_range(-0.6, 0.6)) * size * mini(i, 1), look)
		lump.scale = Vector3(1.0, 0.85, 0.92)
