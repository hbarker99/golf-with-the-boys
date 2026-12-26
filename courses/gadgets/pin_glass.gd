extends Node3D
## The glass over a pinball table, `size` big. You can't see it, but balls bounce back off
## it. With `sides` it also comes down that far along both long edges.


func setup(piece: Piece) -> void:
	var size := piece.size(Vector3(40, 1, 100))
	var body := StaticBody3D.new()
	# Not solid ground, or balls would be put down on top of it.
	body.collision_layer = Build.LOOSE
	add_child(body)
	Build.collision(body, Build.box_shape(size))
	var down := piece.number("sides", 0.0)
	if down > 0.0:
		for side: float in [-1.0, 1.0]:
			Build.collision(body, Build.box_shape(Vector3(1, down, size.z)), Vector3(side * (size.x / 2.0 + 0.3), -down / 2.0, 0))
