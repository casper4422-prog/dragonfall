extends SceneTree
## Bugs we already found once (docs/reviews/starter.md). Each check keeps one from coming back.
## Run: godot --headless --fixed-fps 60 --path . --script res://tests/regression_test.gd

const Player := preload("res://scripts/player.gd")
const Rival := preload("res://scripts/rival.gd")
const Nature := preload("res://scripts/nature.gd")

var failures := 0


func _initialize() -> void:
	_run()


func check(what: String, ok: bool, note := "") -> void:
	print(("PASS  " if ok else "FAIL  ") + what + ("  (%s)" % note if note else ""))
	if not ok:
		failures += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func load_match(with_rivals: bool, match_seed := 7) -> Node:
	var m: Node = load("res://scenes/main.tscn").instantiate()
	m.rivals_enabled = with_rivals
	m.match_seed = match_seed
	root.add_child(m)
	await frames(5)
	return m


func still(f: Node3D, parent: Node, pos: Vector3) -> Node3D:
	parent.add_child(f)
	f.set_physics_process(false)
	f.global_position = pos
	return f


func wall(parent: Node, pos: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	b.add_child(cs)
	parent.add_child(b)
	b.global_position = pos
	return b


func shot(p: Node, seed_value := 100) -> void:
	p.settle()
	p.gun.animate(0.0, p.aiming, Vector3.ZERO, Vector2.ZERO)  # barrel back at rest
	p._rng.seed = seed_value
	p.shoot()


func _run() -> void:
	await process_frame
	await _cover()
	await _dead_player()
	await _match_end()
	await _win_while_moving()
	await _win_while_falling()
	await _defeat_stops_rivals()
	await _ruins()
	await _branch()
	await _spawns()
	await _cursor()
	await _reload()
	print("\n%s" % ("ALL PASSED" if failures == 0 else "%d FAILED" % failures))
	quit(1 if failures else 0)


func _cover() -> void:
	var w := Node3D.new()
	root.add_child(w)
	var p := still(Player.new(), w, Vector3.ZERO)
	var r := still(Rival.new(), w, Vector3(0, 0, -5))
	await frames(60)
	shot(p)
	check("DF-01 a clear shot hits", r.health < 100.0, "%d HP" % r.health)
	r.health = 100.0
	var b := wall(w, Vector3(0.16, 1.4, -1.35), Vector3(0.2, 2, 0.2))
	await frames(5)
	shot(p)
	check("DF-01 cover in front of the gun stops the bullet", r.health == 100.0, "%d HP" % r.health)
	# Wall so close that the barrel pokes through it.
	r.health = 100.0
	b.global_position = Vector3(0.16, 1.4, -0.7)
	await frames(5)
	shot(p)
	check("DF-01 a barrel stuck through a wall cannot shoot past it", r.health == 100.0, "%d HP" % r.health)
	# Cover that blocks the view but not the gun.
	r.health = 100.0
	b.global_position = Vector3(0, 1.62, -2.5)
	await frames(5)
	shot(p)
	check("DF-01 cover under the crosshair stops the bullet", r.health == 100.0, "%d HP" % r.health)
	w.queue_free()
	await frames(3)


func _dead_player() -> void:
	var w := Node3D.new()
	root.add_child(w)
	var shooter := still(Rival.new(), w, Vector3(0, 0, 5))
	var p := still(Player.new(), w, Vector3.ZERO)
	var victim := still(Rival.new(), w, Vector3(0, 0, -5))
	await frames(5)
	p.take_damage(1000.0)
	await frames(2)
	shooter.fire_ray(shooter.eye_position() - Vector3.UP * 0.3, Vector3.FORWARD, 7.0)
	check("DF-02 bullets pass a dead player", victim.health < 100.0, "%d HP" % victim.health)
	check("DF-02 rivals see past a dead player", shooter.can_see(victim))
	w.queue_free()
	await frames(3)


func _match_end() -> void:
	var m := await load_match(false)
	await frames(60)
	var p = m.player
	m._spawn_rival(0, RandomNumberGenerator.new())
	m.rivals[0].take_damage(1000.0)
	check("DF-03 killing the last rival wins", m.finished)
	await frames(30)
	var from: Vector3 = p.global_position
	Input.action_press("forward")
	Input.action_press("fire")
	await frames(60)
	Input.action_release("forward")
	Input.action_release("fire")
	check("DF-03 no moving after the match", from.distance_to(p.global_position) < 0.1, "%.2f m" % from.distance_to(p.global_position))
	shot(p)
	check("DF-03 no shooting after the match", p.ammo == p.mag, "%d rounds" % p.ammo)
	p.take_damage(1000.0)
	check("DF-03 a winner cannot die", p.alive)
	m.queue_free()
	await frames(3)


## Measured from the moment of the win, so leftover speed counts.
func _win_while_moving() -> void:
	var m := await load_match(false)
	await frames(60)
	var p = m.player
	Input.action_press("forward")
	await frames(30)
	m._spawn_rival(0, RandomNumberGenerator.new())
	var speed: float = p.velocity.length()
	m.rivals[0].take_damage(1000.0)
	var from: Vector3 = p.global_position
	await frames(30)
	Input.action_release("forward")
	var moved := from.distance_to(p.global_position)
	check("DF-03 a running winner stops at once", speed > 3.0 and moved < 0.01, "%.1f m/s, then %.2f m" % [speed, moved])
	m.queue_free()
	await frames(3)


func _win_while_falling() -> void:
	var m := await load_match(false)
	await frames(60)
	var p = m.player
	p.global_position = Vector3(200, 0, 0)  # open sky
	p.velocity = Vector3.ZERO
	await frames(2)
	m._spawn_rival(0, RandomNumberGenerator.new())
	m.rivals[0].take_damage(1000.0)
	var from: Vector3 = p.global_position
	await frames(210)
	var fell: float = from.y - p.global_position.y
	check("DF-03 a falling winner does not drop out of the world", p.alive and fell < 0.01, "%.2f m" % fell)
	m.queue_free()
	await frames(3)


func _defeat_stops_rivals() -> void:
	var m := await load_match(true)
	await frames(60)
	m.player.take_damage(1000.0)
	check("DF-03 defeat ends the match", m.finished)
	var acting := 0
	var from: Array[Vector3] = []
	var hp: Array[float] = []
	for r in m.rivals:
		acting += int(r.can_act())
		from.append(r.global_position)
		hp.append(r.health)
	var count: int = m.rivals.size()
	m.rivals[0].take_damage(7.0, m.rivals[1])
	m.rivals[1].target = m.rivals[0]
	m.rivals[1]._shoot()
	await frames(120)
	var far := 0.0
	var hurt := 0
	for i in m.rivals.size():
		far = maxf(far, from[i].distance_to(m.rivals[i].global_position))
		hurt += int(m.rivals[i].health < hp[i])
	check("DF-03 rivals stand down after a defeat", count > 0 and acting == 0 and far < 0.01, "%d of %d acting, moved %.2f m" % [acting, count, far])
	check("DF-03 nobody is hurt after the result", hurt == 0 and m.rivals.size() == count, "%d hurt" % hurt)
	m.queue_free()
	await frames(3)


## Fires rays at one of each solid prop. Bullets must stop on the surface you see.
func _ruins() -> void:
	var m := await load_match(false)
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var seen_parts := {}
	var wrong := 0
	var total := 0
	for p in m.island.props:
		if seen_parts.has(p.part) or p.part.contains("stairs"):  # stairs carry a ramp for feet
			continue
		seen_parts[p.part] = true
		var faces := Nature.hard_faces(Nature.meshes(p.path)[p.part], Vector3.ONE * p.size)
		var box := AABB(faces[0], Vector3.ZERO)
		for v in faces:
			box = box.expand(v)
		for i in (80 if p.part.contains("tree_near") or p.part.contains("small_near") else 14):
			var to := box.position + box.size * Vector3(rng.randf(), rng.randf_range(0.3, 0.95), rng.randf())
			var turn := rng.randf() * TAU
			var from := to + Vector3(cos(turn), 0.1, sin(turn)) * (box.size.length() + 1.0)
			to += (to - from) * 0.5
			var nearest := INF
			for t in range(0, faces.size(), 3):
				var hit = Geometry3D.segment_intersects_triangle(from, to, faces[t], faces[t + 1], faces[t + 2])
				if hit != null:
					nearest = minf(nearest, from.distance_to(hit))
			var a: Vector3 = p.at * from
			var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, p.at * to))
			var first := a.distance_to(r.position) if r else INF
			total += 1
			if nearest < INF and first > nearest + 0.03:
				wrong += 1  # the bullet went through something you can see
			elif r and r.collider == m.island:
				var mine: bool = m.island.shape_owner_get_owner(m.island.shape_find_owner(r.shape)) == p.shape
				if mine and absf(first - nearest) > 0.03:
					wrong += 1  # an invisible wall
	check("DF-04 props are solid exactly where you see them", wrong == 0 and seen_parts.size() > 15, "%d of %d rays wrong, %d kinds" % [wrong, total, seen_parts.size()])
	m.queue_free()
	await frames(3)


## Codex's find: up close you see the detailed tree, but bullets tested the simple one,
## so a shot went through a branch. This is that exact shot.
func _branch() -> void:
	var m := await load_match(false)
	await frames(30)
	var p = m.player
	m._spawn_rival(0, RandomNumberGenerator.new())
	var r = m.rivals[0]
	p.set_physics_process(false)
	r.set_physics_process(false)
	p.velocity = Vector3.ZERO
	r.global_position = Vector3(68.1384, -0.340747 - 1.62, -3.675668)
	p.global_position = Vector3(60.58702, 0.285552 - 1.62, -1.03433)
	var to: Vector3 = (r.global_position + Vector3.UP * 1.62 - p.camera.global_position).normalized()
	p.rotation.y = atan2(-to.x, -to.z)
	p._pitch = asin(to.y)
	p.aiming = true
	p.gun.aim_amount = 1.0
	await frames(3)
	shot(p)
	check("DF-04 a branch you can see stops the bullet", p.ammo == p.mag - 1 and r.health == 100.0, "%d HP" % r.health)
	m.queue_free()
	await frames(3)


func _spawns() -> void:
	var stuck := 0
	var close := 0
	for s in range(1, 13):
		var m: Node = load("res://scenes/main.tscn").instantiate()
		m.match_seed = s
		root.add_child(m)
		m.player.set_physics_process(false)
		for r in m.rivals:
			r.set_physics_process(false)
		await frames(5)
		var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
		for r in m.rivals:
			var q := PhysicsShapeQueryParameters3D.new()
			for c in r.get_children():
				if c is CollisionShape3D:
					q.shape = c.shape
					q.transform = c.global_transform
			q.exclude = [r.get_rid()]
			if space.intersect_shape(q, 1).size() > 0:
				stuck += 1
			if r.global_position.distance_to(m.player.global_position) < 23.0:
				close += 1
		m.queue_free()
		await frames(3)
	check("DF-05 nobody spawns inside a tree, 12 islands", stuck == 0, "%d stuck" % stuck)
	check("DF-05 nobody spawns next to the player", close == 0, "%d too close" % close)
	# An island too small for the rules must still fill up instead of freezing the game.
	var m2 := await load_match(false)
	m2.island.radius = 32.0
	for i in 15:
		m2._spawn_rival(i, RandomNumberGenerator.new())
	check("DF-05 a tiny island still spawns everyone", m2.rivals.size() == 15)
	m2.queue_free()
	await frames(3)


func _cursor() -> void:
	var m := await load_match(false)
	await frames(60)
	var p = m.player
	m.release_cursor()
	var from: Vector3 = p.global_position
	for a in ["forward", "fire", "aim"]:
		Input.action_press(a)
	await frames(40)
	check("DF-06 Escape stops moving, aiming and shooting",
		p.ammo == p.mag and not p.aiming and from.distance_to(p.global_position) < 0.1)
	Input.action_release("forward")
	Input.action_release("aim")
	m.grab_cursor()  # fire is still held, like the click that grabs the mouse
	await frames(20)
	check("DF-06 the click back into the game does not shoot", p.ammo == p.mag, "%d rounds" % p.ammo)
	Input.action_release("fire")
	await frames(3)
	Input.action_press("fire")
	await frames(20)
	Input.action_release("fire")
	check("DF-06 the next click shoots", p.ammo < p.mag, "%d rounds" % p.ammo)
	m.queue_free()
	await frames(3)


func _reload() -> void:
	var m := await load_match(false)
	await frames(30)
	var p = m.player
	shot(p)
	p.reload()
	p.take_damage(1000.0)
	await frames(110)
	check("DF-07 a dead player does not finish reloading", p.ammo == p.mag - 1 and not p.reloading, "%d rounds" % p.ammo)
	m.queue_free()
	await frames(3)
