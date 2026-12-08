class_name Building extends Entity

@export var size : Vector2i = Vector2i(64,64)
@export var rallyPoint : Vector2
@export var isProducer := false

signal construction_started(building: Building)
signal destroyed(building: Building)

var finished := false

func construct(world : World) -> void:
	construction_started.emit(self)
	#rallyPoint = global_position - Vector2(32,32)

func _on_destroyed() -> void:
	destroyed.emit(self)
	die()
