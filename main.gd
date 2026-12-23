# =================================================================
# FILE: main.gd  -  OTAK UTAMA GAME
# Berisi: tampilan semua menu, pilih stage, Persiapan/Shop,
# multiplayer, pertarungan, soal kuis, dan layar hasil.
# Alur: _ready -> show_menu -> start_battle -> battle_loop
#       -> do_turn (bergantian) -> end_game
# Catatan: semua tampilan dibuat lewat kode, bukan di editor.
# =================================================================
extends Control
# Dino Battle Smart (Godot 4.x)
# Mode: stage (50 stage x 10 match), tutorial, net (multiplayer jaringan lokal)
# Giliran = jawab soal dulu. Benar -> pilih jurus. Salah/waktu habis -> bertahan otomatis.

const GameData := preload("res://game_data.gd")
const Questions := preload("res://questions.gd")

# >> Ukuran layar dan posisi petarung
const W := 1280.0
const H := 720.0
const FEET_Y := 610.0
const PLAYER_X := 300.0
const ENEMY_X := 980.0
const GEM_POS := Vector2(720, 12)

# ---- Pengaturan keseimbangan (silakan ubah) ----
# >> HP/MP, damage, biaya jurus. Waktu dalam detik, damage dalam poin HP
const MAX_HP := 10000.0
const MAX_MP := 100.0
const START_MP := 50.0
const BASE_TIME := 30.0
const DMG_BASIC := 1200.0
const DMG_POUNCE := 2600.0
const COST_POUNCE := 30.0
const GUARD_MP := 25.0            # Bertahan (pilihan) -> pulih MP lebih banyak
const AUTO_GUARD_MP := 8.0        # Bertahan otomatis karena salah jawab
const HEAL_HP := 2000.0
const COST_HEAL := 30.0
const LASER_DMG := 4000.0
const COST_LASER := 10.0
const LASER_HEAL := 600.0
const REGEN_MP := 5.0
const GUARD_MULT := 0.4
const BASE_CRIT := 0.10
const BURN_DMG := 500.0
const WEAK_MULT := 0.75
const STREAK_NEEDED := 3          # benar beruntun ke-4 = ULTIMATE
const WRONG_LIMIT := 3            # salah beruntun 3x = lawan langsung ULTIMATE
const ENEMY_NAME := "Ziota"
# bintang: 0 salah = 3, 1-3 salah = 2, 4+ salah = 1 (menang selalu minimal 1)
const STAR3_MAX_WRONG := 0
const STAR2_MAX_WRONG := 3
# skala musuh di mode stage (level 1..500)
# >> Musuh bertambah kuat 0.2% HP dan 0.15% serangan per level
const ENEMY_HP_PER_LEVEL := 0.002
const ENEMY_ATK_PER_LEVEL := 0.0015
const BOSS_HP_MULT := 1.25
const BOSS_ATK_MULT := 1.10
# gem
const GEM_BASE := 10
const GEM_PER_NEW_STAR := 6
const REPLAY_GEM_MULT := 0.5
const NET_WIN_GEMS := 20
const NET_LOSE_GEMS := 5

# >> Daftar animasi dino: fps = kecepatan, loop = diulang atau tidak
const ANIMS := [
	{"name": "diam", "fps": 6.0, "loop": true},
	{"name": "jalan", "fps": 10.0, "loop": true},
	{"name": "serang", "fps": 9.0, "loop": false},
	{"name": "mati", "fps": 7.0, "loop": false},
]

# >> Teks panduan tutorial (dipanggil dengan nomor 0-7)
const TUT_TIPS := [
	"Selamat datang di TUTORIAL! Kamu ada di kiri, lawanmu (Ziota) di kanan. Bar hijau = HP (nyawa), bar biru = MP (tenaga jurus). Kalahkan lawan sampai HP-nya habis.",
	"Setiap giliranmu, jawab SOAL dulu dalam 30 detik. Klik jawaban atau tekan tombol 1-4. Jawaban benar = boleh menyerang. Salah / waktu habis = kamu bertahan otomatis.",
	"Jawabanmu BENAR! Sekarang pilih jurus: Serang Biasa (gratis), Terkam (30 MP, damage besar), Bertahan (kurangi damage & isi MP), atau Pulihkan HP (30 MP).",
	"Jawabanmu salah / waktu habis, jadi kamu bertahan otomatis dan gagal menyerang. Di mode Stage, jumlah salah menentukan bintang yang kamu dapat.",
	"Sekarang giliran lawan. Lawan memilih jurusnya sendiri secara acak. Perhatikan bar HP dan MP masing-masing.",
	"TIPS ULTIMATE: Benar 4x beruntun = ULTIMATE unik milik skinmu. Tapi salah 3x beruntun = lawan langsung ULTIMATE ke kamu. Tiap skin punya karisma (pasif) dan ultimate berbeda.",
	"TIPS ELEMEN: Skin dan latar punya elemen. Skin KUAT di latar elemen yang sama dan LEMAH di latar elemen berlawanan (mis. Air lemah di latar Api). Atur di menu Persiapan.",
	"TIPS STAGE: Menangkan match tanpa salah = 3 bintang. Kumpulkan minimal 25 bintang di satu stage untuk membuka stage berikutnya. Gem hasil menang dipakai di Shop. Sekarang habisi Ziota!",
]

# >> Sinyal: penanda kejadian yang ditunggu dengan 'await'
signal answered(correct: bool)
signal action_chosen(idx: int)
signal loop_ended
signal tut_next

# ---------------------------------------------------------------- ikon gambar
class Icon extends Control:
	var kind: String = "star"
	var col: Color = Color(1, 0.85, 0.2)

	# >> Menggambar ikon langsung dengan kode (bintang, gem, menu, pause, gembok)
	func _draw() -> void:
		var s: Vector2 = size
		var c: Vector2 = s / 2.0
		match kind:
			"star", "star_off":
				var r: float = minf(s.x, s.y) / 2.0
				var pts := PackedVector2Array()
				for i in 10:
					var ang: float = -PI / 2.0 + float(i) * PI / 5.0
					var rr: float = r if i % 2 == 0 else r * 0.45
					pts.append(c + Vector2(cos(ang), sin(ang)) * rr)
				draw_colored_polygon(pts, col)
				pts.append(pts[0])
				draw_polyline(pts, Color(0, 0, 0, 0.7), 2.0)
			"gem":
				var pts2 := PackedVector2Array([Vector2(c.x, 0), Vector2(s.x, s.y * 0.38), Vector2(c.x, s.y), Vector2(0, s.y * 0.38)])
				draw_colored_polygon(pts2, col)
				draw_line(Vector2(0, s.y * 0.38), Vector2(s.x, s.y * 0.38), Color(1, 1, 1, 0.7), 2.0)
				draw_line(Vector2(c.x, 0), Vector2(s.x * 0.3, s.y * 0.38), Color(1, 1, 1, 0.5), 1.5)
				draw_line(Vector2(c.x, 0), Vector2(s.x * 0.7, s.y * 0.38), Color(1, 1, 1, 0.5), 1.5)
				pts2.append(pts2[0])
				draw_polyline(pts2, Color(0, 0, 0, 0.7), 2.0)
			"menu":
				for k in 3:
					draw_rect(Rect2(s.x * 0.18, s.y * (0.22 + 0.22 * float(k)), s.x * 0.64, s.y * 0.11), col)
			"pause":
				draw_rect(Rect2(s.x * 0.26, s.y * 0.18, s.x * 0.17, s.y * 0.64), col)
				draw_rect(Rect2(s.x * 0.57, s.y * 0.18, s.x * 0.17, s.y * 0.64), col)
			"lock":
				draw_rect(Rect2(s.x * 0.18, s.y * 0.45, s.x * 0.64, s.y * 0.5), col)
				draw_arc(Vector2(c.x, s.y * 0.45), s.x * 0.24, PI, TAU, 16, col, 4.0)

# ------------------------------------------------------------------- state
# >> Variabel keadaan permainan saat ini
var mode := "stage"                 # stage | tutorial | net
var cur_stage := 1
var cur_match := 1
var cur_arena: Dictionary = {}
var rng := RandomNumberGenerator.new()

# net
# >> Data multiplayer. Seed sama = hasil acak sama di kedua perangkat
var net_seed := 0
var net_opp_name := ""
var net_opp_skin := "tyran"
var net_arena_id := "hutan_awal"
var local_idx := 0
var lobby_state := ""
var lobby_status: Label
var found_box: VBoxContainer
var found_hosts: Dictionary = {}
var ip_edit: LineEdit
var last_ip := ""
var inbox_ans: Array = []
var inbox_act: Array = []
var opp_left_handled := false

# battle
# >> Data pertarungan. p = pemain, e = lawan
var in_battle := false
var over := false
var aborted := false
var loop_running := false
var counting_down := false
var input_mode := "none"
var p: Dictionary = {}
var e: Dictionary = {}
var fighters: Array = []
var total_asked := 0
var total_correct := 0
var total_wrong := 0
var q_pool: Array = []
var frames_cache: Dictionary = {}
var laser_cache: Dictionary = {}
var glow_tex_cache: GradientTexture2D = null
var tut_turns := 0
var tut_seen: Dictionary = {}

# UI refs
# >> Referensi ke elemen tampilan (UI)
var name_edit: LineEdit
var gem_lbl: Label
var menu_popup: Control
var pause_layer: Control
var pause_btn: Button
var tut_box: Control
var log_count: int = 0
var log_label: RichTextLabel
var wait_lbl: Label
var action_bar: Control
var action_buttons: Array = []
var action_hint: Label
var q_panel: Panel
var q_buttons: Array = []
var q_bar: ProgressBar
var q_time_lbl: Label
var q_title: Label
var q_open := false
var q_resolved := true
var q_local := true
var q_time_left := 0.0
var q_time_total := 30.0
var q_correct_idx := 0
var waiting_action := false
var waiting_remote_act := false

# koleksi (Persiapan / Shop)
# >> Keadaan halaman koleksi (Persiapan / Shop)
var coll_kind := "prep"
var coll_tab := "skin"
var coll_sel := ""
var coll_return := "menu"
var coll_cards: Array = []
var detail_root: Control

# ===================================================================== util
# >> Dijalankan sekali saat game dibuka: acak angka, pasang tema,
# >> sambungkan sinyal jaringan, lalu tampilkan menu utama
func _ready() -> void:
	rng.randomize()
	theme = build_theme()
	Net.got_message.connect(_on_net_msg)
	Net.client_joined.connect(_on_client_joined)
	Net.joined_host.connect(_on_joined_host)
	Net.join_failed.connect(_on_join_failed)
	Net.link_lost.connect(_on_link_lost)
	Net.host_found.connect(_on_host_found)
	show_menu()

# Simpan otomatis saat game ditutup / aplikasi di-minimize (Android) agar progres tidak hilang.
# >> Menerima pemberitahuan dari sistem (game ditutup / di-minimize)
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_WM_GO_BACK_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_commit_name()
		Save.save_game()

# ------------------------------------------------------------------ tema tombol
# >> Membuat gaya kotak tombol untuk tiap keadaan (normal, disorot, ditekan, nonaktif)
func _btn_boxes(accent: Color) -> Dictionary:
	var base := Color(0.09, 0.13, 0.25, 0.95)
	var cols := {
		"normal": [base, accent.darkened(0.1), 5],
		"hover": [base.lightened(0.1).lerp(accent, 0.25), accent.lightened(0.4), 5],
		"pressed": [base.darkened(0.3), accent, 2],
		"disabled": [Color(0.12, 0.13, 0.18, 0.85), Color(0.3, 0.32, 0.4, 0.8), 3],
	}
	var out := {}
	for k in cols:
		var bgc: Color = cols[k][0]
		var bdc: Color = cols[k][1]
		var bw: int = cols[k][2]
		var sb := StyleBoxFlat.new()
		sb.bg_color = bgc
		sb.border_color = bdc
		sb.set_corner_radius_all(14)
		sb.set_border_width_all(2)
		sb.border_width_bottom = bw
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		if k != "disabled" and k != "pressed":
			sb.shadow_color = Color(0, 0, 0, 0.45)
			sb.shadow_size = 6
			sb.shadow_offset = Vector2(0, 3)
		out[k] = sb
	out["focus"] = StyleBoxEmpty.new()
	return out

# >> Memasang gaya warna tertentu pada sebuah tombol
func style_button(b: Button, accent: Color) -> void:
	var bx: Dictionary = _btn_boxes(accent)
	for k in bx:
		b.add_theme_stylebox_override(k, bx[k])

# >> Efek tombol sedikit membesar saat kursor berada di atasnya
func add_hover_pop(b: Button) -> void:
	b.pivot_offset = b.size / 2.0
	b.mouse_entered.connect(func() -> void: b.create_tween().tween_property(b, "scale", Vector2(1.04, 1.04), 0.1))
	b.mouse_exited.connect(func() -> void: b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.1))

# >> Membuat tema tampilan untuk semua tombol dan kolom isian
func build_theme() -> Theme:
	var t := Theme.new()
	var bx: Dictionary = _btn_boxes(Color(0.4, 0.75, 1.0))
	for k in bx:
		t.set_stylebox(k, "Button", bx[k])
	t.set_color("font_color", "Button", Color(0.95, 0.97, 1.0))
	t.set_color("font_hover_color", "Button", Color(1, 1, 0.85))
	t.set_color("font_pressed_color", "Button", Color(1, 0.95, 0.7))
	t.set_color("font_disabled_color", "Button", Color(0.55, 0.58, 0.66))
	t.set_color("font_outline_color", "Button", Color(0, 0, 0, 0.85))
	t.set_constant("outline_size", "Button", 4)
	var le := StyleBoxFlat.new()
	le.bg_color = Color(0.05, 0.08, 0.16, 0.92)
	le.set_corner_radius_all(10)
	le.set_border_width_all(2)
	le.border_color = Color(0.4, 0.75, 1.0, 0.55)
	le.content_margin_left = 12
	t.set_stylebox("normal", "LineEdit", le)
	var lf: StyleBoxFlat = le.duplicate()
	lf.border_color = Color(1, 0.85, 0.3)
	t.set_stylebox("focus", "LineEdit", lf)
	t.set_color("font_color", "LineEdit", Color.WHITE)
	t.set_color("font_placeholder_color", "LineEdit", Color(1, 1, 1, 0.4))
	t.set_color("caret_color", "LineEdit", Color(1, 0.85, 0.3))
	return t

# >> Menghapus seluruh isi layar sebelum pindah ke halaman lain
func clear_screen() -> void:
	in_battle = false
	input_mode = "none"
	p = {}
	e = {}
	fighters = []
	action_buttons = []
	coll_cards = []
	menu_popup = null
	pause_layer = null
	pause_btn = null
	tut_box = null
	detail_root = null
	lobby_state = ""
	Net.stop_listen()
	for c in get_children():
		c.queue_free()

# >> Fungsi bantu: membuat teks (posisi, ukuran, besar huruf, perataan)
func make_label(txt: String, pos: Vector2, sz: Vector2, fsize: int, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = txt
	l.position = pos
	l.size = sz
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

# >> Sama seperti make_label, tetapi teks panjang otomatis turun baris
func make_wrap_label(txt: String, pos: Vector2, sz: Vector2, fsize: int, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l: Label = make_label(txt, pos, sz, fsize, align)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

# >> Fungsi bantu: membuat tombol
func make_button(txt: String, pos: Vector2, sz: Vector2, fsize: int, accent: Color = Color(0, 0, 0, 0)) -> Button:
	var b := Button.new()
	if accent.a > 0.0:
		style_button(b, accent)
	b.text = txt
	b.position = pos
	b.size = sz
	b.add_theme_font_size_override("font_size", fsize)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return b

# >> Fungsi bantu: membuat kotak latar bersudut bulat
func make_panel(pos: Vector2, sz: Vector2, col: Color) -> Panel:
	var pn := Panel.new()
	pn.position = pos
	pn.size = sz
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(2)
	sb.border_color = Color(1, 1, 1, 0.35)
	pn.add_theme_stylebox_override("panel", sb)
	return pn

# >> Fungsi bantu: membuat ikon dari class Icon
func make_icon(kind: String, pos: Vector2, sz: Vector2, col: Color = Color.WHITE) -> Icon:
	var ic := Icon.new()
	ic.kind = kind
	ic.col = col
	ic.position = pos
	ic.size = sz
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return ic

# >> Lapisan gelap transparan agar teks di atas latar mudah dibaca
func make_shade(alpha: float) -> ColorRect:
	var sh := ColorRect.new()
	sh.color = Color(0, 0.02, 0.05, alpha)
	sh.size = Vector2(W, H)
	sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return sh

# >> Mewarnai progress bar (HP, MP, waktu)
func style_bar(bar: ProgressBar, col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	bar.add_theme_stylebox_override("fill", sb)
	var bgs := StyleBoxFlat.new()
	bgs.bg_color = Color(0.06, 0.06, 0.06, 0.85)
	bar.add_theme_stylebox_override("background", bgs)

# >> Membuat gambar latar seukuran layar
func make_bg(path: String) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = load(path)
	tr.size = Vector2(W, H)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr

# >> Membuat kotak penampil jumlah gem
func make_gem_pill(pos: Vector2) -> Control:
	var pn := Panel.new()
	pn.position = pos
	pn.size = Vector2(190, 46)
	pn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.08, 0.16, 0.82)
	sb.set_corner_radius_all(23)
	sb.set_border_width_all(2)
	sb.border_color = Color(0.4, 0.85, 1.0, 0.85)
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 5
	pn.add_theme_stylebox_override("panel", sb)
	pn.add_child(make_icon("gem", Vector2(16, 8), Vector2(26, 30), Color(0.4, 0.85, 1.0)))
	gem_lbl = make_label(str(Save.gems), Vector2(52, 4), Vector2(126, 38), 26)
	gem_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pn.add_child(gem_lbl)
	return pn

# >> Memperbarui angka gem di layar
func refresh_gems() -> void:
	if is_instance_valid(gem_lbl):
		gem_lbl.text = str(Save.gems)

# >> Membuat tombol Kembali; target = fungsi yang dipanggil saat ditekan
func make_back_button(target: Callable) -> Button:
	var b: Button = make_button("Kembali", Vector2(16, 12), Vector2(120, 50), 22, Color(0.75, 0.8, 0.9))
	b.pressed.connect(target)
	return b

# >> Menunggu selama t detik (langsung lewat jika pertandingan dibatalkan)
func wait(t: float) -> void:
	if aborted:
		t = 0.0
	await get_tree().create_timer(maxf(t, 0.0001), false).timeout

# >> Mengacak isi array memakai rng, agar hasil kedua perangkat sama saat multiplayer
func rshuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t

# >> Memotong sprite sheet skin menjadi animasi (diam, jalan, serang, mati).
# >> Hasilnya disimpan di cache supaya tidak dibuat berulang
func build_frames(skin_id: String) -> SpriteFrames:
	if frames_cache.has(skin_id):
		return frames_cache[skin_id]
	var sk: Dictionary = GameData.skin(skin_id)
	var fw: int = GameData.skin_fw(sk)
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	for an in ANIMS:
		var tex: Texture2D = load(GameData.skin_sheet(String(sk.id), String(an.name)))
		var n: int = int(tex.get_width() / fw)
		sf.add_animation(an.name)
		sf.set_animation_speed(an.name, an.fps)
		sf.set_animation_loop(an.name, an.loop)
		for i in n:
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(i * fw, 0, fw, 280)
			sf.add_frame(an.name, at)
	frames_cache[skin_id] = sf
	return sf

# >> Memotong gambar laser (4 kolom x 2 baris = 8 frame) menjadi animasi
func build_laser_frames(path: String) -> SpriteFrames:
	if laser_cache.has(path):
		return laser_cache[path]
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	sf.add_animation("fire")
	sf.set_animation_speed("fire", 10.0)
	sf.set_animation_loop("fire", false)
	var tex: Texture2D = load(path)
	for r in 2:
		for c in 4:
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(c * 768, r * 256, 768, 256)
			sf.add_frame("fire", at)
	laser_cache[path] = sf
	return sf

# >> Membuat tekstur cahaya bulat untuk efek pendar skin
func glow_texture() -> GradientTexture2D:
	if glow_tex_cache == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.9))
		g.set_color(1, Color(1, 1, 1, 0.0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 256
		t.height = 256
		glow_tex_cache = t
	return glow_tex_cache

# >> Membuat efek partikel; arah dan geraknya berbeda tiap elemen
func make_particles(el: String, amount: int, col: Color) -> CPUParticles2D:
	if amount <= 0:
		return null
	var cp := CPUParticles2D.new()
	cp.position = Vector2(0, -120)
	cp.amount = amount
	cp.lifetime = 1.8
	cp.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	cp.emission_rect_extents = Vector2(95, 100)
	cp.direction = Vector2(0, -1)
	cp.spread = 35.0
	cp.gravity = Vector2(0, -25)
	cp.initial_velocity_min = 10.0
	cp.initial_velocity_max = 35.0
	cp.scale_amount_min = 3.0
	cp.scale_amount_max = 6.0
	match el:
		"api":
			cp.gravity = Vector2(0, -70)
			cp.initial_velocity_max = 55.0
		"es":
			cp.direction = Vector2(0, 1)
			cp.gravity = Vector2(0, 40)
		"tanah":
			cp.direction = Vector2(0, 1)
			cp.gravity = Vector2(0, 25)
			cp.spread = 90.0
		"angin":
			cp.direction = Vector2(-1, 0)
			cp.gravity = Vector2(-60, 0)
			cp.spread = 12.0
			cp.initial_velocity_max = 90.0
		"petir":
			cp.lifetime = 0.5
			cp.spread = 180.0
			cp.gravity = Vector2.ZERO
			cp.initial_velocity_min = 60.0
			cp.initial_velocity_max = 150.0
		"gelap":
			cp.gravity = Vector2(0, -45)
			cp.spread = 60.0
			cp.scale_amount_max = 8.0
	var g := Gradient.new()
	g.set_color(0, Color(col.r, col.g, col.b, 1.0))
	g.set_color(1, Color(col.r, col.g, col.b, 0.0))
	cp.color_ramp = g
	cp.emitting = true
	return cp

# holder harus sudah masuk scene tree. Mengisi: glow, partikel, sprite dino.
# >> Merakit tampilan dino: pendar + partikel + sprite animasi
func build_visual(holder: Node2D, sk: Dictionary, flip: bool) -> Dictionary:
	var tier: Dictionary = GameData.TIERS[sk.tier]
	var col: Color = GameData.ecol(String(sk.el))
	var glow: Sprite2D = null
	var glow_a: float = float(tier.glow)
	if glow_a > 0.0:
		glow = Sprite2D.new()
		glow.texture = glow_texture()
		glow.position = Vector2(0, -120)
		glow.scale = Vector2(2.6, 2.2)
		var gm := CanvasItemMaterial.new()
		gm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		glow.material = gm
		glow.modulate = Color(col.r, col.g, col.b, glow_a)
		holder.add_child(glow)
		var tw := glow.create_tween().set_loops()
		tw.tween_property(glow, "modulate:a", glow_a * 0.45, 1.0)
		tw.tween_property(glow, "modulate:a", glow_a, 1.0)
	var parts: CPUParticles2D = make_particles(String(sk.el), int(tier.parts), col)
	if parts != null:
		holder.add_child(parts)
	var spr := AnimatedSprite2D.new()
	spr.sprite_frames = build_frames(String(sk.id))
	spr.position = Vector2(0, -130)
	spr.flip_h = flip
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	holder.add_child(spr)
	spr.play("diam")
	return {"sprite": spr, "glow": glow, "parts": parts}

# ===================================================================== menu
# >> Menyimpan nama pemain dari kolom isian
func _commit_name() -> void:
	if name_edit != null and is_instance_valid(name_edit):
		var n: String = name_edit.text.strip_edges()
		Save.player_name = n if n != "" else "Pemain"
		Save.save_game()

# >> HALAMAN MENU UTAMA
func show_menu() -> void:
	clear_screen()
	add_child(make_bg(String(GameData.arena(Save.sel_arena).bg)))
	add_child(make_shade(0.55))
	var ttl: Label = make_label("DINO BATTLE SMART", Vector2(0, 12), Vector2(W, 70), 58, HORIZONTAL_ALIGNMENT_CENTER)
	ttl.add_theme_color_override("font_color", Color(1, 0.9, 0.45))
	ttl.add_theme_constant_override("outline_size", 10)
	add_child(ttl)
	var sub: Label = make_label("Jawab soal dengan benar untuk menyerang!", Vector2(0, 80), Vector2(W, 34), 22, HORIZONTAL_ALIGNMENT_CENTER)
	sub.add_theme_color_override("font_color", Color(0.85, 0.93, 1.0))
	add_child(sub)
	# gem di pojok kiri atas (tidak menimpa judul)
	add_child(make_gem_pill(Vector2(16, 14)))

	add_child(make_label("Nama pemain:", Vector2(330, 130), Vector2(200, 44), 24))
	name_edit = LineEdit.new()
	name_edit.text = Save.player_name
	name_edit.placeholder_text = "Ketik namamu"
	name_edit.max_length = 12
	name_edit.position = Vector2(540, 126)
	name_edit.size = Vector2(400, 48)
	name_edit.add_theme_font_size_override("font_size", 24)
	add_child(name_edit)

	var sk: Dictionary = GameData.skin(Save.sel_skin)
	var holder := Node2D.new()
	holder.position = Vector2(640, 440)
	holder.scale = Vector2(0.85, 0.85)
	add_child(holder)
	build_visual(holder, sk, false)
	var nm: Label = make_label(String(sk.name), Vector2(0, 450), Vector2(W, 40), 30, HORIZONTAL_ALIGNMENT_CENTER)
	add_child(nm)
	var tl: Label = make_label("%s  -  Elemen %s" % [GameData.tname(String(sk.tier)), GameData.ename(String(sk.el))], Vector2(0, 490), Vector2(W, 30), 22, HORIZONTAL_ALIGNMENT_CENTER)
	tl.add_theme_color_override("font_color", GameData.tcol(String(sk.tier)))
	add_child(tl)

	var labels := ["MAIN (STAGE)", "MULTIPLAYER", "PERSIAPAN", "SHOP"]
	var descs := ["Lawan Ziota, raih bintang", "Adu kuis dengan teman", "Atur skin & latar", "Beli skin & latar baru"]
	var accents: Array = [Color(1, 0.5, 0.3), Color(0.4, 0.72, 1.0), Color(0.45, 0.9, 0.5), Color(1, 0.8, 0.3)]
	var cbs: Array = [_go_stage, _go_mp, _go_prep, _go_shop]
	for i in 4:
		var b: Button = make_button("", Vector2(50 + i * 310, 548), Vector2(270, 90), 28, accents[i])
		b.pressed.connect(cbs[i])
		add_child(b)
		var bt: Label = make_label(labels[i], Vector2(0, 12), Vector2(270, 40), 28, HORIZONTAL_ALIGNMENT_CENTER)
		bt.add_theme_color_override("font_color", Color(accents[i]).lightened(0.55))
		b.add_child(bt)
		var bd: Label = make_label(descs[i], Vector2(0, 54), Vector2(270, 24), 16, HORIZONTAL_ALIGNMENT_CENTER)
		bd.add_theme_color_override("font_color", Color(0.85, 0.9, 1.0, 0.85))
		bd.add_theme_constant_override("outline_size", 3)
		b.add_child(bd)
		add_hover_pop(b)

	var info := "Total bintang: %d/%d" % [Save.total_stars(), Save.STAGES * Save.MATCHES * 3]
	if Save.prev_login != "":
		info += "     Login terakhir: %s" % Save.prev_login
	add_child(make_label(info, Vector2(0, 664), Vector2(W, 34), 20, HORIZONTAL_ALIGNMENT_CENTER))

	var mb: Button = make_button("", Vector2(1208, 12), Vector2(60, 60), 20, Color(0.8, 0.85, 1.0))
	mb.add_child(make_icon("menu", Vector2(8, 8), Vector2(44, 44), Color.WHITE))
	mb.pressed.connect(_toggle_menu_popup)
	add_child(mb)

# >> Membuka / menutup menu kecil (Tutorial & Exit)
func _toggle_menu_popup() -> void:
	if menu_popup != null and is_instance_valid(menu_popup):
		menu_popup.queue_free()
		menu_popup = null
		return
	menu_popup = Control.new()
	menu_popup.z_index = 50
	add_child(menu_popup)
	var catcher := Button.new()
	catcher.flat = true
	catcher.size = Vector2(W, H)
	catcher.pressed.connect(_toggle_menu_popup)
	menu_popup.add_child(catcher)
	var pn: Panel = make_panel(Vector2(1020, 80), Vector2(246, 150), Color(0.05, 0.08, 0.15, 0.96))
	menu_popup.add_child(pn)
	var b1: Button = make_button("Tutorial", Vector2(14, 14), Vector2(218, 54), 26, Color(0.4, 0.72, 1.0))
	b1.pressed.connect(start_tutorial)
	pn.add_child(b1)
	var b2: Button = make_button("Exit", Vector2(14, 82), Vector2(218, 54), 26, Color(1, 0.4, 0.35))
	b2.pressed.connect(_on_exit_game)
	pn.add_child(b2)

# >> Keluar dari game
func _on_exit_game() -> void:
	_commit_name()
	get_tree().quit()

# >> Tombol MAIN (STAGE)
func _go_stage() -> void:
	_commit_name()
	show_stage_select()

# >> Tombol MULTIPLAYER
func _go_mp() -> void:
	_commit_name()
	show_mp_menu()

# >> Tombol PERSIAPAN
func _go_prep() -> void:
	_commit_name()
	coll_return = "menu"
	coll_tab = "skin"
	coll_sel = ""
	show_collection("prep")

# >> Tombol SHOP
func _go_shop() -> void:
	_commit_name()
	coll_return = "menu"
	coll_tab = "skin"
	coll_sel = ""
	show_collection("shop")

# >> Memulai pertandingan mode tutorial
func start_tutorial() -> void:
	_commit_name()
	mode = "tutorial"
	start_battle()

# ================================================================ stage select
# >> HALAMAN PILIH STAGE (50 kotak, yang terkunci diberi gembok)
func show_stage_select() -> void:
	clear_screen()
	var hs: int = Save.highest_unlocked_stage()
	add_child(make_bg(String(GameData.stage_arena(hs).bg)))
	add_child(make_shade(0.62))
	add_child(make_label("PILIH STAGE", Vector2(150, 10), Vector2(450, 56), 40))
	add_child(make_back_button(show_menu))
	add_child(make_gem_pill(GEM_POS))
	add_child(make_icon("star", Vector2(950, 18), Vector2(34, 34), Color(1, 0.85, 0.2)))
	add_child(make_label("%d/%d" % [Save.total_stars(), Save.STAGES * Save.MATCHES * 3], Vector2(992, 14), Vector2(280, 40), 26))

	var sc := ScrollContainer.new()
	sc.position = Vector2(30, 80)
	sc.size = Vector2(1220, 630)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	var gc := GridContainer.new()
	gc.columns = 5
	gc.add_theme_constant_override("h_separation", 12)
	gc.add_theme_constant_override("v_separation", 12)
	sc.add_child(gc)
	for s in range(1, Save.STAGES + 1):
		var info: Dictionary = GameData.stage_arena(s)
		var unlocked: bool = Save.stage_unlocked(s)
		var b := Button.new()
		style_button(b, GameData.ecol(String(info.el)))
		b.custom_minimum_size = Vector2(228, 120)
		b.disabled = not unlocked
		b.pressed.connect(_on_stage_pressed.bind(s))
		gc.add_child(b)
		var bar := ColorRect.new()
		bar.color = GameData.ecol(String(info.el))
		bar.size = Vector2(8, 120)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(bar)
		b.add_child(make_label("STAGE %d" % s, Vector2(16, 4), Vector2(200, 30), 24))
		b.add_child(make_label(String(info.name), Vector2(16, 34), Vector2(205, 26), 18))
		var el: Label = make_label("Elemen " + GameData.ename(String(info.el)), Vector2(16, 58), Vector2(205, 24), 16)
		el.add_theme_color_override("font_color", GameData.ecol(String(info.el)))
		b.add_child(el)
		var got: int = Save.stage_stars(s)
		b.add_child(make_icon("star", Vector2(16, 88), Vector2(24, 24), Color(1, 0.85, 0.2) if got > 0 else Color(0.35, 0.35, 0.4)))
		b.add_child(make_label("%d/30" % got, Vector2(46, 86), Vector2(100, 28), 20))
		if not unlocked:
			b.modulate = Color(0.62, 0.62, 0.68)
			b.add_child(make_icon("lock", Vector2(176, 78), Vector2(36, 36), Color(0.9, 0.9, 0.9)))
		elif got >= Save.UNLOCK_STARS:
			b.add_child(make_label("SELESAI", Vector2(120, 86), Vector2(100, 28), 16, HORIZONTAL_ALIGNMENT_RIGHT))
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(sc):
		sc.scroll_vertical = maxi(0, ((hs - 1) / 5) * 132 - 40)

# >> Saat sebuah stage dipilih
func _on_stage_pressed(s: int) -> void:
	show_match_select(s)

# >> HALAMAN PILIH MATCH (10 match, yang ke-10 adalah BOSS)
func show_match_select(s: int) -> void:
	clear_screen()
	cur_stage = s
	var info: Dictionary = GameData.stage_arena(s)
	var el: String = String(info.el)
	add_child(make_bg(String(info.bg)))
	add_child(make_shade(0.45))
	add_child(make_back_button(show_stage_select))
	add_child(make_gem_pill(GEM_POS))
	add_child(make_label("STAGE %d - %s" % [s, info.name], Vector2(150, 8), Vector2(560, 50), 36))
	var ec: Label = make_label("Elemen arena: %s   |   Kuat: skin %s   |   Lemah: skin %s" % [GameData.ename(el), GameData.ename(el), GameData.ename(String(GameData.ELEMENTS[el].opp))], Vector2(20, 76), Vector2(1240, 30), 21, HORIZONTAL_ALIGNMENT_CENTER)
	ec.add_theme_color_override("font_color", GameData.ecol(el))
	add_child(ec)
	var sk: Dictionary = GameData.skin(Save.sel_skin)
	add_child(make_label("Skinmu: %s (%s) di arena ini: %s" % [sk.name, GameData.ename(String(sk.el)), GameData.synergy_text(String(sk.el), el)], Vector2(20, 108), Vector2(1240, 30), 21, HORIZONTAL_ALIGNMENT_CENTER))
	var got: int = Save.stage_stars(s)
	add_child(make_label("Bintang stage ini: %d/30  (butuh %d untuk membuka stage berikutnya)" % [got, Save.UNLOCK_STARS], Vector2(20, 140), Vector2(1240, 30), 21, HORIZONTAL_ALIGNMENT_CENTER))

	for m in range(1, Save.MATCHES + 1):
		var i: int = m - 1
		var unlocked: bool = Save.match_unlocked(s, m)
		var st0: int = Save.get_stars(s, m)
		var acc: Color = Color(0.4, 0.75, 1.0)
		if m == Save.MATCHES:
			acc = Color(1, 0.4, 0.35)
		elif st0 >= 3:
			acc = Color(1, 0.85, 0.3)
		var b: Button = make_button("", Vector2(34 + (i % 5) * 242, 196 + (i / 5) * 196), Vector2(226, 176), 20, acc)
		b.disabled = not unlocked
		b.pressed.connect(_on_match_pressed.bind(m))
		add_child(b)
		b.add_child(make_label("MATCH %d" % m, Vector2(0, 8), Vector2(226, 34), 28, HORIZONTAL_ALIGNMENT_CENTER))
		if m == Save.MATCHES:
			var bs: Label = make_label("BOSS", Vector2(0, 40), Vector2(226, 24), 18, HORIZONTAL_ALIGNMENT_CENTER)
			bs.add_theme_color_override("font_color", Color(1, 0.45, 0.35))
			b.add_child(bs)
		var st: int = Save.get_stars(s, m)
		for k in 3:
			b.add_child(make_icon("star" if k < st else "star_off", Vector2(28 + k * 62, 76), Vector2(52, 52), Color(1, 0.85, 0.2) if k < st else Color(0.3, 0.3, 0.36)))
		b.add_child(make_label("%d/3 bintang" % st, Vector2(0, 138), Vector2(226, 28), 18, HORIZONTAL_ALIGNMENT_CENTER))
		if not unlocked:
			b.modulate = Color(0.6, 0.6, 0.66)
			b.add_child(make_icon("lock", Vector2(95, 70), Vector2(48, 56), Color(0.95, 0.95, 0.95)))

	var bsk: Button = make_button("Ganti Skin / Latar", Vector2(440, 604), Vector2(400, 70), 26, Color(0.45, 0.9, 0.5))
	bsk.pressed.connect(_match_to_prep)
	add_child(bsk)

# >> Pindah ke Persiapan dari halaman match, lalu bisa kembali lagi
func _match_to_prep() -> void:
	coll_return = "match"
	coll_tab = "skin"
	coll_sel = ""
	show_collection("prep")

# >> Saat sebuah match dipilih: mulai bertarung
func _on_match_pressed(m: int) -> void:
	mode = "stage"
	cur_match = m
	start_battle()

# ============================================================ Persiapan / Shop
# >> ID skin / latar yang sedang dipakai (tergantung tab)
func _equipped_id() -> String:
	return Save.sel_skin if coll_tab == "skin" else Save.sel_arena

# >> Daftar barang sesuai tab yang dibuka
func _item_list() -> Array:
	return GameData.SKINS if coll_tab == "skin" else GameData.ARENAS

# >> Apakah barang ini sudah dimiliki?
func _owned(id: String) -> bool:
	return Save.owns_skin(id) if coll_tab == "skin" else Save.owns_arena(id)

# >> HALAMAN PERSIAPAN dan SHOP (kind = "prep" atau "shop")
func show_collection(kind: String) -> void:
	clear_screen()
	coll_kind = kind
	if coll_sel == "":
		coll_sel = _equipped_id()
	add_child(make_bg(String(GameData.arena(Save.sel_arena).bg)))
	add_child(make_shade(0.72))
	add_child(make_back_button(_coll_back))
	add_child(make_label("PERSIAPAN" if kind == "prep" else "SHOP", Vector2(142, 10), Vector2(260, 50), 34))
	var t1: Button = make_button("SKIN DINO", Vector2(410, 12), Vector2(150, 50), 22, Color(1, 0.8, 0.3))
	t1.disabled = (coll_tab == "skin")
	t1.pressed.connect(_set_tab.bind("skin"))
	add_child(t1)
	var t2: Button = make_button("LATAR", Vector2(566, 12), Vector2(140, 50), 22, Color(1, 0.8, 0.3))
	t2.disabled = (coll_tab == "arena")
	t2.pressed.connect(_set_tab.bind("arena"))
	add_child(t2)
	add_child(make_gem_pill(GEM_POS + Vector2(30, 0)))

	var sc := ScrollContainer.new()
	sc.position = Vector2(16, 76)
	sc.size = Vector2(654, 634)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	var gc := GridContainer.new()
	gc.columns = 3
	gc.add_theme_constant_override("h_separation", 8)
	gc.add_theme_constant_override("v_separation", 8)
	sc.add_child(gc)
	coll_cards = []
	for it in _item_list():
		var item: Dictionary = it
		var id: String = String(item.id)
		var b := Button.new()
		style_button(b, GameData.tcol(String(item.tier)))
		b.custom_minimum_size = Vector2(204, 204)
		b.pressed.connect(_on_card_pressed.bind(id))
		gc.add_child(b)
		var tr := TextureRect.new()
		tr.position = Vector2(22, 8)
		tr.size = Vector2(160, 100)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if coll_tab == "skin":
			var at := AtlasTexture.new()
			at.atlas = load(GameData.skin_sheet(id, "diam"))
			at.region = Rect2(0, 0, GameData.skin_fw(item), 280)
			tr.texture = at
		else:
			tr.texture = load(String(GameData.arena(id).bg))
		b.add_child(tr)
		b.add_child(make_wrap_label(String(item.name), Vector2(6, 110), Vector2(192, 44), 15, HORIZONTAL_ALIGNMENT_CENTER))
		var tl: Label = make_label(GameData.tname(String(item.tier)), Vector2(8, 156), Vector2(100, 22), 16)
		tl.add_theme_color_override("font_color", GameData.tcol(String(item.tier)))
		b.add_child(tl)
		var el: Label = make_label(GameData.ename(String(item.el)), Vector2(8, 178), Vector2(100, 22), 16)
		el.add_theme_color_override("font_color", GameData.ecol(String(item.el)))
		b.add_child(el)
		var tag: Label = make_label("", Vector2(96, 156), Vector2(102, 22), 15, HORIZONTAL_ALIGNMENT_RIGHT)
		b.add_child(tag)
		var lk: Icon = make_icon("lock", Vector2(166, 168), Vector2(28, 30), Color(0.95, 0.95, 0.95))
		b.add_child(lk)
		var sel := Panel.new()
		sel.size = Vector2(204, 204)
		var sbx := StyleBoxFlat.new()
		sbx.bg_color = Color(0, 0, 0, 0)
		sbx.set_border_width_all(5)
		sbx.border_color = Color(1, 0.85, 0.2)
		sel.add_theme_stylebox_override("panel", sbx)
		sel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(sel)
		coll_cards.append({"id": id, "btn": b, "thumb": tr, "tag": tag, "lock": lk, "sel": sel})

	var dp: Panel = make_panel(Vector2(682, 76), Vector2(584, 634), Color(0.04, 0.06, 0.12, 0.88))
	add_child(dp)
	detail_root = Control.new()
	dp.add_child(detail_root)
	_refresh_cards()
	build_detail()

# >> Tombol Kembali di halaman koleksi
func _coll_back() -> void:
	if coll_return == "match":
		coll_return = "menu"
		show_match_select(cur_stage)
	else:
		show_menu()

# >> Ganti tab SKIN DINO / LATAR
func _set_tab(t: String) -> void:
	coll_tab = t
	coll_sel = ""
	show_collection(coll_kind)

# >> Saat kartu barang diklik
func _on_card_pressed(id: String) -> void:
	coll_sel = id
	_refresh_cards()
	build_detail()

# >> Memperbarui tanda pada kartu (dipakai, dimiliki, harga, gembok)
func _refresh_cards() -> void:
	var eq: String = _equipped_id()
	for c in coll_cards:
		var id: String = String(c.id)
		var owned: bool = _owned(id)
		c.sel.visible = (id == coll_sel)
		c.lock.visible = not owned
		c.thumb.modulate = Color.WHITE if owned else Color(0.4, 0.4, 0.5)
		c.btn.modulate = Color.WHITE if owned else Color(0.8, 0.8, 0.85)
		if id == eq:
			c.tag.text = "DIPAKAI"
			c.tag.add_theme_color_override("font_color", Color(0.5, 1, 0.5))
		elif owned:
			c.tag.text = "Dimiliki"
			c.tag.add_theme_color_override("font_color", Color(0.8, 0.9, 1))
		else:
			var price: int = _price_of(id)
			c.tag.text = "%d gem" % price
			c.tag.add_theme_color_override("font_color", Color(0.5, 0.9, 1))

# >> Harga barang dalam gem
func _price_of(id: String) -> int:
	if coll_tab == "skin":
		return GameData.skin_price(GameData.skin(id))
	return GameData.arena_price(GameData.arena(id))

# >> Panel kanan: pratinjau, keterangan, dan tombol PAKAI / BELI
func build_detail() -> void:
	if detail_root == null or not is_instance_valid(detail_root):
		return
	for c in detail_root.get_children():
		c.queue_free()
	var id: String = coll_sel
	var owned: bool = _owned(id)
	var is_skin: bool = (coll_tab == "skin")
	var item: Dictionary = GameData.skin(id) if is_skin else GameData.arena(id)
	var el: String = String(item.el)
	var tier: String = String(item.tier)

	# pratinjau
	if is_skin:
		var eqa: Dictionary = GameData.arena(Save.sel_arena)
		var bgr := TextureRect.new()
		bgr.texture = load(String(eqa.bg))
		bgr.position = Vector2(12, 12)
		bgr.size = Vector2(560, 250)
		bgr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bgr.stretch_mode = TextureRect.STRETCH_SCALE
		bgr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bgr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		detail_root.add_child(bgr)
		var holder := Node2D.new()
		holder.position = Vector2(292, 252)
		holder.scale = Vector2(0.78, 0.78)
		detail_root.add_child(holder)
		var vis: Dictionary = build_visual(holder, item, false)
		if not owned:
			vis.sprite.modulate = Color(0.55, 0.55, 0.7)
	else:
		var bgp := TextureRect.new()
		bgp.texture = load(String(item.bg))
		bgp.position = Vector2(12, 12)
		bgp.size = Vector2(560, 250)
		bgp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bgp.stretch_mode = TextureRect.STRETCH_SCALE
		bgp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bgp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		detail_root.add_child(bgp)

	detail_root.add_child(make_label(String(item.name), Vector2(16, 268), Vector2(552, 38), 28))
	var tl: Label = make_label(GameData.tname(tier), Vector2(16, 306), Vector2(160, 28), 22)
	tl.add_theme_color_override("font_color", GameData.tcol(tier))
	detail_root.add_child(tl)
	var ell: Label = make_label("Elemen " + GameData.ename(el), Vector2(180, 306), Vector2(240, 28), 22)
	ell.add_theme_color_override("font_color", GameData.ecol(el))
	detail_root.add_child(ell)
	var opp: String = String(GameData.ELEMENTS[el].opp)
	detail_root.add_child(make_wrap_label("Kuat di latar %s, lemah di latar %s" % [GameData.ename(el), GameData.ename(opp)] if is_skin else "Menguatkan skin %s, melemahkan skin %s" % [GameData.ename(el), GameData.ename(opp)], Vector2(16, 336), Vector2(552, 28), 18))

	var y: float = 366.0
	if is_skin:
		var pas: Dictionary = item.pas
		var ult: Dictionary = item.ult
		detail_root.add_child(make_wrap_label("Karisma - %s: %s" % [pas.n, GameData.passive_text(pas)], Vector2(16, y), Vector2(552, 48), 19))
		detail_root.add_child(make_wrap_label("Ultimate - %s: damage x%.2f. %s" % [ult.n, float(ult.m), GameData.FX_DESC[ult.fx]], Vector2(16, y + 48), Vector2(552, 52), 19))
		detail_root.add_child(make_wrap_label(String(item.desc), Vector2(16, y + 102), Vector2(552, 48), 17))
		var cur_a: Dictionary = GameData.arena(Save.sel_arena)
		detail_root.add_child(make_wrap_label("Di latar %s kamu: %s" % [cur_a.name, GameData.synergy_text(el, String(cur_a.el))], Vector2(16, y + 150), Vector2(552, 28), 19))
	else:
		detail_root.add_child(make_wrap_label("Latar ini dipakai di Multiplayer & Tutorial. Di mode Stage, arena mengikuti stage.", Vector2(16, y), Vector2(552, 50), 18))
		var cur_s: Dictionary = GameData.skin(Save.sel_skin)
		detail_root.add_child(make_wrap_label("Skin %s kamu di latar ini: %s" % [cur_s.name, GameData.synergy_text(String(cur_s.el), el)], Vector2(16, y + 56), Vector2(552, 50), 19))

	# tombol aksi
	var eq: String = _equipped_id()
	var btn: Button = make_button("", Vector2(40, 566), Vector2(504, 54), 26, Color(0.45, 0.9, 0.5) if not owned or id != eq else Color(1, 0.85, 0.3))
	if coll_kind == "prep":
		if owned and id == eq:
			btn.text = "SEDANG DIPAKAI"
			btn.disabled = true
		elif owned:
			btn.text = "PAKAI"
			btn.pressed.connect(_equip_selected)
		else:
			btn.text = "TERKUNCI - beli di Shop (%d gem)" % _price_of(id)
			btn.disabled = true
	else:
		if owned:
			btn.text = "DIMILIKI"
			btn.disabled = true
		else:
			var price: int = _price_of(id)
			if Save.gems >= price:
				btn.text = "BELI - %d gem" % price
				btn.pressed.connect(_buy_selected)
			else:
				btn.text = "GEM KURANG (butuh %d)" % price
				btn.disabled = true
	detail_root.add_child(btn)

# >> Memakai skin / latar yang dipilih
func _equip_selected() -> void:
	if coll_tab == "skin":
		if Save.owns_skin(coll_sel):
			Save.sel_skin = coll_sel
	else:
		if Save.owns_arena(coll_sel):
			Save.sel_arena = coll_sel
	Save.save_game()
	_refresh_cards()
	build_detail()

# >> Membeli skin / latar yang dipilih
func _buy_selected() -> void:
	var ok: bool = Save.buy_skin(coll_sel) if coll_tab == "skin" else Save.buy_arena(coll_sel)
	if ok:
		refresh_gems()
		_refresh_cards()
		build_detail()

# =============================================================== multiplayer
# >> Layar pemberitahuan (misalnya koneksi terputus)
func show_notice(text: String) -> void:
	clear_screen()
	Net.stop()
	add_child(make_bg(String(GameData.arena(Save.sel_arena).bg)))
	add_child(make_shade(0.7))
	add_child(make_wrap_label(text, Vector2(240, 230), Vector2(800, 200), 36, HORIZONTAL_ALIGNMENT_CENTER))
	var b: Button = make_button("Menu Utama", Vector2(440, 480), Vector2(400, 80), 30, Color(1, 0.85, 0.3))
	b.pressed.connect(show_menu)
	add_child(b)

# >> HALAMAN MULTIPLAYER
func show_mp_menu() -> void:
	clear_screen()
	Net.stop()
	add_child(make_bg(String(GameData.arena(Save.sel_arena).bg)))
	add_child(make_shade(0.7))
	add_child(make_back_button(show_menu))
	add_child(make_label("MULTIPLAYER", Vector2(0, 40), Vector2(W, 70), 56, HORIZONTAL_ALIGNMENT_CENTER))
	add_child(make_wrap_label("Hubungkan 2 perangkat ke jaringan yang sama (misalnya hotspot HP).\nSatu pemain membuat room, pemain lain bergabung. Tiap pemain memakai skin miliknya sendiri; latar mengikuti latar milik pembuat room.", Vector2(160, 130), Vector2(960, 130), 24, HORIZONTAL_ALIGNMENT_CENTER))
	var bh: Button = make_button("BUAT ROOM", Vector2(250, 330), Vector2(360, 120), 36, Color(1, 0.5, 0.3))
	bh.pressed.connect(mp_host)
	add_child(bh)
	var bj: Button = make_button("GABUNG ROOM", Vector2(670, 330), Vector2(360, 120), 36, Color(0.4, 0.72, 1.0))
	bj.pressed.connect(mp_join)
	add_child(bj)
	var sk: Dictionary = GameData.skin(Save.sel_skin)
	add_child(make_label("Skinmu: %s   |   Latar: %s" % [sk.name, GameData.arena(Save.sel_arena).name], Vector2(0, 500), Vector2(W, 36), 24, HORIZONTAL_ALIGNMENT_CENTER))

# >> Membatalkan room / kembali
func mp_cancel() -> void:
	Net.stop()
	show_mp_menu()

# >> Membuat room dan menampilkan alamat IP
func mp_host() -> void:
	clear_screen()
	add_child(make_bg(String(GameData.arena(Save.sel_arena).bg)))
	add_child(make_shade(0.7))
	add_child(make_label("ROOM DIBUAT", Vector2(0, 40), Vector2(W, 70), 54, HORIZONTAL_ALIGNMENT_CENTER))
	var err: int = Net.host_game(Save.player_name)
	var back: Button = make_button("Batal", Vector2(440, 590), Vector2(400, 70), 28)
	back.pressed.connect(mp_cancel)
	add_child(back)
	if err != OK:
		add_child(make_wrap_label("Gagal membuat room (kode %d). Mungkin port sudah dipakai aplikasi lain." % err, Vector2(240, 250), Vector2(800, 120), 30, HORIZONTAL_ALIGNMENT_CENTER))
		return
	lobby_state = "host_wait"
	lobby_status = make_label("Menunggu pemain lain bergabung...", Vector2(0, 130), Vector2(W, 44), 30, HORIZONTAL_ALIGNMENT_CENTER)
	add_child(lobby_status)
	var ips: PackedStringArray = Net.local_ips()
	var txt: String = "Alamat IP perangkat ini:\n"
	if ips.is_empty():
		txt += "(tidak terdeteksi - pastikan terhubung ke Wi-Fi / hotspot)\n"
	else:
		txt += "\n".join(ips) + "\n"
	txt += "Port: %d" % Net.PORT
	add_child(make_wrap_label(txt, Vector2(240, 210), Vector2(800, 200), 32, HORIZONTAL_ALIGNMENT_CENTER))
	add_child(make_wrap_label("Pemain lain: pilih GABUNG ROOM lalu pilih room ini, atau ketik alamat IP di atas.", Vector2(200, 450), Vector2(880, 90), 24, HORIZONTAL_ALIGNMENT_CENTER))

# >> Halaman gabung room (cari otomatis atau ketik IP)
func mp_join() -> void:
	clear_screen()
	Net.stop()
	add_child(make_bg(String(GameData.arena(Save.sel_arena).bg)))
	add_child(make_shade(0.7))
	add_child(make_label("GABUNG ROOM", Vector2(0, 30), Vector2(W, 70), 54, HORIZONTAL_ALIGNMENT_CENTER))
	var back: Button = make_button("Kembali", Vector2(16, 12), Vector2(120, 50), 22)
	back.pressed.connect(mp_cancel)
	add_child(back)
	lobby_state = "join_input"
	add_child(make_label("Alamat IP room:", Vector2(260, 130), Vector2(300, 44), 26))
	ip_edit = LineEdit.new()
	ip_edit.text = last_ip
	ip_edit.placeholder_text = "contoh: 192.168.43.1"
	ip_edit.position = Vector2(260, 176)
	ip_edit.size = Vector2(500, 56)
	ip_edit.add_theme_font_size_override("font_size", 28)
	add_child(ip_edit)
	var bc: Button = make_button("HUBUNGKAN", Vector2(780, 172), Vector2(240, 64), 26)
	bc.pressed.connect(_on_connect_pressed)
	add_child(bc)
	lobby_status = make_label("Mencari room di jaringan...", Vector2(0, 250), Vector2(W, 40), 24, HORIZONTAL_ALIGNMENT_CENTER)
	add_child(lobby_status)
	found_hosts = {}
	found_box = VBoxContainer.new()
	found_box.position = Vector2(340, 310)
	found_box.size = Vector2(600, 360)
	found_box.add_theme_constant_override("separation", 10)
	add_child(found_box)
	Net.start_listen()

# >> Tombol HUBUNGKAN
func _on_connect_pressed() -> void:
	if ip_edit == null or not is_instance_valid(ip_edit):
		return
	last_ip = ip_edit.text.strip_edges()
	if last_ip != "":
		_connect_to(last_ip)

# >> Mencoba terhubung ke IP tujuan
func _connect_to(ip: String) -> void:
	if lobby_state == "join_wait":
		return
	var err: int = Net.join_game(ip)
	if err != OK:
		if is_instance_valid(lobby_status):
			lobby_status.text = "Alamat IP tidak valid (kode %d)." % err
		return
	lobby_state = "join_wait"
	if is_instance_valid(lobby_status):
		lobby_status.text = "Menghubungkan ke %s ..." % ip

# >> Menambah tombol saat ada room terdeteksi di jaringan
func _on_host_found(ip: String, host_name: String) -> void:
	if lobby_state != "join_input" or found_hosts.has(ip):
		return
	if found_box == null or not is_instance_valid(found_box):
		return
	found_hosts[ip] = host_name
	var b := Button.new()
	b.custom_minimum_size = Vector2(600, 56)
	b.text = "Room milik %s  (%s)" % [host_name, ip]
	b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(_connect_to.bind(ip))
	found_box.add_child(b)
	if is_instance_valid(lobby_status):
		lobby_status.text = "Room ditemukan! Pilih salah satu, atau ketik IP manual."

# >> (Host) lawan sudah terhubung
func _on_client_joined() -> void:
	if lobby_state == "host_wait":
		lobby_state = "host_ready"
		if is_instance_valid(lobby_status):
			lobby_status.text = "Lawan terhubung! Menyiapkan pertandingan..."

# >> (Client) berhasil terhubung, kirim nama dan skin ke host
func _on_joined_host() -> void:
	if lobby_state == "join_wait":
		lobby_state = "join_ready"
		if is_instance_valid(lobby_status):
			lobby_status.text = "Terhubung! Menunggu host memulai..."
		Net.send({"t": "hello", "name": Save.player_name, "skin": Save.sel_skin})

# >> Gagal terhubung
func _on_join_failed() -> void:
	if lobby_state == "join_wait":
		Net.stop()
		lobby_state = "join_input"
		if is_instance_valid(lobby_status):
			lobby_status.text = "Gagal terhubung. Cek IP & pastikan satu jaringan, lalu coba lagi."
		Net.start_listen()

# >> Koneksi terputus
func _on_link_lost() -> void:
	if mode == "net" and in_battle:
		_opponent_left()
	elif lobby_state != "":
		show_notice("Koneksi terputus.")

# >> Memproses pesan dari lawan:
# >> hello = perkenalan, start = mulai, ans = jawaban, act = jurus, quit = keluar
func _on_net_msg(m: Dictionary) -> void:
	var t: String = String(m.get("t", ""))
	match t:
		"hello":
			if Net.is_host and (lobby_state == "host_wait" or lobby_state == "host_ready"):
				net_opp_name = String(m.get("name", "Lawan"))
				net_opp_skin = String(GameData.skin(String(m.get("skin", "tyran"))).id)
				net_seed = rng.randi()
				net_arena_id = String(GameData.arena(Save.sel_arena).id)
				Net.send({"t": "start", "seed": net_seed, "arena": net_arena_id, "name": Save.player_name, "skin": Save.sel_skin})
				lobby_state = ""
				mode = "net"
				local_idx = 0
				start_battle()
		"start":
			if not Net.is_host and (lobby_state == "join_ready" or lobby_state == "join_wait"):
				net_seed = int(m.get("seed", 1))
				net_arena_id = String(GameData.arena(String(m.get("arena", "hutan_awal"))).id)
				net_opp_name = String(m.get("name", "Lawan"))
				net_opp_skin = String(GameData.skin(String(m.get("skin", "tyran"))).id)
				lobby_state = ""
				mode = "net"
				local_idx = 1
				start_battle()
		"ans":
			inbox_ans.append(int(m.get("i", -1)))
			_try_consume_ans()
		"act":
			inbox_act.append(int(m.get("i", 0)))
			_try_consume_act()
		"quit":
			if mode == "net" and in_battle:
				_opponent_left()
			elif lobby_state != "":
				show_notice("Lawan membatalkan koneksi.")

# >> Memakai jawaban lawan yang masuk antrean (jika soalnya sudah tampil)
func _try_consume_ans() -> void:
	if q_open and not q_resolved and not q_local and inbox_ans.size() > 0:
		var i: int = int(inbox_ans.pop_front())
		_on_answer(i, true)

# >> Memakai jurus lawan yang masuk antrean
func _try_consume_act() -> void:
	if waiting_remote_act and inbox_act.size() > 0:
		waiting_remote_act = false
		action_chosen.emit(int(inbox_act.pop_front()))

# >> Lawan keluar di tengah pertandingan: kita menang
func _opponent_left() -> void:
	if opp_left_handled:
		return
	opp_left_handled = true
	if over:
		return
	over = true
	await stop_battle()
	show_notice("Lawan keluar dari pertandingan.\nKamu menang!")

# ================================================================== battle UI
# >> Membuat data petarung (HP, MP, pengali serangan, pasif, sprite).
# >> Dictionary yang dikembalikan menjadi "kartu status" petarung
func make_fighter(skin_id: String, is_local: bool, fname: String, hp_scale: float, atk_scale: float, use_tier: bool, ai: bool, idx: int) -> Dictionary:
	var sk: Dictionary = GameData.skin(skin_id)
	var holder := Node2D.new()
	var bx: float = PLAYER_X if is_local else ENEMY_X
	holder.position = Vector2(bx, FEET_Y)
	add_child(holder)
	var vis: Dictionary = build_visual(holder, sk, not is_local)

	var tier: Dictionary = GameData.TIERS[sk.tier]
	var syn: float = GameData.synergy(String(sk.el), String(cur_arena.el))
	var atk_m: float = syn * atk_scale
	if use_tier:
		atk_m *= float(tier.atk)
	var heal_m: float = syn
	var mp_m: float = 1.0
	var armor: float = 1.0
	var crit: float = BASE_CRIT
	var vamp: float = 0.0
	var thorn: float = 0.0
	var pas: Dictionary = sk.pas
	var pv: float = float(pas.v)
	match String(pas.k):
		"atk":
			atk_m *= 1.0 + pv
		"armor":
			armor = 1.0 - pv
		"crit":
			crit += pv
		"heal":
			heal_m *= 1.0 + pv
		"mp":
			mp_m = 1.0 + pv
		"vamp":
			vamp = pv
		"thorn":
			thorn = pv
	return {
		"name": fname, "sk": sk, "hp": MAX_HP * hp_scale, "max_hp": MAX_HP * hp_scale,
		"mp": START_MP, "guard": false, "dead": false, "ai": ai, "idx": idx,
		"atk_m": atk_m, "heal_m": heal_m, "mp_m": mp_m, "armor": armor, "crit": crit,
		"vamp": vamp, "thorn": thorn, "syn": syn,
		"cs": 0, "ws": 0, "ult_pending": false, "burn": 0, "weak": 0,
		"is_local": is_local, "holder": holder, "sprite": vis.sprite, "glow": vis.glow,
		"parts": vis.parts, "base_x": bx,
	}

# >> Membuat panel HP dan MP
func make_hud(f: Dictionary, pos: Vector2) -> void:
	var panel: Panel = make_panel(pos, Vector2(440, 124), Color(0, 0, 0, 0.55))
	add_child(panel)
	panel.add_child(make_label("%s  -  %s" % [f.name, f.sk.name], Vector2(12, 2), Vector2(420, 28), 20))
	var hb := ProgressBar.new()
	hb.position = Vector2(12, 34)
	hb.size = Vector2(270, 20)
	hb.show_percentage = false
	hb.max_value = f.max_hp
	hb.value = f.hp
	style_bar(hb, Color(0.2, 0.8, 0.25))
	panel.add_child(hb)
	var hl: Label = make_label("", Vector2(288, 30), Vector2(150, 26), 16)
	panel.add_child(hl)
	var mb := ProgressBar.new()
	mb.position = Vector2(12, 60)
	mb.size = Vector2(270, 16)
	mb.show_percentage = false
	mb.max_value = MAX_MP
	mb.value = f.mp
	style_bar(mb, Color(0.25, 0.55, 1.0))
	panel.add_child(mb)
	var ml: Label = make_label("", Vector2(288, 54), Vector2(150, 26), 16)
	panel.add_child(ml)
	var s1: Label = make_label("", Vector2(12, 80), Vector2(420, 22), 15)
	s1.add_theme_color_override("font_color", GameData.ecol(String(f.sk.el)))
	panel.add_child(s1)
	var s2: Label = make_label("", Vector2(12, 99), Vector2(420, 22), 15)
	panel.add_child(s2)
	f["hp_bar"] = hb
	f["hp_lbl"] = hl
	f["mp_bar"] = mb
	f["mp_lbl"] = ml
	f["st1"] = s1
	f["st2"] = s2
	update_hud(f, false)

# >> Memperbarui angka dan bar HP / MP
func update_hud(f: Dictionary, animate: bool = true) -> void:
	f.hp_lbl.text = "HP %d/%d" % [int(f.hp), int(f.max_hp)]
	f.mp_lbl.text = "MP %d/%d" % [int(f.mp), int(MAX_MP)]
	if animate:
		var t := create_tween().set_parallel(true)
		t.tween_property(f.hp_bar, "value", f.hp, 0.35)
		t.tween_property(f.mp_bar, "value", f.mp, 0.35)
	else:
		f.hp_bar.value = f.hp
		f.mp_bar.value = f.mp
	update_status()

# >> Teks status baris 1: kecocokan elemen dengan arena
func status_line1(f: Dictionary) -> String:
	return "Elemen %s: %s" % [GameData.ename(String(f.sk.el)), GameData.synergy_text(String(f.sk.el), String(cur_arena.el))]

# >> Teks status baris 2: hitungan benar/salah dan efek aktif
func status_line2(f: Dictionary) -> String:
	var parts: Array = []
	if not f.ai:
		parts.append("Benar %d/%d" % [f.cs, STREAK_NEEDED + 1])
		parts.append("Salah %d/%d" % [f.ws, WRONG_LIMIT])
	if f.guard:
		parts.append("BERTAHAN")
	if f.burn > 0:
		parts.append("TERBAKAR")
	if f.weak > 0:
		parts.append("LEMAH")
	if f.ult_pending:
		parts.append("ULTIMATE SIAP!")
	return "  |  ".join(parts)

# >> Memperbarui teks status semua petarung
func update_status() -> void:
	for f in fighters:
		if f.has("st1") and is_instance_valid(f.st1):
			f.st1.text = status_line1(f)
			f.st2.text = status_line2(f)

# >> Menentukan warna tulisan pada catatan pertarungan
func _log_color(txt: String) -> Color:
	if txt.contains("ULTIMATE"):
		return Color(1, 0.85, 0.3)
	if txt.contains("BENAR"):
		return Color(0.55, 1, 0.6)
	if txt.contains("SALAH") or txt.contains("tumbang"):
		return Color(1, 0.5, 0.5)
	if txt.contains("terbakar") or txt.contains("memantulkan"):
		return Color(1, 0.62, 0.3)
	if txt.contains("terkena"):
		return Color(1, 0.75, 0.5)
	if txt.contains("memulihkan") or txt.contains("menyerap"):
		return Color(0.55, 1, 0.75)
	if txt.contains("bertahan") or txt.contains("melemah") or txt.contains("menyedot"):
		return Color(0.65, 0.85, 1)
	return Color(0.93, 0.96, 1)

# >> Menambah satu baris ke catatan pertarungan
func add_log(txt: String) -> void:
	log_count += 1
	if not is_instance_valid(log_label):
		return
	if log_count > 60:
		log_label.clear()
		log_count = 1
	var c: Color = _log_color(txt)
	var line: String = "[color=#%s]\u2022 %s[/color]" % [c.to_html(false), txt.replace("[", "(")]
	if log_count > 1:
		log_label.append_text("\n")
	log_label.append_text(line)

# >> Angka melayang (damage / heal) yang naik lalu memudar
func float_text(txt: String, pos: Vector2, col: Color, fsize: int = 34) -> void:
	var l: Label = make_label(txt, pos - Vector2(100, 0), Vector2(200, 44), fsize, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_color_override("font_color", col)
	l.z_index = 10
	add_child(l)
	var t := create_tween().set_parallel(true)
	t.tween_property(l, "position:y", l.position.y - 70.0, 1.0)
	t.tween_property(l, "modulate:a", 0.0, 1.0)
	t.chain().tween_callback(l.queue_free)

# >> Tulisan besar di tengah layar (misalnya "GILIRAN ...")
func banner(txt: String, col: Color, hold: float = 1.0) -> void:
	var l: Label = make_label(txt, Vector2(0, 230), Vector2(W, 90), 64, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_color_override("font_color", col)
	l.z_index = 30
	l.modulate.a = 0.0
	add_child(l)
	var t := create_tween()
	t.tween_property(l, "modulate:a", 1.0, 0.2)
	t.tween_interval(hold)
	t.tween_property(l, "modulate:a", 0.0, 0.3)
	await t.finished
	l.queue_free()

# >> Kilatan layar saat ultimate
func screen_flash(col: Color) -> void:
	var r := ColorRect.new()
	r.color = Color(col.r, col.g, col.b, 0.55)
	r.size = Vector2(W, H)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.z_index = 25
	add_child(r)
	var t := create_tween()
	t.tween_property(r, "modulate:a", 0.0, 0.5)
	t.tween_callback(r.queue_free)

# >> Memutar animasi petarung
func fplay(f: Dictionary, anim: String) -> void:
	if is_instance_valid(f.sprite):
		f.sprite.play(anim)

# ================================================================ battle setup
# >> Memilih skin musuh acak yang elemennya sama dengan arena
func enemy_skin_for(el: String) -> String:
	var c: Array = []
	for s in GameData.SKINS:
		if s.el == el:
			c.append(s.id)
	if c.is_empty():
		for s in GameData.SKINS:
			c.append(s.id)
	return String(c[rng.randi_range(0, c.size() - 1)])

# >> MENYIAPKAN PERTANDINGAN: reset data, pilih arena, hitung kekuatan musuh,
# >> buat petarung dan tombol, hitung mundur, lalu mulai battle_loop
func start_battle() -> void:
	clear_screen()
	get_tree().paused = false
	aborted = false
	over = false
	loop_running = false
	counting_down = false
	opp_left_handled = false
	total_asked = 0
	total_correct = 0
	total_wrong = 0
	tut_turns = 0
	tut_seen = {}
	log_count = 0
	q_open = false
	q_resolved = true
	waiting_action = false
	waiting_remote_act = false
	inbox_ans = []
	inbox_act = []
	q_pool = []

	if mode == "net":
		rng.seed = net_seed
		cur_arena = GameData.arena(net_arena_id)
	else:
		rng.randomize()
		if mode == "stage":
			cur_arena = GameData.stage_arena(cur_stage)
		else:
			cur_arena = GameData.arena(Save.sel_arena)
	add_child(make_bg(String(cur_arena.bg)))

	var hp_s: float = 1.0
	var atk_s: float = 1.0
	var boss: bool = false
	if mode == "stage":
		var lvl: int = (cur_stage - 1) * Save.MATCHES + cur_match
		hp_s = 1.0 + float(lvl) * ENEMY_HP_PER_LEVEL
		atk_s = 1.0 + float(lvl) * ENEMY_ATK_PER_LEVEL
		if cur_match == Save.MATCHES:
			boss = true
			hp_s *= BOSS_HP_MULT
			atk_s *= BOSS_ATK_MULT
	elif mode == "tutorial":
		hp_s = 0.5
		atk_s = 0.4

	if mode == "net":
		p = make_fighter(Save.sel_skin, true, Save.player_name, 1.0, 1.0, true, false, local_idx)
		e = make_fighter(net_opp_skin, false, net_opp_name, 1.0, 1.0, true, false, 1 - local_idx)
		fighters = [p, e] if local_idx == 0 else [e, p]
	else:
		p = make_fighter(Save.sel_skin, true, Save.player_name, 1.0, 1.0, true, false, 0)
		var en: String = ENEMY_NAME + (" BOSS" if boss else "")
		e = make_fighter(enemy_skin_for(String(cur_arena.el)), false, en, hp_s, atk_s, false, true, 1)
		fighters = [p, e]
	make_hud(p, Vector2(16, 10))
	make_hud(e, Vector2(772, 10))

	var title: String = "MULTIPLAYER"
	if mode == "stage":
		title = "STAGE %d - MATCH %d" % [cur_stage, cur_match]
	elif mode == "tutorial":
		title = "TUTORIAL"
	add_child(make_label(title, Vector2(460, 10), Vector2(310, 32), 24, HORIZONTAL_ALIGNMENT_CENTER))
	var an: Label = make_label("%s (%s)" % [cur_arena.name, GameData.ename(String(cur_arena.el))], Vector2(460, 42), Vector2(310, 28), 20, HORIZONTAL_ALIGNMENT_CENTER)
	an.add_theme_color_override("font_color", GameData.ecol(String(cur_arena.el)))
	add_child(an)

	var lp: Panel = make_panel(Vector2(16, 140), Vector2(440, 156), Color(0.02, 0.05, 0.1, 0.62))
	add_child(lp)
	var lh: Label = make_label("CATATAN PERTARUNGAN", Vector2(14, 3), Vector2(300, 24), 15)
	lh.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	lp.add_child(lh)
	var lsep := ColorRect.new()
	lsep.color = Color(1, 1, 1, 0.22)
	lsep.position = Vector2(10, 28)
	lsep.size = Vector2(420, 1)
	lsep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lp.add_child(lsep)
	log_label = RichTextLabel.new()
	log_label.bbcode_enabled = true
	log_label.scroll_active = true
	log_label.scroll_following = true
	log_label.position = Vector2(12, 32)
	log_label.size = Vector2(418, 118)
	log_label.add_theme_font_size_override("normal_font_size", 17)
	log_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	log_label.add_theme_constant_override("outline_size", 4)
	log_label.add_theme_constant_override("line_separation", 3)
	log_label.get_v_scroll_bar().modulate.a = 0.0
	lp.add_child(log_label)

	action_bar = Control.new()
	action_bar.visible = false
	add_child(action_bar)
	var bar_bg := ColorRect.new()
	bar_bg.color = Color(0, 0, 0, 0.7)
	bar_bg.position = Vector2(0, 628)
	bar_bg.size = Vector2(W, 92)
	action_bar.add_child(bar_bg)
	action_hint = make_label("Jawaban BENAR!\nPilih aksi:", Vector2(14, 640), Vector2(230, 70), 20)
	action_bar.add_child(action_hint)
	var names := ["1. Serang Biasa", "2. Terkam\nButuh %d MP" % int(COST_POUNCE), "3. Bertahan\n(+MP banyak)", "4. Pulihkan HP\nButuh %d MP" % int(COST_HEAL)]
	action_buttons = []
	for i in 4:
		var acc: Color = [Color(1, 0.42, 0.35), Color(1, 0.65, 0.25), Color(0.4, 0.72, 1.0), Color(0.45, 0.9, 0.5)][i]
		var b: Button = make_button(names[i], Vector2(250 + i * 258, 638), Vector2(248, 72), 20, acc)
		b.pressed.connect(_on_action_pressed.bind(i))
		action_bar.add_child(b)
		action_buttons.append(b)
	wait_lbl = make_label("", Vector2(0, 650), Vector2(W, 40), 28, HORIZONTAL_ALIGNMENT_CENTER)
	wait_lbl.visible = false
	add_child(wait_lbl)

	pause_btn = make_button("", Vector2(1222, 14), Vector2(48, 48), 16, Color(0.8, 0.85, 1.0))
	pause_btn.add_child(make_icon("pause", Vector2(6, 6), Vector2(36, 36), Color.WHITE))
	pause_btn.pressed.connect(open_pause_menu)
	add_child(pause_btn)

	in_battle = true
	add_log("Arena %s - elemen %s" % [cur_arena.name, GameData.ename(String(cur_arena.el))])
	add_log("%s melawan %s!" % [p.name, e.name])
	update_status()
	await countdown(3)
	if aborted:
		return
	await banner("%s  VS  %s" % [String(p.name).to_upper(), String(e.name).to_upper()], Color(1, 0.95, 0.5), 1.0)
	if aborted:
		return
	battle_loop()

# >> Hitung mundur sebelum mulai / lanjut
func countdown(secs: int) -> void:
	counting_down = true
	var layer := Control.new()
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.z_index = 100
	layer.size = Vector2(W, H)
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.size = Vector2(W, H)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(dim)
	layer.add_child(make_label("Bersiap!", Vector2(0, 140), Vector2(W, 50), 36, HORIZONTAL_ALIGNMENT_CENTER))
	var lbl: Label = make_label("", Vector2(0, 190), Vector2(W, 230), 170, HORIZONTAL_ALIGNMENT_CENTER)
	lbl.add_theme_color_override("font_color", Color(1, 0.9, 0.3))
	layer.add_child(lbl)
	for i in range(secs, 0, -1):
		if not is_instance_valid(lbl):
			break
		lbl.text = str(i)
		await get_tree().create_timer(1.0).timeout
	if is_instance_valid(layer):
		layer.queue_free()
	counting_down = false

# ------------------------------------------------------------------- pause
# >> Menu jeda (mode online tidak bisa dijeda)
func open_pause_menu() -> void:
	if pause_layer != null and is_instance_valid(pause_layer):
		return
	if over or counting_down or not in_battle or aborted:
		return
	if mode != "net":
		get_tree().paused = true
	pause_layer = Control.new()
	pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_layer.z_index = 90
	pause_layer.size = Vector2(W, H)
	add_child(pause_layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.size = Vector2(W, H)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_layer.add_child(dim)
	var pn: Panel = make_panel(Vector2(440, 130), Vector2(400, 440), Color(0.05, 0.08, 0.15, 0.97))
	pause_layer.add_child(pn)
	pn.add_child(make_label("JEDA" if mode != "net" else "MENU", Vector2(0, 12), Vector2(400, 50), 38, HORIZONTAL_ALIGNMENT_CENTER))
	var y: float = 80.0
	if mode != "net":
		var br: Button = make_button("Restart", Vector2(40, y), Vector2(320, 74), 30, Color(1, 0.65, 0.25))
		br.pressed.connect(_pause_restart)
		pn.add_child(br)
		y += 92.0
	else:
		pn.add_child(make_wrap_label("Pertandingan online tidak bisa dijeda.", Vector2(20, y), Vector2(360, 50), 20, HORIZONTAL_ALIGNMENT_CENTER))
		y += 70.0
	var bc: Button = make_button("Lanjut", Vector2(40, y), Vector2(320, 74), 30, Color(0.45, 0.9, 0.5))
	bc.pressed.connect(_pause_continue)
	pn.add_child(bc)
	y += 92.0
	var bx: Button = make_button("Exit", Vector2(40, y), Vector2(320, 74), 30, Color(1, 0.4, 0.35))
	bx.pressed.connect(_pause_exit)
	pn.add_child(bx)

# >> Menutup menu jeda
func _close_pause_layer() -> void:
	if pause_layer != null and is_instance_valid(pause_layer):
		pause_layer.queue_free()
	pause_layer = null

# >> Tombol Lanjut
func _pause_continue() -> void:
	_close_pause_layer()
	if mode == "net":
		return
	await countdown(3)
	get_tree().paused = false

# >> Tombol Restart
func _pause_restart() -> void:
	_close_pause_layer()
	await restart_battle()

# >> Tombol Exit
func _pause_exit() -> void:
	_close_pause_layer()
	await exit_to_menu()

# >> Membatalkan pertarungan: lepaskan semua yang sedang menunggu (await)
func abort_battle() -> void:
	aborted = true
	if q_open and not q_resolved:
		q_resolved = true
		answered.emit(false)
	if waiting_action:
		waiting_action = false
		action_chosen.emit(-1)
	tut_next.emit()

# >> Menghentikan pertarungan dan menunggu loop benar-benar selesai
func stop_battle() -> void:
	get_tree().paused = false
	if loop_running:
		abort_battle()
		# abort_battle() bisa langsung menamatkan loop (mis. sedang menunggu kotak tutorial),
		# jadi hanya tunggu bila loop memang belum selesai.
		if loop_running:
			await loop_ended
	else:
		aborted = true

# >> Mengulang pertandingan
func restart_battle() -> void:
	await stop_battle()
	await start_battle()

# >> Keluar ke menu utama
func exit_to_menu() -> void:
	if mode == "net":
		Net.send({"t": "quit"})
	await stop_battle()
	if mode == "net":
		Net.stop()
	show_menu()

# ----------------------------------------------------------------- tutorial
# >> Menampilkan kotak penjelasan tutorial, menunggu tombol Lanjut
func tut_say(text: String) -> void:
	if mode != "tutorial" or aborted:
		return
	tut_box = make_panel(Vector2(140, 500), Vector2(1000, 120), Color(0.08, 0.13, 0.28, 0.97))
	tut_box.z_index = 60
	add_child(tut_box)
	var row := HBoxContainer.new()
	row.position = Vector2(18, 10)
	row.size = Vector2(964, 100)
	row.add_theme_constant_override("separation", 18)
	tut_box.add_child(row)
	var tl := Label.new()
	tl.text = text
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tl.custom_minimum_size = Vector2(300, 0)
	tl.clip_text = true
	tl.add_theme_font_size_override("font_size", 19)
	tl.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	row.add_child(tl)
	var b: Button = make_button("Lanjut", Vector2.ZERO, Vector2(140, 64), 24, Color(0.45, 0.9, 0.5))
	b.custom_minimum_size = Vector2(140, 64)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(_on_tut_next)
	row.add_child(b)
	await tut_next
	if tut_box != null and is_instance_valid(tut_box):
		tut_box.queue_free()
	tut_box = null

# >> Tombol Lanjut pada tutorial
func _on_tut_next() -> void:
	tut_next.emit()

# >> Menampilkan suatu tips hanya satu kali
func tut_once(key: String, text: String) -> void:
	if mode == "tutorial" and not tut_seen.has(key):
		tut_seen[key] = true
		await tut_say(text)

# ================================================================== loop
# >> LOOP GILIRAN: kedua petarung bergantian sampai ada yang tumbang
func battle_loop() -> void:
	loop_running = true
	var turn: int = 0
	while not over and not aborted:
		var fi: int = turn % 2
		await do_turn(fighters[fi], fighters[1 - fi])
		turn += 1
	loop_running = false
	loop_ended.emit()
	if aborted:
		return
	await wait(0.8)
	if aborted:
		return
	end_game()

# >> Satu giliran: cek luka bakar -> ultimate / AI / pemain -> akhiri giliran
func do_turn(f: Dictionary, o: Dictionary) -> void:
	f.guard = false
	f.sprite.modulate = Color.WHITE
	update_status()
	await wait(0.4)
	if aborted:
		return
	var col: Color = Color(0.7, 1, 0.7) if f.is_local else Color(1, 0.6, 0.5)
	await banner("GILIRAN %s" % String(f.name).to_upper(), col, 0.35)
	if aborted:
		return
	await take_burn(f)
	if over or aborted:
		return
	if f.ult_pending:
		f.ult_pending = false
		update_status()
		await laser_attack(f, o)
	elif f.ai:
		await tut_once("enemy", TUT_TIPS[4])
		if aborted:
			return
		await perform(f, o, ai_choose(f))
	else:
		await human_turn(f, o)
	if over or aborted:
		return
	end_turn(f)
	await wait(0.3)

# >> Giliran manusia: jawab soal dulu.
# >> Benar = pilih jurus (benar ke-4 beruntun = ultimate).
# >> Salah = bertahan otomatis (salah 3x beruntun = lawan dapat ultimate)
func human_turn(f: Dictionary, o: Dictionary) -> void:
	var local: bool = f.is_local
	if mode == "tutorial" and local:
		tut_turns += 1
		match tut_turns:
			1:
				await tut_say(TUT_TIPS[0])
				if not aborted:
					await tut_say(TUT_TIPS[1])
			3:
				await tut_say(TUT_TIPS[5])
			4:
				await tut_say(TUT_TIPS[6])
			5:
				await tut_say(TUT_TIPS[7])
		if aborted:
			return
	var correct: bool = await ask_question(f, local)
	if aborted:
		return
	if local:
		total_asked += 1
		if correct:
			total_correct += 1
		else:
			total_wrong += 1
	if correct:
		f.cs += 1
		f.ws = 0
		add_log("%s menjawab BENAR! (beruntun: %d)" % [f.name, f.cs])
		update_status()
		if f.cs > STREAK_NEEDED:
			f.cs = 0
			update_status()
			add_log("Benar 4x beruntun! ULTIMATE!")
			await laser_attack(f, o)
		else:
			if local:
				await tut_once("actions", TUT_TIPS[2])
				if aborted:
					return
			var idx: int = await choose_action(f, local)
			if aborted or idx < 0:
				return
			await perform(f, o, idx)
	else:
		f.ws += 1
		f.cs = 0
		add_log("%s SALAH / waktu habis! Serangan batal." % f.name)
		if local:
			await tut_once("wrong", TUT_TIPS[3])
			if aborted:
				return
		await guard_action(f, AUTO_GUARD_MP)
		if f.ws >= WRONG_LIMIT:
			f.ws = 0
			o.ult_pending = true
			add_log("Salah %dx beruntun! %s akan ULTIMATE!" % [WRONG_LIMIT, o.name])
		update_status()

# >> Mengurangi HP karena efek terbakar
func take_burn(f: Dictionary) -> void:
	if f.burn <= 0:
		return
	f.burn -= 1
	var d: float = minf(f.hp, BURN_DMG)
	f.hp -= d
	add_log("%s terbakar -%d HP" % [f.name, int(d)])
	float_text("-%d" % int(d), fighter_pos(f), Color(1, 0.55, 0.2))
	update_hud(f)
	await wait(0.5)
	if f.hp <= 0.0:
		await kill(f)

# >> Akhir giliran: regen MP dan kurangi durasi efek lemah
func end_turn(f: Dictionary) -> void:
	f.mp = minf(MAX_MP, f.mp + REGEN_MP * f.mp_m)
	if f.weak > 0:
		f.weak -= 1
	update_hud(f)

# >> Petarung tumbang: putar animasi mati, pertandingan selesai
func kill(f: Dictionary) -> void:
	if f.dead:
		return
	f.dead = true
	over = true
	add_log("%s tumbang!" % f.name)
	f.sprite.modulate = Color.WHITE
	fplay(f, "mati")
	if f.glow != null and is_instance_valid(f.glow):
		f.glow.visible = false
	if f.parts != null and is_instance_valid(f.parts):
		f.parts.emitting = false
	await wait(1.2)

# ================================================================ soal
# >> Mengambil soal acak tanpa berulang sampai semua soal habis
func next_question() -> Dictionary:
	if q_pool.is_empty():
		for i in Questions.ALL.size():
			q_pool.append(i)
		rshuffle(q_pool)
	return Questions.ALL[q_pool.pop_back()]

# >> Menampilkan soal, mengacak pilihan, lalu menunggu jawaban.
# >> Mengembalikan true jika benar
func ask_question(f: Dictionary, local: bool) -> bool:
	var q: Dictionary = next_question()
	var opts: Array = q.o.duplicate()
	var right: String = q.o[0]
	rshuffle(opts)
	q_correct_idx = opts.find(right)
	q_local = local

	q_panel = make_panel(Vector2(140, 120), Vector2(1000, 410), Color(0.05, 0.08, 0.15, 0.93))
	q_panel.z_index = 20
	add_child(q_panel)
	var ttl: String = "SOAL untuk %s" % f.name if local else "%s sedang menjawab..." % f.name
	q_title = make_label(ttl, Vector2(20, 10), Vector2(600, 34), 26)
	q_panel.add_child(q_title)
	q_time_total = BASE_TIME
	q_time_left = q_time_total
	q_time_lbl = make_label("", Vector2(600, 10), Vector2(380, 34), 24, HORIZONTAL_ALIGNMENT_RIGHT)
	q_panel.add_child(q_time_lbl)
	q_bar = ProgressBar.new()
	q_bar.position = Vector2(20, 52)
	q_bar.size = Vector2(960, 16)
	q_bar.show_percentage = false
	q_bar.max_value = q_time_total
	q_bar.value = q_time_total
	style_bar(q_bar, Color(0.3, 0.85, 0.4))
	q_panel.add_child(q_bar)
	q_panel.add_child(make_wrap_label(String(q.q), Vector2(24, 82), Vector2(952, 120), 32))
	q_buttons = []
	for i in 4:
		var b: Button = make_button("%d.  %s" % [i + 1, opts[i]], Vector2(20 + (i % 2) * 490, 214 + (i / 2) * 92), Vector2(470, 80), 24)
		b.pressed.connect(_on_answer.bind(i))
		b.disabled = not local
		q_panel.add_child(b)
		q_buttons.append(b)

	q_resolved = false
	q_open = true
	input_mode = "question" if local else "none"
	if not local:
		_try_consume_ans()
	var result: bool = await answered
	q_open = false
	return result

# >> Memproses jawaban (idx -1 = waktu habis) dan mewarnai benar/salah
func _on_answer(idx: int, from_remote: bool = false) -> void:
	if q_resolved:
		return
	if not from_remote and not q_local:
		return
	q_resolved = true
	input_mode = "none"
	if mode == "net" and not from_remote:
		Net.send({"t": "ans", "i": idx})
	for i in q_buttons.size():
		q_buttons[i].disabled = true
		if i == q_correct_idx:
			q_buttons[i].modulate = Color(0.5, 1.0, 0.5)
		elif i == idx:
			q_buttons[i].modulate = Color(1.0, 0.45, 0.45)
	if idx == -1:
		q_title.text = "WAKTU HABIS!"
	elif idx == q_correct_idx:
		q_title.text = "BENAR!"
	else:
		q_title.text = "SALAH!"
	await wait(1.3)
	if is_instance_valid(q_panel):
		q_panel.queue_free()
	answered.emit(idx == q_correct_idx)

# >> Menampilkan tombol jurus dan menunggu pilihan.
# >> Mengembalikan 0=Serang, 1=Terkam, 2=Bertahan, 3=Pulihkan
func choose_action(f: Dictionary, local: bool) -> int:
	if local:
		action_bar.visible = true
		action_hint.text = "Jawaban BENAR!\nMP kamu: %d" % int(f.mp)
		var pounce_ok: bool = f.mp >= COST_POUNCE
		var heal_ok: bool = f.mp >= COST_HEAL
		action_buttons[1].text = "2. Terkam\nButuh %d MP%s" % [int(COST_POUNCE), "" if pounce_ok else " (MP kurang)"]
		action_buttons[3].text = "4. Pulihkan HP\nButuh %d MP%s" % [int(COST_HEAL), "" if heal_ok else " (MP kurang)"]
		action_buttons[0].disabled = false
		action_buttons[1].disabled = not pounce_ok
		action_buttons[2].disabled = false
		action_buttons[3].disabled = (not heal_ok) or f.hp >= f.max_hp
		input_mode = "action"
	else:
		input_mode = "none"
		wait_lbl.text = "Menunggu %s memilih jurus..." % f.name
		wait_lbl.visible = true
		if inbox_act.size() > 0:
			wait_lbl.visible = false
			return int(inbox_act.pop_front())
	waiting_action = true
	waiting_remote_act = not local
	var idx: int = await action_chosen
	waiting_action = false
	waiting_remote_act = false
	input_mode = "none"
	action_bar.visible = false
	if is_instance_valid(wait_lbl):
		wait_lbl.visible = false
	return idx

# >> Saat tombol jurus ditekan
func _on_action_pressed(i: int) -> void:
	if input_mode == "action" and not action_buttons[i].disabled:
		input_mode = "none"
		if mode == "net":
			Net.send({"t": "act", "i": i})
		action_chosen.emit(i)

# >> Dijalankan setiap frame: menghitung mundur waktu soal
func _process(delta: float) -> void:
	if q_open and not q_resolved:
		q_time_left -= delta
		if is_instance_valid(q_bar):
			q_bar.value = maxf(0.0, q_time_left)
			q_time_lbl.text = "Sisa waktu: %d dtk" % int(ceil(maxf(0.0, q_time_left)))
			if q_time_left < 10.0:
				style_bar(q_bar, Color(0.95, 0.3, 0.25))
		if q_time_left <= 0.0 and q_local:
			_on_answer(-1)

# >> Kontrol keyboard: tombol 1-4 untuk menjawab / memilih jurus
func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var idx: int = event.keycode - KEY_1
	if idx < 0 or idx > 3:
		return
	if input_mode == "question":
		_on_answer(idx)
	elif input_mode == "action":
		_on_action_pressed(idx)

# ================================================================ aksi
# >> Menjalankan jurus yang dipilih (m = 0..3)
func perform(att: Dictionary, tgt: Dictionary, m: int) -> void:
	if m == 0:
		add_log("%s menyerang!" % att.name)
		await melee(att, tgt, DMG_BASIC, 200.0)
	elif m == 1:
		att.mp -= COST_POUNCE
		update_hud(att)
		add_log("%s menerkam! (MP -%d)" % [att.name, int(COST_POUNCE)])
		await melee(att, tgt, DMG_POUNCE, 280.0)
	elif m == 2:
		await guard_action(att, GUARD_MP)
	else:
		att.mp -= COST_HEAL
		await heal_action(att)

# >> Posisi di atas kepala petarung untuk angka melayang
func fighter_pos(f: Dictionary) -> Vector2:
	return f.holder.position + Vector2(0, -330)

# >> Serangan jarak dekat: maju, serang, lalu mundur
func melee(att: Dictionary, tgt: Dictionary, base: float, reach: float) -> void:
	var dir: float = 1.0 if att.is_local else -1.0
	fplay(att, "jalan")
	var t := create_tween()
	t.tween_property(att.holder, "position:x", att.base_x + dir * reach, 0.3).set_trans(Tween.TRANS_QUAD)
	await t.finished
	fplay(att, "serang")
	await wait(0.3)
	await deal_damage(att, tgt, base, false)
	await wait(0.15)
	if not att.dead:
		fplay(att, "jalan")
	var t2 := create_tween()
	t2.tween_property(att.holder, "position:x", att.base_x, 0.3)
	await t2.finished
	if not att.dead:
		fplay(att, "diam")

# >> RUMUS DAMAGE:
# >> dasar x pengali serangan x acak(0.92-1.08), lalu kritis (x1.5), lemah,
# >> bertahan, dan armor. Setelah itu dihitung vamp (serap HP) dan thorn (pantulan)
func deal_damage(att: Dictionary, tgt: Dictionary, base: float, pierce: bool) -> float:
	var dmg: float = base * float(att.atk_m) * rng.randf_range(0.92, 1.08)
	var crit: bool = rng.randf() < float(att.crit)
	if crit:
		dmg *= 1.5
	if att.weak > 0:
		dmg *= WEAK_MULT
	var guarded: bool = tgt.guard and not pierce
	if guarded:
		dmg *= GUARD_MULT
	dmg *= float(tgt.armor)
	dmg = round(dmg)
	tgt.hp = maxf(0.0, tgt.hp - dmg)
	var note: String = ""
	if crit:
		note += "  (KRITIS!)"
	if guarded:
		note += "  (ditahan)"
	add_log("%s terkena %d damage%s" % [tgt.name, int(dmg), note])
	float_text("-%d" % int(dmg), fighter_pos(tgt), Color(1, 0.85, 0.2) if crit else Color(1, 0.35, 0.3))
	update_hud(tgt)
	if att.vamp > 0.0 and att.hp > 0.0:
		var vh: float = minf(att.max_hp - att.hp, round(dmg * float(att.vamp)))
		if vh > 0.0:
			att.hp += vh
			float_text("+%d HP" % int(vh), fighter_pos(att), Color(0.4, 1.0, 0.5), 28)
			update_hud(att)
	if tgt.thorn > 0.0 and tgt.hp > 0.0:
		var rf: float = minf(att.hp, round(dmg * float(tgt.thorn)))
		if rf > 0.0:
			att.hp -= rf
			add_log("%s memantulkan %d damage!" % [tgt.name, int(rf)])
			float_text("-%d" % int(rf), fighter_pos(att), Color(1, 0.6, 0.9), 28)
			update_hud(att)
	await hit_fx(tgt)
	if tgt.hp <= 0.0:
		await kill(tgt)
	if att.hp <= 0.0 and not att.dead:
		await kill(att)
	return dmg

# >> Efek terkena pukulan: berkedip merah dan bergetar
func hit_fx(f: Dictionary) -> void:
	var t := create_tween()
	t.tween_property(f.sprite, "modulate", Color(1, 0.3, 0.3), 0.06)
	t.tween_property(f.holder, "position:x", f.base_x + 10.0, 0.04)
	t.tween_property(f.holder, "position:x", f.base_x - 10.0, 0.04)
	t.tween_property(f.holder, "position:x", f.base_x, 0.04)
	t.tween_property(f.sprite, "modulate", Color(0.7, 0.85, 1.0) if f.guard else Color.WHITE, 0.1)
	await t.finished

# >> Bertahan: damage masuk berkurang dan MP bertambah
func guard_action(att: Dictionary, mp_gain: float) -> void:
	att.guard = true
	var gain: float = round(mp_gain * att.mp_m)
	att.mp = minf(MAX_MP, att.mp + gain)
	add_log("%s bertahan. MP +%d" % [att.name, int(gain)])
	float_text("+%d MP" % int(gain), fighter_pos(att), Color(0.5, 0.8, 1.0))
	update_hud(att)
	var t := create_tween()
	t.tween_property(att.sprite, "modulate", Color(0.7, 0.85, 1.0), 0.2)
	await t.finished
	await wait(0.4)

# >> Memulihkan HP
func heal_action(att: Dictionary) -> void:
	var amt: float = minf(att.max_hp - att.hp, round(HEAL_HP * att.heal_m))
	att.hp += amt
	add_log("%s memulihkan %d HP. (MP -%d)" % [att.name, int(amt), int(COST_HEAL)])
	float_text("+%d HP" % int(amt), fighter_pos(att), Color(0.4, 1.0, 0.5))
	update_hud(att)
	var t := create_tween()
	t.tween_property(att.sprite, "modulate", Color(0.5, 1.0, 0.5), 0.15)
	t.tween_property(att.sprite, "modulate", Color.WHITE, 0.35)
	await t.finished

# >> ULTIMATE: animasi laser, sedikit heal, damage besar, lalu efek tambahan
func laser_attack(att: Dictionary, tgt: Dictionary) -> void:
	var ult: Dictionary = att.sk.ult
	var col: Color = GameData.ecol(String(att.sk.el))
	var dir: float = 1.0 if att.is_local else -1.0
	await banner("ULTIMATE: %s" % String(ult.n).to_upper(), col.lerp(Color.WHITE, 0.35), 0.7)
	if aborted:
		return
	var cost: float = minf(att.mp, COST_LASER)
	att.mp -= cost
	update_hud(att)
	add_log("%s memakai ULTIMATE %s!" % [att.name, ult.n])
	screen_flash(col)
	fplay(att, "serang")
	await wait(0.3)

	var sc: float = 0.85
	var ls := AnimatedSprite2D.new()
	ls.sprite_frames = build_laser_frames(GameData.laser_path(String(att.sk.el)))
	ls.scale = Vector2(sc, sc)
	ls.flip_h = dir < 0.0
	var mouth_x: float = att.base_x + dir * 130.0
	ls.position = Vector2(mouth_x + dir * 384.0 * sc, FEET_Y - 220.0)
	ls.z_index = 5
	ls.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(ls)
	ls.play("fire")
	await wait(0.4)

	var heal: float = minf(att.max_hp - att.hp, round(LASER_HEAL * att.heal_m))
	if heal > 0.0:
		att.hp += heal
		float_text("+%d HP" % int(heal), fighter_pos(att), Color(0.4, 1.0, 0.5))
		update_hud(att)
	var fx: String = String(ult.fx)
	var dealt: float = await deal_damage(att, tgt, LASER_DMG * float(ult.m), fx == "pierce")
	await apply_ult_fx(att, tgt, fx, dealt)
	await wait(0.25)
	if is_instance_valid(ls):
		var t := create_tween()
		t.tween_property(ls, "modulate:a", 0.0, 0.25)
		await t.finished
		ls.queue_free()
	if not att.dead:
		fplay(att, "diam")

# >> Efek tambahan ultimate: drain, burn, weaken, siphon.
# >> ("burst" hanya damage besar, "pierce" ditangani di deal_damage)
func apply_ult_fx(att: Dictionary, tgt: Dictionary, fx: String, dealt: float) -> void:
	if over:
		return
	match fx:
		"drain":
			var h: float = minf(att.max_hp - att.hp, round(dealt * 0.4))
			if h > 0.0:
				att.hp += h
				add_log("%s menyerap %d HP!" % [att.name, int(h)])
				float_text("+%d HP" % int(h), fighter_pos(att), Color(0.4, 1.0, 0.5))
				update_hud(att)
		"burn":
			tgt.burn = 3
			add_log("%s terbakar selama 3 giliran!" % tgt.name)
		"weaken":
			tgt.weak = 2
			add_log("Serangan %s melemah 2 giliran!" % tgt.name)
		"siphon":
			var sp: float = minf(tgt.mp, 30.0)
			tgt.mp -= sp
			att.mp = minf(MAX_MP, att.mp + sp)
			add_log("%s menyedot %d MP!" % [att.name, int(sp)])
			update_hud(tgt)
			update_hud(att)
	update_status()
	await wait(0.1)

# ================================================================ AI musuh
# Musuh memilih jurus secara acak berbobot (serang, terkam, bertahan, pulihkan HP).
# >> AI musuh: memilih jurus secara acak berbobot (angka besar = lebih sering)
func ai_choose(f: Dictionary) -> int:
	var opts: Array = [[0, 40.0], [2, 15.0]]
	if f.mp >= COST_POUNCE:
		opts.append([1, 28.0])
	if f.mp >= COST_HEAL and f.hp < f.max_hp * 0.7:
		opts.append([3, 30.0])
	var total: float = 0.0
	for o in opts:
		total += float(o[1])
	var r: float = rng.randf() * total
	for o in opts:
		r -= float(o[1])
		if r <= 0.0:
			return int(o[0])
	return 0

# ================================================================ hasil
# >> Menghitung bintang dari jumlah jawaban salah
func stars_for(wrong: int) -> int:
	if wrong <= STAR3_MAX_WRONG:
		return 3
	if wrong <= STAR2_MAX_WRONG:
		return 2
	return 1

# >> LAYAR HASIL: tentukan menang/kalah, beri bintang dan gem, tampilkan tombol
func end_game() -> void:
	in_battle = false
	if pause_btn != null and is_instance_valid(pause_btn):
		pause_btn.visible = false
	var won: bool = e.hp <= 0.0 and p.hp > 0.0
	var draw: bool = e.hp <= 0.0 and p.hp <= 0.0
	var stars: int = 0
	var new_stars: int = 0
	var gems_gain: int = 0
	var unlocked_msg: String = ""
	if mode == "stage" and won:
		stars = stars_for(total_wrong)
		var old: int = Save.get_stars(cur_stage, cur_match)
		var before_total: int = Save.stage_stars(cur_stage)
		new_stars = maxi(0, stars - old)
		Save.set_stars(cur_stage, cur_match, stars)
		Save.save_game()
		var base_g: float = float(GEM_BASE + cur_stage)
		var g: float = base_g if new_stars > 0 else round(base_g * REPLAY_GEM_MULT)
		gems_gain = int(g) + new_stars * GEM_PER_NEW_STAR
		var after_total: int = Save.stage_stars(cur_stage)
		if before_total < Save.UNLOCK_STARS and after_total >= Save.UNLOCK_STARS and cur_stage < Save.STAGES:
			unlocked_msg = "Stage %d terbuka!" % (cur_stage + 1)
		Save.add_gems(gems_gain)
	elif mode == "net":
		gems_gain = NET_WIN_GEMS if won else NET_LOSE_GEMS
		Save.add_gems(gems_gain)
	elif mode == "tutorial" and won:
		Save.tutorial_done = true
		Save.save_game()

	var layer := Control.new()
	layer.z_index = 40
	layer.size = Vector2(W, H)
	add_child(layer)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.66)
	shade.size = Vector2(W, H)
	layer.add_child(shade)
	var msg: String = "%s MENANG!" % String(p.name).to_upper()
	var mcol: Color = Color(1, 0.9, 0.3)
	if draw:
		msg = "SERI!"
	elif not won:
		msg = "%s MENANG..." % String(e.name).to_upper()
		mcol = Color(1, 0.4, 0.4)
	var l: Label = make_label(msg, Vector2(0, 70), Vector2(W, 100), 68, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_color_override("font_color", mcol)
	layer.add_child(l)
	if mode == "stage" and won:
		for k in 3:
			layer.add_child(make_icon("star" if k < stars else "star_off", Vector2(W / 2.0 - 130.0 + float(k) * 90.0, 185), Vector2(80, 80), Color(1, 0.85, 0.2) if k < stars else Color(0.3, 0.3, 0.36)))
	var y: float = 285.0
	if mode != "tutorial":
		layer.add_child(make_label("Soal dijawab benar: %d dari %d" % [total_correct, total_asked], Vector2(0, y), Vector2(W, 36), 26, HORIZONTAL_ALIGNMENT_CENTER))
		y += 40.0
	if mode == "stage":
		if won:
			layer.add_child(make_label("Salah menjawab: %d   |   Bintang baru: +%d" % [total_wrong, new_stars], Vector2(0, y), Vector2(W, 36), 26, HORIZONTAL_ALIGNMENT_CENTER))
			y += 40.0
			if new_stars == 0:
				layer.add_child(make_label("(Bintang sebelumnya sudah penuh/lebih baik)", Vector2(0, y), Vector2(W, 30), 20, HORIZONTAL_ALIGNMENT_CENTER))
				y += 34.0
		else:
			layer.add_child(make_label("Kalah - tidak ada bintang & gem. Coba lagi!", Vector2(0, y), Vector2(W, 36), 26, HORIZONTAL_ALIGNMENT_CENTER))
			y += 40.0
	if gems_gain > 0:
		layer.add_child(make_icon("gem", Vector2(W / 2.0 - 120.0, y + 2), Vector2(32, 34), Color(0.4, 0.85, 1.0)))
		layer.add_child(make_label("+%d gem" % gems_gain, Vector2(W / 2.0 - 78.0, y), Vector2(220, 40), 30))
		y += 44.0
	if unlocked_msg != "":
		var um: Label = make_label(unlocked_msg, Vector2(0, y), Vector2(W, 40), 32, HORIZONTAL_ALIGNMENT_CENTER)
		um.add_theme_color_override("font_color", Color(0.5, 1, 0.6))
		layer.add_child(um)
	if mode == "tutorial":
		layer.add_child(make_wrap_label("Tutorial selesai! Sekarang coba mode MAIN (STAGE).", Vector2(240, y), Vector2(800, 80), 30, HORIZONTAL_ALIGNMENT_CENTER) if won else make_label("Coba lagi!", Vector2(0, y), Vector2(W, 40), 30, HORIZONTAL_ALIGNMENT_CENTER))

	var btns: Array = []
	var gold := Color(1, 0.85, 0.3)
	var blue := Color(0.4, 0.72, 1.0)
	var green := Color(0.45, 0.9, 0.5)
	var grey := Color(0.75, 0.8, 0.9)
	if mode == "stage":
		btns.append(["Main Lagi", _res_again, blue])
		var has_next: bool = won and ((cur_match < Save.MATCHES) or (cur_stage < Save.STAGES and Save.stage_unlocked(cur_stage + 1)))
		if has_next:
			btns.append(["Match Berikutnya", _res_next, green])
		btns.append(["Pilih Match", _res_select, grey])
	elif mode == "tutorial":
		btns.append(["Ulangi Tutorial", _res_again, blue])
		btns.append(["Menu Utama", _res_menu, grey])
	else:
		btns.append(["Menu Utama", _res_menu, gold])
	if mode != "tutorial":
		var sv: Label = make_label("Progres tersimpan otomatis", Vector2(0, 556), Vector2(W, 26), 17, HORIZONTAL_ALIGNMENT_CENTER)
		sv.add_theme_color_override("font_color", Color(0.6, 1, 0.7, 0.9))
		layer.add_child(sv)
	var n: int = btns.size()
	var bw: float = 300.0
	var gap: float = 30.0
	var x0: float = (W - (bw * float(n) + gap * float(n - 1))) / 2.0
	for i in n:
		var b: Button = make_button(String(btns[i][0]), Vector2(x0 + float(i) * (bw + gap), 590), Vector2(bw, 80), 26, btns[i][2])
		b.pressed.connect(btns[i][1])
		layer.add_child(b)

# >> Tombol Main Lagi
func _res_again() -> void:
	start_battle()

# >> Tombol Match Berikutnya
func _res_next() -> void:
	if cur_match < Save.MATCHES:
		cur_match += 1
	else:
		cur_stage += 1
		cur_match = 1
	start_battle()

# >> Tombol Pilih Match
func _res_select() -> void:
	show_match_select(cur_stage)

# >> Tombol Menu Utama
func _res_menu() -> void:
	if mode == "net":
		Net.stop()
	show_menu()
