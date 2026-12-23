
class_name Minimap extends Control

@onready var map_preview: TextureRect = $MapPreview
@onready var overlay: Control = $MinimapOverlay

var myplayer: Player
var map_bounds: Rect2
var map_rect: Rect2
var preview_viewport: SubViewport


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	map_preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	map_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE

	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.call("setup", self)


func setup(player: Player) -> void:
	myplayer = player
	_updateMapBounds()
	_createMapPreview()
	_updateMapRect()
	overlay.queue_redraw()


func _updateMapBounds() -> void:
	var tm := myplayer.world.tile_map
	var used := tm.get_used_rect()
	if used.size == Vector2i.ZERO:
		return

	var half := Vector2(tm.tile_set.tile_size) * 0.5
	var first := tm.map_to_local(used.position)
	var last := tm.map_to_local(used.end - Vector2i.ONE)

	var corners := [
		tm.to_global(first - half),
		tm.to_global(first + Vector2(half.x, -half.y)),
		tm.to_global(last + half),
		tm.to_global(last + Vector2(-half.x, half.y))
	]

	var min_pos: Vector2 = corners[0]
	var max_pos: Vector2 = corners[0]

	for point: Vector2 in corners:
		min_pos = min_pos.min(point)
		max_pos = max_pos.max(point)

	map_bounds = Rect2(min_pos, max_pos - min_pos)


func _createMapPreview() -> void:
	var source := myplayer.world.tile_map

	if is_instance_valid(preview_viewport):
		preview_viewport.queue_free()

	preview_viewport = SubViewport.new()
	preview_viewport.name = "MapSnapshot"
	preview_viewport.transparent_bg = false
	preview_viewport.world_2d = World2D.new()

	var preview_scale := 1024.0 / maxf(map_bounds.size.x, map_bounds.size.y)
	var preview_size := map_bounds.size * preview_scale
	preview_viewport.size = Vector2i(
		maxi(2, roundi(preview_size.x)),
		maxi(2, roundi(preview_size.y))
	)

	var canvas_transform := Transform2D()
	canvas_transform.x = Vector2(float(preview_viewport.size.x) / map_bounds.size.x, 0)
	canvas_transform.y = Vector2(0, float(preview_viewport.size.y) / map_bounds.size.y)
	canvas_transform.origin = Vector2(
		-map_bounds.position.x * canvas_transform.x.x,
		-map_bounds.position.y * canvas_transform.y.y
	)
	preview_viewport.canvas_transform = canvas_transform
	preview_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(preview_viewport)

	var preview_map := TileMapLayer.new()
	preview_map.tile_set = source.tile_set
	preview_map.tile_map_data = source.tile_map_data
	preview_map.transform = source.global_transform
	preview_map.texture_filter = source.texture_filter
	preview_map.modulate = source.modulate
	preview_map.self_modulate = source.self_modulate
	preview_map.collision_enabled = false
	preview_map.navigation_enabled = false
	preview_map.occlusion_enabled = false
	preview_map.y_sort_enabled = source.y_sort_enabled
	preview_map.y_sort_origin = source.y_sort_origin
	preview_map.x_draw_order_reversed = source.x_draw_order_reversed

	preview_viewport.add_child(preview_map)
	preview_map.update_internals()

	map_preview.texture = preview_viewport.get_texture()
	preview_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _updateMapRect() -> void:
	if map_bounds.size.x <= 0 or map_bounds.size.y <= 0:
		return

	var scale := minf(size.x / map_bounds.size.x, size.y / map_bounds.size.y)
	var draw_size := map_bounds.size * scale
	map_rect = Rect2((size - draw_size) * 0.5, draw_size)


func worldToMinimap(pos: Vector2) -> Vector2:
	return map_rect.position + (pos - map_bounds.position) / map_bounds.size * map_rect.size


func minimapToWorld(pos: Vector2) -> Vector2:
	return map_bounds.position + (pos - map_rect.position) / map_rect.size * map_bounds.size


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready():
		_updateMapRect()
		overlay.queue_redraw()
