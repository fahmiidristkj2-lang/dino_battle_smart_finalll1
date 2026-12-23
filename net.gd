# =================================================================
# FILE: net.gd  -  JARINGAN / MULTIPLAYER (autoload "Net")
# Host = pembuat room, client = yang bergabung.
# Pesan antar perangkat berbentuk Dictionary, contoh:
# {"t": "ans", "i": 2} artinya lawan memilih jawaban indeks 2.
# =================================================================
extends Node
# Autoload "Net": multiplayer antar perangkat lewat jaringan yang sama (Wi-Fi / hotspot HP).
# Host membuka server ENet (UDP) di PORT dan menyiarkan "beacon" agar mudah ditemukan.

# >> Sinyal yang didengarkan oleh main.gd
signal got_message(m: Dictionary)
signal client_joined
signal joined_host
signal join_failed
signal link_lost
signal host_found(ip: String, host_name: String)

# >> PORT untuk permainan, DISC_PORT untuk mencari room
const PORT := 24680
const DISC_PORT := 24681

var active: bool = false
var is_host: bool = false
var _beacon: PacketPeerUDP = null
var _listener: PacketPeerUDP = null
var _beacon_t: float = 0.0
var _host_name: String = ""

# >> Menyambungkan sinyal bawaan multiplayer Godot
func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_conn_failed)
	multiplayer.server_disconnected.connect(_on_server_disc)

# >> Membuat server dan menyiarkan sinyal "beacon" agar room bisa ditemukan
func host_game(hname: String) -> int:
	stop()
	var peer := ENetMultiplayerPeer.new()
	var err: int = peer.create_server(PORT, 1)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	active = true
	is_host = true
	_host_name = hname
	_beacon = PacketPeerUDP.new()
	_beacon.set_broadcast_enabled(true)
	_beacon.set_dest_address("255.255.255.255", DISC_PORT)
	_beacon_t = 0.0
	return OK

# >> Bergabung ke server dengan alamat IP
func join_game(ip: String) -> int:
	stop()
	var peer := ENetMultiplayerPeer.new()
	var err: int = peer.create_client(ip.strip_edges(), PORT)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	active = true
	is_host = false
	return OK

# >> Mendengarkan beacon untuk mencari room
func start_listen() -> void:
	stop_listen()
	_listener = PacketPeerUDP.new()
	if _listener.bind(DISC_PORT) != OK:
		_listener = null

# >> Berhenti mencari room
func stop_listen() -> void:
	if _listener != null:
		_listener.close()
		_listener = null

# >> Memutus koneksi dan membersihkan semuanya
func stop() -> void:
	active = false
	is_host = false
	if _beacon != null:
		_beacon.close()
		_beacon = null
	stop_listen()
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null

# >> Mengirim pesan ke lawan
func send(m: Dictionary) -> void:
	if active and multiplayer.multiplayer_peer != null and multiplayer.get_peers().size() > 0:
		_rx.rpc(m)

@rpc("any_peer", "call_remote", "reliable")
# >> Fungsi RPC: dipanggil oleh perangkat lawan untuk menerima pesan
func _rx(m: Dictionary) -> void:
	got_message.emit(m)

# >> Daftar alamat IPv4 perangkat ini
func local_ips() -> PackedStringArray:
	var out := PackedStringArray()
	for a in IP.get_local_addresses():
		var s: String = a
		if s.count(".") == 3 and not s.begins_with("127.") and not s.begins_with("169.254."):
			out.append(s)
	return out

# >> Setiap frame: host menyiarkan beacon tiap 1 detik, pencari membaca beacon
func _process(delta: float) -> void:
	if _beacon != null:
		_beacon_t -= delta
		if _beacon_t <= 0.0:
			_beacon_t = 1.0
			_beacon.put_packet(("DINOBATTLE|%s" % _host_name).to_utf8_buffer())
	if _listener != null:
		while _listener.get_available_packet_count() > 0:
			var data: PackedByteArray = _listener.get_packet()
			var ip: String = _listener.get_packet_ip()
			var txt: String = data.get_string_from_utf8()
			if txt.begins_with("DINOBATTLE|"):
				host_found.emit(ip, txt.substr(11))

# >> Ada perangkat tersambung
func _on_peer_connected(_id: int) -> void:
	if is_host:
		client_joined.emit()

# >> Perangkat lawan terputus
func _on_peer_disconnected(_id: int) -> void:
	if active:
		link_lost.emit()

# >> Berhasil tersambung ke host
func _on_connected() -> void:
	joined_host.emit()

# >> Gagal tersambung
func _on_conn_failed() -> void:
	join_failed.emit()

# >> Host menutup koneksi
func _on_server_disc() -> void:
	if active:
		link_lost.emit()
