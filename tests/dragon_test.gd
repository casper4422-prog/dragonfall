extends SceneTree
## Checks a dragon meets the brief: right size, feet on the ground, and every animation moves.
## Run: godot --headless --fixed-fps 60 --path . --script res://tests/dragon_test.gd -- [dragon script]

var failures := 0


func _initialize() -> void:
	_run()


func check(what: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		failures += 1


func frames(n: int) -> void:
	for i in n:
		await process_frame


## How far a bone travels up and down over a few seconds, compared with the body.
func travel(d: Node3D, bone: String) -> float:
	var low := INF
	var high := -INF
	for i in 180:
		await process_frame
		var y: float = d.bone_position(bone).y
		low = minf(low, y)
		high = maxf(high, y)
	return high - low


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	await process_frame
	var d := Node3D.new()
	d.set_script(load(args[0] if args.size() else "res://scripts/dragon_a.gd"))
	root.add_child(d)
	await frames(60)

	var mi: MeshInstance3D = d.skeleton.find_children("*", "MeshInstance3D", false, false)[0]
	var box := mi.mesh.get_aabb()
	var tris := 0
	for i in mi.mesh.get_surface_count():
		tris += mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX].size() / 3
	print("      wingspan %.1f m, length %.1f m, %d triangles" % [box.size.x, box.size.z, tris])
	check("big enough to ride", box.size.z > 8.0 and box.size.x > 12.0)
	check("feet rest on the ground", absf(box.position.y) < 0.1)
	check("under 20,000 triangles", tris < 20000)

	d.mode = 1
	await frames(60)
	check("walking lifts the feet", await travel(d, "handR") > 0.15)
	d.mode = 2
	await frames(120)
	check("flying beats the wings", await travel(d, "wristR") > 2.0)
	d.mode = 0
	await frames(120)
	var shut: float = d.skeleton.get_bone_pose_rotation(d.skeleton.find_bone("jaw")).get_angle()
	d.breathing_fire = true
	await frames(120)
	var open: float = d.skeleton.get_bone_pose_rotation(d.skeleton.find_bone("jaw")).get_angle()
	check("fire opens the jaw", open > shut + 0.25 and d.fire.emitting)

	print("\n%s" % ("ALL PASSED" if failures == 0 else "%d FAILED" % failures))
	quit(1 if failures else 0)
