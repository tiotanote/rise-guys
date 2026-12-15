extends CharacterBody2D

enum STATE {
	FALL,
	FLOOR,
	JUMP,
	DOUBLE_JUMP,
	FLOAT,
	LEDGE_CLIMB,
	LEDGE_JUMP,
	WALL_SLIDE,
	WALL_JUMP,
	WALL_CLIMB,
	DASH,
	TURNING,
}

const TILE := 16.0

@export_group("Jump")
@export var jump_height := 3.0 ## tiles, when holding jump
@export var jump_time_to_apex := 0.3 ## seconds to reach the top
@export var fall_time_from_apex := 0.25 ## seconds to fall back down. lower than apex time feels snappier
@export var double_jump_height := 2.0 ## tiles, from where you double jump
@export var ledge_jump_height := 2.0 ## tiles
@export var max_fall_speed := 24.0 ## tiles/s. if this is too low falls get slower than they should

@export_group("Run")
@export var walk_speed := 6.0 ## tiles/s
@export var walk_accel_time := 0.06 ## seconds to get to walk speed (same for stopping)
@export var sprint_speed := 10.0 ## tiles/s
@export var sprint_accel_time := 0.3 ## seconds to get to sprint speed

@export_group("Float", "float")
@export var float_sink_speed := 2.0 ## tiles/s
@export var float_settle_time := 0.1 ## seconds to get to sink speed
@export var float_accel_time := 0.15 ## seconds to get to walk speed sideways

@export_group("Wall", "wall")
@export var wall_slide_speed := 5.0 ## tiles/s
@export var wall_slide_settle_time := 0.15 ## seconds to get to slide speed
@export var wall_jump_height := 2.5 ## tiles
@export var wall_jump_push := 1.25 ## tiles pushed off the wall before you get control back
@export var wall_climb_speed := 8.0 ## tiles/s
@export var wall_climb_distance := 1.5 ## tiles per climb

@export_group("Dash", "dash")
@export var dash_distance := 3.0 ## tiles
@export var dash_time := 0.15 ## seconds

var jump_deceleration: float:
	get: return 2.0 * jump_height * TILE / pow(jump_time_to_apex, 2)
var jump_velocity: float:
	get: return -2.0 * jump_height * TILE / jump_time_to_apex
var double_jump_velocity: float:
	get: return -sqrt(2.0 * jump_deceleration * double_jump_height * TILE)
var ledge_jump_velocity: float:
	get: return -sqrt(2.0 * jump_deceleration * ledge_jump_height * TILE)
var wall_jump_velocity: float:
	get: return -sqrt(2.0 * jump_deceleration * wall_jump_height * TILE)
var fall_gravity: float:
	get: return 2.0 * jump_height * TILE / pow(fall_time_from_apex, 2)
var fall_velocity: float:
	get: return max_fall_speed * TILE
var walk_velocity: float:
	get: return walk_speed * TILE
var walk_acceleration: float:
	get: return walk_velocity / walk_accel_time
var sprint_velocity: float:
	get: return sprint_speed * TILE
var sprint_acceleration: float:
	get: return sprint_velocity / sprint_accel_time
var float_velocity: float:
	get: return float_sink_speed * TILE
var float_gravity: float:
	get: return float_velocity / float_settle_time
var float_acceleration: float:
	get: return walk_velocity / float_accel_time
var wall_slide_velocity: float:
	get: return wall_slide_speed * TILE
var wall_slide_gravity: float:
	get: return wall_slide_velocity / wall_slide_settle_time
var wall_jump_length: float:
	get: return wall_jump_push * TILE
var wall_climb_velocity: float:
	get: return -wall_climb_speed * TILE
var wall_climb_length: float:
	get: return wall_climb_distance * TILE
var dash_length: float:
	get: return dash_distance * TILE
var dash_velocity: float:
	get: return dash_length / dash_time

@onready var animated_sprite: AnimatedSprite2D = %AnimatedSprite
@onready var coyote_timer: Timer = %CoyoteTimer
@onready var float_cooldown: Timer = %FloatCooldown
@onready var player_collider: CollisionShape2D = %PlayerCollider
@onready var ledge_climb_ray_cast: RayCast2D = %LedgeClimbRayCast
@onready var ledge_space_ray_cast: RayCast2D = %LedgeSpaceRayCast
@onready var wall_slide_ray_cast: RayCast2D = %WallSlideRayCast
@onready var dash_cooldown: Timer = %DashCooldown
@onready var jump_buffer: Timer = %JumpBuffer
@onready var pivot: Node2D = %Pivot
@onready var state_label: Label = %DebugStateLabel

var active_state := STATE.FALL
var facing_direction := 1.0
var saved_position := Vector2.ZERO
var dash_jump_buffer := false
var can_double_jump := false
var can_dash := false
var is_sprinting := false

func _ready() -> void:
	switch_state(active_state)
	ledge_climb_ray_cast.add_exception(self)
	state_label.visible = OS.is_debug_build()


func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("jump"):
		jump_buffer.start()
	process_state(delta)
	move_and_slide()
	state_label.text = STATE.keys()[active_state]


func switch_state(to_state: STATE) -> void:
	var previous_state := active_state
	active_state = to_state
	
	match active_state:
		STATE.FALL:
			if previous_state != STATE.DOUBLE_JUMP:
				animated_sprite.play("fall")
			if previous_state == STATE.FLOOR:
				coyote_timer.start()
		
		STATE.FLOOR:
			can_double_jump = true
			can_dash = true
			# buffered jump only goes off if jump is still held
			if jump_buffer.time_left > 0 and Input.is_action_pressed("jump"):
				jump_buffer.stop()
				switch_state(STATE.JUMP)

		STATE.JUMP:
			if previous_state != STATE.TURNING:
				animated_sprite.play("jump")
			velocity.y = jump_velocity
			coyote_timer.stop()
		
		STATE.DOUBLE_JUMP:
			animated_sprite.play("double_jump")
			velocity.y = double_jump_velocity
			can_double_jump = false
		
		STATE.FLOAT:
			if float_cooldown.time_left > 0:
				active_state = previous_state
				return
			animated_sprite.play("float")
			velocity.y = 0
			is_sprinting = false
		
		STATE.LEDGE_CLIMB:
			animated_sprite.play("ledge_climb")
			velocity = Vector2.ZERO
			global_position.y = ledge_climb_ray_cast.get_collision_point().y
			reset_physics_interpolation()
			can_double_jump = true
		
		STATE.LEDGE_JUMP:
			animated_sprite.play("double_jump")
			velocity.y = ledge_jump_velocity
			can_dash = true
			is_sprinting = false
		
		STATE.WALL_SLIDE:
			animated_sprite.play("wall_slide")
			velocity.y = 0
			can_double_jump = true
			can_dash = true
			is_sprinting = false
		
		STATE.WALL_JUMP:
			animated_sprite.play("jump")
			velocity.y = wall_jump_velocity
			set_facing_direction(-facing_direction)
			saved_position = position
		
		STATE.WALL_CLIMB:
			animated_sprite.play("wall_climb")
			velocity.y = wall_climb_velocity
			saved_position = position
		
		STATE.DASH:
			if dash_cooldown.time_left > 0:
				active_state = previous_state
				return
			animated_sprite.play("dash")
			velocity.y = 0
			set_facing_direction(get_input_direction())
			velocity.x = facing_direction * dash_velocity
			saved_position = position
			can_dash = previous_state == STATE.FLOOR or previous_state == STATE.WALL_SLIDE
			dash_jump_buffer = false
		
		STATE.TURNING:
			set_facing_direction(-facing_direction)


func process_state(delta: float) -> void:
	match active_state:
		STATE.FALL:
			velocity.y = move_toward(velocity.y, fall_velocity, fall_gravity * delta)
			if is_sprinting:
				handle_sprint(delta)
			else:
				handle_movement()
			
			if is_on_floor():
				switch_state(STATE.FLOOR)
			elif Input.is_action_just_pressed("jump"):
				if coyote_timer.time_left > 0:
					switch_state(STATE.JUMP)
				elif can_double_jump:
					switch_state(STATE.DOUBLE_JUMP)
				else:
					switch_state(STATE.FLOAT)
			elif is_input_toward_facing() and is_ledge() and is_space_on_ledge():
				switch_state(STATE.LEDGE_CLIMB)
			elif is_input_toward_facing() and can_wall_slide():
				switch_state(STATE.WALL_SLIDE)
			elif Input.is_action_just_pressed("sprint") and can_dash:
				switch_state(STATE.DASH)
		
		STATE.FLOOR:
			if not is_sprinting:
				is_sprinting = Input.is_action_pressed("sprint") and get_input_direction() and not is_on_wall()
				if is_sprinting:
					set_facing_direction(get_input_direction())
			if is_sprinting:
				animated_sprite.play("sprint")
				handle_sprint(delta)
			else:
				if get_input_direction():
					animated_sprite.play("walk")
				else:
					animated_sprite.play("idle")
				handle_movement()
			
			if not is_on_floor():
				switch_state(STATE.FALL)
			elif Input.is_action_just_pressed("jump"):
				switch_state(STATE.JUMP)
			elif Input.is_action_just_pressed("sprint"):
				switch_state(STATE.DASH)
			elif is_sprinting and is_input_against_facing():
				switch_state(STATE.TURNING)
		
		STATE.JUMP, STATE.DOUBLE_JUMP, STATE.LEDGE_JUMP, STATE.WALL_JUMP:
			velocity.y = move_toward(velocity.y, 0, jump_deceleration * delta)
			if active_state == STATE.WALL_JUMP:
				var distance := absf(position.x - saved_position.x)
				if distance >= wall_jump_length or can_wall_slide():
					active_state = STATE.JUMP # not switch_state so it keeps the current upward speed

			if active_state == STATE.WALL_JUMP:
				handle_movement(facing_direction) # push away from the wall, ignores input
			elif is_sprinting:
				handle_sprint(delta)
			else:
				handle_movement()
			
			if Input.is_action_just_released("jump") or velocity.y >= 0:
				velocity.y = 0
				switch_state(STATE.FALL)
			elif Input.is_action_just_pressed("jump") and can_double_jump:
				switch_state(STATE.DOUBLE_JUMP)
			elif Input.is_action_just_pressed("sprint") and can_dash:
				switch_state(STATE.DASH)

		STATE.FLOAT:
			velocity.y = move_toward(velocity.y, float_velocity, float_gravity * delta)
			handle_movement(0, walk_velocity, float_acceleration * delta)
			
			if is_on_floor():
				switch_state(STATE.FLOOR)
			elif Input.is_action_just_released("jump"):
				float_cooldown.start()
				switch_state(STATE.FALL)
			elif is_input_toward_facing() and is_ledge() and is_space_on_ledge():
				switch_state(STATE.LEDGE_CLIMB)
			elif is_input_toward_facing() and can_wall_slide():
				switch_state(STATE.WALL_SLIDE)
			elif Input.is_action_just_pressed("sprint") and can_dash:
				switch_state(STATE.DASH)
		
		STATE.LEDGE_CLIMB:
			is_sprinting = Input.is_action_pressed("sprint")
			if not animated_sprite.is_playing():
				animated_sprite.play("idle")
				var offset := ledge_climb_offset()
				offset.x *= facing_direction
				position += offset
				reset_physics_interpolation()
				switch_state(STATE.FLOOR)
			elif Input.is_action_just_pressed("jump"):
				var progress := inverse_lerp(0, animated_sprite.sprite_frames.get_frame_count("ledge_climb"), animated_sprite.frame)
				var offset := ledge_climb_offset()
				offset.x *= facing_direction * progress
				position += offset
				reset_physics_interpolation()
				switch_state(STATE.LEDGE_JUMP)
		
		STATE.WALL_SLIDE:
			velocity.y = move_toward(velocity.y, wall_slide_velocity, wall_slide_gravity * delta)
			handle_movement()
			
			if is_on_floor():
				switch_state(STATE.FLOOR)
			elif is_ledge() and is_space_on_ledge():
				switch_state(STATE.LEDGE_CLIMB)
			elif not can_wall_slide():
				switch_state(STATE.FALL)
			elif Input.is_action_just_pressed("jump"):
				switch_state(STATE.WALL_JUMP)
			elif Input.is_action_just_pressed("sprint"):
				if is_input_toward_facing():
					switch_state(STATE.WALL_CLIMB)
				else:
					set_facing_direction(-facing_direction)
					switch_state(STATE.DASH)
		
		STATE.WALL_CLIMB:
			var distance := absf(position.y - saved_position.y)
			if distance >= wall_climb_length or is_on_ceiling():
				velocity.y = 0
				switch_state(STATE.WALL_SLIDE)
			elif is_ledge():
				switch_state(STATE.LEDGE_JUMP)
		
		STATE.DASH:
			velocity.y = move_toward(velocity.y, fall_velocity, fall_gravity * delta)
			is_sprinting = Input.is_action_pressed("sprint")
			dash_cooldown.start()
			if is_on_floor():
				coyote_timer.start()
			if Input.is_action_just_pressed("jump"):
				dash_jump_buffer = true
			var distance := absf(position.x - saved_position.x)
			if distance >= dash_length or signf(get_last_motion().x) != facing_direction:
				# drop back to run speed so the dash doesn't slide further than dash_distance
				velocity.x = facing_direction * minf(absf(velocity.x), sprint_velocity if is_sprinting else walk_velocity)
				if dash_jump_buffer and coyote_timer.time_left > 0:
					switch_state(STATE.JUMP)
				elif is_on_floor():
					switch_state(STATE.FLOOR)
				else:
					switch_state(STATE.FALL)
			elif is_ledge() and is_space_on_ledge():
				switch_state(STATE.LEDGE_CLIMB)
			elif can_wall_slide():
				switch_state(STATE.WALL_SLIDE)
		
		STATE.TURNING:
			# maybe a turning sprite animation
			if signf(velocity.x) == facing_direction and is_input_against_facing():
				set_facing_direction(-facing_direction)
			handle_sprint(delta)
			
			if not is_on_floor():
				switch_state(STATE.FALL)
			elif not is_sprinting or velocity.x * facing_direction >= sprint_velocity:
				switch_state(STATE.FLOOR)
			elif Input.is_action_just_pressed("jump"):
				animated_sprite.play("double_jump") 
				is_sprinting = false
				switch_state(STATE.JUMP)


func handle_movement(input_direction: float = 0, horizontal_velocity: float = walk_velocity, step: float = walk_acceleration * get_physics_process_delta_time()) -> void:
	if input_direction == 0:
		input_direction = get_input_direction()
	set_facing_direction(input_direction)
	velocity.x = move_toward(velocity.x, input_direction * horizontal_velocity, step)


func handle_sprint(delta: float) -> void:
	handle_movement(facing_direction, sprint_velocity, sprint_acceleration * delta)
	# only need a direction on the ground, so sprint speed carries in the air
	is_sprinting = Input.is_action_pressed("sprint") and (get_input_direction() or not is_on_floor()) and not is_on_wall()


func set_facing_direction(direction: float) -> void:
	if direction:
		facing_direction = direction
		pivot.scale.x = direction
		ledge_climb_ray_cast.force_raycast_update()
		wall_slide_ray_cast.force_raycast_update()


func is_input_toward_facing() -> bool:
	return get_input_direction() == facing_direction


func is_input_against_facing() -> bool:
	return get_input_direction() == -facing_direction


func is_ledge() -> bool:
	return is_on_wall_only() and \
	ledge_climb_ray_cast.is_colliding() and \
	ledge_climb_ray_cast.get_collision_normal().is_equal_approx(Vector2.UP)


func is_space_on_ledge() -> bool:
	# start 1 px up and count hits from inside, so a seam between 
	# wall tiles isn't mistaken for a ledge
	ledge_space_ray_cast.global_position = ledge_climb_ray_cast.get_collision_point() + Vector2.UP
	ledge_space_ray_cast.hit_from_inside = true
	ledge_space_ray_cast.force_raycast_update()
	return not ledge_space_ray_cast.is_colliding()


func ledge_climb_offset() -> Vector2:
	var shape := player_collider.shape
	if shape is CapsuleShape2D:
		return Vector2(shape.radius * 2.0, -shape.height * 0.5)
	if shape is RectangleShape2D:
		return Vector2(shape.size.x, -shape.size.y * 0.5)
	return Vector2.ZERO


func can_wall_slide() -> bool:
	return is_on_wall_only() and wall_slide_ray_cast.is_colliding()


func get_input_direction() -> float:
	return signf(Input.get_axis("move_left", "move_right"))
