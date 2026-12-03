extends RefCounted

const SOCKETS := preload("res://assets/characters/red_ninja/slash_sockets.json")
const CLIP := preload("res://assets/characters/red_ninja/red_ninja_slash.tres")
const AIR_SOCKETS := preload("res://assets/characters/red_ninja/air_slash_sockets.json")
const AIR_CLIP := preload("res://assets/characters/red_ninja/red_ninja_air_attack.tres")
const TEXTURE := preload("res://assets/characters/red_ninja/katana.png")
const Tuning := preload("res://scripts/tuning.gd")
const ACTOR_SCALE := Tuning.HERO_SPRITE_SCALE
const GRIP := Vector2(7, 7)
const EDGE_START := Vector2(13, 7) - GRIP
const TIP := Vector2(62, 3) - GRIP

static func is_air(anim: StringName) -> bool:
	return AIR_SOCKETS.data.clips.has(String(anim))

static func has_animation(anim: StringName) -> bool:
	return CLIP.has_animation(anim) or is_air(anim)

static func clip_for(anim: StringName) -> SpriteFrames:
	return AIR_CLIP if is_air(anim) else CLIP

static func bounds(anim: StringName = &"slash_1") -> Rect2:
	var src: Dictionary = AIR_SOCKETS.data if is_air(anim) else SOCKETS.data
	var feet: Array = src.feet_px
	var cell: Array = src.cell_px
	return Rect2(-Vector2(feet[0], feet[1]) * ACTOR_SCALE, Vector2(cell[0], cell[1]) * ACTOR_SCALE)

static func socket(anim: StringName, frame: int) -> Dictionary:
	var src: Dictionary = AIR_SOCKETS.data if is_air(anim) else SOCKETS.data
	return src.clips[String(anim)][frame]

# Maps weapon pixels relative to the grip into right-facing actor space.
static func mount(pose: Dictionary, reach: float, anim: StringName = &"slash_1") -> Transform2D:
	var hand := bounds(anim).position + Vector2(pose.grip[0], pose.grip[1]) * ACTOR_SCALE
	var length_scale := float(pose.length_scale) * reach / float(Tuning.KATANA.reach)
	var scale_xy := Vector2(length_scale, 1.0) * ACTOR_SCALE
	var rotation := deg_to_rad(pose.angle_deg) - (TIP * scale_xy).angle()
	return Transform2D(rotation, scale_xy, 0, hand)

static func blade(player, frame: int, at: Vector2) -> PackedVector2Array:
	var anim: StringName = player.swing.anim
	var local := mount(socket(anim, frame), player.swing.reach, anim)
	var mirror := Vector2(player.facing, 1.0)
	return PackedVector2Array([at + (local * EDGE_START) * mirror, at + (local * TIP) * mirror])

# Include crossed keyframes even if tuning makes a slash faster than the physics tick.
static func sweeps(player, delta: float, previous_position: Vector2) -> Array[PackedVector2Array]:
	var anim: StringName = player.swing.anim
	var count := clip_for(anim).get_frame_count(anim)
	var current: int = player.attack_frame(count, player.age)
	var first: int = maxi(int(player.swing.contact_frame) - 1, player.attack_frame(count, player.age - delta))
	var previous := blade(player, first, previous_position)
	var polygons: Array[PackedVector2Array] = []
	for index in range(first, current + 1):
		var weight := float(index - first + 1) / float(current - first + 1)
		var next := blade(player, index, previous_position.lerp(player.position, weight))
		var points := PackedVector2Array()
		for segment in [previous, next]:
			var normal: Vector2 = (segment[1] - segment[0]).normalized().orthogonal() * 1.3
			points.append_array(PackedVector2Array([segment[0]+normal, segment[0]-normal, segment[1]+normal, segment[1]-normal]))
		var hull := Geometry2D.convex_hull(points)
		hull.resize(hull.size()-1) # convex_hull repeats its first vertex.
		polygons.append(hull)
		previous = next
	return polygons

static func contact(polygons: Array[PackedVector2Array], target: Rect2) -> Variant:
	var box := PackedVector2Array([target.position, Vector2(target.end.x, target.position.y), target.end, Vector2(target.position.x, target.end.y)])
	for poly in polygons:
		var overlap := Geometry2D.intersect_polygons(poly, box)
		if not overlap.is_empty():
			return overlap[0][0]
	return null

static func touches_ball(polygons: Array[PackedVector2Array], center: Vector2, radius: float) -> bool:
	for poly in polygons:
		if Geometry2D.is_point_in_polygon(center, poly):
			return true
		for i in poly.size():
			var nearest := Geometry2D.get_closest_point_to_segment(center, poly[i-1], poly[i])
			if center.distance_squared_to(nearest) <= radius * radius:
				return true
	return false
