extends MultiplayerPeerExtension
## The multiplayer connection (see scripts/net.gd): a Godot MultiplayerPeer that
## sends everything through a free public MQTT server over a secure WebSocket,
## so it works on every network (home Wi-Fi, phones, school) and in every
## browser, with nothing to set up. MQTT is "post a message on a topic, and
## everyone listening to that topic gets it".
##
## Topics, for a game with PIN 123456 (TOPIC_ROOT/123456/...):
##   h          to the host (every player posts here; only the host listens)
##   c/<id>     to one player (the host posts here)
##   all        to everyone (the host posts here; every player listens)
## Godot's server relay takes care of player-to-player RPCs (they go via the host).
##
## A message is [kind u8][from u32][except u32][channel u8][mode u8][data...].
## `except` (broadcasts only) is a player who must ignore it (Godot sends
## "everyone but X" when it relays).

signal hosting  # the host is on the server and players can join
signal failed(reason: String)  # couldn't host or join (the reason is shown to the player)

## Public MQTT servers (WebSocket, TLS), tried in this order. A player joining
## tries each one until it finds the host.
const BROKERS := [
	"wss://broker.emqx.io:8084/mqtt",
	"wss://broker.hivemq.com:8884/mqtt",
]
const TOPIC_ROOT := "skullrun/race/v1/"
const KEEPALIVE := 30  # MQTT keepalive (seconds)
const PING_EVERY := 2.0  # "still here" messages between the host and each player
const SILENT_LIMIT := 12.0  # no word for this long = gone
const BROKER_TIMEOUT := 6.0  # connecting to one MQTT server
const ANSWER_TIMEOUT := 4.0  # waiting for the host to say welcome (per server)

enum Kind { HELLO = 1, WELCOME, REFUSE, DATA, BYE, PING }

var brokers: Array = BROKERS  # tests point this at a local MQTT server
## Called (with the joining peer id) when someone asks to join; returns "" to
## let them in, or the reason they can't join.
var accept_check: Callable

var _ws: WebSocketPeer
var _broker := -1  # index in `brokers`
var _said_connect := false  # sent MQTT CONNECT on this socket
var _mqtt_ready := false
var _in := PackedByteArray()  # bytes received but not read yet (MQTT packets can be split)
var _pin := ""
var _host := false
var _id := 0
var _status := CONNECTION_DISCONNECTED
var _peers := {}  # host: player id -> seconds since we last heard from them
var _host_silent := 0.0
var _ping := 0.0
var _keepalive := 0.0
var _wait := 0.0  # time spent on the current connection step
var _found_a_server := false
var _target := 0
var _channel := 0
var _mode := TRANSFER_MODE_RELIABLE
var _queue: Array = []  # [data, from, channel, mode]
var _refuse_new := false


func host_game(pin: String) -> void:
	_pin = pin
	_host = true
	_id = 1
	_status = CONNECTION_CONNECTING
	_next_broker()


func join_game(pin: String) -> void:
	_pin = pin
	_host = false
	_id = randi_range(2, 2147483646)
	_status = CONNECTION_CONNECTING
	_next_broker()


func broker_name() -> String:
	return str(brokers[_broker]).get_slice("/", 2).get_slice(":", 0) if _broker >= 0 else ""


# ---------------------------------------------------------------------
#  MultiplayerPeer
# ---------------------------------------------------------------------
func _get_unique_id() -> int:
	return _id


func _is_server() -> bool:
	return _host


func _is_server_relay_supported() -> bool:
	return true


func _get_connection_status() -> MultiplayerPeer.ConnectionStatus:
	return _status


func _set_target_peer(peer: int) -> void:
	_target = peer


func _set_transfer_channel(channel: int) -> void:
	_channel = channel


func _get_transfer_channel() -> int:
	return _channel


func _set_transfer_mode(mode: MultiplayerPeer.TransferMode) -> void:
	_mode = mode


func _get_transfer_mode() -> MultiplayerPeer.TransferMode:
	return _mode


func _set_refuse_new_connections(enable: bool) -> void:
	_refuse_new = enable


func _is_refusing_new_connections() -> bool:
	return _refuse_new


func _get_max_packet_size() -> int:
	return 1 << 16


func _get_available_packet_count() -> int:
	return _queue.size()


func _get_packet_peer() -> int:
	return _queue[0][1] if not _queue.is_empty() else 0


func _get_packet_channel() -> int:
	return _queue[0][2] if not _queue.is_empty() else 0


func _get_packet_mode() -> MultiplayerPeer.TransferMode:
	return _queue[0][3] if not _queue.is_empty() else TRANSFER_MODE_RELIABLE


func _get_packet_script() -> PackedByteArray:
	if _queue.is_empty():
		return PackedByteArray()
	return _queue.pop_front()[0]


func _put_packet_script(data: PackedByteArray) -> Error:
	if _status != CONNECTION_CONNECTED:
		return ERR_UNCONFIGURED
	if not _host:
		_send("h", Kind.DATA, 0, data)  # players only ever talk to the host
	elif _target > 0:
		_send("c/%d" % _target, Kind.DATA, 0, data)
	else:
		_send("all", Kind.DATA, -_target, data)  # 0 = everyone, -X = everyone but X
	return OK


func _disconnect_peer(peer: int, _force: bool) -> void:
	if _host and _peers.has(peer):
		_send("c/%d" % peer, Kind.BYE)
		_drop(peer)


func _close() -> void:
	if _ws and _mqtt_ready:
		if _status == CONNECTION_CONNECTED:
			_send("all" if _host else "h", Kind.BYE)
		_ws.send(PackedByteArray([0xE0, 0x00]))  # MQTT DISCONNECT
	if _ws:
		_ws.close()
	_ws = null
	_mqtt_ready = false
	_status = CONNECTION_DISCONNECTED
	_peers.clear()
	_queue.clear()


func _poll() -> void:
	var delta := _frame_time()
	if _ws == null:
		return
	_ws.poll()
	var state := _ws.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN:
		if not _said_connect:
			_said_connect = true
			_on_ws_open()
		while _ws and _ws.get_available_packet_count() > 0:
			_in.append_array(_ws.get_packet())
		_read_mqtt()
	elif state == WebSocketPeer.STATE_CLOSED:
		_lost_server()
		return
	if _ws == null:
		return
	_wait += delta
	if not _mqtt_ready:
		if _wait > BROKER_TIMEOUT:
			_next_broker()
		return
	_keepalive += delta
	if _keepalive > KEEPALIVE * 0.5:
		_keepalive = 0.0
		_ws.send(PackedByteArray([0xC0, 0x00]))  # PINGREQ
	if _status == CONNECTION_CONNECTING:
		if not _host:
			if _wait > ANSWER_TIMEOUT:
				_next_broker()  # no host on this server: try the next one
		return
	_ping += delta
	if _ping >= PING_EVERY:
		_ping = 0.0
		_send("all" if _host else "h", Kind.PING)
	if _host:
		for id in _peers.keys():
			_peers[id] += delta
			if _peers[id] > SILENT_LIMIT:
				_drop(id)
	else:
		_host_silent += delta
		if _host_silent > SILENT_LIMIT:
			_host_gone()


var _last_ticks := 0


## _poll() isn't given the frame time, so work it out.
func _frame_time() -> float:
	var now := Time.get_ticks_msec()
	var d := 0.0 if _last_ticks == 0 else (now - _last_ticks) / 1000.0
	_last_ticks = now
	return minf(d, 0.5)


# ---------------------------------------------------------------------
#  Joining, leaving, and the "still here" pings
# ---------------------------------------------------------------------
func _next_broker() -> void:
	if _ws:
		_ws.close()
	_ws = null
	_mqtt_ready = false
	_said_connect = false
	_in.clear()
	_broker += 1
	_wait = 0.0
	if _broker >= brokers.size():
		_status = CONNECTION_DISCONNECTED
		if _host or not _found_a_server:
			failed.emit("Couldn't reach the internet game server.\nCheck your internet and try again.")
		else:
			failed.emit("There's no game with the PIN %s.\nCheck the PIN with the host!" % _pin)
		return
	_ws = WebSocketPeer.new()
	_ws.supported_protocols = PackedStringArray(["mqtt"])
	_ws.inbound_buffer_size = 1 << 18
	_ws.outbound_buffer_size = 1 << 18
	if _ws.connect_to_url(brokers[_broker]) != OK:
		_next_broker()


func _lost_server() -> void:
	_ws = null
	_mqtt_ready = false
	if _status == CONNECTION_CONNECTING:
		_next_broker()
	elif _status == CONNECTION_CONNECTED:
		if _host:
			for id in _peers.keys():
				_drop(id)
			_status = CONNECTION_DISCONNECTED
			failed.emit("Lost the connection to the internet game server.")
		else:
			_host_gone()


func _host_gone() -> void:
	_status = CONNECTION_DISCONNECTED
	_queue.clear()
	peer_disconnected.emit(1)


func _drop(id: int) -> void:
	_peers.erase(id)
	peer_disconnected.emit(id)


## The MQTT server said yes: listen to our topics, then host or say hello.
func _on_mqtt_connected() -> void:
	_mqtt_ready = true
	_found_a_server = true
	_wait = 0.0
	if _host:
		_subscribe(["h"])
		_status = CONNECTION_CONNECTED
		hosting.emit()
	else:
		_subscribe(["c/%d" % _id, "all"])
		_send("h", Kind.HELLO)


func _on_message(topic: String, msg: PackedByteArray) -> void:
	if msg.size() < 11:
		return
	var kind := msg[0]
	var from := msg.decode_u32(1)
	var except := msg.decode_u32(5)
	var data := msg.slice(11)
	if from == _id or (except != 0 and except == _id):
		return
	if _host:
		if not topic.ends_with("/h") or from < 2:
			return
		match kind:
			Kind.HELLO:
				if _peers.has(from):
					_send("c/%d" % from, Kind.WELCOME)  # it asked twice
					return
				var why := "Couldn't join. Try again!" if _refuse_new else ""
				if why == "" and accept_check.is_valid():
					why = accept_check.call(from)
				if why != "":
					_send("c/%d" % from, Kind.REFUSE, 0, why.to_utf8_buffer())
					return
				_peers[from] = 0.0
				_send("c/%d" % from, Kind.WELCOME)
				peer_connected.emit(from)
			Kind.DATA:
				if _peers.has(from):
					_peers[from] = 0.0
					_queue.append([data, from, msg[9], msg[10]])
			Kind.PING:
				if _peers.has(from):
					_peers[from] = 0.0
			Kind.BYE:
				if _peers.has(from):
					_drop(from)
	else:
		if from != 1:
			return
		_host_silent = 0.0
		match kind:
			Kind.WELCOME:
				if _status == CONNECTION_CONNECTING:
					_status = CONNECTION_CONNECTED
					peer_connected.emit(1)
			Kind.REFUSE:
				if _status == CONNECTION_CONNECTING:
					_status = CONNECTION_DISCONNECTED
					failed.emit(data.get_string_from_utf8())
			Kind.DATA:
				if _status == CONNECTION_CONNECTED:
					_queue.append([data, 1, msg[9], msg[10]])
			Kind.BYE:
				if _status == CONNECTION_CONNECTED:
					_host_gone()


func _send(to: String, kind: int, except: int = 0, data := PackedByteArray()) -> void:
	var msg := PackedByteArray()
	msg.resize(11)
	msg[0] = kind
	msg.encode_u32(1, _id)
	msg.encode_u32(5, except)
	msg[9] = _channel
	msg[10] = _mode
	msg.append_array(data)
	_publish(TOPIC_ROOT + _pin + "/" + to, msg)


# ---------------------------------------------------------------------
#  A tiny MQTT 3.1.1 client (QoS 0 only: CONNECT, SUBSCRIBE, PUBLISH, PING)
# ---------------------------------------------------------------------
func _on_ws_open() -> void:
	var body := PackedByteArray()
	body.append_array(_mqtt_string("MQTT"))
	body.append_array([4, 0x02])  # protocol level 4 (3.1.1), clean session
	body.append_array([KEEPALIVE >> 8, KEEPALIVE & 0xFF])
	body.append_array(_mqtt_string("skullrun-%d-%d" % [_id, randi() % 100000]))
	_ws.send(_mqtt_packet(0x10, body))


func _subscribe(topics: Array) -> void:
	var body := PackedByteArray([0x00, 0x01])  # packet id 1
	for t in topics:
		body.append_array(_mqtt_string(TOPIC_ROOT + _pin + "/" + t))
		body.append(0)  # QoS 0
	_ws.send(_mqtt_packet(0x82, body))


func _publish(topic: String, payload: PackedByteArray) -> void:
	if _ws == null or not _mqtt_ready:
		return
	var body := _mqtt_string(topic)
	body.append_array(payload)
	_ws.send(_mqtt_packet(0x30, body))


static func _mqtt_string(s: String) -> PackedByteArray:
	var b := s.to_utf8_buffer()
	var out := PackedByteArray([b.size() >> 8, b.size() & 0xFF])
	out.append_array(b)
	return out


static func _mqtt_packet(header: int, body: PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray([header])
	var n := body.size()
	while true:  # "remaining length", 7 bits a byte
		var byte := n % 128
		n /= 128
		out.append(byte | (0x80 if n > 0 else 0))
		if n == 0:
			break
	out.append_array(body)
	return out


func _read_mqtt() -> void:
	while _in.size() >= 2:
		var length := 0
		var mul := 1
		var i := 1
		var complete := false
		while i < _in.size() and i <= 4:
			var b := _in[i]
			length += (b & 0x7F) * mul
			mul *= 128
			i += 1
			if b & 0x80 == 0:
				complete = true
				break
		if not complete or _in.size() < i + length:
			return  # wait for the rest
		var ptype := _in[0] >> 4
		var body := _in.slice(i, i + length)
		_in = _in.slice(i + length)
		match ptype:
			2:  # CONNACK
				if body.size() >= 2 and body[1] == 0:
					_on_mqtt_connected()
				else:
					_next_broker()
					return
			3:  # PUBLISH (QoS 0: topic, then the message)
				if body.size() >= 2:
					var tlen := (body[0] << 8) | body[1]
					var start := 2 + tlen  # QoS 0: no packet id
					if body.size() >= start:
						_on_message(body.slice(2, 2 + tlen).get_string_from_utf8(), body.slice(start))
		if _ws == null:
			return
