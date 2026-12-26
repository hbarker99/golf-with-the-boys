extends StaticBody3D
## A low round kerb right round a planet, so that slow balls stay on its middle line.
## `radius` is the planet's and `side` how far from the middle line it stands.
## It goes round the x axis. `thick` is how far it stands out of the ground.


func setup(piece: Piece) -> void:
	var radius := piece.number("radius", 8.0)
	var side := piece.number("side", 3.0)
	var thick := piece.number("thick", 0.35)
	var middle := sqrt(radius * radius - side * side)
	var ring := TorusMesh.new()
	ring.inner_radius = middle - thick
	ring.outer_radius = middle + thick
	ring.rings = 96
	ring.ring_segments = 12
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(ring.get_faces())
	for way: float in [-1.0, 1.0]:
		var part := Build.collision(self, shape, Vector3(side * way, 0, 0))
		part.rotation.z = PI / 2.0
		var look := Build.mesh(self, ring, part.position, Build.material(piece.color("8d99a6")))
		look.rotation.z = PI / 2.0
