class_name Poisson
extends RefCounted
## Poisson disk sampling (Bridson, O(n)) determinístico: mesma semente, mesmos pontos.


## Pontos em `rect` (em tiles) com distância mínima `radius` entre si.
static func sample(rect: Rect2, radius: float, seed_value: int, tries: int = 30) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var cell: float = radius / sqrt(2.0)
	var gw: int = ceili(rect.size.x / cell)
	var gh: int = ceili(rect.size.y / cell)
	var grid := PackedInt32Array()
	grid.resize(gw * gh)
	grid.fill(-1)
	var points := PackedVector2Array()
	var active: Array[int] = []
	var first := rect.position + Vector2(rng.randf() * rect.size.x, rng.randf() * rect.size.y)
	_add(first, rect, cell, gw, grid, points, active)
	while not active.is_empty():
		var ai: int = rng.randi_range(0, active.size() - 1)
		var center: Vector2 = points[active[ai]]
		var placed: bool = false
		for _t: int in tries:
			var ang: float = rng.randf() * TAU
			var dist: float = radius * (1.0 + rng.randf())
			var p: Vector2 = center + Vector2(cos(ang), sin(ang)) * dist
			if not rect.has_point(p) or not _far_enough(p, rect, radius, cell, gw, gh, grid, points):
				continue
			_add(p, rect, cell, gw, grid, points, active)
			placed = true
			break
		if not placed:
			active.remove_at(ai)
	return points


static func _add(p: Vector2, rect: Rect2, cell: float, gw: int, grid: PackedInt32Array, points: PackedVector2Array, active: Array[int]) -> void:
	points.append(p)
	var g: Vector2i = Vector2i((p - rect.position) / cell)
	grid[g.y * gw + g.x] = points.size() - 1
	active.append(points.size() - 1)


static func _far_enough(p: Vector2, rect: Rect2, radius: float, cell: float, gw: int, gh: int, grid: PackedInt32Array, points: PackedVector2Array) -> bool:
	var g: Vector2i = Vector2i((p - rect.position) / cell)
	for y: int in range(maxi(0, g.y - 2), mini(gh, g.y + 3)):
		for x: int in range(maxi(0, g.x - 2), mini(gw, g.x + 3)):
			var i: int = grid[y * gw + x]
			if i >= 0 and points[i].distance_to(p) < radius:
				return false
	return true
