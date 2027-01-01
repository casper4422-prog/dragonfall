extends RefCounted
## Plays sounds. Each name has numbered versions in res://audio, and one is picked at random.

const COUNT := {"pistol_shot": 3, "rifle_shot": 3, "rival_shot": 3, "hit_stone": 4, "hit_dirt": 4,
	"hit_body": 4, "hit_head": 4, "casing": 4, "step": 4}

static var _cache := {}


## Lets go of the loaded sounds, so the game closes cleanly.
static func clear() -> void:
	_cache.clear()


static func _pick(sound: String) -> AudioStream:
	var file := sound
	if COUNT.has(sound):
		file = "%s_%d" % [sound, randi_range(1, COUNT[sound])]
	if not _cache.has(file):
		_cache[file] = load("res://audio/%s.ogg" % file)
	return _cache[file]


## A sound in your own ears: your gun, your hands, a hit confirm.
static func here(parent: Node, sound: String, db := 0.0, wobble := 0.04) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = _pick(sound)
	p.volume_db = db
	p.pitch_scale = randf_range(1.0 - wobble, 1.0 + wobble)
	p.finished.connect(p.queue_free)
	parent.add_child(p)
	p.play()


## A sound out in the world. `loud` is the distance in meters where it starts to fade.
static func at(parent: Node, sound: String, pos: Vector3, db := 0.0, loud := 8.0, wobble := 0.06) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = _pick(sound)
	p.volume_db = db
	p.unit_size = loud
	p.max_distance = 400.0
	p.pitch_scale = randf_range(1.0 - wobble, 1.0 + wobble)
	p.finished.connect(p.queue_free)
	parent.add_child(p)
	p.global_position = pos
	p.play()
