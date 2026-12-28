extends Node3D
## The dark in a road tunnel. A ball that rolls into it is lost. `size` is how big it is.


func setup(piece: Piece) -> void:
	var course := piece.course
	var area := Build.area(self, Vector3.ZERO, Build.box_shape(piece.size(Vector3(16, 4, 12))))
	area.body_entered.connect(func(body: Node3D) -> void:
		if body is Ball and not body.held:
			course.lost.emit(body, "Taken for a ride."))
