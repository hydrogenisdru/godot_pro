extends RefCounted

const PX := 2.0
const DEFAULT_SPARK_COLOR := Color("#fff0ad")
const PARRY_SPARK_TIME := 0.19

class HitEffect:
	var actor: CharacterBody2D
	var contact: Vector2
	var number_origin: Vector2
	var direction: float
	var damage: int
	var accent := Color.TRANSPARENT
	var heavy := false
	var parry := false
	var age := 0.0
	var lifetime := 0.0
	var particles := PackedVector2Array()

class SlashEffect:
	var attacker: CharacterBody2D
	var origin: Vector2
	var facing: float
	var reach: float
	var heavy: bool
	var color: Color
	var style := &"slash"
	var age := 0.0

var settings: Dictionary
var enabled: Dictionary
var hits: Array[HitEffect] = []
var slashes: Array[SlashEffect] = []
var shake_age := INF
var shake_direction := 1.0

func _init(values: Dictionary, switches: Dictionary) -> void:
	settings = values
	enabled = switches

func clear() -> void:
	hits.clear()
	slashes.clear()
	shake_age = INF

func step(delta: float) -> void:
	shake_age += delta
	for index in range(hits.size() - 1, -1, -1):
		var hit := hits[index]
		hit.age += delta
		if hit.age >= hit.lifetime:
			hits.remove_at(index)
	for index in range(slashes.size() - 1, -1, -1):
		var slash := slashes[index]
		slash.age += delta
		if slash.age >= settings.slash_time:
			slashes.remove_at(index)

func add_hit(actor: CharacterBody2D, bounds: Rect2, contact: Vector2, direction: float, damage: int, accent := Color.TRANSPARENT, heavy := false) -> void:
	if enabled.shake:
		shake_age = 0.0
		shake_direction = direction
	var hit := HitEffect.new()
	hit.actor = actor
	hit.contact = contact
	hit.number_origin = Vector2(bounds.get_center().x, bounds.position.y - 10.0)
	hit.direction = direction
	hit.damage = damage
	hit.accent = accent
	hit.heavy = heavy
	for duration in [["flash", "flash_time"], ["spark", "spark_time"], ["particles", "particle_time"], ["damage_number", "number_time"]]:
		if enabled[duration[0]]:
			hit.lifetime = maxf(hit.lifetime, settings[duration[1]])
	if hit.lifetime <= 0.0:
		return
	if enabled.particles:
		var count := int(settings.particle_count)
		var spread := deg_to_rad(settings.particle_spread)
		for index in count:
			var angle := lerpf(-spread * 0.5, spread * 0.5, (float(index) + 0.5) / count) - 0.2
			var speed: float = settings.particle_speed * (0.65 + float((index * 7) % 11) * 0.07)
			hit.particles.append(Vector2(cos(angle) * direction, sin(angle)) * speed)
	hits.append(hit)

func add_parry(contact: Vector2, direction: float) -> void:
	if not enabled.spark:
		return
	var spark := HitEffect.new()
	spark.parry = true
	spark.contact = contact
	spark.direction = direction
	spark.lifetime = PARRY_SPARK_TIME
	hits.append(spark)

func add_slash(attacker: CharacterBody2D, facing: float, reach: float, heavy: bool, color: Color, style := &"slash", y_offset := -34.0) -> void:
	if not enabled.slash:
		return
	var slash := SlashEffect.new()
	slash.attacker = attacker
	slash.style = style
	if style in [&"punch", &"punch_left", &"punch_right", &"punch_finisher"]:
		slash.origin = attacker.position + Vector2(facing * 14.0, y_offset)
	elif style == &"kunai_cast":
		slash.origin = attacker.position + Vector2(facing * 18.0, y_offset)
	else:
		slash.origin = attacker.position - Vector2(0.0, 30.0)
	slash.facing = facing
	slash.reach = reach
	slash.heavy = heavy
	slash.color = color
	slashes.append(slash)

func cancel_slash(attacker: CharacterBody2D) -> void:
	for index in range(slashes.size() - 1, -1, -1):
		if slashes[index].attacker == attacker:
			slashes.remove_at(index)

func flash_amount(actor: CharacterBody2D) -> float:
	if not enabled.flash:
		return 0.0
	for index in range(hits.size() - 1, -1, -1):
		var hit := hits[index]
		if hit.actor == actor:
			return settings.flash_strength * maxf(0.0, 1.0 - hit.age / settings.flash_time)
	return 0.0

func shake_offset() -> Vector2:
	if not enabled.shake or shake_age >= settings.shake_time:
		return Vector2.ZERO
	var phase := TAU * shake_age * float(settings.shake_frequency)
	var envelope := pow(1.0 - shake_age / float(settings.shake_time), 2.0)
	return Vector2(cos(phase) * shake_direction, sin(phase * 0.72) * 0.45) * float(settings.shake_strength) * envelope

func draw_effects(canvas: Node2D, font: Font) -> void:
	for slash in slashes:
		if slash.style in [&"punch", &"punch_left", &"punch_right", &"punch_finisher"]:
			draw_punch(canvas, slash)
		elif slash.style == &"kunai_cast":
			draw_kunai_cast(canvas, slash)
		else:
			draw_slash(canvas, slash)
	for hit in hits:
		if hit.parry:
			if enabled.spark:
				draw_parry_spark(canvas, hit)
			continue
		if enabled.particles and hit.age < settings.particle_time:
			draw_particles(canvas, hit)
		if enabled.spark and hit.age < settings.spark_time:
			draw_spark(canvas, hit)
		if enabled.damage_number and hit.age < settings.number_time:
			draw_number(canvas, font, hit)

func draw_parry_spark(canvas: Node2D, spark: HitEffect) -> void:
	var progress := spark.age / spark.lifetime
	var opacity := 1.0 - progress
	var gold := Color("#ffc75b")
	var pale := Color("#fff5d6")
	var radius := lerpf(6.0, 29.0, ease(progress, 0.43))
	draw_px_mach_ring(canvas, spark.contact, radius, radius * 0.84, spark.direction, progress, gold, pale, opacity)
	for angle in [-0.9, -0.35, 0.35, 0.9]:
		var ray := Vector2(cos(angle) * spark.direction, sin(angle))
		var tip := spark.contact + ray * radius * 1.3
		draw_px_rect(canvas, tip.x, tip.y, PX * 2.0, PX, Color(pale, opacity))
	if progress < 0.4:
		var at := spark.contact
		draw_px_rect(canvas, at.x - 6.0, at.y - PX, 12.0, PX * 2.0, Color(pale, opacity))
		draw_px_rect(canvas, at.x - PX, at.y - 6.0, PX * 2.0, 12.0, Color(Color.WHITE, opacity))

func snap_px(value: float) -> float:
	return roundf(value / PX) * PX

func draw_px_rect(canvas: Node2D, x: float, y: float, w: float, h: float, color: Color) -> void:
	var sw := maxf(PX, snap_px(w)) if w > 0.0 else 0.0
	var sh := maxf(PX, snap_px(h)) if h > 0.0 else 0.0
	if sw <= 0.0 or sh <= 0.0:
		return
	canvas.draw_rect(Rect2(snap_px(x), snap_px(y), sw, sh), color)

func draw_px_span(canvas: Node2D, x_a: float, x_b: float, y: float, color: Color, height := PX) -> void:
	var left := snap_px(minf(x_a, x_b))
	var right := snap_px(maxf(x_a, x_b))
	var span := maxf(PX, right - left)
	draw_px_rect(canvas, left, y, span, height, color)

func draw_px_mach_ring(canvas: Node2D, center: Vector2, rx: float, ry: float, facing: float, progress: float, outer_color: Color, inner_color: Color, alpha: float) -> void:
	if alpha <= 0.01 or rx <= 0.5 or ry <= 0.5:
		return
	var steps := 28
	var fade_step := int(progress * 10.0)
	for i in steps:
		if progress > 0.52:
			var bucket := (i * 7 + fade_step) % 5
			if bucket == 0 or (progress > 0.76 and bucket <= 2):
				continue
		var angle := float(i) * TAU / float(steps)
		var cos_a := cos(angle)
		var sin_a := sin(angle)
		var px := center.x + cos_a * rx
		var py := center.y + sin_a * ry
		draw_px_rect(canvas, px - PX * 0.5, py - PX * 0.5, PX, PX, Color(outer_color, alpha * 0.72))
		if cos_a * facing >= -0.15:
			var hx := center.x + cos_a * maxf(PX, rx - PX * 0.6) + facing * PX * 0.5
			var hy := center.y + sin_a * maxf(PX, ry - PX * 0.6)
			draw_px_rect(canvas, hx - PX * 0.5, hy - PX * 0.5, PX, PX, Color(inner_color, alpha))

func draw_punch(canvas: Node2D, slash: SlashEffect) -> void:
	var duration := maxf(0.001, float(settings.slash_time))
	var progress := clampf(slash.age / duration, 0.0, 1.0)
	var opacity := float(settings.slash_opacity) * (1.0 - pow(progress, 1.75))
	if opacity <= 0.01:
		return
	var facing := slash.facing
	var origin := Vector2(snap_px(slash.origin.x), snap_px(slash.origin.y))
	var is_left := slash.style == &"punch_left"
	var is_right := slash.style == &"punch_right"
	var is_finisher := slash.heavy or slash.style == &"punch_finisher"
	var total_len := maxf(26.0, slash.reach * float(settings.slash_length) - 12.0)
	var width_mult := 1.75 if is_finisher else (1.20 if is_right else (0.90 if is_left else 1.15))
	var half_h := maxf(4.0, float(settings.slash_width) * width_mult)

	var col_deep := Color("#127a90")
	var col_mid := slash.color.lerp(Color("#2ce8d8"), 0.5)
	var col_bright := slash.color.lerp(Color("#d8ffff") if is_finisher else Color("#bdfcff"), 0.72 if is_finisher else 0.68)
	var col_white := Color("#ffffff") if is_finisher else Color("#f5ffff")
	var col_finisher_gold := Color("#fff3c4")

	# Layer 1: Punch Spear Cone (拳锋气锥)
	var tip_ratio := 1.0 - pow(1.0 - minf(progress / 0.32, 1.0), 3.0)
	var tail_base := clampf((progress - 0.24) / 0.76, 0.0, 0.94)
	var row_count := maxi(2, int(roundf(half_h / PX)))
	for row in range(-row_count, row_count + 1):
		var ny := absf(float(row)) / float(row_count)
		var row_tip := total_len * tip_ratio * (1.0 - pow(ny, 1.55) * 0.56)
		var row_hash := float((absi(row) * 7 + (3 if row > 0 else 1)) % 5) / 5.0
		var row_tail := lerpf(-4.0 - (1.0 - ny) * 4.0, row_tip * 0.95, clampf(tail_base + ny * 0.28 + row_hash * 0.14 * progress, 0.0, 1.0))
		if row_tip - row_tail < PX:
			continue
		var layer_color := col_bright
		var layer_alpha := opacity
		if ny > 0.72:
			layer_color = col_deep
			layer_alpha *= 0.78
		elif ny > 0.36:
			layer_color = col_mid
			layer_alpha *= 0.90
		var row_y := origin.y + float(row) * PX
		if progress > 0.42 and ny > 0.35:
			var front_start := lerpf(row_tail, row_tip, 0.45)
			if row_tip - front_start >= PX:
				draw_px_span(canvas, origin.x + facing * front_start, origin.x + facing * row_tip, row_y, Color(layer_color, layer_alpha))
			var back_end := lerpf(row_tail, row_tip, 0.24)
			if back_end - row_tail >= PX:
				draw_px_span(canvas, origin.x + facing * row_tail, origin.x + facing * back_end, row_y, Color(layer_color, layer_alpha * 0.85))
		else:
			draw_px_span(canvas, origin.x + facing * row_tail, origin.x + facing * row_tip, row_y, Color(layer_color, layer_alpha))
		if ny <= 0.35 and progress < 0.62:
			var core_start := lerpf(row_tail, row_tip, 0.35)
			if row_tip - core_start >= PX:
				var core_alpha := opacity * (1.0 - progress / 0.62)
				var core_col := col_finisher_gold if (is_finisher and row == 0 and progress < 0.28) else col_white
				draw_px_span(canvas, origin.x + facing * core_start, origin.x + facing * row_tip, row_y, Color(core_col, core_alpha))

	# Layer 2: Mach Shockwave Ring(s) (破空音爆环)
	var ring1_x := origin.x + facing * lerpf(total_len * 0.14, total_len * 0.34, progress)
	var ring1_rx := lerpf(3.0, 6.5 if is_finisher else 4.5, progress)
	var ring1_ry := lerpf(half_h * 0.85, half_h * 2.0, ease(progress, 0.45))
	draw_px_mach_ring(canvas, Vector2(ring1_x, origin.y), ring1_rx, ring1_ry, facing, progress, col_mid, col_white if progress < 0.45 else col_bright, opacity)
	if is_finisher:
		var ring2_x := origin.x + facing * lerpf(total_len * 0.48, total_len * 0.74, progress)
		var ring2_rx := lerpf(3.5, 7.5, progress)
		var ring2_ry := lerpf(half_h * 0.65, half_h * 2.45, ease(progress, 0.38))
		draw_px_mach_ring(canvas, Vector2(ring2_x, origin.y), ring2_rx, ring2_ry, facing, progress, col_bright, col_finisher_gold if progress < 0.32 else col_white, opacity * 0.92)

	# Layer 3: Parallel Pixel Speed Streaks & Detached Chi Motes (拳风速度线 + 飞散气点)
	var streak_pairs := 3 if is_finisher else (1 if is_left else 2)
	var streak_len := lerpf(24.0 if is_finisher else (14.0 if is_left else 18.0), 6.0, progress)
	for pair in streak_pairs:
		var tier := float(pair)
		for side: float in [-1.0, 1.0]:
			var y_off: float = side * (half_h * (0.75 + tier * 0.42))
			var lead := lerpf(0.15, 1.08, clampf(progress * 1.12 + tier * 0.08, 0.0, 1.0)) * total_len
			var tail := lead - streak_len
			var streak_color := col_white if (pair + (0 if side < 0.0 else 1)) % 2 == 0 else col_bright
			draw_px_span(canvas, origin.x + facing * tail, origin.x + facing * lead, origin.y + y_off, Color(streak_color, opacity * 0.90))
	if progress > 0.20:
		var mote_t := (progress - 0.20) / 0.80
		var mote_count := 7 if is_finisher else 5
		for idx in mote_count:
			var sign_y := -1.0 if idx % 2 == 0 else 1.0
			var spread_y := sign_y * (half_h * (0.45 + float(idx) * 0.22) + mote_t * 6.0)
			var advance := total_len * (0.76 + float((idx * 3) % 5) * 0.07) + mote_t * 8.0
			var mote_color := col_white if idx % 2 == 0 else col_bright
			draw_px_rect(canvas, origin.x + facing * advance - PX * 0.5, origin.y + spread_y - PX * 0.5, PX, PX, Color(mote_color, opacity * (1.0 - mote_t * 0.55)))

func draw_kunai_cast(canvas: Node2D, slash: SlashEffect) -> void:
	var duration := minf(0.065, maxf(0.02, float(settings.slash_time) * 0.65))
	var p := clampf(slash.age / duration, 0.0, 1.0)
	if p >= 1.0:
		return
	var opacity := float(settings.slash_opacity) * (1.0 - p * p)
	if opacity <= 0.01:
		return
	var facing := slash.facing
	var origin := Vector2(snap_px(slash.origin.x), snap_px(slash.origin.y))
	var col_core := Color("#ffffff")
	var col_cyan := slash.color.lerp(Color("#bdfcff"), 0.60)
	var col_silver := Color("#a9c6d6")

	# Thin 2px horizontal needle shooting forward 28 px
	var needle_lead := lerpf(10.0, 28.0, p)
	var needle_tail := lerpf(-2.0, 14.0, p)
	draw_px_span(canvas, origin.x + facing * needle_tail, origin.x + facing * needle_lead, origin.y, Color(col_cyan, opacity))
	draw_px_span(canvas, origin.x + facing * lerpf(needle_tail, needle_lead, 0.35), origin.x + facing * needle_lead, origin.y, Color(col_core, opacity))

	# Crisp vertical release glint cross
	if p < 0.5:
		var cross_h := lerpf(16.0, 8.0, p * 2.0)
		draw_px_rect(canvas, origin.x - PX * 0.5, origin.y - cross_h * 0.5, PX, cross_h, Color(col_core, opacity * (1.0 - p)))

	# 2 ultra-thin trailing silver-cyan speed dashes
	var dash_lead := lerpf(6.0, 22.0, p)
	var dash_tail := dash_lead - lerpf(10.0, 4.0, p)
	for side: float in [-1.0, 1.0]:
		draw_px_span(canvas, origin.x + facing * dash_tail, origin.x + facing * dash_lead, origin.y + side * 4.0, Color(col_silver, opacity * 0.78))

func draw_particles(canvas: Node2D, hit: HitEffect) -> void:
	var duration := maxf(0.001, float(settings.particle_time))
	var progress := clampf(hit.age / duration, 0.0, 1.0)
	var fade := 1.0 - progress
	var use_accent := hit.accent.a > 0.0
	for index in hit.particles.size():
		var point := hit.contact + hit.particles[index] * hit.age + Vector2(0, 260.0 * hit.age * hit.age)
		var color: Color
		if use_accent:
			var bucket := index % 3
			color = Color("#f5ffff") if bucket == 0 else (Color("#9ef8ff") if bucket == 1 else Color("#34dcc8"))
		else:
			color = Color("#ffb969") if index % 3 == 0 else Color("#f88b75")
		var w := (6.0 if hit.heavy else 4.0) if progress < 0.5 else PX
		var h := PX
		draw_px_rect(canvas, point.x - w * 0.5, point.y - h * 0.5, w, h, Color(color, fade * 0.92))

func draw_spark(canvas: Node2D, hit: HitEffect) -> void:
	var duration := maxf(0.001, float(settings.spark_time))
	var p := clampf(hit.age / duration, 0.0, 1.0)
	var fade := 1.0 - p
	var strength := float(settings.spark_strength) * fade
	if strength <= 0.01:
		return
	var custom_spark := Color(settings.spark_color)
	var use_accent := hit.accent.a > 0.0 and custom_spark.is_equal_approx(DEFAULT_SPARK_COLOR)
	var tint := hit.accent.lerp(Color("#9ef8ff"), 0.55) if use_accent else custom_spark
	var rim := hit.accent if use_accent else custom_spark.lerp(Color.WHITE, 0.2)
	var size := float(settings.spark_size) * (0.8 + p * 0.45) * (1.35 if hit.heavy else 1.0)

	# 1. Directional pixel impact ring
	draw_px_mach_ring(canvas, hit.contact, size * (0.20 + p * 0.28), size * (0.45 + p * 0.75), hit.direction, p, rim, tint, strength)

	# 2. Crisp pixel cross-flash
	if p < 0.45:
		draw_px_rect(canvas, hit.contact.x - PX, hit.contact.y - PX, PX * 2.0, PX * 2.0, Color(Color.WHITE, strength))
		draw_px_rect(canvas, hit.contact.x - PX * 2.0, hit.contact.y - PX * 0.5, PX * 4.0, PX, Color(Color.WHITE, strength))
		draw_px_rect(canvas, hit.contact.x - PX * 0.5, hit.contact.y - PX * 2.0, PX, PX * 4.0, Color(Color.WHITE, strength))
	if hit.heavy and p < 0.60:
		draw_px_span(canvas, hit.contact.x - hit.direction * size * 0.35, hit.contact.x + hit.direction * size * 1.65, hit.contact.y - PX * 0.5, Color(Color.WHITE, strength))
	draw_px_span(canvas, hit.contact.x - hit.direction * size * 0.45, hit.contact.x + hit.direction * size * 1.15, hit.contact.y - PX * 0.5, Color(tint, strength))
	draw_px_rect(canvas, hit.contact.x - PX * 0.5, hit.contact.y - size * 0.85, PX, size * 1.70, Color(tint, strength))

	# 3. 4 stepped directional pixel rays fanning forward in hit.direction
	for angle_deg: float in [-35.0, 35.0, -14.0, 14.0]:
		var rad := deg_to_rad(angle_deg)
		var ray := Vector2(cos(rad) * hit.direction, sin(rad))
		var steps := 4
		for s in range(1, steps + 1):
			var dist := lerpf(4.0, size * (0.95 + p * 0.35), float(s) / float(steps))
			var pt := hit.contact + ray * dist
			var ray_color := Color.WHITE if (s == 1 and p < 0.4) else (tint if s <= 2 else rim)
			draw_px_rect(canvas, pt.x - PX * 0.5, pt.y - PX * 0.5, PX, PX, Color(ray_color, strength * (1.0 - float(s - 1) * 0.14)))

func draw_number(canvas: Node2D, font: Font, hit: HitEffect) -> void:
	var progress := hit.age / float(settings.number_time)
	var opacity := 1.0 - smoothstep(0.40, 1.0, progress)
	var size_px := int(settings.number_size)
	var caption := "-%d" % hit.damage
	var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var baseline := hit.number_origin + Vector2(hit.direction * 10.0 * progress - width * 0.5, -settings.number_rise * ease(progress, 0.55))
	var tint := Color("#ffe5b1")
	canvas.draw_string_outline(font, baseline, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 4, Color(Color("#111923"), opacity))
	canvas.draw_string(font, baseline, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(tint, opacity))

func draw_slash(canvas: Node2D, slash: SlashEffect) -> void:
	var progress := slash.age / float(settings.slash_time)
	var opacity: float = settings.slash_opacity * (1.0 - progress)
	var width: float = settings.slash_width * (1.5 if slash.heavy else 1.0)
	var extent := 0.80 if slash.heavy else 0.62
	var arc := PackedVector2Array()
	for index in 19:
		var ratio := float(index) / 18.0
		var angle := lerpf(-extent + progress * 0.32, extent, ratio)
		var reach_factor := lerpf(0.30, 1.0, sin(PI * ratio))
		var x: float = reach_factor * slash.reach * settings.slash_length * slash.facing
		var y := sin(angle) * (33.0 if slash.heavy else 28.0)
		arc.append(slash.origin + Vector2(x, y))
	canvas.draw_polyline(arc, Color(slash.color, opacity * 0.38), width + 4.0, true)
	canvas.draw_polyline(arc, Color(slash.color.lerp(Color.WHITE, 0.62), opacity), width, true)
