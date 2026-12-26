class_name Iso
## Conversion between grid space and world (screen) space.
##
## Game logic works in grid space: one unit = one map cell, cell (x, y) covers
## [x, x+1) x [y, y+1). The view uses 2:1 isometric diamonds of TILE_W x TILE_H
## pixels, matching TileSet.TILE_LAYOUT_DIAMOND_DOWN.

const TILE_W := 128.0
const TILE_H := 64.0


static func grid_to_world(g: Vector2) -> Vector2:
	return Vector2((g.x - g.y) * TILE_W * 0.5, (g.x + g.y) * TILE_H * 0.5)


static func world_to_grid(w: Vector2) -> Vector2:
	return Vector2(w.x / TILE_W + w.y / TILE_H, w.y / TILE_H - w.x / TILE_W)


static func cell_center(c: Vector2i) -> Vector2:
	return Vector2(c) + Vector2(0.5, 0.5)


static func cell_of(g: Vector2) -> Vector2i:
	return Vector2i(floori(g.x), floori(g.y))
