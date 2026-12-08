class_name SetRallyPointAbility extends Ability

func canExecute(unit : Entity, world : World) -> bool:
	return true

func queue(entity: Entity, world: World, details: Dictionary) -> void:
	var b : Building = entity as Building
	b.rallyPoint = details.targetPos

func start(unit : Entity, world : World, details : Dictionary) -> void:
	pass

func tick(unit : Entity, world : World, details : Dictionary) -> bool:
	return true

func requiredPrompt(unit : Entity, world : World) -> PROMPTS:
	return PROMPTS.POSITION

func cancel(unit : Entity, world : World) -> void:
	pass
