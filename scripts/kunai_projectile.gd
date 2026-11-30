extends RefCounted

var origin := Vector2.ZERO
var position := Vector2.ZERO
var prev_position := Vector2.ZERO
var facing := 1.0
var speed := 780.0
var max_range := 210.0
var damage := 1
var interrupts := false
var stop_scale := 0.48
var kb_scale := 0.28
var hit_sound := "kunai_hit"
var age := 0.0
var traveled := 0.0
var alive := true

func _init(start: Vector2, dir: float, spd: float, reach: float, dmg: int, ext_hitstun: bool, stop_s: float, kb_s: float, sound: String) -> void:
	origin = start
	position = start
	prev_position = start
	facing = 1.0 if dir >= 0.0 else -1.0
	speed = spd
	max_range = reach
	damage = dmg
	interrupts = ext_hitstun
	stop_scale = stop_s
	kb_scale = kb_s
	hit_sound = sound

func step(delta: float, min_x: float, max_x: float) -> void:
	if not alive:
		return
	prev_position = position
	age += delta
	var dist := speed * delta
	position.x += facing * dist
	traveled += dist
	if traveled >= max_range:
		position.x = origin.x + facing * max_range
		traveled = max_range
		alive = false
	if position.x < min_x:
		position.x = min_x
		alive = false
	elif position.x > max_x:
		position.x = max_x
		alive = false

func swept_rect() -> Rect2:
	var left := minf(prev_position.x, position.x) - 6.0
	var right := maxf(prev_position.x, position.x) + 8.0
	return Rect2(left, position.y - 5.0, right - left, 10.0)

func intersects_circle(center: Vector2, radius: float) -> bool:
	var seg_min_x := minf(prev_position.x, position.x)
	var seg_max_x := maxf(prev_position.x, position.x)
	var closest := Vector2(clampf(center.x, seg_min_x, seg_max_x), position.y)
	var limit := radius + 5.0
	return center.distance_squared_to(closest) <= limit * limit
