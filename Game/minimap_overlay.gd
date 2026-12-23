
extends Control

var minimap: Minimap
var dragging := false
var refresh_timer := 0.0


func setup(owner: Minimap) -> void:
	minimap = owner
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()


func _process(delta: float) -> void:
	if minimap == null or minimap.myplayer == null:
		return

	refresh_timer -= delta
	if refresh_timer <= 0.0:
		refresh_timer = 0.05
		queue_redraw()

	if dragging and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		dragging = false


func _draw() -> void:
	if minimap == null or minimap.myplayer == null or minimap.map_rect.size.x <= 0:
		return

	_drawFog()
	_drawEntities()
	_drawCamera()
	draw_rect(minimap.map_rect, Color(0.65, 0.65, 0.65), false, 1.0)


func _drawFog() -> void:
	var player := minimap.myplayer
	var rect := player.vision_rect
	var tm := player.world.tile_map
	var half := Vector2(tm.tile_set.tile_size) * 0.5

	for y in range(rect.position.y, rect.end.y):
		var first_x := rect.position.x
		var state := _getCellState((y - rect.position.y) * rect.size.x)

		for x in range(rect.position.x + 1, rect.end.x):
			var index := (y - rect.position.y) * rect.size.x + x - rect.position.x
			var next_state := _getCellState(index)

			if next_state != state:
				_drawFogRun(tm, half, first_x, x - 1, y, state)
				first_x = x
				state = next_state

		_drawFogRun(tm, half, first_x, rect.end.x - 1, y, state)


func _getCellState(index: int) -> int:
	var player := minimap.myplayer
	var mask := 1 << (index & 63)

	if (player.visible_cells[index >> 6] & mask) != 0:
		return 0
	if (player.explored_cells[index >> 6] & mask) != 0:
		return 1
	return 2


func _drawFogRun(tm: TileMapLayer, half: Vector2, first_x: int, last_x: int, y: int, state: int) -> void:
	if state == 0:
		return

	var first := tm.to_global(tm.map_to_local(Vector2i(first_x, y)) - half)
	var last := tm.to_global(tm.map_to_local(Vector2i(last_x, y)) + half)
	var p1 := minimap.worldToMinimap(first)
	var p2 := minimap.worldToMinimap(last)

	draw_rect(Rect2(p1, p2 - p1), Color(0, 0, 0, 0.58) if state == 1 else Color(0, 0, 0, 0.78))


func _drawEntities() -> void:
	var player := minimap.myplayer
	var world := player.world

	for unit: Unit in world.allUnits:
		if not is_instance_valid(unit) or unit.is_queued_for_deletion():
			continue
		if unit.team != player.team and not player.isVisible(unit.global_position):
			continue

		var pos := minimap.worldToMinimap(unit.global_position)
		var color := Color(0.25, 0.95, 0.4) if unit.team == player.team else Color(1.0, 0.25, 0.2)
		draw_circle(pos, 2.0, color)

		if unit in player.selectedUnits:
			draw_arc(pos, 4.0, 0.0, TAU, 16, Color.WHITE, 1.0)

	for building: Building in world.allBuildings:
		if not is_instance_valid(building) or building.is_queued_for_deletion():
			continue
		if building.team != player.team and not player._isRectFootprintVisible(building.global_position, building.size):
			continue

		var color := Color(0.25, 0.95, 0.4) if building.team == player.team else Color(1.0, 0.25, 0.2)
		if building.team == 0:
			color = Color(0.8, 0.8, 0.8)
		_drawBuildingMarker(building.global_position, building.size, color)

	for id in player.building_memory:
		var memory: Dictionary = player.building_memory[id]
		if player._isRectFootprintVisible(memory.position, memory.size):
			continue

		var color := Color(1.0, 0.25, 0.2, 0.5) if memory.team != 0 else Color(0.8, 0.8, 0.8, 0.5)
		_drawBuildingMarker(memory.position, memory.size, color)


func _drawBuildingMarker(pos: Vector2, size: Vector2i, color: Color) -> void:
	var p1 := minimap.worldToMinimap(pos)
	var p2 := minimap.worldToMinimap(pos + Vector2(size))
	var top_left := p1.min(p2)
	var marker := Rect2(top_left, p1.max(p2) - top_left)
	
	if marker.size.x < 3.0:
		marker.position.x -= (3.0 - marker.size.x) * 0.5
		marker.size.x = 3.0
	if marker.size.y < 3.0:
		marker.position.y -= (3.0 - marker.size.y) * 0.5
		marker.size.y = 3.0

	draw_rect(marker, color)


func _drawCamera() -> void:
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return

	var world_size := camera.get_viewport().get_visible_rect().size / camera.zoom
	var center := camera.get_screen_center_position()
	var p1 := minimap.worldToMinimap(center - world_size * 0.5)
	var p2 := minimap.worldToMinimap(center + world_size * 0.5)
	var camera_rect := Rect2(p1.min(p2), p1.max(p2) - p1.min(p2)).intersection(minimap.map_rect)

	if camera_rect.size.x > 0 and camera_rect.size.y > 0:
		draw_rect(camera_rect, Color.WHITE, false, 1.0)


func _gui_input(event: InputEvent) -> void:
	if minimap == null or minimap.myplayer == null:
		return

	var player := minimap.myplayer

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				dragging = false
				if minimap.map_rect.has_point(event.position):
					if player.pending_ability != null and not player.selectedUnits.is_empty() and player.pending_ability.requiredPrompt(player.selectedUnits[0], player.world) == Ability.PROMPTS.POSITION:
						player.handle_world_click(minimap.minimapToWorld(event.position))
					else:
						dragging = true
						_moveCamera(event.position)
			else:
				dragging = false
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and minimap.map_rect.has_point(event.position):
			player.handle_right_click(minimap.minimapToWorld(event.position))
			accept_event()
	elif event is InputEventMouseMotion and dragging:
		_moveCamera(event.position)
		accept_event()


func _moveCamera(pos: Vector2) -> void:
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return

	var target := minimap.minimapToWorld(pos)
	var bounds := minimap.map_bounds
	var half_view := camera.get_viewport().get_visible_rect().size / camera.zoom * 0.5

	if bounds.size.x <= half_view.x * 2.0:
		target.x = bounds.get_center().x
	else:
		target.x = clampf(target.x, bounds.position.x + half_view.x, bounds.end.x - half_view.x)

	if bounds.size.y <= half_view.y * 2.0:
		target.y = bounds.get_center().y
	else:
		target.y = clampf(target.y, bounds.position.y + half_view.y, bounds.end.y - half_view.y)

	camera.global_position = target
