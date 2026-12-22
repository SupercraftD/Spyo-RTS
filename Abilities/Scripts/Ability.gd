@abstract class_name Ability extends Resource

@export var icon : Texture2D
@export var name : StringName
@export var defaultClear := true
@export var hiddenFromGrid := false

@export var takesRightClick := false

enum PROMPTS {NONE, POSITION, UNIT, BUILDING}

@abstract func canExecute(unit : Entity, world : World) -> bool

func queue(entity: Entity, world: World, details: Dictionary) -> void:
	pass

func unqueue(entity: Entity, world: World, details: Dictionary) -> void:
	pass

@abstract func start(unit : Entity, world : World, details : Dictionary) -> void

@abstract func tick(unit : Entity, world : World, details : Dictionary) -> bool

@abstract func requiredPrompt(unit : Entity, world : World) -> PROMPTS

@abstract func cancel(unit : Entity, world : World) -> void

func wrapup(entity: Entity, world: World, details: Dictionary) -> void:
	pass

func unlocked(unit : Entity, world : World) -> bool:
	return true
