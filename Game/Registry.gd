class_name Registry extends Resource

static var scenes : Dictionary[String, String] = {
	"maton":"res://Units/maton.tscn",
	"tradeship":"res://Building/tradeship.tscn",
	"spyleondeposit":"res://Building/SpyleonDeposit.tscn",
	"matonschool":"res://Building/maton_school.tscn",
	"matini":"res://Units/matini.tscn"
}
static func getPackedScene(name : String) -> PackedScene:
	return load(scenes[name.to_lower()])
