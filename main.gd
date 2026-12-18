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
	image("res://assets/logostudio.png", false)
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

var list_sc: ScrollContainer
var drag_ok := false
var dragged := 0.0

func menu() -> void:
	music.stop()
	new_page(Color.BLACK)
	image("res://assets/begraundmenu.png", true)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3])
	g.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0.02, 0.02, 0.07, 0.8)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 0)
	gt.width = 256
	gt.height = 4
	var shade := TextureRect.new()
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	full(shade, page)
	shade.anchor_left = 0.3
	shade.offset_left = 0
	var tl := VBoxContainer.new()
	tl.position = Vector2(40, 26)
	tl.add_theme_constant_override("separation", 2)
	page.add_child(tl)
	for item in [["XIAO YE", 60, Color("f4f4ff")], ["THE AZURE SWORD", 21, Color("aab4ff")]]:
		var l := label(tl, item[0], item[1], item[2])
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 10 if item[1] > 30 else 6)
		if item[1] > 30:
			var bar := ColorRect.new()
			bar.color = RED
			bar.custom_minimum_size = Vector2(96, 4)
			tl.add_child(bar)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	page.add_child(top)
	top.anchor_left = 1.0
	top.anchor_right = 1.0
	top.offset_left = -400
	top.offset_right = -28
	top.offset_top = 20
	top.offset_bottom = 92
	top.alignment = BoxContainer.ALIGNMENT_END
	var gear := Button.new()
	gear.custom_minimum_size = Vector2(64, 64)
	gear.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if ResourceLoader.exists("res://assets/gear.png"):
		gear.icon = load("res://assets/gear.png")
	gear.expand_icon = true
	gear.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for n in ["normal", "hover", "pressed", "focus"]:
		var gs := box(Color(0, 0, 0, 0.55), Color(0.84, 0.16, 0.22, 0.9), 2, 32)
		gs.content_margin_left = 14
		gs.content_margin_right = 14
		gs.content_margin_top = 14
		gs.content_margin_bottom = 14
		gear.add_theme_stylebox_override(n, gs)
	gear.pressed.connect(settings)
	top.add_child(gear)
	var prof := PanelContainer.new()
	var ps := box(Color(0, 0, 0, 0.55), Color(0.84, 0.16, 0.22, 0.9), 2, 10)
	ps.content_margin_left = 8
	ps.content_margin_right = 18
	ps.content_margin_top = 8
	ps.content_margin_bottom = 8
	prof.add_theme_stylebox_override("panel", ps)
	top.add_child(prof)
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 12)
	prof.add_child(ph)
	var ft := TextureRect.new()
	if ResourceLoader.exists("res://assets/logoprfil.png"):
		ft.texture = load("res://assets/logoprfil.png")
	ft.custom_minimum_size = Vector2(60, 60)
	ft.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ft.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	ft.clip_contents = true
	ph.add_child(ft)
	var pv := VBoxContainer.new()
	pv.alignment = BoxContainer.ALIGNMENT_CENTER
	pv.add_theme_constant_override("separation", 0)
	ph.add_child(pv)
	label(pv, "Xiao Ye", 26, Color("f4f4ff"))
	label(pv, "Level 1", 19, Color("ffb3ba"))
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
	list_sc = ScrollContainer.new()
	list_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_sc.scroll_deadzone = 100000
	left.add_child(list_sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	list_sc.add_child(list)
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

func _input(event: InputEvent) -> void:
	if not is_instance_valid(list_sc) or not list_sc.is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		drag_ok = event.pressed and list_sc.get_global_rect().has_point(event.position)
		if event.pressed:
			dragged = 0.0
	elif event is InputEventScreenDrag and drag_ok:
		list_sc.scroll_vertical -= int(event.relative.y)
		dragged += absf(event.relative.y) + absf(event.relative.x)

func make_card(i: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 108)
	b.pressed.connect(func():
		if dragged < 14.0:
			select(i))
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
	s.custom_minimum_size = Vector2(300, 44)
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

func settings() -> void:
	new_page(Color.BLACK)
	image("res://assets/begraundmenu.png", true)
	var sh := ColorRect.new()
	sh.color = Color(0, 0, 0, 0.72)
	full(sh, page)
	var center := full(CenterContainer.new(), page)
	var panel := PanelContainer.new()
	var st := box(Color(0.04, 0.04, 0.09, 0.94), RED, 2, 12)
	st.content_margin_top = 22
	st.content_margin_bottom = 22
	st.content_margin_left = 34
	st.content_margin_right = 34
	panel.add_theme_stylebox_override("panel", st)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	label(v, "PENGATURAN", 38, Color("f4f4ff"))
	var bar := ColorRect.new()
	bar.color = RED
	bar.custom_minimum_size = Vector2(90, 4)
	v.add_child(bar)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 12)
	v.add_child(grid)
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
	var back := button(v, "Kembali", menu)
	back.custom_minimum_size = Vector2(0, 60)
