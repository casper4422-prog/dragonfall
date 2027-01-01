extends StaticBody3D
## A floating island generated from a seed: walkable top, rocky underside, trees and ruins.

var rings_count := 64
var segments := 180

const Grass := preload("res://shaders/grass.gdshader")

var radius := 62.0
var island_seed := 7
var solid := true  # false = scenery only, no collision
var clearing := 12.0  # no trees this close to the middle
var ruins := true
var grass_tufts := 42000

var _noise := FastNoiseLite.new()
var _tris := PackedVector3Array()
var _cols := PackedColorArray()
var _tops := PackedByteArray()  # 1 = walkable top, 0 = rock, so the cliff edge stays crisp


func _ready() -> void:
	if not solid:
		rings_count = 30
		segments = 84
	_noise.seed = island_seed
	_noise.frequency = 0.022
	_noise.fractal_octaves = 3
	_build_ground()
	if solid:
		_add_trees(90)
		_add_grass()
		if ruins:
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


func _top(ring: int, seg: int) -> Vector3:
	var a := TAU * seg / segments
	var r := edge_at(a) * ring / rings_count
	return Vector3(cos(a) * r, height_at(cos(a) * r, sin(a) * r), sin(a) * r)


func _bottom(ring: int, seg: int) -> Vector3:
	var p := _top(ring, seg)
	var inward := 1.0 - float(ring) / rings_count
	var lumps := absf(_noise.get_noise_2d(p.x * 3.0 + 900.0, p.z * 3.0)) * 20.0
	p.y -= pow(inward, 0.8) * radius * 0.75 + lumps * minf(inward * 6.0, 1.0)
	return p


## Adds one flat triangle, flipping it if it faces away from `facing`.
func _tri(a: Vector3, b: Vector3, c: Vector3, facing: Vector3) -> void:
	if (a - c).cross(a - b).dot(facing) < 0.0:
		var t := b
		b = c
		c = t
	_tris.append_array([a, b, c])
	for i in 3:
		_cols.append(_grass(_tris[_tris.size() - 3 + i]).darkened(0.22 if solid else 0.0) if facing.y > 0.0 else _rock(_tris[_tris.size() - 3 + i]))
	_tops.append(1 if facing.y > 0.0 else 0)


func _grass(p: Vector3) -> Color:
	var shade := 0.5 + 0.5 * _noise.get_noise_2d(p.x * 3.0, p.z * 3.0 + 50.0)
	var c := Color("3c7a3e").lerp(Color("8fa544"), shade)
	var out := Vector2(p.x, p.z).length() / edge_at(atan2(p.z, p.x))
	return c.lerp(Color("c9a46b"), smoothstep(0.92, 0.97, out))


func _rock(p: Vector3) -> Color:
	var deep := clampf((height_at(p.x, p.z) - p.y) / (radius * 0.8), 0.0, 1.0)
	var band := 0.06 * sin(p.y * 1.3 + _noise.get_noise_2d(p.x, p.z) * 8.0)
	return Color("9a7a68").lerp(Color("4a3f5c"), deep).lightened(0.06 + band)


func _build_ground() -> void:
	for ring in rings_count:
		for seg in segments:
			var a := _top(ring, seg)
			var b := _top(ring + 1, seg)
			var c := _top(ring + 1, (seg + 1) % segments)
			var d := _top(ring, (seg + 1) % segments)
			_tri(a, b, c, Vector3.UP)
			if ring > 0:
				_tri(a, c, d, Vector3.UP)
			var e := _bottom(ring, seg)
			var f := _bottom(ring + 1, seg)
			var g := _bottom(ring + 1, (seg + 1) % segments)
			var h := _bottom(ring, (seg + 1) % segments)
			_tri(e, f, g, Vector3.DOWN)
			if ring > 0:
				_tri(e, g, h, Vector3.DOWN)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in _tris.size():
		st.set_smooth_group(_tops[i / 3])
		st.set_color(_cols[i])
		st.add_vertex(_tris[i])
	st.generate_normals()
	st.index()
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
		_add_shape(shape, Transform3D.IDENTITY)


func _add_shape(shape: Shape3D, xf: Transform3D) -> void:
	var cs := CollisionShape3D.new()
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
	m.radial_segments = 24
	m.rings = 1
	return m


func _add_trees(count: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = island_seed
	var trunks: Array[Transform3D] = []
	var low: Array[Transform3D] = []
	var high: Array[Transform3D] = []
	for i in count:
		var p := random_ground_point(rng, 0.9)
		if Vector2(p.x, p.z).length() < clearing:
			continue
		var s := rng.randf_range(0.8, 1.6)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s)
		trunks.append(Transform3D(b, p + Vector3.UP * 1.0 * s))
		low.append(Transform3D(b, p + Vector3.UP * 3.3 * s))
		high.append(Transform3D(b, p + Vector3.UP * 5.2 * s))
		var shape := CylinderShape3D.new()
		shape.radius = 0.35 * s
		shape.height = 4.0 * s
		_add_shape(shape, Transform3D(Basis.IDENTITY, p + Vector3.UP * 1.5 * s))
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.22
	trunk.bottom_radius = 0.34
	trunk.height = 2.8
	trunk.radial_segments = 14
	_multimesh(trunk, Color("6b4636"), trunks)
	_multimesh(_cone(1.9, 3.4), Color("2f7d68"), low, 0.3)
	_multimesh(_cone(1.35, 2.8), Color("4fa27a"), high, 0.3)


func _add_grass() -> void:
	# One tuft is seven curved blades. Every tuft shares it and takes its color from the ground.
	var rng := RandomNumberGenerator.new()
	rng.seed = island_seed + 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in 7:
		var root := Vector3(rng.randf_range(-0.22, 0.22), -0.05, rng.randf_range(-0.22, 0.22))
		var side := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * 0.028
		var lean := Vector3(rng.randf_range(-0.16, 0.16), 0, rng.randf_range(-0.16, 0.16))
		var tall := rng.randf_range(0.26, 0.5)
		var mid := root + Vector3.UP * tall * 0.55 + lean * 0.35
		var tip := root + Vector3.UP * tall + lean
		for c in [[root - side, 0.0], [root + side, 0.0], [mid + side * 0.8, 0.55],
				[root - side, 0.0], [mid + side * 0.8, 0.55], [mid - side * 0.8, 0.55],
				[mid - side * 0.8, 0.55], [mid + side * 0.8, 0.55], [tip, 1.0]]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(0, c[1]))
			st.add_vertex(c[0])
	var mat := ShaderMaterial.new()
	mat.shader = Grass
	st.set_material(mat)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = st.commit()
	mm.instance_count = grass_tufts
	for i in grass_tufts:
		var p := random_ground_point(rng, 0.93)
		var s := rng.randf_range(0.7, 1.35)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), p))
		mm.set_instance_color(i, _grass(p).lightened(rng.randf() * 0.08))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _add_ruins() -> void:
	var xfs: Array[Transform3D] = []
	for i in 8:
		var a := TAU * i / 8.0
		var x := cos(a) * 9.0
		var z := sin(a) * 9.0
		var tall := 3.0 + 3.5 * fmod(i * 0.37, 1.0)
		var xf := Transform3D(Basis.from_scale(Vector3(1, tall / 5.0, 1)), Vector3(x, height_at(x, z) + tall * 0.5 - 0.4, z))
		xfs.append(xf)
		var shape := CylinderShape3D.new()
		shape.radius = 0.75
		shape.height = tall
		_add_shape(shape, Transform3D(Basis.IDENTITY, xf.origin))
	var col := CylinderMesh.new()
	col.top_radius = 0.65
	col.bottom_radius = 0.8
	col.height = 5.0
	col.radial_segments = 24
	_multimesh(col, Color("a89c8c"), xfs, 0.15)
