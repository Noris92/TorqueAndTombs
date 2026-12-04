class_name Mine
extends Node3D
## Half-buried mine. The player driving over `trigger_area` arms it: the light blinks for
## `arm_time`, then it explodes once, hurting and pushing away everything in `blast_radius`.

signal exploded

@export var damage: float = 25.0
@export var blast_radius: float = 4.5
@export var knockback_force: float = 16.0
@export var arm_time: float = 0.25
## Bodies the blast can hit (Player + Enemies).
@export_flags_3d_physics var blast_mask: int = 6
@export var explosion_effect: PackedScene
@export var explosion_sound: AudioStream
@export var arm_sound: AudioStream
## Defaults to the child named "TriggerArea".
@export var trigger_area: Area3D
## Defaults to the child named "Light".
@export var light: Light3D

var is_armed: bool = false


func _ready() -> void:
	if trigger_area == null:
		trigger_area = get_node_or_null("TriggerArea") as Area3D
	if light == null:
		light = get_node_or_null("Light") as Light3D
	if trigger_area != null:
		trigger_area.body_entered.connect(_on_trigger_body_entered)


func _on_trigger_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		arm()


func arm() -> void:
	if is_armed:
		return
	is_armed = true
	GameManager.play_sfx_3d(arm_sound, global_position)
	if light != null:
		var blink := create_tween().set_loops()
		blink.tween_property(light, "light_energy", 6.0, 0.08)
		blink.tween_property(light, "light_energy", 0.0, 0.08)
	get_tree().create_timer(arm_time, false).timeout.connect(explode)


func explode() -> void:
	if not is_inside_tree():
		return
	var shape := SphereShape3D.new()
	shape.radius = blast_radius
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = shape
	params.transform = Transform3D(Basis.IDENTITY, global_position)
	params.collision_mask = blast_mask
	var hit_bodies: Array[Node] = []
	for hit in get_world_3d().direct_space_state.intersect_shape(params, 32):
		var body := hit.get("collider") as Node3D
		if body == null or hit_bodies.has(body) or not body.has_method("take_damage"):
			continue
		hit_bodies.append(body)
		body.take_damage(damage, self)
		var push := (body.global_position - global_position) * Vector3(1, 0, 1)
		var impulse := (push.normalized() if push.length() > 0.1 else Vector3.BACK) * knockback_force
		if body.has_method("apply_knockback"):
			body.apply_knockback(impulse)
		elif body.has_method("add_impulse"):
			body.add_impulse(impulse)
	GameManager.spawn_effect(explosion_effect, global_position)
	GameManager.play_sfx_3d(explosion_sound, global_position)
	exploded.emit()
	queue_free()
