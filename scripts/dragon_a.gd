extends Node3D
## Dragon test, version A (Claude). A skinned dragon built and animated entirely in code.
## Faces -Z with its feet at y = 0. Change `mode` to move between animations.

enum Mode { IDLE, WALK, FLY }

const SIDES := 28                 # points around each body ring
const DETAIL := 4                 # extra rings along every tube
const SCALES := 22                # scales around the body
const WALK_RATE := 5.0            # leg cycle speed, radians per second
const FLAP_RATE := 4.2
const BLEND := 4.0                # how fast animations fade into each other

const BACK := Color("33426f")
const BACK_LIGHT := Color("6f83b5")
const BELLY := Color("f0d3a2")
const HORN := Color("b8a283")
const WING_IN := Color("7a2450")
const WING_OUT := Color("ff8147")
const Scales := preload("res://shaders/scales.gdshader")

const EMBER := Color("ff9a1f")

var mode := Mode.IDLE
var breathing_fire := false
var skeleton := Skeleton3D.new()
var fire := CPUParticles3D.new()
var fire_light := OmniLight3D.new()

var _bones := {}                  # name -> index
var _rest := {}                   # name -> position in the bind pose
var _surfaces := {}               # surface name -> triangles waiting to be built
var _time := 0.0
var _walk := 0.0
var _fly := 0.0
var _flame := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 11
	_make_bones()
	_make_body()
	_make_head()
	for side in [1.0, -1.0]:
		_make_legs(side)
		_make_wing(side)
	_commit()
	_make_fire()
	_pose(0.0)


# --- Skeleton ---------------------------------------------------------------

func _bone(bone: String, parent: String, pos: Vector3) -> void:
	var i := skeleton.add_bone(bone)
	_bones[bone] = i
	_rest[bone] = pos
	var origin := pos
	if parent != "":
		skeleton.set_bone_parent(i, _bones[parent])
		origin = pos - _rest[parent]
	# Every bone rests unrotated, so pose rotations read as plain world axes.
	skeleton.set_bone_rest(i, Transform3D(Basis.IDENTITY, origin))
	skeleton.set_bone_pose_position(i, origin)


func _make_bones() -> void:
	add_child(skeleton)
	_bone("root", "", Vector3(0, 2.6, 0.3))
	_bone("chest", "root", Vector3(0, 2.75, -0.7))
	_bone("neck1", "chest", Vector3(0, 3.25, -1.9))
	_bone("neck2", "neck1", Vector3(0, 4.0, -2.65))
	_bone("neck3", "neck2", Vector3(0, 4.85, -3.05))
	_bone("head", "neck3", Vector3(0, 5.5, -3.55))
	_bone("jaw", "head", Vector3(0, 5.32, -3.7))
	_bone("hip", "root", Vector3(0, 2.6, 1.3))
	var tail := [Vector3(0, 2.5, 2.3), Vector3(0, 2.2, 3.4), Vector3(0, 1.8, 4.5),
		Vector3(0, 1.45, 5.6), Vector3(0, 1.25, 6.7), Vector3(0, 1.25, 7.7)]
	for i in tail.size():
		_bone("tail%d" % i, "hip" if i == 0 else "tail%d" % (i - 1), tail[i])
	for side in [1.0, -1.0]:
		var s := "R" if side > 0.0 else "L"
		_bone("arm" + s, "chest", Vector3(0.72 * side, 2.55, -1.05))
		_bone("elbow" + s, "arm" + s, Vector3(1.0 * side, 1.45, -0.7))
		_bone("hand" + s, "elbow" + s, Vector3(1.0 * side, 0.42, -1.15))
		_bone("thigh" + s, "hip", Vector3(0.7 * side, 2.5, 1.35))
		_bone("knee" + s, "thigh" + s, Vector3(1.05 * side, 1.5, 0.75))
		_bone("ankle" + s, "knee" + s, Vector3(1.05 * side, 0.8, 1.75))
		_bone("foot" + s, "ankle" + s, Vector3(1.05 * side, 0.22, 1.4))
		_bone("wing" + s, "chest", Vector3(0.5 * side, 3.4, -0.75))
		_bone("fore" + s, "wing" + s, Vector3(2.5 * side, 4.0, 0.15))
		_bone("wrist" + s, "fore" + s, Vector3(4.7 * side, 4.15, -1.35))
		for f in 4:
			_bone("finger%d%s" % [f, s], "wrist" + s, Vector3(4.7 * side, 4.15, -1.35))


# --- Mesh building ----------------------------------------------------------

## Adds one triangle. `w` holds a {bone: weight} dictionary for each corner. `color` is one
## color or one per corner. Corners in the same place share a smooth normal.
func _tri(surface: String, p: Array, w: Array, facing: Vector3, color: Variant, uv: Array = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]) -> void:
	var c: Array = color if color is Array else [color, color, color]
	if ((p[0] - p[2]) as Vector3).cross(p[0] - p[1]).dot(facing) < 0.0:
		p = [p[0], p[2], p[1]]
		w = [w[0], w[2], w[1]]
		c = [c[0], c[2], c[1]]
		uv = [uv[0], uv[2], uv[1]]
	if not _surfaces.has(surface):
		_surfaces[surface] = []
	_surfaces[surface].append([p, w, c, uv])


static func _mix(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	for k in a:
		out[k] = a[k] * (1.0 - t)
	for k in b:
		out[k] = out.get(k, 0.0) + b[k] * t
	return out


## Skins a smooth tube through nodes of [position, half width, half height, bone].
## `ref` is roughly sideways; `belly` paints the underside.
func _tube(nodes: Array, ref: Vector3, steps: int, color: Color, belly := false, sides := SIDES) -> void:
	steps *= DETAIL
	var rings := []
	for i in nodes.size() - 1:
		var a: Array = nodes[maxi(i - 1, 0)]
		var b: Array = nodes[i]
		var c: Array = nodes[i + 1]
		var d: Array = nodes[mini(i + 2, nodes.size() - 1)]
		for s in steps + (1 if i == nodes.size() - 2 else 0):
			var t := float(s) / steps
			rings.append([(b[0] as Vector3).cubic_interpolate(c[0], a[0], d[0], t),
				maxf(cubic_interpolate(b[1], c[1], a[1], d[1], t), 0.005),
				maxf(cubic_interpolate(b[2], c[2], a[2], d[2], t), 0.005),
				_mix({b[3]: 1.0}, {c[3]: 1.0}, smoothstep(0.0, 1.0, t))])
	var loops := []
	var colors := []
	var along_uv := PackedFloat32Array()
	var run := 0.0
	# Fewer scales on thin limbs, so scales stay a similar size everywhere.
	var around := SCALES if sides == SIDES else 12
	for i in rings.size():
		if i > 0:
			var girth: float = TAU * 0.5 * (rings[i][1] + rings[i][2])
			run += (rings[i][0] as Vector3).distance_to(rings[i - 1][0]) / maxf(girth / around, 0.035)
		along_uv.append(run)
		var along: Vector3 = (rings[mini(i + 1, rings.size() - 1)][0] - rings[maxi(i - 1, 0)][0]).normalized()
		var right := (ref - along * along.dot(ref)).normalized()
		var up := right.cross(along)
		if up.y < 0.0 and belly:
			up = -up
		var loop := []
		var tint := []
		for k in sides:
			var ang := TAU * k / sides
			var high := sin(ang)
			loop.append(rings[i][0] + right * cos(ang) * rings[i][1] + up * high * rings[i][2])
			var c := color
			if color == BACK:
				c = BACK_LIGHT.lerp(BACK, smoothstep(-0.5, 0.75, high if belly else 0.1))
			c.a = 0.0
			if belly:
				var b := 1.0 - smoothstep(-0.68, -0.5, high)
				c = c.lerp(BELLY, b)
				c.a = b
			tint.append(c)
		loops.append(loop)
		colors.append(tint)
	var surface := "skin" if color == BACK else "bone"
	for i in rings.size() - 1:
		for k in sides:
			var k2 := (k + 1) % sides
			var mid: Vector3 = (rings[i][0] + rings[i + 1][0]) * 0.5
			var out: Vector3 = (loops[i][k] + loops[i + 1][k2]) * 0.5 - mid
			var u0 := float(k) / sides * around
			var u1 := float(k + 1) / sides * around
			var v0 := along_uv[i]
			var v1 := along_uv[i + 1]
			_tri(surface, [loops[i][k], loops[i][k2], loops[i + 1][k2]], [rings[i][3], rings[i][3], rings[i + 1][3]], out,
				[colors[i][k], colors[i][k2], colors[i + 1][k2]], [Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1)])
			_tri(surface, [loops[i][k], loops[i + 1][k2], loops[i + 1][k]], [rings[i][3], rings[i + 1][3], rings[i + 1][3]], out,
				[colors[i][k], colors[i + 1][k2], colors[i + 1][k]], [Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1)])
	for e in [0, rings.size() - 1]:
		var away: Vector3 = rings[e][0] - rings[1 if e == 0 else e - 1][0]
		for k in sides:
			var k2: int = (k + 1) % sides
			_tri(surface, [rings[e][0], loops[e][k], loops[e][k2]], [rings[e][3], rings[e][3], rings[e][3]], away, [colors[e][0], colors[e][k], colors[e][k2]])


## A smooth curved-sided spike for horns, teeth, claws and back plates.
func _spike(base: Vector3, tip: Vector3, wide: Vector3, thick: Vector3, bone: Variant, color: Color, surface := "bone") -> void:
	var w: Dictionary = bone if bone is Dictionary else {bone: 1.0}
	var levels := 5
	var around := 12
	for l in levels:
		for k in around:
			var q := []
			for c in [[l, k], [l, k + 1], [l + 1, k + 1], [l + 1, k]]:
				var t: float = float(c[0]) / levels
				var ang: float = TAU * (c[1] % around) / around
				# Bulges slightly before the point, so it reads as grown, not cut.
				var size := pow(1.0 - t, 0.8)
				q.append(base.lerp(tip, t) + (wide * cos(ang) + thick * sin(ang)) * size)
			var out: Vector3 = (q[0] + q[2]) * 0.5 - base.lerp(tip, (l + 0.5) / levels)
			var low := color.darkened(0.3 * (1.0 - float(l) / levels)) if surface == "bone" else color
			var top := color.darkened(0.3 * (1.0 - float(l + 1) / levels)) if surface == "bone" else color
			_tri(surface, [q[0], q[1], q[2]], [w, w, w], out, [low, low, top])
			if l < levels - 1:
				_tri(surface, [q[0], q[2], q[3]], [w, w, w], out, [low, top, top])


func _make_body() -> void:
	var nodes := [
		[Vector3(0, 1.28, 8.3), 0.02, 0.02, "tail5"],
		[Vector3(0, 1.25, 7.5), 0.1, 0.1, "tail5"],
		[Vector3(0, 1.27, 6.6), 0.15, 0.16, "tail4"],
		[Vector3(0, 1.47, 5.5), 0.21, 0.23, "tail3"],
		[Vector3(0, 1.82, 4.4), 0.29, 0.32, "tail2"],
		[Vector3(0, 2.2, 3.3), 0.4, 0.45, "tail1"],
		[Vector3(0, 2.48, 2.3), 0.58, 0.62, "tail0"],
		[Vector3(0, 2.6, 1.35), 0.78, 0.82, "hip"],
		[Vector3(0, 2.62, 0.3), 0.72, 0.82, "root"],
		[Vector3(0, 2.72, -0.75), 0.92, 1.12, "chest"],
		[Vector3(0, 3.02, -1.6), 0.74, 0.92, "chest"],
		[Vector3(0, 3.55, -2.25), 0.57, 0.7, "neck1"],
		[Vector3(0, 4.25, -2.75), 0.46, 0.55, "neck2"],
		[Vector3(0, 4.95, -3.1), 0.39, 0.46, "neck3"],
		[Vector3(0, 5.5, -3.55), 0.36, 0.38, "head"],
	]
	_tube(nodes, Vector3.RIGHT, 3, BACK, true)
	# Broken-slab plates down the spine: biggest over the shoulders, with glowing roots.
	var plates := 26
	for i in plates:
		var f := float(i) / (plates - 1) * (nodes.size() - 3.2) + 1.0
		var n := int(f)
		var a: Array = nodes[n]
		var b: Array = nodes[n + 1]
		var t := f - n
		var along: Vector3 = (b[0] - a[0]).normalized()
		var up := Vector3.RIGHT.cross(along)
		if up.y < 0.0:
			up = -up
		var base: Vector3 = (a[0] as Vector3).lerp(b[0], t) + up * (lerpf(a[2], b[2], t) * 0.86)
		var size := 0.2 + 0.62 * exp(-pow((f - 9.0) / 3.2, 2.0))
		size *= 1.0 if i % 2 == 0 else 0.68
		var w := _mix({a[3]: 1.0}, {b[3]: 1.0}, smoothstep(0.0, 1.0, t))
		_spike(base, base + up * size - along * size * 0.65, along * size * 0.42, Vector3.RIGHT * size * 0.13, w, WING_OUT.lerp(WING_IN, 0.35 + 0.3 * (i % 2)))
	# Tail blade
	for side in [1.0, -1.0]:
		_spike(Vector3(0, 1.27, 7.75), Vector3(0.75 * side, 1.3, 8.5), Vector3(0, 0, 0.4), Vector3(0, 0.05, 0), "tail5", WING_OUT)


func _make_head() -> void:
	# Upper skull and muzzle
	_tube([
		[Vector3(0, 5.5, -3.3), 0.24, 0.24, "head"],
		[Vector3(0, 5.62, -3.7), 0.43, 0.33, "head"],
		[Vector3(0, 5.6, -4.15), 0.37, 0.27, "head"],
		[Vector3(0, 5.5, -4.65), 0.24, 0.19, "head"],
		[Vector3(0, 5.44, -5.15), 0.22, 0.16, "head"],
		[Vector3(0, 5.4, -5.42), 0.12, 0.09, "head"],
	], Vector3.RIGHT, 2, BACK, false, 24)
	# Lower jaw
	_tube([
		[Vector3(0, 5.34, -3.6), 0.3, 0.14, "jaw"],
		[Vector3(0, 5.27, -4.1), 0.29, 0.12, "jaw"],
		[Vector3(0, 5.22, -4.65), 0.19, 0.09, "jaw"],
		[Vector3(0, 5.21, -5.2), 0.14, 0.07, "jaw"],
		[Vector3(0, 5.23, -5.35), 0.05, 0.03, "jaw"],
	], Vector3.RIGHT, 2, BELLY, false, 20)
	for side in [1.0, -1.0]:
		# Eye under a heavy brow
		_spike(Vector3(0.345 * side, 5.68, -4.1), Vector3(0.43 * side, 5.69, -4.12), Vector3(0, 0.02, 0.13), Vector3(0, 0.065, 0), "head", EMBER, "glow")
		_spike(Vector3(0.28 * side, 5.79, -4.3), Vector3(0.5 * side, 5.98, -3.6), Vector3(0.12 * side, 0, 0.1), Vector3(0, 0.08, 0), "head", BACK_LIGHT)
		# Nostril ridge
		_spike(Vector3(0.11 * side, 5.55, -5.15), Vector3(0.14 * side, 5.7, -5.0), Vector3(0, 0, 0.11), Vector3(0.05, 0, 0), "head", BACK_LIGHT)
		# Cheek frill
		for i in 3:
			_spike(Vector3(0.36 * side, 5.55 - 0.13 * i, -3.6), Vector3((0.85 - 0.12 * i) * side, 5.62 - 0.3 * i, -2.95 - 0.08 * i), Vector3(0, 0.1, 0), Vector3(0, 0, 0.05), "head", WING_OUT.lerp(WING_IN, 0.2 * i))
		for i in 5:
			var z := -4.35 - 0.2 * i
			var x := 0.235 - 0.022 * i
			_spike(Vector3(x * side, 5.36, z), Vector3(x * side, 5.19 - 0.05 * (i % 2), z), Vector3(0.025, 0, 0), Vector3(0, 0, 0.035), "head", HORN)
			_spike(Vector3(x * 0.8 * side, 5.28, z - 0.05), Vector3(x * 0.82 * side, 5.42, z - 0.05), Vector3(0.02, 0, 0), Vector3(0, 0, 0.03), "jaw", HORN)
	# Its left horn snapped off long ago: the scar that makes this one ours.
	_horn(1.0, 5)
	_horn(-1.0, 3)


func _horn(side: float, length: int) -> void:
	var path := [Vector3(0.24, 5.82, -3.65), Vector3(0.42, 6.12, -3.2), Vector3(0.6, 6.33, -2.65),
		Vector3(0.68, 6.5, -2.05), Vector3(0.6, 6.78, -1.5)]
	var nodes := []
	for i in length:
		var p: Vector3 = path[i]
		p.x *= side
		var r := lerpf(0.145, 0.015, i / 4.0)
		nodes.append([p, r, r, "head"])
	_tube(nodes, Vector3.RIGHT, 2, HORN, false, 16)


func _make_legs(side: float) -> void:
	var s := "R" if side > 0.0 else "L"
	var x := side
	_tube([
		[Vector3(0.5 * x, 2.95, -0.95), 0.3, 0.45, "chest"],
		[Vector3(0.78 * x, 2.4, -1.0), 0.34, 0.46, "arm" + s],
		[Vector3(1.0 * x, 1.5, -0.72), 0.21, 0.24, "elbow" + s],
		[Vector3(1.0 * x, 0.95, -0.95), 0.17, 0.19, "elbow" + s],
		[Vector3(1.0 * x, 0.38, -1.15), 0.16, 0.17, "hand" + s],
		[Vector3(1.0 * x, 0.16, -1.4), 0.25, 0.14, "hand" + s],
		[Vector3(1.0 * x, 0.12, -1.65), 0.2, 0.09, "hand" + s],
	], Vector3.RIGHT, 2, BACK, false, 20)
	_tube([
		[Vector3(0.45 * x, 2.8, 1.5), 0.3, 0.5, "hip"],
		[Vector3(0.8 * x, 2.35, 1.3), 0.38, 0.62, "thigh" + s],
		[Vector3(1.05 * x, 1.55, 0.8), 0.27, 0.32, "knee" + s],
		[Vector3(1.05 * x, 1.15, 1.3), 0.19, 0.22, "knee" + s],
		[Vector3(1.05 * x, 0.78, 1.72), 0.15, 0.17, "ankle" + s],
		[Vector3(1.05 * x, 0.3, 1.45), 0.16, 0.16, "foot" + s],
		[Vector3(1.05 * x, 0.14, 1.15), 0.26, 0.12, "foot" + s],
		[Vector3(1.05 * x, 0.11, 0.9), 0.2, 0.09, "foot" + s],
	], Vector3.RIGHT, 2, BACK, false, 20)
	for i in 3:
		var dx := (i - 1) * 0.15
		_spike(Vector3(1.0 * x + dx, 0.14, -1.6), Vector3(1.0 * x + dx * 1.5, 0.0, -1.98), Vector3(0.06, 0, 0), Vector3(0, 0.075, 0), "hand" + s, HORN)
		_spike(Vector3(1.05 * x + dx, 0.13, 0.95), Vector3(1.05 * x + dx * 1.5, 0.0, 0.57), Vector3(0.06, 0, 0), Vector3(0, 0.075, 0), "foot" + s, HORN)


func _finger_tip(f: int, side: float) -> Vector3:
	var tips := [Vector3(9.6, 4.35, -0.5), Vector3(8.9, 4.0, 2.1), Vector3(6.9, 3.7, 3.7), Vector3(4.5, 3.5, 3.9)]
	var t: Vector3 = tips[f]
	return Vector3(t.x * side, t.y, t.z)


func _make_wing(side: float) -> void:
	var s := "R" if side > 0.0 else "L"
	var shoulder: Vector3 = _rest["wing" + s]
	var elbow: Vector3 = _rest["fore" + s]
	var wrist: Vector3 = _rest["wrist" + s]
	_tube([
		[shoulder + Vector3(-0.2 * side, -0.35, 0), 0.4, 0.34, "chest"],
		[shoulder.lerp(elbow, 0.35), 0.24, 0.23, "wing" + s],
		[elbow, 0.17, 0.17, "fore" + s],
		[elbow.lerp(wrist, 0.5), 0.14, 0.14, "fore" + s],
		[wrist, 0.13, 0.13, "wrist" + s],
	], Vector3.BACK, 2, BACK, false, 18)
	_spike(wrist, wrist + Vector3(0.25 * side, 0.3, -0.75), Vector3(0.09, 0, 0), Vector3(0, 0.09, 0), "wrist" + s, HORN)
	for f in 4:
		var tip := _finger_tip(f, side)
		var b := "finger%d%s" % [f, s]
		_tube([[wrist, 0.1, 0.1, b], [wrist.lerp(tip, 0.5) + Vector3.UP * 0.12, 0.065, 0.065, b], [tip, 0.015, 0.015, b]], Vector3.UP, 3, BACK, false, 12)

	# Membrane between neighbouring fingers, scooped in at the trailing edge.
	for f in 3:
		var a := _finger_tip(f, side) - wrist
		var b := _finger_tip(f + 1, side) - wrist
		var ba := "finger%d%s" % [f, s]
		var bb := "finger%d%s" % [f + 1, s]
		var torn := 0.16 if side < 0.0 and f == 1 else 0.0  # old tear in the left wing
		_sheet(16, 14, func(u: float, v: float) -> Array:
			var scoop := 1.0 - (0.2 + torn) * sin(PI * v) * u
			var p := wrist + a.lerp(b, v) * u * scoop + Vector3.UP * 0.12 * sin(PI * u) - Vector3.UP * 0.22 * sin(PI * v) * u
			return [p, _mix({ba: 1.0}, {bb: 1.0}, v), u])
	# Membrane from the last finger back to the body.
	var last := _finger_tip(3, side)
	var bl := "finger3" + s
	var body := Vector3(0.55 * side, 2.95, 2.0)
	_sheet(16, 24, func(u: float, v: float) -> Array:
		var top: Vector3
		var tw: Dictionary
		if v < 0.5:
			top = wrist.lerp(elbow, v * 2.0)
			tw = _mix({"wrist" + s: 1.0}, {"fore" + s: 1.0}, minf(v * 8.0, 1.0))
		else:
			top = elbow.lerp(shoulder, v * 2.0 - 1.0)
			tw = _mix({"fore" + s: 1.0}, {"wing" + s: 1.0}, minf((v - 0.5) * 8.0, 1.0))
			tw = _mix(tw, {"chest": 1.0}, smoothstep(0.85, 1.0, v))
		var low := last.lerp(body, v)
		low = low.lerp(top, 0.24 * sin(PI * v))
		var lw := _mix({bl: 1.0}, {"hip": 1.0}, smoothstep(0.0, 1.0, v))
		return [top.lerp(low, u) - Vector3.UP * 0.25 * sin(PI * u) * sin(PI * v), _mix(tw, lw, u), u])


## Builds a grid from a function returning [point, weights, 0 to 1 distance from the bone].
func _sheet(nu: int, nv: int, at: Callable) -> void:
	for i in nu:
		for j in nv:
			var a: Array = at.call(float(i) / nu, float(j) / nv)
			var b: Array = at.call(float(i + 1) / nu, float(j) / nv)
			var c: Array = at.call(float(i + 1) / nu, float(j + 1) / nv)
			var d: Array = at.call(float(i) / nu, float(j + 1) / nv)
			var near := WING_IN.lerp(WING_OUT, pow(float(i) / nu, 1.3))
			var far := WING_IN.lerp(WING_OUT, pow(float(i + 1) / nu, 1.3))
			_tri("wing", [a[0], b[0], c[0]], [a[1], b[1], c[1]], Vector3.UP, [near, far, far])
			_tri("wing", [a[0], c[0], d[0]], [a[1], c[1], d[1]], Vector3.UP, [near, far, near])


func _commit() -> void:
	var mesh := ArrayMesh.new()
	for surface in _surfaces:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(0)
		for t in _surfaces[surface]:
			for i in 3:
				# The engine takes four bones a corner, so keep the strongest four.
				var names: Array = t[1][i].keys()
				names.sort_custom(func(x: String, y: String) -> bool: return t[1][i][x] > t[1][i][y])
				var ids := PackedInt32Array([0, 0, 0, 0])
				var ws := PackedFloat32Array([0, 0, 0, 0])
				var total := 0.0
				for k in mini(4, names.size()):
					ids[k] = _bones[names[k]]
					ws[k] = t[1][i][names[k]]
					total += ws[k]
				for k in 4:
					ws[k] /= total
				st.set_color(t[2][i])
				st.set_uv(t[3][i])
				st.set_bones(ids)
				st.set_weights(ws)
				st.add_vertex(t[0][i])
		st.generate_normals()
		st.index()
		if surface == "skin":
			var scales := ShaderMaterial.new()
			scales.shader = Scales
			st.set_material(scales)
			st.commit(mesh)
			continue
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = 0.42
		if surface == "wing":
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat.backlight_enabled = true
			mat.backlight = Color(0.55, 0.2, 0.12)
			mat.roughness = 0.8
		elif surface == "glow":
			mat.emission_enabled = true
			mat.emission = Color("ff7a00")
			mat.emission_energy_multiplier = 0.9
		st.set_material(mat)
		st.commit(mesh)
	_surfaces.clear()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.skin = skeleton.create_skin_from_rest_transforms()
	# The wings move far outside the bind pose, so stop the camera culling them early.
	mi.extra_cull_margin = 8.0
	skeleton.add_child(mi)
	mi.skeleton = NodePath("..")


func _make_fire() -> void:
	var mouth := BoneAttachment3D.new()
	mouth.bone_name = "head"
	skeleton.add_child(mouth)
	fire.position = Vector3(0, -0.3, -1.3)
	fire.emitting = false
	fire.amount = 170
	fire.lifetime = 0.75
	fire.local_coords = false
	fire.direction = Vector3(0, -0.12, -1)
	fire.spread = 9.0
	fire.gravity = Vector3(0, 3.0, 0)
	fire.initial_velocity_min = 13.0
	fire.initial_velocity_max = 19.0
	fire.scale_amount_min = 1.0
	fire.scale_amount_max = 2.1
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.15))
	grow.add_point(Vector2(0.6, 1.0))
	grow.add_point(Vector2(1, 0.5))
	fire.scale_amount_curve = grow
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.25, 0.65, 1.0])
	ramp.colors = PackedColorArray([Color(1, 0.5, 0.12, 0.45), Color(1, 0.24, 0.03, 0.26), Color(0.7, 0.08, 0.03, 0.18), Color(0.2, 0.05, 0.12, 0)])
	fire.color_ramp = ramp
	var puff := SphereMesh.new()
	puff.radius = 0.5
	puff.height = 1.0
	puff.radial_segments = 7
	puff.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	puff.material = mat
	fire.mesh = puff
	mouth.add_child(fire)
	fire_light.position = Vector3(0, -0.2, -3.0)
	fire_light.light_color = Color("ff9a3c")
	fire_light.omni_range = 14.0
	fire_light.light_energy = 0.0
	mouth.add_child(fire_light)


# --- Animation --------------------------------------------------------------

func _process(delta: float) -> void:
	_pose(delta)


func bone_position(bone: String) -> Vector3:
	return skeleton.to_global(skeleton.get_bone_global_pose(_bones[bone]).origin)


func _turn(bone: String, x: float, y := 0.0, z := 0.0) -> void:
	skeleton.set_bone_pose_rotation(_bones[bone], Quaternion.from_euler(Vector3(x, y, z)))


func _pose(delta: float) -> void:
	_time += delta
	var ease_in := 1.0 - exp(-BLEND * delta)
	_walk = lerpf(_walk, 1.0 if mode == Mode.WALK else 0.0, ease_in)
	_fly = lerpf(_fly, 1.0 if mode == Mode.FLY else 0.0, ease_in * 0.7)
	_flame = lerpf(_flame, 1.0 if breathing_fire else 0.0, ease_in * 1.4)
	fire.emitting = breathing_fire and _flame > 0.6
	fire_light.light_energy = (3.5 + sin(_time * 31.0) * 0.8) * smoothstep(0.6, 0.9, _flame)

	var breath := sin(_time * 1.6)
	var step := _time * WALK_RATE
	var flap := _time * FLAP_RATE
	var beat := sin(flap)

	# The body sinks as the wings rise and lifts on the downstroke, which is what sells the weight.
	var bob := breath * 0.03 * (1.0 - _fly) + absf(sin(step)) * 0.09 * _walk - cos(flap) * 0.42 * _fly
	skeleton.set_bone_pose_position(_bones["root"], _rest["root"] + Vector3(0, bob, 0))
	_turn("root", -0.1 * _fly + cos(flap) * 0.05 * _fly, sin(step) * 0.04 * _walk, sin(step) * 0.035 * _walk)
	_turn("chest", breath * 0.015 + 0.08 * _flame, -sin(step) * 0.05 * _walk)
	_turn("hip", -0.1 * _fly)

	var look := sin(_time * 0.43) * 0.22 * (1.0 - _flame) * (1.0 - _walk * 0.6)
	var coil := sin(_time * 1.6 - 0.7) * 0.03
	# Rears back to take a breath, then throws the neck forward as the flame starts.
	var rear := sin(PI * smoothstep(0.0, 0.75, _flame)) * (1.0 if breathing_fire else 0.0)
	_turn("neck1", coil - 0.3 * _fly + 0.22 * rear - 0.22 * _flame, look * 0.5)
	_turn("neck2", coil - 0.3 * _fly + 0.25 * rear - 0.2 * _flame, look * 0.6)
	_turn("neck3", coil - 0.12 * _fly - 0.1 * rear - 0.12 * _flame, look * 0.7)
	_turn("head", -coil * 2.0 + 0.62 * _fly - 0.1 * rear + 0.3 * _flame, look * 0.5, sin(_time * 0.9) * 0.04)
	_turn("jaw", -0.03 - 0.025 * breath - 0.42 * smoothstep(0.35, 0.8, _flame))

	for i in 6:
		var lag := i * 0.55
		_turn("tail%d" % i, 0.02 * breath + sin(flap - lag) * 0.09 * _fly + 0.05 * _fly,
			sin(_time * 1.1 - lag) * (0.07 + 0.02 * i) + sin(step - lag) * 0.07 * _walk)

	for side in [1.0, -1.0]:
		var s := "R" if side > 0.0 else "L"
		_pose_legs(s, step + (0.0 if side > 0.0 else PI))
		_pose_wing(s, side, flap, breath)


func _pose_legs(s: String, phase: float) -> void:
	# Diagonal walk: each front foot moves half a beat off the hind foot on the same side.
	var front := sin(phase)
	var front_lift := maxf(cos(phase), 0.0)
	var hind := sin(phase + PI * 0.75)
	var hind_lift := maxf(cos(phase + PI * 0.75), 0.0)
	var tuck := _fly
	_turn("arm" + s, front * 0.36 * _walk + 0.15 * front_lift * _walk - 0.5 * tuck)
	_turn("elbow" + s, -0.75 * front_lift * _walk - 0.55 * tuck)
	_turn("hand" + s, (0.45 * front_lift - front * 0.3) * _walk - 0.7 * tuck)
	_turn("thigh" + s, hind * 0.34 * _walk + 0.2 * hind_lift * _walk - 0.75 * tuck)
	_turn("knee" + s, -0.5 * hind_lift * _walk - 0.35 * tuck)
	_turn("ankle" + s, 0.55 * hind_lift * _walk - 0.2 * tuck)
	_turn("foot" + s, (-0.3 * hind_lift - hind * 0.3) * _walk - 0.7 * tuck)


func _pose_wing(s: String, side: float, flap: float, breath: float) -> void:
	var open := smoothstep(0.0, 1.0, _fly)
	# Flying: the outer wing trails the inner wing, and folds a little on the way up.
	var up := sin(flap)
	var late := sin(flap - 0.75)
	var rising := maxf(cos(flap), 0.0)
	var wing_z := lerpf(0.5 + breath * 0.02, 0.08 + up * 0.62, open)
	var fore_z := lerpf(-0.3, late * 0.34 - rising * 0.12, open)
	var tip_z := lerpf(0.0, sin(flap - 1.3) * 0.3, open)
	# Yaw is measured for the right wing. Folded, the arm points back, the forearm forward, fingers back.
	var wing_y := lerpf(-1.02, -0.05 - rising * 0.12, open)
	var fore_y := lerpf(1.95, rising * 0.3, open)
	_turn("wing" + s, 0.0, wing_y * side, wing_z * side)
	_turn("fore" + s, 0.0, fore_y * side, fore_z * side)
	_turn("wrist" + s, 0.0, 0.0, tip_z * side)
	var wrist: Vector3 = _rest["wrist" + s]
	for f in 4:
		var d := _finger_tip(f, side) - wrist
		var rest_angle := atan2(d.z, d.x * side)
		var folded := rest_angle - (1.38 + 0.06 * f) - wing_y - fore_y
		_turn("finger%d%s" % [f, s], 0.0, lerpf(folded, -rising * 0.12 * (3 - f) * 0.5, open) * side, lerpf(-0.22, 0.0, open) * side)
