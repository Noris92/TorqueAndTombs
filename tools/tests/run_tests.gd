extends SceneTree
## Headless checks: Godot_console.exe --headless --path . -s res://tools/tests/run_tests.gd
## Add "-- --contracts-only" to stop after the scene contracts (a few seconds).

func _init() -> void:
	process_frame.connect(_boot, CONNECT_ONE_SHOT)


func _boot() -> void:
	var contract_failures: int = load("res://tools/tests/scene_contract_test.gd").new().run()
	if contract_failures > 0 or OS.get_cmdline_user_args().has("--contracts-only"):
		quit(contract_failures)
		return
	var tests: Node = load("res://tools/tests/test_body.gd").new()
	root.add_child(tests)
