extends StaticBody3D
## A floating island generated from a seed: walkable top, rocky underside, trees and ruins.

const RINGS := 30
const SEGMENTS := 84

var radius := 62.0
var island_seed := 7
var solid := true  # false = scenery only, no collision

var _obstacles: Array[Vector3] = []  # x, z and radius of every tree and ruin
var _noise := FastNoiseLite.new()
var _tris := PackedVector3Array()
var _cols := PackedColorArray()


func _ready() -> void:
	_noise.seed = island_seed
	_noise.frequency = 0.022
	_noise.fractal_octaves = 3
	_build_ground()
	if solid:
		_add_trees(90)
		_add_ruins()


## Radius of the cliff edge in a given direction.
func edge_at(angle: float) -> float:
	var n := _noise.get_noise_2d(cos(angle) * 70.0 + 400.0, sin(angle) * 70.0)
	return radius * (0.9 + 0.22 * n)


## Ground height at a local x/z position. Only meaningful inside the edge.
func height_at(x: float, z: float) -> float:
	return _noise.get_noise_2d(x, z) * 9.0


func random_ground_point(rng: RandomNumberGenerator, max_part := 0.8) -> Vector3:
	var a := rng.randf() * TAU
	var r := sqrt(rng.randf()) * edge_at(a) * max_part
	var x := cos(a) * r
	var z := sin(a) * r
	return Vector3(x, height_at(x, z), z)


## Distance from a local point to the nearest tree or ruin.
func room_at(p: Vector3) -> float:
	var room := INF
	for o in _obstacles:
		room = minf(room, Vector2(p.x - o.x, p.z - o.y).length() - o.z)
	return room


func _top(ring: int, seg: int) -> Vector3:
	var a := TAU * seg / SEGMENTS
	var r := edge_at(a) * ring / RINGS
	return Vector3(cos(a) * r, height_at(cos(a) * r, sin(a) * r), sin(a) * r)


func _bottom(ring: int, seg: int) -> Vector3:
	var p := _top(ring, seg)
	var inward := 1.0 - float(ring) / RINGS
	var lumps := absf(_noise.get_noise_2d(p.x * 3.0 + 900.0, p.z * 3.0)) * 20.0
	p.y -= pow(inward, 0.8) * radius * 0.75 + lumps * minf(inward * 6.0, 1.0)
	return p


## Adds one flat triangle, flipping it if it faces away from `facing`.
func _tri(a: Vector3, b: Vector3, c: Vector3, facing: Vector3, color: Color) -> void:
	if (a - c).cross(a - b).dot(facing) < 0.0:
		var t := b
		b = c
		c = t
	_tris.append_array([a, b, c])
	for i in 3:
		_cols.append(color)


func _build_ground() -> void:
	for ring in RINGS:
		for seg in SEGMENTS:
			var a := _top(ring, seg)
			var b := _top(ring + 1, seg)
			var c := _top(ring + 1, seg + 1)
			var d := _top(ring, seg + 1)
			var shade := 0.5 + 0.5 * _noise.get_noise_2d(a.x * 4.0, a.z * 4.0 + 50.0)
			var grass := Color("3c7a3e").lerp(Color("8fa544"), shade)
			if ring >= RINGS - 2:
				grass = Color("c9a46b")
			_tri(a, b, c, Vector3.UP, grass)
			if ring > 0:
				_tri(a, c, d, Vector3.UP, grass.darkened(0.04))
			var e := _bottom(ring, seg)
			var f := _bottom(ring + 1, seg)
			var g := _bottom(ring + 1, seg + 1)
			var h := _bottom(ring, seg + 1)
			var depth := 1.0 - float(ring) / RINGS
			var rock := Color("9a7a68").lerp(Color("4a3f5c"), depth)
			_tri(e, f, g, Vector3.DOWN, rock)
			if ring > 0:
				_tri(e, g, h, Vector3.DOWN, rock.lightened(0.05))

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in _tris.size():
		st.set_color(_cols[i])
		st.add_vertex(_tris[i])
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.95
	st.set_material(mat)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	add_child(mi)
	if solid:
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(_tris)
		_add_shape(shape, Transform3D.IDENTITY, "dirt")


## Makes a tree or ruin solid in exactly the shape you see.
func _add_solid(mesh: CylinderMesh, xf: Transform3D, surface: String) -> void:
	var points := PackedVector3Array()
	for y in [mesh.height * 0.5, -mesh.height * 0.5]:
		var r := mesh.top_radius if y > 0.0 else mesh.bottom_radius
		for i in mesh.radial_segments:
			var a := TAU * i / mesh.radial_segments
			points.append(xf.basis * Vector3(sin(a) * r, y, cos(a) * r))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	_add_shape(shape, Transform3D(Basis.IDENTITY, xf.origin), surface)
	var wide := maxf(mesh.top_radius, mesh.bottom_radius) * xf.basis.x.length()
	_obstacles.append(Vector3(xf.origin.x, xf.origin.z, wide))


func _add_shape(shape: Shape3D, xf: Transform3D, surface: String) -> void:
	var cs := CollisionShape3D.new()
	cs.set_meta("surface", surface)  # decides bullet dust and sound
	cs.shape = shape
	cs.transform = xf
	add_child(cs)


func _multimesh(mesh: Mesh, color: Color, xfs: Array[Transform3D], tint := 0.0) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	mat.vertex_color_use_as_albedo = true
	mesh.surface_set_material(0, mat)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		var k := 1.0 - tint * fmod(i * 0.618, 1.0)
		mm.set_instance_color(i, Color(k, k, k))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	add_child(mmi)


func _cone(r: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = 0.0
	m.bottom_radius = r
	m.height = h
	m.radial_segments = 7
	m.rings = 1
	return m


func _add_trees(count: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = island_seed
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.22
	trunk.bottom_radius = 0.34
	trunk.height = 2.8
	trunk.radial_segments = 7
	var trunks: Array[Transform3D] = []
	var low: Array[Transform3D] = []
	var high: Array[Transform3D] = []
	for i in count:
		var p := random_ground_point(rng, 0.9)
		if Vector2(p.x, p.z).length() < 12.0:
			continue
		var s := rng.randf_range(0.8, 1.6)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s)
		trunks.append(Transform3D(b, p + Vector3.UP * 1.0 * s))
		low.append(Transform3D(b, p + Vector3.UP * 3.3 * s))
		high.append(Transform3D(b, p + Vector3.UP * 5.2 * s))
		_add_solid(trunk, trunks[-1], "wood")
	_multimesh(trunk, Color("6b4636"), trunks)
	_multimesh(_cone(1.9, 3.4), Color("2f7d68"), low, 0.3)
	_multimesh(_cone(1.35, 2.8), Color("4fa27a"), high, 0.3)


func _add_ruins() -> void:
	var col := CylinderMesh.new()
	col.top_radius = 0.65
	col.bottom_radius = 0.8
	col.height = 5.0
	col.radial_segments = 9
	var xfs: Array[Transform3D] = []
	for i in 8:
		var a := TAU * i / 8.0
		var x := cos(a) * 9.0
		var z := sin(a) * 9.0
		var tall := 3.0 + 3.5 * fmod(i * 0.37, 1.0)
		var xf := Transform3D(Basis.from_scale(Vector3(1, tall / 5.0, 1)), Vector3(x, height_at(x, z) + tall * 0.5 - 0.4, z))
		xfs.append(xf)
		_add_solid(col, xf, "stone")
	_multimesh(col, Color("a89c8c"), xfs, 0.15)
