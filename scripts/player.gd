extends "res://scripts/fighter.gd"
## First-person player: movement, camera, recoil and two starter guns.

const Gun := preload("res://scripts/gun.gd")

signal ammo_changed(ammo: int, reloading: bool)
signal hit_confirmed(killed: bool, head: bool)

const WALK := 6.5
const SPRINT := 10.0
const JUMP := 8.5
const ACCEL_GROUND := 12.0
const ACCEL_AIR := 3.0
const COYOTE := 0.12
const MOUSE_SENS := 0.0022

const FOV_HIP := 85.0

var guns: Array[Gun] = []
var gun: Gun              # the one in your hands
var ammo: int:
	get: return _ammo[gun.kind]
	set(v): _ammo[gun.kind] = v
var mag: int:
	get: return gun.spec.mag
var reloading := false
var aiming := false
var controls_enabled := true
var cursor_free := false  # mouse released with Escape: the game ignores the controls

var camera := Camera3D.new()

var _pitch := 0.0
var _ammo := {}
var _view := Spring.new(95.0, 13.0)    # recoil on the camera (up, sideways, tilt), springs back
var _shake := Spring.new(420.0, 16.0)  # short rattle from shots and hits taken
var _zoom := Spring.new(200.0, 20.0)   # field of view punch
var _bloom := 0.0                      # aim gets worse while you spam
var _streak := 0                       # shots in a row, for the recoil pattern
var _since_shot := 9.0
var _sway := Vector2.ZERO
var _bob := 0.0
var _stride := 0.0
var _fall_speed := 0.0
var _air_time := 0.0
var _cooldown: float:      # each gun keeps its own, so switching cannot skip a wait
	get: return gun.cooldown
	set(v): gun.cooldown = v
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
	for kind in ["pistol", "rifle"]:
		var g := Gun.new()
		camera.add_child(g)
		g.setup(kind)
		g.put_away()
		guns.append(g)
		_ammo[kind] = g.spec.mag
	gun = guns[0]
	gun.draw()
	was_hit.connect(_on_hit)


## Switches guns. Cancels a reload, like putting the magazine back.
func equip(slot: int) -> void:
	if not can_act() or slot < 0 or slot >= guns.size() or guns[slot] == gun:
		return
	_drop_weapon_state()
	gun.put_away()
	gun = guns[slot]
	gun.draw()
	_cooldown = maxf(_cooldown, Gun.DRAW_TIME)
	_streak = 0
	ammo_changed.emit(ammo, reloading)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and can_control():
		var k := MOUSE_SENS * (camera.fov / FOV_HIP)
		rotate_y(-event.relative.x * k)
		_pitch = clampf(_pitch - event.relative.y * k, -1.5, 1.5)
		_sway += event.relative * 0.00012
	elif can_control():
		if event.is_action_pressed("gun_1"):
			equip(0)
		elif event.is_action_pressed("gun_2"):
			equip(1)
		elif event.is_action_pressed("gun_next"):
			equip((guns.find(gun) + 1) % guns.size())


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
	if gun:
		gun.cancel()


## Camera kick and a grunt-free thud when you are shot.
func _on_hit(_point: Vector3, dir: Vector3, _head: bool) -> void:
	var side := global_basis.inverse() * dir
	_view.kick(Vector3(0.25, 0.0, -side.x * 0.9))
	_shake.kick(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.45)
	Sfx.here(self, "hit_body", -4.0)


func _physics_process(delta: float) -> void:
	_air_time = 0.0 if is_on_floor() else _air_time + delta
	if not is_on_floor():
		velocity.y -= get_gravity().length() * delta
	var wish := Vector3.ZERO
	if can_control():
		var input := Input.get_vector("left", "right", "forward", "back")
		wish = basis * Vector3(input.x, 0, input.y)
		var sprinting := Input.is_action_pressed("sprint") and input.y < 0.0 and not aiming and not reloading
		wish *= SPRINT if sprinting else (WALK * 0.6 if aiming else WALK)
		if Input.is_action_just_pressed("jump") and _air_time < COYOTE:
			velocity.y = JUMP
			_air_time = COYOTE
	var rate := ACCEL_GROUND if is_on_floor() else ACCEL_AIR
	var flat := Vector3(velocity.x, 0, velocity.z).lerp(wish, 1.0 - exp(-rate * delta))
	velocity = Vector3(flat.x, velocity.y, flat.z)
	_fall_speed = -velocity.y
	var was_up := not is_on_floor()
	move_and_slide()
	if was_up and is_on_floor() and _fall_speed > 4.0:
		_shake.kick(Vector3(-minf(_fall_speed, 20.0) * 0.05, 0, 0))
		Sfx.here(self, "step", -4.0)
	_step_sounds(delta)
	check_fall()

	_cooldown -= delta
	_since_shot += delta
	_bloom = move_toward(_bloom, 0.0, delta * 0.055)
	if _since_shot > gun.spec.gap + 0.28:
		_streak = 0
	if reloading:
		_reload_left -= delta
		if _reload_left <= 0.0:
			ammo = mag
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


func _step_sounds(delta: float) -> void:
	if not is_on_floor():
		return
	var speed := Vector2(velocity.x, velocity.z).length()
	_stride += speed * delta
	if _stride > (2.9 if speed > WALK + 1.0 else 2.2):
		_stride = 0.0
		Sfx.here(self, "step", -14.0 if aiming else -9.0, 0.1)


func _process(delta: float) -> void:
	var kick := _view.step(delta)
	var rattle := _shake.step(delta)
	_sway = _sway.lerp(Vector2.ZERO, 1.0 - exp(-10.0 * delta)).limit_length(0.04)
	camera.rotation = Vector3(clampf(_pitch + kick.x + rattle.x * 0.1, -1.55, 1.55), kick.y + rattle.y * 0.1, kick.z + rattle.z * 0.1)
	var zoom := smoothstep(0.0, 1.0, gun.aim_amount)
	camera.fov = lerpf(FOV_HIP, gun.spec.fov, zoom) + _zoom.step(delta).x * lerpf(1.0, 0.25, zoom)
	var speed := Vector2(velocity.x, velocity.z).length()
	if is_on_floor():
		_bob += speed * delta * 1.5
	var bob := Vector3(sin(_bob) * 0.012, -absf(cos(_bob)) * 0.014, 0) * clampf(speed / WALK, 0, 1.4)
	gun.animate(delta, aiming, bob, _sway)
	gun.visible = not scoped()


## Looking through the scope: the gun is hidden and the HUD draws the glass.
func scoped() -> bool:
	return gun.spec.scope and gun.aim_amount > 0.92


## Current aim error in radians. The crosshair shows this.
func spread() -> float:
	var speed := Vector2(velocity.x, velocity.z).length()
	var base := lerpf(gun.spec.spread_hip, gun.spec.spread_aim, gun.aim_amount)
	return base + speed * lerpf(0.0014, 0.0006, gun.aim_amount) + _bloom * lerpf(1.0, 0.5, gun.aim_amount) + (0.02 if not is_on_floor() and _air_time > 0.1 else 0.0)


## Forgets recoil and bloom. Tests use it to make each shot the same.
func settle() -> void:
	_cooldown = 0.0
	_bloom = 0.0
	_streak = 0
	_view.reset()
	_shake.reset()
	gun.settle()
	camera.rotation = Vector3(_pitch, 0, 0)


func shoot() -> void:
	if _cooldown > 0.0 or reloading or not can_act():
		return
	_wait_for_release = true  # both starter guns fire once per click
	if ammo <= 0:
		gun.dry()
		_cooldown = 0.25
		reload()
		return
	ammo -= 1
	_cooldown = gun.spec.gap
	var off := spread()
	var aim := -camera.global_basis.z
	aim += camera.global_basis.x * _rng.randfn(0, off) + camera.global_basis.y * _rng.randfn(0, off)
	aim = aim.normalized()
	var from := gun.muzzle.global_position
	var hit := fire_gun(camera.global_position, aim, from, gun.spec.damage, gun.spec.head)
	var end: Vector3 = hit.position if hit else camera.global_position + aim * 200.0
	if not scoped():
		spawn_tracer(from, end, Color("ffe2a0"))
	if hit and hit.collider.has_method("take_damage"):
		var killed: bool = not hit.collider.alive
		hit_confirmed.emit(killed, hit.head)
		Sfx.here(self, "hit_head" if hit.head or killed else "hit_body", -1.0 if killed else -5.0)
	_recoil()
	gun.fire(ammo)
	ammo_changed.emit(ammo, reloading)


## The view jumps up and a little sideways. Most of it springs back, the rest is yours to pull down.
func _recoil() -> void:
	var k := 1.0 if aiming else 1.25
	var up: float = gun.spec.climb * k
	var side: float = gun.spec.side * k * Gun.PATTERN[_streak % Gun.PATTERN.size()]
	_pitch = clampf(_pitch + up * gun.spec.stays, -1.5, 1.5)
	rotate_y(-side * gun.spec.stays)
	# A spring pushed at speed v swings out to about v / 16 with these settings.
	_view.kick(Vector3(up, -side, -side * 0.8) * 16.0)
	_shake.kick(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1.5, 1.5)) * gun.spec.shake)
	_zoom.kick(Vector3(gun.spec.shake * 55.0, 0, 0))
	_bloom = minf(_bloom + gun.spec.bloom, 0.05)
	_streak += 1
	_since_shot = 0.0


func reload() -> void:
	if reloading or ammo == mag or not can_act():
		return
	reloading = true
	aiming = false
	_reload_left = gun.reload(ammo == 0)
	ammo_changed.emit(ammo, reloading)
