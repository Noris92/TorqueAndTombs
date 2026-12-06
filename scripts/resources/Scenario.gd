class_name Scenario
extends Resource
## A starting state for a test scene: what the player owns and how deep they are.
## A ScenarioLoader node applies it in place of the save file. Save them in data/scenarios/.

@export var scrap: int = 0
## Bought in this order, free of charge. List an upgrade once per tier.
@export var purchases: Array[UpgradeResource] = []
## Successful runs so far. 0 is the first run; each level makes enemies tougher.
@export_range(0, 20) var depth_level: int = 0
## Share of full health the buggy starts with.
@export_range(0.05, 1.0, 0.05) var health_ratio: float = 1.0
## Counts as being in a run: combos score, enemies scale with depth, scrap adds to the run total.
@export var run_active: bool = false
