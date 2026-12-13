class_name Unit extends Entity

@export var radius := 16
@export var separation_strength := 2
@export var speed := 5

@export var max_carry: int = 5
var carried_spyleons: int = 0

@export var anim : AnimatedSprite2D

func playAnim(animation) -> bool:
	if anim.sprite_frames.has_animation(animation):
		anim.play(animation)
		return true
	return false
