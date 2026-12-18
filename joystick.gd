extends Control

const RADIUS := 110.0
var value := Vector2.ZERO
var finger := -1
var origin := Vector2(190, 540)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and finger == -1 and event.position.x < size.x * 0.45 and event.position.y > size.y * 0.35:
			finger = event.index
			origin = event.position
		elif not event.pressed and event.index == finger:
			finger = -1
			value = Vector2.ZERO
		queue_redraw()
	elif event is InputEventScreenDrag and event.index == finger:
		value = ((event.position - origin) / RADIUS).limit_length(1.0)
		queue_redraw()

func _draw() -> void:
	draw_circle(origin, RADIUS, Color(1, 1, 1, 0.18))
	draw_circle(origin + value * RADIUS, 44, Color(1, 1, 1, 0.6))
