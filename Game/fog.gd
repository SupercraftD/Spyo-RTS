class_name Fog extends TileMapLayer

var myplayer: Player

const EXPLORED_TILE := 0
const UNEXPLORED_TILE := 1

var _last_visible: PackedInt64Array
var _last_explored: PackedInt64Array
var _initialized := false


func _process(_delta: float) -> void:
	if myplayer == null:
		return

	var rect := myplayer.vision_rect
	var cell_count := rect.size.x * rect.size.y

	if cell_count <= 0:
		return

	if not _initialized:
		clear()
		for i in range(cell_count):
			_updateCell(i)

		_last_visible = myplayer.visible_cells.duplicate()
		_last_explored = myplayer.explored_cells.duplicate()
		_initialized = true
		return

	if myplayer.visible_cells == _last_visible and myplayer.explored_cells == _last_explored:
		return

	for word in range(myplayer.visible_cells.size()):
		var changed := (
			(myplayer.visible_cells[word] ^ _last_visible[word])
			| (myplayer.explored_cells[word] ^ _last_explored[word])
		)

		if changed == 0:
			continue

		for bit in range(64):
			if (changed & (1 << bit)) == 0:
				continue

			var index := word * 64 + bit
			if index < cell_count:
				_updateCell(index)

	_last_visible = myplayer.visible_cells.duplicate()
	_last_explored = myplayer.explored_cells.duplicate()


func _updateCell(index: int) -> void:
	var rect := myplayer.vision_rect
	var cell := rect.position + Vector2i(index % rect.size.x, floori(float(index) / rect.size.x))
	var mask := 1 << (index & 63)

	if (myplayer.visible_cells[index >> 6] & mask) != 0:
		erase_cell(cell)
	elif (myplayer.explored_cells[index >> 6] & mask) != 0:
		set_cell(cell, EXPLORED_TILE, Vector2i.ZERO)
	else:
		set_cell(cell, UNEXPLORED_TILE, Vector2i.ZERO)
