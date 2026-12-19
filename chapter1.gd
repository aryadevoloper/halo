extends Node3D

const MODEL := "res://assets/model3d/XIAOYE19.glb"
const FACE_OFFSET := 0.0  # kalau Xiao Ye jalan mundur, ganti jadi PI
const SPEED := 6.0

var stick: Control
var body := CharacterBody3D.new()
var visual := Node3D.new()
var pivot := Node3D.new()
var sens := 1.0
var btn := 1.0
var t := 0.0
var yaw_finger := -1

func _ready() -> void:
	var c := ConfigFile.new()
	if c.load("user://settings.cfg") == OK:
		sens = c.get_value("opsi", "sensitivitas", 1.0)
		btn = c.get_value("opsi", "tombol", 1.0)
	world()
	hero()
	ui()

func world() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("9cc7e6")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("707888")
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sun)
	block(Vector3(0, -0.5, 0), Vector3(80, 1, 80), Color("5a8f4e"))
	for x in [-12, 12]:
		for z in [-14, 0, 14]:
			block(Vector3(x, 1.5, z), Vector3(6, 3, 6), Color("b5895a"))
			block(Vector3(x, 3.3, z), Vector3(7, 0.6, 7), Color("7a2e2e"))
	for p in [Vector2(-5, -8), Vector2(6, 8), Vector2(-6, 10), Vector2(5, -12), Vector2(0, -18)]:
		block(Vector3(p.x, 1.5, p.y), Vector3(0.6, 3, 0.6), Color("6b4a2b"))
		block(Vector3(p.x, 3.8, p.y), Vector3(2.8, 2.4, 2.8), Color("2f6b3a"))

func block(pos: Vector3, sz: Vector3, color: Color) -> void:
	var s := StaticBody3D.new()
	s.position = pos
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = sz
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	b.material = mat
	m.mesh = b
	s.add_child(m)
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	col.shape = sh
	s.add_child(col)
	add_child(s)

func hero() -> void:
	body.position = Vector3(0, 1.0, 6)
	add_child(body)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.height = 1.8
	cap.radius = 0.4
	col.shape = cap
	col.position.y = 0.9
	body.add_child(col)
	body.add_child(visual)
	var scene = load(MODEL)
	if scene is PackedScene:
		var m: Node3D = scene.instantiate()
		m.scale = Vector3.ONE * 0.95
		m.position.y = 0.9
		visual.add_child(m)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("c9d6ee")
		mat.roughness = 0.7
		for mi in m.find_children("*", "MeshInstance3D"):
			mi.material_override = mat
	else:
		var mi := MeshInstance3D.new()
		mi.mesh = CapsuleMesh.new()
		mi.position.y = 0.9
		visual.add_child(mi)
	pivot.position.y = 1.4
	pivot.rotation.x = -0.3
	body.add_child(pivot)
	var arm := SpringArm3D.new()
	arm.spring_length = 5.5
	arm.add_excluded_object(body.get_rid())
	pivot.add_child(arm)
	var cam := Camera3D.new()
	arm.add_child(cam)
	cam.current = true

func ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	stick = preload("res://joystick.gd").new()
	stick.radius = 110.0 * btn
	layer.add_child(stick)
	stick.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var title := Label.new()
	title.text = "Chapter 1 (Beta): Desa Klan Xiao"
	title.add_theme_font_size_override("font_size", 26)
	title.position = Vector2(24, 16)
	layer.add_child(title)
	var back := Button.new()
	back.text = "Kembali"
	back.custom_minimum_size = Vector2(180, 60)
	back.add_theme_font_size_override("font_size", 24)
	back.pressed.connect(func():
		Engine.set_meta("skip_intro", true)
		get_tree().change_scene_to_file("res://main.tscn"))
	layer.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 20)

func _physics_process(delta: float) -> void:
	var v: Vector2 = stick.value
	var dir := Vector3(v.x, 0, v.y).rotated(Vector3.UP, pivot.rotation.y)
	body.velocity.x = dir.x * SPEED
	body.velocity.z = dir.z * SPEED
	body.velocity.y = 0.0 if body.is_on_floor() else body.velocity.y - 22.0 * delta
	body.move_and_slide()
	var run := v.length()
	t += delta * 12.0 * run
	visual.position.y = absf(sin(t)) * 0.08 * run
	visual.rotation.x = lerpf(visual.rotation.x, 0.18 * run, 10.0 * delta)
	if run > 0.1:
		visual.rotation.y = lerp_angle(visual.rotation.y, atan2(dir.x, dir.z) + FACE_OFFSET, 10.0 * delta)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed and event.position.x > get_viewport().get_visible_rect().size.x * 0.45:
		yaw_finger = event.index
	elif event is InputEventScreenDrag and event.index == yaw_finger:
		pivot.rotation.y -= event.relative.x * 0.005 * sens
		pivot.rotation.x = clampf(pivot.rotation.x - event.relative.y * 0.004 * sens, -1.0, 0.1)
