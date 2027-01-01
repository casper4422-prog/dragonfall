extends Node3D
## Viewing stage for the dragon test. Open scenes/dragon_show.tscn and press F6.
## 1 idle, 2 walk, 3 fly, F fire, mouse drag to orbit, wheel to zoom. Left alone, it plays a tour.

const Island := preload("res://scripts/island.gd")
const Sky3D := preload("res://scripts/sky.gd")
const WALK_SPEED := 2.6
const TOUR_LENGTH := 20.0

@export var dragon_script: Script = preload("res://scripts/dragon_a.gd")
@export var touring := true

var dragon: Node3D
var camera := Camera3D.new()
var orbit := 2.5
var tilt := 0.16
var distance := 13.0
var close_up := false  # look at the head instead of the body
var clock := 0.0

var _island: Node3D
var _height := 0.0


func _ready() -> void:
	Sky3D.add_to(self)
	_island = Island.new()
	_island.island_seed = 7
	_island.clearing = 30.0
	_island.ruins = false
	add_child(_island)
	for i in 6:
		var far := Island.new()
		far.solid = false
		far.island_seed = 40 + i
		far.radius = 24.0 + 6.0 * i
		var a := TAU * i / 6.0 + 0.3
		far.position = Vector3(cos(a) * 230.0, -20.0 + 14.0 * i, sin(a) * 230.0)
		add_child(far)
	dragon = Node3D.new()
	dragon.set_script(dragon_script)
	add_child(dragon)
	camera.fov = 50.0
	camera.far = 900.0
	add_child(camera)
	camera.make_current()
	_place(0.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask:
		orbit -= event.relative.x * 0.006
		tilt = clampf(tilt + event.relative.y * 0.005, -0.5, 1.3)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(distance * 0.9, 5.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(distance * 1.1, 60.0)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: touring = false; dragon.mode = 0
			KEY_2: touring = false; dragon.mode = 1
			KEY_3: touring = false; dragon.mode = 2
			KEY_F: touring = false; dragon.breathing_fire = not dragon.breathing_fire


func _process(delta: float) -> void:
	clock += delta
	if touring:
		var t := fmod(clock, TOUR_LENGTH)
		dragon.mode = 0 if t < 8.0 else (1 if t < 12.0 else 2)
		dragon.breathing_fire = (t > 4.0 and t < 6.8) or (t > 16.5 and t < 19.0)
		orbit += delta * 0.3
		distance = lerpf(distance, 22.0 if dragon.mode == 2 else 12.5, 1.0 - exp(-1.2 * delta))
	_place(delta)


func _place(delta: float) -> void:
	var flying: bool = dragon.mode == 2
	_height = lerpf(_height, 6.5 if flying else 0.0, 1.0 - exp(-1.1 * delta))
	if dragon.mode == 1:
		dragon.position += -dragon.basis.z * WALK_SPEED * delta
	var p := dragon.position
	var ground: float = _island.height_at(p.x, p.z)
	# Lean with the slope so all four feet stay near the grass.
	var ahead: Vector3 = p - dragon.basis.z * 1.3
	var behind: Vector3 = p + dragon.basis.z * 1.3
	var nose: float = _island.height_at(ahead.x, ahead.z)
	var tail: float = _island.height_at(behind.x, behind.z)
	dragon.rotation.x = atan2(nose - tail, 2.6) * (1.0 - clampf(_height, 0.0, 1.0))
	dragon.position.y = (nose + tail) * 0.5 + _height if _height < 1.0 else ground + _height
	var look := dragon.position + Vector3.UP * (3.0 if not flying else 2.4)
	if close_up:
		look = dragon.bone_position("head") - dragon.basis.z * 0.6
	var eye := look + Vector3(sin(orbit) * cos(tilt), sin(tilt), cos(orbit) * cos(tilt)) * distance
	eye.y = maxf(eye.y, _island.height_at(eye.x, eye.z) + 0.8)
	camera.look_at_from_position(eye, look)
