extends Node3D
## Builds the match in code: sky, island, player and rivals. Decides who wins.

const Sky3D := preload("res://scripts/sky.gd")
const Nature := preload("res://scripts/nature.gd")
const Island := preload("res://scripts/island.gd")
const Player := preload("res://scripts/player.gd")
const Rival := preload("res://scripts/rival.gd")
const Fx := preload("res://scripts/fx.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Hud := preload("res://scripts/hud.gd")

const NAMES := ["Ash", "Bram", "Cinder", "Dagna", "Edrik", "Fenn", "Greta", "Hale",
	"Isolde", "Joss", "Kestrel", "Lorn", "Mira", "Nox", "Orla"]

const PLAYER_GAP := 24.0  # no rival starts closer to the player than this
const RIVAL_GAP := 5.0    # or closer to another rival
const BODY_ROOM := 0.8    # clear space around a spawn, from its center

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
	add_child(Sky3D.new())
	var rng := RandomNumberGenerator.new()
	rng.seed = match_seed
	island = Island.new()
	island.island_seed = match_seed
	add_child(island)
	var far_rng := RandomNumberGenerator.new()
	far_rng.seed = match_seed + 500
	_add_far_islands(far_rng)

	player = Player.new()
	player.position = Vector3(0, island.height_at(0, 0) + 1.0, 0)
	add_child(player)
	hud = Hud.new()
	add_child(hud)
	hud.player = player
	player.damaged.connect(func(_a, who): hud.show_hurt(who))
	player.hit_confirmed.connect(hud.show_hit)
	player.died.connect(func(_a): _finish(false))

	if rivals_enabled:
		for i in rival_count:
			_spawn_rival(i, rng)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _exit_tree() -> void:
	Fx.clear()
	Sfx.clear()
	Nature.clear()


func _spawn_rival(i: int, rng: RandomNumberGenerator) -> void:
	var r := Rival.new()
	r.rng.seed = match_seed * 100 + i
	r.display_name = NAMES[i % NAMES.size()]
	r.island = island
	r.position = _spawn_point(rng) + Vector3.UP
	r.died.connect(_on_rival_died.bind(r))
	rivals.append(r)
	add_child(r)


## Picks open ground away from scenery and other fighters. On an island with no perfect
## spot it takes the best it saw, so a shrinking island can never freeze the game.
func _spawn_point(rng: RandomNumberGenerator) -> Vector3:
	var best := Vector3.ZERO
	var best_score := -INF
	for attempt in 60:
		var p: Vector3 = island.random_ground_point(rng)
		var room: float = island.room_at(p, true) - BODY_ROOM
		var from_player := Vector2(p.x - player.position.x, p.z - player.position.z).length() - PLAYER_GAP
		var from_rival := INF
		for other in rivals:
			from_rival = minf(from_rival, Vector2(p.x - other.position.x, p.z - other.position.z).length() - RIVAL_GAP)
		if room >= 0.0 and from_player >= 0.0 and from_rival >= 0.0:
			return p
		# Being stuck in a tree is worse than being close to someone.
		var score := minf(room, 0.0) * 100.0 + minf(from_player, 0.0) + minf(from_rival, 0.0)
		if score > best_score:
			best_score = score
			best = p
	return best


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
	player.stand_down()
	for r in rivals:
		r.stand_down()
	hud.message.text = ("Last one standing" if won else "You died") + "\nPress Enter to play again"


func _process(_delta: float) -> void:
	hud.health.text = "%d HP" % ceili(player.health)
	hud.ammo.text = "Reloading" if player.reloading else "%d / %d" % [player.ammo, player.mag]
	hud.left.text = "%d %s left" % [rivals_left(), "rival" if rivals_left() == 1 else "rivals"]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		release_cursor()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and player.cursor_free:
		grab_cursor()
	elif finished and event.is_action_pressed("ui_accept"):
		get_tree().reload_current_scene()


func release_cursor() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.set_cursor_free(true)


func grab_cursor() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.set_cursor_free(false)


func _setup_input() -> void:
	var keys := {"forward": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D,
		"jump": KEY_SPACE, "sprint": KEY_SHIFT, "reload": KEY_R, "gun_1": KEY_1, "gun_2": KEY_2}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var e := InputEventKey.new()
			e.physical_keycode = keys[action]
			InputMap.action_add_event(action, e)
	var buttons := {"fire": MOUSE_BUTTON_LEFT, "aim": MOUSE_BUTTON_RIGHT, "gun_next": MOUSE_BUTTON_WHEEL_DOWN}
	for action in buttons:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var e := InputEventMouseButton.new()
			e.button_index = buttons[action]
			InputMap.action_add_event(action, e)


func _add_far_islands(rng: RandomNumberGenerator) -> void:
	if DisplayServer.get_name() == "headless":
		return  # nothing to look at, and they never touch the game
	for i in 9:
		var far := Island.new()
		far.solid = false
		far.island_seed = match_seed + 20 + i
		far.radius = rng.randf_range(35.0, 95.0)
		var a := TAU * i / 9.0 + rng.randf() * 0.4
		var d := rng.randf_range(300.0, 720.0)
		far.position = Vector3(cos(a) * d, rng.randf_range(-45.0, 90.0), sin(a) * d)
		add_child(far)
