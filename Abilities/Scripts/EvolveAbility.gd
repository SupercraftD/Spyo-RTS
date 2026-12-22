class_name EvolveAbility extends ProduceAbility

@export var evolvesTo : String = ""
@export var evolveAnim : String = ""

func start(unit : Entity, world : World, details : Dictionary) -> void:
	super(unit, world, details)
	unit.isProducer = true
	unit.playAnim(evolveAnim)

func cancel(unit : Entity, world : World) -> void:
	super(unit, world)
	unit.isProducer = false
	unit.playAnim("idle")

func finish(unit : Entity, world : World, details : Dictionary) -> void:
	var pos = unit.global_position
	var team = unit.team
	
	world.destroyUnit(unit)
	world.spawn_unit(Registry.getPackedScene(evolvesTo), pos,team)
