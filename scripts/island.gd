extends StaticBody3D
## A floating island made from a seed: hills, cliffs, a ruined fort in the middle, woods and grass.
## What you see and what you can touch come from the same triangles.

const Nature := preload("res://scripts/nature.gd")
const GroundShader := preload("res://scripts/ground.gdshader")

const HILLS := 8.5         # height of the hills, meters
const FORT_FLAT := 25.0    # level ground around the fort
const FORT_EDGE := 42.0    # hills are back to full height here
const SIZES: Array[float] = [0.75, 0.9, 1.05, 1.25]  # trees come in these sizes, so they can share shapes
const GRASS_CELL := 9.0
const GRASS_FAR := 52.0    # thin grass out to here
const GRASS_NEAR := 24.0   # thick grass out to here

## Fort pieces: name, x, z, turn in degrees, how deep it has sunk, lean in degrees.
const FORT := [
	["tower_round", -17.0, -17.0, 20.0, 0.3, 0.0],
	["wall_thick_straight_02", -8.5, -16.0, 90.0, 0.2, 0.0],
	["wall_thick_end_02", 6.1, -16.0, 90.0, 0.6, 2.0],
	["wall_thin_straight_02", 16.0, -15.0, 0.0, 0.2, 0.0],
	["wall_thin_gate_01", 16.0, -0.2, 0.0, 0.2, 0.0],
	["wall_thin_straight_03", 16.3, 9.0, 4.0, 2.6, -4.0],
	["wall_walkway_straight_01", -21.0, -3.5, 0.0, 0.1, 0.0],
	["wall_stairs_straight_01", -17.9, -3.5, 0.0, 0.1, 0.0],
	["wall_thick_end_01", -10.0, 19.5, 82.0, 1.2, 0.0],
	["wall_thin_corner_02", 6.0, 15.0, 200.0, 3.4, 5.0],
	["wall_thin_straight_04", 2.5, 9.0, 60.0, 5.6, 7.0],
]

var radius := 90.0
var island_seed := 7
var solid := true  # false = scenery in the distance, no collision

var props: Array[Dictionary] = []  # every solid thing on the island: path, part, at, size, shape

var _circles: Array[Vector3] = []  # x, z, radius: trees and rocks
var _branches: Array[Vector3] = [] # the same for low branches, which only matter when standing up in them
var _boxes: Array = []             # [inverse transform, AABB]: fort walls
var _noise := FastNoiseLite.new()
var _fine := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()
var _base := 0.0
var _drawn := DisplayServer.get_name() != "headless"


func _ready() -> void:
	_noise.seed = island_seed
	_noise.frequency = 0.02
	_noise.fractal_octaves = 4
	_fine.seed = island_seed + 1
	_fine.frequency = 0.09
	_fine.fractal_octaves = 4
	_rng.seed = island_seed
	_base = _noise.get_noise_2d(0, 0) * HILLS + 0.5
	_build_ground()
	if solid:
		_add_fort()
		_add_trees(int(radius * 1.25))
		_add_rocks()
		if _drawn:
			_add_grass()
			_add_undergrowth()
	elif _drawn:
		_add_far_trees()


## Radius of the cliff edge in a given direction.
func edge_at(angle: float) -> float:
	var x := cos(angle)
	var z := sin(angle)
	return radius * (0.92 + 0.26 * _noise.get_noise_2d(x * 60.0 + 300.0, z * 60.0) + 0.05 * _fine.get_noise_2d(x * 90.0, z * 90.0))


## Ground height at a local x/z position. Only meaningful inside the edge.
func height_at(x: float, z: float) -> float:
	return _height(x, z, edge_at(atan2(z, x)))


func _height(x: float, z: float, edge: float) -> float:
	var r := Vector2(x, z).length()
	var y := _noise.get_noise_2d(x, z) * HILLS + _fine.get_noise_2d(x * 1.5, z * 1.5) * 0.5
	if solid:
		y = lerpf(_base + _fine.get_noise_2d(x * 1.5, z * 1.5) * 0.12, y, smoothstep(FORT_FLAT, FORT_EDGE, r))
	return y - pow(smoothstep(0.88, 1.0, r / edge), 2.0) * 1.6


func random_ground_point(rng: RandomNumberGenerator, max_part := 0.8) -> Vector3:
	var a := rng.randf() * TAU
	var r := sqrt(rng.randf()) * edge_at(a) * max_part
	var x := cos(a) * r
	var z := sin(a) * r
	return Vector3(x, height_at(x, z), z)


## Distance from a local point to the nearest tree, rock or wall. `branches` counts low branches too.
func room_at(p: Vector3, branches := false) -> float:
	var room := INF
	for o in _circles + _branches if branches else _circles:
		room = minf(room, Vector2(p.x - o.x, p.z - o.y).length() - o.z)
	for b in _boxes:
		var q: Vector3 = b[0] * Vector3(p.x, 0, p.z)
		var box: AABB = b[1]
		var dx := maxf(maxf(box.position.x - q.x, q.x - box.end.x), 0.0)
		var dz := maxf(maxf(box.position.z - q.z, q.z - box.end.z), 0.0)
		room = minf(room, Vector2(dx, dz).length() - (1.0 if dx == 0.0 and dz == 0.0 else 0.0))
	return room


func _build_ground() -> void:
	var rings := 110 if solid else 26
	var segs := 320 if solid else 110
	var down := 64 if solid else 34
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var edges := PackedFloat32Array()
	for s in segs:
		edges.append(edge_at(TAU * s / segs))
	# Big islands hang deeper, but not in proportion, so they do not look like cones.
	var deep := pow(radius / 46.0, 0.7)
	for r in rings + down + 1:
		for s in segs:
			var a := TAU * s / segs
			var e := edges[s]
			if r <= rings:
				var t := float(r) / rings
				var x := cos(a) * e * t
				var z := sin(a) * e * t
				verts.append(Vector3(x, _height(x, z, e), z))
				colors.append(Color(smoothstep(0.76, 1.0, t), 0, 0))
			else:
				verts.append(_cliff(a, e, float(r - rings) / down, deep))
				colors.append(Color(1, 0, 0))
	var index := PackedInt32Array()
	for r in rings + down:
		for s in segs:
			var a0 := r * segs + s
			var a1 := r * segs + (s + 1) % segs
			index.append_array([a0, a0 + segs, a1, a1, a0 + segs, a1 + segs])
	if _drawn:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = index
		var raw := ArrayMesh.new()
		raw.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var st := SurfaceTool.new()
		st.create_from(raw, 0)
		st.generate_normals()
		st.set_material(_ground_material())
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		add_child(mi)
	if solid:
		var faces := PackedVector3Array()
		faces.resize(index.size())
		for i in index.size():
			faces[i] = verts[index[i]]
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces)
		_add_shape(shape, Transform3D.IDENTITY, "dirt")


## A point on the cliff: a sheer drop first, then a broken underside that hangs lowest off-center.
func _cliff(a: float, e: float, d: float, deep: float) -> Vector3:
	var top := _height(cos(a) * e, sin(a) * e, e)
	var drop := minf(d / 0.45, 1.0)
	var under := maxf((d - 0.45) / 0.55, 0.0)
	var keep := (1.0 - 0.16 * drop * drop) * (1.0 - pow(under, 1.25))
	var q := Vector3(cos(a) * e, top - drop * 17.0 * deep, sin(a) * e)
	var ridge := 1.0 - absf(_noise.get_noise_3d(q.x * 2.1, q.y * 0.8, q.z * 2.1)) * 2.4
	var bulge := (ridge - 0.55) * 6.0 * smoothstep(0.0, 0.1, d) + _fine.get_noise_3d(q.x * 2.2, q.y * 3.0, q.z * 2.2) * 2.4 * smoothstep(0.0, 0.04, d)
	var ledge := (fmod(drop * 3.6 + _noise.get_noise_2d(q.x, q.z) * 2.0 + 20.0, 1.0) - 0.5) * 1.5 * smoothstep(0.0, 0.06, d)
	var out := (e + (bulge + ledge) * (1.0 - under)) * keep
	var x := cos(a) * out
	var z := sin(a) * out
	var spikes := pow(1.0 - absf(_noise.get_noise_2d(x * 2.6 + 90.0, z * 2.6)) * 1.5, 2.0)
	var hang := under * (1.0 - 0.35 * under) * (10.0 + 30.0 * spikes + 16.0 * _noise.get_noise_2d(x * 1.2 - 50.0, z * 1.2))
	hang += _fine.get_noise_2d(x * 3.0, z * 3.0) * 3.5 * smoothstep(0.0, 0.2, under)
	var wobble := 0.8 + 0.5 * _noise.get_noise_2d(cos(a) * 80.0, sin(a) * 80.0)
	return Vector3(x, top - (drop * 17.0 * wobble + maxf(hang, 0.0)) * deep, z)


static func _ground_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = GroundShader
	for k in [["g", "rocky_terrain_02"], ["s", "forest_ground_04"], ["r", "rock_face_03"]]:
		for m in [["d", "diff"], ["n", "nor"], ["a", "arm"], ["h", "disp"]]:
			mat.set_shader_parameter("%s_%s" % [k[0], m[0]], load("res://art/ground/%s_%s.jpg" % [k[1], m[1]]))
	return mat


func _add_shape(shape: Shape3D, xf: Transform3D, surface: String) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.set_meta("surface", surface)  # decides bullet dust and sound
	cs.shape = shape
	cs.transform = xf
	add_child(cs)
	return cs


func _show(mesh: Mesh, xf: Transform3D, near := 0.0, far := 0.0) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = xf
	mi.visibility_range_begin = near
	mi.visibility_range_end = far
	add_child(mi)


## Puts down one solid thing. Its shape is made from the mesh you see.
func _put(path: String, part: String, xf: Transform3D, size: float, surface: String) -> void:
	props.append({"path": path, "part": part, "at": xf, "size": size, "shape": _add_shape(Nature.shape(path, part, size), xf, surface)})


func _add_fort() -> void:
	const PATH := "modular_fort_01/modular_fort_01"
	for f in FORT:
		var part: String = "modular_fort_01_" + f[0]
		var turn := Basis.from_euler(Vector3(deg_to_rad(f[5]), deg_to_rad(f[3]), 0))
		var xf := Transform3D(turn, Vector3(f[1], _base - f[4], f[2]))
		_put(PATH, part, xf, 1.0, "stone")
		var mesh: Mesh = Nature.meshes(PATH)[part]
		if _drawn:
			_show(mesh, xf)
		_boxes.append([xf.affine_inverse(), mesh.get_aabb()])
		if part.contains("stairs"):
			_add_ramp(mesh.get_aabb(), xf)


## Feet cannot climb real steps, so a smooth ramp lies over them.
func _add_ramp(box: AABB, xf: Transform3D) -> void:
	var ramp := ConvexPolygonShape3D.new()
	var x0 := box.position.x + 0.5
	var x1 := box.end.x
	ramp.points = PackedVector3Array([Vector3(x0, 0, box.position.z), Vector3(x1, 0, box.position.z),
		Vector3(x0, 0, box.end.z), Vector3(x1, 0, box.end.z), Vector3(x0, 7.15, box.end.z), Vector3(x1, 7.15, box.end.z)])
	_add_shape(ramp, xf, "stone")


func _add_trees(count: int) -> void:
	for i in count:
		var p := random_ground_point(_rng, 0.93)
		var lonely := _noise.get_noise_2d(p.x * 2.2 + 500.0, p.z * 2.2)  # woods and clearings
		if Vector2(p.x, p.z).length() < 27.0 or lonely < -0.12 or room_at(p) < 2.5:
			continue
		var kind := "tree_small" if _rng.randf() < 0.72 else "island_tree"
		var size: float = SIZES[_rng.randi() % SIZES.size()]
		var sink := 0.15 if kind == "tree_small" else 0.45  # the old tree's roots sit on a flat plate
		var xf := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), p - Vector3.UP * sink * size)
		_tree(kind, xf, size)


func _tree(kind: String, xf: Transform3D, size: float) -> void:
	var path := "nature/%s_02/%s_" % [kind, kind]
	# The close-up version is the solid one, so every branch you can see stops a bullet.
	_put(path + "near", kind + "_near", xf, size, "wood")
	_circles.append(Vector3(xf.origin.x, xf.origin.z, (0.45 if kind == "tree_small" else 1.6) * size))
	_branches.append(Vector3(xf.origin.x, xf.origin.z, Nature.low_reach(path + "near", kind + "_near", size)))
	if _drawn:
		var big := Transform3D(xf.basis.scaled(Vector3.ONE * size), xf.origin)
		_show(Nature.mesh(path + "near"), big, 0.0, 30.0)
		_show(Nature.mesh(path + "far"), big, 30.0, 150.0)
		_show(Nature.mesh(path + "tiny"), big, 150.0, 0.0)


func _add_rocks() -> void:
	for i in 46:
		var p := random_ground_point(_rng, 0.95)
		if Vector2(p.x, p.z).length() > 24.0 and room_at(p) > 2.0:
			var parts := Nature.meshes("nature/rock_moss_set_01/rock_moss_set_01")
			_rock("nature/rock_moss_set_01/rock_moss_set_01", parts.keys()[i % parts.size()], p, [1.0, 1.6, 2.4][i % 3], 0.3)
	for i in 22:
		var p := random_ground_point(_rng, 0.9)
		if Vector2(p.x, p.z).length() > 30.0 and room_at(p) > 2.5:
			var path := "nature/namaqualand_boulder_02/namaqualand_boulder_02"
			_rock(path, Nature.meshes(path).keys()[0], p, [1.2, 1.9, 2.6][i % 3], 0.3)
	# Big slabs break up the rim.
	for i in 34:
		var a := TAU * i / 34.0 + _rng.randf() * 0.15
		var e := edge_at(a) - _rng.randf_range(0.5, 2.5)
		var path := "nature/rock_face_01/rock_face_01"
		var at := Vector3(cos(a) * e, height_at(cos(a) * e, sin(a) * e), sin(a) * e)
		_rock(path, Nature.meshes(path).keys()[0], at, [0.8, 1.1, 1.5][i % 3], 2.7, -a + PI * 0.5)
	for i in 9:
		var p := random_ground_point(_rng, 0.9)
		if Vector2(p.x, p.z).length() > 27.0 and room_at(p) > 2.5:
			var path: String = ["nature/dead_tree_trunk/dead_tree_trunk", "nature/tree_stump_01/tree_stump_01"][i % 2]
			_rock(path, Nature.meshes(path).keys()[0], p, 1.5, 0.05, INF, "wood")
	# Crates to hide behind in the courtyard.
	for c in [[-6.0, 5.0, 0.3], [-7.1, 6.1, 1.4], [9.0, -6.5, 0.1], [4.5, 21.0, 0.8], [22.0, 3.0, 1.2]]:
		var path := "nature/wooden_military_crate/wooden_military_crate"
		for part in Nature.meshes(path):
			if not part.contains("lid") and not part.contains("latch"):
				_rock(path, part, Vector3(c[0], height_at(c[0], c[1]), c[1]), 1.5, 0.0, c[2], "wood")


func _rock(path: String, part: String, p: Vector3, size: float, sink: float, turn := INF, surface := "stone") -> void:
	var xf := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU if turn == INF else turn), p - Vector3.UP * sink * size)
	var mesh: Mesh = Nature.meshes(path)[part]
	_put(path, part, xf, size, surface)
	var box := mesh.get_aabb()
	_circles.append(Vector3(p.x, p.z, maxf(box.size.x, box.size.z) * 0.5 * size))
	if _drawn:
		_show(mesh, Transform3D(xf.basis.scaled(Vector3.ONE * size), xf.origin))


func _plants(mesh: Mesh, xfs: Array[Transform3D], far: float, shadows: bool) -> void:
	if xfs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	# Node at the patch, plants relative to it, so distance checks use the right spot.
	var mid := xfs[0].origin
	for i in xfs.size():
		mm.set_instance_transform(i, Transform3D(xfs[i].basis, xfs[i].origin - mid))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.position = mid
	mmi.visibility_range_end = far
	mmi.visibility_range_end_margin = 2.0
	if not shadows:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


## Standing plant: leans a little with the slope, turned and sized at random.
func _planted(x: float, z: float, lo: float, hi: float) -> Transform3D:
	var e := 0.4
	var n := Vector3(height_at(x - e, z) - height_at(x + e, z), 2.0 * e, height_at(x, z - e) - height_at(x, z + e)).normalized()
	var b := Basis(Quaternion(Vector3.UP, n.lerp(Vector3.UP, 0.4).normalized())) * Basis(Vector3.UP, _rng.randf() * TAU)
	return Transform3D(b.scaled_local(Vector3.ONE * _rng.randf_range(lo, hi)), Vector3(x, height_at(x, z) - 0.02, z))


func _add_grass() -> void:
	var one := Nature.meshes("nature/grass_medium_01/grass_medium_01")
	var two := Nature.meshes("nature/grass_medium_02/grass_medium_02")
	var short: Array[Mesh] = []
	var tall: Array[Mesh] = []
	for n in one:
		if n.contains("_mid_") or n.contains("large_c"):
			short.append(one[n])
	for n in two:
		if not n.contains("02_d"):
			tall.append(two[n])
	var cells := int(ceilf(radius * 1.2 / GRASS_CELL))
	for cx in range(-cells, cells):
		for cz in range(-cells, cells):
			var mid := Vector2(cx + 0.5, cz + 0.5) * GRASS_CELL
			if mid.length() > edge_at(mid.angle()) + GRASS_CELL:
				continue
			_grass_patch(mid, short[_rng.randi() % short.size()], 64, GRASS_FAR, 1.5, 2.8)
			_grass_patch(mid, short[_rng.randi() % short.size()], 150, GRASS_NEAR, 1.1, 2.1)
			_grass_patch(mid, tall[_rng.randi() % tall.size()], 34, GRASS_FAR, 1.2, 2.3)


func _grass_patch(mid: Vector2, mesh: Mesh, count: int, far: float, lo: float, hi: float) -> void:
	var xfs: Array[Transform3D] = []
	for i in count:
		var x := mid.x + _rng.randf_range(-0.5, 0.5) * GRASS_CELL
		var z := mid.y + _rng.randf_range(-0.5, 0.5) * GRASS_CELL
		var part := Vector2(x, z).length() / edge_at(atan2(z, x))
		var bare := -0.16 + 0.3 * smoothstep(0.75, 1.0, part)  # thin near the rim and on bare patches
		if part > 0.97 or _noise.get_noise_2d(x * 5.0 + 77.0, z * 5.0) < bare:
			continue
		xfs.append(_planted(x, z, lo, hi))
	_plants(mesh, xfs, far, false)


func _add_undergrowth() -> void:
	for set in [["nature/fern_02/fern_02", 26, 9, 70.0, 0.9, 1.8], ["nature/shrub_02/shrub_02", 26, 5, 90.0, 0.8, 1.5]]:
		var kinds: Array = Nature.meshes(set[0]).values()
		for i in int(set[1] * radius / 40.0):
			var p := random_ground_point(_rng, 0.9)
			if Vector2(p.x, p.z).length() < 23.0:
				continue
			var xfs: Array[Transform3D] = []
			for k in set[2]:
				var x := p.x + _rng.randfn(0, 2.2)
				var z := p.z + _rng.randfn(0, 2.2)
				if Vector2(x, z).length() < edge_at(atan2(z, x)) * 0.95:
					xfs.append(_planted(x, z, set[4], set[5]))
			_plants(kinds[_rng.randi() % kinds.size()], xfs, set[3], true)


func _add_far_trees() -> void:
	var xfs: Array[Transform3D] = []
	for i in int(radius * 0.5):
		var p := random_ground_point(_rng, 0.85)
		if _noise.get_noise_2d(p.x * 2.2 + 500.0, p.z * 2.2) > -0.05:
			xfs.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.8, 1.3)), p - Vector3.UP * 0.2))
	_plants(Nature.mesh("nature/tree_small_02/tree_small_tiny"), xfs, 0.0, false)
