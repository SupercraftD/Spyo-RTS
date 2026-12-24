class_name Player extends Node2D

@export var world: World
@export var ui: UI

var team := 1

var vision_rect: Rect2i
var visible_cells: PackedInt64Array
var explored_cells: PackedInt64Array
var vision_cell_origin: Vector2
var vision_cell_x_step: Vector2
var vision_cell_y_step: Vector2
var building_memory: Dictionary[int, Dictionary] = {}
var building_memory_visuals: Dictionary[int, Building] = {}

var elevation_masks: Array[PackedInt64Array] = []
var max_elevation := 3

var spyleons = 1200

var ctrlgrps : Dictionary[String, Array]= {}

var upgrades : Dictionary[StringName, bool] = {}

class MovePing:
	var pos: Vector2
	var age: float = 0.0
	var duration: float = 0.35
	var red: bool
	func _init(p: Vector2, attack : bool) -> void:
		pos = p
		red = attack

class SelectionOverlay extends Node2D:
	var player: Player
	func _draw() -> void:
		if player == null:
			return
			
		var color := Color(0.919, 0.95, 0.371, 0.9)
		# Ring around each selected unit
		for u in player.selectedUnits:
			if is_instance_valid(u):
				
				if u is Building:
					var rect := Rect2(u.global_position,u.size)
					var local_rect := Rect2(to_local(rect.position), rect.size)
					draw_rect(local_rect, color, false, 2.0, true)
				else:
					var local_pos := to_local(u.global_position)
					var r := float(u.radius)  + 4.0
					draw_arc(local_pos, r, 0.0, TAU, 32, color, 2.0, true)

			
		# Expanding + fading right-click pings
		for ping in player._move_pings:
			var t := clampf(ping.age / ping.duration, 0.0, 1.0)
			var alpha := 1.0 - t
			var center := to_local(ping.pos)
			var outer_r := lerpf(4.0, 22.0, t)
			if not ping.red:
				draw_circle(center, lerpf(3.0, 6.0, 1.0 - t * 0.5), Color(0.844, 0.95, 0.379, alpha * 0.85))
				draw_arc(center, outer_r, 0.0, TAU, 28, Color(0.844, 0.95, 0.379, alpha), 2.0, true)
			else:
				draw_circle(center, lerpf(3.0, 6.0, 1.0 - t * 0.5), Color(0.844, 0.3, 0.1, alpha * 0.85))
				draw_arc(center, outer_r, 0.0, TAU, 28, Color(0.844, 0.3, 0.1, alpha), 2.0, true)
@export var ui_panel: Control

func _is_over_panel(panel: Control) -> bool:
	if panel == null or not panel.is_visible_in_tree():
		return false
	var mouse_pos := get_viewport().get_mouse_position()
	return panel.get_global_rect().has_point(mouse_pos)

var selectedUnits : Array[Entity] = []

var lmbDown = false
var lmbCorner = Vector2(-1,-1)
var dragPanel : Panel = Panel.new()

var _overlay : SelectionOverlay = SelectionOverlay.new()
var _move_pings : Array[MovePing] = []

var justClickedAbility = false

var pendingCommands : Array[Array] = []
var pendingCancels: Array[Array] = []

func _init(pTeam : int, pUiPanel : Panel, pWorld : World, pUi : UI):
	team = pTeam
	ui_panel = pUiPanel
	world = pWorld
	ui = pUi

func _ready():
	
	add_to_group("network_sync")
	
	vision_rect = world.tile_map.get_used_rect()

	var tm := world.tile_map
	vision_cell_origin = tm.to_global(tm.map_to_local(vision_rect.position))
	vision_cell_x_step = tm.to_global(tm.map_to_local(vision_rect.position + Vector2i(1, 0))) - vision_cell_origin
	vision_cell_y_step = tm.to_global(tm.map_to_local(vision_rect.position + Vector2i(0, 1))) - vision_cell_origin

	var cell_count := vision_rect.size.x * vision_rect.size.y
	visible_cells.resize((cell_count + 63) >> 6)
	explored_cells.resize((cell_count + 63) >> 6)
	
	for level in range(max_elevation + 1):
		var bits := PackedInt64Array()
		bits.resize((cell_count + 63) >> 6)
		elevation_masks.append(bits)

	for y in range(vision_rect.position.y, vision_rect.end.y):
		for x in range(vision_rect.position.x, vision_rect.end.x):
			var index := (y - vision_rect.position.y) * vision_rect.size.x + x - vision_rect.position.x
			var word := index >> 6
			var bit := 1 << (index & 63)
			for level in range(world.getElevation(Vector2i(x, y)), elevation_masks.size()):
				elevation_masks[level][word] |= bit
	
	dragPanel.top_level = true
	dragPanel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dragPanel.visible = false

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.844, 0.95, 0.379, 0.2) # translucent green fill
	style.border_color = Color(0.844, 0.95, 0.379, 0.85) # crisp green border
	style.set_border_width_all(2)
	dragPanel.add_theme_stylebox_override("panel", style)

	add_child(dragPanel)
	
	_overlay.top_level = true
	_overlay.z_index = 10
	_overlay.player = self
	add_child(_overlay)
	
	if ui != null:
		ui.ability_selected.connect(_on_ui_ability_selected)
		ui.production_cancel_requested.connect(_on_ui_production_cancel_requested)
		var minimap := ui.get_node_or_null("Panel/Minimap") as Minimap
		if minimap != null:
			minimap.setup(self)
func updateVision() -> void:
	visible_cells.fill(0)

	for unit: Unit in world.allUnits:
		if is_instance_valid(unit) and unit.team == team:
			_addVision(unit, unit.global_position)

	for building: Building in world.allBuildings:
		if is_instance_valid(building) and building.team == team:
			_addVision(building, building.global_position + Vector2(building.size) * 0.5)
	
	_updateBuildingMemory()

func _addVision(entity: Entity, origin: Vector2) -> void:
	if entity.vision <= 0:
		return

	var radius_sq := entity.vision * entity.vision
	var x_step_sq := vision_cell_x_step.length_squared()
	var normal := Vector2(-vision_cell_x_step.y, vision_cell_x_step.x) / sqrt(x_step_sq)
	var offset := origin - vision_cell_origin
	var row_distance := offset.dot(normal)
	var row_step := vision_cell_y_step.dot(normal)
	var elevation := world.getElevation(world.tile_map.local_to_map(world.tile_map.to_local(origin)))

	var first_y := maxi(vision_rect.position.y, vision_rect.position.y + ceili(minf((row_distance - entity.vision) / row_step, (row_distance + entity.vision) / row_step)))
	var last_y := mini(vision_rect.end.y - 1, vision_rect.position.y + floori(maxf((row_distance - entity.vision) / row_step, (row_distance + entity.vision) / row_step)))

	for y in range(first_y, last_y + 1):
		var row_center := vision_cell_origin + vision_cell_y_step * (y - vision_rect.position.y)
		var delta := origin - row_center
		var projection := delta.dot(vision_cell_x_step) / x_step_sq
		var perpendicular_sq := delta.length_squared() - projection * projection * x_step_sq

		if perpendicular_sq > radius_sq:
			continue

		var half_width := sqrt(maxf(0.0, radius_sq - perpendicular_sq) / x_step_sq)
		var first_x := maxi(vision_rect.position.x, vision_rect.position.x + ceili(projection - half_width))
		var last_x := mini(vision_rect.end.x - 1, vision_rect.position.x + floori(projection + half_width))

		if first_x > last_x:
			continue

		var first := (y - vision_rect.position.y) * vision_rect.size.x + first_x - vision_rect.position.x
		var last := first + last_x - first_x
		var first_word := first >> 6
		var last_word := last >> 6

		for word in range(first_word, last_word + 1):
			var mask := -1
			if word == first_word:
				mask &= -1 << (first & 63)
			if word == last_word and (last & 63) < 63:
				mask &= (1 << ((last & 63) + 1)) - 1

			var allowed := mask if entity.isFlying else mask & elevation_masks[elevation][word]
			visible_cells[word] |= allowed
			explored_cells[word] |= allowed

func isCellVisible(cell: Vector2i) -> bool:
	if not vision_rect.has_point(cell):
		return false

	var index := (cell.y - vision_rect.position.y) * vision_rect.size.x + cell.x - vision_rect.position.x
	return (visible_cells[index >> 6] & (1 << (index & 63))) != 0

func _isRectFootprintVisible(pos: Vector2, size: Vector2i) -> bool:
	var tm := world.tile_map
	var min_cell := tm.local_to_map(tm.to_local(pos))
	var max_cell := tm.local_to_map(tm.to_local(pos + Vector2(size) - Vector2.ONE * 0.001))

	for x in range(min_cell.x, max_cell.x + 1):
		for y in range(min_cell.y, max_cell.y + 1):
			var cell := Vector2i(x, y)
			if not vision_rect.has_point(cell):
				continue

			var index := (y - vision_rect.position.y) * vision_rect.size.x + x - vision_rect.position.x
			if (visible_cells[index >> 6] & (1 << (index & 63))) != 0:
				return true

	return false

func _updateBuildingMemory() -> void:
	for building in world.allBuildings:
		if not is_instance_valid(building) or building.team == team:
			continue

		var is_visible := _isRectFootprintVisible(building.global_position, building.size)

		if building.team != 0 and not is_visible:
			continue
		if building.team == 0 and building_memory.has(building.sim_id) and not is_visible:
			continue

		building_memory[building.sim_id] = {
			"unit_name": str(building.unitName),
			"position": building.global_position,
			"size": building.size,
			"team": building.team,
			"finished": building.finished
		}

	for id in building_memory.keys():
		if world.entities_by_id.has(id):
			continue
		var memory: Dictionary = building_memory[id]
		if _isRectFootprintVisible(memory.position, memory.size):
			building_memory.erase(id)


func isVisible(pos: Vector2) -> bool:
	var cell := world.tile_map.local_to_map(world.tile_map.to_local(pos))
	return isCellVisible(cell)

func isExplored(pos: Vector2) -> bool:
	var cell := world.tile_map.local_to_map(world.tile_map.to_local(pos))
	if not vision_rect.has_point(cell):
		return false

	var index := (cell.y - vision_rect.position.y) * vision_rect.size.x + cell.x - vision_rect.position.x
	return (explored_cells[index >> 6] & (1 << (index & 63))) != 0

func _process(_delta: float):
	if lmbDown:
		var curr := get_global_mouse_position()
		var top_left := Vector2(minf(lmbCorner.x, curr.x), minf(lmbCorner.y, curr.y))
		var box_size := (curr - lmbCorner).abs()
		dragPanel.global_position = top_left
		dragPanel.size = box_size
		dragPanel.visible = true
	else:
		dragPanel.visible = false
	
	var any_ping := false
	for i in range(_move_pings.size() - 1, -1, -1):
		_move_pings[i].age += _delta
		if _move_pings[i].age >= _move_pings[i].duration:
			_move_pings.remove_at(i)
		else:
			any_ping = true

	if not selectedUnits.is_empty() or any_ping:
		_overlay.queue_redraw()
	elif _overlay.is_inside_tree():
		_overlay.queue_redraw()
	
	if ui != null:
		for unit in world.allUnits:
			if is_instance_valid(unit) and not unit.is_queued_for_deletion() and unit.team != team:
				unit.visible = isVisible(unit.global_position)
		for building in world.allBuildings:
			if not is_instance_valid(building) or building.is_queued_for_deletion() or building.team == team:
				continue
			building.visible = _isRectFootprintVisible(building.global_position, building.size)
		_updateBuildingMemoryVisuals()
		for projectile in world.allProjectiles:
			if is_instance_valid(projectile) and not projectile.is_queued_for_deletion():
				projectile.visible = isVisible(projectile.global_position)

func _updateBuildingMemoryVisuals() -> void:
	for id in building_memory_visuals.keys():
		var memory: Dictionary = building_memory.get(id, {})
		var visual: Building = building_memory_visuals[id]

		if memory.is_empty() or _isRectFootprintVisible(memory.position, memory.size):
			visual.visible = false
			visual.queue_free()
			building_memory_visuals.erase(id)
			continue

		visual.global_position = memory.position
		visual.size = memory.size
		visual.finished = memory.finished
		visual.self_modulate = Color.WHITE if memory.finished else Color.BLACK

	for id in building_memory:
		var memory: Dictionary = building_memory[id]
		if _isRectFootprintVisible(memory.position, memory.size) or building_memory_visuals.has(id):
			continue

		var scene := Registry.getPackedScene(memory.unit_name)
		assert(scene != null, "Missing building scene: " + memory.unit_name)

		var visual := scene.instantiate() as Building
		visual.name = "Memory_%d" % id
		visual.process_mode = Node.PROCESS_MODE_DISABLED
		visual.team = memory.team
		visual.unitName = StringName(memory.unit_name)
		visual.size = memory.size
		visual.finished = memory.finished
		visual.modulate = Color.WHITE if memory.finished else Color.BLACK
		if visual.modulate == Color.WHITE:
			visual.modulate = Color(1.0, 0.502, 0.388, 1.0) if memory.team != 0 else Color.WHITE

		get_parent().get_node("Everything").add_child(visual)
		visual.global_position = memory.position
		building_memory_visuals[id] = visual


func _get_local_input() -> Dictionary:
	var inputs = {}
	if Input.is_action_just_pressed("right_click"):
		if not _is_over_panel(ui_panel) and selectedUnits.size()>0:
			inputs.rmb = get_global_mouse_position()
			handle_right_click(inputs.rmb)
	
	if pending_building != null:
		pending_building.global_position = get_global_mouse_position() - pending_building.size/2.0
		if world.validBuildingSpot(pending_building.global_position, pending_building.size, team):
			pending_building.modulate = Color.GREEN 
		else:
			pending_building.modulate = Color.RED
	
	if Input.is_action_just_pressed("left_click"):
		
		if pending_building == null:
			handle_world_click(get_global_mouse_position())
			
			if not _is_over_panel(ui_panel):
				lmbDown = true
				lmbCorner = get_global_mouse_position()
		elif world.validBuildingSpot(pending_building.global_position, pending_building.size, team):
			handle_world_click(pending_building.global_position)
			lmbDown = true
			lmbCorner = get_global_mouse_position()
	if not Input.is_action_pressed("left_click"):
		if lmbDown:
			
			if not justClickedAbility:
				var box = [lmbCorner.x, lmbCorner.y, get_global_mouse_position().x, get_global_mouse_position().y]
				var min_x := minf(box[0], box[2])
				var max_x := maxf(box[0], box[2])
				var min_y := minf(box[1], box[3])
				var max_y := maxf(box[1], box[3])

				var selected: Array[Entity] = []
				for u in world.allUnits:
					if u.team != team: continue
					var p: Vector2 = u.global_position
					var r: float = u.radius
					var closest := Vector2(
						clampf(p.x, min_x, max_x),
						clampf(p.y, min_y, max_y)
					)
					if p.distance_squared_to(closest) <= r * r:
						selected.append(u)
						
				var sel_rect := Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x, max_y - min_y))
				for b in world.allBuildings:
					if b.team != team: continue
					var b_size := Vector2(b.size)
					var b_rect := Rect2(b.global_position, b_size)
					if sel_rect.intersects(b_rect):
						selected.append(b)
				
				processNewSelection(selected)
				
				cancel_pending_ability()
			else:
				justClickedAbility = false
		lmbDown = false
	
	if Input.is_action_just_pressed("esc"):
		cancel_pending_ability()
	
	if Input.is_action_just_pressed("whole_army"):
		var selected : Array[Entity] = []
		for i in world.allUnits:
			if is_instance_valid(i) and i.team == team and i.armyUnit:
				selected.append(i)
		selectedUnits = selected
	
	for cgrp in "123456789":
		if Input.is_action_pressed("ctrl") and Input.is_action_just_pressed(cgrp):
			var ids: Array[int] = []
			for unit in selectedUnits:
				if is_instance_valid(unit):
					ids.append(unit.sim_id)
			ctrlgrps[cgrp] = ids
		elif Input.is_action_just_pressed(cgrp) and not ctrlgrps.get(cgrp, []).is_empty():
			var group: Array[Entity] = []
			for id in ctrlgrps[cgrp]:
				var unit: Entity = world.entities_by_id.get(id)
				if is_instance_valid(unit) and unit.team == team:
					group.append(unit)
			selectedUnits = group
	
	
	var cmdlist : Array[Array] = pendingCommands.duplicate(true)
	
	for i in cmdlist:
		
		if len(i[2])>0:
		
			var abilityidx = i[2][0].abilities.find(i[1])
			i[1] = abilityidx
			
			var ids = []
			for unit in i[2]:
				ids.append(unit.sim_id)
			i[2] = ids
		
		
	pendingCommands = []
	
	var cancellist : Array[Array] = pendingCancels.duplicate(true)
	
	for i in cancellist:
		i[1] = i[1].sim_id
	pendingCommands = []
	
	pendingCancels = []
	
	return {
		"cmds": cmdlist,
		"cancels":cancellist
	}

func handle_right_click(pos: Vector2) -> void:
	if selectedUnits.is_empty(): return
	_move_pings.append(MovePing.new(pos, false))
	var first := selectedUnits[0]
	var ma := first.abilities.find_custom(func(x): return x.takesRightClick)
	if ma != -1:
		pendingCommands.append([team, first.abilities[ma], selectedUnits, {targetPos = pos}, false if Input.is_action_pressed("chain_commands") else first.abilities[ma].defaultClear])

func processNewSelection(selected : Array[Entity], withinSelectionOnly = false):
	if Input.is_action_pressed("ctrl"):
		if len(selected)==1:
			var targetType = selected[0]
			selected = []
			
			if not withinSelectionOnly:
				for x in world.allUnits:
					if x.team != targetType.team or x.unitName != targetType.unitName: continue
					if not get_viewport().get_visible_rect().has_point(get_viewport().get_canvas_transform() * x.global_position):
						continue
					selected.append(x)
				for x in world.allBuildings:
					if x.team != targetType.team or x.unitName != targetType.unitName: continue
					if not get_viewport().get_visible_rect().has_point(get_viewport().get_canvas_transform() * x.global_position):
						continue
					selected.append(x)
			else:
				for x in selectedUnits:
					if x.team != targetType.team or x.unitName != targetType.unitName: continue
					selected.append(x)
	
	if Input.is_action_pressed("shift"):
		for i in selected:
			if i in selectedUnits:
				selectedUnits.erase(i)
			else:
				selectedUnits.append(i)
	else:
		selectedUnits = selected


func _network_process(input: Dictionary) -> void:
	
	if not input.has("cmds") or not input.has("cancels"):
		push_error("Invalid input for %s | Authority: %d | Local peer: %d | Sync peers: %s | Input: %s" % [
			get_path(),
			get_multiplayer_authority(),
			multiplayer.get_unique_id(),
			str(SyncManager.get_player_peer_ids()),
			str(input)
		])
		return

	
	
	#print(input)
	world.runPlayerCmds(input)


var pending_ability: Ability = null
var pending_building : Building = null

func _on_ui_ability_selected(ability: Ability) -> void:
	if ability == null or selectedUnits.is_empty() or world == null:
		return
	
	cancel_pending_ability()
	
	var first := selectedUnits[0]
	var prompt_type = ability.requiredPrompt(first, world)

	if prompt_type == Ability.PROMPTS.NONE:
		pending_ability = null
		pendingCommands.append([team, ability, selectedUnits, {}, false if Input.is_action_pressed("chain_commands") else ability.defaultClear])
	elif prompt_type == Ability.PROMPTS.POSITION:
		ui.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		pending_ability = ability
	elif prompt_type == Ability.PROMPTS.BUILDING:
		ui.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		pending_ability = ability
		pending_building = Registry.getPackedScene(ability.buildingScene).instantiate()
		add_child(pending_building)

func handle_world_click(world_pos: Vector2) -> void:
	if pending_ability == null or world == null:
		return
	_move_pings.append(MovePing.new(world_pos, pending_ability is AttackAbility))
	
	
	var ability := pending_ability
	if ui != null and not ui.canAffordAbility(ability):
		return
	if len(selectedUnits) <= 0 or selectedUnits[0].abilities.find(ability) == -1:
		return
	
	if not Input.is_action_pressed("chain_commands"):
		ui.mouse_default_cursor_shape = Control.CURSOR_ARROW
		pending_ability = null
	
		if pending_building != null:
			pending_building.queue_free()
		pending_building = null
	pendingCommands.append([team, ability, selectedUnits, { "targetPos": world_pos }, false if Input.is_action_pressed("chain_commands") else ability.defaultClear])
	justClickedAbility = true

func cancel_pending_ability() -> void:
	pending_ability = null

	if is_instance_valid(pending_building):
		pending_building.queue_free()

	pending_building = null
	ui.mouse_default_cursor_shape = Control.CURSOR_ARROW

func _on_ui_production_cancel_requested(building: Entity, queue_index: int) -> void:
	if building == null or not is_instance_valid(building) or world == null:
		return
	pendingCancels.append([team, building, queue_index])

func _predict_remote_input(previous_input: Dictionary,ticks_since_real_input: int) -> Dictionary:
	return {
		"cmds": [],
		"cancels": []
	}
func _save_state() -> Dictionary:
	return {
		"spyleons": spyleons,
		"upgrades": upgrades.duplicate(true),
		"visible_cells": visible_cells.duplicate(),
		"explored_cells": explored_cells.duplicate(),
		"building_memory": building_memory.duplicate(true),
	}


func _load_state(state: Dictionary) -> void:
	spyleons = state.spyleons
	upgrades = state.upgrades.duplicate(true)
	visible_cells = state.visible_cells.duplicate()
	explored_cells = state.explored_cells.duplicate()
	building_memory = state.building_memory.duplicate(true)
