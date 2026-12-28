extends Node3D
## A ring of rocks going round and round, that a ball in flight has to get through. `at`
## is its middle, the ring lies flat, and `turn` tilts it. `radius` is how wide it is,
## `count` how many rocks, `size` the smallest and biggest radius, `seconds` a whole lap,
## and `scatter` how far a rock may be from the ring, in and out and up and down.

var _seconds := 45.0
var _time := 0.0
var _rocks: Array[Dictionary] = []


func setup(piece: Piece) -> void:
	_seconds = piece.number("seconds", 45.0)
	var radius := piece.number("radius", 32.0)
	var count := int(piece.number("count", 14))
	var size: Array = piece.data.get("size", [2.0, 3.6])
	var scatter: Array = piece.data.get("scatter", [2.0, 5.0])
	var color := piece.color("8a8794")
	# The same rocks every time, so that you can get to know them.
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	for i in count:
		var big := dice.randf_range(size[0], size[1])
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		var solid := SphereShape3D.new()
		solid.radius = big
		Build.collision(body, solid)
		var paint := Build.grid_material(color.lightened(dice.randf_range(0.0, 0.25)), true)
		Build.mesh(body, Build.sphere_mesh(big, 20), Vector3.ZERO, paint)
		# Lumps, sunk in far enough that the ball never meets much more than the round rock.
		for lump in 3:
			var out := Vector3(dice.randfn(), dice.randfn(), dice.randfn()).normalized()
			Build.mesh(body, Build.sphere_mesh(big * 0.5, 14), out * big * 0.58, paint)
		add_child(body)
		_rocks.append({
			"body": body,
			"round": TAU * (i + dice.randf_range(-0.22, 0.22)) / count,
			"far": radius + dice.randf_range(-scatter[0], scatter[0]),
			"up": dice.randf_range(-scatter[1], scatter[1]),
			"axis": Vector3(dice.randfn(), dice.randfn(), dice.randfn()).normalized(),
			"tumble": dice.randf_range(0.2, 0.6)})
	_move()


func _physics_process(delta: float) -> void:
	_time += delta
	_move()


func _move() -> void:
	for rock in _rocks:
		var place := Vector3(rock.far, rock.up, 0).rotated(Vector3.UP, rock.round + TAU * _time / _seconds)
		rock.body.transform = Transform3D(Basis(rock.axis, _time * rock.tumble), place)
