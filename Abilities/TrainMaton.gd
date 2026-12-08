class_name TrainMatonAbility extends TrainUnitAbility

func finish(unit : Entity, world : World, details : Dictionary) -> void:
	spawnUnit(preload("res://Units/maton.tscn"), unit as Building,world, 18)
