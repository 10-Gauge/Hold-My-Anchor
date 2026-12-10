extends Node
## Session + roster management on top of Godot's high-level multiplayer.
##
## The prototype connects over ENet (localhost, LAN, or a forwarded port).
## Steam P2P comes later by swapping the peer in host()/join() for a
## SteamMultiplayerPeer from GodotSteam. Gameplay code only talks to
## `multiplayer` and this roster, so nothing else should need to change.

signal session_started
signal session_ended(reason: String)
signal connection_failed(reason: String)
signal roster_changed

const DEFAULT_PORT := 24680
const MAX_CLIENTS := 3  # host + 3 = 4 sailors
const CREW_COLORS: Array[Color] = [
	Color(0.85, 0.33, 0.25),  # brick
	Color(0.25, 0.55, 0.85),  # navy-ish
	Color(0.95, 0.75, 0.2),   # oilskin yellow
	Color(0.35, 0.7, 0.35),   # seasick green
]

## peer_id -> {"name": String, "color": Color}
var roster: Dictionary = {}
var local_name := "Sailor"


func _ready() -> void:
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func host(port: int = DEFAULT_PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_CLIENTS)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	roster = {}
	roster[1] = _make_entry(local_name, 0)
	session_started.emit()
	roster_changed.emit()
	return OK


func join(address: String, port: int = DEFAULT_PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	return OK


func leave(reason: String = "Left the barge.") -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	roster = {}
	session_ended.emit(reason)


func is_in_session() -> bool:
	return multiplayer.multiplayer_peer != null and not roster.is_empty()


func player_name(peer_id: int) -> String:
	if roster.has(peer_id):
		return roster[peer_id]["name"]
	return "Someone"


func _make_entry(player_name_in: String, index: int) -> Dictionary:
	var clean := player_name_in.strip_edges().left(16)
	if clean.is_empty():
		clean = "Sailor"
	return {"name": clean, "color": CREW_COLORS[index % CREW_COLORS.size()]}


func _on_connected_to_server() -> void:
	session_started.emit()
	_register.rpc_id(1, local_name)


func _on_connection_failed() -> void:
	multiplayer.multiplayer_peer = null
	connection_failed.emit("Couldn't reach the host.")


func _on_server_disconnected() -> void:
	multiplayer.multiplayer_peer = null
	roster = {}
	session_ended.emit("The host pulled up anchor.")


func _on_peer_disconnected(id: int) -> void:
	if not multiplayer.is_server():
		return
	if roster.erase(id):
		_sync_roster.rpc(roster)
		roster_changed.emit()


@rpc("any_peer", "reliable")
func _register(player_name_in: String) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	roster[id] = _make_entry(player_name_in, roster.size())
	_sync_roster.rpc(roster)
	roster_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _sync_roster(new_roster: Dictionary) -> void:
	roster = new_roster
	roster_changed.emit()
