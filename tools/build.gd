extends SceneTree
## Regenerates the enemy scenes, the dungeon rooms and Dungeon.tscn.
## Run from the project folder:
##   Godot_v4.x_console.exe --headless --path . -s res://tools/build.gd
## WARNING: this overwrites scenes/enemies/, scenes/world/rooms/ and scenes/world/Dungeon.tscn,
## including any edits made to them in the editor. Every other scene and resource is hand-authored.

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
