extends Node2D

@export var lifetime := 30
var life : float

func _ready():
	life = lifetime

func _process(delta):
	life-=1
	if life <= 0:
		queue_free()
	
	modulate.a = life/lifetime
