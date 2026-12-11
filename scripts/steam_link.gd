extends Node
## Steam: friends, lobbies, invites and the relay connection between crews.
##
## Talks to the GodotSteam extension through Engine.get_singleton() so the
## game still runs (over plain ENet) when Steam isn't running, on CI, or with
## --no-steam on the command line.
##
## Hosting makes a friends-only lobby and puts a SteamMultiplayerPeer on it;
## joining enters the lobby and connects to its owner. Steam's relay handles
## NAT, so nobody forwards ports.

signal lobby_ready(peer: MultiplayerPeer)
signal lobby_failed(reason: String)
## a friend clicked "Join Game" or accepted an invite while we're running
signal invite_accepted(lobby_id: int)

## Valve's public test app (Spacewar). Swap for the real App ID once the
## Steamworks page exists.
const APP_ID := 480
const MAX_MEMBERS := 4
const LOBBY_TYPE_FRIENDS_ONLY := 1
const FRIEND_FLAG_IMMEDIATE := 4
const RESULT_OK := 1
const ENTER_SUCCESS := 1

var available := false
var persona := ""
var my_id := 0
var lobby_id := 0
var init_message := "Steam not started"
var _steam: Object
var _hosting := false
var _launch_lobby := 0
## seconds left for a join to answer before we give up on it
const JOIN_TIMEOUT := 25.0
var _join_t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_args() + OS.get_cmdline_user_args()
	if "--no-steam" in args or "--autotest" in args or DisplayServer.get_name() == "headless":
		init_message = "Steam off for this run"
		return
	for i in args.size():
		if args[i] == "+connect_lobby" and i + 1 < args.size():
			_launch_lobby = int(args[i + 1])
	if not Engine.has_singleton("Steam"):
		init_message = "Steam extension missing"
		return
	_steam = Engine.get_singleton("Steam")
	var result: Dictionary = _steam.call("steamInitEx", APP_ID, false)
	if int(result.get("status", 1)) != 0:
		init_message = str(result.get("verbal", "Steam isn't running"))
		_steam = null
		return
	available = true
	init_message = "Steam ready"
	persona = str(_steam.call("getPersonaName"))
	my_id = int(_steam.call("getSteamID"))
	_steam.connect("lobby_created", _on_lobby_created)
	_steam.connect("lobby_joined", _on_lobby_joined)
	_steam.connect("join_requested", _on_join_requested)
	# warm up the relay network now so the first connection isn't left waiting on it
	if _steam.has_method("initRelayNetworkAccess"):
		_steam.call("initRelayNetworkAccess")
	print("Steam: ready as %s (%d), app %d" % [persona, my_id, APP_ID])
	if _launch_lobby == 0:
		# launched from a friend's "Join Game" while the game was closed
		var line := str(_steam.call("getLaunchCommandLine")) if _steam.has_method("getLaunchCommandLine") else ""
		var parts := line.split(" ", false)
		for i in parts.size():
			if parts[i] == "+connect_lobby" and i + 1 < parts.size():
				_launch_lobby = int(parts[i + 1])


func _process(_delta: float) -> void:
	if available:
		_steam.call("run_callbacks")
	if _join_t > 0.0:
		_join_t -= _delta
		if _join_t <= 0.0:
			print("Steam: join timed out (lobby %d)" % lobby_id)
			leave()
			lobby_failed.emit("No answer from the host's barge. Both of you restart the game and try again; if it keeps happening, the host can invite you from the Esc menu.")


## A lobby id the game was launched to join, once. 0 if none.
func take_launch_lobby() -> int:
	var id := _launch_lobby
	_launch_lobby = 0
	return id


func host_lobby() -> void:
	if not available:
		lobby_failed.emit("Steam isn't running.")
		return
	_hosting = true
	_steam.call("createLobby", LOBBY_TYPE_FRIENDS_ONLY, MAX_MEMBERS)


func join_lobby(id: int) -> void:
	if not available:
		lobby_failed.emit("Steam isn't running.")
		return
	_hosting = false
	print("Steam: joining lobby %d" % id)
	_join_t = JOIN_TIMEOUT
	_steam.call("joinLobby", id)


func in_lobby() -> bool:
	return available and lobby_id != 0


func invite_friends() -> void:
	if in_lobby():
		_steam.call("activateGameOverlayInviteDialog", lobby_id)


func leave() -> void:
	if not available:
		return
	if lobby_id != 0:
		_steam.call("leaveLobby", lobby_id)
	lobby_id = 0
	_steam.call("clearRichPresence")


## Friends who are in a crew right now: [{"name", "lobby"}].
func friends_at_sea() -> Array:
	var out: Array = []
	if not available:
		return out
	var count := int(_steam.call("getFriendCount", FRIEND_FLAG_IMMEDIATE))
	for i in count:
		var friend := int(_steam.call("getFriendByIndex", i, FRIEND_FLAG_IMMEDIATE))
		var game: Dictionary = _steam.call("getFriendGamePlayed", friend)
		if game.is_empty() or int(game.get("id", 0)) != APP_ID:
			continue
		var lobby := int(game.get("lobby", 0))
		if lobby == 0:
			continue
		out.append({"name": str(_steam.call("getFriendPersonaName", friend)), "lobby": lobby})
	return out


## The host's answered: stop the join clock.
func joined() -> void:
	_join_t = 0.0


func _on_lobby_created(result: int, id: int) -> void:
	if result != RESULT_OK:
		_hosting = false
		lobby_failed.emit("Steam couldn't make a lobby (code %d)." % result)
		return
	lobby_id = id
	_steam.call("setLobbyJoinable", id, true)
	_steam.call("setLobbyData", id, "name", "%s's barge" % persona)
	_steam.call("setLobbyData", id, "game", "hold-my-anchor")
	_steam.call("setRichPresence", "connect", "+connect_lobby %d" % id)
	_steam.call("setRichPresence", "status", "Salvaging the flats")
	var peer: MultiplayerPeer = ClassDB.instantiate("SteamMultiplayerPeer")
	var err: int = peer.call("host_with_lobby", id)
	print("Steam: hosting lobby %d -> %d" % [id, err])
	if err != OK:
		leave()
		lobby_failed.emit("Couldn't host on Steam (error %d)." % err)
		return
	lobby_ready.emit(peer)


func _on_lobby_joined(id: int, _permissions: int, _locked: bool, response: int) -> void:
	print("Steam: lobby_joined %d response %d hosting %s" % [id, response, _hosting])
	if _hosting:
		return  # our own lobby: the host side carries on in _on_lobby_created
	if response != ENTER_SUCCESS:
		_join_t = 0.0
		lobby_failed.emit("Couldn't get aboard (the crew may be full, or gone).")
		return
	lobby_id = id
	var peer: MultiplayerPeer = ClassDB.instantiate("SteamMultiplayerPeer")
	var err: int = peer.call("connect_to_lobby", id)
	print("Steam: connect_to_lobby %d -> %d" % [id, err])
	if err != OK:
		_join_t = 0.0
		leave()
		lobby_failed.emit("Couldn't connect to the host (error %d)." % err)
		return
	_steam.call("setRichPresence", "connect", "+connect_lobby %d" % id)
	_steam.call("setRichPresence", "status", "Salvaging the flats")
	lobby_ready.emit(peer)


func _on_join_requested(id: int, _friend: int) -> void:
	invite_accepted.emit(id)
