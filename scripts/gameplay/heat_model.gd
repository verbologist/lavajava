class_name HeatModel
extends RefCounted
## Lava heat: your health and your power. Burning adds heat; water drains it.

const MAX_HEAT := 100.0
const START_HEAT := 50.0
const IDLE_DRAIN := 1.2     # per second, always
const WATER_DRAIN := 30.0   # extra per second while in water
const ICE_DRAIN := 15.0     # extra per second while touching ice (phase 3)
const ICE_MELT_HEAT := 70.0 # at or above this, ice melts instead of cooling you

var value: float = START_HEAT


func reset() -> void:
	value = START_HEAT


func add_fuel(fuel: float) -> void:
	value = minf(MAX_HEAT, value + fuel)


## Advances heat by delta seconds. Returns true when the lava has fully cooled (turned to rock).
func tick(delta: float, in_water: bool, on_ice: bool = false) -> bool:
	var drain := IDLE_DRAIN
	if in_water:
		drain += WATER_DRAIN
	if on_ice and not can_melt_ice(value):
		drain += ICE_DRAIN
	value = maxf(0.0, value - drain * delta)
	return value <= 0.0


func ratio() -> float:
	return value / MAX_HEAT


## Visual/physical radius multiplier of the blob.
func size_scale() -> float:
	return 0.8 + ratio() * 1.4


func move_speed() -> float:
	return 7.0 + ratio() * 7.0


## How far around you things catch fire.
func burn_radius() -> float:
	return 2.2 + ratio() * 5.0


## Heat 0..100 shown as real lava temperature: 700 °C (solidifies) .. 1200 °C (white hot).
const COLD_C := 700.0
const HOT_C := 1200.0


static func celsius(heat: float) -> int:
	return int(round(COLD_C + (HOT_C - COLD_C) * clampf(heat / MAX_HEAT, 0.0, 1.0)))


## A heat change expressed in degrees Celsius.
static func delta_c(heat_amount: float) -> int:
	return int(round(heat_amount * (HOT_C - COLD_C) / MAX_HEAT))


static func can_melt_ice(heat: float) -> bool:
	return heat >= ICE_MELT_HEAT
