class_name UI extends Control

signal production_cancel_requested(building: Entity, queue_index: int)
signal ability_selected(ability: Ability)

class ControlGroupSlot extends Panel:
	var icon_rect: TextureRect
	var number_label: Label
	var count_label: Label
	var normal_style: StyleBoxFlat
	var active_style: StyleBoxFlat
	var active := false

	func _init(key: String) -> void:
		custom_minimum_size = Vector2(48, 48)

		normal_style = StyleBoxFlat.new()
		normal_style.bg_color = Color(0.08, 0.08, 0.08, 0.9)
		normal_style.border_color = Color(0.4, 0.4, 0.4)
		normal_style.set_border_width_all(1)
		normal_style.set_corner_radius_all(3)

		active_style = normal_style.duplicate()
		active_style.border_color = Color(0.919, 0.95, 0.371)
		active_style.set_border_width_all(2)
		add_theme_stylebox_override("panel", normal_style)

		icon_rect = TextureRect.new()
		icon_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon_rect.offset_left = 6
		icon_rect.offset_top = 6
		icon_rect.offset_right = -6
		icon_rect.offset_bottom = -6
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(icon_rect)

		number_label = Label.new()
		number_label.text = key
		number_label.position = Vector2(3, 0)
		number_label.add_theme_font_size_override("font_size", 11)
		number_label.add_theme_constant_override("outline_size", 4)
		number_label.add_theme_color_override("font_outline_color", Color.BLACK)
		number_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(number_label)

		count_label = Label.new()
		count_label.anchor_left = 1.0
		count_label.anchor_top = 1.0
		count_label.anchor_right = 1.0
		count_label.anchor_bottom = 1.0
		count_label.offset_left = -26
		count_label.offset_top = -19
		count_label.offset_right = -3
		count_label.offset_bottom = -1
		count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count_label.add_theme_font_size_override("font_size", 12)
		count_label.add_theme_constant_override("outline_size", 4)
		count_label.add_theme_color_override("font_outline_color", Color.BLACK)
		count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(count_label)

	func update(members: Array[Entity], selected: Array[Entity]) -> void:
		icon_rect.texture = members[0].icon if not members.is_empty() else null
		count_label.text = str(members.size()) if not members.is_empty() else ""

		var new_active := not members.is_empty() and members.size() == selected.size()
		if new_active:
			for unit in selected:
				if not members.has(unit):
					new_active = false
					break

		if active != new_active:
			active = new_active
			add_theme_stylebox_override("panel", active_style if active else normal_style)

class UnitSlot extends Button:
	var texture_rect: TextureRect
	var name_label: Label
	func _init(tex: Texture2D, unit_name: String) -> void:
		custom_minimum_size = Vector2(64, 76)

		tooltip_text = unit_name
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

		var vbox := VBoxContainer.new()
		vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
		add_child(vbox)
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		
		texture_rect = TextureRect.new()
		texture_rect.texture = tex
		texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		texture_rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		texture_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vbox.add_child(texture_rect)

		#name_label = Label.new()
		#name_label.text = unit_name
		#name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		#name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		#vbox.add_child(name_label)

class AbilitySlot extends Button:
	var active_indicator: Panel
	var _ability: Ability

	func _init(ability: Ability, action_name: String = "") -> void:
		_ability = ability
		custom_minimum_size = Vector2(56, 56)
		if ability == null:
			flat = true
			disabled = true
			return
		icon = ability.icon	
		expand_icon = true
		tooltip_text = ability.name if "name" in ability and ability.name != "" else ability.get_class()

		var hotkey_text := _get_action_key_label(action_name)
		if hotkey_text != "":
			var lbl := Label.new()
			lbl.text = hotkey_text
			lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lbl.position = Vector2(4, 2)
			lbl.add_theme_font_size_override("font_size", 18)
			lbl.add_theme_color_override("font_outline_color", Color.BLACK)
			lbl.add_theme_constant_override("outline_size", 5)
			add_child(lbl)

		active_indicator = Panel.new()
		active_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
		active_indicator.anchor_left = 0.0
		active_indicator.anchor_top = 0.0
		active_indicator.anchor_right = 1.0
		active_indicator.anchor_bottom = 1.0
		active_indicator.offset_left = 0.0
		active_indicator.offset_top = 0.0
		active_indicator.offset_right = 0.0
		active_indicator.offset_bottom = 0.0
		active_indicator.visible = false

		var style := StyleBoxFlat.new()
		style.bg_color = Color(1.0, 0.85, 0.2, 0.12)
		style.border_color = Color(1.0, 0.85, 0.2, 0.95)
		style.set_border_width_all(3)
		style.set_corner_radius_all(4)
		active_indicator.add_theme_stylebox_override("panel", style)
		add_child(active_indicator)
		
		if ability is ProduceAbility or ability is BuildAbility:
			var cost_label := Label.new()
			cost_label.text = str(ability.cost)
			cost_label.anchor_left = 1.0
			cost_label.anchor_top = 1.0
			cost_label.anchor_right = 1.0
			cost_label.anchor_bottom = 1.0
			cost_label.offset_left = -30
			cost_label.offset_top = -18
			cost_label.offset_right = -3
			cost_label.offset_bottom = -1
			cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			cost_label.add_theme_font_size_override("font_size", 12)
			cost_label.add_theme_color_override("font_outline_color", Color.BLACK)
			cost_label.add_theme_constant_override("outline_size", 4)
			cost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(cost_label)

	func set_active_ability(active: Ability) -> void:
		if active_indicator:
			active_indicator.visible = _ability != null and active != null and _ability == active

	func update_unlocked(unit: Entity, world: World) -> void:
		if _ability == null:
			return
		var unlocked := _ability.unlocked(unit, world)
		#disabled = not unlocked
		modulate = Color.WHITE if unlocked else Color(0.413, 0.413, 0.413, 0.612)
		
		var missing := get_missing_prereqs(_ability, unit, world)
		tooltip_text = _ability.name if "name" in _ability and _ability.name != "" else _ability.get_class()
		if not unlocked:
			tooltip_text += "\nRequires:\n- " + "\n- ".join(missing) if not missing.is_empty() else "\nRequirements not met"

	static func get_missing_prereqs(ability: Ability, unit: Entity, world: World) -> PackedStringArray:
		var missing := PackedStringArray()
		if "prereqs" in ability:
			var player := world.getMyPlayer(unit.team)
			for prereq in ability.prereqs:
				if not player.upgrades.get(prereq, false):
					missing.append(prereq.capitalize())
		return missing
	
	static func _get_action_key_label(action_name: String) -> String:
		if action_name == "" or not InputMap.has_action(action_name):
			return ""
		for ev in InputMap.action_get_events(action_name):
			if ev is InputEventKey:
				var key_ev := ev as InputEventKey
				var code := key_ev.physical_keycode if key_ev.keycode == KEY_NONE else key_ev.keycode
				return OS.get_keycode_string(code)
		return ""

class QueueSlot extends Button:
	var icon_rect: TextureRect
	func _init(ability: Ability) -> void:
		custom_minimum_size = Vector2(44, 44)

		icon_rect = TextureRect.new()
		icon_rect.texture = ability.icon if ability != null and "icon" in ability else null
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

		icon_rect.anchor_left = 0.0
		icon_rect.anchor_top = 0.0
		icon_rect.anchor_right = 1.0
		icon_rect.anchor_bottom = 1.0
		icon_rect.offset_left = 4.0
		icon_rect.offset_top = 4.0
		icon_rect.offset_right = -4.0
		icon_rect.offset_bottom = -4.0

		tooltip_text = ability.name if ability != null and "name" in ability and ability.name != "" else ""
		add_child(icon_rect)

@onready var unit_grid: GridContainer = $Panel/ScrollContainer/UnitGrid
@onready var ability_grid: GridContainer = $Panel/AbilityGrid
@onready var production_panel: Control = $Panel/Production
@onready var production_hbox: HBoxContainer = $Panel/Production/ScrollContainer/HBoxContainer
@onready var production_bar: ProgressBar = $Panel/Production/ProgressBar
@onready var control_groups: HBoxContainer = $Panel/ControlGroups

@onready var unit_scroll: Control = $Panel/ScrollContainer
@onready var entity_details: Control = $Panel/EntityDetails
@onready var entity_icon: TextureRect = $Panel/EntityDetails/DetailsRow/Icon
@onready var entity_name: Label = $Panel/EntityDetails/DetailsRow/Stats/Name
@onready var entity_health: Label = $Panel/EntityDetails/DetailsRow/Stats/Health
@onready var entity_health_bar: ProgressBar = $Panel/EntityDetails/DetailsRow/Stats/HealthBar
@onready var cells: HBoxContainer = $Panel/EntityDetails/DetailsRow/Stats/Cells
@onready var cell_template: PanelContainer = $Panel/EntityDetails/DetailsRow/Stats/Cells/CellTemplate

@onready var error_dialog : Label  = $Error
var error_timer : float = 0

var _last_detail_entity: Entity
var group_slots: Array[ControlGroupSlot] = []

const HOTKEY_ACTIONS: PackedStringArray = [
	"grid_0", "grid_1", "grid_2", "grid_3", "grid_4",
	"grid_5", "grid_6", "grid_7", "grid_8", "grid_9",
]
var _grid_abilities: Array[Ability] = []

var myplayer: Player

var _last_units: Array[Entity] = []
var _last_queue_key: String = ""

func _ready() -> void:
	if production_panel:
		production_panel.visible = false
	if production_bar:
		production_bar.min_value = 0.0
		production_bar.max_value = 1.0
		production_bar.value = 0.0
	
	var army_key := AbilitySlot._get_action_key_label("whole_army")
	group_slots.append(ControlGroupSlot.new(army_key if army_key != "" else "A"))
	control_groups.add_child(group_slots[0])

	for i in range(9):
		var slot := ControlGroupSlot.new(str(i + 1))
		group_slots.append(slot)
		control_groups.add_child(slot)

func _process(_delta: float) -> void:
	if myplayer == null:
		return
	$Panel/Spyleons.text = "Spyleons: " + str(myplayer.spyleons)
	var current : Array[Entity] =[]
	for unit in myplayer.selectedUnits:
		if is_instance_valid(unit):
			current.append(unit)
	
	_update_production_ui(current)
	_update_control_groups(current)
	_update_unit_details(current)
	
	if error_timer>0:
		error_timer-=_delta
	else:
		error_dialog.visible = false
	
	if not _same_selection(current, _last_units):
		rebuildUnitGrid(current)
		rebuildAbilityGrid(current)
	
	if current.size()>0:
		for child in ability_grid.get_children():
			if child is AbilitySlot:
				(child as AbilitySlot).update_unlocked(current[0], myplayer.world)

		syncActiveAbility(_get_entity_active_ability(current[0]))

func _update_unit_details(current : Array[Entity]):
	var producer := _get_selected_producer(current)
	unit_scroll.visible = current.size() > 1
	entity_details.visible = current.size() == 1 and producer == null

	if entity_details.visible:
		var entity := current[0]
		entity_icon.texture = entity.icon
		entity_name.text = entity.unitName
		entity_health.text = "Health: %d / %d" % [entity.hp, entity.maxhp]
		entity_health_bar.max_value = maxf(float(entity.maxhp), 1.0)
		entity_health_bar.value = entity.hp
		
		
		if entity != _last_detail_entity:
			_last_detail_entity = entity

			for child in cells.get_children():
				if child != cell_template:
					child.queue_free()

			if "weapons" in entity:
				for weapon: Weapon in entity.weapons:
					var cell: PanelContainer = cell_template.duplicate()
					cell.visible = true
					cell.get_node("Icon").texture = preload("res://assets/icons/attackicon.png")
					cell.get_node("Value").text = str(weapon.damage)

					var targets := PackedStringArray()
					if weapon.can_target_units and weapon.can_target_ground:
						targets.append("Ground Units")
					if weapon.can_target_units and weapon.can_target_air:
						targets.append("Air Units")
					if weapon.can_target_buildings and weapon.can_target_ground:
						targets.append("Ground Buildings")
					if weapon.can_target_buildings and weapon.can_target_air:
						targets.append("Air Buildings")

					cell.tooltip_text = "%s\nDamage: %d\nRange: %.1f\nCooldown: %d ticks\nTargets: %s" % [
						weapon.weaponName,
						weapon.damage,
						weapon.attack_range,
						weapon.cooldown_ticks,
						", ".join(targets) if not targets.is_empty() else "None"
					]
					cells.add_child(cell)

func _update_control_groups(current: Array[Entity]) -> void:
	for i in range(10):
		var members: Array[Entity] = []

		if i == 0:
			for unit in myplayer.world.allUnits:
				if is_instance_valid(unit) and unit.team == myplayer.team and unit.armyUnit:
					members.append(unit)
		else:
			for id in myplayer.ctrlgrps.get(str(i), []):
				var unit: Entity = myplayer.world.entities_by_id.get(id)
				if is_instance_valid(unit) and unit.team == myplayer.team:
					members.append(unit)

		group_slots[i].update(members, current)


func syncActiveAbility(ability):
	for child in ability_grid.get_children():
		if child is AbilitySlot:
			(child as AbilitySlot).set_active_ability(ability)

func rebuildUnitGrid(current):
	_last_units = current.duplicate()
	for child in unit_grid.get_children():
		child.queue_free()

	for u in current:
		if not is_instance_valid(u):
			continue
		var tex: Texture2D = u.icon
		var slot := UnitSlot.new(tex, u.unitName)
		slot.pressed.connect(_on_unit_slot_pressed.bind(u))
		
		unit_grid.add_child(slot)

func rebuildAbilityGrid(current) -> void:
	for child in ability_grid.get_children():
		child.queue_free()

	if current.is_empty():
		return

	var first = current[0]
	if not is_instance_valid(first) or not ("abilities" in first):
		return
	
	_grid_abilities.clear()
	for ab: Ability in first.abilities:
		if ab != null and ab.hiddenFromGrid:
			continue
		var btn := AbilitySlot.new(ab, HOTKEY_ACTIONS[_grid_abilities.size()])
		btn.pressed.connect(_on_ability_button_pressed.bind(ab))
		ability_grid.add_child(btn)
		_grid_abilities.append(ab)

func canAffordAbility(ability: Ability) -> bool:
	if not (ability is BuildAbility or ability is ProduceAbility):
		return true

	if myplayer.spyleons >= ability.cost:
		return true

	error_dialog.text = "Not enough Spyleons"
	error_dialog.visible = true
	error_timer = 2
	return false

func _on_ability_button_pressed(ability: Ability) -> void:
	if myplayer.selectedUnits.is_empty() or not is_instance_valid(myplayer.selectedUnits[0]):
		return
	
	var unit := myplayer.selectedUnits[0]

	if not ability.unlocked(unit, myplayer.world):
		var missing := AbilitySlot.get_missing_prereqs(ability, unit, myplayer.world)
		error_dialog.visible = true
		error_dialog.text = "Requires:\n- " + "\n- ".join(missing) if not missing.is_empty() else "Requirements not met."
		error_timer = 2
		return
	
	if not canAffordAbility(ability):
		return
	
	if ability is MenuAbility:
		
		for child in ability_grid.get_children():
			child.queue_free()

		_grid_abilities.clear()
		
		for ab: Ability in myplayer.selectedUnits[0].abilities:
			if ability.display(ab):
				var btn := AbilitySlot.new(ab, HOTKEY_ACTIONS[_grid_abilities.size()])
				btn.pressed.connect(_on_ability_button_pressed.bind(ab))
				ability_grid.add_child(btn)
				_grid_abilities.append(ab)
	else:
		ability_selected.emit(ability)

func _on_unit_slot_pressed(unit: Entity) -> void:
	if is_instance_valid(unit):
		myplayer.processNewSelection([unit], true)

func _same_selection(a: Array[Entity], b: Array[Entity]) -> bool:
	if a.size() != b.size():
		return false
	for i in range(a.size()):
		if a[i] != b[i]:
			return false
	return true

func _get_selected_producer(current: Array[Entity]) -> Entity:
	if current.size() != 1:
		return null
	var ent := current[0]
	if not is_instance_valid(ent):
		return null
	var b := ent
	if not b.isProducer or (not b.finished if b is Building else false):
		return null
	if _get_production_entries(b).is_empty():
		return null
	return b

func _get_production_entries(b: Entity) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if b == null or not ("orderQueue" in b) or not ("abilities" in b):
		return result

	for q_idx in range(b.orderQueue.size()):
		var entry = b.orderQueue[q_idx]
		var idx: int = entry.get("idx", -1)
		if idx < 0 or idx >= b.abilities.size():
			continue
		var ab = b.abilities[idx]
		if ab is ProduceAbility:
			var details: Dictionary = entry.get("details", {})
			result.append({
				"queue_idx": q_idx,
				"idx": idx,
				"ability": ab,
				"details": details,
				"progress": float(details.get("progress", 0.0))
			})
	
	return result

func _update_production_ui(current: Array[Entity]) -> void:
	if production_panel == null:
		return

	var producer := _get_selected_producer(current)
	if producer == null:
		production_panel.visible = false
		_last_queue_key = ""
		for child in production_hbox.get_children():
			child.queue_free()
		return
		
	production_panel.visible = true
	var prod_entries := _get_production_entries(producer)

	# Rebuild queue icons only when the queued items/indices change
	var queue_key := ""
	for item in prod_entries:
		queue_key += str(item["idx"]) + ","
	if queue_key != _last_queue_key:
		_last_queue_key = queue_key
		for child in production_hbox.get_children():
			child.queue_free()
		for item in prod_entries:
			var slot = QueueSlot.new(item["ability"])
			slot.pressed.connect(_on_queue_slot_pressed.bind(producer, item.queue_idx))
			production_hbox.add_child(slot)
	
	$Panel/Production/Label.text = producer.unitName

	# Update progress bar for the first queued production item
	if prod_entries.is_empty():
		production_bar.min_value = 0.0
		production_bar.max_value = 1.0
		production_bar.value = 0.0
	else:
		var first_item := prod_entries[0]
		var ab: ProduceAbility = first_item["ability"]
		var total_ticks := maxf(float(ab.time), 1.0)
		var cur_ticks := clampf(float(first_item["progress"]), 0.0, total_ticks)
		production_bar.min_value = 0.0
		production_bar.max_value = total_ticks
		production_bar.value = cur_ticks

func _on_queue_slot_pressed(building: Entity, queue_index: int) -> void:
	production_cancel_requested.emit(building, queue_index)

func _unhandled_input(event: InputEvent) -> void:
	if myplayer == null or myplayer.selectedUnits.is_empty():
		return
	for i in range(mini(_grid_abilities.size(), HOTKEY_ACTIONS.size())):
		if _grid_abilities[i] != null and event.is_action_pressed(HOTKEY_ACTIONS[i]):
			_on_ability_button_pressed(_grid_abilities[i])
			get_viewport().set_input_as_handled()
			return

func _get_entity_active_ability(ent: Entity) -> Ability:
	if ent == null or not is_instance_valid(ent):
		return null
	if not ("orderQueue" in ent) or not ("abilities" in ent):
		return null
	if ent.orderQueue.is_empty():
		return null

	var entry: Dictionary = ent.orderQueue[0]
	var idx: int = int(entry.get("idx", -1))
	if idx < 0 or idx >= ent.abilities.size():
		return null
	return ent.abilities[idx]
