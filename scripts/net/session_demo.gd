extends SceneTree
## Standalone console demonstration; never changes the main game scene.

const Session = preload("res://scripts/net/session.gd")
const DEMO_DURATION := 90.0

var _session: Node
var _failed := false
var _joined_once := false


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or (args[0] != "host" and args[0] != "join"):
		print("Usage: host [port] [bind_ip] | join [address] [port]")
		quit(2)
		return
	_session = Session.new()
	_session.name = "NetworkSession"
	root.add_child(_session)
	_session.roster_changed.connect(func(roster: Dictionary): print("Roster (peer ID: ready): ", roster))
	_session.connection_error.connect(_on_error)
	_session.state_changed.connect(_on_state)
	var err: Error
	if args[0] == "host":
		var port := args[1].to_int() if args.size() > 1 else Session.DEFAULT_PORT
		var bind_ip := args[2] if args.size() > 2 else "127.0.0.1"
		err = _session.host(port, bind_ip)
		if err == OK:
			print("Host listening on ", bind_ip, ":", port, " (UDP)")
	else:
		var address := args[1] if args.size() > 1 else "127.0.0.1"
		var port := args[2].to_int() if args.size() > 2 else Session.DEFAULT_PORT
		err = _session.join(address, port)
		if err == OK:
			print("Joining ", address, ":", port)
	if err != OK:
		print("Session could not start: ", error_string(err))
		_session.close_session()
		quit(1)
		return
	print("Demo closes automatically after 90 seconds.")
	await create_timer(DEMO_DURATION).timeout
	_session.close_session()
	quit(1 if _failed else 0)


func _on_state(state: int) -> void:
	if state == Session.State.HOSTING or state == Session.State.CONNECTED:
		_joined_once = state == Session.State.CONNECTED
		print("Local player ID: ", _session.get_local_id())
		# Wait until the initial roster notification is finished.
		_session.set_local_ready.call_deferred(true)
	elif state == Session.State.OFFLINE:
		print("Session offline")


func _on_error(message: String) -> void:
	_failed = not (_joined_once and message == "Host disconnected.")
	print("Session ended: ", message)
	# A deferred quit lets the current multiplayer signal finish cleanly.
	quit.call_deferred(1 if _failed else 0)
