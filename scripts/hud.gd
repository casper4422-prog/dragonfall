extends CanvasLayer
## Crosshair, scope, health, ammo, fighters left, hit markers and the end-of-match message.

const HURT_TIME := 1.1

var health := Label.new()
var ammo := Label.new()
var left := Label.new()
var message := Label.new()
var cross := Control.new()
var hurt := ColorRect.new()
var scope := ColorRect.new()
var player: Node3D

var _hit := 0.0
var _hit_len := 0.2
var _hits_from: Array = []  # [world position of the shooter, seconds left]
var _hit_color := Color.WHITE


func _ready() -> void:
	var glass := ShaderMaterial.new()
	glass.shader = load("res://scripts/scope.gdshader")
	scope.material = glass
	scope.set_anchors_preset(Control.PRESET_FULL_RECT)
	scope.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scope.visible = false
	add_child(scope)
	hurt.color = Color(0.8, 0.05, 0.05, 0.0)
	hurt.set_anchors_preset(Control.PRESET_FULL_RECT)
	hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hurt)
	_label(health, Control.PRESET_BOTTOM_LEFT, Vector2(40, -90), 44)
	_label(ammo, Control.PRESET_BOTTOM_RIGHT, Vector2(-260, -90), 44)
	_label(left, Control.PRESET_TOP_RIGHT, Vector2(-260, 30), 28)
	_label(message, Control.PRESET_CENTER, Vector2(-500, -190), 52)
	message.custom_minimum_size.x = 1000
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.draw.connect(_draw_cross)
	add_child(cross)


func _label(l: Label, preset: Control.LayoutPreset, offset: Vector2, size: int) -> void:
	l.set_anchors_preset(preset)
	l.position += offset
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", 10)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.12, 0.85))
	add_child(l)


func _process(delta: float) -> void:
	hurt.color.a = lerpf(hurt.color.a, 0.0, 1.0 - exp(-4.0 * delta))
	_hit = maxf(_hit - delta, 0.0)
	for h in _hits_from:
		h[1] -= delta
	_hits_from = _hits_from.filter(func(h): return h[1] > 0.0)
	if player:
		scope.visible = player.scoped() and player.can_act()
		(scope.material as ShaderMaterial).set_shader_parameter("aspect", get_viewport().get_visible_rect().size.aspect())
	cross.queue_redraw()


func _draw_cross() -> void:
	if player and player.can_act():
		# The gap is the real aim error, turned from an angle into pixels.
		var half := get_viewport().get_visible_rect().size.y * 0.5
		var gap := clampf(half * tan(player.spread()) / tan(deg_to_rad(player.camera.fov) * 0.5), 3.0, 120.0)
		var seen: float = 1.0 - smoothstep(0.2, 0.7, player.gun.aim_amount)
		if seen > 0.0:
			for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				cross.draw_line(d * (gap + 1), d * (gap + 11), Color(0, 0, 0, 0.45 * seen), 4.0)
				cross.draw_line(d * (gap + 2), d * (gap + 10), Color(1, 1, 1, 0.95 * seen), 2.0)
			cross.draw_circle(Vector2.ZERO, 1.5, Color(1, 1, 1, 0.9 * seen))
	if _hit > 0.0:
		var t := _hit / _hit_len
		var c := Color(_hit_color, t)
		var near := 7.0 + 6.0 * t
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			cross.draw_line(d * near * 0.9, d * (near + 9.0), Color(0, 0, 0, 0.5 * t), 5.0)
			cross.draw_line(d * near, d * (near + 8.0), c, 2.5)
	for h in _hits_from:
		_draw_arrow(h[0], h[1] / HURT_TIME)


## A red arc on the side the shot came from.
func _draw_arrow(from: Vector3, t: float) -> void:
	var to := player.global_basis.inverse() * (from - player.global_position)
	var a := atan2(to.x, -to.z) - PI * 0.5
	cross.draw_arc(Vector2.ZERO, 150.0, a - 0.22, a + 0.22, 16, Color(0.9, 0.08, 0.05, 0.85 * t), 9.0, true)


func show_hit(killed: bool, head := false) -> void:
	_hit_len = 0.4 if killed else 0.22
	_hit = _hit_len
	_hit_color = Color("ff3b2e") if killed else (Color("ffc53d") if head else Color.WHITE)


func show_hurt(from: Node = null) -> void:
	hurt.color.a = 0.28
	if from is Node3D and player:
		_hits_from.append([from.global_position, HURT_TIME])
