class_name GameRules
extends RefCounted
## Scoring rules: how much of the world is burned, and when you win.

## Reaching this triggers the volcano's finale eruption, which burns everything left.
const WIN_PERCENT := 80.0
const PROP_WEIGHT := 0.5
const GROUND_WEIGHT := 0.5


static func burned_percent(burned_props: int, total_props: int, burned_cells: int, land_cells: int) -> float:
	var p := 1.0
	if total_props > 0:
		p = float(burned_props) / float(total_props)
	var g := 1.0
	if land_cells > 0:
		g = float(burned_cells) / float(land_cells)
	return clampf((p * PROP_WEIGHT + g * GROUND_WEIGHT) * 100.0, 0.0, 100.0)


static func is_win(percent: float) -> bool:
	return percent >= WIN_PERCENT
