class_name EdgeCamera extends Camera2D

@export var p1start : Vector2
@export var p2start : Vector2

@export var pan_speed: float = 850.0
@export var edge_margin: float = 40.0
@export var clamp_to_bounds: bool = false
@export var world_min: Vector2 = Vector2.ZERO
@export var world_max: Vector2 = Vector2(2048, 2048)

func _ready() -> void:
	enabled = true
	Input.mouse_mode = Input.MOUSE_MODE_CONFINED
	
	if multiplayer.is_server():
		global_position = p1start
	else:
		global_position = p2start
	

func _process(delta: float) -> void:
	if not is_current():
		return
	if not DisplayServer.window_is_focused():
		return

	var viewport_size := get_viewport_rect().size
	var raw_pos := get_viewport().get_mouse_position()
	var mouse_pos := Vector2(
		clampf(raw_pos.x, 0.0, viewport_size.x),
		clampf(raw_pos.y, 0.0, viewport_size.y)
	)

	var dir := Vector2.ZERO
	if mouse_pos.x <= edge_margin:
		dir.x -= 1.0
	elif mouse_pos.x >= viewport_size.x - edge_margin:
		dir.x += 1.0

	if mouse_pos.y <= edge_margin:
		dir.y -= 1.0
	elif mouse_pos.y >= viewport_size.y - edge_margin:
		dir.y += 1.0

	if dir != Vector2.ZERO:
		position += dir.normalized() * pan_speed * delta
		if clamp_to_bounds:
			_apply_bounds_clamp()
	if Input.is_action_just_pressed("esc"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _apply_bounds_clamp() -> void:
	var half_view := (get_viewport_rect().size * 0.5) / zoom
	var min_x := world_min.x + half_view.x
	var max_x := world_max.x - half_view.x
	var min_y := world_min.y + half_view.y
	var max_y := world_max.y - half_view.y

	if min_x <= max_x:
		position.x = clampf(position.x, min_x, max_x)
	else:
		position.x = (world_min.x + world_max.x) * 0.5

	if min_y <= max_y:
		position.y = clampf(position.y, min_y, max_y)
	else:
		position.y = (world_min.y + world_max.y) * 0.5
