extends SceneTree
## One test role per OS process. The Python runner coordinates real loopback sockets.

const Session = preload("res://scripts/net/session.gd")
const WAIT_MS := 10000

var session: Node
var errors: Array[String] = []
var failures := 0
var port := 0
var flag_dir := ""
var default_peer: MultiplayerPeer


func _initialize() -> void:
	_run()


func _check(label: String, passed: bool) -> bool:
	print(("PASS " if passed else "FAIL ") + label)
	if not passed:
		failures += 1
	return passed


func _until(condition: Callable, timeout_ms: int = WAIT_MS) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_ms
	while not condition.call():
		if Time.get_ticks_msec() >= deadline:
			return false
		await process_frame
	return true


func _both_ready() -> bool:
	var roster: Dictionary = session.get_roster()
	return roster.size() == 2 and not roster.values().has(false)


func _allotted_flag(name: String) -> bool:
	return FileAccess.file_exists(flag_dir.path_join(name))


func _finish() -> void:
	session.close_session()
	_check("default multiplayer unchanged", root.multiplayer.multiplayer_peer == default_peer)
	quit(1 if failures else 0)


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	if args.size() != 3:
		push_error("expected ROLE PORT FLAG_DIR")
		quit(2)
		return
	port = args[1].to_int()
	flag_dir = args[2]
	default_peer = root.multiplayer.multiplayer_peer
	session = Session.new()
	session.name = "NetworkSession"
	root.add_child(session)
	session.connection_error.connect(func(message: String): errors.append(message))
	if args[0] == "host":
		await _host()
	elif args[0] == "guest" or args[0] == "rejoin":
		await _guest(args[0])
	elif args[0] == "overflow" or args[0] == "absent":
		await _reject(args[0])
	else:
		_check("known role", false)
	_finish()


func _host() -> void:
	_check("invalid port rejected", session.host(0) == ERR_INVALID_PARAMETER)
	_check("invalid bind address rejected", session.host(port, "nope") == ERR_INVALID_PARAMETER)
	if not _check("host listens", session.host(port) == OK):
		return
	_check("host ID is 1", session.get_local_id() == 1)
	_check("host initially alone and not ready", session.get_roster() == {1: false})
	_check("duplicate start rejected", session.host(port) == ERR_ALREADY_IN_USE)
	var copied: Dictionary = session.get_roster()
	copied[1] = true
	_check("roster getter returns copy", not session.get_roster()[1])
	print("HOST_LISTENING")
	if not _check("guest connected", await _until(func(): return session.get_roster().size() == 2)):
		return
	var ids: Array = session.get_roster().keys()
	var first: int = ids[0] if ids[0] != 1 else ids[1]
	_check("guest begins unready", session.get_roster()[first] == false)
	_check("host sets readiness", session.set_local_ready(true) == OK)
	if not _check("received guest readiness RPC", await _until(_both_ready)):
		return
	print("HOST_BOTH_READY")
	if not _check("still exactly two peers during capacity check",
			await _until(func(): return _allotted_flag("capacity_checked"))):
		return
	_check("third connection did not alter roster", session.get_roster().size() == 2 and _both_ready())
	print("HOST_CAPACITY_OK")
	if not _check("guest departure removed roster entry",
			await _until(func(): return session.get_roster().size() == 1)):
		return
	_check("host readiness survived guest leave", session.get_roster() == {1: true})
	print("HOST_GUEST_LEFT")
	if not _check("new guest admitted after departure", await _until(func(): return session.get_roster().size() == 2)):
		return
	if not _check("second guest sets readiness", await _until(_both_ready)):
		return
	print("HOST_REJOIN_READY")
	if not _check("host shutdown coordinated", await _until(func(): return _allotted_flag("stop_host"))):
		return
	session.close_session()
	_check("host close clears state and roster", session.get_state() == Session.State.OFFLINE and session.get_roster().is_empty())
	_check("host experienced no connection errors", errors.is_empty())


func _guest(role: String) -> void:
	_check("offline readiness rejected", session.set_local_ready(true) == ERR_UNCONFIGURED)
	_check("empty host rejected", session.join("", port) == ERR_INVALID_PARAMETER)
	if not _check("guest begins joining", session.join("127.0.0.1", port) == OK):
		return
	_check("duplicate join rejected", session.join("127.0.0.1", port) == ERR_ALREADY_IN_USE)
	if not _check("guest receives authoritative roster",
			await _until(func(): return session.get_state() == Session.State.CONNECTED)):
		return
	var id: int = session.get_local_id()
	_check("distinct ID and matching roster", id > 1 and session.get_roster().size() == 2
		and session.get_roster().has(1) and session.get_roster().has(id))
	_check("initial guest readiness false", not session.get_roster()[id])
	_check("guest requests own readiness", session.set_local_ready(true) == OK)
	if not _check("host broadcasts both ready", await _until(_both_ready)):
		return
	print("GUEST_BOTH_READY" if role == "guest" else "REJOIN_BOTH_READY")
	if role == "guest":
		if not _check("waited for host to check capacity", await _until(func(): return _allotted_flag("release_guest"))):
			return
		session.close_session()
		_check("guest close clears roster", session.get_state() == Session.State.OFFLINE and session.get_roster().is_empty())
		_check("guest experienced no connection errors", errors.is_empty())
	else:
		if not _check("server close detected", await _until(func(): return not errors.is_empty())):
			return
		_check("host departure clears guest roster", session.get_state() == Session.State.OFFLINE and session.get_roster().is_empty())
		_check("guest reported host disconnection", errors[0] == "Host disconnected.")


func _reject(role: String) -> void:
	if not _check(role + " starts connecting", session.join("127.0.0.1", port) == OK):
		return
	if not _check(role + " reports rejection/timeout", await _until(func(): return not errors.is_empty() or session.get_state() == Session.State.CONNECTED)):
		return
	_check(role + " never joined", session.get_state() == Session.State.OFFLINE and session.get_roster().is_empty())
	_check(role + " produced a connection error", not errors.is_empty())
