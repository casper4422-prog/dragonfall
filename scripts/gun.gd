extends Node3D
## The gun in your hands: its numbers, and how it kicks, cycles, flashes and reloads.
## The player script decides when it fires. This shows it.

const Spring := preload("res://scripts/spring.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Fx := preload("res://scripts/fx.gd")

## Tune feel here. Angles are radians, distances meters, times seconds.
const SPECS := {
	"pistol": {
		"label": "Service pistol", "model": "service_pistol", "shot": "pistol_shot",
		"damage": 30.0, "head": 2.2, "mag": 8, "gap": 0.14, "reload": 1.55, "reload_empty": 1.9,
		"spread_hip": 0.011, "spread_aim": 0.0015, "bloom": 0.009,
		"climb": 0.026, "side": 0.011, "stays": 0.3, "push": 2.6, "flip": 9.0, "roll": 3.0, "shake": 0.35,
		"fov": 60.0, "aim_time": 0.16, "scope": false,
		"hip": Vector3(0.15, -0.175, -0.33), "aim": Vector3(0, -0.0775, -0.29),
		"muzzle": Vector3(0.178, 0.061, 0), "eject": Vector3(0.02, 0.07, 0.01), "shell": Vector2(0.01, 0.019),
	},
	"rifle": {
		"label": "Bolt-action rifle", "model": "bolt_action_rifle_7_62", "shot": "rifle_shot",
		"damage": 85.0, "head": 2.5, "mag": 5, "gap": 1.25, "reload": 2.7, "reload_empty": 2.7,
		"spread_hip": 0.03, "spread_aim": 0.0002, "bloom": 0.03,
		"climb": 0.075, "side": 0.016, "stays": 0.25, "push": 5.2, "flip": 7.0, "roll": 4.0, "shake": 1.0,
		"fov": 17.0, "aim_time": 0.3, "scope": true,
		"hip": Vector3(0.19, -0.2, -0.36), "aim": Vector3(0, -0.086, -0.2),
		"muzzle": Vector3(0.6, 0.051, 0), "eject": Vector3(-0.2, 0.06, 0.015), "shell": Vector2(0.012, 0.054),
	},
}
## Sideways kick of each shot in a row. Fixed, so you can learn it.
const PATTERN: Array[float] = [0.2, -0.5, 0.6, 0.9, -0.3, -0.9, -0.5, 0.7]

const DRAW_TIME := 0.35

var kind := "pistol"
var spec: Dictionary
var aim_amount := 0.0  # 0 = at the hip, 1 = looking down the sights
var cooldown := 0.0    # until the next shot. Stands still while the gun is put away.
var muzzle := Node3D.new()

var _model: Node3D
var _parts := {}
var _home := {}
var _light := OmniLight3D.new()
var _flash := MeshInstance3D.new()
var _smoke := CPUParticles3D.new()
var _push := Spring.new(330.0, 24.0)
var _turn := Spring.new(210.0, 17.0)
var _slide := 0.0
var _locked := false  # pistol slide stays back when empty
var _move := ""       # running animation: "cycle" or "reload"
var _move_time := 0.0
var _empty := false
var _flash_left := 0.0
var _draw := 0.0      # 1 = still being pulled out


func setup(new_kind: String) -> void:
	kind = new_kind
	spec = SPECS[kind]
	_model = load("res://art/guns/%s/%s.gltf" % [spec.model, spec.model]).instantiate()
	_model.rotation.y = PI / 2.0  # the files point along +X
	add_child(_model)
	for n in _model.find_children("*", "MeshInstance3D", true, false):
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var key: String = n.name.trim_prefix(spec.model + "_")
		_parts[key] = n
		_home[key] = n.position
		if key.ends_with("_b") and key != "bolt_b" or key in ["magazine_empty", "bullet", "bullet_54mm"]:
			n.visible = false
	if _parts.has("magazine_loaded"):
		_home["magazine_loaded"] = Vector3.ZERO
		_parts["magazine_loaded"].position = Vector3.ZERO
	_model.add_child(muzzle)
	muzzle.position = spec.muzzle
	_build_flash()


func _build_flash() -> void:
	_light.light_color = Color("ffb45c")
	_light.omni_range = 9.0
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	muzzle.add_child(_light)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/flash.gdshader")
	quad.material = mat
	_flash.mesh = quad
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash.visible = false
	muzzle.add_child(_flash)
	_smoke.emitting = false
	_smoke.one_shot = true
	_smoke.explosiveness = 0.8
	_smoke.amount = 10
	_smoke.lifetime = 0.9
	_smoke.direction = Vector3.RIGHT
	_smoke.spread = 14.0
	_smoke.initial_velocity_min = 0.6
	_smoke.initial_velocity_max = 3.5
	_smoke.damping_min = 3.0
	_smoke.damping_max = 5.0
	_smoke.gravity = Vector3(0, 0.5, 0)
	_smoke.scale_amount_min = 0.08
	_smoke.scale_amount_max = 0.3
	Fx.paint(_smoke, Color(0.75, 0.73, 0.7), 0.22, true)
	muzzle.add_child(_smoke)


func draw() -> void:
	visible = true
	_draw = 1.0
	if _move != "cycle":  # a half-worked bolt carries on where it stopped
		cancel()


func put_away() -> void:
	visible = false
	aim_amount = 0.0


func fire(left: int) -> void:
	_push.kick(Vector3(0, 0.15, 1) * spec.push)
	_turn.kick(Vector3(spec.flip, randf_range(-1.0, 1.0), randf_range(-1.0, 1.0) * spec.roll))
	_flash_left = 0.045
	_flash.visible = aim_amount < 0.9 or not spec.scope
	_flash.rotation.z = 0.0
	_flash.scale = Vector3.ONE * randf_range(0.28, 0.42) * (1.4 if kind == "rifle" else 1.0)
	(_flash.mesh.material as ShaderMaterial).set_shader_parameter("seed", randf() * 100.0)
	_light.light_energy = 5.0 if kind == "pistol" else 8.0
	_smoke.restart()
	Sfx.here(self, spec.shot, -3.0 if kind == "pistol" else -1.0, 0.03)
	if kind == "pistol":
		_slide = 1.0
		_locked = left == 0
		_eject()
	elif left > 0:
		_start("cycle")


func dry() -> void:
	Sfx.here(self, "dry", -6.0)
	_turn.kick(Vector3(-0.6, 0, 0))


func reload(empty: bool) -> float:
	_empty = empty
	_start("reload")
	return spec.reload_empty if empty else spec.reload


## Stops any leftover wobble. Tests use it to make each shot the same.
func settle() -> void:
	_push.reset()
	_turn.reset()


## Stops a reload. Working the bolt cannot be skipped.
func cancel() -> void:
	if _move == "cycle":
		return
	_move = ""
	_rest_parts()


func _start(what: String) -> void:
	_move = what
	_move_time = 0.0


func _rest_parts() -> void:
	for key in _parts:
		_parts[key].position = _home[key]
		_parts[key].rotation.x = 0.0 if key.begins_with("bolt") else _parts[key].rotation.x
	if _parts.has("magazine_loaded"):
		_parts["magazine_loaded"].visible = true
	if _parts.has("bullet_54mm"):
		_parts["bullet_54mm"].visible = false


func _eject() -> void:
	var b := _model.global_basis
	var xf := Transform3D(b, _model.to_global(spec.eject))
	var push: Vector3 = b.z * randf_range(1.8, 2.8) + b.y * randf_range(1.6, 2.4) - b.x * randf_range(0.2, 0.9)
	Fx.shell(get_tree().current_scene if get_tree().current_scene else get_tree().root, xf, push, spec.shell)


## True once, on the frame the running animation passes `at`.
func _cue(at: float, before: float) -> bool:
	return before < at and _move_time >= at


static func _ramp(t: float, from: float, to: float) -> float:
	return smoothstep(from, to, t)


func animate(delta: float, aiming: bool, bob: Vector3, sway: Vector2) -> void:
	var goal := 1.0 if aiming and _move != "reload" else 0.0
	aim_amount = move_toward(aim_amount, goal, delta / spec.aim_time)
	_draw = move_toward(_draw, 0.0, delta / DRAW_TIME)
	var a := smoothstep(0.0, 1.0, aim_amount)
	var pos: Vector3 = spec.hip.lerp(spec.aim, a) + bob * lerpf(1.0, 0.12, a) + Vector3(-sway.x, sway.y, 0) * lerpf(1.0, 0.3, a)
	var rot := Vector3(sway.y * 1.5, sway.x * 1.5, -sway.x * 2.0) * lerpf(1.0, 0.25, a)
	# Held slightly in and canted at the hip, dead straight down the sights.
	rot += Vector3(0.0, 0.035, 0.05) * (1.0 - a)
	rot.x -= _draw * _draw * 1.1
	pos.y -= _draw * _draw * 0.25
	if _move != "":
		var before := _move_time
		_move_time += delta
		var pose: Array = _cycle(before) if _move == "cycle" else (_pistol_reload(before) if kind == "pistol" else _rifle_reload(before))
		pos += pose[0] * lerpf(1.0, 0.35, a)
		rot += pose[1] * lerpf(1.0, 0.35, a)
	var aim_hold := lerpf(1.0, 0.55, a)  # sights move less than the hip, so you can follow up
	pos += _push.step(delta) * aim_hold
	rot += _turn.step(delta) * aim_hold
	position = pos
	rotation = rot

	_slide = move_toward(_slide, 0.0, delta / 0.07)
	if _parts.has("slide_a"):
		_parts["slide_a"].position.x = _home["slide_a"].x - 0.032 * (1.0 if _locked else sin(minf(_slide * 1.6, 1.0) * PI * 0.5))
		_parts["hammer_a"].rotation.z = 0.5 if _slide > 0.0 or _locked else 0.0
	_flash_left -= delta
	if _flash_left <= 0.0:
		_flash.visible = false
	_light.light_energy = lerpf(_light.light_energy, 0.0, 1.0 - exp(-38.0 * delta))


func _bolt(turned: float, back: float) -> void:
	_parts["bolt_a"].rotation.x = -1.35 * turned
	for key in ["bolt_a", "bolt_b"]:
		_parts[key].position.x = _home[key].x - 0.085 * back


func _cycle(before: float) -> Array:
	var t := _move_time
	if _cue(0.3, before): Sfx.here(self, "bolt_open", -7.0)
	if _cue(0.42, before):
		Sfx.here(self, "bolt_back", -5.0)
		_turn.kick(Vector3(-0.8, 0.5, 0.6))
	if _cue(0.52, before): _eject()
	if _cue(0.7, before):
		Sfx.here(self, "bolt_forward", -5.0)
		_push.kick(Vector3(0, 0, -0.35))
	if _cue(0.9, before): Sfx.here(self, "bolt_down", -7.0)
	_bolt(_ramp(t, 0.28, 0.4) - _ramp(t, 0.88, 1.0), _ramp(t, 0.42, 0.56) - _ramp(t, 0.7, 0.84))
	var up := _ramp(t, 0.22, 0.42) - _ramp(t, 0.92, 1.2)
	if t > 1.22: _move = ""
	return [Vector3(-0.03, -0.015, 0.05) * up, Vector3(0.07, 0.12, -0.24) * up]


func _pistol_reload(before: float) -> Array:
	var t := _move_time
	var mag: Node3D = _parts["magazine_loaded"]
	if _cue(0.26, before):
		Sfx.here(self, "mag_out", -2.0)
		_turn.kick(Vector3(0.9, 0, 0))
	# Old one drops out, a full one comes up from below. The grip leans, so the path does too.
	var down := Vector3(-0.26, -1.0, 0)
	if t < 0.62:
		mag.position = down * pow(maxf(t - 0.26, 0.0), 2.0) * 4.5
		mag.visible = t < 0.55
	else:
		mag.visible = true
		mag.position = down * 0.3 * (1.0 - _ramp(t, 0.66, 1.0))
	if _cue(0.95, before):
		Sfx.here(self, "mag_in", -1.0)
		_push.kick(Vector3(0, 0.7, 0))
		_turn.kick(Vector3(1.6, 0, 0.6))
	var end := 1.35
	if _empty:
		end = 1.7
		if _cue(1.38, before):
			_locked = false
			_slide = 0.6
			Sfx.here(self, "slide_drop", -1.0)
			_push.kick(Vector3(0, 0, -0.7))
			_turn.kick(Vector3(-1.5, 0, 0))
	var up := _ramp(t, 0.0, 0.24) - _ramp(t, end - 0.3, end)
	if t > end: _move = ""
	return [Vector3(-0.05, 0.05, 0.03) * up, Vector3(0.38, 0.3, -0.42) * up]


func _rifle_reload(before: float) -> Array:
	var t := _move_time
	if _cue(0.22, before): Sfx.here(self, "bolt_open", -7.0)
	if _cue(0.36, before): Sfx.here(self, "bolt_back", -5.0)
	if _cue(0.46, before) and _empty: _eject()
	var bullet: Node3D = _parts["bullet_54mm"]
	bullet.visible = false
	for i in 3:
		var s := 0.72 + i * 0.36
		if _cue(s + 0.24, before):
			Sfx.here(self, "round_in", -4.0)
			_turn.kick(Vector3(-0.7, 0, 0.3))
			_push.kick(Vector3(0, -0.25, 0))
		if t > s and t < s + 0.27:
			bullet.visible = true
			bullet.position = Vector3(-0.19, 0.052, 0) + Vector3(-0.03, 0.14, 0.03) * (1.0 - _ramp(t, s, s + 0.25))
	if _cue(1.95, before):
		Sfx.here(self, "bolt_forward", -4.0)
		_push.kick(Vector3(0, 0, -0.5))
	if _cue(2.18, before): Sfx.here(self, "bolt_down", -6.0)
	_bolt(_ramp(t, 0.2, 0.32) - _ramp(t, 2.16, 2.3), _ramp(t, 0.36, 0.5) - _ramp(t, 1.95, 2.1))
	var up := _ramp(t, 0.0, 0.3) - _ramp(t, 2.3, 2.65)
	if t > 2.68: _move = ""
	return [Vector3(-0.07, -0.02, 0.0) * up, Vector3(0.16, 0.28, -0.42) * up]
