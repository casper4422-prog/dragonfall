extends CharacterBody3D
## Shared by the player and AI rivals: health, damage, death and shooting.

const Fx := preload("res://scripts/fx.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Spring := preload("res://scripts/spring.gd")

signal damaged(amount: float, attacker: Node)
signal died(attacker: Node)
signal was_hit(point: Vector3, dir: Vector3, head: bool)  # sent before the damage

const MAX_HEALTH := 100.0
const KILL_PLANE := -70.0
const HEAD_HEIGHT := 1.42  # a hit above this, from the feet, is a headshot

var health := MAX_HEALTH
var alive := true
var in_match := true  # false once the match is decided: no acting, no damage
var display_name := "Fighter"


func _init() -> void:
	add_to_group("fighters")


func eye_position() -> Vector3:
	return global_position + Vector3.UP * 1.6


func take_damage(amount: float, attacker: Node = null) -> void:
	if not alive or not in_match:
		return
	health = maxf(health - amount, 0.0)
	damaged.emit(amount, attacker)
	if health == 0.0:
		alive = false
		remove_from_group("fighters")
		collision_layer = 0  # bodies must not stop bullets or block anyone's view
		died.emit(attacker)


## A bullet landed. Returns true for a headshot.
func take_hit(amount: float, attacker: Node, point: Vector3, dir: Vector3, head_times := 1.0) -> bool:
	if not can_act():
		return false
	var head := to_local(point).y > HEAD_HEIGHT
	was_hit.emit(point, dir, head)
	take_damage(amount * (head_times if head else 1.0), attacker)
	return head


## The match is over for this fighter. Alive or dead, it freezes where it is, even in the air.
func stand_down() -> void:
	in_match = false
	velocity = Vector3.ZERO
	set_physics_process(false)


func can_act() -> bool:
	return alive and in_match


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q)


## Aims from the eye but fires from the barrel, so cover in front of the gun counts.
## Returns the one true impact (empty if nothing was hit) and deals damage there.
## The result also has "head": true for a headshot.
func fire_gun(eye: Vector3, dir: Vector3, barrel: Vector3, damage: float, head_times := 1.0, reach := 250.0) -> Dictionary:
	if not can_act():
		return {}
	# First: is the barrel itself poking through something?
	var hit := _ray(eye, barrel)
	if not hit:
		var seen := _ray(eye, eye + dir * reach)
		var aim: Vector3 = seen.position if seen else eye + dir * reach
		# Point blank, the target can be closer than the end of the barrel.
		if (aim - barrel).dot(dir) > 0.0:
			hit = _ray(barrel, aim + (aim - barrel).normalized() * 0.05)
		if not hit:
			hit = seen
	if hit:
		Fx.impact(get_parent(), hit)
		hit.head = hit.collider.has_method("take_hit") and hit.collider.take_hit(damage, self, hit.position, dir, head_times)
	return hit


## Casts a bullet. Returns the physics hit (empty if it hit nothing) and deals damage.
func fire_ray(from: Vector3, dir: Vector3, damage: float, reach := 250.0) -> Dictionary:
	if not can_act():
		return {}
	var hit := _ray(from, from + dir * reach)
	if hit and hit.collider.has_method("take_damage"):
		hit.collider.take_damage(damage, self)
	return hit


func check_fall() -> void:
	if global_position.y < KILL_PLANE:
		take_damage(MAX_HEALTH * 10.0)


## Draws a short-lived glowing line for a shot.
func spawn_tracer(from: Vector3, to: Vector3, color: Color) -> void:
	var length := from.distance_to(to)
	if length < 3.0:
		return
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.018, 0.018, length)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 3.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(mi)
	var up := Vector3.UP if absf((to - from).normalized().y) < 0.99 else Vector3.RIGHT
	mi.look_at_from_position((from + to) * 0.5, to, up)
	var tw := mi.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.09)
	tw.tween_callback(mi.queue_free)
