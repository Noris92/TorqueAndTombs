class_name ScenarioLoader
extends Node
## Starts the scene it is in from a Scenario, not from the save file. Test scenes only.
## The scenario is in place before any node of the scene is ready, so the buggy, the HUD and the
## shop all read its state. Reloading the scene applies it again.
## Saving stays off until the game is restarted, so the player's save is never touched.

@export var scenario: Scenario


func _enter_tree() -> void:
	if scenario == null:
		push_warning("ScenarioLoader: no scenario assigned, the save file is used.")
		return
	# When the game starts on this scene, every node enters the tree before any is ready, the
	# autoloads included: PlayerData has not loaded the save yet and would load it over the
	# scenario. Its ready signal still comes before this scene's nodes are ready.
	if PlayerData.is_node_ready():
		_apply()
	else:
		PlayerData.ready.connect(_apply, CONNECT_ONE_SHOT)


func _apply() -> void:
	PlayerData.begin_scenario(scenario)
	GameManager.run_active = scenario.run_active
