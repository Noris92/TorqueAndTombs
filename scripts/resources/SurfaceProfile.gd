class_name SurfaceProfile
extends Resource
## How a floor changes handling. Give a floor body the metadata "surface": either one
## of these resources or the name of a preset in data/surfaces/. No metadata = the
## vehicle's default surface.

const PRESET_FOLDER := "res://data/surfaces"

@export var grip_multiplier: float = 1.0
@export var top_speed_multiplier: float = 1.0


## The preset saved as data/surfaces/<preset>.tres, or null if there is none.
static func from_preset(preset: String) -> SurfaceProfile:
	var path := PRESET_FOLDER.path_join(preset + ".tres")
	if not ResourceLoader.exists(path):
		push_warning("SurfaceProfile: unknown surface '%s'." % preset)
		return null
	return load(path) as SurfaceProfile
