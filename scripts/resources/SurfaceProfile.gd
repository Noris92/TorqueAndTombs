class_name SurfaceProfile
extends Resource
## How a floor changes handling. Give a floor body the metadata "surface": either one
## of these resources or a preset name ("stone", "metal", "oil", "rubble"). No metadata = stone.

const PRESETS: Dictionary = {
	"stone": [1.0, 1.0],
	"metal": [0.85, 1.0],
	"oil": [0.3, 1.0],
	"rubble": [1.0, 0.8],
}

@export var grip_multiplier: float = 1.0
@export var top_speed_multiplier: float = 1.0


static func from_preset(preset: String) -> SurfaceProfile:
	var profile := SurfaceProfile.new()
	if PRESETS.has(preset):
		profile.grip_multiplier = PRESETS[preset][0]
		profile.top_speed_multiplier = PRESETS[preset][1]
	else:
		push_warning("SurfaceProfile: unknown surface '%s'." % preset)
	return profile
