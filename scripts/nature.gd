extends RefCounted
## Loads plants, rocks and fort pieces once and hands out their meshes.

const FoliageShader := preload("res://scripts/foliage.gdshader")

## How far each plant bends in the wind (meters), and the height where it bends fully.
const SWAY := {"tree": [0.10, 6.0], "grass": [0.05, 0.3], "fern": [0.05, 0.5], "shrub": [0.05, 0.8]}

static var _cache := {}


static func clear() -> void:
	_cache.clear()


## Every mesh in a file, by node name. Leaf materials are swapped for the wind shader.
static func meshes(path: String) -> Dictionary:
	if _cache.has(path):
		return _cache[path]
	var out := {}
	var scene: Node = load("res://art/%s.gltf" % path).instantiate()
	for n in scene.find_children("*", "MeshInstance3D", true, false):
		for i in n.mesh.get_surface_count():
			var mat := n.mesh.surface_get_material(i) as BaseMaterial3D
			if mat and mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				n.mesh.surface_set_material(i, _leaves(mat, path))
		out[String(n.name)] = n.mesh
	scene.free()
	_cache[path] = out
	return out


## The one mesh in a single-piece file.
static func mesh(path: String) -> Mesh:
	return meshes(path).values()[0]


static func _leaves(from: BaseMaterial3D, path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FoliageShader
	m.set_shader_parameter("albedo_tex", from.albedo_texture)
	m.set_shader_parameter("normal_tex", from.normal_texture)
	for key in SWAY:
		if path.contains(key):
			m.set_shader_parameter("sway", SWAY[key][0])
			m.set_shader_parameter("sway_height", SWAY[key][1])
			if key == "grass":
				m.set_shader_parameter("flat_up", 0.85)
				m.set_shader_parameter("tint", Color(1.25, 1.2, 0.95))
			break
	return m


## The triangles you can bump into: everything except leaves. Scale is baked in.
static func hard_faces(from: Mesh, scale: Vector3) -> PackedVector3Array:
	var faces := PackedVector3Array()
	for i in from.get_surface_count():
		if from.surface_get_material(i) is ShaderMaterial:
			continue
		var a := from.surface_get_arrays(i)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for k in a[Mesh.ARRAY_INDEX]:
			faces.append(v[k] * scale)
	return faces


## How far a tree's low branches reach from its trunk.
static func low_reach(path: String, part: String, scale: float) -> float:
	var key := "reach %s %s %.3f" % [path, part, scale]
	if not _cache.has(key):
		var far := 0.0
		for v in hard_faces(meshes(path)[part], Vector3.ONE * scale):
			if v.y < 5.0:  # uphill of the tree, your head is level with higher branches
				far = maxf(far, Vector2(v.x, v.z).length())
		_cache[key] = far
	return _cache[key]


## A solid shape for a mesh. Same mesh and scale give the same shape, so copies are cheap.
static func shape(path: String, part: String, scale: float) -> ConcavePolygonShape3D:
	var key := "shape %s %s %.3f" % [path, part, scale]
	if not _cache.has(key):
		var s := ConcavePolygonShape3D.new()
		s.backface_collision = true
		s.set_faces(hard_faces(meshes(path)[part], Vector3.ONE * scale))
		_cache[key] = s
	return _cache[key]
