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
		visible = entity.hp != entity.maxhp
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
