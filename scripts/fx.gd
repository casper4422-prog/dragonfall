extends RefCounted
## Short-lived effects in the world: bullet impacts, holes and spent shells.

const Sfx := preload("res://scripts/sfx.gd")

const MAX_HOLES := 80
const LOOK := {
	# color of the dust, pieces thrown, sound
	"dirt": [Color(0.36, 0.27, 0.18), 12, "hit_dirt"],
	"stone": [Color(0.62, 0.58, 0.52), 14, "hit_stone"],
	"wood": [Color(0.45, 0.31, 0.19), 10, "hit_dirt"],
	"body": [Color(0.28, 0.02, 0.02), 10, "hit_body"],
}

static var _soft: GradientTexture2D
static var _holes: Array[Node] = []


static func soft_dot() -> Texture2D:
	if not _soft:
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.5))
		_soft = GradientTexture2D.new()
		_soft.gradient = g
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(0.5, 0.5)
		_soft.fill_to = Vector2(0.5, 0.0)
		_soft.width = 64
		_soft.height = 64
	return _soft


static func clear() -> void:
	_soft = null
	_holes.clear()


## What a bullet hit. Scenery marks its shapes with a "surface" label.
static func surface_of(hit: Dictionary) -> String:
	var body: Object = hit.collider
	if body.has_method("take_damage"):
		return "body"
	if body is CollisionObject3D:
		var part: Object = body.shape_owner_get_owner(body.shape_find_owner(hit.shape))
		if part and part.has_meta("surface"):
			return part.get_meta("surface")
	return "dirt"


static func impact(parent: Node, hit: Dictionary) -> void:
	var kind := surface_of(hit)
	var look: Array = LOOK[kind]
	var n: Vector3 = hit.normal if hit.normal.length() > 0.5 else Vector3.UP
	var puff := _burst(parent, hit.position, n, 9, 0.55)
	puff.initial_velocity_min = 0.6
	puff.initial_velocity_max = 3.2
	puff.damping_min = 4.0
	puff.damping_max = 6.0
	puff.gravity = Vector3(0, 0.4 if kind != "body" else -3.0, 0)
	puff.scale_amount_min = 0.12 if kind != "body" else 0.06
	puff.scale_amount_max = 0.42 if kind != "body" else 0.2
	paint(puff, look[0], 0.5 if kind != "body" else 0.75, true)
	var bits := _burst(parent, hit.position, n, look[1], 0.7)
	bits.initial_velocity_min = 2.0
	bits.initial_velocity_max = 6.5
	bits.gravity = Vector3(0, -14, 0)
	bits.scale_amount_min = 0.012
	bits.scale_amount_max = 0.035
	paint(bits, look[0].darkened(0.35), 1.0, false)
	if kind != "body":
		_hole(parent, hit.position, n)
	Sfx.at(parent, look[2], hit.position, 0.0, 5.0)


static func _burst(parent: Node, pos: Vector3, n: Vector3, amount: int, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = life
	p.direction = n
	p.spread = 38.0
	p.finished.connect(p.queue_free)
	parent.add_child(p)
	p.global_position = pos + n * 0.02
	p.emitting = true
	return p


static func paint(p: CPUParticles3D, color: Color, alpha: float, grows: bool) -> void:
	var quad := QuadMesh.new()
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = soft_dot()
	mat.roughness = 1.0
	quad.material = mat
	p.mesh = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.color = color
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, alpha))
	fade.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = fade
	if grows:
		var c := Curve.new()
		c.add_point(Vector2(0, 0.35))
		c.add_point(Vector2(1, 1.0))
		p.scale_amount_curve = c


static func _hole(parent: Node, pos: Vector3, n: Vector3) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * randf_range(0.07, 0.1)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = soft_dot()
	mat.albedo_color = Color(0.03, 0.025, 0.02, 1.0)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 1.0
	quad.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var up := Vector3.UP if absf(n.y) < 0.95 else Vector3.RIGHT
	mi.look_at_from_position(pos + n * 0.006, pos - n, up)
	_holes.append(mi)
	_holes = _holes.filter(func(h): return is_instance_valid(h))
	if _holes.size() > MAX_HOLES:
		_holes.pop_front().queue_free()


## Throws a spent shell that bounces and rings once.
static func shell(parent: Node, xf: Transform3D, push: Vector3, size: Vector2) -> void:
	var b := RigidBody3D.new()
	b.collision_layer = 0  # shells must never stop a bullet
	b.mass = 0.02
	b.contact_monitor = true
	b.max_contacts_reported = 1
	var mesh := CylinderMesh.new()
	mesh.top_radius = size.x * 0.5
	mesh.bottom_radius = size.x * 0.5
	mesh.height = size.y
	mesh.radial_segments = 16
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.52, 0.22)
	mat.metallic = 1.0
	mat.roughness = 0.3
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.rotation.x = PI / 2.0
	b.add_child(mi)
	var cs := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.015
	cs.shape = ball
	b.add_child(cs)
	parent.add_child(b)
	b.global_transform = xf.orthonormalized()
	b.linear_velocity = push
	b.angular_velocity = Vector3(randf_range(-20, 20), randf_range(-20, 20), randf_range(-20, 20))
	b.body_entered.connect(func(_x): Sfx.at(parent, "casing", b.global_position, -12.0, 2.0), CONNECT_ONE_SHOT)
	b.get_tree().create_timer(5.0, false).timeout.connect(b.queue_free)
