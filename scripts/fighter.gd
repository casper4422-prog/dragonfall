extends CharacterBody3D
## Shared by the player and AI rivals: health, damage, death and shooting.

signal damaged(amount: float, attacker: Node)
signal died(attacker: Node)

const MAX_HEALTH := 100.0
const KILL_PLANE := -70.0

var health := MAX_HEALTH
var alive := true
var display_name := "Fighter"


func _init() -> void:
	add_to_group("fighters")


func eye_position() -> Vector3:
	return global_position + Vector3.UP * 1.6


func take_damage(amount: float, attacker: Node = null) -> void:
	if not alive:
		return
	health = maxf(health - amount, 0.0)
	damaged.emit(amount, attacker)
	if health == 0.0:
		alive = false
		remove_from_group("fighters")
		died.emit(attacker)


## Casts a bullet. Returns the physics hit (empty if it hit nothing) and deals damage.
func fire_ray(from: Vector3, dir: Vector3, damage: float, reach := 250.0) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * reach)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit and hit.collider.has_method("take_damage"):
		hit.collider.take_damage(damage, self)
	return hit


func check_fall() -> void:
	if global_position.y < KILL_PLANE:
		take_damage(MAX_HEALTH * 10.0)


## Draws a short-lived glowing line for a shot.
func spawn_tracer(from: Vector3, to: Vector3, color: Color) -> void:
	var length := from.distance_to(to)
	if length < 1.0:
		return
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.035, 0.035, length)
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
