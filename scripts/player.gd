extends "res://scripts/fighter.gd"
## First-person player: movement, camera and the starter rifle.

signal ammo_changed(ammo: int, reloading: bool)
signal hit_confirmed(killed: bool)

const WALK := 6.5
const SPRINT := 10.0
const JUMP := 8.5
const ACCEL_GROUND := 12.0
const ACCEL_AIR := 3.0
const COYOTE := 0.12
const MOUSE_SENS := 0.0022

const MAG := 30
const FIRE_GAP := 0.095
const DAMAGE := 20.0
const RELOAD_TIME := 1.5
const FOV_HIP := 85.0
const FOV_AIM := 58.0

var ammo := MAG
var reloading := false
var aiming := false
var controls_enabled := true
var cursor_free := false  # mouse released with Escape: the game ignores the controls

var camera := Camera3D.new()
var gun := Node3D.new()
var muzzle := OmniLight3D.new()

var _pitch := 0.0
var _recoil := Vector2.ZERO      # x = sideways, y = up, in radians, springs back to zero
var _kick := 0.0                 # gun pushed back after a shot
var _sway := Vector2.ZERO
var _bob := 0.0
var _air_time := 0.0
var _cooldown := 0.0
var _reload_left := 0.0
var _wait_for_release := false  # the click that grabs the mouse must not fire
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	display_name = "You"
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	floor_snap_length = 0.4
	camera.position.y = 1.62
	camera.fov = FOV_HIP
	camera.near = 0.03
	camera.far = 900.0
	add_child(camera)
	camera.make_current()
	_build_gun()


func _build_gun() -> void:
	camera.add_child(gun)
	gun.scale = Vector3.ONE * 0.72
	var parts := [
		[Vector3(0.07, 0.11, 0.5), Vector3(0, 0, 0), "39424e"],
		[Vector3(0.045, 0.045, 0.42), Vector3(0, 0.02, -0.42), "20262e"],
		[Vector3(0.06, 0.2, 0.09), Vector3(0, -0.14, -0.06), "20262e"],
		[Vector3(0.05, 0.14, 0.07), Vector3(0, -0.11, 0.16), "7a4f33"],
		[Vector3(0.06, 0.1, 0.24), Vector3(0, -0.02, 0.35), "7a4f33"],
		[Vector3(0.02, 0.05, 0.02), Vector3(0, 0.08, -0.55), "20262e"],
		[Vector3(0.074, 0.02, 0.3), Vector3(0, 0.02, -0.05), "6fe3ff"],
	]
	for p in parts:
		var mesh := BoxMesh.new()
		mesh.size = p[0]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(p[2])
		mat.metallic = 0.3
		mat.roughness = 0.45
		if p[2] == "6fe3ff":
			mat.emission_enabled = true
			mat.emission = Color(p[2])
			mat.emission_energy_multiplier = 1.5
		mesh.material = mat
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.position = p[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gun.add_child(mi)
	muzzle.position = Vector3(0, 0.02, -0.7)
	muzzle.light_color = Color("ffc46b")
	muzzle.omni_range = 7.0
	muzzle.light_energy = 0.0
	gun.add_child(muzzle)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and can_control():
		var k := MOUSE_SENS * (camera.fov / FOV_HIP)
		rotate_y(-event.relative.x * k)
		_pitch = clampf(_pitch - event.relative.y * k, -1.5, 1.5)
		_sway += event.relative * 0.00012


func can_control() -> bool:
	return can_act() and controls_enabled and not cursor_free


func set_cursor_free(free: bool) -> void:
	cursor_free = free
	if free:
		aiming = false
	else:
		_wait_for_release = true


func stand_down() -> void:
	super()
	_drop_weapon_state()


func take_damage(amount: float, attacker: Node = null) -> void:
	super(amount, attacker)
	if not alive:
		_drop_weapon_state()


func _drop_weapon_state() -> void:
	aiming = false
	reloading = false
	_reload_left = 0.0


func _physics_process(delta: float) -> void:
	_air_time = 0.0 if is_on_floor() else _air_time + delta
	if not is_on_floor():
		velocity.y -= get_gravity().length() * delta
	var wish := Vector3.ZERO
	if can_control():
		var input := Input.get_vector("left", "right", "forward", "back")
		wish = basis * Vector3(input.x, 0, input.y)
		var sprinting := Input.is_action_pressed("sprint") and input.y < 0.0 and not aiming
		wish *= SPRINT if sprinting else (WALK * 0.6 if aiming else WALK)
		if Input.is_action_just_pressed("jump") and _air_time < COYOTE:
			velocity.y = JUMP
			_air_time = COYOTE
	var rate := ACCEL_GROUND if is_on_floor() else ACCEL_AIR
	var flat := Vector3(velocity.x, 0, velocity.z).lerp(wish, 1.0 - exp(-rate * delta))
	velocity = Vector3(flat.x, velocity.y, flat.z)
	move_and_slide()
	check_fall()

	_cooldown -= delta
	if reloading:
		_reload_left -= delta
		if _reload_left <= 0.0:
			ammo = MAG
			reloading = false
			ammo_changed.emit(ammo, reloading)
	if not Input.is_action_pressed("fire"):
		_wait_for_release = false
	if can_control():
		aiming = Input.is_action_pressed("aim") and not reloading
		if Input.is_action_just_pressed("reload"):
			reload()
		if Input.is_action_pressed("fire") and not _wait_for_release:
			shoot()


func _process(delta: float) -> void:
	_recoil = _recoil.lerp(Vector2.ZERO, 1.0 - exp(-9.0 * delta))
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-16.0 * delta))
	_sway = _sway.lerp(Vector2.ZERO, 1.0 - exp(-10.0 * delta)).limit_length(0.04)
	muzzle.light_energy = lerpf(muzzle.light_energy, 0.0, 1.0 - exp(-40.0 * delta))
	camera.rotation = Vector3(clampf(_pitch + _recoil.y, -1.55, 1.55), _recoil.x, 0)
	camera.fov = lerpf(camera.fov, FOV_AIM if aiming else FOV_HIP, 1.0 - exp(-14.0 * delta))
	var speed := Vector2(velocity.x, velocity.z).length()
	if is_on_floor():
		_bob += speed * delta * 1.5
	var bob := Vector3(sin(_bob) * 0.012, -absf(cos(_bob)) * 0.014, 0) * clampf(speed / WALK, 0, 1.4)
	var rest := Vector3(0, -0.105, -0.42) if aiming else Vector3(0.24, -0.23, -0.5)
	if aiming:
		bob *= 0.15
	var target := rest + bob + Vector3(-_sway.x, _sway.y, _kick)
	gun.position = gun.position.lerp(target, 1.0 - exp(-22.0 * delta))
	gun.rotation.x = lerpf(gun.rotation.x, -0.9 if reloading else _kick * 1.2, 1.0 - exp(-14.0 * delta))


func shoot() -> void:
	if _cooldown > 0.0 or reloading or not can_act():
		return
	if ammo <= 0:
		reload()
		return
	ammo -= 1
	_cooldown = FIRE_GAP
	var speed := Vector2(velocity.x, velocity.z).length()
	var spread := (0.002 if aiming else 0.014) + speed * 0.0012
	var aim := -camera.global_basis.z
	aim += camera.global_basis.x * _rng.randfn(0, spread) + camera.global_basis.y * _rng.randfn(0, spread)
	aim = aim.normalized()
	var hit := fire_gun(camera.global_position, aim, muzzle.global_position, DAMAGE)
	var end: Vector3 = hit.position if hit else camera.global_position + aim * 200.0
	spawn_tracer(muzzle.global_position, end, Color("ffe2a0"))
	if hit and hit.collider.has_method("take_damage"):
		hit_confirmed.emit(not hit.collider.alive)
	_recoil += Vector2(_rng.randf_range(-0.005, 0.005), 0.012 if aiming else 0.017)
	_kick = 0.07
	muzzle.light_energy = 6.0
	ammo_changed.emit(ammo, reloading)


func reload() -> void:
	if reloading or ammo == MAG or not can_act():
		return
	reloading = true
	_reload_left = RELOAD_TIME
	ammo_changed.emit(ammo, reloading)
