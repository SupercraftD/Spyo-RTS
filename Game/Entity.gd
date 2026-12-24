class_name Entity extends Node2D

class HealthBar extends ProgressBar:
	var entity: Entity
	var offset := Vector2.ZERO

	func _process(_delta):
		if not is_instance_valid(entity) or entity.is_queued_for_deletion():
			queue_free()
			return

		global_position = entity.global_position + offset
		value = entity.hp
		visible = entity.visible and entity.hp != entity.maxhp

var health_bar: HealthBar

func _create_health_bar():
	health_bar = HealthBar.new()
	health_bar.entity = self
	health_bar.min_value = 0
	health_bar.max_value = maxhp
	health_bar.show_percentage = false
	health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	health_bar.focus_mode = Control.FOCUS_NONE

	if self is Building:
		var b := self as Building
		health_bar.size = Vector2(minf(maxf(float(b.size.x) - 8.0, 48.0), 120.0), 6.0)
		health_bar.offset = Vector2((b.size.x - health_bar.size.x) / 2.0, -14.0)
	else:
		var u := self as Unit
		health_bar.size = Vector2(36, 5)
		health_bar.offset = Vector2(-18, -u.radius - 12.0)

	health_bar.z_index = 10

	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.05, 0.05, 0.05, 0.9)

	var fill := StyleBoxFlat.new()
	fill.bg_color = Color.GREEN

	health_bar.add_theme_stylebox_override("background", background)
	health_bar.add_theme_stylebox_override("fill", fill)

	get_parent().add_child(health_bar)

@export var maxhp := 10
var hp : int

var sim_id = -1

@export var abilities : Array[Ability] = []

var orderQueue = []

enum STATE {IDLE, ACTING}
var currentAbility := -1
var currentState := STATE.IDLE
var currentAbilityDetails := {}

var team := 1

@export var unitName : StringName
@export var icon : Texture2D

@export var weapons: Array[Weapon] = []
var weapon_cooldowns: Array[int] = []

@export var isProducer := false

@export var vision := 300.0
@export var isFlying := false

func spawn():
	hp = maxhp
	weapon_cooldowns.clear()

	for weapon in weapons:
		weapon_cooldowns.append(0)
	
	var pteam = 2 if multiplayer.get_unique_id() != 1 else 1
	
	if team != pteam and team != 0:
		modulate = Color(1.0, 0.502, 0.388, 1.0)

func _network_spawn(data):
	add_to_group("network_sync")
	team = data.team
	sim_id = data.sim_id
	global_position = data.global_position
	spawn()
	_create_health_bar()

func execute(idx : int, world : World, details : Dictionary):
	currentState = STATE.ACTING
	currentAbility = idx
	currentAbilityDetails = details
	abilities[currentAbility].start(self, world, details)

func tick(world : World):
	if currentState == STATE.ACTING:
		if abilities[currentAbility].tick(self, world, currentAbilityDetails):
			abilities[currentAbility].wrapup(self, world, currentAbilityDetails)
			orderQueue.pop_front()
			currentState = STATE.IDLE
			currentAbility = -1
			currentAbilityDetails = {}
	
	if currentState == STATE.IDLE and orderQueue.size()>0:
		execute(orderQueue[0].idx, world, orderQueue[0].details)
	
	for i in range(weapon_cooldowns.size()):
		weapon_cooldowns[i] = maxi(0, weapon_cooldowns[i] - 1)

func _network_despawn():
	if is_instance_valid(health_bar):
		health_bar.queue_free()


const ENTITY_REF_KEY := "__rts_entity_ref_id"

func _save_state() -> Dictionary:
	return {
		"global_position": global_position,
		"global_rotation": global_rotation,
		"hp": hp,
		"team": team,
		"current_ability": currentAbility,
		"current_state": currentState,
		"order_queue": _serialize_rollback_value(orderQueue),
		"weapon_cooldowns": weapon_cooldowns.duplicate()
	}


func _load_state(state: Dictionary) -> void:
	global_position = state.global_position
	global_rotation = state.global_rotation
	hp = state.hp
	team = state.team
	currentAbility = state.current_ability
	currentState = state.current_state

	orderQueue = _deserialize_rollback_value(state.order_queue)
	weapon_cooldowns = state.weapon_cooldowns.duplicate()

	# currentAbilityDetails aliases the first order's details.
	# Re-establish that relationship after restoring the queue.
	if currentState == STATE.ACTING:
		assert(not orderQueue.is_empty(), "Acting entity has no queued order.")
		currentAbilityDetails = orderQueue[0].details
	else:
		currentAbilityDetails = {}

func _serialize_rollback_value(value: Variant) -> Variant:
	# Entity references become tagged simulation IDs.
	if value is Entity:
		assert(is_instance_valid(value))
		assert(value.sim_id >= 0)

		return {
			ENTITY_REF_KEY: value.sim_id
		}

	# Dictionaries must be recursively copied.
	if value is Dictionary:
		var result: Dictionary = {}

		for key in value:
			result[key] = _serialize_rollback_value(value[key])

		return result

	# Arrays must also be recursively copied.
	if value is Array:
		var result: Array = []

		for item in value:
			result.append(_serialize_rollback_value(item))

		return result

	# Navigation paths are PackedVector2Arrays.
	if value is PackedVector2Array:
		return value.duplicate()

	# Other Objects/Resources are not supported in order details.
	if value is Object:
		push_error(
			"Unsupported Object in rollback state: %s" % value.get_class()
		)
		assert(false, "Convert this reference into a stable identifier.")
		return null

	# Primitive values and built-in value types can be retained.
	return value


func _deserialize_rollback_value(value: Variant) -> Variant:
	if value is Dictionary:
		# Recognize our tagged Entity references.
		if value.size() == 1 and value.has(ENTITY_REF_KEY):
			var entity_id: int = value[ENTITY_REF_KEY]
			var world := _get_world()

			assert(world != null, "Could not find World while restoring Entity reference.")

			var entity := world.entities_by_id.get(entity_id) as Entity

			assert(
				is_instance_valid(entity),
				"Could not resolve Entity reference with sim_id %d." % entity_id
			)

			return entity

		var result: Dictionary = {}

		for key in value:
			result[key] = _deserialize_rollback_value(value[key])

		return result

	if value is Array:
		var result: Array = []

		for item in value:
			result.append(_deserialize_rollback_value(item))

		return result

	if value is PackedVector2Array:
		return value.duplicate()

	return value


func _get_world() -> World:
	var current: Node = self

	while current != null:
		if current is World:
			return current as World

		current = current.get_parent()

	return null


func _process(delta):
	if isFlying:
		z_index = 2
