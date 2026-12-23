class_name Registry extends Resource

static var scenes : Dictionary[String, String] = {
	"maton":"res://Units/maton.tscn",
	"tradeship":"res://Building/tradeship.tscn",
	"spyleon deposit":"res://Building/SpyleonDeposit.tscn",
	"maton school":"res://Building/maton_school.tscn",
	"matini":"res://Units/matini.tscn"
}
static func getPackedScene(name : String) -> PackedScene:
	return load(scenes[name.to_lower()])
