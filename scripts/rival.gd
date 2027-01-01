extends "res://scripts/fighter.gd"
## AI rival: wanders, hunts whoever it can see (player or other rivals), strafes and shoots.

const SPEED := 5.5
const SIGHT := 48.0
const DAMAGE := 7.0
const BARREL := Vector3(0.3, 1.15, -0.85)  # end of the gun, from the feet
const PICK_FIGHT := 0.012  # chance per look to start on another rival, so matches last

const Rival := preload("res://scripts/rival.gd")

var island: Node3D
var rng := RandomNumberGenerator.new()
var target: Node3D

var _goal := Vector3.ZERO
var _think := 0.0
var _shot := 1.5
var _strafe := 1.0
var _body: Node3D
var _flinch := Spring.new(140.0, 11.0)  # body rocks when shot
var _stagger := 0.0                    # slowed and off balance for this long
var _last_dir := Vector3.FORWARD        # which way the last bullet pushed


func _ready() -> void:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	_build_body()
	was_hit.connect(_on_hit)
	_goal = global_position
	_think = rng.randf() * 0.4


func _part(mesh: PrimitiveMesh, pos: Vector3, color: Color) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.8
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	_body.add_child(mi)


func _build_body() -> void:
	_body = Node3D.new()
	add_child(_body)
	var coat := Color.from_hsv(rng.randf(), 0.62, 0.8)
	var torso := CapsuleMesh.new()
	torso.radius = 0.38
	torso.height = 1.25
	_part(torso, Vector3(0, 0.85, 0), coat)
	var head := SphereMesh.new()
	head.radius = 0.25
	head.height = 0.5
	_part(head, Vector3(0, 1.62, 0), Color("e0ac86"))
	var hood := CylinderMesh.new()
	hood.top_radius = 0.02
	hood.bottom_radius = 0.34
	hood.height = 0.42
	_part(hood, Vector3(0, 1.86, 0.03), coat.darkened(0.3))
	var weapon := BoxMesh.new()
	weapon.size = Vector3(0.09, 0.13, 0.85)
	_part(weapon, Vector3(0.3, 1.15, -0.4), Color("2b3038"))


func _physics_process(delta: float) -> void:
	if not can_act():
		return
	if not is_on_floor():
		velocity.y -= get_gravity().length() * delta
	_think -= delta
	if _think <= 0.0:
		_think = rng.randf_range(0.3, 0.6)
		_decide()
	if target and (not is_instance_valid(target) or not target.alive):
		target = null

	var wish := Vector3.ZERO
	if target:
		var to := target.global_position - global_position
		to.y = 0
		var dist := to.length()
		var dir := to.normalized()
		wish = dir.cross(Vector3.UP) * _strafe * 0.7
		if dist > 24.0:
			wish += dir
		elif dist < 9.0:
			wish -= dir
		_face(dir, delta)
		_shot -= delta
		if _shot <= 0.0:
			_shot = rng.randf_range(0.25, 0.9)
			_shoot()
			if not can_act():
				return  # that shot ended the match
	else:
		var to := _goal - global_position
		to.y = 0
		if to.length() > 1.5:
			wish = to.normalized()
			_face(wish, delta)
	_stagger = maxf(_stagger - delta, 0.0)
	wish = wish.limit_length(1.0) * SPEED * (0.35 if _stagger > 0.0 else 1.0)
	if island and not _safe(global_position + wish * 0.5):
		var back := island.global_position - global_position
		back.y = 0
		wish = back.normalized() * SPEED
		_strafe *= -1.0
	velocity.x = lerpf(velocity.x, wish.x, 1.0 - exp(-8.0 * delta))
	velocity.z = lerpf(velocity.z, wish.z, 1.0 - exp(-8.0 * delta))
	move_and_slide()
	check_fall()


## Rocks the body away from the bullet, slows it down and spoils its next shot.
func _on_hit(_point: Vector3, dir: Vector3, head: bool) -> void:
	_last_dir = dir
	var push := global_basis.inverse() * dir
	_flinch.kick(Vector3(push.z, 0, -push.x) * (6.5 if head else 4.0))
	_stagger = 0.3
	_shot = maxf(_shot, 0.3)


func _process(delta: float) -> void:
	if alive:
		_body.rotation = _flinch.step(delta)


func _face(dir: Vector3, delta: float) -> void:
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-9.0 * delta))


func _safe(p: Vector3) -> bool:
	var l := island.to_local(p)
	return Vector2(l.x, l.z).length() < island.edge_at(atan2(l.z, l.x)) - 3.0


func _decide() -> void:
	var old := target
	target = null
	var best := SIGHT
	for f in get_tree().get_nodes_in_group("fighters"):
		if f == self:
			continue
		if f is Rival and f != old and rng.randf() > PICK_FIGHT:
			continue
		var d := global_position.distance_to(f.global_position)
		if d < best and can_see(f):
			best = d
			target = f
	if rng.randf() < 0.25:
		_strafe *= -1.0
	var arrived := not target and global_position.distance_to(_goal) < 3.0
	if island and (arrived or rng.randf() < 0.04):
		_goal = island.to_global(island.random_ground_point(rng))


func can_see(f: Node3D) -> bool:
	var hit := _ray(eye_position(), f.eye_position() - Vector3.UP * 0.4)
	return hit and hit.collider == f


func _shoot() -> void:
	if not can_act():
		return
	var from := eye_position() - Vector3.UP * 0.3
	var aim: Vector3 = (target.eye_position() - Vector3.UP * 0.5 - from).normalized()
	var miss := 0.045
	aim = (aim + Vector3(rng.randfn(0, miss), rng.randfn(0, miss * 0.6), rng.randfn(0, miss))).normalized()
	var hit := fire_gun(from, aim, to_global(BARREL), DAMAGE)
	var end: Vector3 = hit.position if hit else from + aim * 80.0
	Sfx.at(get_parent(), "rival_shot", to_global(BARREL), 2.0, 14.0)
	spawn_tracer(to_global(BARREL), end, Color("ff8a5c"))


func take_damage(amount: float, attacker: Node = null) -> void:
	super(amount, attacker)
	if alive and attacker is Node3D and attacker != self:
		target = attacker
		_think = 0.8
	elif not alive:
		collision_mask = 0
		_fall()


## Knocked down in the direction of the killing shot, with a small bounce.
func _fall() -> void:
	var push := global_basis.inverse() * Vector3(_last_dir.x, 0, _last_dir.z)
	push = push.normalized() if push.length() > 0.1 else Vector3.BACK
	var axis := Vector3.UP.cross(push).normalized()
	var start := _body.quaternion
	var tw := create_tween()
	tw.tween_method(func(a: float): _body.quaternion = Quaternion(axis, a) * start, 0.0, PI * 0.5, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_body, "position", push * 0.7 + Vector3.UP * 0.3, 0.42).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): Sfx.at(get_parent(), "hit_dirt", global_position, 2.0, 6.0))
	tw.tween_method(func(a: float): _body.quaternion = Quaternion(axis, a) * start, PI * 0.5, PI * 0.5 - 0.09, 0.09)
	tw.tween_method(func(a: float): _body.quaternion = Quaternion(axis, a) * start, PI * 0.5 - 0.09, PI * 0.5, 0.1)
	tw.tween_interval(3.0)
	tw.tween_callback(queue_free)
