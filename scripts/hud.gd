extends CanvasLayer
## Crosshair, health, ammo, fighters left, hit marker and the end-of-match message.

var health := Label.new()
var ammo := Label.new()
var left := Label.new()
var message := Label.new()
var cross := Control.new()
var hurt := ColorRect.new()

var _hit := 0.0
var _hit_color := Color.WHITE


func _ready() -> void:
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
	cross.queue_redraw()


func _draw_cross() -> void:
	for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		cross.draw_line(d * 6, d * 14, Color(1, 1, 1, 0.9), 2.0)
	if _hit > 0.0:
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			cross.draw_line(d * 9, d * 18, _hit_color, 3.0)


func show_hit(killed: bool) -> void:
	_hit = 0.3 if killed else 0.14
	_hit_color = Color("ff5a4a") if killed else Color.WHITE


func show_hurt() -> void:
	hurt.color.a = 0.32
