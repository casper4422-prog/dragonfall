# Task 8: two-player network foundation

This is a standalone Godot 4.8 ENet host/join and player-presence proof, not a
playable online raid. It intentionally leaves the original offline game,
project configuration, player, rival, island and main scene unchanged. The host
is one player and the guest is the second; the third connection is not admitted.

## Run the proof

From the repository root, with Godot 4.8 and Python 3.9+ on PATH:

    godot --headless --path . --import
    python tests/run_network_test.py

If Godot has a different executable name or location, use
`python tests/run_network_test.py --godot /path/to/godot`.

The runner uses real, separate Godot operating-system processes and an ephemeral
UDP port on 127.0.0.1. It starts a host and guest, verifies the shared roster
and guest readiness RPC, attempts a third connection, releases the guest,
admits another guest, closes the host, and tests a connection to an absent
server. It fails on any failed assertion, script error or nonzero child exit,
and cleans up the processes. No external services or packages are required.

Normal solo smoke test:

    godot --headless --fixed-fps 60 --path . --script res://tests/smoke_test.gd

## Manual two-terminal proof

Host (terminal 1):

    godot --headless --path . --script res://scripts/net/session_demo.gd -- host 27570

Guest (terminal 2, within 90 seconds):

    godot --headless --path . --script res://scripts/net/session_demo.gd -- join 127.0.0.1 27570

Both print their own peer ID and the same two-entry roster (peer ID: ready).
The demo automatically marks each local player ready and closes after 90
seconds (a guest also exits when its host closes); it has no graphical UI.

For an explicitly trusted LAN test on two computers, the host can specify
its actual LAN IP as the bind argument and the guest can use that IP instead
of loopback. Both computers must run the same code. UDP 27570 must be permitted
on the trusted local network by the host's operating system; no firewall
changes, port forwarding or public network setup are required for loopback.
Do not expose this prototype to the public Internet: ENet session IDs are
not authenticated accounts, and this proof does not provide authentication,
encryption, matchmaking or relay/NAT traversal. The LAN/further network path
has not been verified; only separate local processes have been tested.

## Integration contract for Claude

- `scripts/net/session.gd` extends Node. Create it only when explicitly
  initiating an online session. Both peers must use an identically named
  network subtree, with the same RPC paths and script version.
- The node installs its own SceneMultiplayer at its subtree path,
  leaving the existing scene's default MultiplayerAPI untouched. Online-only
  systems that need this API should live under this subtree. No autoload.
- `host(port, bind_ip)` and `join(address, port)` return Error. OK from join
  means initiation, not successful connection. Wait for CONNECTED state,
  which requires a valid server roster (handshake deadline: five seconds).
  Host binds to loopback by default and accepts at most one guest.
- `close_session()` is idempotent, removes the transport and clears local
  roster; `state_changed(state)`, `roster_changed(roster)` and
  `connection_error(message)` are the notification hooks.
- `get_local_id()` returns 1 for host, the actual peer ID for a connected
  guest, and 0 otherwise. `get_roster()` returns a defensive copy of
  peer-ID → ready-bool. Only the host mutates roster truth and sends snapshots.
- `set_local_ready(bool)` is a reliable guest→host request; the host derives
  sender identity from the RPC rather than trusting a supplied ID. A client
  cannot set another player's readiness through that RPC. The host's
  snapshots use authority-only reliable RPC. No game movement is trusted
  or replicated by this proof.
- A graceful guest departure frees the slot; a host departure or connection
  failure clears the guest state and surfaces an error. Peer IDs are
  temporary for each connection, not persistent identities.

## Test results (2027-01-01)

Godot 4.8.stable.official.6b1d9928d; Linux headless.
57 networking assertions passed on two consecutive full runs; manual
two-terminal demo confirmed both peer IDs and both ready values. All 11
existing gameplay smoke tests passed. No gameplay source changes or
rendered graphics. This is loopback verification, not a LAN/WAN playtest.

## Deferred, not in task 8

- Real player spawning, predicted movement, input replication and interpolation
- Server-authoritative damage, death, inventory, match state and extraction
- Lobby UI, authentication, reconnect grace/identity, abuse and latency handling
- 16-player capacity, AI fill, dedicated hosting and deployment
- Networked dragon and island simulation

Do not wire a second copy of the offline controller directly into the raid
until the lead engineer agrees on the simulation/authority contract. Keep
the existing solo match as the offline entry point.
