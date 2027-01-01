extends SceneTree
## Checks the guns: damage, headshots, recoil, reloads, switching and enemy reactions.
## Run: godot --headless --fixed-fps 60 --path . --script res://tests/gun_test.gd

const Rival := preload("res://scripts/rival.gd")
const Gun := preload("res://scripts/gun.gd")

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


## Points the player at a height on the target and aims down the sights.
func aim_at(p: Node, r: Node3D, height: float) -> void:
	var to: Vector3 = r.global_position + Vector3.UP * height - p.camera.global_position
	p._pitch = asin(to.normalized().y)
	p.aiming = true
	p.gun.aim_amount = 1.0
	p.settle()


func press(action: String) -> void:
	for down in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = down
		Input.parse_input_event(e)
		await frames(2)


## Codex's find: rifle, pistol, rifle used to skip the wait between rifle shots.
## Uses real input only.
func _switch_cannot_skip_the_bolt() -> void:
	var m: Node = load("res://scenes/main.tscn").instantiate()
	m.rivals_enabled = false
	root.add_child(m)
	await frames(60)
	var p = m.player
	await press("gun_2")
	await frames(30)
	await press("fire")
	var after_first: int = p.ammo
	await press("gun_1")
	await press("gun_2")
	var wait: float = p._cooldown
	check("the rifle comes back still working its bolt", p.gun._move == "cycle" and wait > 0.9, "%.2f s left" % wait)
	await frames(25)
	await press("fire")
	check("switching guns cannot skip the wait between shots", after_first == 4 and p.ammo == 4, "%d rounds" % p.ammo)
	await frames(70)
	await press("fire")
	check("the rifle fires again once the bolt is closed", p.ammo == 3 , "%d rounds" % p.ammo)
	await frames(100)
	await press("gun_1")
	await frames(30)
	await press("fire")
	await press("gun_2")
	await press("gun_1")
	await frames(25)
	await press("fire")
	check("the pistol is ready again after a switch", p.ammo == p.mag - 2, "%d rounds" % p.ammo)
	m.queue_free()
	await frames(5)


func _run() -> void:
	await process_frame
	var m: Node = load("res://scenes/main.tscn").instantiate()
	m.rivals_enabled = false
	root.add_child(m)
	await frames(60)
	var p = m.player
	p.rotate_y(PI / 8.0)
	p.set_physics_process(false)
	p.velocity = Vector3.ZERO
	var targets: Array[Node3D] = []
	for i in 2:
		m._spawn_rival(i, RandomNumberGenerator.new())
		m.rivals[i].set_physics_process(false)
		targets.append(m.rivals[i])
	targets[1].global_position = p.global_position + Vector3(0, 30, 0)  # parked, so the match stays on
	var r := targets[0]
	r.global_position = p.global_position - p.global_basis.z * 5.0
	await frames(3)

	check("both guns load", p.guns.size() == 2 and p.gun.kind == "pistol")
	aim_at(p, r, 1.0)
	p.shoot()
	var body: float = 100.0 - r.health
	check("a body shot does the listed damage", is_equal_approx(body, Gun.SPECS.pistol.damage), "%d" % body)
	check("being shot staggers a rival", r._stagger > 0.0 and r._flinch.speed.length() > 1.0)
	r.health = 1000.0
	aim_at(p, r, 1.62)
	p.shoot()
	check("a headshot hurts more", 1000.0 - r.health > body * 1.5, "%d" % (1000.0 - r.health))

	p.set_physics_process(true)
	p.ammo = p.mag
	p._cooldown = 0.0
	p._wait_for_release = false
	Input.action_press("fire")
	await frames(40)
	Input.action_release("fire")
	check("one click fires one round", p.ammo == p.mag - 1, "%d rounds" % p.ammo)

	p._pitch = 0.0
	p.settle()
	await frames(3)
	p.shoot()
	var top := 0.0
	for i in 30:
		await process_frame
		top = maxf(top, p.camera.rotation.x)
	for i in 60:
		await process_frame
	var rest: float = p.camera.rotation.x
	check("recoil kicks up, then mostly settles", top > 0.015 and rest > 0.002 and rest < top * 0.6, "%.3f then %.3f" % [top, rest])

	p.ammo = 0
	p.reload()
	await frames(20)
	p.equip(1)
	await frames(150)
	check("switching guns cancels the reload", p.gun.kind == "rifle" and not p.reloading and p._ammo.pistol == 0)
	p.ammo = 1
	p.reload()
	await frames(175)
	check("the rifle reloads", p.ammo == Gun.SPECS.rifle.mag and not p.reloading)
	p.shoot()
	p.shoot()
	check("the rifle has to work its bolt between shots", p.ammo == Gun.SPECS.rifle.mag - 1)
	await frames(90)
	p.aiming = true
	p.gun.aim_amount = 1.0
	check("aiming the rifle uses the scope", p.scoped())
	r.health = 100.0
	p.set_physics_process(false)
	p.velocity = Vector3.ZERO
	aim_at(p, r, 1.62)
	p.shoot()
	check("a rifle headshot kills", not r.alive)
	m.queue_free()
	await frames(5)
	await _switch_cannot_skip_the_bolt()
	print("\n%s" % ("ALL PASSED" if failures == 0 else "%d FAILED" % failures))
	quit(1 if failures else 0)
