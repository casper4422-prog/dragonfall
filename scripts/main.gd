extends Node3D
## Builds the match in code: sky, island, player and rivals. Decides who wins.

const Island := preload("res://scripts/island.gd")
const Player := preload("res://scripts/player.gd")
const Rival := preload("res://scripts/rival.gd")
const Hud := preload("res://scripts/hud.gd")
const Sky3D := preload("res://scripts/sky.gd")

const NAMES := ["Ash", "Bram", "Cinder", "Dagna", "Edrik", "Fenn", "Greta", "Hale",
	"Isolde", "Joss", "Kestrel", "Lorn", "Mira", "Nox", "Orla"]

@export var rivals_enabled := true
@export var rival_count := 15
@export var match_seed := 7

var island: Node3D
var player: CharacterBody3D
var hud: CanvasLayer
var rivals: Array[Node] = []
var finished := false


func _ready() -> void:
	_setup_input()
	Sky3D.add_to(self)
	var rng := RandomNumberGenerator.new()
	rng.seed = match_seed
	island = Island.new()
	island.island_seed = match_seed
	add_child(island)
	_add_far_islands(rng)

	player = Player.new()
	player.position = Vector3(0, island.height_at(0, 0) + 1.0, 0)
	add_child(player)
	hud = Hud.new()
	add_child(hud)
	player.damaged.connect(func(_a, _b): hud.show_hurt())
	player.hit_confirmed.connect(hud.show_hit)
	player.died.connect(func(_a): _finish(false))

	if rivals_enabled:
		for i in rival_count:
			_spawn_rival(i, rng)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _spawn_rival(i: int, rng: RandomNumberGenerator) -> void:
	var r := Rival.new()
	r.rng.seed = match_seed * 100 + i
	r.display_name = NAMES[i % NAMES.size()]
	r.island = island
	var p := Vector3.ZERO
	while Vector2(p.x, p.z).length() < 24.0:
		p = island.random_ground_point(rng)
	r.position = p + Vector3.UP
	r.died.connect(_on_rival_died.bind(r))
	rivals.append(r)
	add_child(r)


func rivals_left() -> int:
	return rivals.size()


func _on_rival_died(_attacker: Node, r: Node) -> void:
	rivals.erase(r)
	if rivals.is_empty() and player.alive:
		_finish(true)


func _finish(won: bool) -> void:
	if finished:
		return
	finished = true
	hud.message.text = ("Last one standing" if won else "You died") + "\nPress Enter to play again"


func _process(_delta: float) -> void:
	hud.health.text = "%d HP" % ceili(player.health)
	hud.ammo.text = "Reloading" if player.reloading else "%d / %d" % [player.ammo, player.MAG]
	hud.left.text = "%d rivals left" % rivals_left()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif finished and event.is_action_pressed("ui_accept"):
		get_tree().reload_current_scene()


func _setup_input() -> void:
	var keys := {"forward": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D,
		"jump": KEY_SPACE, "sprint": KEY_SHIFT, "reload": KEY_R}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var e := InputEventKey.new()
			e.physical_keycode = keys[action]
			InputMap.action_add_event(action, e)
	var buttons := {"fire": MOUSE_BUTTON_LEFT, "aim": MOUSE_BUTTON_RIGHT}
	for action in buttons:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var e := InputEventMouseButton.new()
			e.button_index = buttons[action]
			InputMap.action_add_event(action, e)


func _add_far_islands(rng: RandomNumberGenerator) -> void:
	for i in 9:
		var far := Island.new()
		far.solid = false
		far.island_seed = match_seed + 20 + i
		far.radius = rng.randf_range(20.0, 55.0)
		var a := TAU * i / 9.0 + rng.randf() * 0.4
		var d := rng.randf_range(170.0, 380.0)
		far.position = Vector3(cos(a) * d, rng.randf_range(-45.0, 70.0), sin(a) * d)
		add_child(far)
