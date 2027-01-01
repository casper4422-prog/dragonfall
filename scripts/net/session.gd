extends Node
## Opt-in two-player ENet session. No existing game nodes are owned by this API.

signal state_changed(state: int)
signal roster_changed(roster: Dictionary)
signal connection_error(message: String)

enum State { OFFLINE, HOSTING, CONNECTING, CONNECTED }

const SERVER_ID := 1
const DEFAULT_PORT := 27570
const MAX_PLAYERS := 2
const CONNECT_TIMEOUT_MS := 5000

var _api := SceneMultiplayer.new()
var _peer: ENetMultiplayerPeer
var _state := State.OFFLINE
var _players: Dictionary[int, bool] = {}
var _connect_deadline := 0
var _closing := false


func _ready() -> void:
	# Separate subtree API keeps ordinary offline gameplay untouched.
	get_tree().set_multiplayer(_api, get_path())
	_api.peer_connected.connect(_on_peer_connected)
	_api.peer_disconnected.connect(_on_peer_disconnected)
	_api.connection_failed.connect(_on_connection_failed)
	_api.server_disconnected.connect(_on_server_disconnected)
	set_process(false)


func _exit_tree() -> void:
	close_session()
	get_tree().set_multiplayer(null, get_path())


func get_state() -> int:
	return _state


func get_local_id() -> int:
	if _state == State.HOSTING or _state == State.CONNECTED:
		return _api.get_unique_id()
	return 0


func get_roster() -> Dictionary[int, bool]:
	# Callers cannot mutate the authoritative roster through this getter.
	return _players.duplicate()


func host(port: int = DEFAULT_PORT, bind_ip: String = "127.0.0.1") -> Error:
	if not is_node_ready():
		return ERR_UNCONFIGURED
	if _state != State.OFFLINE:
		return ERR_ALREADY_IN_USE
	if not _valid_port(port) or (bind_ip != "*" and not bind_ip.is_valid_ip_address()):
		return ERR_INVALID_PARAMETER
	var peer := ENetMultiplayerPeer.new()
	peer.set_bind_ip(bind_ip)
	var err := peer.create_server(port, MAX_PLAYERS - 1)
	if err != OK:
		connection_error.emit("Could not host on port %d (error %d)." % [port, err])
		return err
	_peer = peer
	_api.multiplayer_peer = _peer
	_players[SERVER_ID] = false
	_set_state(State.HOSTING)
	_emit_roster()
	return OK


func join(address: String, port: int = DEFAULT_PORT) -> Error:
	if not is_node_ready():
		return ERR_UNCONFIGURED
	if _state != State.OFFLINE:
		return ERR_ALREADY_IN_USE
	if address.strip_edges().is_empty() or not _valid_port(port):
		return ERR_INVALID_PARAMETER
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address.strip_edges(), port)
	if err != OK:
		connection_error.emit("Could not start joining (error %d)." % err)
		return err
	_peer = peer
	_api.multiplayer_peer = _peer
	_connect_deadline = Time.get_ticks_msec() + CONNECT_TIMEOUT_MS
	_set_state(State.CONNECTING)
	set_process(true)
	return OK


func close_session() -> void:
	if _closing:
		return
	_closing = true
	set_process(false)
	_connect_deadline = 0
	if _peer != null:
		_peer.close()
		_api.multiplayer_peer = null
		_peer = null
	var had_roster := not _players.is_empty()
	_players.clear()
	_closing = false
	_set_state(State.OFFLINE)
	if had_roster:
		_emit_roster()


func set_local_ready(ready: bool) -> Error:
	if _state == State.HOSTING:
		_set_player_ready(SERVER_ID, ready)
		return OK
	if _state != State.CONNECTED:
		return ERR_UNCONFIGURED
	return rpc_id(SERVER_ID, "_request_ready", ready)


func _process(_delta: float) -> void:
	if _state == State.CONNECTING and Time.get_ticks_msec() >= _connect_deadline:
		_fail("Connection or roster handshake timed out.")


func _valid_port(port: int) -> bool:
	return port >= 1 and port <= 65535


func _set_state(next: State) -> void:
	if _state == next:
		return
	_state = next
	state_changed.emit(_state)


func _emit_roster() -> void:
	roster_changed.emit(get_roster())


func _fail(message: String) -> void:
	close_session()
	connection_error.emit(message)


func _on_connection_failed() -> void:
	if not _closing and _state == State.CONNECTING:
		_fail("Could not connect to the host.")


func _on_server_disconnected() -> void:
	if not _closing and (_state == State.CONNECTED or _state == State.CONNECTING):
		_fail("Host disconnected.")


func _on_peer_connected(id: int) -> void:
	if _closing or _state != State.HOSTING or _players.has(id):
		return
	if _players.size() >= MAX_PLAYERS:
		_peer.disconnect_peer(id)
		return
	_players[id] = false
	_publish_roster()


func _on_peer_disconnected(id: int) -> void:
	if not _closing and _state == State.HOSTING and _players.erase(id):
		_publish_roster()


func _set_player_ready(id: int, ready: bool) -> void:
	if not _players.has(id) or _players[id] == ready:
		return
	_players[id] = ready
	_publish_roster()


func _publish_roster() -> void:
	# Only the server calls this; new clients receive the complete snapshot.
	if _state != State.HOSTING:
		return
	if _players.size() > 1:
		_receive_roster.rpc(get_roster())
	_emit_roster()


@rpc("any_peer", "call_remote", "reliable")
func _request_ready(ready: bool) -> void:
	if _state != State.HOSTING:
		return
	# A client can request its own readiness only, never another player's.
	var sender := _api.get_remote_sender_id()
	if sender != SERVER_ID and _players.has(sender):
		_set_player_ready(sender, ready)


@rpc("authority", "call_remote", "reliable")
func _receive_roster(snapshot: Dictionary) -> void:
	if _state != State.CONNECTING and _state != State.CONNECTED:
		return
	if _api.get_remote_sender_id() != SERVER_ID:
		return
	if snapshot.size() != MAX_PLAYERS or not snapshot.has(SERVER_ID):
		return
	if not snapshot.has(_api.get_unique_id()):
		return
	var validated: Dictionary[int, bool] = {}
	for id: Variant in snapshot:
		if not id is int or id < 1 or not snapshot[id] is bool:
			return
		validated[id] = snapshot[id]
	_players = validated
	_connect_deadline = 0
	set_process(false)
	_set_state(State.CONNECTED)
	_emit_roster()
