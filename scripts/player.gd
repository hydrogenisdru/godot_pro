extends CharacterBody2D

const Tuning = preload("res://scripts/tuning.gd")
const BODY := Vector2(28, 48)
const GRAVITY := 1500.0
const JUMP_RELEASE_SPEED_FACTOR := 0.55
const MAX_HP := 5
const HURT_TIME := 0.24
const COMBO_RESET_TIME := 0.45
const AIR_ATTACK_GRAVITY_SCALE := 0.28
const AIR_ATTACK_MAX_FALL := 145.0
const AIR_ATTACK_STALL_VY := 0.0
const AIR_ATTACK_LUNGE_SCALE := 0.35
const AIR_COMBO_LIMIT := 2

var movement: Dictionary
var weapon: Dictionary
var swing: Dictionary
var counter: Dictionary
var counter_requested := false
var state := &"ready"
var age := 0.0
var facing := 1.0
var hp := MAX_HP
var jump_buffer := -1.0
var roll_buffer := -1.0
var attack_buffer := -1.0
var coyote := 0.0
var air_jump_used := false
var air_jump_interrupted := false
var air_attack_stalls := 0
var jump_can_be_cut := false
var jump_age := INF
var landing_age := INF
var roll_cooldown := 0.0
var attack_enabled := false
var spent_swing := false
var hurt_brake := 660.0
var combo_step := 0
var next_combo_step := 0
var combo_timer := 0.0

signal action_started(action: StringName, buffered: bool)
signal attack_became_active

func _ready() -> void:
	var shape := RectangleShape2D.new()
	shape.size = BODY
	var collision := CollisionShape2D.new()
	collision.shape = shape
	collision.position.y = -BODY.y / 2.0
	add_child(collision)
	collision_mask = 1
	collision_layer = 2

func reset(at: Vector2) -> void:
	position = at
	velocity = Vector2.ZERO
	state = &"ready"
	facing = 1.0
	hp = MAX_HP
	age = 0.0
	coyote = 0.0
	air_jump_used = false
	air_jump_interrupted = false
	air_attack_stalls = 0
	jump_can_be_cut = false
	jump_age = INF
	landing_age = INF
	roll_cooldown = 0.0
	jump_buffer = -1.0
	roll_buffer = -1.0
	attack_buffer = -1.0
	counter_requested = false
	spent_swing = false
	combo_step = 0
	next_combo_step = 0
	combo_timer = 0.0
	reset_physics_interpolation()

func sample_inputs() -> void:
	counter_requested = attack_enabled and state == &"ready" and is_on_floor() and Input.is_action_just_pressed("counter")
	if hp <= 0 or state == &"hurt":
		return
	if Input.is_action_just_pressed("jump"):
		jump_buffer = 0.0
	if Input.is_action_just_pressed("roll"):
		roll_buffer = 0.0
	if attack_enabled and Input.is_action_just_pressed("attack"):
		attack_buffer = 0.0

func step(delta: float) -> void:
	if hp <= 0:
		return
	var was_attacking := attack_phase() == "active"
	var was_on_floor := is_on_floor()
	age += delta
	jump_age += delta
	landing_age += delta
	roll_cooldown = maxf(0.0, roll_cooldown - delta)
	coyote = 0.08 if was_on_floor else maxf(0.0, coyote - delta)
	if was_on_floor:
		velocity.y = 0.0
		air_jump_used = false
		air_jump_interrupted = false
		air_attack_stalls = 0
	var gravity_scale := 1.0
	var air_attacking := state == &"attack" and bool(swing.get("air", false))
	if air_attacking and velocity.y >= 0.0:
		gravity_scale = AIR_ATTACK_GRAVITY_SCALE if air_attack_stalls <= 2 else 0.55
	velocity.y += GRAVITY * gravity_scale * delta
	if air_attacking and velocity.y > 0.0 and air_attack_stalls <= 2:
		velocity.y = minf(velocity.y, AIR_ATTACK_MAX_FALL)
	var axis := Input.get_axis("move_left", "move_right")
	if state == &"ready":
		combo_timer = maxf(0.0, combo_timer - delta)
		if combo_timer <= 0.0:
			next_combo_step = 0

	match state:
		&"roll":
			if age >= movement.roll_time:
				state = &"ready"
				roll_cooldown = 0.13
		&"attack":
			var combo_limit := mini(AIR_COMBO_LIMIT, combo_moves().size()) if not is_on_floor() else combo_moves().size()
			if combo_step + 1 < combo_limit and attack_phase() == "recovery" and queued(attack_buffer) and attack_enabled:
				start_combo_attack(combo_step + 1, axis)
			elif age >= float(swing.windup) + float(swing.active) + float(swing.recovery):
				state = &"ready"
				if combo_step + 1 < combo_limit:
					next_combo_step = combo_step + 1
					combo_timer = COMBO_RESET_TIME
				else:
					next_combo_step = 0
					combo_timer = 0.0
		&"hurt":
			if age >= HURT_TIME:
				state = &"ready"
		&"counter":
			if age >= float(counter.windup) + float(counter.active) + float(counter.recovery):
				state = &"ready"
		&"counter_success":
			if age >= float(counter.follow_up):
				state = &"ready"
			elif queued(attack_buffer):
				var finisher := maxi(0, combo_moves().size() - 1)
				start_combo_attack(finisher, axis, true)

	if state == &"ready":
		if absf(axis) > 0.01:
			facing = signf(axis)
		if queued(roll_buffer) and is_on_floor() and roll_cooldown <= 0.0:
			velocity.x = facing * maxf(facing * velocity.x, movement.roll_speed)
			combo_step = 0
			next_combo_step = 0
			combo_timer = 0.0
			start_action(&"roll")
			roll_buffer = -1.0
		elif counter_requested:
			combo_step = 0
			next_combo_step = 0
			combo_timer = 0.0
			start_action(&"counter")
		elif queued(attack_buffer) and attack_enabled:
			var step_to_run := next_combo_step if combo_timer > 0.0 else 0
			start_combo_attack(step_to_run, axis)
		elif queued(jump_buffer) and (coyote > 0.0 or not air_jump_used):
			perform_jump(coyote <= 0.0)

	if jump_can_be_cut:
		if velocity.y >= 0.0:
			jump_can_be_cut = false
		elif not Input.is_action_pressed("jump"):
			velocity.y *= JUMP_RELEASE_SPEED_FACTOR
			jump_can_be_cut = false

	var grounded := is_on_floor() and velocity.y >= 0.0
	match state:
		&"counter", &"counter_success":
			apply_horizontal_inertia(0.0, 0.0, grounded, delta)
		&"attack":
			if float(swing.move_factor) == 0.0:
				velocity.x = 0.0
			elif attack_phase() == "active" and float(swing.get("lunge", 0.0)) > 0.0 and absf(velocity.x) > float(movement.speed) * float(swing.move_factor):
				velocity.x = move_toward(velocity.x, facing * float(movement.speed) * float(swing.move_factor), float(movement.brake) * 0.55 * delta)
			else:
				apply_horizontal_inertia(axis, float(movement.speed) * float(swing.move_factor), grounded, delta)
		&"ready":
			apply_horizontal_inertia(axis, movement.speed, grounded, delta)
		&"hurt":
			velocity.x = move_toward(velocity.x, 0.0, hurt_brake * delta)

	var becoming_active := (not was_attacking) and (attack_phase() == "active")
	if becoming_active:
		var lunge := float(swing.get("lunge", 0.0))
		if lunge > 0.0:
			velocity.x = facing * maxf(facing * velocity.x, lunge)

	var landing_speed := velocity.y
	move_and_slide()
	if not was_on_floor and is_on_floor() and landing_speed > GRAVITY * delta:
		landing_age = 0.0
	if becoming_active:
		attack_became_active.emit()
	jump_buffer = next_buffer(jump_buffer, delta)
	roll_buffer = next_buffer(roll_buffer, delta)
	attack_buffer = next_buffer(attack_buffer, delta)
	counter_requested = false

func combo_moves() -> Array:
	match weapon.get("kind", ""):
		"gauntlet": return Tuning.GAUNTLET_COMBO
		"katana": return Tuning.KATANA_COMBO
	return []

func build_swing(step_index: int, airborne := false) -> Dictionary:
	var built := weapon.duplicate()
	built.air = airborne
	var moves := combo_moves()
	if not moves.is_empty():
		var max_step := mini(AIR_COMBO_LIMIT, moves.size()) - 1 if airborne else moves.size() - 1
		var clamped := clampi(step_index, 0, max_step)
		var stage: Dictionary = moves[clamped]
		built.windup = float(weapon.windup) * float(stage.windup_scale)
		built.active = float(weapon.active) * float(stage.active_scale)
		built.recovery = float(weapon.recovery) * float(stage.recovery_scale)
		built.reach = float(weapon.reach) * float(stage.reach_scale)
		built.damage = maxf(1.0, roundf(float(weapon.damage) + float(stage.damage_bonus)))
		built.interrupts = bool(weapon.interrupts) or bool(stage.interrupts)
		built.combo_step = clamped
		built.combo_label = ("空中 " if airborne else "") + str(stage.label)
		built.anim = StringName("air_" + String(stage.anim)) if airborne else stage.anim
		built.contact_frame = int(stage.contact_frame)
		built.recovery_frame = int(stage.recovery_frame)
		built.lunge = float(stage.lunge) * (AIR_ATTACK_LUNGE_SCALE if airborne else 1.0)
		built.heavy = bool(stage.heavy)
		built.vfx_style = stage.vfx_style
		built.vfx_y_offset = float(stage.vfx_y_offset)
		built.stop_scale = float(stage.stop_scale)
		built.kb_scale = float(stage.kb_scale)
		built.hit_sound = str(stage.hit_sound)
		built.is_projectile = false
	else:
		built.combo_step = 0
		built.combo_label = "空中单发" if airborne else "单发"
		built.anim = &"air_throw" if airborne else &"throw"
		built.contact_frame = 5
		built.recovery_frame = 8
		built.lunge = 0.0
		built.heavy = false
		built.vfx_style = &"kunai_cast"
		built.vfx_y_offset = -33.0
		built.stop_scale = 0.48
		built.kb_scale = 0.28
		built.hit_sound = "kunai_hit"
		built.is_projectile = true
		built.projectile_speed = float(weapon.get("projectile_speed", 780.0))
	return built

func start_combo_attack(step_index: int, axis: float, counter_attack := false) -> void:
	if absf(axis) > 0.01:
		facing = signf(axis)
	var airborne := not is_on_floor()
	combo_step = mini(step_index, AIR_COMBO_LIMIT - 1) if airborne else step_index
	next_combo_step = 0
	combo_timer = 0.0
	swing = build_swing(combo_step, airborne)
	if airborne:
		air_jump_interrupted = true
		air_attack_stalls += 1
		if air_attack_stalls <= 2 and velocity.y > AIR_ATTACK_STALL_VY:
			velocity.y = AIR_ATTACK_STALL_VY
	if counter_attack and swing.is_projectile:
		swing.damage += 1.0
		swing.projectile_speed *= 1.25
		swing.interrupts = true
	spent_swing = false
	start_action(&"attack")
	attack_buffer = -1.0

func perform_jump(in_air: bool) -> void:
	var height: float = movement.air_jump_height if in_air else movement.jump_height
	velocity.y = -sqrt(2.0 * GRAVITY * height)
	jump_can_be_cut = true
	air_jump_used = in_air
	air_jump_interrupted = false
	if in_air:
		air_attack_stalls = 0
	next_combo_step = 0
	combo_timer = 0.0
	jump_age = 0.0
	landing_age = INF
	coyote = 0.0
	action_started.emit(&"air_jump" if in_air else &"jump", jump_buffer > 0.001)
	jump_buffer = -1.0

func apply_horizontal_inertia(axis: float, speed: float, grounded: bool, delta: float) -> void:
	var control: float = 1.0 if grounded else movement.air_control
	var deceleration: float = movement.brake if grounded else movement.air_drag
	if is_zero_approx(axis):
		velocity.x = move_toward(velocity.x, 0.0, deceleration * delta)
		return

	var target := axis * speed
	if velocity.x * axis < 0.0:
		var turn_brake: float = movement.turn_brake * control
		var time_to_stop := absf(velocity.x) / turn_brake
		velocity.x = move_toward(velocity.x, 0.0, turn_brake * delta)
		delta = maxf(0.0, delta - time_to_stop)

	var rate: float = deceleration if absf(velocity.x) > absf(target) else movement.accel * control
	velocity.x = move_toward(velocity.x, target, rate * delta)

func queued(value: float) -> bool:
	return value >= 0.0 and value <= float(movement.buffer) + 0.0001

func next_buffer(value: float, delta: float) -> float:
	if value < 0.0 or not queued(value + delta):
		return -1.0
	return value + delta

func start_action(action: StringName) -> void:
	state = action
	age = 0.0
	var buffered := (action == &"roll" and roll_buffer > 0.001) or (action == &"attack" and attack_buffer > 0.001)
	action_started.emit(action, buffered)

func invulnerable() -> bool:
	return state == &"roll" and age >= movement.iframe_start and age < movement.iframe_end

func counter_phase() -> StringName:
	if state != &"counter":
		return &""
	if age < float(counter.windup):
		return &"counter_windup"
	if age < float(counter.windup) + float(counter.active):
		return &"counter_active"
	return &"counter_recovery"

func complete_counter(direction: float) -> void:
	facing = direction
	state = &"counter_success"
	age = 0.0

func attack_frame(count: int, elapsed: float) -> int:
	var start: float = swing.windup
	var end: float = start + float(swing.active)
	var contact := int(swing.get("contact_frame", 6))
	var recovery := int(swing.get("recovery_frame", 11))
	if elapsed < start:
		return segment_frame(elapsed, start, 0, contact)
	if elapsed < end:
		return segment_frame(elapsed - start, swing.active, contact, recovery)
	return segment_frame(elapsed - end, swing.recovery, recovery, count)

static func segment_frame(elapsed: float, duration: float, first: int, end: int) -> int:
	if duration <= 0.0:
		return end - 1
	return clampi(first + floori(elapsed / duration * (end - first)), first, end - 1)

func attack_phase() -> String:
	if state != &"attack":
		return ""
	if age < swing.windup:
		return "windup"
	if age < swing.windup + swing.active:
		return "active"
	return "recovery"

func receive_hit(horizontal_impulse: float, brake: float) -> bool:
	if hp <= 0 or state == &"hurt" or invulnerable():
		return false
	hp -= 1
	state = &"hurt" if hp > 0 else &"dead"
	age = 0.0
	swing = {}
	spent_swing = true
	combo_step = 0
	next_combo_step = 0
	combo_timer = 0.0
	jump_buffer = -1.0
	roll_buffer = -1.0
	attack_buffer = -1.0
	jump_can_be_cut = false
	hurt_brake = brake
	velocity.x += horizontal_impulse
	return true
