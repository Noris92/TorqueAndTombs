class_name TargetSelector
extends RefCounted
## Picks the auto turret's target: scores candidates on distance, how far the
## turret would have to turn and how threatening they are, and sticks with the current one unless
## something else is clearly better.

var distance_weight: float = 0.5
var turn_weight: float = 0.3
var threat_weight: float = 0.2
## Another target must score this many times higher to take over.
var switch_margin: float = 1.2


## `turn` is in radians, `threat` 0..1. Higher scores win; keep the result at 0 or above.
func score(distance: float, reach: float, turn: float, threat: float) -> float:
	var closeness := 1.0 - clampf(distance / maxf(reach, 0.01), 0.0, 1.0)
	var alignment := 1.0 - clampf(absf(turn) / PI, 0.0, 1.0)
	return distance_weight * closeness + turn_weight * alignment + threat_weight * clampf(threat, 0.0, 1.0)


## `scores` maps candidate node -> score. Returns the node to aim at, or null.
func choose(scores: Dictionary, current: Node3D) -> Node3D:
	var best: Node3D = null
	var best_score := -INF
	for candidate in scores:
		if scores[candidate] > best_score:
			best = candidate
			best_score = scores[candidate]
	if current != null and scores.has(current) and best_score < float(scores[current]) * switch_margin:
		return current
	return best


## Where to shoot so a projectile at `speed` meets a target moving at a steady `velocity`.
static func lead_point(origin: Vector3, target: Vector3, velocity: Vector3, speed: float) -> Vector3:
	var offset := target - origin
	var a := velocity.length_squared() - speed * speed
	var b := 2.0 * offset.dot(velocity)
	var c := offset.length_squared()
	var time := -1.0
	if absf(a) < 0.001:
		if absf(b) > 0.001:
			time = -c / b
	else:
		var discriminant := b * b - 4.0 * a * c
		if discriminant >= 0.0:
			var first := (-b - sqrt(discriminant)) / (2.0 * a)
			var second := (-b + sqrt(discriminant)) / (2.0 * a)
			time = minf(first, second) if minf(first, second) > 0.0 else maxf(first, second)
	return target if time <= 0.0 else target + velocity * time
