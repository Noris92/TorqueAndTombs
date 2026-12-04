extends SceneTree
## Regenerates every model, scene and data file in this project.
## Run from the project folder:
##   Godot_v4.x_console.exe --headless --path . -s res://tools/build.gd
## WARNING: this overwrites scenes/, models/, materials/, audio/, data/ and ui/.
## Exception: the car's mount and muzzle transforms and each weapon model's root transform
## are read from the saved scenes and kept.

func _init() -> void:
	# Wait one frame so the PlayerData / GameManager autoloads exist before game scripts compile.
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	# Fixed seed: regenerating gives the same files, so diffs only show real changes.
	seed(1)
	var builder: Node = load("res://tools/builder_levels.gd").new()
	root.add_child(builder)
	var ok: bool = builder.build_all()
	quit(0 if ok else 1)
