extends Node
## Session + roster management on top of Godot's high-level multiplayer.
##
## With Steam running, hosting opens a friends-only Steam lobby and everyone
## connects through Steam's relay (see steam_link.gd). Without it (or for LAN
## and the automated tests) it falls back to ENet on a UDP port. Gameplay
## code only talks to `multiplayer` and this roster either way.

signal session_started
signal session_ended(reason: String)
signal connection_failed(reason: String)
signal roster_changed
signal pick_refused(reason: String)
signal voyage_started

const DEFAULT_PORT := 24680
const MAX_CLIENTS := 3  # host + 3 = 4 sailors
const CREW_COLORS: Array[Color] = [
	Color(0.85, 0.33, 0.25),  # brick
	Color(0.25, 0.55, 0.85),  # navy-ish
	Color(0.95, 0.75, 0.2),   # oilskin yellow
	Color(0.35, 0.7, 0.35),   # seasick green
]

## peer_id -> {"name": String, "color": Color, "char": int (-1 until picked),
##             "look": Dictionary (what they're wearing, see Cosmetics)}
var roster: Dictionary = {}
## Set by the host once everyone's picked a sailor and there's a peg leg
## aboard. Until then the tide bell and the engine stay put.
var crew_ready := false
## Tests and command-line hosting skip the crew lobby: everyone gets the next
## free sailor (a peg leg first) and the voyage starts straight away.
var auto_pick := false
## Host only: returns the crew's progress for checking cosmetics are earned
## ({"hauls", "tides", "curios", "whales"}). Set by the world.
var unlock_stats: Callable
var local_name := "Sailor"
## true while the session runs over Steam rather than ENet
var over_steam := false
var _steam_pending := ""  # "host" or "join" while a lobby is being sorted out


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	SteamLink.lobby_ready.connect(_on_steam_lobby_ready)
	SteamLink.lobby_failed.connect(_on_steam_lobby_failed)


## Hosts over Steam when it's running, otherwise over ENet.
func host(port: int = DEFAULT_PORT) -> Error:
	if SteamLink.available:
		_steam_pending = "host"
		SteamLink.host_lobby()
		return OK
	return host_enet(port)


func host_enet(port: int = DEFAULT_PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_CLIENTS)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	over_steam = false
	_start_hosting()
	return OK


func join_steam(lobby_id: int) -> void:
	_steam_pending = "join"
	SteamLink.join_lobby(lobby_id)


func _start_hosting() -> void:
	roster = {}
	roster[1] = _make_entry(local_name, 0)
	crew_ready = false
	if auto_pick:
		roster[1]["char"] = _auto_char()
		crew_ready = true
	session_started.emit()
	roster_changed.emit()


func _on_steam_lobby_ready(peer: MultiplayerPeer) -> void:
	var mode := _steam_pending
	_steam_pending = ""
	multiplayer.multiplayer_peer = peer
	over_steam = true
	if mode == "host":
		_start_hosting()
	# joining: connected_to_server fires once the host answers


func _on_steam_lobby_failed(reason: String) -> void:
	_steam_pending = ""
	connection_failed.emit(reason)


func join(address: String, port: int = DEFAULT_PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	over_steam = false
	return OK


func leave(reason: String = "Left the barge.") -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	_go_offline()
	roster = {}
	crew_ready = false
	SteamLink.leave()
	over_steam = false
	session_ended.emit(reason)


func is_in_session() -> bool:
	var peer := multiplayer.multiplayer_peer
	return peer != null and not peer is OfflineMultiplayerPeer and not roster.is_empty()


## Back to playing alone. An empty peer makes every is_server() and
## get_unique_id() call log an error, and things still ask every frame.
func _go_offline() -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


func player_name(peer_id: int) -> String:
	if roster.has(peer_id):
		return roster[peer_id]["name"]
	return "Someone"


func _make_entry(player_name_in: String, index: int) -> Dictionary:
	var clean := player_name_in.strip_edges().left(16)
	if clean.is_empty():
		clean = "Sailor"
	return {"name": clean, "color": CREW_COLORS[index % CREW_COLORS.size()], "char": -1, "look": {}}


func _on_connected_to_server() -> void:
	SteamLink.joined()
	session_started.emit()
	_register.rpc_id(1, local_name)


func _on_connection_failed() -> void:
	_go_offline()
	SteamLink.leave()
	connection_failed.emit("Couldn't reach the host.")


func _on_server_disconnected() -> void:
	_go_offline()
	roster = {}
	crew_ready = false
	SteamLink.leave()
	session_ended.emit("The host pulled up anchor.")


func _on_peer_connected(id: int) -> void:
	print("Net: peer %d connected" % id)


func _on_peer_disconnected(id: int) -> void:
	if not multiplayer.is_server():
		return
	if roster.erase(id):
		_sync_roster.rpc(roster, crew_ready)
		roster_changed.emit()


@rpc("any_peer", "reliable")
func _register(player_name_in: String) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	roster[id] = _make_entry(player_name_in, roster.size())
	if auto_pick:
		roster[id]["char"] = _auto_char()
	_sync_roster.rpc(roster, crew_ready)
	roster_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _sync_roster(new_roster: Dictionary, is_ready: bool) -> void:
	# a late joiner hears about a voyage that's already under way, not a start
	var first_word := roster.is_empty()
	roster = new_roster
	var was_ready := crew_ready
	crew_ready = is_ready
	roster_changed.emit()
	if is_ready and not was_ready and not first_word:
		voyage_started.emit()


# --- Picking sailors ----------------------------------------------------------------

func character_of(peer_id: int) -> int:
	if roster.has(peer_id):
		return int(roster[peer_id].get("char", -1))
	return -1


func my_character() -> int:
	return character_of(multiplayer.get_unique_id())


## Who has `idx`, or 0 if nobody does.
func holder_of(idx: int) -> int:
	for id in roster.keys():
		if int(roster[id].get("char", -1)) == idx:
			return id
	return 0


func peg_legs_aboard() -> int:
	var n := 0
	for id in roster.keys():
		if Crew.has_peg(int(roster[id].get("char", -1))):
			n += 1
	return n


## Why the voyage can't start yet, or "" if it can.
func start_problem() -> String:
	var waiting := PackedStringArray()
	for id in roster.keys():
		if not Crew.valid(int(roster[id].get("char", -1))):
			waiting.append(str(roster[id]["name"]))
	if not waiting.is_empty():
		return "Waiting on %s to pick a sailor." % ", ".join(waiting)
	if peg_legs_aboard() == 0:
		if roster.size() == 1:
			return "It's the law: sailing alone, you have to be the peg leg."
		return "It's the law: at least one peg leg aboard before we sail."
	return ""


## Ask the host for sailor `idx`. Whatever you last wore comes along too.
func pick_character(idx: int) -> void:
	if multiplayer.is_server():
		_handle_pick(1, idx)
	else:
		_request_character.rpc_id(1, idx)
	var worn: Variant = Settings.get_value("gameplay", "look")
	if worn is Dictionary and not (worn as Dictionary).is_empty() and (worn as Dictionary) != look_of(multiplayer.get_unique_id()):
		set_look(worn)


func look_of(peer_id: int) -> Dictionary:
	if roster.has(peer_id):
		var l: Variant = roster[peer_id].get("look", {})
		if l is Dictionary:
			return l
	return {}


## Put something on from the sea chest. The host drops anything not earned.
func set_look(look: Dictionary) -> void:
	Settings.set_value("gameplay", "look", look)
	Settings.save_settings()
	if multiplayer.is_server():
		_handle_look(1, look)
	else:
		_request_look.rpc_id(1, look)


@rpc("any_peer", "call_remote", "reliable")
func _request_look(look: Dictionary) -> void:
	if multiplayer.is_server():
		_handle_look(multiplayer.get_remote_sender_id(), look)


func _handle_look(id: int, look: Dictionary) -> void:
	if not roster.has(id):
		return
	var stats: Dictionary = unlock_stats.call() if unlock_stats.is_valid() else {}
	roster[id]["look"] = Cosmetics.clean(look, stats)
	_sync_roster.rpc(roster, crew_ready)
	roster_changed.emit()


## Host only: opens the voyage once the crew's sorted.
func start_voyage() -> void:
	if not multiplayer.is_server() or crew_ready:
		return
	if not start_problem().is_empty():
		pick_refused.emit(start_problem())
		return
	crew_ready = true
	_sync_roster.rpc(roster, crew_ready)
	roster_changed.emit()
	voyage_started.emit()


@rpc("any_peer", "call_remote", "reliable")
func _request_character(idx: int) -> void:
	if multiplayer.is_server():
		_handle_pick(multiplayer.get_remote_sender_id(), idx)


func _handle_pick(id: int, idx: int) -> void:
	if not roster.has(id) or not Crew.valid(idx):
		return
	var reason := ""
	var holder := holder_of(idx)
	var old := int(roster[id].get("char", -1))
	if holder != 0 and holder != id:
		reason = "%s already has %s." % [player_name(holder), Crew.display(idx)]
	elif crew_ready and Crew.has_peg(old) and not Crew.has_peg(idx) and peg_legs_aboard() <= 1:
		reason = "You're our only peg leg! Somebody else has to take one first."
	if not reason.is_empty():
		if id == 1:
			pick_refused.emit(reason)
		else:
			_pick_refused.rpc_id(id, reason)
		return
	roster[id]["char"] = idx
	roster[id]["color"] = Crew.CHARACTERS[idx]["color"]
	_sync_roster.rpc(roster, crew_ready)
	roster_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _pick_refused(reason: String) -> void:
	pick_refused.emit(reason)


## The next free sailor, a peg leg first if the crew hasn't got one.
func _auto_char() -> int:
	var want_peg := peg_legs_aboard() == 0
	for pass_i in 2:
		for i in Crew.count():
			if holder_of(i) != 0:
				continue
			if pass_i == 0 and Crew.has_peg(i) != want_peg:
				continue
			return i
	return -1
