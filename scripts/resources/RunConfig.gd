class_name RunConfig
extends Resource
## Rules for runs, difficulty and scoring. The values live in data/run_config.tres.

@export_group("Run")
## Fraction of the scrap picked up during a run that is lost when the buggy is wrecked.
@export var death_scrap_penalty: float
## Bonus scrap for reaching the exit teleporter.
@export var run_success_bonus: int
## Seconds between being wrecked and leaving the level.
@export var death_return_delay: float

@export_group("Depth Scaling")
## Every successful run takes you one level deeper. Per level, enemies get more health...
@export var health_per_depth: float
## ...hit harder...
@export var damage_per_depth: float
## ...drive faster, up to max_speed_bonus...
@export var speed_per_depth: float
@export var max_speed_bonus: float
## ...and shoot more often, down to min_fire_cooldown_factor of the cooldown.
@export var fire_rate_per_depth: float
@export var min_fire_cooldown_factor: float
## Extra enemies added to every wave per 2 levels of depth (capped).
@export var max_extra_enemies_per_wave: int
## Enemy scrap drops grow a little with depth so upgrades stay within reach.
@export var scrap_per_depth: float

@export_group("Score")
@export var score_per_scrap: int
@export var score_per_kill: int
@export var score_per_room: int
## Per step of the best combo multiplier.
@export var score_per_combo: int
@export var score_boss_bonus: int
## A successful run scores for every second it finishes under this time.
@export var score_par_seconds: float
@export var score_per_second_under_par: float
## Share added to a successful score per depth past the first.
@export var score_depth_bonus: float
