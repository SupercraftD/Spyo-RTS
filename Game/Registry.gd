class_name Registry extends Resource

static var scenes : Dictionary[String, PackedScene] = {
	"maton":preload("res://Units/maton.tscn"),
	"tradeship":preload("res://Building/tradeship.tscn"),
	"spyleon deposit":preload("res://Building/SpyleonDeposit.tscn"),
	"maton school":preload("res://Building/maton_school.tscn"),
	"matini":preload("res://Units/matini.tscn"),
	"maton flight school":preload("res://Building/MatonFlightSchool.tscn"),
	"jetpack maton":preload("res://Units/JetpackMaton.tscn")
}
static func getPackedScene(name : String) -> PackedScene:
	return scenes[name.to_lower()]
