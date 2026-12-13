@abstract class_name MenuAbility extends Ability

@abstract func display(ability : Ability) -> bool

func canExecute(unit : Entity, world : World) -> bool:
	return true

func start(unit : Entity, world : World, details : Dictionary) -> void:
	pass

func tick(unit : Entity, world : World, details : Dictionary) -> bool:
	return true

func requiredPrompt(unit : Entity, world : World) -> PROMPTS:
	return PROMPTS.NONE

func cancel(unit : Entity, world : World) -> void:
	pass
