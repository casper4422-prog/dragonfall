extends SceneTree
## Saves pictures of a dragon from several sides and in each animation.
## Run: godot --fixed-fps 60 --path . --script res://tests/dragon_shots.gd -- <output folder> [dragon script]

func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() else "user://"
	await process_frame
	var show: Node3D = load("res://scenes/dragon_show.tscn").instantiate()
	show.touring = false
	if args.size() > 1:
		show.dragon_script = load(args[1])
	root.add_child(show)
	# [name, mode, fire, seconds to settle, orbit, tilt, distance]
	var shots := [
		["side", 0, false, 0.5, PI * 0.5, 0.1, 13.0],
		["front", 0, false, 0.3, PI + 0.55, 0.05, 11.5],
		["head", 0, false, 0.2, PI + 0.9, 0.1, 4.6],
		["walk", 1, false, 1.6, PI * 0.5 + 0.5, 0.12, 12.0],
		["fire", 0, true, 1.9, PI * 0.5 + 0.5, 0.08, 17.0],
		["fly_up", 2, false, 4.0, PI + 0.7, 0.2, 20.0],
		["fly_down", 2, false, 0.75, PI + 0.7, -0.22, 20.0],
		["fly_back", 2, false, 0.4, 0.6, 0.35, 20.0],
	]
	for s in shots:
		show.dragon.mode = s[1]
		show.dragon.breathing_fire = s[2]
		show.orbit = s[4]
		show.tilt = s[5]
		show.distance = s[6]
		show.close_up = s[0] == "head"
		# Skip drawing while the pose settles. Needs --fixed-fps, so frames equal game time.
		RenderingServer.render_loop_enabled = false
		for i in int(s[3] * 60.0):
			await process_frame
		RenderingServer.render_loop_enabled = true
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("dragon_%s.png" % s[0]))
	quit()
