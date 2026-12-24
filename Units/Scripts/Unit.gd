class_name Unit extends Entity

@export var radius := 16
@export var separation_strength := 2
@export var speed := 5

@export var accelTicks := 1.0
var accel := 0.0

@export var targetSight := 100

@export var armyUnit := true

@export var max_carry: int = 5
var carried_spyleons: int = 0

@export var anim : AnimatedSprite2D


func playAnim(animation) -> bool:
	if anim.sprite_frames.has_animation(animation):
		anim.play(animation)
		return true
	return false

func _save_state() -> Dictionary:
	var state := super._save_state()
	state.carried_spyleons = carried_spyleons
	return state


func _load_state(state: Dictionary) -> void:
	super._load_state(state)
	carried_spyleons = state.carried_spyleons

func tick(world : World):
	super(world)
	
	if currentState == STATE.IDLE:
		accel = 0
