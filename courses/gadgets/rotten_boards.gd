extends StaticBody3D
## A sloping floor of old planks, with some of them missing. `at` is the middle of its
## near edge, it runs along its own -z for `size`'s length and drops by `size`'s height.
## `missing` lists the holes: [from, to, left, right], in metres along it and across it
## from the middle. `wonky` lists boards that have come loose and stick up at the far
## end, to take off from: [from, across, width, length, rise, tilt], the tilt in degrees.

const THICK := 0.4
const PLANK := 1.5
const COLORS: Array[Color] = [Color("8f6a48"), Color("7d5a3c"), Color("a07a52")]


func setup(piece: Piece) -> void:
	var size := piece.size(Vector3(10, 4, 30))
	var bones: RefCounted = piece.course.gadget("bones.gd").new()
	var holes: Array = piece.data.get("missing", [])
	var cuts: Array[float] = [0.0, size.z]
	for hole: Array in holes:
		cuts.append(float(hole[0]))
		cuts.append(float(hole[1]))
	cuts.sort()
	var drop := size.y / size.z
	var tilt := Basis(Vector3.RIGHT, -atan(drop))
	for i in cuts.size() - 1:
		var middle := (cuts[i] + cuts[i + 1]) / 2.0
		if cuts[i + 1] - cuts[i] < 0.01:
			continue
		var stretch := (cuts[i + 1] - cuts[i]) * sqrt(1.0 + drop * drop)
		var across: Array[float] = [-size.x / 2.0, size.x / 2.0]
		for hole: Array in holes:
			if middle > hole[0] and middle < hole[1]:
				across.append_array([float(hole[2]), float(hole[3])])
		across.sort()
		# Every other gap between these is a hole.
		for k in range(0, across.size(), 2):
			var wide := across[k + 1] - across[k]
			var place := Transform3D(tilt, Vector3((across[k] + across[k + 1]) / 2.0, -drop * middle, -middle))
			var shape := Build.collision(self, Build.box_shape(Vector3(wide, THICK, stretch)))
			shape.transform = place.translated_local(Vector3.DOWN * THICK / 2.0)
			var count := maxi(1, roundi(stretch / PLANK))
			for n in count:
				var along := stretch * (0.5 - (n + 0.5) / count)
				var plank := bones.box(self, Vector3.ZERO, Vector3(wide - 0.06, THICK, stretch / count - 0.07),
					COLORS[(roundi(middle) + n * 2 + k) % 3], "wood") as MeshInstance3D
				plank.transform = place.translated_local(Vector3(0, -THICK / 2.0, along))
	for side: float in [-0.92, 0.92]:
		var beam := bones.box(self, Vector3.ZERO, Vector3(0.8, 0.9, size.z * 1.01), Color("5a4230"), "wood") as MeshInstance3D
		beam.transform = Transform3D(tilt, Vector3(side * size.x / 2.0, -drop * size.z / 2.0 - THICK - 0.5, -size.z / 2.0))
	for each: Array in piece.data.get("wonky", []):
		var wide := float(each[2])
		var long := float(each[3])
		var lean := deg_to_rad(float(each[5]))
		# The near end is sunk just far enough for no corner of it to stick up.
		var foot := Vector3(float(each[1]), -drop * float(each[0]) - absf(sin(lean)) * wide / 2.0, -float(each[0]))
		var place := Transform3D(tilt * Basis(Vector3.RIGHT, asin(float(each[4]) / long)) * Basis(Vector3.BACK, lean), foot)
		place = place.translated_local(Vector3(0, -0.15, -long / 2.0))
		var shape := Build.collision(self, Build.box_shape(Vector3(wide, 0.3, long)))
		shape.transform = place
		var planks := maxi(1, roundi(wide / 0.8))
		for n in planks:
			var plank := bones.box(self, Vector3.ZERO, Vector3(wide / planks - 0.05, 0.3, long), Color("c49a66"), "wood") as MeshInstance3D
			plank.transform = place.translated_local(Vector3(wide * ((n + 0.5) / planks - 0.5), 0, 0))
