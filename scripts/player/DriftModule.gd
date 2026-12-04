class_name DriftModule
extends RefCounted
## Drift state and charge. Pure logic: PlayerVehicle feeds it input and speed,
## and applies the motion and the burst itself.

enum Result { NONE, STARTED, RELEASED, CANCELLED }

var min_speed: float = 8.0
var steer_threshold: float = 0.35
## A running drift is lost below this fraction of min_speed.
var collapse_ratio: float = 0.7
var small_charge_time: float = 0.6
var large_charge_time: float = 1.4
var small_burst: float = 4.0
var large_burst: float = 8.0
## Multiplies how fast the charge builds (for upgrades).
var charge_rate: float = 1.0

var active: bool = false
## Seconds spent in the current drift.
var duration: float = 0.0
var charge: float = 0.0
## +1 drifting left, -1 drifting right. Locked when the drift starts.
var direction: float = 0.0


func update(delta: float, held: bool, steer: float, forward_speed: float, planar_speed: float) -> Result:
	if not active:
		if held and forward_speed >= min_speed and absf(steer) >= steer_threshold:
			active = true
			duration = 0.0
			charge = 0.0
			direction = signf(steer)
			return Result.STARTED
		return Result.NONE
	if planar_speed < min_speed * collapse_ratio or forward_speed <= 0.0:
		return Result.CANCELLED
	if not held:
		return Result.RELEASED
	duration += delta
	charge += delta * charge_rate
	return Result.NONE


## 0 = nothing yet, 1 = small burst ready, 2 = large burst ready.
func get_level() -> int:
	if not active:
		return 0
	# The epsilon keeps the thresholds on the same frame at any tick rate.
	if charge >= large_charge_time - 0.0001:
		return 2
	return 1 if charge >= small_charge_time - 0.0001 else 0


## Ends the drift and returns the forward speed it pays out (0 unless `award`).
func finish(award: bool) -> float:
	var burst := 0.0
	if award:
		match get_level():
			1:
				burst = small_burst
			2:
				burst = large_burst
	active = false
	duration = 0.0
	charge = 0.0
	direction = 0.0
	return burst


## How hard the car turns while drifting, as a share of its normal turn rate. Steering into the
## slide tightens it, counter-steering widens it, and it never flips to the other side.
func turn_factor(steer: float, neutral: float, range_amount: float) -> float:
	return direction * (neutral + range_amount * clampf(steer * direction, -1.0, 1.0))
