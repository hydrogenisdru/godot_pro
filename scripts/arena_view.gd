extends Node2D

const Katana := preload("res://scripts/katana.gd")
const Player := preload("res://scripts/player.gd")
const ThrowBall = preload("res://scripts/throw_ball.gd")
const Tuning = preload("res://scripts/tuning.gd")
const HERO_IDLE := preload("res://assets/characters/red_ninja/red_ninja_video_idle.tres")
const HERO_RUN := preload("res://assets/characters/red_ninja/red_ninja_video_run.tres")
const HERO_ATTACK := preload("res://assets/characters/red_ninja/red_ninja_video_attack.tres")
const HERO_PUNCH_COMBO := preload("res://assets/characters/red_ninja/red_ninja_video_punch_combo.tres")
const HERO_THROW := preload("res://assets/characters/red_ninja/red_ninja_video_throw.tres")
const HERO_JUMP := preload("res://assets/characters/red_ninja/red_ninja_video_jump.tres")
const HERO_COUNTER := preload("res://assets/characters/red_ninja/red_ninja_video_counter.tres")
const HERO_ROLL := preload("res://assets/characters/red_ninja/red_ninja_video_roll.tres")
const HERO_AIR_ATTACK := preload("res://assets/characters/red_ninja/red_ninja_air_attack.tres")
const ENEMY_IDLE := preload("res://assets/characters/enemy_idle.png")
const IDLE_ORIGIN := Vector2(23, 56)
const IDLE_BOUNDS := Rect2(-IDLE_ORIGIN, Vector2(64, 64))
const HERO_SPRITE_SCALE := Tuning.HERO_SPRITE_SCALE
const HERO_IDLE_BOUNDS := Rect2(Vector2(-88, -96) * HERO_SPRITE_SCALE, Vector2(118, 98) * HERO_SPRITE_SCALE)
const HERO_RUN_BOUNDS := Rect2(Vector2(-85, -95) * HERO_SPRITE_SCALE, Vector2(121, 96) * HERO_SPRITE_SCALE)
const HERO_ATTACK_BOUNDS := Rect2(Vector2(-109, -94) * HERO_SPRITE_SCALE, Vector2(160, 95) * HERO_SPRITE_SCALE)
const HERO_COMBO_BOUNDS := Rect2(Vector2(-92, -95) * HERO_SPRITE_SCALE, Vector2(160, 98) * HERO_SPRITE_SCALE)
const HERO_THROW_BOUNDS := Rect2(Vector2(-84, -103) * HERO_SPRITE_SCALE, Vector2(140, 106) * HERO_SPRITE_SCALE)
const HERO_JUMP_BOUNDS := Rect2(Vector2(-90, -141) * HERO_SPRITE_SCALE, Vector2(132, 142) * HERO_SPRITE_SCALE)
const HERO_COUNTER_BOUNDS := Rect2(Vector2(-84, -94) * HERO_SPRITE_SCALE, Vector2(140, 96) * HERO_SPRITE_SCALE)
const HERO_ROLL_BOUNDS := Rect2(Vector2(-90, -96) * HERO_SPRITE_SCALE, Vector2(150, 98) * HERO_SPRITE_SCALE)
const HERO_AIR_ATTACK_BOUNDS := Rect2(Vector2(-111, -115) * HERO_SPRITE_SCALE, Vector2(172, 120) * HERO_SPRITE_SCALE)
# Opacity of each previous physics pose, from nearest to farthest.
const ROLL_TRAIL_OPACITIES := [0.52, 0.42, 0.33, 0.25, 0.17]
const MOVING_LANDING_SPEED := 60.0
const MOVING_LANDING_TIME := 0.05
const HERO_RUN_LOOP_DISTANCE := 106.69
const ARENA_ZOOM := 1.0
const ARENA_FRAME := Rect2(28, 151, 868, 445)
const ARENA_WINDOW := Rect2(29, 208, 866, 387)
const GROUND_LINE := 555.0
const INK := Color("#e1edf4")
const MUTED := Color("#8fa8b8")
const TEAL := Color("#69e0c3")
const GOLD := Color("#ffcf79")
const RED := Color("#ff816b")
const BLUE := Color("#89c7fd")
const PLAYER_BODY := Vector2(28, 48)
const ENEMY_BODY := Vector2(34, 52)
const PHASE_NAMES := {"windup": "前摇", "active": "有效段", "recovery": "后摇", "chase": "追击", "stagger": "受击硬直", "dead": "倒下"}
const PLAYER_NAMES := {"ready": "可行动", "roll": "翻滚", "hurt": "受击硬直", "dead": "倒下"}
const COUNTER_NAMES := {
	&"counter_windup": "迎击起手", &"counter_active": "招架有效",
	&"counter_recovery": "迎击后摇", &"counter_success": "J 强化反击",
}
const OBJECTIVES := [
	"对比 A/B 方案的起步、松键滑行、反向制动、空中惯性和翻滚余速。",
	"观察抬手与提示音。试着走出范围、翻滚穿过或等待后摇再出手。",
	"同场地、同敌人。分别用不同武器，比较出手时机、命中距离和受击。",
]

var lab
var font: Font
var hero_idle_flash: Array[Texture2D]
var hero_run_flash: Array[Texture2D]
var hero_attack_flash: Array[Texture2D]
var hero_punch_combo_flash: Dictionary[StringName, Array]
var hero_throw_flash: Array[Texture2D]
var hero_jump_flash: Dictionary[StringName, Array]
var hero_counter_flash: Dictionary[StringName, Array]
var hero_slash_flash: Dictionary[StringName, Array]
var hero_roll_flash: Dictionary[StringName, Array]
var hero_air_attack_flash: Dictionary[StringName, Array]
var roll_trail: Array[Dictionary] = []
var enemy_flash: Texture2D
var world := Node2D.new()
var idle_time := 0.0
var idle_frame := 0
var run_phase := 0.0
var run_frame := -1
var fall_loop_time := 0.0

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	font = preload("res://scripts/lab_font.gd").create()
	hero_idle_flash = make_flash_frames(HERO_IDLE, &"idle")
	hero_run_flash = make_flash_frames(HERO_RUN, &"run")
	hero_attack_flash = make_flash_frames(HERO_ATTACK, &"attack")
	hero_punch_combo_flash = make_flash_animations(HERO_PUNCH_COMBO)
	hero_throw_flash = make_flash_frames(HERO_THROW, &"throw")
	hero_jump_flash = make_flash_animations(HERO_JUMP)
	hero_counter_flash = make_flash_animations(HERO_COUNTER)
	hero_roll_flash = make_flash_animations(HERO_ROLL)
	hero_slash_flash = make_flash_animations(Katana.CLIP)
	hero_air_attack_flash = make_flash_animations(HERO_AIR_ATTACK)
	enemy_flash = make_flash_texture(ENEMY_IDLE)
	var frame := Panel.new()
	frame.position = ARENA_FRAME.position
	frame.size = ARENA_FRAME.size
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.show_behind_parent = true
	frame.add_theme_stylebox_override("panel", panel_style("#101c29", "#31495a", 10))
	add_child(frame)

	var arena_window := ColorRect.new()
	arena_window.position = ARENA_WINDOW.position - ARENA_FRAME.position
	arena_window.size = ARENA_WINDOW.size
	arena_window.color = Color("#101b28")
	arena_window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena_window.clip_contents = true
	frame.add_child(arena_window)
	world.scale = Vector2.ONE * ARENA_ZOOM
	world.draw.connect(draw_arena)
	arena_window.add_child(world)

func make_flash_texture(texture: Texture2D) -> Texture2D:
	var pixels := texture.get_image()
	for y in pixels.get_height():
		for x in pixels.get_width():
			pixels.set_pixel(x, y, Color(Color.WHITE, pixels.get_pixel(x, y).a))
	return ImageTexture.create_from_image(pixels)

func make_flash_frames(clip: SpriteFrames, animation: StringName, flash_atlas: Texture2D = null) -> Array[Texture2D]:
	if flash_atlas == null:
		var first_frame: AtlasTexture = clip.get_frame_texture(animation, 0)
		flash_atlas = make_flash_texture(first_frame.atlas)
	var textures: Array[Texture2D] = []
	for frame_index in clip.get_frame_count(animation):
		var frame: AtlasTexture = clip.get_frame_texture(animation, frame_index)
		var flash := frame.duplicate() as AtlasTexture
		flash.atlas = flash_atlas
		textures.append(flash)
	return textures

# Each of these SpriteFrames resources packs its clips onto a single atlas.
func make_flash_animations(clip: SpriteFrames) -> Dictionary[StringName, Array]:
	var names := clip.get_animation_names()
	var first: AtlasTexture = clip.get_frame_texture(names[0], 0)
	var flash_atlas := make_flash_texture(first.atlas)
	var animations: Dictionary[StringName, Array] = {}
	for animation in names:
		animations[StringName(animation)] = make_flash_frames(clip, animation, flash_atlas)
	return animations

func _physics_process(_delta: float) -> void:
	var player = lab.player
	if not player.invulnerable():
		roll_trail.clear()
		return
	# Record actual post-collision positions. Hit-stop and pause hold the same samples.
	if not roll_trail.is_empty() and roll_trail.back().age == player.age:
		return
	roll_trail.append({"age": player.age, "at": player.position, "frame": current_roll_frame(player, &"roll_active")})
	if roll_trail.size() > ROLL_TRAIL_OPACITIES.size() + 1:
		roll_trail.pop_front()

func _process(delta: float) -> void:
	if lab == null or lab.player == null:
		return
	update_hero_animation(delta)
	var at: Vector2 = lab.player.position
	var half_width := ARENA_WINDOW.size.x / (2.0 * ARENA_ZOOM)
	var focus_x := at.x
	if lab.mode > 0:
		var opponent_offset: float = lab.enemy.position.x - at.x
		focus_x += clampf(opponent_offset * 0.5, -half_width * 0.5, half_width * 0.5)
	var center_x := clampf(focus_x, lab.FLOOR_RECT.position.x + half_width, lab.FLOOR_RECT.end.x - half_width)
	var ground_top: float = lab.FLOOR - (GROUND_LINE - ARENA_WINDOW.position.y) / ARENA_ZOOM
	var top := minf(ground_top, at.y - 88.0)
	world.position = (Vector2(ARENA_WINDOW.size.x * 0.5, 0) - Vector2(center_x, top) * ARENA_ZOOM).round()
	world.queue_redraw()
	queue_redraw()

func update_hero_animation(delta: float) -> void:
	var player = lab.player
	if lab.paused or lab.panel.note.has_focus() or lab.freeze > 0.0:
		return
	fall_loop_time = fposmod(fall_loop_time + delta, 100.0)
	var grounded_ready: bool = player.state == &"ready" and player.is_on_floor()
	var speed: float = player.velocity.x
	if grounded_ready and speed * player.facing > 1.0:
		var run_count := HERO_RUN.get_frame_count(&"run")
		if run_frame >= 0:
			run_phase = fposmod(run_phase + absf(speed) * delta / HERO_RUN_LOOP_DISTANCE, 1.0)
		run_frame = mini(floori(run_phase * run_count), run_count - 1)
	else:
		run_phase = 0.0
		run_frame = -1
	if not grounded_ready or absf(speed) > 1.0:
		idle_time = 0.0
		idle_frame = 0
		return
	var count := HERO_IDLE.get_frame_count(&"idle")
	var frame_seconds := HERO_IDLE.get_frame_duration(&"idle", 0) / HERO_IDLE.get_animation_speed(&"idle")
	idle_time = fposmod(idle_time + delta, count * frame_seconds)
	idle_frame = mini(floori(idle_time / frame_seconds), count - 1)

func current_attack_frame(player) -> int:
	if player.state != &"attack":
		return -1
	var anim: StringName = player.swing.get("anim", &"attack")
	var clip := HERO_ATTACK
	if Katana.has_animation(anim):
		clip = Katana.clip_for(anim)
	elif HERO_AIR_ATTACK.has_animation(anim):
		clip = HERO_AIR_ATTACK
	elif HERO_PUNCH_COMBO.has_animation(anim):
		clip = HERO_PUNCH_COMBO
	elif anim == &"throw":
		clip = HERO_THROW
	var clip_anim := &"attack" if clip == HERO_ATTACK else anim
	return player.attack_frame(clip.get_frame_count(clip_anim), player.age)

func current_roll_animation(player) -> StringName:
	if player.invulnerable():
		return &"roll_active"
	return &"roll_entry" if player.age < player.movement.iframe_start else &"roll_recovery"

func current_roll_frame(player, animation: StringName) -> int:
	var duration: float = player.movement.roll_time
	var start := clampf(player.movement.iframe_start, 0.0, duration)
	var end := clampf(player.movement.iframe_end, start, duration)
	var count := HERO_ROLL.get_frame_count(animation)
	match animation:
		&"roll_entry":
			return Player.segment_frame(player.age, start, 0, count)
		&"roll_active":
			return Player.segment_frame(player.age - start, end - start, 0, count)
	return Player.segment_frame(player.age - end, duration - end, 0, count)

func current_counter_frame(player, animation: StringName) -> int:
	var elapsed: float = player.age
	var duration: float = player.counter.recovery
	match animation:
		&"counter_windup":
			duration = player.counter.windup
		&"counter_active":
			elapsed -= float(player.counter.windup)
			duration = player.counter.active
		&"counter_recovery":
			if player.state != &"counter_success":
				elapsed -= float(player.counter.windup) + float(player.counter.active)
	return Player.segment_frame(elapsed, duration, 0, HERO_COUNTER.get_frame_count(animation))

func current_jump_animation(player) -> StringName:
	if player.state != &"ready":
		return &""
	if player.is_on_floor():
		var landing_duration := jump_clip_seconds(&"land")
		if absf(player.velocity.x) > MOVING_LANDING_SPEED:
			landing_duration = minf(landing_duration, MOVING_LANDING_TIME)
		return &"land" if player.landing_age < landing_duration else &""
	if player.air_jump_used and not player.air_jump_interrupted and (player.velocity.y < 0.0 or player.jump_age < jump_clip_seconds(&"air_jump")):
		return &"air_jump"
	if player.velocity.y >= 0.0:
		var fall_animation := &"air_fall" if (player.air_jump_used and not player.air_jump_interrupted) else &"fall"
		var fall_elapsed: float = player.velocity.y / player.GRAVITY
		if fall_animation == &"air_fall":
			var time_after_roll: float = player.jump_age - jump_clip_seconds(&"air_jump")
			fall_elapsed = minf(fall_elapsed, maxf(0.0, time_after_roll))
		return &"fall_loop" if fall_elapsed >= jump_clip_seconds(fall_animation) else fall_animation
	return &"jump"

func current_jump_frame(player, animation: StringName) -> int:
	if animation == &"fall_loop":
		var loop_count := HERO_JUMP.get_frame_count(&"fall_loop")
		return posmod(floori(fall_loop_time / jump_frame_seconds(&"fall_loop")), loop_count)
	var elapsed: float = player.jump_age
	if animation == &"land":
		elapsed = player.landing_age
	elif animation == &"fall" or animation == &"air_fall":
		elapsed = player.velocity.y / player.GRAVITY
		if animation == &"air_fall":
			var time_after_roll: float = player.jump_age - jump_clip_seconds(&"air_jump")
			elapsed = minf(elapsed, maxf(0.0, time_after_roll))
	var last_frame := HERO_JUMP.get_frame_count(animation) - 1
	return last_frame if is_inf(elapsed) else clampi(floori(elapsed / jump_frame_seconds(animation) + 0.00001), 0, last_frame)

func jump_frame_seconds(animation: StringName) -> float:
	return HERO_JUMP.get_frame_duration(animation, 0) / HERO_JUMP.get_animation_speed(animation)

func jump_clip_seconds(animation: StringName) -> float:
	return jump_frame_seconds(animation) * HERO_JUMP.get_frame_count(animation)

func txt(at: Vector2, caption: String, size_px := 16, color := INK) -> void:
	draw_string(font, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)

func centered(at: Vector2, caption: String, size_px := 14, color := INK, canvas: CanvasItem = null) -> void:
	var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var target := self if canvas == null else canvas
	target.draw_string(font, at - Vector2(width * 0.5, 0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)

func plate(rect: Rect2, fill: String, outline: String, radius: int) -> void:
	draw_style_box(panel_style(fill, outline, radius), rect)

func panel_style(fill: String, outline: String, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(fill)
	box.border_color = Color(outline)
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	return box

func _draw() -> void:
	if lab == null or lab.player == null:
		return
	txt(Vector2(28, 53), "死亡细胞 · 战斗实验室", 32)
	txt(Vector2(29, 82), OBJECTIVES[lab.mode], 16, MUTED)
	draw_overlay()

func draw_arena() -> void:
	var offset := Vector2(lab.feedback.shake_offset())
	world.draw_set_transform(offset)
	for x in range(66, 890, 38):
		world.draw_line(Vector2(x, 198), Vector2(x, lab.FLOOR), Color("#182838"))
	for y in range(207, 555, 29):
		world.draw_line(Vector2(30, y), Vector2(896, y), Color("#182838"))
	var player = lab.player
	var enemy = lab.enemy
	world.draw_rect(lab.FLOOR_RECT, Color("#25394b"))
	world.draw_line(Vector2(31, 555), Vector2(895, 555), Color("#96b0b9"), 2.0)
	for x in range(52, 885, 38):
		var long_tick := (x - 52) % 114 == 0
		world.draw_line(Vector2(x, 556), Vector2(x, 572 if long_tick else 565), Color("#557285"), 1.0)
	if lab.mode == 0:
		world.draw_rect(lab.PLATFORM, Color("#405e70"))
		world.draw_line(lab.PLATFORM.position, lab.PLATFORM.position + Vector2(lab.PLATFORM.size.x, 0), BLUE, 2.0)
		centered(Vector2(501, 459), "实体平台 · 127 px", 12, MUTED, world)
	if lab.mode > 0:
		draw_enemy_range(enemy)
		draw_player_range(player)
		draw_blast()
		draw_actor(enemy.position, -enemy.facing, ENEMY_IDLE, enemy_flash, RED, lab.feedback.flash_amount(enemy), enemy.state == &"dead", offset)
		if enemy.state == &"windup":
			var shoulder: Vector2 = enemy.position + Vector2(enemy.facing * 12, -33)
			var fist := shoulder + Vector2(enemy.facing * 11, -23)
			world.draw_line(shoulder, fist, GOLD, 5.0)
			world.draw_circle(fist, 4.0, GOLD)
	var hero_sprite := HERO_IDLE.get_frame_texture(&"idle", idle_frame)
	var hero_flash := hero_idle_flash[idle_frame]
	var hero_bounds := HERO_IDLE_BOUNDS
	var sword_pose: Dictionary = {}
	var sword_anim: StringName = &"slash_1"
	var attack_frame := current_attack_frame(player)
	var jump_animation := current_jump_animation(player)
	var counter_animation: StringName = &"counter_recovery" if player.state == &"counter_success" else player.counter_phase()
	if player.state == &"roll":
		var animation := current_roll_animation(player)
		var index := current_roll_frame(player, animation)
		hero_sprite = HERO_ROLL.get_frame_texture(animation, index)
		hero_flash = hero_roll_flash[animation][index]
		hero_bounds = HERO_ROLL_BOUNDS
		if animation == &"roll_active":
			draw_roll_trail(player, hero_flash, offset)
	elif not counter_animation.is_empty():
		var index := current_counter_frame(player, counter_animation)
		hero_sprite = HERO_COUNTER.get_frame_texture(counter_animation, index)
		hero_flash = hero_counter_flash[counter_animation][index]
		hero_bounds = HERO_COUNTER_BOUNDS
	elif attack_frame >= 0:
		var attack_anim: StringName = player.swing.get("anim", &"attack")
		if Katana.has_animation(attack_anim):
			var is_air_katana := Katana.is_air(attack_anim)
			hero_sprite = Katana.clip_for(attack_anim).get_frame_texture(attack_anim, attack_frame)
			hero_flash = hero_air_attack_flash[attack_anim][attack_frame] if is_air_katana else hero_slash_flash[attack_anim][attack_frame]
			hero_bounds = Katana.bounds(attack_anim)
			sword_pose = Katana.socket(attack_anim, attack_frame)
			sword_anim = attack_anim
		elif HERO_AIR_ATTACK.has_animation(attack_anim):
			hero_sprite = HERO_AIR_ATTACK.get_frame_texture(attack_anim, attack_frame)
			hero_flash = hero_air_attack_flash[attack_anim][attack_frame]
			hero_bounds = HERO_AIR_ATTACK_BOUNDS
		elif attack_anim == &"throw":
			hero_sprite = HERO_THROW.get_frame_texture(&"throw", attack_frame)
			hero_flash = hero_throw_flash[attack_frame]
			hero_bounds = HERO_THROW_BOUNDS
		elif HERO_PUNCH_COMBO.has_animation(attack_anim):
			hero_sprite = HERO_PUNCH_COMBO.get_frame_texture(attack_anim, attack_frame)
			hero_flash = hero_punch_combo_flash[attack_anim][attack_frame]
			hero_bounds = HERO_COMBO_BOUNDS
		else:
			hero_sprite = HERO_ATTACK.get_frame_texture(&"attack", attack_frame)
			hero_flash = hero_attack_flash[attack_frame]
			hero_bounds = HERO_ATTACK_BOUNDS
	elif jump_animation != &"":
		var jump_frame := current_jump_frame(player, jump_animation)
		hero_sprite = HERO_JUMP.get_frame_texture(jump_animation, jump_frame)
		hero_flash = hero_jump_flash[jump_animation][jump_frame]
		hero_bounds = HERO_JUMP_BOUNDS
	elif run_frame >= 0:
		hero_sprite = HERO_RUN.get_frame_texture(&"run", run_frame)
		hero_flash = hero_run_flash[run_frame]
		hero_bounds = HERO_RUN_BOUNDS
	elif player.state == &"ready" and player.weapon.kind == "katana":
		sword_pose = Katana.socket(&"slash_1", 0)
	var sword_reach: float = player.swing.reach if attack_frame >= 0 else player.weapon.reach
	if not sword_pose.is_empty() and sword_pose.behind:
		draw_sword(player, sword_pose, sword_reach, offset, sword_anim)
	draw_actor(player.position, player.facing, hero_sprite, hero_flash, TEAL, lab.feedback.flash_amount(player), player.hp <= 0, offset, hero_bounds)
	if not sword_pose.is_empty() and not sword_pose.behind:
		draw_sword(player, sword_pose, sword_reach, offset, sword_anim)
		# Restore the original knuckles in front of the grip, including hit flash.
		var hand := Katana.mount(sword_pose, sword_reach, sword_anim).origin
		var patch := Rect2((hand - hero_bounds.position) / HERO_SPRITE_SCALE - Vector2(2, 2), Vector2(4, 4))
		patch.position = patch.position.round()
		var dest := Rect2(hero_bounds.position + patch.position * HERO_SPRITE_SCALE, patch.size * HERO_SPRITE_SCALE)
		world.draw_set_transform((Vector2(player.position) + offset).round(), 0, Vector2(player.facing, 1))
		world.draw_texture_rect_region(hero_sprite, dest, patch)
		var flash: float = lab.feedback.flash_amount(player)
		if flash > 0:
			world.draw_texture_rect_region(hero_flash, dest, patch, Color(Color.WHITE, flash))
		world.draw_set_transform(offset)
	if lab.ball != null:
		draw_ball(lab.ball)
	draw_kunais()
	if lab.options.boxes:
		world.draw_rect(lab.hurt_rect(player.position, PLAYER_BODY), Color(TEAL, 0.37), false)
		if lab.mode > 0 and enemy.hp > 0:
			world.draw_rect(lab.hurt_rect(enemy.position, ENEMY_BODY), Color(RED, 0.40), false)
	lab.feedback.draw_effects(world, font)
	world.draw_set_transform(Vector2.ZERO)

func draw_sword(player, pose: Dictionary, reach: float, offset: Vector2, anim: StringName = &"slash_1") -> void:
	var actor := Transform2D(0, Vector2(player.facing, 1), 0, (Vector2(player.position) + offset).round())
	world.draw_set_transform_matrix(actor * Katana.mount(pose, reach, anim))
	world.draw_texture(Katana.TEXTURE, -Katana.GRIP)
	world.draw_set_transform(offset)

func draw_ball(ball: ThrowBall) -> void:
	var color := RED if ball.targets_player else TEAL
	world.draw_circle(ball.position, ThrowBall.RADIUS + 3.0, Color("#0e1925"))
	world.draw_circle(ball.position, ThrowBall.RADIUS, Color(color, 0.45))
	world.draw_circle(ball.position, 4.0, GOLD)
	var fraction := clampf(ball.remaining / ball.fuse_time, 0.0, 1.0)
	world.draw_arc(ball.position, ThrowBall.RADIUS + 3.0, -PI / 2, -PI / 2 + TAU * fraction, 28, color, 2.2, true)

func draw_kunais() -> void:
	for k in lab.kunais:
		var px := roundf(k.position.x / 2.0) * 2.0
		var py := roundf(k.position.y / 2.0) * 2.0
		var d: float = k.facing
		var tail_len := minf(34.0, float(k.traveled) + 8.0)
		var tail_start_x := minf(px - d * tail_len, px - d * 6.0)
		var tail_end_x := maxf(px - d * tail_len, px - d * 6.0)
		world.draw_rect(Rect2(tail_start_x, py - 1.0, maxf(2.0, tail_end_x - tail_start_x), 2.0), Color("#2ce8d8", 0.72))
		var bright_len := tail_len * 0.55
		var bright_start_x := minf(px - d * bright_len, px - d * 4.0)
		var bright_end_x := maxf(px - d * bright_len, px - d * 4.0)
		world.draw_rect(Rect2(bright_start_x, py - 1.0, maxf(2.0, bright_end_x - bright_start_x), 2.0), Color("#bdfcff", 0.92))
		# Ring pommel (#8fa8b8)
		var ring_x := px - d * 12.0
		world.draw_rect(Rect2(ring_x - 2.0, py - 2.0, 4.0, 4.0), Color("#8fa8b8"))
		# Dark grip (#263442)
		var grip_x := minf(px - d * 8.0, px - d * 4.0)
		world.draw_rect(Rect2(grip_x, py - 1.0, 4.0, 2.0), Color("#263442"))
		# Diamond blade (#d8ebf4 + white top glint + cyan tip)
		var blade_left := minf(px - d * 4.0, px + d * 6.0)
		world.draw_rect(Rect2(blade_left, py - 2.0, 10.0, 4.0), Color("#d8ebf4"))
		world.draw_rect(Rect2(blade_left + 1.0, py - 2.0, 8.0, 2.0), Color.WHITE)
		world.draw_rect(Rect2(px + d * 6.0 - 1.0, py - 1.0, 2.0, 2.0), TEAL)

func draw_blast() -> void:
	if lab.blast_time <= 0.0:
		return
	var center: Vector2 = lab.blast_position
	var opacity: float = clampf(lab.blast_time / 0.28, 0.0, 1.0)
	var color := RED if lab.blast_targets_player else TEAL
	world.draw_circle(center, ThrowBall.BLAST_RADIUS, Color(color, opacity * 0.22))
	world.draw_arc(center, ThrowBall.BLAST_RADIUS, 0.0, TAU, 44, Color(color, opacity), 2.0, true)

func draw_enemy_range(enemy) -> void:
	if enemy.state == &"windup" or (enemy.state == &"active" and lab.options.boxes):
		draw_range(lab.hit_rect(enemy.position, enemy.facing, enemy.swing.reach), GOLD if enemy.state == &"windup" else RED, enemy.state == &"active")
	if enemy.hp <= 0:
		return
	var tag: String = PHASE_NAMES.get(str(enemy.state), "")
	var color := GOLD if enemy.state == &"windup" else (TEAL if enemy.state == &"recovery" else INK)
	centered(enemy.position - Vector2(0, 76), ("!  " if enemy.state == &"windup" else "") + tag, 15, color, world)
	var timer_key: String = str(enemy.state)
	if timer_key in ["windup", "active", "recovery", "stagger"]:
		var duration: float = enemy.hurt_time if timer_key == "stagger" else enemy.swing[timer_key]
		var progress := clampf(enemy.age / duration, 0.0, 1.0)
		world.draw_rect(Rect2(enemy.position - Vector2(25, 67), Vector2(50, 4)), Color("#364859"))
		world.draw_rect(Rect2(enemy.position - Vector2(25, 67), Vector2(progress * 50, 4)), color)

func draw_player_range(player) -> void:
	var phase: String = player.attack_phase()
	if phase == "active" and player.swing.get("kind") == "katana":
		for poly in lab.sword_sweeps:
			if lab.options.slash:
				world.draw_colored_polygon(poly, Color(0.73, 0.89, 1.0, 0.22 * float(lab.feedback_values.slash_opacity)))
			if lab.options.boxes:
				var outline: PackedVector2Array = poly.duplicate()
				outline.append(poly[0])
				world.draw_polyline(outline, TEAL, 1.0)
		return
	if lab.options.boxes and (phase == "active" or phase == "windup"):
		if player.swing.get("kind") == "katana":
			world.draw_polyline(Katana.blade(player, current_attack_frame(player), player.position), TEAL, 1.0)
			return
		if bool(player.swing.get("is_projectile", false)):
			var reach := float(player.swing.reach)
			var left: float = player.position.x if player.facing > 0.0 else player.position.x - reach
			draw_range(Rect2(left, player.position.y - 42.0, reach, 16.0), TEAL, phase == "active")
		else:
			draw_range(lab.hit_rect(player.position, player.facing, player.swing.reach), TEAL, phase == "active")

func draw_range(zone: Rect2, color: Color, active: bool) -> void:
	world.draw_rect(zone, Color(color, 0.24 if active else 0.10))
	if lab.options.boxes:
		world.draw_rect(zone, Color(color, 0.95 if active else 0.56), false, 1.5)

func draw_roll_trail(player, silhouette: Texture2D, offset: Vector2) -> void:
	var facing := Vector2(player.facing, 1.0)
	for i in range(roll_trail.size() - 1):
		var sample := roll_trail[i]
		var at: Vector2 = sample.at
		var opacity: float = ROLL_TRAIL_OPACITIES[roll_trail.size() - 2 - i]
		world.draw_set_transform((at + offset).round(), 0.0, facing)
		world.draw_texture_rect(hero_roll_flash[&"roll_active"][sample.frame], HERO_ROLL_BOUNDS, false, Color(BLUE, opacity))
	# The leading pose gets a blue rim from the very first invulnerable tick.
	world.draw_set_transform((Vector2(player.position) + offset - Vector2(player.facing, 1.0)).round(), 0.0, facing)
	world.draw_texture_rect(silhouette, HERO_ROLL_BOUNDS, false, Color(BLUE, 0.85))
	world.draw_set_transform(offset)

func shadow_floor_y(at: Vector2) -> float:
	if lab.mode == 0 and at.x >= lab.PLATFORM.position.x - 10.0 and at.x <= lab.PLATFORM.end.x + 10.0 and at.y <= lab.PLATFORM.position.y + 2.0:
		return lab.PLATFORM.position.y
	return lab.FLOOR

func draw_actor(at: Vector2, horizontal_scale: float, sprite: Texture2D, flash_texture: Texture2D, color: Color, flash: float, dead: bool, offset: Vector2, bounds := IDLE_BOUNDS) -> void:
	color = color.lerp(Color.WHITE, flash)
	if dead:
		world.draw_rect(Rect2(at - Vector2(21, 14), Vector2(42, 12)), Color(color, 0.38))
		return
	var floor_y := shadow_floor_y(at)
	var height_t := clampf((floor_y - at.y) / 180.0, 0.0, 1.0)
	var shadow_half := lerpf(22.0, 9.0, height_t)
	var shadow_at := Vector2(at.x, floor_y)
	world.draw_line(shadow_at + Vector2(-shadow_half, 0), shadow_at + Vector2(shadow_half, 0), Color("#09111c", lerpf(1.0, 0.35, height_t)), 5.0)
	world.draw_set_transform((at + offset).round(), 0.0, Vector2(horizontal_scale, 1.0))
	world.draw_texture_rect(sprite, bounds, false)
	if flash > 0.0:
		world.draw_texture_rect(flash_texture, bounds, false, Color(Color.WHITE, flash))
	world.draw_set_transform(offset)

func draw_overlay() -> void:
	var player = lab.player
	var enemy = lab.enemy
	var mode: int = lab.mode
	var player_state: String = PHASE_NAMES.get(player.attack_phase(), PLAYER_NAMES.get(str(player.state), ""))
	var counter_state: StringName = &"counter_success" if player.state == &"counter_success" else player.counter_phase()
	if COUNTER_NAMES.has(counter_state):
		player_state = COUNTER_NAMES[counter_state]
	txt(Vector2(45, 180), "玩家 · " + player_state, 15, TEAL)
	var status := "%s   ·   %.1f s   ·   横向速度 %+d px/s" % [lab.PROFILES[lab.profile_id], lab.elapsed, roundi(player.velocity.x)]
	if mode > 0:
		var weapon_status := "苦无 · 单发"
		var moves: Array = player.combo_moves()
		if not moves.is_empty():
			var weapon_name: String = lab.WEAPONS[lab.arm_index()]
			weapon_status = "%s · %d 连段" % [weapon_name, moves.size()]
			if player.state == &"attack":
				weapon_status = weapon_name + " · " + str(player.swing.combo_label)
			elif player.combo_timer > 0.0:
				weapon_status = weapon_name + " · 下段 " + str(moves[player.next_combo_step].label)
		status = "%s   ·   %.1f s" % [weapon_status, lab.elapsed]
		if lab.ball != null:
			status += "    ·    爆炸 %.1f s · %s" % [lab.ball.remaining, "目标：玩家" if lab.ball.targets_player else "目标：敌人"]
		hp_meter(Vector2(47, 191), player.hp, player.MAX_HP, TEAL)
		txt(Vector2(690, 180), "近战敌人", 15, RED)
		hp_meter(Vector2(692, 191), enemy.hp, enemy.MAX_HP, RED)
	centered(Vector2(467, 180), status, 14, MUTED)
	if lab.paused or lab.panel.note.has_focus():
		plate(Rect2(369, 318, 192, 47), "#121e2b", "#567389", 8)
		centered(Vector2(465, 348), "已暂停" if lab.paused else "正在填写备注", 19)
	var message: String = lab.message
	if not message.is_empty():
		centered(Vector2(462, 581), message, 14, GOLD)
	draw_metrics(mode)
	var controls := "A / D 或 ← / →  移动       Space / W  短按低跳，长按高跳       K / Shift  翻滚"
	if mode > 0:
		controls += "       J  攻击       I  迎击       L  投球"
	txt(Vector2(30, 749), controls, 15)
	var shortcut := "1–3 切换实验    R 重开    P 暂停"
	if mode == 0 or mode == 2:
		shortcut += "    Tab " + ("切换手感方案" if mode == 0 else "切换武器")
	txt(Vector2(30, 774), shortcut, 14, MUTED)

func hp_meter(at: Vector2, hp: int, limit: int, color: Color) -> void:
	for i in limit:
		draw_rect(Rect2(at + Vector2(i * 22, 0), Vector2(18, 5)), color if i < hp else Color("#344350"))

func draw_metrics(mode: int) -> void:
	plate(Rect2(28, 614, 868, 109), "#132332", "#31495a", 9)
	var counts: Dictionary = lab.counts
	var cards: Array
	var sentence: String
	if mode == 0:
		cards = [["移动路径", "%d px" % roundi(lab.distance)], ["一段跳 / 二段跳", "%d / %d" % [counts.jump, counts.air_jump]], ["翻滚", counts.roll], ["缓冲触发", counts.buffered]]
		sentence = "试法    比较短按和长按的跳高。空中松开再按，可以二段跳。"
	else:
		cards = [["攻击 / 命中", "%d / %d" % [counts.attack, counts.hit]], ["避伤 / 受击", "%d / %d" % [counts.dodge, counts.hurt]], ["反击 / 打断", "%d / %d" % [counts.punish, counts.interrupt]], ["命中距离", "—" if counts.hit == 0 else "%d px" % roundi(lab.hit_distance / maxi(1, counts.hit))]]
		sentence = "敌人出招 %d    脱离攻击范围 %d    前摇出手 %d    后摇出手 %d    迎击 %d    招架 %d" % [
			counts.enemy_attack, counts.spacing, counts.early, counts.late, counts.counter, counts.parry
		]
	for i in cards.size():
		var x := 47.0 + i * 215.0
		txt(Vector2(x, 642), cards[i][0], 14, MUTED)
		txt(Vector2(x, 675), str(cards[i][1]), 24, TEAL)
	txt(Vector2(47, 707), sentence, 13, MUTED)
