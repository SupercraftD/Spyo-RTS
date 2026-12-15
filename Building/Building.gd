@abstract class_name Building extends Entity

@export var size : Vector2i = Vector2i(64,64)
@export var rallyPoint : Vector2
@export var isProducer := false

signal construction_started(building: Building)
signal destroyed(building: Building)

var finished := false

var construction_progress := 0
var construction_time := 600

var construction_bar : ProgressBar


func construct(world : World) -> void:
	construction_started.emit(self)

	finished = false
	construction_progress = 0
	self_modulate = Color.BLACK
	hp = 1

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
	self_modulate = Color.WHITE
	hp = maxhp

	if is_instance_valid(construction_bar):
		construction_bar.queue_free()

	construction_bar = null


func _on_destroyed() -> void:
	destroyed.emit(self)
