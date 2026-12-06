extends CanvasLayer
## Test scenes only: live values of the buggy on screen, the same numbers as graphs under
## Debugger > Monitors > Game, and a key that reloads the scene. It shows values and judges
## nothing. Removed from release builds.

@export var player: PlayerVehicle
@export var label: Label
@export var reload_key: Key = KEY_R

var _monitors: Dictionary[StringName, Callable] = {}
var _last_drift: String = "no"
var _last_landing: String = "none yet"


func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()
		return
	# Monitor values can't be negative, so the slip angle is shown without its sign.
	_monitors = {
		&"game/speed": func() -> float: return player.get_speed(),
		&"game/slip_angle": func() -> float: return absf(_slip_degrees()),
		&"game/boost": func() -> float: return player.boost.level,
	}
	for id in _monitors:
		if not Performance.has_custom_monitor(id):
			Performance.add_custom_monitor(id, _monitors[id])
	player.air.landed.connect(func(seconds: float, clean: bool) -> void:
		_last_landing = "%.1f s, %s (%d deg off the ground)" % [seconds, "CLEAN" if clean else "rough", roundi(player.air.last_landing_angle)])
	player.drift.ended.connect(func(seconds: float, boosted: bool) -> void:
		_last_drift = "last %.1f s, %s" % [seconds, "burst paid" if boosted else "no burst"])


func _exit_tree() -> void:
	for id in _monitors:
		if Performance.has_custom_monitor(id):
			Performance.remove_custom_monitor(id)


func _process(_delta: float) -> void:
	var speed := player.get_speed()
	label.text = "\n".join([
		"speed  %.1f m/s  (%d km/h)     slip  %d deg%s" % [speed, roundi(speed * 3.6), roundi(_slip_degrees()), _overspeed_state()],
		"drift  %s     boost  %d / %d  %s" % [_drift_state(), roundi(player.boost.level),
				roundi(PlayerData.boost_capacity), _boost_state()],
		"%s     last landing  %s" % [_air_state(), _last_landing],
		_respawn_state(),
		"health  %d / %d     scrap  %d     depth  %d     run  %s" % [ceili(PlayerData.current_health),
				roundi(PlayerData.max_health), PlayerData.scrap_currency, GameManager.get_depth(),
				"active" if GameManager.run_active else "off"],
		"save file  %s     [%s] reload scene" % ["IN USE" if PlayerData.saving_enabled else "off (scenario)",
				OS.get_keycode_string(reload_key)],
	])


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == reload_key:
		get_tree().reload_current_scene()


func _drift_state() -> String:
	var drift := player.drift
	if not drift.active:
		return _last_drift
	return "level %d, %.1f s, burst +%d m/s" % [drift.level, drift.charge, roundi(drift.get_burst())]


func _respawn_state() -> String:
	var respawn := player.respawn
	var text := "invulnerable  %.1f s     stuck  %.1f / %.1f s     safe points  %d     ground  %s" % [
			player.invulnerability_timer.time_left, respawn.stuck_timer, respawn.stuck_time, respawn.safe_transforms.size(),
			"UNSAFE, not stored" if player.is_on_unsafe_ground() else "safe"]
	return text + ("     RESPAWNING %.1f s" % respawn.delay_timer.time_left if respawn.active else "")


func _air_state() -> String:
	var air := player.air
	if not air.airborne:
		return "on the floor"
	return "AIR %.1f s, pitch %d, roll %d deg" % [air.air_time, roundi(rad_to_deg(air.pitch)), roundi(rad_to_deg(air.roll))]


func _overspeed_state() -> String:
	var left := player.overspeed_timer.time_left
	return "     over top speed allowed %.1f s" % left if left > 0.0 else ""


func _boost_state() -> String:
	var boost := player.boost
	if boost.active:
		return "ON"
	if boost.is_empty_locked:
		return "LOCKED until %d" % roundi(boost.restart_level)
	if not boost.regen_delay.is_stopped():
		return "refill in %.1f s" % boost.regen_delay.time_left
	return ""


## Angle between where the nose points and where the buggy is going. Positive = sliding right.
func _slip_degrees() -> float:
	var forward := player.velocity.dot(-player.global_transform.basis.z)
	var sideways := player.velocity.dot(player.global_transform.basis.x)
	if player.get_speed() < 0.5:
		return 0.0
	return rad_to_deg(atan2(sideways, absf(forward)))
