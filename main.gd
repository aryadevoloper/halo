extends Control

const CFG := "user://settings.cfg"
var opt := {"grafik": 1, "sensitivitas": 1.0, "musik": 0.8, "fps": false}
var music := AudioStreamPlayer.new()
var page: Control
var fps := Label.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var c := ConfigFile.new()
	if c.load(CFG) == OK:
		for k in opt:
			opt[k] = c.get_value("opsi", k, opt[k])
	add_child(music)
	fps.z_index = 10
	fps.position = Vector2(20, 10)
	add_child(fps)
	apply()
	if Engine.has_meta("skip_intro"):
		menu()
	else:
		logo()

func _process(_d: float) -> void:
	fps.text = "FPS %d" % Engine.get_frames_per_second() if opt.fps else ""

func apply() -> void:
	var g: int = opt.grafik
	Engine.max_fps = [30, 60, 60][g]
	get_viewport().scaling_3d_scale = [0.6, 0.8, 1.0][g]
	get_viewport().msaa_3d = Viewport.MSAA_2X if g == 2 else Viewport.MSAA_DISABLED
	music.volume_db = linear_to_db(opt.musik)

func save() -> void:
	var c := ConfigFile.new()
	for k in opt:
		c.set_value("opsi", k, opt[k])
	c.save(CFG)

func full(node: Control, parent: Node) -> Control:
	parent.add_child(node)
	node.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	return node

const RED := Color("d62839")

func box(bg: Color, border: Color, w := 2, r := 6) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = border
	b.set_border_width_all(w)
	b.set_corner_radius_all(r)
	b.content_margin_left = 14
	b.content_margin_right = 14
	return b

func skin(b: Button) -> void:
	b.add_theme_stylebox_override("normal", box(Color(0.35, 0.04, 0.08, 0.85), RED))
	b.add_theme_stylebox_override("hover", box(Color(0.5, 0.06, 0.12, 0.9), RED))
	b.add_theme_stylebox_override("pressed", box(Color(0.6, 0.08, 0.14, 1), RED))
	b.add_theme_stylebox_override("disabled", box(Color(0.12, 0.12, 0.16, 0.85), Color(0.3, 0.3, 0.38)))

func new_page(color := Color("05060c")) -> Control:
	if page:
		page.queue_free()
	page = full(Control.new(), self)
	var bg := ColorRect.new()
	bg.color = color
	full(bg, page)
	return page

func image(path: String, cover: bool) -> void:
	if not ResourceLoader.exists(path):
		return
	var t := TextureRect.new()
	t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	full(t, page)

func column() -> VBoxContainer:
	var center := full(CenterContainer.new(), page)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	center.add_child(box)
	return box

func text(parent: Node, value: String, font := 28) -> void:
	var l := Label.new()
	l.text = value
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font)
	parent.add_child(l)

func button(parent: Node, value: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = value
	b.custom_minimum_size = Vector2(420, 68)
	b.add_theme_font_size_override("font_size", 28)
	b.pressed.connect(action)
	skin(b)
	parent.add_child(b)
	return b

func logo() -> void:
	new_page(Color.BLACK)
	image("res://assets/logostudio.png", false)
	page.modulate.a = 0.0
	var t := page.create_tween()
	t.tween_property(page, "modulate:a", 1.0, 1.0)
	t.tween_interval(1.8)
	t.tween_property(page, "modulate:a", 0.0, 0.6)
	t.tween_callback(loading)

func loading() -> void:
	new_page()
	image("res://assets/loading.png", true)
	if ResourceLoader.exists("res://assets/loading.ogv"):
		var v := VideoStreamPlayer.new()
		v.stream = load("res://assets/loading.ogv")
		v.expand = true
		full(v, page)
		v.play()
		v.finished.connect(menu)
		return
	if ResourceLoader.exists("res://assets/loading.mp3"):
		music.stream = load("res://assets/loading.mp3")
		music.play()
	var bar := ProgressBar.new()
	page.add_child(bar)
	bar.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	bar.offset_left = 120
	bar.offset_right = -120
	bar.offset_top = -70
	bar.offset_bottom = -40
	var t := bar.create_tween()
	t.tween_property(bar, "value", 100.0, 5.0)
	t.tween_callback(menu)

const CH := [
	["Awal Perjalanan", "Xiao Ye, seorang pemuda yang pernah terpuruk, kini bangkit dengan kekuatan tersembunyi demi mengungkap rahasia masa lalunya dan melangkah menuju takdir yang lebih besar.", "± 12 Menit"],
	["Pertemuan Takdir", "Xiao Ye bertemu kembali dengan Yao Yun, teman masa kecil yang tetap mempercayainya.", "-"],
	["Ujian Pedang", "Xiao Ye melatih fisik dan teknik pedangnya untuk bangkit kembali.", "-"],
	["Bayang Masa Lalu", "Kenangan hancurnya inti spiritual menghantui Xiao Ye dan membuka petunjuk pertama.", "-"],
	["Kebangkitan", "Peninggalan kuno bereaksi pada darahnya. Kekuatan Azure Soul mulai terbangun.", "-"],
	["Forest of Forgotten Souls", "Mereka memasuki hutan kuno dan menemukan pecahan warisan Azure Dragon.", "-"],
	["The World Beyond", "Xiao Ye tiba di Kota Tianfeng dan mengenal dunia kultivasi yang lebih luas.", "-"],
	["The Azure Dragon Legacy", "Kuil Naga Kuno mengungkap hubungan kekuatannya dengan Azure Dragon.", "-"],
	["The Price of Power", "Black Moon mulai mengejar Xiao Ye. Yao Yun menemukan petunjuk Moonlight miliknya.", "-"],
	["True Awakening", "Xiao Ye membangkitkan kekuatan Azure Dragon Awakening.", "-"],
	["The Final Trial", "Xiao Ye menghadapi Mo Xuan, pemimpin Black Moon.", "-"],
	["Beyond the Journey", "Ujian pertama selesai, namun pesan rahasia tentang tujuh warisan kuno muncul.", "-"]
]
var sel := 0
var cards: Array = []
var pic: TextureRect
var syn: Label
var info: Label
var play: Button

func tint(l: Label, c: Color) -> Label:
	l.add_theme_color_override("font_color", c)
	return l

func label(parent: Node, v: String, size: int, c := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = v
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	parent.add_child(l)
	return l

func menu() -> void:
	music.stop()
	new_page()
	image("res://assets/begraundmenu.png", true)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.02, 0.06, 0.62)
	full(shade, page)
	shade.anchor_left = 0.4
	shade.offset_left = 0
	var tl := VBoxContainer.new()
	tl.position = Vector2(36, 24)
	page.add_child(tl)
	label(tl, "Xiao Ye", 54, Color("f2f2ff"))
	label(tl, "The Azure Sword", 24, Color("c9cbe0"))
	var s := button(page, "Pengaturan", settings)
	s.custom_minimum_size = Vector2(230, 60)
	s.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, 20)
	var m := MarginContainer.new()
	full(m, page)
	m.anchor_left = 0.4
	m.offset_left = 0
	for side in ["left", "right", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 28)
	m.add_theme_constant_override("margin_top", 96)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	m.add_child(row)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	label(left, "CHAPTER", 34, Color("f2f2ff"))
	label(left, "Pilih chapter untuk melanjutkan cerita", 18, Color("a9abc2"))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.scroll_deadzone = 12
	left.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	sc.add_child(list)
	cards.clear()
	for i in CH.size():
		list.add_child(make_card(i))
	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.15
	right.add_theme_stylebox_override("panel", box(Color(0.04, 0.04, 0.09, 0.8), Color(0.3, 0.3, 0.4, 0.8), 1))
	row.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	right.add_child(rv)
	label(rv, "Sinopsis", 28, RED)
	pic = TextureRect.new()
	pic.custom_minimum_size = Vector2(0, 170)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.clip_contents = true
	rv.add_child(pic)
	syn = label(rv, "", 20, Color("e6e6f2"))
	syn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	syn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info = label(rv, "", 18, Color("c9cbe0"))
	play = button(rv, "Mulai Cerita", start_chapter)
	play.custom_minimum_size = Vector2(0, 64)
	select(sel)

func make_card(i: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 108)
	b.pressed.connect(select.bind(i))
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 14)
	b.add_child(h)
	h.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	h.offset_left = 8
	h.offset_top = 6
	h.offset_bottom = -6
	var t := TextureRect.new()
	var p := "res://assets/chapter%02d.png" % (i + 1)
	if ResourceLoader.exists(p):
		t.texture = load(p)
	t.custom_minimum_size = Vector2(92, 92)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(t)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	label(v, "Chapter %02d" % (i + 1), 26).mouse_filter = Control.MOUSE_FILTER_IGNORE
	label(v, CH[i][0], 18, Color("b9bbd0")).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lk := label(h, "TERSEDIA" if i == 0 else "TERKUNCI", 14, Color("55dd77") if i == 0 else Color("8a8a9a"))
	lk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cards.append(b)
	return b

func select(i: int) -> void:
	sel = i
	for k in cards.size():
		var on: bool = k == i
		var st := box(Color(0.3, 0.03, 0.07, 0.9) if on else Color(0.07, 0.07, 0.12, 0.85), RED if on else Color(0.25, 0.25, 0.35), 3 if on else 1)
		for n in ["normal", "hover", "pressed", "focus"]:
			cards[k].add_theme_stylebox_override(n, st)
	var p := "res://assets/chapter%02d.png" % (i + 1)
	pic.texture = load(p) if ResourceLoader.exists(p) else null
	syn.text = CH[i][1]
	info.text = "Chapter : %02d\nDurasi : %s\nStatus : %s" % [i + 1, CH[i][2], "Tersedia (Beta)" if i == 0 else "Terkunci"]
	play.text = "Mulai Cerita" if i == 0 else "Terkunci"
	play.disabled = i != 0

func start_chapter() -> void:
	get_tree().change_scene_to_file("res://chapter1.tscn")

func slider(box: Node, title: String, key: String, low: float, high: float) -> void:
	text(box, title)
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = 0.1
	s.value = opt[key]
	s.custom_minimum_size = Vector2(420, 40)
	s.value_changed.connect(func(v: float):
		opt[key] = v
		apply()
		save())
	box.add_child(s)

func settings() -> void:
	new_page()
	image("res://assets/begraundmenu.png", true)
	var sh := ColorRect.new()
	sh.color = Color(0.02, 0.02, 0.06, 0.8)
	full(sh, page)
	var box := column()
	text(box, "Pengaturan", 40)
	var names := ["Rendah", "Sedang", "Tinggi"]
	button(box, "Grafik: " + names[opt.grafik], func():
		opt.grafik = (opt.grafik + 1) % 3
		apply()
		save()
		settings())
	slider(box, "Sensitivitas kamera", "sensitivitas", 0.2, 2.0)
	slider(box, "Volume musik", "musik", 0.0, 1.0)
	button(box, "Tampilkan FPS: " + ("Ya" if opt.fps else "Tidak"), func():
		opt.fps = not opt.fps
		save()
		settings())
	button(box, "Kembali", menu)
