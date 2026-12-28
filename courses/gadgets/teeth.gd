extends AnimatableBody3D
## A row of dragon teeth that bursts up through the road and sinks back again.
## `at` is the road under the middle, and the row runs along its own x.
## The slot glows before they come up, so you can time your shot. They are up for
## the last `up` seconds of every `period`, the same way a dragon breathes.

const WARN := 1.0
const RISE := 0.3
const TALL := 2.6
## How far under the road they wait.
const DEEP := 0.65

var _period := 6.5
var _up := 2.4
var _time := 0.0
var _glow: MeshInstance3D


func setup(piece: Piece) -> void:
	_period = maxf(3.0, piece.number("period", 6.5))
	_up = piece.number("up", 2.4)
	var width := piece.number("width", 9.0)
	var bone := Build.material(Color("fff4e4"))
	Build.collision(self, Build.box_shape(Vector3(width, TALL, 0.9)), Vector3.DOWN * TALL / 2.0)
	var count := int(width / 1.25)
	for i in count:
		var x := (i + 0.5) * width / count - width / 2.0
		var tall := TALL + 0.5 * float(i % 2)
		Build.mesh(self, Build.cylinder_mesh(0.62, tall, 0.12), Vector3(x, tall / 2.0 - TALL, 0), bone)
	position = Vector3.DOWN * DEEP
	Build.mesh(piece, Build.box_mesh(Vector3(width, 0.03, 1.2)), Vector3.UP * 0.02, Build.material(Color("3a2030")))
	_glow = Build.mesh(piece, Build.box_mesh(Vector3(width, 0.03, 1.2)), Vector3.UP * 0.035, Build.material(Color("ff5a1f"), 1.0))
	_glow.visible = false


func _physics_process(delta: float) -> void:
	_time += delta
	var left := _period - fposmod(_time, _period)
	# `left` counts down to when they sink again.
	var out := 0.0
	if left < _up:
		out = clampf(minf((_up - left) / RISE, left / RISE), 0.0, 1.0)
	position = Vector3.UP * (out * (TALL + DEEP) - DEEP)
	_glow.visible = left < _up or (left < _up + WARN and fposmod(left, 0.25) < 0.15)
