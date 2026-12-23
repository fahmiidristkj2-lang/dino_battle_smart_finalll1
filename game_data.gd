# =================================================================
# FILE: game_data.gd  -  DATA STATIS GAME
# Berisi daftar elemen, tingkatan (tier), skin, latar, dan stage,
# serta fungsi bantu untuk mengambil data tersebut.
# =================================================================
extends RefCounted
# Data statis: elemen, tier, skin, latar (shop), stage. Semua nilai bisa diubah di sini.

# >> Pengali kekuatan berdasarkan kecocokan elemen
const HOME_MULT := 1.20   # skin berada di latar dengan elemen yang sama
const AWAY_MULT := 0.80   # skin berada di latar dengan elemen berlawanan

# opp = elemen lawan (skin elemen ini melemah di latar elemen lawan)
# >> 10 elemen: name = nama, col = warna (hex), opp = elemen lawan
const ELEMENTS := {
	"api":    {"name": "Api",    "col": "ff5a2a", "opp": "air"},
	"air":    {"name": "Air",    "col": "3aa0ff", "opp": "api"},
	"tanah":  {"name": "Tanah",  "col": "b0803a", "opp": "angin"},
	"angin":  {"name": "Angin",  "col": "6fe0d0", "opp": "tanah"},
	"petir":  {"name": "Petir",  "col": "ffe23a", "opp": "es"},
	"es":     {"name": "Es",     "col": "aee8ff", "opp": "petir"},
	"hutan":  {"name": "Hutan",  "col": "5ccf4a", "opp": "racun"},
	"racun":  {"name": "Racun",  "col": "b04ad0", "opp": "hutan"},
	"cahaya": {"name": "Cahaya", "col": "fff0a0", "opp": "gelap"},
	"gelap":  {"name": "Gelap",  "col": "9a3ad0", "opp": "cahaya"},
}

# atk = pengali serangan skin pemain, glow/parts = kemewahan efek visual
# >> 4 tingkatan: makin tinggi makin kuat, mewah, dan mahal
const TIERS := {
	"basic":   {"name": "Basic",   "col": "b8c0c8", "atk": 1.00, "glow": 0.0,  "parts": 0,  "skin_price": 120,  "arena_price": 80},
	"special": {"name": "Special", "col": "4fd16a", "atk": 1.05, "glow": 0.22, "parts": 8,  "skin_price": 350,  "arena_price": 250},
	"epic":    {"name": "Epic",    "col": "b05cff", "atk": 1.10, "glow": 0.38, "parts": 16, "skin_price": 800,  "arena_price": 600},
	"legend":  {"name": "Legend",  "col": "ffb830", "atk": 1.15, "glow": 0.55, "parts": 28, "skin_price": 1800, "arena_price": 1200},
}

# >> Penjelasan efek ultimate yang tampil di layar
const FX_DESC := {
	"burst":  "Damage sangat besar",
	"pierce": "Menembus pertahanan lawan",
	"drain":  "Menyerap 40% damage menjadi HP",
	"burn":   "Membakar lawan selama 3 giliran",
	"weaken": "Melemahkan serangan lawan 2 giliran",
	"siphon": "Menyedot 30 MP lawan",
}

# pas = karisma (pasif): k = jenis, v = nilai, n = nama
# ult = ultimate: n = nama, m = pengali damage laser, fx = efek tambahan
# base: 1 = sprite dino1 (460 px), 2 = sprite dino2 (500 px)
# >> 20 skin. Tambah skin baru di sini (sediakan juga 4 gambar animasinya)
const SKINS := [
	{"id": "tyran", "name": "Tyran", "tier": "basic", "el": "hutan", "base": 1, "starter": true,
	 "pas": {"k": "armor", "v": 0.08, "n": "Kulit Rimba"}, "ult": {"n": "Laser Rimba", "m": 1.0, "fx": "burst"},
	 "desc": "Dino hijau ceria penjaga hutan."},
	{"id": "mountra", "name": "Mountra", "tier": "basic", "el": "api", "base": 2, "starter": true,
	 "pas": {"k": "crit", "v": 0.08, "n": "Taring Membara"}, "ult": {"n": "Laser Bara", "m": 1.0, "fx": "burn"},
	 "desc": "Dino jingga bertaring panas."},
	{"id": "bayu", "name": "Bayu Mungil", "tier": "basic", "el": "angin", "base": 1,
	 "pas": {"k": "mp", "v": 0.20, "n": "Napas Angin"}, "ult": {"n": "Tiupan Topan", "m": 1.0, "fx": "siphon"},
	 "desc": "Lincah dan hemat tenaga."},
	{"id": "golem", "name": "Golem Lempung", "tier": "basic", "el": "tanah", "base": 2,
	 "pas": {"k": "armor", "v": 0.10, "n": "Tubuh Batu"}, "ult": {"n": "Dentuman Bumi", "m": 1.05, "fx": "burst"},
	 "desc": "Kokoh seperti tanah liat kering."},

	{"id": "aqua", "name": "Aqua Rex", "tier": "special", "el": "air", "base": 1,
	 "pas": {"k": "heal", "v": 0.25, "n": "Berkah Samudra"}, "ult": {"n": "Pancuran Arus", "m": 1.10, "fx": "drain"},
	 "desc": "Penguasa arus yang menyembuhkan."},
	{"id": "frost", "name": "Frostail", "tier": "special", "el": "es", "base": 1,
	 "pas": {"k": "thorn", "v": 0.10, "n": "Kulit Beku"}, "ult": {"n": "Napas Beku", "m": 1.10, "fx": "weaken"},
	 "desc": "Siapa menyentuhnya ikut membeku."},
	{"id": "volta", "name": "Voltra", "tier": "special", "el": "petir", "base": 2,
	 "pas": {"k": "crit", "v": 0.12, "n": "Sengatan"}, "ult": {"n": "Sambaran Volt", "m": 1.10, "fx": "burst"},
	 "desc": "Bergemeretak penuh listrik."},
	{"id": "toxira", "name": "Toxira", "tier": "special", "el": "racun", "base": 1,
	 "pas": {"k": "vamp", "v": 0.10, "n": "Gigitan Bisa"}, "ult": {"n": "Semprotan Bisa", "m": 1.10, "fx": "burn"},
	 "desc": "Bisa ungu yang mengisap tenaga."},
	{"id": "lumina", "name": "Lumina", "tier": "special", "el": "cahaya", "base": 2,
	 "pas": {"k": "heal", "v": 0.20, "n": "Cahaya Pemulih"}, "ult": {"n": "Sinar Murni", "m": 1.10, "fx": "drain"},
	 "desc": "Bersinar lembut menyembuhkan luka."},

	{"id": "lava", "name": "Lava Tyrant", "tier": "epic", "el": "api", "base": 2,
	 "pas": {"k": "atk", "v": 0.10, "n": "Amarah Magma"}, "ult": {"n": "Letusan Magma", "m": 1.30, "fx": "burn"},
	 "desc": "Kulit membara, mata menyala kuning."},
	{"id": "tsunami", "name": "Tsunami Rex", "tier": "epic", "el": "air", "base": 1,
	 "pas": {"k": "mp", "v": 0.30, "n": "Pasang Naik"}, "ult": {"n": "Gelombang Pasang", "m": 1.25, "fx": "weaken"},
	 "desc": "Raja laut dalam yang biru pekat."},
	{"id": "badai", "name": "Badai Drake", "tier": "epic", "el": "angin", "base": 1,
	 "pas": {"k": "crit", "v": 0.15, "n": "Mata Badai"}, "ult": {"n": "Tornado Penembus", "m": 1.30, "fx": "pierce"},
	 "desc": "Abu-abu dingin, mata biru menyipit."},
	{"id": "fosil", "name": "Fosil Raptor", "tier": "epic", "el": "tanah", "base": 2,
	 "pas": {"k": "thorn", "v": 0.15, "n": "Tulang Berduri"}, "ult": {"n": "Raungan Purba", "m": 1.25, "fx": "weaken"},
	 "desc": "Bangkit dari kubur dengan mata merah."},
	{"id": "hantu", "name": "Hantu Rawa", "tier": "epic", "el": "racun", "base": 1,
	 "pas": {"k": "vamp", "v": 0.15, "n": "Pengisap Rawa"}, "ult": {"n": "Kabut Maut", "m": 1.30, "fx": "drain"},
	 "desc": "Muncul dari rawa gelap, mata hijau beracun."},

	{"id": "mozun", "name": "Mo Zun - Kultivator Iblis", "tier": "legend", "el": "gelap", "base": 2, "starter": true,
	 "pas": {"k": "vamp", "v": 0.12, "n": "Jiwa Iblis"}, "ult": {"n": "Dao Penelan Langit", "m": 1.50, "fx": "drain"},
	 "desc": "Kultivator jalan iblis. Menelan jiwa musuh untuk memulihkan diri."},
	{"id": "xuesha", "name": "Xue Sha - Kultivator Darah", "tier": "legend", "el": "gelap", "base": 2,
	 "pas": {"k": "atk", "v": 0.15, "n": "Dao Darah"}, "ult": {"n": "Sungai Darah Neraka", "m": 1.50, "fx": "burn"},
	 "desc": "Sisik semerah darah kering, haus pertempuran."},
	{"id": "yinhun", "name": "Yin Hun - Kultivator Arwah", "tier": "legend", "el": "es", "base": 1,
	 "pas": {"k": "crit", "v": 0.20, "n": "Arwah Dingin"}, "ult": {"n": "Jeritan Seribu Arwah", "m": 1.45, "fx": "siphon"},
	 "desc": "Hantu kultivator, pandangannya membekukan jiwa."},
	{"id": "heilong", "name": "Hei Long - Kaisar Naga Hitam", "tier": "legend", "el": "gelap", "base": 1,
	 "pas": {"k": "armor", "v": 0.15, "n": "Sisik Hitam"}, "ult": {"n": "Titah Kaisar Naga", "m": 1.60, "fx": "pierce"},
	 "desc": "Kaisar iblis serba hitam bermata merah menyala."},
	{"id": "leitian", "name": "Lei Tian - Naga Petir Langit", "tier": "legend", "el": "petir", "base": 2,
	 "pas": {"k": "crit", "v": 0.20, "n": "Dao Petir"}, "ult": {"n": "Hukuman Langit", "m": 1.50, "fx": "pierce"},
	 "desc": "Baju zirah emas gelap, murka petir langit."},
	{"id": "shengguang", "name": "Sheng Guang - Dewa Cahaya", "tier": "legend", "el": "cahaya", "base": 2,
	 "pas": {"k": "heal", "v": 0.35, "n": "Berkah Surgawi"}, "ult": {"n": "Cahaya Penghapus Dosa", "m": 1.40, "fx": "drain"},
	 "desc": "Cahaya suci yang menyilaukan musuh."},
]

# Latar yang dijual di shop (terpisah dari 50 latar stage)
# >> 16 latar yang bisa dibeli di Shop
const ARENAS := [
	{"id": "hutan_awal", "name": "Hutan Awal", "el": "hutan", "tier": "basic", "starter": true},
	{"id": "padang_debu", "name": "Padang Debu", "el": "tanah", "tier": "basic"},
	{"id": "telaga_kecil", "name": "Telaga Kecil", "el": "air", "tier": "basic"},
	{"id": "bukit_angin", "name": "Bukit Angin", "el": "angin", "tier": "basic"},
	{"id": "kawah_senja", "name": "Kawah Senja", "el": "api", "tier": "special"},
	{"id": "salju_tipis", "name": "Salju Tipis", "el": "es", "tier": "special"},
	{"id": "rawa_hijau", "name": "Rawa Lembap", "el": "racun", "tier": "special"},
	{"id": "lapangan_petir", "name": "Lapangan Petir", "el": "petir", "tier": "special"},
	{"id": "karang_mutiara", "name": "Karang Mutiara", "el": "air", "tier": "epic"},
	{"id": "sarang_naga", "name": "Sarang Naga Api", "el": "api", "tier": "epic"},
	{"id": "rimba_roh", "name": "Rimba Roh", "el": "hutan", "tier": "epic"},
	{"id": "gua_permata", "name": "Gua Permata", "el": "tanah", "tier": "epic"},
	{"id": "kuil_langit", "name": "Kuil Langit", "el": "cahaya", "tier": "legend"},
	{"id": "neraka_es", "name": "Neraka Es", "el": "es", "tier": "legend"},
	{"id": "alam_iblis", "name": "Alam Iblis Kultivator", "el": "gelap", "tier": "legend"},
	{"id": "badai_abadi", "name": "Badai Abadi", "el": "petir", "tier": "legend"},
]

# Tiap elemen menguasai 5 stage berturut-turut (stage 1-5 Hutan, 6-10 Tanah, dst.)
# >> Urutan elemen wilayah dan nama 50 stage
const REGIONS := ["hutan", "tanah", "air", "api", "angin", "es", "petir", "racun", "cahaya", "gelap"]
const STAGE_NAMES := {
	"hutan":  ["Hutan Pemula", "Rimba Lumut", "Lembah Pakis", "Hutan Kabut", "Gerbang Rimba"],
	"tanah":  ["Padang Batu", "Ngarai Merah", "Gurun Retak", "Bukit Fosil", "Tebing Purba"],
	"air":    ["Teluk Tenang", "Karang Biru", "Laguna Dalam", "Pulau Ombak", "Samudra Badai"],
	"api":    ["Kawah Muda", "Lembah Bara", "Sungai Lava", "Gunung Api", "Jantung Magma"],
	"angin":  ["Dataran Bayu", "Tebing Angin", "Pulau Melayang", "Menara Awan", "Pusaran Langit"],
	"es":     ["Padang Salju", "Gua Kristal", "Danau Beku", "Gletser Biru", "Puncak Abadi"],
	"petir":  ["Dataran Badai", "Menara Kilat", "Lembah Voltase", "Reaktor Tua", "Mahkota Petir"],
	"racun":  ["Rawa Hijau", "Hutan Jamur", "Kolam Beracun", "Rawa Bangkai", "Sarang Bisa"],
	"cahaya": ["Taman Fajar", "Kuil Emas", "Aula Cahaya", "Menara Surya", "Singgasana Suci"],
	"gelap":  ["Hutan Senja", "Makam Sunyi", "Reruntuhan Iblis", "Lembah Arwah", "Takhta Kegelapan"],
}

# ---------------------------------------------------------------- akses data
# >> Warna sebuah elemen
static func ecol(el: String) -> Color:
	return Color.html("#" + String(ELEMENTS[el].col))

# >> Nama sebuah elemen
static func ename(el: String) -> String:
	return String(ELEMENTS[el].name)

# >> Warna sebuah tier
static func tcol(tier: String) -> Color:
	return Color.html("#" + String(TIERS[tier].col))

# >> Nama sebuah tier
static func tname(tier: String) -> String:
	return String(TIERS[tier].name)

# >> Mencari data skin berdasarkan id (jika tidak ada, pakai skin pertama)
static func skin(id: String) -> Dictionary:
	for s in SKINS:
		if s.id == id:
			return s
	return SKINS[0]

# >> Harga skin (skin awal gratis)
static func skin_price(sk: Dictionary) -> int:
	if sk.get("starter", false):
		return 0
	return int(TIERS[sk.tier].skin_price)

# >> Mencari data latar shop berdasarkan id, sekaligus mengisi path gambarnya
static func arena(id: String) -> Dictionary:
	for a in ARENAS:
		if a.id == id:
			var d: Dictionary = a.duplicate()
			d["bg"] = "res://assets/arenas/%s.png" % id
			return d
	return arena("hutan_awal")

# >> Harga latar (latar awal gratis)
static func arena_price(a: Dictionary) -> int:
	if a.get("starter", false):
		return 0
	return int(TIERS[a.tier].arena_price)

# >> Data arena untuk stage ke-n: tiap 5 stage satu elemen
static func stage_arena(n: int) -> Dictionary:
	var region: int = clampi((n - 1) / 5, 0, REGIONS.size() - 1)
	var el: String = REGIONS[region]
	var names: Array = STAGE_NAMES[el]
	return {"id": "stage_%02d" % n, "name": names[(n - 1) % 5], "el": el, "bg": "res://assets/stages/stage_%02d.png" % n}

# >> Pengali kekuatan: elemen sama x1.2, berlawanan x0.8, lainnya x1.0
static func synergy(skin_el: String, arena_el: String) -> float:
	if skin_el == arena_el:
		return HOME_MULT
	if String(ELEMENTS[skin_el].opp) == arena_el:
		return AWAY_MULT
	return 1.0

# >> Teks KUAT / LEMAH / Netral
static func synergy_text(skin_el: String, arena_el: String) -> String:
	var s: float = synergy(skin_el, arena_el)
	if s > 1.0:
		return "KUAT (x%.2f)" % s
	if s < 1.0:
		return "LEMAH (x%.2f)" % s
	return "Netral"

# >> Mengubah data pasif menjadi kalimat penjelasan
static func passive_text(p: Dictionary) -> String:
	var v: int = int(round(float(p.v) * 100.0))
	match String(p.k):
		"atk":
			return "Serangan +%d%%" % v
		"armor":
			return "Damage yang diterima -%d%%" % v
		"crit":
			return "Peluang kritis +%d%%" % v
		"heal":
			return "Pemulihan HP +%d%%" % v
		"mp":
			return "Perolehan MP +%d%%" % v
		"vamp":
			return "Menyerap %d%% damage menjadi HP" % v
		"thorn":
			return "Memantulkan %d%% damage ke penyerang" % v
	return ""

# >> Path gambar laser sesuai elemen
static func laser_path(el: String) -> String:
	return "res://assets/lasers/laser_%s.png" % el

# >> Path sprite sheet skin sesuai animasi
static func skin_sheet(id: String, anim: String) -> String:
	var path: String = "res://assets/skins/%s_%s.png" % [id, anim]
	if ResourceLoader.exists(path):
		return path
	# cadangan: kalau gambar skin hilang, pakai dino dasar supaya game tidak crash
	return "res://assets/dino%d_%s.png" % [int(skin(id).base), anim]

# >> Lebar satu frame sprite (460 atau 500 piksel)
static func skin_fw(sk: Dictionary) -> int:
	return 460 if int(sk.base) == 1 else 500
