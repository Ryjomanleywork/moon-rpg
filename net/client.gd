extends Node
## Loopback development client. The only per-pilot file here is the login key.

signal received(message: Dictionary)
signal failed(reason: String)

const PORT := 43861
const RemotePilot := preload("res://net/remote_pilot.gd")

var pilot_id := 0
var peers := {}
var sprinting := false
var _tcp := StreamPeerTCP.new()
var _player: Node3D
var _ground: TriangleMesh
var _pilot: int
var _key: String
var _port: int
var _deadline: int
var _retry_at := 0
var _sent_login := false
var _buffer := ""
var _last_sent := Vector3.INF
var _next_move := 0
var _pickaxes: Dictionary


func begin(player: Node3D, ground: TriangleMesh, pilot: int, port := PORT) -> void:
	_player = player
	_ground = ground
	_port = port
	_deadline = Time.get_ticks_msec() + 8000
	_pilot = pilot
	_key = _login_key(pilot)
	if _key.length() != 64 or not _key.is_valid_hex_number():
		_fail("Could not open the local pilot key.")
		return
	if port == PORT:
		# The server exits immediately if the other game already owns the port.
		_launch_server()
		_retry_at = Time.get_ticks_msec() + 220


func _login_key(pilot: int) -> String:
	var path := "user://pilot-%d.key" % pilot
	if FileAccess.file_exists(path):
		return FileAccess.get_file_as_string(path).strip_edges()
	var key := Crypto.new().generate_random_bytes(32).hex_encode()
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file or not file.store_string(key):
		return ""
	file.close()
	FileAccess.set_unix_permissions(path, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)
	return key


func _launch_server() -> void:
	var script := ProjectSettings.globalize_path("res://server/world.py")
	var db := ProjectSettings.globalize_path("user://server/world.sqlite3")
	var pid := OS.create_process("/usr/bin/python3", ["-I", "-B", script, "--database", db,
			"--idle", "15", "--port", str(_port)])
	if pid < 0:
		_fail("Couldn't start the local moon server. Check Python 3.")


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if not pilot_id and now > _deadline:
		_fail("Moon server unavailable. Close and reopen the game to retry.")
		return
	if now < _retry_at:
		return
	_tcp.poll()
	match _tcp.get_status():
		StreamPeerTCP.STATUS_CONNECTING:
			return
		StreamPeerTCP.STATUS_NONE, StreamPeerTCP.STATUS_ERROR:
			if pilot_id:
				_fail("Disconnected from the moon. Reopen the game to rejoin.")
				return
			_sent_login = false
			_tcp = StreamPeerTCP.new()
			_tcp.connect_to_host("127.0.0.1", _port)
			_retry_at = now + 120
			return
	if not _sent_login:
		var hello := JSON.stringify({"type": "join", "key": _key, "pilot": _pilot}) + "\n"
		if _tcp.put_data(hello.to_utf8_buffer()) != OK:
			_tcp.disconnect_from_host()
			return
		_sent_login = true
	_read_messages()
	if pilot_id and now >= _next_move:
		_next_move = now + 50
		send_position()


func _read_messages() -> void:
	var size := _tcp.get_available_bytes()
	if size <= 0:
		return
	var data := _tcp.get_data(size)
	if data[0] != OK:
		_fail("Lost connection to the moon.")
		return
	_buffer += data[1].get_string_from_utf8()
	var lines := _buffer.split("\n")
	_buffer = lines[lines.size() - 1]
	for i in lines.size() - 1:
		var packet: Variant = JSON.parse_string(lines[i])
		if not packet is Dictionary or not packet.has("type"):
			_fail("Unexpected reply from the moon server.")
			return
		match packet.type:
			"denied":
				_fail("This pilot is already playing. Open the other pilot instead.")
				return
			"welcome":
				_tcp.set_no_delay(true)
				_key = ""
				pilot_id = int(packet.id)
				_pickaxes = packet.get("pickaxes", {})
				received.emit(packet)
			"players":
				_update_peers(packet.players)
			_:
				received.emit(packet)


func _update_peers(players: Array) -> void:
	var absent := peers.keys()
	for state in players:
		var id := int(state.id)
		if id == pilot_id:
			continue
		absent.erase(id)
		if not peers.has(id):
			var peer := RemotePilot.new()
			peers[id] = peer
			add_child(peer)
			peer.setup(id, _ground, _pickaxes)
		peers[id].update_pose(state)
	for id in absent:
		peers[id].queue_free()
		peers.erase(id)


func send_position() -> void:
	if not pilot_id:
		return
	var pose := Vector3(_player.position.x, _player.position.z, _player.rotation.y)
	if pose != _last_sent:
		_last_sent = pose
		send({"type": "move", "x": pose.x, "z": pose.y, "yaw": pose.z, "sprint": sprinting})


func send(message: Dictionary) -> void:
	if _tcp.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return
	if _tcp.put_data((JSON.stringify(message) + "\n").to_utf8_buffer()) != OK:
		_fail("Lost connection to the moon.")


func _fail(reason: String) -> void:
	pilot_id = 0
	for peer in peers.values():
		peer.queue_free()
	peers.clear()
	set_process(false)
	_tcp.disconnect_from_host()
	failed.emit(reason)


func _exit_tree() -> void:
	if pilot_id and is_instance_valid(_player):
		send_position()
	_tcp.disconnect_from_host()
