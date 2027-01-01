extends SceneTree
## Plays the game with no screen and checks the basics still work.
## Run: godot --headless --fixed-fps 60 --path . --script res://tests/smoke_test.gd

var failures := 0


func _initialize() -> void:
	_run()


func check(what: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		failures += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func load_match(with_rivals: bool) -> Node:
	var m: Node = load("res://scenes/main.tscn").instantiate()
	m.rivals_enabled = with_rivals
	root.add_child(m)
	await frames(60)
	return m


func _run() -> void:
	await process_frame
	var m := await load_match(false)
	var p = m.player
	check("player lands on the island", p.is_on_floor() and p.global_position.y > -12.0)

	var start: Vector3 = p.global_position
	Input.action_press("forward")
	await frames(60)
	Input.action_release("forward")
	check("player walks", start.distance_to(p.global_position) > 3.0)

	await frames(20)
	var ground: float = p.global_position.y
	Input.action_press("jump")
	await frames(12)
	Input.action_release("jump")
	check("player jumps", p.global_position.y > ground + 0.6)
	await frames(60)

	p.shoot()
	check("a shot uses one round", p.ammo == p.MAG - 1)
	p.reload()
	await frames(110)
	check("reload refills the magazine", p.ammo == p.MAG and not p.reloading)

	p.rotate_y(PI / 8.0)  # look between the ruin columns
	p.velocity = Vector3.ZERO
	p.global_position = Vector3(0, m.island.height_at(0, 0) + 0.1, 0)
	await frames(10)
	# Put one rival straight ahead on a clear line and shoot it.
	var rng := RandomNumberGenerator.new()
	m._spawn_rival(0, rng)
	var r = m.rivals[0]
	r.set_physics_process(false)
	var ahead: Vector3 = -p.camera.global_basis.z
	r.global_position = p.camera.global_position + ahead * 3.0 - Vector3.UP * 1.1
	await frames(2)
	for i in 5:
		p._cooldown = 0.0
		p._recoil = Vector2.ZERO
		p.shoot()
		await frames(1)
	check("five hits drop a rival", not r.alive)
	check("last one standing wins", m.finished and p.alive)

	m.queue_free()
	await frames(5)
	m = await load_match(false)
	m.player.take_damage(1000.0)
	check("player can die", not m.player.alive and m.finished)
	m.queue_free()
	await frames(5)

	# A full lobby fights with nobody at the controls.
	var full := await load_match(true)
	check("15 rivals spawn", full.rivals_left() == 15)
	full.player.health = 1000000.0
	await frames(60 * 90)
	print("      rivals left after 90 s: ", full.rivals_left())
	check("rivals fight each other", full.rivals_left() < 15)
	var fell := 0
	for x in full.rivals:
		if x.global_position.y < -25.0:
			fell += 1
	check("rivals stay on the island", fell == 0)

	print("\n%s" % ("ALL PASSED" if failures == 0 else "%d FAILED" % failures))
	quit(1 if failures else 0)
