class_name SpyleonDeposit extends Building

@export var remaining_spyleons: int = 3200
@export var optimal_workers: int = 12
@export var base_yield: int = 7
@export var harvest_ticks: int = 90
@export var perimeter_spacing: float = 24.0
@export var perimeter_clearance: float = 22.0 # worker_radius + 4.0

var world : World

var _perimeter_points: PackedVector2Array = PackedVector2Array()

func construct(w : World) :
	super.construct(w)
	rebuild_perimeter_points(w)
	world = w

func get_saturation_yield(active_miners: int) -> int:
	if remaining_spyleons <= 0 or active_miners <= 0:
		return 0
	if active_miners <= optimal_workers:
		return mini(base_yield, remaining_spyleons)
	var scaled := maxi(1, int(floor(float(base_yield) * (float(optimal_workers) / float(active_miners)))))
	return mini(scaled, remaining_spyleons)

func rebuild_perimeter_points(world: World = null) -> void:
	_perimeter_points.clear()
	var origin: Vector2 = global_position
	var rect_size: Vector2 = size if "size" in self else Vector2(64, 64)
	var pad: float = perimeter_clearance

	var left: float = origin.x - pad
	var right: float = origin.x + rect_size.x + pad
	var top: float = origin.y - pad
	var bottom: float = origin.y + rect_size.y + pad

	var raw_pts: Array[Vector2] = []

	var x := origin.x
	while x <= origin.x + rect_size.x + 0.01:
		raw_pts.append(Vector2(x, top))
		raw_pts.append(Vector2(x, bottom))
		x += perimeter_spacing

	var y := origin.y + perimeter_spacing
	while y < origin.y + rect_size.y - 0.01:
		raw_pts.append(Vector2(left, y))
		raw_pts.append(Vector2(right, y))
		y += perimeter_spacing

	if raw_pts.is_empty():
		raw_pts.append(origin + rect_size * 0.5 + Vector2(0, -pad))

	for pt in raw_pts:
		if not _is_point_blocked(pt, world):
			_perimeter_points.append(pt)

	if _perimeter_points.is_empty():
		_perimeter_points.append(origin + rect_size * 0.5 + Vector2(0, -pad))

func _is_point_blocked(pt: Vector2, world: World) -> bool:
	if world == null:
		return false
	for b in world.allBuildings:
		if b == self or b == null or not is_instance_valid(b):
			continue
		var b_rect := Rect2(b.global_position, b.size if "size" in b else Vector2(64, 64))
		if b_rect.has_point(pt):
			return true

	var tm := world.tile_map
	if tm == null or not is_instance_valid(tm):
		return false

	var layer := tm as TileMapLayer
	var coords := layer.local_to_map(layer.to_local(pt))
	var data := layer.get_cell_tile_data(coords)
	if data:
		return data.get_collision_polygons_count(0) > 0
	return false

func get_best_perimeter_point(from_pos: Vector2, world: World = null, exclude_unit: Unit = null) -> Vector2:

	if _perimeter_points.is_empty():
		rebuild_perimeter_points(world)

	var best_pt: Vector2 = _perimeter_points[0]
	var best_crowd: int = 2147483647
	var best_dist_sq: float = INF

	for pt in _perimeter_points:
		var crowd := _count_nearby_miners(pt, world, exclude_unit)
		var dist_sq := from_pos.distance_squared_to(pt)

		if crowd < best_crowd or (crowd == best_crowd and dist_sq < best_dist_sq):
			best_crowd = crowd
			best_dist_sq = dist_sq
			best_pt = pt

	return best_pt


func _count_nearby_miners( pt: Vector2, world: World, exclude_unit: Unit = null) -> int:

	if world == null:
		return 0

	var count := 0
	var radius_sq := 20.0 * 20.0

	for u: Unit in world.allUnits:
		if not is_instance_valid(u) or u == exclude_unit:
			continue

		var nearby := u.global_position.distance_squared_to(pt) <= radius_sq

		# Also consider perimeter slots reserved by queued mining orders.
		if not nearby:
			for order in u.orderQueue:
				var order_details: Dictionary = order.get("details", {})

				if order_details.get("deposit") != self:
					continue
				if not order_details.has("target_slot_pos"):
					continue

				var assigned_pos: Vector2 = order_details["target_slot_pos"]

				if assigned_pos.distance_squared_to(pt) <= radius_sq:
					nearby = true
					break

		if nearby:
			count += 1

	return count


func _process(_delta):
	if remaining_spyleons <= 0:
		modulate = Color(0,0,0,0.5)
	else:
		$Label.text = "Workers: %d/%d" % [MineAbility._count_active_miners(self, world),optimal_workers]
func _save_state() -> Dictionary:
	var state := super._save_state()
	state.remaining_spyleons = remaining_spyleons
	state.perimeter_points = _perimeter_points.duplicate()
	return state

func _load_state(state: Dictionary) -> void:
	super._load_state(state)

	remaining_spyleons = state.remaining_spyleons
	_perimeter_points = state.perimeter_points.duplicate()
