extends Node
## Online multiplayer (title screen → GAMEMODE → MULTIPLAYER): a race through
## levels the host picks, where skulls can stomp each other.
##
## How it connects: players talk straight to the host's browser with WebRTC
## (Godot's WebRTCMultiplayerPeer: the host is peer 1, everyone else only
## connects to the host, and Godot relays RPCs between them). To find each
## other, browsers first swap a few messages through a free public "signaling"
## server, the PeerJS cloud server (SIGNAL_URL). The host signs in there as
## ID_PREFIX + its PIN, so joining a PIN means "send an offer to that name".
## Nothing about the game goes through that server, only the connection setup.
##
## This node is an autoload (`Net`), so its RPCs have the same path on every
## player's game and the connection lives on while scenes change.

const Skins = preload("res://scripts/skins.gd")

signal status_changed(text: String)  # what the lobby says it's doing
signal lobby_changed  # players or the picked levels changed
signal failed(reason: String)  # couldn't host or join, or the game was lost
signal stomped(by_id: int)  # another skull stomped yours
signal kill_feed(killer_id: int, victim_id: int)
signal race_over(winner_id: int)

## The PeerJS cloud server: free, no account. Messages are JSON like
## {"type": "OFFER", "dst": <their id>, "payload": {...}}; the server adds "src".
const SIGNAL_URL := "wss://0.peerjs.com:443/peerjs?key=peerjs"
const ID_PREFIX := "skullrun-race-"
const HEARTBEAT := 5.0  # the server drops sockets that don't ping
const JOIN_TIMEOUT := 20.0
## STUN finds your public address; the TURN servers (PeerJS's free ones) pass
## the game through when two networks can't reach each other directly.
const ICE := {"iceServers": [
	{"urls": ["stun:stun.l.google.com:19302"]},
	{"urls": ["turn:eu-0.turn.peerjs.com:3478", "turn:us-0.turn.peerjs.com:3478"],
		"username": "peerjs", "credential": "peerjsp"},
]}
const MAX_PLAYERS := 8
const PIN_LENGTH := 6
const NAME_LENGTH := 12

var signal_url := SIGNAL_URL  # tests point this at a local PeerJS server
var role := ""  # "", "host" or "client"
var pin := ""
var state := "off"  # off, connecting, lobby, racing, over
## Everyone in the game (you too), by peer id (the host is 1):
## {"name", "skin" (skin id), "custom" (the custom skin), "stage", "kills", "done"}
var players := {}
var levels: Array = []  # the race: level indexes, in order
var stage := 0  # which of `levels` you're on
var winner := 0
var race_start := 0  # Time.get_ticks_msec() when the race started
var last_error := ""  # why the last game ended or couldn't start (the menu shows it)

var _ws: WebSocketPeer
var _ws_open := false
var _my_signal_id := ""
var _heartbeat := 0.0
var _join_time := 0.0
var _rtc: WebRTCMultiplayerPeer
var _host_conn: WebRTCPeerConnection  # a client's connection to the host
var _conns := {}  # the host's connections, by their signaling id: [peer id, connection]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_host)
	multiplayer.server_disconnected.connect(_on_host_gone)


## False where WebRTC isn't there (desktop builds without the WebRTC plugin).
static func available() -> bool:
	return OS.get_name() == "Web" or WebRTCPeerConnection.new().initialize({}) == OK


## A username: letters, numbers, spaces, - and _, at most NAME_LENGTH long.
static func clean_name(text: String) -> String:
	var out := ""
	for ch in text.strip_edges():
		var ok := (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9") \
			or ch in [" ", "-", "_"]
		if ok and not (ch == " " and out.ends_with(" ")):
			out += ch
	return out.strip_edges().left(NAME_LENGTH).strip_edges()


func is_host() -> bool:
	return role == "host"


func my_id() -> int:
	return multiplayer.get_unique_id() if _rtc else 0


func me() -> Dictionary:
	return players.get(my_id(), {})


func player_name(id: int) -> String:
	return str(players.get(id, {}).get("name", "???"))


## The skin a player is wearing (see Game.current_skin()).
func player_skin(id: int) -> Dictionary:
	var p: Dictionary = players.get(id, {})
	var skin_id := str(p.get("skin", "classic"))
	if skin_id == Skins.CUSTOM_ID:
		return Skins.clean_custom(p.get("custom", {}))
	var s := Skins.find(skin_id)
	return s if not s.is_empty() else Skins.SKINS[0]


func race_time() -> float:
	return (Time.get_ticks_msec() - race_start) / 1000.0


# ---------------------------------------------------------------------
#  Hosting and joining
# ---------------------------------------------------------------------
func host() -> void:
	leave()
	role = "host"
	state = "connecting"
	pin = ""
	for i in PIN_LENGTH:
		pin += str(randi_range(1 if i == 0 else 0, 9))
	_rtc = WebRTCMultiplayerPeer.new()
	_rtc.create_server()
	multiplayer.multiplayer_peer = _rtc
	players = {1: _my_info()}
	levels = []
	_open_signaling(ID_PREFIX + pin)
	status_changed.emit("Making a game...")


func join(join_pin: String) -> void:
	leave()
	role = "client"
	state = "connecting"
	pin = join_pin
	_join_time = 0.0
	_rtc = WebRTCMultiplayerPeer.new()
	_rtc.create_client(randi_range(2, 2147483646))
	multiplayer.multiplayer_peer = _rtc
	_open_signaling(ID_PREFIX + "p-" + _random_hex(12))
	status_changed.emit("Looking for game %s..." % pin)


## Stops playing online (the others see you leave).
func leave() -> void:
	if _ws:
		_ws.close()
	_ws = null
	_ws_open = false
	_conns.clear()
	if _host_conn:
		_host_conn.close()
	_host_conn = null
	if _rtc:
		_rtc.close()
	_rtc = null
	multiplayer.multiplayer_peer = null
	role = ""
	state = "off"
	players = {}
	levels = []
	stage = 0
	winner = 0


func _my_info() -> Dictionary:
	return {"name": Game.username, "skin": Game.skin_id,
		"custom": Game.custom_skin if Game.skin_id == Skins.CUSTOM_ID else {},
		"stage": 0, "kills": 0, "done": false}


func _fail(reason: String) -> void:
	leave()
	last_error = reason
	failed.emit(reason)


func _process(delta: float) -> void:
	if role == "client" and state == "connecting":
		_join_time += delta
		if _join_time > JOIN_TIMEOUT:
			_fail("Couldn't connect to game %s.\nCheck the PIN, or try again." % pin)
			return
	if _ws == null:
		return
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			while _ws and _ws.get_available_packet_count() > 0:
				_on_signal(_ws.get_packet().get_string_from_utf8())
			_heartbeat -= delta
			if _ws and _heartbeat <= 0.0:
				_heartbeat = HEARTBEAT
				_send_signal({"type": "HEARTBEAT"})
		WebSocketPeer.STATE_CLOSED:
			_ws = null
			if not _ws_open or state == "connecting":
				_fail("Couldn't reach the internet game server.\nTry again in a moment.")
			elif is_host() and state == "lobby":
				# lost the game server: nobody new can join, but keep the game going
				_open_signaling(ID_PREFIX + pin)


func _open_signaling(id: String) -> void:
	_my_signal_id = id
	_ws_open = false
	_heartbeat = HEARTBEAT
	_ws = WebSocketPeer.new()
	var url := "%s&id=%s&token=%s&version=1.5.5" % [signal_url, id.uri_encode(), _random_hex(10)]
	if _ws.connect_to_url(url) != OK:
		_ws = null
		_fail("Couldn't reach the internet game server.")


func _send_signal(msg: Dictionary) -> void:
	if _ws and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(msg))


func _on_signal(text: String) -> void:
	var msg = JSON.parse_string(text)
	if typeof(msg) != TYPE_DICTIONARY:
		return
	var type := str(msg.get("type", ""))
	var src := str(msg.get("src", ""))
	var payload = msg.get("payload", {})
	if typeof(payload) != TYPE_DICTIONARY:
		payload = {}
	match type:
		"OPEN":
			_ws_open = true
			if is_host():
				state = "lobby"
				status_changed.emit("")
				lobby_changed.emit()
			else:
				_start_offer()
		"ID-TAKEN":
			if is_host():
				host()  # someone else has that PIN right now: pick another
			else:
				join(pin)
		"ERROR":
			_fail("The internet game server said no.\nTry again in a moment.")
		"OFFER":
			if is_host():
				_on_offer(src, payload)
		"ANSWER":
			if not is_host() and _host_conn:
				if payload.has("error"):
					_fail(str(payload["error"]))
				else:
					_host_conn.set_remote_description("answer", str(payload.get("sdp", "")))
		"CANDIDATE":
			var conn: WebRTCPeerConnection = _host_conn
			if is_host():
				conn = _conns[src][1] if _conns.has(src) else null
			if conn and payload.has("name"):
				conn.add_ice_candidate(str(payload.get("media", "")), int(payload.get("index", 0)),
					str(payload["name"]))
		"EXPIRE", "LEAVE":
			if not is_host() and state == "connecting" and src == ID_PREFIX + pin:
				_fail("There's no game with the PIN %s." % pin)


## A client: offer a connection to the host.
func _start_offer() -> void:
	var host_id := ID_PREFIX + pin
	_host_conn = WebRTCPeerConnection.new()
	if _host_conn.initialize(ICE) != OK:
		_fail("Online play doesn't work here.\nPlay in a web browser!")
		return
	_host_conn.session_description_created.connect(func(type: String, sdp: String):
		_host_conn.set_local_description(type, sdp)
		_send_signal({"type": "OFFER", "dst": host_id,
			"payload": {"sdp": sdp, "peer": multiplayer.get_unique_id()}}))
	_host_conn.ice_candidate_created.connect(func(media: String, index: int, cname: String):
		_send_signal({"type": "CANDIDATE", "dst": host_id,
			"payload": {"media": media, "index": index, "name": cname}}))
	_rtc.add_peer(_host_conn, 1)
	_host_conn.create_offer()


## The host: someone wants to join.
func _on_offer(src: String, payload: Dictionary) -> void:
	var peer := int(payload.get("peer", 0))
	var refuse := ""
	if state != "lobby":
		refuse = "That race has already started.\nAsk for the next one!"
	elif players.size() >= MAX_PLAYERS:
		refuse = "That game is full (%d players)." % MAX_PLAYERS
	elif peer < 2 or players.has(peer) or _rtc.has_peer(peer):
		refuse = "Couldn't join. Try again!"
	if refuse != "":
		_send_signal({"type": "ANSWER", "dst": src, "payload": {"error": refuse}})
		return
	var conn := WebRTCPeerConnection.new()
	if conn.initialize(ICE) != OK:
		return
	conn.session_description_created.connect(func(type: String, sdp: String):
		conn.set_local_description(type, sdp)
		_send_signal({"type": "ANSWER", "dst": src, "payload": {"sdp": sdp}}))
	conn.ice_candidate_created.connect(func(media: String, index: int, cname: String):
		_send_signal({"type": "CANDIDATE", "dst": src,
			"payload": {"media": media, "index": index, "name": cname}}))
	_conns[src] = [peer, conn]
	_rtc.add_peer(conn, peer)
	conn.set_remote_description("offer", str(payload.get("sdp", "")))


func _on_peer_connected(_id: int) -> void:
	pass  # the new player says hello (_hello) once it's connected


func _on_peer_disconnected(id: int) -> void:
	for key in _conns.keys():
		if _conns[key][0] == id:
			_conns.erase(key)
	if not players.has(id):
		return
	players.erase(id)
	if is_host():
		_send_lobby()
	lobby_changed.emit()


func _on_connected_to_host() -> void:
	# the signaling server isn't needed any more
	if _ws:
		_ws.close()
	_ws = null
	_hello.rpc_id(1, Game.username, Game.skin_id,
		Game.custom_skin if Game.skin_id == Skins.CUSTOM_ID else {})


func _on_host_gone() -> void:
	if role == "client":
		_fail("The host left the game.")


# ---------------------------------------------------------------------
#  The lobby
# ---------------------------------------------------------------------
@rpc("any_peer", "call_remote", "reliable")
func _hello(pname: String, skin: String, custom: Dictionary) -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	var nick := clean_name(pname)
	if nick == "":
		nick = "Skull"
	# two players with the same name: the second one gets a number
	var taken := []
	for p in players.values():
		taken.append(str(p["name"]).to_lower())
	var n := 2
	var base := nick.left(NAME_LENGTH - 2)
	while nick.to_lower() in taken:
		nick = "%s %d" % [base, n]
		n += 1
	players[id] = {"name": nick, "skin": skin if Skins.exists(skin) else "classic",
		"custom": Skins.clean_custom(custom) if skin == Skins.CUSTOM_ID else {},
		"stage": 0, "kills": 0, "done": false}
	_send_lobby()
	lobby_changed.emit()


## The host picked levels for the race (in order).
func set_levels(list: Array) -> void:
	if not is_host():
		return
	levels = list.duplicate()
	_send_lobby()
	lobby_changed.emit()


func _send_lobby() -> void:
	if is_host() and _rtc:
		_lobby.rpc(players, levels, state)


@rpc("authority", "call_remote", "reliable")
func _lobby(all: Dictionary, race: Array, host_state: String) -> void:
	# keep what we know about where everyone's skull is
	for id in all:
		if players.has(id):
			for key in ["pos", "vel", "facing", "flags", "seen"]:
				if players[id].has(key):
					all[id][key] = players[id][key]
	players = all
	levels = race
	if state == "connecting":
		state = "lobby"
		status_changed.emit("")
	elif host_state == "lobby" and state == "over":
		state = "lobby"
	lobby_changed.emit()


## The host presses START.
func start_race() -> void:
	if is_host() and not levels.is_empty():
		_start.rpc(levels)


@rpc("authority", "call_local", "reliable")
func _start(race: Array) -> void:
	levels = race
	stage = 0
	winner = 0
	state = "racing"
	race_start = Time.get_ticks_msec()
	for p in players.values():
		p["stage"] = 0
		p["kills"] = 0
		p["done"] = false
	_play_stage()


func _play_stage() -> void:
	Game.mode = "race"
	Game.current_level = int(levels[stage])
	get_tree().paused = false
	get_tree().change_scene_to_file(Game.LEVEL_SCENE)


## You got through the exit portal of a race level.
func stage_done() -> void:
	if state != "racing":
		return
	if stage + 1 < levels.size():
		stage += 1
		_play_stage()
	else:
		me()["done"] = true
		_finished.rpc_id(1)


@rpc("any_peer", "call_local", "reliable")
func _finished() -> void:
	if not is_host() or state != "racing":
		return
	var id := multiplayer.get_remote_sender_id()
	if id == 0:
		id = 1
	_over.rpc(id)


@rpc("authority", "call_local", "reliable")
func _over(winner_id: int) -> void:
	state = "over"
	winner = winner_id
	race_over.emit(winner_id)


## The host, after a race: everyone goes back to the lobby.
func back_to_lobby() -> void:
	if is_host():
		_to_lobby.rpc()


@rpc("authority", "call_local", "reliable")
func _to_lobby() -> void:
	state = "lobby"
	stage = 0
	if is_host():
		_send_lobby()
	Game.goto_multiplayer()


# ---------------------------------------------------------------------
#  Racing: where your skull is, and stomping each other
# ---------------------------------------------------------------------
## About 20 times a second: where your skull is. `flags`: 1 dead, 2 safe
## (just respawned), 4 slamming. Only skulls in the same race level are drawn.
func send_skull(pos: Vector2, vel: Vector2, facing: float, flags: int, kills: int) -> void:
	if _rtc and state == "racing":
		var p := me()
		p["stage"] = stage
		p["kills"] = kills
		_skull.rpc(stage, pos, vel, facing, flags, kills)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _skull(their_stage: int, pos: Vector2, vel: Vector2, facing: float, flags: int, kills: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not players.has(id):
		return
	var p: Dictionary = players[id]
	p["stage"] = their_stage
	p["kills"] = kills
	p["pos"] = pos
	p["vel"] = vel
	p["facing"] = facing
	p["flags"] = flags
	p["seen"] = Time.get_ticks_msec()


## You landed on someone: they lose their life.
func stomp(victim: int) -> void:
	if _rtc and state == "racing" and players.has(victim):
		_stomp.rpc_id(victim)


@rpc("any_peer", "call_remote", "reliable")
func _stomp() -> void:
	var by := multiplayer.get_remote_sender_id()
	if state == "racing" and players.has(by):
		stomped.emit(by)


## Your skull was stomped and died: tell everyone who did it.
func report_kill(killer: int) -> void:
	if _rtc and state == "racing":
		_killed.rpc(killer, my_id())


@rpc("any_peer", "call_local", "reliable")
func _killed(killer: int, victim: int) -> void:
	kill_feed.emit(killer, victim)


static func _random_hex(n: int) -> String:
	var s := ""
	for i in n:
		s += "0123456789abcdef"[randi() % 16]
	return s
