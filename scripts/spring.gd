extends RefCounted
## A damped spring that always pulls back to zero. Used for kick, flinch and shake.

var value := Vector3.ZERO
var speed := Vector3.ZERO
var stiffness: float
var damping: float


func _init(stiff := 260.0, damp := 20.0) -> void:
	stiffness = stiff
	damping = damp


func kick(push: Vector3) -> void:
	speed += push


func reset() -> void:
	value = Vector3.ZERO
	speed = Vector3.ZERO


## Small fixed steps, so it behaves the same at 30 and 240 FPS.
func step(delta: float) -> Vector3:
	var left := minf(delta, 0.1)
	while left > 0.0:
		var d := minf(left, 0.004)
		speed += (-value * stiffness - speed * damping) * d
		value += speed * d
		left -= d
	return value
