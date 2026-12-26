extends Node3D
## A market umbrella. Its heavy foot is a bumper, and the umbrella itself is out of reach.


func setup(piece: Piece) -> void:
	var color := piece.color("ff4fa0")
	var foot := Contraptions.Bumper.new()
	foot.add_to_group("bumpers")
	add_child(foot)
	Build.collision(foot, Build.cone_shape(0.95, 1.2, 0.95), Vector3.UP * 0.6)
	foot.visual = Build.mesh(foot, Build.cylinder_mesh(0.95, 1.2), Vector3.UP * 0.6, Build.material(color, 0.35))
	Build.mesh(self, Build.cylinder_mesh(0.09, 3.2), Vector3.UP * 2.4, Build.material(Color("d8d0f0")))
	Build.mesh(self, Build.cylinder_mesh(2.3, 0.9, 0.05), Vector3.UP * 4.2, Build.material(color, 0.3))
