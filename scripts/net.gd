extends Node
## Online multiplayer (title screen → GAMEMODE → MULTIPLAYER): the host picks
## levels and a kind of game: a RACE (first to the end wins, stomping a skull
## sends it back) or CO-OP (a team plays the levels together: land on a friend
## for a big boost, a boss beaten by anyone is beaten for everyone, and the next
## level starts once the whole team has reached the exit).
##
## How it connects: everything goes through a free public MQTT server (see
## scripts/mqtt_peer.gd, a Godot MultiplayerPeer), so it works on any network
## and in any browser with nothing to set up. The host is peer 1; players only
## talk to the host, and Godot relays RPCs between players. The PIN is the
## name of the game's topics on that server.
##
## This node is an autoload (`Net`), so its RPCs have the same path on every
## player's game and the connection lives on while scenes change.

const Skins = preload("res://scripts/skins.gd")
const MqttPeer = preload("res://scripts/mqtt_peer.gd")

signal status_changed(text: String)  # what the lobby says it's doing
signal lobby_changed  # players or the picked levels changed
signal failed(reason: String)  # couldn't host or join, or the game was lost
signal stomped(by_id: int)  # another skull stomped yours
signal kill_feed(killer_id: int, victim_id: int)
signal race_over(winner_id: int)  # 0 in co-op: the whole team made it
signal team_changed  # co-op: someone reached the exit (or left)
signal team_boss_beaten(by_id: int)  # co-op: a friend beat the boss of this level
signal rescued_by(by_id: int, at: Vector2)  # co-op: a friend popped your bubble
signal rescue_feed(by_id: int, saved_id: int)

const MAX_PLAYERS := 8
const PIN_LENGTH := 6
const NAME_LENGTH := 12

var brokers: Array = MqttPeer.BROKERS  # tests point this at a local MQTT server
var role := ""  # "", "host" or "client"
var pin := ""
var state := "off"  # off, connecting, lobby, racing, over
## Everyone in the game (you too), by peer id (the host is 1):
## {"name", "skin" (skin id), "custom" (the custom skin), "stage", "kills", "done"}
var players := {}
var kind := "race"  # "race" or "coop" (the host picks it in the lobby)
var levels: Array = []  # the race: level indexes, in order
var stage := 0  # which of `levels` you're on
var winner := 0
var race_start := 0  # Time.get_ticks_msec() when the race started
var last_error := ""  # why the last game ended or couldn't start (the menu shows it)

var _peer: MqttPeer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_host)
	multiplayer.server_disconnected.connect(_on_host_gone)


## Online play works everywhere (it only needs WebSockets).
static func available() -> bool:
	return true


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
	return multiplayer.get_unique_id() if _peer else 0


func me() -> Dictionary:
	return players.get(my_id(), {})


func player_name(id: int) -> String:
	return str(players.get(id, {}).get("name", "???"))


## A player's clan tag ({} = no clan): {n, c, i, crown}, see Clans.tag().
func player_clan(id: int) -> Dictionary:
	return Clans.clean_tag(players.get(id, {}).get("clan", {}))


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
	_new_peer()
	_peer.accept_check = _can_join
	_peer.hosting.connect(func():
		state = "lobby"
		status_changed.emit("")
		lobby_changed.emit())
	_peer.host_game(pin)
	multiplayer.multiplayer_peer = _peer
	players = {1: _my_info()}
	levels = []
	kind = "race"
	status_changed.emit("Making a game...")


func join(join_pin: String) -> void:
	leave()
	role = "client"
	state = "connecting"
	pin = join_pin
	_new_peer()
	_peer.join_game(pin)
	multiplayer.multiplayer_peer = _peer
	status_changed.emit("Looking for game %s..." % pin)


func _new_peer() -> void:
	_peer = MqttPeer.new()
	_peer.brokers = brokers
	_peer.failed.connect(_fail, CONNECT_DEFERRED)  # (not while the peer is polling)


## Who may join (the host asks this for every new player).
func _can_join(_id: int) -> String:
	if state != "lobby":
		if kind == "coop":
			return "That team has already started.\nAsk them for the next game!"
		return "That race has already started.\nAsk for the next one!"
	if players.size() >= MAX_PLAYERS:
		return "That game is full (%d players)." % MAX_PLAYERS
	return ""


## Stops playing online (the others see you leave).
func leave() -> void:
	if _peer:
		_peer.close()
	_peer = null
	multiplayer.multiplayer_peer = null
	role = ""
	state = "off"
	players = {}
	levels = []
	kind = "race"
	stage = 0
	winner = 0


func is_coop() -> bool:
	return kind == "coop"


func _my_info() -> Dictionary:
	return {"name": Game.username, "skin": Game.skin_id,
		"custom": Game.custom_skin if Game.skin_id == Skins.CUSTOM_ID else {},
		"stage": 0, "kills": 0, "done": false, "exit": -1, "clan": Clans.tag()}


## Your custom skin, with your clan's tag tucked in (an older host just ignores it).
func _hello_custom() -> Dictionary:
	var c: Dictionary = Game.custom_skin.duplicate() if Game.skin_id == Skins.CUSTOM_ID else {}
	c["_clan"] = Clans.tag()
	return c


func _fail(reason: String) -> void:
	leave()
	last_error = reason
	failed.emit(reason)


func _on_peer_connected(_id: int) -> void:
	pass  # the new player says hello (_hello) once it's connected


func _on_peer_disconnected(id: int) -> void:
	if not players.has(id):
		return
	players.erase(id)
	if is_host():
		_send_lobby()
		_check_team()  # co-op: the team may be waiting only for them
	lobby_changed.emit()
	team_changed.emit()


func _on_connected_to_host() -> void:
	status_changed.emit("Found the game! Saying hello...")
	_hello.rpc_id(1, Game.username, Game.skin_id, _hello_custom())


func _on_host_gone() -> void:
	if role == "client":
		_fail.call_deferred("The host left the game.")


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
		"stage": 0, "kills": 0, "done": false, "exit": -1, "clan": Clans.clean_tag(custom.get("_clan"))}
	_send_lobby()
	lobby_changed.emit()


## The host picked the kind of game: "race" or "coop".
func set_kind(k: String) -> void:
	if not is_host() or not k in ["race", "coop"]:
		return
	kind = k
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
	if is_host() and _peer:
		_lobby.rpc(players, levels, state, kind)


@rpc("authority", "call_remote", "reliable")
func _lobby(all: Dictionary, race: Array, host_state: String, host_kind: String = "race") -> void:
	kind = host_kind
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
		_start.rpc(levels, kind)


@rpc("authority", "call_local", "reliable")
func _start(race: Array, host_kind: String = "race") -> void:
	levels = race
	kind = host_kind
	stage = 0
	winner = 0
	state = "racing"
	race_start = Time.get_ticks_msec()
	for p in players.values():
		p["stage"] = 0
		p["kills"] = 0
		p["done"] = false
		p["exit"] = -1
	_play_stage()


func _play_stage() -> void:
	Game.mode = "race"
	Game.current_level = int(levels[stage])
	get_tree().paused = false
	get_tree().change_scene_to_file(Game.LEVEL_SCENE)


## You got through the exit portal of a race level.
func stage_done() -> void:
	if state != "racing" or is_coop():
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
## About 10 times a second: where your skull is. `flags`: 1 dead, 2 safe
## (just respawned), 4 slamming. Only skulls in the same race level are drawn.
func send_skull(pos: Vector2, vel: Vector2, facing: float, flags: int, kills: int) -> void:
	if _peer and state == "racing":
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
	if _peer and state == "racing" and players.has(victim):
		_stomp.rpc_id(victim)


@rpc("any_peer", "call_remote", "reliable")
func _stomp() -> void:
	var by := multiplayer.get_remote_sender_id()
	if state == "racing" and players.has(by):
		stomped.emit(by)


## Your skull was stomped and died: tell everyone who did it.
func report_kill(killer: int) -> void:
	if _peer and state == "racing":
		_killed.rpc(killer, my_id())


@rpc("any_peer", "call_local", "reliable")
func _killed(killer: int, victim: int) -> void:
	kill_feed.emit(killer, victim)


# ---------------------------------------------------------------------
#  Co-op: the team moves on together
# ---------------------------------------------------------------------
## How many players are at this level's exit, and how many there are.
func team_at_exit() -> Vector2i:
	var n := 0
	for p in players.values():
		if int(p.get("exit", -1)) >= stage:
			n += 1
	return Vector2i(n, players.size())


func at_exit(id: int) -> bool:
	return int(players.get(id, {}).get("exit", -1)) >= stage


## You reached the exit of this co-op level (you can still run about and help).
func coop_arrived() -> void:
	if _peer and state == "racing" and is_coop():
		_arrived.rpc(stage)


@rpc("any_peer", "call_local", "reliable")
func _arrived(their_stage: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if id == 0:
		id = my_id()
	if not players.has(id):
		return
	players[id]["exit"] = maxi(int(players[id].get("exit", -1)), their_stage)
	team_changed.emit()
	if is_host():
		_check_team()


## The host: everyone's at the exit, so on to the next level (or the end).
func _check_team() -> void:
	if not is_host() or state != "racing" or not is_coop() or players.is_empty():
		return
	for p in players.values():
		if int(p.get("exit", -1)) < stage:
			return
	if stage + 1 < levels.size():
		_next_stage.rpc(stage + 1)
	else:
		_over.rpc(0)


@rpc("authority", "call_local", "reliable")
func _next_stage(next: int) -> void:
	if state != "racing" or next <= stage:
		return
	stage = next
	_play_stage()


## You beat this level's boss: it's beaten for the whole team.
func coop_boss_beaten() -> void:
	if _peer and state == "racing" and is_coop():
		_boss_beaten.rpc(stage)


@rpc("any_peer", "call_remote", "reliable")
func _boss_beaten(their_stage: int) -> void:
	var by := multiplayer.get_remote_sender_id()
	if state == "racing" and their_stage == stage and players.has(by):
		team_boss_beaten.emit(by)


## Co-op: you touched a friend's bubble. They come back where you are.
func rescue(friend: int, at: Vector2) -> void:
	if _peer and state == "racing" and is_coop() and players.has(friend):
		_rescue.rpc_id(friend, stage, at)


@rpc("any_peer", "call_remote", "reliable")
func _rescue(their_stage: int, at: Vector2) -> void:
	var by := multiplayer.get_remote_sender_id()
	if state == "racing" and their_stage == stage and players.has(by):
		rescued_by.emit(by, at)


## Your bubble was popped: tell everyone who saved you.
func report_rescue(by: int) -> void:
	if _peer and state == "racing":
		_saved.rpc(by, my_id())


@rpc("any_peer", "call_local", "reliable")
func _saved(by: int, saved: int) -> void:
	rescue_feed.emit(by, saved)


static func _random_hex(n: int) -> String:
	var s := ""
	for i in n:
		s += "0123456789abcdef"[randi() % 16]
	return s
