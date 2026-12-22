class_name ResearchAbility extends ProduceAbility

@export var upgrade : StringName = ""

func finish(unit : Entity, world : World, details : Dictionary) -> void:
	world.getMyPlayer(unit.team).upgrades[upgrade] = true

func unlocked(unit : Entity, world : World) -> bool:
	super(unit,world)
	if world.getMyPlayer(unit.team).upgrades.get(upgrade,false):
		return false
	
	for building in world.allBuildings:
		if building.team != unit.team:
			continue
		for entry in building.orderQueue:
			var idx: int = entry.get("idx", -1)
			if idx >= 0 and idx < building.abilities.size():
				var queued = building.abilities[idx]
				if queued is ResearchAbility and queued.upgrade == upgrade:
					return false
	
	return true
