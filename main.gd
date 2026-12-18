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

func new_page() -> Control:
	if page:
		page.queue_free()
	page = full(Control.new(), self)
	var bg := ColorRect.new()
	bg.color = Color("0b1224")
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
	parent.add_child(b)
	return b

func logo() -> void:
	new_page()
	image("res://assets/logostudio.png", false)
	page.modulate.a = 0.0
	var t := page.create_tween()
	t.tween_property(page, "modulate:a", 1.0, 1.0)
	t.tween_interval(1.5)
	t.tween_property(page, "modulate:a", 0.0, 0.6)
	t.tween_callback(loading)

func loading() -> void:
	new_page()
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

func menu() -> void:
	music.stop()
	new_page()
	image("res://assets/begraundmenu.png", true)
	var box := column()
	text(box, "XIAO YE JOURNEY", 64)
	button(box, "Mulai", chapters)
	button(box, "Keluar", get_tree().quit)
	var s := button(page, "Pengaturan", settings)
	s.custom_minimum_size = Vector2(220, 64)
	s.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, 20)

const EPISODES := [
	["The Fallen Genius", "Inti spiritual Xiao Ye hancur. Sang jenius kini diremehkan Klan Xiao."],
	["A New Beginning", "Xiao Ye memutuskan bangkit lewat latihan fisik dan teknik pedang."],
	["The Hidden Power", "Peninggalan kuno bereaksi pada darahnya. Azure Soul mulai terbangun."]
]

func chapters() -> void:
	new_page()
	image("res://assets/begraundmenu.png", true)
	var box := column()
	text(box, "Pilih Chapter", 44)
	for i in EPISODES.size():
		button(box, "Chapter %d%s" % [i + 1, " (Beta)" if i == 0 else "  (Terkunci)"], synopsis.bind(i))
	button(box, "Kembali", menu)

func synopsis(i: int) -> void:
	new_page()
	image("res://assets/begraundmenu.png", true)
	var box := column()
	text(box, "Chapter %d: %s" % [i + 1, EPISODES[i][0]], 40)
	text(box, EPISODES[i][1])
	if i == 0:
		button(box, "Mulai (Beta)", func(): get_tree().change_scene_to_file("res://chapter1.tscn"))
	else:
		button(box, "Terkunci", chapters).disabled = true
	button(box, "Kembali", chapters)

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
