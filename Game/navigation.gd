extends NavigationRegion2D

@export var world: World

var _base_polygon: NavigationPolygon
var _base_geometry := NavigationMeshSourceGeometryData2D.new()

func _ready() -> void:
	if navigation_polygon:
		_base_polygon = navigation_polygon.duplicate()
		NavigationServer2D.parse_source_geometry_data(_base_polygon, _base_geometry, self)
	rebuild_navigation()

func rebuild_navigation() -> void:
	if _base_polygon == null or world == null:
		return

	var source_geometry := NavigationMeshSourceGeometryData2D.new()
	source_geometry.merge(_base_geometry)
	
	for b in world.allBuildings:
		if not is_instance_valid(b):
			continue
		source_geometry.add_obstruction_outline(_building_nav_polygon(b))

	var baked_poly := _base_polygon.duplicate()
	NavigationServer2D.bake_from_source_geometry_data(baked_poly, source_geometry)
	navigation_polygon = baked_poly
	
	var map := get_world_2d().get_navigation_map()
	if NavigationServer2D.map_get_iteration_id(map) > 0:
		NavigationServer2D.map_force_update(map)

func _building_nav_polygon(b: Building, padding: float = 16.0) -> PackedVector2Array:
	var b_size := Vector2(b.size)
	var tl := to_local(b.global_position) - Vector2(padding, padding)
	var tr := Vector2(tl.x + b_size.x + padding * 2.0, tl.y)
	var br := tl + b_size + Vector2.ONE * (padding * 2.0)
	var bl := Vector2(tl.x, br.y)
	return PackedVector2Array([tl, tr, br, bl])
