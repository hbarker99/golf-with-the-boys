extends Node3D
## What a station under the sea is made of, only to look at: `domes` of glass and ribs,
## [x, y, z, radius, height, legs down to], and `hoops` round corridors, [x, y, z, radius,
## yaw in degrees]. Nothing here can be hit.

const RIBS := 7


func setup(piece: Piece) -> void:
	var steel := Build.material(Color("c9d3da"))
	var brass := Build.material(Color("c8812c"))
	var glass := Build.material(Color(0.62, 0.9, 1.0, 0.08))
	for dome: Array in piece.data.get("domes", []):
		var at := Vector3(dome[0], dome[1], dome[2])
		var radius := float(dome[3])
		var high := float(dome[4])
		var shell := SphereMesh.new()
		shell.radius = radius
		shell.height = radius
		shell.is_hemisphere = true
		Build.mesh(self, shell, at, glass).scale.y = high / radius
		for i in RIBS:
			var way := Vector3.FORWARD.rotated(Vector3.UP, PI * (i + 0.5) / RIBS)
			var last := at + way * radius
			for k in range(1, 17):
				var angle := PI * k / 16.0
				var next := at + way * radius * cos(angle) + Vector3.UP * high * sin(angle)
				_bar(last, next, 0.16, steel)
				last = next
		var ring := TorusMesh.new()
		ring.inner_radius = radius - 0.1
		ring.outer_radius = radius + 0.5
		Build.mesh(self, ring, at + Vector3.DOWN * 0.75, brass)
		for i in 5:
			var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * (i + 0.5) / 5)
			_bar(at + way * radius * 0.8 + Vector3.DOWN * 0.6, Vector3(at.x, float(dome[5]), at.z) + way * radius * 1.05, 0.35, steel)
	for hoop: Array in piece.data.get("hoops", []):
		var ring := TorusMesh.new()
		ring.inner_radius = float(hoop[3])
		ring.outer_radius = float(hoop[3]) + 0.3
		var made := Build.mesh(self, ring, Vector3(hoop[0], hoop[1], hoop[2]), steel)
		made.basis = Basis(Vector3.UP, deg_to_rad(hoop[4])) * Basis(Vector3.RIGHT, PI / 2.0)


func _bar(from: Vector3, to: Vector3, thick: float, look: Material) -> void:
	var bar := Build.mesh(self, Build.cylinder_mesh(thick, from.distance_to(to)), (from + to) / 2.0, look)
	bar.basis = Basis(Quaternion(Vector3.UP, (to - from).normalized()))
