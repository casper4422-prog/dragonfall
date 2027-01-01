extends SceneTree
## Saves pictures of the game so the AIs can look at their own work.
## Run: godot --path . --script res://tests/screenshot.gd -- <output folder>

func _initialize() -> void:
	_run()


func _snap(path: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("saved ", path)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() else "user://"
	await process_frame
	var m: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	for i in 50:
		await physics_frame
	await _snap(out.path_join("first_person.png"))
	var cam := Camera3D.new()
	cam.far = 1500.0
	m.add_child(cam)
	cam.look_at_from_position(Vector3(150, 55, 165), Vector3(0, -22, 0))
	cam.make_current()
	m.hud.visible = false
	await _snap(out.path_join("island.png"))
	quit()
