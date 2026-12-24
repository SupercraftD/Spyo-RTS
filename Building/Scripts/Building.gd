@abstract class_name Building extends Entity

@export var size : Vector2i = Vector2i(64,64)
@export var rallyPoint : Vector2
var train_unit_spawn_counter: int = 0

signal construction_started(building: Building)
signal destroyed(building: Building)
signal construction_finished(building : Building)

var finished := false

var construction_progress := 0
var construction_time := 600

var construction_bar : ProgressBar

var realvision

func construct(world : World) -> void:
	construction_started.emit(self)

	finished = false
	construction_progress = 0
	modulate = Color.BLACK
	hp = 1
	realvision = vision
	vision = 0
	
	_create_construction_bar()
	

func _create_construction_bar() -> void:
	var bar_width := minf(maxf(float(size.x) - 8.0, 48.0), 120.0)

	construction_bar = ProgressBar.new()
	construction_bar.name = "ConstructionProgress"

	construction_bar.min_value = 0
	construction_bar.max_value = construction_time
	construction_bar.value = construction_progress
	construction_bar.show_percentage = false

	construction_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	construction_bar.focus_mode = Control.FOCUS_NONE

	construction_bar.top_level = true
	construction_bar.global_position = global_position + Vector2((size.x - bar_width) / 2.0, -14.0)
	construction_bar.size = Vector2(bar_width, 8.0)
	construction_bar.z_index = 10

	# Keep the bar visible while the building itself is darkened.
	construction_bar.self_modulate = Color.WHITE

	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.08, 0.08, 0.08, 0.9)
	background.set_corner_radius_all(3)

	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.74, 0.8, 0.347, 1.0)
	fill.set_corner_radius_all(3)

	construction_bar.add_theme_stylebox_override("background", background)
	construction_bar.add_theme_stylebox_override("fill", fill)

	add_child(construction_bar)


func advance_construction() -> void:
	assert(not finished)

	construction_progress += 1
	construction_progress = mini(construction_progress, construction_time)
	
	hp = int((float(construction_progress)/construction_time) * maxhp)

	if is_instance_valid(construction_bar):
		construction_bar.max_value = construction_time
		construction_bar.value = construction_progress
		construction_bar.self_modulate = Color.WHITE
	if construction_progress >= construction_time:
		finish()


func finish() -> void:
	finished = true
	modulate = Color.WHITE

	var pteam := 2 if multiplayer.get_unique_id() != 1 else 1
	if team != pteam and team != 0:
		modulate = Color(1.0, 0.502, 0.388, 1.0)
	
	hp = maxhp
	vision = realvision

	if is_instance_valid(construction_bar):
		construction_bar.queue_free()

	construction_bar = null
	
	construction_finished.emit(self)


func _on_destroyed() -> void:
	destroyed.emit(self)

func _save_state() -> Dictionary:
	var state := super._save_state()
	state.finished = finished
	state.construction_progress = construction_progress
	state.construction_time = construction_time
	state.rallyPoint = rallyPoint
	state.train_unit_spawn_counter = train_unit_spawn_counter
	return state


func _load_state(state: Dictionary) -> void:
	super._load_state(state)

	finished = state.finished
	construction_progress = state.construction_progress
	construction_time = state.construction_time
	rallyPoint = state.rallyPoint
	train_unit_spawn_counter = state.train_unit_spawn_counter
	_sync_construction_bar()

func _sync_construction_bar() -> void:
	if finished:
		if is_instance_valid(construction_bar):
			construction_bar.queue_free()

		construction_bar = null
		return

	if not is_instance_valid(construction_bar) or construction_bar.is_queued_for_deletion():
		_create_construction_bar()

	var bar_width := minf(maxf(float(size.x) - 8.0, 48.0), 120.0)

	construction_bar.max_value = construction_time
	construction_bar.value = construction_progress
	construction_bar.global_position = global_position + Vector2((size.x - bar_width) / 2.0, -14.0)
