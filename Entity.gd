class_name Entity extends Node2D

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

func spawn():
	hp = maxhp

func _ready():
	spawn()

func execute(idx : int, world : World, details : Dictionary):
	currentState = STATE.ACTING
	currentAbility = idx
	currentAbilityDetails = details
	abilities[currentAbility].start(self, world, details)

func tick(world : World):
	if currentState == STATE.ACTING:
		if abilities[currentAbility].tick(self, world, currentAbilityDetails):
			orderQueue.pop_front()
			currentState = STATE.IDLE
			currentAbility = -1
	
	if currentState == STATE.IDLE and orderQueue.size()>0:
		execute(orderQueue[0].idx, world, orderQueue[0].details)
	

func die():
	queue_free()
