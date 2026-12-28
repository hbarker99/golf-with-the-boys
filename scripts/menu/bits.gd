class_name Bits
extends Node3D
## Loose scraps for trails and celebrations. They are only drawn: nothing can hit them.

const MOST := 700

var _all: Array[Dictionary] = []
var _waiting: Array[Array] = []
var _drawn: Array[MultiMesh] = []


func _ready() -> void:
	top_level = true
	for box: bool in [false, true]:
		var shape: PrimitiveMesh = BoxMesh.new() if box else SphereMesh.new()
		if shape is SphereMesh:
			shape.radial_segments = 10
			shape.rings = 6
		var look := StandardMaterial3D.new()
		look.vertex_color_use_as_albedo = true
		look.vertex_color_is_srgb = true
		look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		shape.material = look
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.mesh = shape
		many.instance_count = MOST
		many.visible_instance_count = 0
		var shown := MultiMeshInstance3D.new()
		shown.multimesh = many
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# They go everywhere, so don't work out whether they are in view.
		shown.custom_aabb = AABB(Vector3.ONE * -2000, Vector3.ONE * 4000)
		add_child(shown)
		_drawn.append(many)


## at, go (speed), fall (pull), drag, size or shape, grow, life, spin, turn, color,
## box, and flat for one that doesn't shrink away.
func add(bit: Dictionary) -> void:
	if _all.size() >= MOST:
		_all.pop_front()
	bit.age = 0.0
	if not bit.has("turn"):
		bit.turn = Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, 0)) if bit.has("spin") else Basis.IDENTITY
	_all.append(bit)


func later(wait: float, what: Callable) -> void:
	_waiting.append([wait, what])


func clear() -> void:
	_all.clear()
	_waiting.clear()


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	for i in range(_waiting.size() - 1, -1, -1):
		_waiting[i][0] -= delta
		if _waiting[i][0] <= 0.0:
			(_waiting[i][1] as Callable).call()
			_waiting.remove_at(i)
	if _all.is_empty() and _drawn[0].visible_instance_count == 0 and _drawn[1].visible_instance_count == 0:
		return
	var count: Array[int] = [0, 0]
	var kept: Array[Dictionary] = []
	for bit in _all:
		bit.age += delta
		if bit.age > bit.life:
			continue
		kept.append(bit)
		var go: Vector3 = bit.get("go", Vector3.ZERO)
		if go != Vector3.ZERO or bit.has("fall"):
			go = (go + bit.get("fall", Vector3.ZERO) * delta) * exp(-float(bit.get("drag", 0.0)) * delta)
			bit.go = go
			bit.at += go * delta
		if bit.has("spin"):
			bit.turn = Basis.from_euler(Vector3(bit.spin, 0, bit.spin * 0.7) * delta) * bit.turn
		var size: float = bit.get("size", 1.0) * (1.0 + float(bit.get("grow", 0.0)) * bit.age)
		if not bit.has("flat"):
			size *= minf(1.0, (bit.life - bit.age) / (bit.life * 0.4))
		var kind := 1 if bit.has("box") else 0
		_drawn[kind].set_instance_transform(count[kind], Transform3D((bit.turn as Basis) * Basis.from_scale(bit.get("shape", Vector3.ONE) * size), bit.at))
		_drawn[kind].set_instance_color(count[kind], bit.color)
		count[kind] += 1
	_all = kept
	for kind in 2:
		_drawn[kind].visible_instance_count = count[kind]
