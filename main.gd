extends Control

const CFG := "user://settings.cfg"
var opt := {"grafik": 1, "fpsl": 1, "sensitivitas": 1.0, "musik": 0.8, "efek": 0.8, "tombol": 1.0, "fps": false}
var music := AudioStreamPlayer.new()
var page: Control
var fps := Label.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Noto Serif", "Droid Serif", "Serif", "serif"])
	theme = Theme.new()
	theme.default_font = f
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
	Engine.max_fps = [30, 60][opt.fpsl]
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
	image("res://assets/umum/logostudio.png", false)
	page.modulate.a = 0.0
	var t := page.create_tween()
	t.tween_property(page, "modulate:a", 1.0, 1.0)
	t.tween_interval(1.8)
	t.tween_property(page, "modulate:a", 0.0, 0.6)
	t.tween_callback(loading)

const TIPS := [
	"Xiao Ye tidak langsung menjadi yang terkuat. Setiap kekuatan diperoleh lewat ujian.",
	"Yao Yun punya tujuan dan rahasianya sendiri.",
	"Tujuh klan kuno menyimpan warisan yang belum terungkap."
]

func loading() -> void:
	new_page(Color.BLACK)
	image("res://assets/umum/loading.png", true)
	if ResourceLoader.exists("res://assets/video/loading.ogv"):
		var v := VideoStreamPlayer.new()
		v.stream = load("res://assets/video/loading.ogv")
		v.expand = true
		full(v, page)
		v.play()
		v.finished.connect(menu)
		return
	if ResourceLoader.exists("res://assets/audio/loading.mp3"):
		music.stream = load("res://assets/audio/loading.mp3")
		music.play()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.5, 1.0])
	g.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0.88)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 256
	var shade := TextureRect.new()
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	full(shade, page)
	var box_v := VBoxContainer.new()
	box_v.add_theme_constant_override("separation", 8)
	page.add_child(box_v)
	box_v.anchor_top = 1.0
	box_v.anchor_bottom = 1.0
	box_v.anchor_right = 1.0
	box_v.offset_left = 70
	box_v.offset_right = -70
	box_v.offset_top = -210
	box_v.offset_bottom = -40
	var title := label(box_v, "XIAO YE JOURNEY", 52, Color("f4f4ff"))
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.add_theme_constant_override("outline_size", 10)
	var accent := ColorRect.new()
	accent.color = RED
	accent.custom_minimum_size = Vector2(110, 4)
	box_v.add_child(accent)
	label(box_v, "Season 1: The Awakening of the Azure Soul", 22, Color("aab4ff"))
	var tip := label(box_v, TIPS[randi() % TIPS.size()], 20, Color("c9cbe0"))
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	box_v.add_child(h)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 12)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("background", box(Color(0, 0, 0, 0.6), Color(0.45, 0.45, 0.55, 0.7), 1, 6))
	bar.add_theme_stylebox_override("fill", box(RED, Color("ff6b78"), 0, 6))
	h.add_child(bar)
	var pct := label(h, "Memuat... 0%", 20, Color("e6e6f2"))
	pct.custom_minimum_size = Vector2(170, 0)
	bar.value_changed.connect(func(v: float): pct.text = "Memuat... %d%%" % int(v))
	var t := bar.create_tween()
	t.tween_property(bar, "value", 100.0, 6.0)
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
var mode := "home"
var cards: Array = []
var pic: TextureRect
var syn: RichTextLabel
var info_rows: Array = []
var play: TextureButton
var content: Control
var nav_items := {}
var list_sc: ScrollContainer
var drag_ok := false
var dragged := 0.0

func label(parent: Node, v: String, size: int, c := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = v
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	parent.add_child(l)
	return l

func tex(n: String) -> Texture2D:
	var p := ("res://assets/chapter/%s.png" if n.begins_with("chapter") else "res://assets/home/%s.png") % n
	return load(p) if ResourceLoader.exists(p) else null

func icon(parent: Node, n: String, px: int) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex(n)
	t.custom_minimum_size = Vector2(px, px)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t

func fade(color: Color) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([Color(color.r, color.g, color.b, 0.0), color])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 0)
	gt.width = 128
	gt.height = 4
	return gt

func hl(t: String) -> String:
	return t.replace("Xiao Ye", "[color=#e8202e]Xiao Ye[/color]").replace("Yao Yun", "[color=#e8202e]Yao Yun[/color]")

func menu() -> void:
	music.stop()
	new_page(Color.BLACK)
	image("res://assets/home/begraundmenu.png", true)
	content = Control.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(content)
	content.anchor_left = 0.41
	content.anchor_right = 0.965
	content.anchor_top = 0.05
	content.anchor_bottom = 0.95
	fill()
	nav_bar()
	if ResourceLoader.exists("res://assets/audio/musikmenu.mp3"):
		var st = load("res://assets/audio/musikmenu.mp3")
		st.loop = true
		music.stream = st
		music.play()

func fill() -> void:
	for c in content.get_children():
		c.queue_free()
	cards.clear()
	info_rows.clear()
	if mode == "home":
		build_home()
	else:
		build_settings()
	paint_nav()

func nav_bar() -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 34)
	page.add_child(h)
	h.anchor_top = 1.0
	h.anchor_bottom = 1.0
	h.offset_left = 44
	h.offset_right = 420
	h.offset_top = -136
	h.offset_bottom = -14
	nav_items.clear()
	for it in [["home", "btn_beranda", "Beranda"], ["set", "btn_pengaturan", "Pengaturan"]]:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		h.add_child(v)
		var b := TextureButton.new()
		b.texture_normal = tex(it[1])
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		b.custom_minimum_size = Vector2(92, 84)
		var key: String = it[0]
		b.pressed.connect(func():
			mode = key
			fill())
		v.add_child(b)
		var l := label(v, it[2], 20)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nav_items[key] = [b, l]

func paint_nav() -> void:
	for k in nav_items:
		var on: bool = k == mode
		nav_items[k][0].modulate = Color.WHITE if on else Color(1, 1, 1, 0.5)
		nav_items[k][1].add_theme_color_override("font_color", Color("ffd9dc") if on else Color("8f90a6"))

func header(parent: Node, title: String, sub: String) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	parent.add_child(h)
	icon(h, "ikon_chapter", 54)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	h.add_child(v)
	label(v, title, 34, Color("f2f2ff"))
	label(v, sub, 17, Color("c9cbe0"))

func rich(parent: Node, size: int) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_theme_font_size_override("normal_font_size", size)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r

func build_home() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	full(row, content)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.9
	left.add_theme_constant_override("separation", 10)
	row.add_child(left)
	header(left, "CHAPTER", "Pilih Chapter untuk melanjutkan cerita.")
	list_sc = ScrollContainer.new()
	list_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_sc.scroll_deadzone = 100000
	left.add_child(list_sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	list_sc.add_child(list)
	for i in CH.size():
		list.add_child(make_card(i))
	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.1
	var rs := box(Color(0.03, 0.03, 0.06, 0.82), Color(0.28, 0.28, 0.38, 0.9), 1, 4)
	rs.set_content_margin_all(18)
	right.add_theme_stylebox_override("panel", rs)
	row.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	right.add_child(rv)
	var hh := HBoxContainer.new()
	hh.add_theme_constant_override("separation", 10)
	rv.add_child(hh)
	icon(hh, "ikon_chapter", 28)
	label(hh, "Sinopsis", 28, Color("f2f2ff"))
	var frame := PanelContainer.new()
	var fs := box(Color.BLACK, RED, 2, 2)
	fs.set_content_margin_all(3)
	frame.add_theme_stylebox_override("panel", fs)
	rv.add_child(frame)
	pic = TextureRect.new()
	pic.custom_minimum_size = Vector2(0, 175)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.clip_contents = true
	frame.add_child(pic)
	syn = rich(rv, 19)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(sp)
	var line := ColorRect.new()
	line.color = Color(0.5, 0.5, 0.6, 0.5)
	line.custom_minimum_size = Vector2(0, 1)
	rv.add_child(line)
	for n in ["ikon_buku", "ikon_jam", "ikon_bintang"]:
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 12)
		rv.add_child(r)
		icon(r, n, 26)
		info_rows.append(rich(r, 19))
	play = TextureButton.new()
	play.texture_normal = tex("btn_mulai")
	play.ignore_texture_size = true
	play.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	play.custom_minimum_size = Vector2(0, 88)
	play.pressed.connect(start_chapter)
	rv.add_child(play)
	select(sel)

func make_card(i: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 92)
	b.pressed.connect(func():
		if dragged < 14.0:
			select(i))
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 14)
	b.add_child(h)
	h.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	h.offset_left = 3
	h.offset_top = 3
	h.offset_right = -14
	h.offset_bottom = -3
	var th := Control.new()
	th.custom_minimum_size = Vector2(150, 0)
	th.clip_contents = true
	th.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(th)
	var t := TextureRect.new()
	t.texture = tex("chapter%02d" % (i + 1))
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	th.add_child(t)
	t.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var f := TextureRect.new()
	f.texture = fade(Color(0.05, 0.04, 0.08, 1))
	f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	f.stretch_mode = TextureRect.STRETCH_SCALE
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	th.add_child(f)
	f.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	f.anchor_left = 0.55
	f.offset_left = 0
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	label(v, "Chapter %02d" % (i + 1), 25, Color("f2f2ff")).mouse_filter = Control.MOUSE_FILTER_IGNORE
	label(v, CH[i][0], 17, Color("b9bbd0")).mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon(h, "ikon_play" if i == 0 else "ikon_kunci", 44)
	cards.append(b)
	return b

func select(i: int) -> void:
	sel = i
	for k in cards.size():
		var on: bool = k == i
		var st := box(Color(0.16, 0.02, 0.05, 0.92) if on else Color(0.05, 0.04, 0.08, 0.9), RED if on else Color(0.3, 0.3, 0.36, 0.9), 3 if on else 1, 3)
		st.content_margin_left = 0
		st.content_margin_right = 0
		if on:
			st.shadow_color = Color(1, 0.1, 0.15, 0.55)
			st.shadow_size = 12
		for n in ["normal", "hover", "pressed", "focus"]:
			cards[k].add_theme_stylebox_override(n, st)
	var ok := i == 0
	pic.texture = tex("chapter%02d" % (i + 1))
	syn.text = hl(CH[i][1])
	info_rows[0].text = "Chapter : %02d" % (i + 1)
	info_rows[1].text = "Durasi : %s" % CH[i][2]
	info_rows[2].text = "Status : " + ("[color=#3cff5c]Tersedia[/color]" if ok else "[color=#9a9ab0]Terkunci[/color]")
	play.disabled = not ok
	play.modulate = Color.WHITE if ok else Color(0.45, 0.45, 0.5, 0.8)

func start_chapter() -> void:
	get_tree().change_scene_to_file("res://chapter1.tscn")

func _input(event: InputEvent) -> void:
	if not is_instance_valid(list_sc) or not list_sc.is_visible_in_tree() or mode != "home":
		return
	if event is InputEventScreenTouch:
		drag_ok = event.pressed and list_sc.get_global_rect().has_point(event.position)
		if event.pressed:
			dragged = 0.0
	elif event is InputEventScreenDrag and drag_ok:
		list_sc.scroll_vertical -= int(event.relative.y)
		dragged += absf(event.relative.y) + absf(event.relative.x)

func setrow(grid: Node, title: String, control: Control) -> void:
	var l := label(grid, title, 24, Color("e6e6f2"))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(control)

func segment(names: Array, key: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var bs := []
	var paint := func():
		for k in bs.size():
			var on: bool = k == int(opt[key])
			var st := box(Color(0.55, 0.07, 0.13, 0.95) if on else Color(0.08, 0.08, 0.13, 0.9), RED if on else Color(0.3, 0.3, 0.4), 2, 8)
			for n in ["normal", "hover", "pressed", "focus"]:
				bs[k].add_theme_stylebox_override(n, st)
	for i in names.size():
		var b := Button.new()
		b.text = names[i]
		b.custom_minimum_size = Vector2(120, 52)
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(func():
			opt[key] = i
			apply()
			save()
			paint.call())
		h.add_child(b)
		bs.append(b)
	paint.call()
	return h

func slider_row(key: String, low: float, high: float) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = 0.05
	s.value = opt[key]
	s.custom_minimum_size = Vector2(250, 44)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.add_theme_stylebox_override("slider", box(Color(0.2, 0.2, 0.28), Color(0.2, 0.2, 0.28), 0, 4))
	s.add_theme_stylebox_override("grabber_area", box(RED, RED, 0, 4))
	s.add_theme_stylebox_override("grabber_area_highlight", box(RED, RED, 0, 4))
	var l := label(h, "%d%%" % int(opt[key] * 100), 22, Color("c9cbe0"))
	l.custom_minimum_size = Vector2(70, 0)
	s.value_changed.connect(func(v: float):
		opt[key] = v
		l.text = "%d%%" % int(v * 100)
		apply()
		save())
	h.add_child(s)
	h.move_child(s, 0)
	return h

func build_settings() -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	full(v, content)
	header(v, "PENGATURAN", "Atur pengalaman bermainmu.")
	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var st := box(Color(0.03, 0.03, 0.06, 0.82), Color(0.28, 0.28, 0.38, 0.9), 1, 4)
	st.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", st)
	v.add_child(panel)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 30)
	grid.add_theme_constant_override("v_separation", 14)
	panel.add_child(grid)
	setrow(grid, "Kualitas grafik", segment(["Rendah", "Sedang", "Tinggi"], "grafik"))
	setrow(grid, "Batas FPS", segment(["30", "60"], "fpsl"))
	setrow(grid, "Sensitivitas kamera", slider_row("sensitivitas", 0.2, 2.0))
	setrow(grid, "Volume musik", slider_row("musik", 0.0, 1.0))
	setrow(grid, "Volume efek", slider_row("efek", 0.0, 1.0))
	setrow(grid, "Ukuran tombol kontrol", slider_row("tombol", 0.7, 1.4))
	var cb := CheckButton.new()
	cb.button_pressed = opt.fps
	cb.add_theme_font_size_override("font_size", 22)
	cb.toggled.connect(func(on: bool):
		opt.fps = on
		save())
	setrow(grid, "Tampilkan FPS", cb)
