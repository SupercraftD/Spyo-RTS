class_name TrainMatonAbility extends TrainUnitAbility

func finish(unit : Entity, world : World, details : Dictionary) -> void:
	spawnUnit(Registry.getPackedScene("maton"), unit as Building,world, 18)
