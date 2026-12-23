extends Control
# Dino Battle Smart (Godot 4.x) - single player vs Ziota
# Giliran menyerang = jawab soal dulu. Benar -> pilih aksi. Salah/waktu habis -> bertahan otomatis.

const Questions := preload("res://questions.gd")

const W := 1280.0
const H := 720.0
const FEET_Y := 610.0
const PLAYER_X := 300.0
const ENEMY_X := 980.0

# ---- Pengaturan keseimbangan (silakan ubah) ----
const MAX_HP := 10000.0
const MAX_MP := 100.0
const START_MP := 50.0
const BASE_TIME := 30.0
const TIME_BUFF_BONUS := 10.0     # waktu +10 dtk saat BUFF, -10 dtk saat NERF
const BUFF := 1.25
const NERF := 0.75
const DMG_BASIC := 1200.0
const DMG_POUNCE := 2600.0
const COST_POUNCE := 30.0
const GUARD_MP := 25.0            # Bertahan (pilihan) -> pulih MP lebih banyak
const AUTO_GUARD_MP := 8.0        # Bertahan otomatis karena salah jawab -> pulih MP kecil
const HEAL_HP := 2000.0
const COST_HEAL := 30.0
const LASER_DMG := 4000.0
const COST_LASER := 10.0
const LASER_HEAL := 600.0
const REGEN_MP := 5.0
const GUARD_MULT := 0.4
const STREAK_NEEDED := 3          # "lebih dari 3 kali" -> pada kali ke-4 laser keluar
const WRONG_LIMIT := 3           # salah beruntun 3x -> musuh langsung ULTIMATE
const ENEMY_NAME := "Ziota"

const DINOS := [
	{"label": "Tyran", "id": "dino1", "fw": 460, "laser": "res://assets/laser_biru.png"},
	{"label": "Mountra", "id": "dino2", "fw": 500, "laser": "res://assets/laser_api.png"},
]
# buff / nerf = indeks dino (-1 = tidak ada)
const MAPS := [
	{"name": "Gurun", "bg": "res://assets/latar_gurun.png", "buff": 1, "nerf": 0},
	{"name": "Hutan", "bg": "res://assets/latar_hutan.png", "buff": 0, "nerf": 1},
	{"name": "Rawa", "bg": "res://assets/latar_rawa.png", "buff": -1, "nerf": -1},
]
const ANIMS := [
	{"name": "diam", "fps": 6.0, "loop": true},
	{"name": "jalan", "fps": 10.0, "loop": true},
	{"name": "serang", "fps": 9.0, "loop": false},
	{"name": "mati", "fps": 7.0, "loop": false},
]

signal answered(correct: bool)
signal action_chosen(idx: int)

var sel_dino := 0
var player_name := "Pemain"
var name_edit: LineEdit
var dino_cards: Array = []

var in_battle := false
var over := false
var input_mode := "none"
var p: Dictionary = {}
var e: Dictionary = {}
var cur_map: Dictionary = {}
var correct_streak := 0
var wrong_streak := 0
var total_asked := 0
var total_correct := 0
var enemy_ult_pending := false
var q_pool: Array = []
var frames_cache: Dictionary = {}
var laser_cache: Dictionary = {}

# UI refs
var log_lines: Array = []
var log_label: Label
var action_bar: Control
var action_buttons: Array = []
var action_hint: Label

# soal
var q_panel: Panel
var q_buttons: Array = []
var q_bar: ProgressBar
var q_time_lbl: Label
var q_title: Label
var q_open := false
var q_resolved := false
var q_time_left := 0.0
var q_time_total := 30.0
var q_correct_idx := 0

# ===================================================================== util
func _ready() -> void:
	randomize()
	show_menu()

func clear_screen() -> void:
	in_battle = false
	input_mode = "none"
	p = {}
	e = {}
	action_buttons = []
	for c in get_children():
		c.queue_free()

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

func make_button(txt: String, pos: Vector2, sz: Vector2, fsize: int) -> Button:
	var b := Button.new()
	b.text = txt
	b.position = pos
	b.size = sz
	b.add_theme_font_size_override("font_size", fsize)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return b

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

func style_bar(bar: ProgressBar, col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	bar.add_theme_stylebox_override("fill", sb)
	var bgs := StyleBoxFlat.new()
	bgs.bg_color = Color(0.06, 0.06, 0.06, 0.85)
	bar.add_theme_stylebox_override("background", bgs)

func make_bg(path: String) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = load(path)
	tr.size = Vector2(W, H)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr

func build_frames(di: int) -> SpriteFrames:
	if frames_cache.has(di):
		return frames_cache[di]
	var d: Dictionary = DINOS[di]
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	for an in ANIMS:
		var tex: Texture2D = load("res://assets/%s_%s.png" % [d.id, an.name])
		var n: int = int(tex.get_width() / d.fw)
		sf.add_animation(an.name)
		sf.set_animation_speed(an.name, an.fps)
		sf.set_animation_loop(an.name, an.loop)
		for i in n:
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(i * d.fw, 0, d.fw, 280)
			sf.add_frame(an.name, at)
	frames_cache[di] = sf
	return sf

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

# ===================================================================== menu
func show_menu() -> void:
	clear_screen()
	dino_cards = []
	add_child(make_bg("res://assets/latar_hutan.png"))
	var shade := ColorRect.new()
	shade.color = Color(0, 0.05, 0.02, 0.62)
	shade.size = Vector2(W, H)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	add_child(make_label("DINO BATTLE SMART", Vector2(0, 16), Vector2(W, 70), 58, HORIZONTAL_ALIGNMENT_CENTER))
	add_child(make_label("Jawab soal dengan benar untuk menyerang!", Vector2(0, 86), Vector2(W, 34), 22, HORIZONTAL_ALIGNMENT_CENTER))

	add_child(make_label("Nama pemain:", Vector2(330, 140), Vector2(200, 44), 24))
	name_edit = LineEdit.new()
	name_edit.text = player_name
	name_edit.placeholder_text = "Ketik namamu"
	name_edit.max_length = 12
	name_edit.position = Vector2(540, 136)
	name_edit.size = Vector2(400, 48)
	name_edit.add_theme_font_size_override("font_size", 24)
	add_child(name_edit)

	add_child(make_label("Pilih dinomu (lawan memakai dino satunya):", Vector2(0, 200), Vector2(W, 34), 24, HORIZONTAL_ALIGNMENT_CENTER))
	var xs := [250.0, 670.0]
	for i in DINOS.size():
		var d: Dictionary = DINOS[i]
		var card := Button.new()
		card.position = Vector2(xs[i], 240)
		card.size = Vector2(360, 280)
		card.pressed.connect(_on_pick_dino.bind(i))
		add_child(card)
		var spr := AnimatedSprite2D.new()
		spr.sprite_frames = build_frames(i)
		spr.position = Vector2(180, 115)
		spr.scale = Vector2(0.62, 0.62)
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.play("diam")
		card.add_child(spr)
		card.add_child(make_label(d.label, Vector2(0, 220), Vector2(360, 40), 32, HORIZONTAL_ALIGNMENT_CENTER))
		dino_cards.append(card)

	var info := "Peta diacak: Gurun (Mountra BUFF, Tyran NERF) | Hutan (Tyran BUFF, Mountra NERF) | Rawa (netral)\n"
	info += "Benar beruntun 4x = LASER ultimate.   Salah beruntun 3x = musuh langsung menyerang dengan LASER!"
	var il := make_label(info, Vector2(40, 540), Vector2(1200, 60), 18, HORIZONTAL_ALIGNMENT_CENTER)
	il.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(il)

	var start := make_button("MULAI BERTARUNG!", Vector2(440, 614), Vector2(400, 78), 30)
	start.pressed.connect(_on_start_pressed)
	add_child(start)
	refresh_menu()

func _on_pick_dino(i: int) -> void:
	sel_dino = i
	refresh_menu()

func refresh_menu() -> void:
	for i in dino_cards.size():
		dino_cards[i].modulate = Color.WHITE if i == sel_dino else Color(0.5, 0.5, 0.5)

func _on_start_pressed() -> void:
	var n: String = name_edit.text.strip_edges()
	player_name = n if n != "" else "Pemain"
	start_battle()

# ================================================================== battle UI
func make_fighter(di: int, is_player: bool, fname: String) -> Dictionary:
	var holder := Node2D.new()
	var bx: float = PLAYER_X if is_player else ENEMY_X
	holder.position = Vector2(bx, FEET_Y)
	var spr := AnimatedSprite2D.new()
	spr.sprite_frames = build_frames(di)
	spr.position = Vector2(0, -130)
	spr.flip_h = not is_player
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	holder.add_child(spr)
	add_child(holder)
	spr.play("diam")

	var mult := 1.0
	var time_limit := BASE_TIME
	var tag := "Normal"
	if di == cur_map.buff:
		mult = BUFF
		time_limit += TIME_BUFF_BONUS
		tag = "BUFF"
	elif di == cur_map.nerf:
		mult = NERF
		time_limit -= TIME_BUFF_BONUS
		tag = "NERF"
	return {
		"name": fname, "di": di, "hp": MAX_HP, "mp": START_MP, "guard": false,
		"atk_m": mult, "heal_m": mult, "mp_m": mult, "time_limit": time_limit, "tag": tag,
		"is_player": is_player, "holder": holder, "sprite": spr, "base_x": bx,
	}

func make_hud(f: Dictionary, pos: Vector2) -> void:
	var panel := make_panel(pos, Vector2(470, 108), Color(0, 0, 0, 0.55))
	add_child(panel)
	panel.add_child(make_label("%s  -  %s" % [f.name, DINOS[f.di].label], Vector2(12, 2), Vector2(450, 28), 21))
	var hb := ProgressBar.new()
	hb.position = Vector2(12, 34)
	hb.size = Vector2(300, 20)
	hb.show_percentage = false
	hb.max_value = MAX_HP
	hb.value = f.hp
	style_bar(hb, Color(0.2, 0.8, 0.25))
	panel.add_child(hb)
	var hl := make_label("", Vector2(318, 30), Vector2(150, 26), 17)
	panel.add_child(hl)
	var mb := ProgressBar.new()
	mb.position = Vector2(12, 60)
	mb.size = Vector2(300, 16)
	mb.show_percentage = false
	mb.max_value = MAX_MP
	mb.value = f.mp
	style_bar(mb, Color(0.25, 0.55, 1.0))
	panel.add_child(mb)
	var ml := make_label("", Vector2(318, 54), Vector2(150, 26), 17)
	panel.add_child(ml)
	var sl := make_label("", Vector2(12, 80), Vector2(450, 24), 15)
	panel.add_child(sl)
	f["hp_bar"] = hb
	f["hp_lbl"] = hl
	f["mp_bar"] = mb
	f["mp_lbl"] = ml
	f["status"] = sl
	update_hud(f, false)

func update_hud(f: Dictionary, animate: bool = true) -> void:
	f.hp_lbl.text = "HP %d/%d" % [int(f.hp), int(MAX_HP)]
	f.mp_lbl.text = "MP %d/%d" % [int(f.mp), int(MAX_MP)]
	if animate:
		var t := create_tween().set_parallel(true)
		t.tween_property(f.hp_bar, "value", f.hp, 0.35)
		t.tween_property(f.mp_bar, "value", f.mp, 0.35)
	else:
		f.hp_bar.value = f.hp
		f.mp_bar.value = f.mp
	update_status()

func update_status() -> void:
	if p.is_empty() or e.is_empty() or not p.has("status") or not e.has("status"):
		return
	var ptxt := "[%s] " % p.tag
	if p.tag != "Normal":
		ptxt += "x%.2f  Waktu %d dtk | " % [p.atk_m, int(p.time_limit)]
	else:
		ptxt += "Waktu %d dtk | " % int(p.time_limit)
	ptxt += "Benar %d/4  Salah %d/%d" % [correct_streak, wrong_streak, WRONG_LIMIT]
	if p.guard:
		ptxt += "  [BERTAHAN]"
	p.status.text = ptxt
	var etxt := "[%s]" % e.tag
	if e.tag != "Normal":
		etxt += " x%.2f" % e.atk_m
	if enemy_ult_pending:
		etxt += "  ULTIMATE SIAP!"
	if e.guard:
		etxt += "  [BERTAHAN]"
	e.status.text = etxt

func add_log(txt: String) -> void:
	log_lines.append(txt)
	while log_lines.size() > 5:
		log_lines.pop_front()
	log_label.text = "\n".join(log_lines)

func float_text(txt: String, pos: Vector2, col: Color, fsize: int = 34) -> void:
	var l := make_label(txt, pos - Vector2(100, 0), Vector2(200, 44), fsize, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_color_override("font_color", col)
	l.z_index = 10
	add_child(l)
	var t := create_tween().set_parallel(true)
	t.tween_property(l, "position:y", l.position.y - 70.0, 1.0)
	t.tween_property(l, "modulate:a", 0.0, 1.0)
	t.chain().tween_callback(l.queue_free)

func banner(txt: String, col: Color, hold: float = 1.0) -> void:
	var l := make_label(txt, Vector2(0, 230), Vector2(W, 90), 64, HORIZONTAL_ALIGNMENT_CENTER)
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

# ================================================================ battle setup
func map_effect_text(m: Dictionary) -> String:
	if m.buff < 0:
		return "Netral - tidak ada buff / nerf"
	return "%s BUFF  |  %s NERF" % [DINOS[m.buff].label, DINOS[m.nerf].label]

func start_battle() -> void:
	clear_screen()
	over = false
	correct_streak = 0
	wrong_streak = 0
	total_asked = 0
	total_correct = 0
	enemy_ult_pending = false
	log_lines = []
	cur_map = MAPS.pick_random()
	add_child(make_bg(cur_map.bg))

	p = make_fighter(sel_dino, true, player_name)
	e = make_fighter(1 - sel_dino, false, ENEMY_NAME)
	make_hud(p, Vector2(20, 14))
	make_hud(e, Vector2(790, 14))

	add_child(make_label("PETA: %s" % cur_map.name.to_upper(), Vector2(500, 14), Vector2(280, 34), 26, HORIZONTAL_ALIGNMENT_CENTER))
	var ml := make_label(map_effect_text(cur_map), Vector2(500, 48), Vector2(280, 60), 15, HORIZONTAL_ALIGNMENT_CENTER)
	ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(ml)

	var lp := make_panel(Vector2(20, 130), Vector2(430, 124), Color(0, 0, 0, 0.45))
	add_child(lp)
	log_label = make_label("", Vector2(10, 4), Vector2(410, 116), 16)
	log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lp.add_child(log_label)

	# bilah aksi (muncul setelah menjawab benar)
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
		var b := make_button(names[i], Vector2(250 + i * 258, 638), Vector2(248, 72), 20)
		b.pressed.connect(_on_action_pressed.bind(i))
		action_bar.add_child(b)
		action_buttons.append(b)

	in_battle = true
	add_log("Peta %s: %s" % [cur_map.name, map_effect_text(cur_map)])
	add_log("%s melawan %s!" % [p.name, e.name])
	update_status()
	await banner("%s  VS  %s" % [p.name.to_upper(), e.name.to_upper()], Color(1, 0.95, 0.5), 1.2)
	battle_loop()

func battle_loop() -> void:
	while not over:
		await player_turn()
		if over:
			break
		await enemy_turn()
	await get_tree().create_timer(0.8).timeout
	end_game()

func end_game() -> void:
	var won: bool = e.hp <= 0
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.size = Vector2(W, H)
	shade.z_index = 40
	add_child(shade)
	var msg := "%s MENANG!" % p.name.to_upper() if won else "%s MENANG..." % e.name.to_upper()
	var l := make_label(msg, Vector2(0, 190), Vector2(W, 100), 72, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_color_override("font_color", Color(1, 0.9, 0.3) if won else Color(1, 0.4, 0.4))
	l.z_index = 41
	add_child(l)
	var st := make_label("Soal dijawab benar: %d dari %d" % [total_correct, total_asked], Vector2(0, 295), Vector2(W, 40), 26, HORIZONTAL_ALIGNMENT_CENTER)
	st.z_index = 41
	add_child(st)
	var again := make_button("Main Lagi (peta diacak)", Vector2(W / 2 - 330, 370), Vector2(310, 74), 24)
	again.z_index = 41
	again.pressed.connect(start_battle)
	add_child(again)
	var back := make_button("Menu Utama", Vector2(W / 2 + 20, 370), Vector2(310, 74), 24)
	back.z_index = 41
	back.pressed.connect(show_menu)
	add_child(back)

# ================================================================ giliran
func player_turn() -> void:
	p.guard = false
	p.sprite.modulate = Color.WHITE
	update_status()
	await banner("GILIRAN %s" % p.name.to_upper(), Color(0.7, 1, 0.7), 0.35)
	var correct: bool = await ask_question()
	total_asked += 1
	if correct:
		total_correct += 1
		correct_streak += 1
		wrong_streak = 0
		add_log("Jawaban BENAR! (benar beruntun: %d)" % correct_streak)
		update_status()
		if correct_streak > STREAK_NEEDED:
			correct_streak = 0
			update_status()
			add_log("Benar 4x beruntun -> LASER ULTIMATE!")
			await laser_attack(p, e)
		else:
			var idx: int = await choose_action()
			await perform(p, e, idx)
	else:
		wrong_streak += 1
		correct_streak = 0
		add_log("Jawaban SALAH / waktu habis! Serangan batal, bertahan otomatis.")
		await guard_action(p, AUTO_GUARD_MP)
		if wrong_streak >= WRONG_LIMIT:
			wrong_streak = 0
			enemy_ult_pending = true
			add_log("Salah %dx beruntun! %s langsung menyerang dengan ULTIMATE!" % [WRONG_LIMIT, e.name])
		update_status()
	if not over:
		end_turn(p)

func enemy_turn() -> void:
	e.guard = false
	e.sprite.modulate = Color.WHITE
	update_status()
	await get_tree().create_timer(0.5).timeout
	await banner("GILIRAN %s" % e.name.to_upper(), Color(1, 0.6, 0.5), 0.35)
	if enemy_ult_pending:
		enemy_ult_pending = false
		update_status()
		await laser_attack(e, p)
	else:
		var m: int = ai_choose()
		await perform(e, p, m)
	if not over:
		end_turn(e)
	await get_tree().create_timer(0.3).timeout

func end_turn(f: Dictionary) -> void:
	f.mp = minf(MAX_MP, f.mp + REGEN_MP * f.mp_m)
	update_hud(f)

# ================================================================ soal
func next_question() -> Dictionary:
	if q_pool.is_empty():
		for i in Questions.ALL.size():
			q_pool.append(i)
		q_pool.shuffle()
	return Questions.ALL[q_pool.pop_back()]

func ask_question() -> bool:
	var q: Dictionary = next_question()
	var opts: Array = q.o.duplicate()
	var right: String = q.o[0]
	opts.shuffle()
	q_correct_idx = opts.find(right)

	q_panel = make_panel(Vector2(140, 120), Vector2(1000, 410), Color(0.05, 0.08, 0.15, 0.93))
	q_panel.z_index = 20
	add_child(q_panel)
	q_title = make_label("SOAL untuk %s" % p.name, Vector2(20, 10), Vector2(600, 34), 26)
	q_panel.add_child(q_title)
	q_time_total = p.time_limit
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
	var ql := make_label(q.q, Vector2(24, 82), Vector2(952, 120), 32)
	ql.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	q_panel.add_child(ql)
	q_buttons = []
	for i in 4:
		var b := make_button("%d.  %s" % [i + 1, opts[i]], Vector2(20 + (i % 2) * 490, 214 + (i / 2) * 92), Vector2(470, 80), 24)
		b.pressed.connect(_on_answer.bind(i))
		q_panel.add_child(b)
		q_buttons.append(b)

	q_resolved = false
	q_open = true
	input_mode = "question"
	var result: bool = await answered
	q_open = false
	return result

func _on_answer(idx: int) -> void:
	if q_resolved:
		return
	q_resolved = true
	input_mode = "none"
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
	await get_tree().create_timer(1.3).timeout
	q_panel.queue_free()
	answered.emit(idx == q_correct_idx)

func choose_action() -> int:
	action_bar.visible = true
	action_hint.text = "Jawaban BENAR!\nMP kamu: %d" % int(p.mp)
	var pounce_ok: bool = p.mp >= COST_POUNCE
	var heal_ok: bool = p.mp >= COST_HEAL
	action_buttons[1].text = "2. Terkam\nButuh %d MP%s" % [int(COST_POUNCE), "" if pounce_ok else " (MP kurang)"]
	action_buttons[3].text = "4. Pulihkan HP\nButuh %d MP%s" % [int(COST_HEAL), "" if heal_ok else " (MP kurang)"]
	action_buttons[0].disabled = false
	action_buttons[1].disabled = p.mp < COST_POUNCE
	action_buttons[2].disabled = false
	action_buttons[3].disabled = p.mp < COST_HEAL or p.hp >= MAX_HP
	input_mode = "action"
	var idx: int = await action_chosen
	input_mode = "none"
	action_bar.visible = false
	return idx

func _on_action_pressed(i: int) -> void:
	if input_mode == "action" and not action_buttons[i].disabled:
		action_chosen.emit(i)

func _process(delta: float) -> void:
	if q_open and not q_resolved:
		q_time_left -= delta
		q_bar.value = maxf(0.0, q_time_left)
		q_time_lbl.text = "Sisa waktu: %d dtk" % int(ceil(maxf(0.0, q_time_left)))
		if q_time_left < 10.0:
			style_bar(q_bar, Color(0.95, 0.3, 0.25))
		if q_time_left <= 0.0:
			_on_answer(-1)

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

func fighter_pos(f: Dictionary) -> Vector2:
	return f.holder.position + Vector2(0, -330)

func melee(att: Dictionary, tgt: Dictionary, base: float, reach: float) -> void:
	var dir: float = 1.0 if att.is_player else -1.0
	att.sprite.play("jalan")
	var t := create_tween()
	t.tween_property(att.holder, "position:x", att.base_x + dir * reach, 0.3).set_trans(Tween.TRANS_QUAD)
	await t.finished
	att.sprite.play("serang")
	await get_tree().create_timer(0.3).timeout
	await deal_damage(att, tgt, base)
	await get_tree().create_timer(0.15).timeout
	att.sprite.play("jalan")
	var t2 := create_tween()
	t2.tween_property(att.holder, "position:x", att.base_x, 0.3)
	await t2.finished
	att.sprite.play("diam")

func deal_damage(att: Dictionary, tgt: Dictionary, base: float) -> void:
	var dmg: float = base * att.atk_m * randf_range(0.92, 1.08)
	var crit: bool = randf() < 0.1
	if crit:
		dmg *= 1.5
	var guarded: bool = tgt.guard
	if guarded:
		dmg *= GUARD_MULT
	dmg = round(dmg)
	tgt.hp = maxf(0.0, tgt.hp - dmg)
	var note := ""
	if crit:
		note += " KRITIS!"
	if guarded:
		note += " (ditahan)"
	add_log("%s terkena %d damage.%s" % [tgt.name, int(dmg), note])
	float_text("-%d" % int(dmg), fighter_pos(tgt), Color(1, 0.85, 0.2) if crit else Color(1, 0.35, 0.3))
	update_hud(tgt)
	await hit_fx(tgt)
	if tgt.hp <= 0.0:
		over = true
		add_log("%s tumbang!" % tgt.name)
		tgt.sprite.modulate = Color.WHITE
		tgt.sprite.play("mati")
		await get_tree().create_timer(1.2).timeout

func hit_fx(f: Dictionary) -> void:
	var t := create_tween()
	t.tween_property(f.sprite, "modulate", Color(1, 0.3, 0.3), 0.06)
	t.tween_property(f.holder, "position:x", f.base_x + 10.0, 0.04)
	t.tween_property(f.holder, "position:x", f.base_x - 10.0, 0.04)
	t.tween_property(f.holder, "position:x", f.base_x, 0.04)
	t.tween_property(f.sprite, "modulate", Color(0.7, 0.85, 1.0) if f.guard else Color.WHITE, 0.1)
	await t.finished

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
	await get_tree().create_timer(0.4).timeout

func heal_action(att: Dictionary) -> void:
	var amt: float = minf(MAX_HP - att.hp, round(HEAL_HP * att.heal_m))
	att.hp += amt
	add_log("%s memulihkan %d HP. (MP -%d)" % [att.name, int(amt), int(COST_HEAL)])
	float_text("+%d HP" % int(amt), fighter_pos(att), Color(0.4, 1.0, 0.5))
	update_hud(att)
	var t := create_tween()
	t.tween_property(att.sprite, "modulate", Color(0.5, 1.0, 0.5), 0.15)
	t.tween_property(att.sprite, "modulate", Color.WHITE, 0.35)
	await t.finished

func laser_attack(att: Dictionary, tgt: Dictionary) -> void:
	var dir: float = 1.0 if att.is_player else -1.0
	await banner("ULTIMATE: LASER!", Color(1, 0.9, 0.3) if att.is_player else Color(1, 0.4, 0.4), 0.5)
	var cost: float = minf(att.mp, COST_LASER)
	att.mp -= cost
	update_hud(att)
	add_log("%s menembakkan LASER! (MP -%d)" % [att.name, int(cost)])
	att.sprite.play("serang")
	await get_tree().create_timer(0.3).timeout

	var sc := 0.85
	var ls := AnimatedSprite2D.new()
	ls.sprite_frames = build_laser_frames(DINOS[att.di].laser)
	ls.scale = Vector2(sc, sc)
	ls.flip_h = dir < 0.0
	var mouth_x: float = att.base_x + dir * 130.0
	ls.position = Vector2(mouth_x + dir * 384.0 * sc, FEET_Y - 220.0)
	ls.z_index = 5
	ls.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(ls)
	ls.play("fire")
	await get_tree().create_timer(0.4).timeout

	# laser memulihkan sedikit HP penembak
	var heal: float = minf(MAX_HP - att.hp, round(LASER_HEAL * att.heal_m))
	if heal > 0.0:
		att.hp += heal
		float_text("+%d HP" % int(heal), fighter_pos(att), Color(0.4, 1.0, 0.5))
		update_hud(att)
	await deal_damage(att, tgt, LASER_DMG)
	await get_tree().create_timer(0.25).timeout
	var t := create_tween()
	t.tween_property(ls, "modulate:a", 0.0, 0.25)
	await t.finished
	ls.queue_free()
	att.sprite.play("diam")

# ================================================================ AI Ziota
# Ziota mengevaluasi tiap aksi: simulasi aksinya lalu perkiraan balasan pemain
# (peluang pemain menjawab benar dipelajari dari riwayat jawabanmu).
func affordable(f: Dictionary) -> Array:
	var r: Array = [0, 2]
	if f.mp >= COST_POUNCE:
		r.append(1)
	if f.mp >= COST_HEAL and f.hp < MAX_HP:
		r.append(3)
	return r

func sim_move(att: Dictionary, tgt: Dictionary, m: int) -> void:
	var gm: float = GUARD_MULT if tgt.guard else 1.0
	if m == 0:
		tgt.hp -= DMG_BASIC * att.atk_m * gm * 1.025
	elif m == 1:
		att.mp -= COST_POUNCE
		tgt.hp -= DMG_POUNCE * att.atk_m * gm * 1.025
	elif m == 2:
		att.mp = minf(MAX_MP, att.mp + GUARD_MP * att.mp_m)
		att.guard = true
	elif m == 3:
		att.mp -= COST_HEAL
		att.hp = minf(MAX_HP, att.hp + HEAL_HP * att.heal_m)
	else:  # 4 = bertahan otomatis (salah jawab)
		att.mp = minf(MAX_MP, att.mp + AUTO_GUARD_MP * att.mp_m)
		att.guard = true

func state_value(a: Dictionary, b: Dictionary) -> float:
	if b.hp <= 0.0:
		return 1000.0
	if a.hp <= 0.0:
		return -1000.0
	return (a.hp - b.hp) / MAX_HP * 100.0 + (a.mp - b.mp) * 0.12 + (6.0 if a.guard else 0.0)

func ai_choose() -> int:
	var p_acc: float = clampf((total_correct + 1.0) / (total_asked + 2.0), 0.15, 0.95)
	var best: int = 0
	var best_score: float = -INF
	for a in affordable(e):
		var s: Dictionary = e.duplicate()
		var o: Dictionary = p.duplicate()
		sim_move(s, o, a)
		o.guard = false
		var replies: Array = [[0.35 * p_acc, 0], [0.30 * p_acc, 1], [0.15 * p_acc, 2], [0.20 * p_acc, 3], [1.0 - p_acc, 4]]
		var score: float = 0.0
		for r in replies:
			var m: int = r[1]
			if m == 1 and o.mp < COST_POUNCE:
				m = 0
			if m == 3 and (o.mp < COST_HEAL or o.hp >= MAX_HP):
				m = 0
			var s2: Dictionary = s.duplicate()
			var o2: Dictionary = o.duplicate()
			sim_move(o2, s2, m)
			score += r[0] * state_value(s2, o2)
		score += randf() * 2.0
		if score > best_score:
			best_score = score
			best = a
	return best
