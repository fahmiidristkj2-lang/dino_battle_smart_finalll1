extends Node
# Autoload "Save": menyimpan progres (bintang, gem, skin, latar, waktu login) di user://

const GameData := preload("res://game_data.gd")

const PATH := "user://dino_battle_save.json"
const STAGES := 50
const MATCHES := 10
const UNLOCK_STARS := 25     # bintang minimal di sebuah stage untuk membuka stage berikutnya

var player_name: String = "Pemain"
var gems: int = 0
var star_list: Array = []
var owned_skins: Array = []
var owned_arenas: Array = []
var sel_skin: String = "mozun"
var sel_arena: String = "hutan_awal"
var last_login: String = ""
var prev_login: String = ""
var tutorial_done: bool = false

func _ready() -> void:
	reset_defaults()
	load_game()
	prev_login = last_login
	last_login = Time.get_datetime_string_from_system(false, true)
	save_game()
	# simpan berkala (jaga-jaga jika game ditutup paksa / baterai habis)
	var t := Timer.new()
	t.wait_time = 20.0
	t.autostart = true
	t.timeout.connect(save_game)
	add_child(t)

# Simpan otomatis saat game ditutup (tombol X / Alt+F4), tombol back, atau aplikasi di-minimize (Android)
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_WM_GO_BACK_REQUEST \
			or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		save_game()

func reset_defaults() -> void:
	star_list = []
	for i in STAGES * MATCHES:
		star_list.append(0)
	owned_skins = []
	for s in GameData.SKINS:
		if s.get("starter", false):
			owned_skins.append(s.id)
	owned_arenas = []
	for a in GameData.ARENAS:
		if a.get("starter", false):
			owned_arenas.append(a.id)

func save_game() -> void:
	var d := {
		"name": player_name, "gems": gems, "stars": star_list,
		"skins": owned_skins, "arenas": owned_arenas,
		"sel_skin": sel_skin, "sel_arena": sel_arena,
		"last_login": last_login, "tutorial_done": tutorial_done,
	}
	# tulis ke file sementara dulu, lalu ganti file utama (aman bila game ditutup saat menyimpan)
	var tmp: String = PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("Gagal menyimpan progres")
		return
	f.store_string(JSON.stringify(d))
	f.close()
	var dir := DirAccess.open("user://")
	if dir != null:
		dir.rename(tmp.get_file(), PATH.get_file())

func load_game() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed
	player_name = String(d.get("name", player_name))
	gems = int(d.get("gems", 0))
	var st: Array = d.get("stars", [])
	for i in mini(st.size(), star_list.size()):
		star_list[i] = clampi(int(st[i]), 0, 3)
	for s in d.get("skins", []):
		if not owned_skins.has(String(s)):
			owned_skins.append(String(s))
	for a in d.get("arenas", []):
		if not owned_arenas.has(String(a)):
			owned_arenas.append(String(a))
	sel_skin = String(d.get("sel_skin", sel_skin))
	sel_arena = String(d.get("sel_arena", sel_arena))
	if not owned_skins.has(sel_skin):
		sel_skin = "tyran"
	if not owned_arenas.has(sel_arena):
		sel_arena = "hutan_awal"
	last_login = String(d.get("last_login", ""))
	tutorial_done = bool(d.get("tutorial_done", false))

# ------------------------------------------------------------------ bintang
func _idx(stage: int, m: int) -> int:
	return (stage - 1) * MATCHES + (m - 1)

func get_stars(stage: int, m: int) -> int:
	return int(star_list[_idx(stage, m)])

# hanya menaikkan bintang (bintang yang sudah didapat tidak bisa didapat lagi)
func set_stars(stage: int, m: int, n: int) -> void:
	var i: int = _idx(stage, m)
	if n > int(star_list[i]):
		star_list[i] = n
		save_game()

func stage_stars(stage: int) -> int:
	var t: int = 0
	for m in range(1, MATCHES + 1):
		t += get_stars(stage, m)
	return t

func total_stars() -> int:
	var t: int = 0
	for v in star_list:
		t += int(v)
	return t

func stage_unlocked(stage: int) -> bool:
	return stage <= 1 or stage_stars(stage - 1) >= UNLOCK_STARS

func match_unlocked(stage: int, m: int) -> bool:
	if not stage_unlocked(stage):
		return false
	return m <= 1 or get_stars(stage, m - 1) > 0

func highest_unlocked_stage() -> int:
	var h: int = 1
	for s in range(1, STAGES + 1):
		if stage_unlocked(s):
			h = s
	return h

# --------------------------------------------------------------- gem & item
func add_gems(n: int) -> void:
	gems += n
	save_game()

func owns_skin(id: String) -> bool:
	return owned_skins.has(id)

func owns_arena(id: String) -> bool:
	return owned_arenas.has(id)

func buy_skin(id: String) -> bool:
	var price: int = GameData.skin_price(GameData.skin(id))
	if owns_skin(id) or gems < price:
		return false
	gems -= price
	owned_skins.append(id)
	save_game()
	return true

func buy_arena(id: String) -> bool:
	var price: int = GameData.arena_price(GameData.arena(id))
	if owns_arena(id) or gems < price:
		return false
	gems -= price
	owned_arenas.append(id)
	save_game()
	return true
