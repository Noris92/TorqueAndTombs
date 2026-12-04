extends RefCounted
## Which imported model each enemy wears. The builder reads this, fits each model to
## the game's collision box and turn it to face -Z (every pack models its front toward +Z).

const ROOT := "res://assets/"

## Enemy and boss scene name -> model path. Picked so each silhouette reads differently.
const ENEMIES := {
	"RammerEnemy": ROOT + "cosmo_cars/armor.glb",
	"FireCaster": ROOT + "cosmo_cars/rally.glb",
	"MortarBuggy": ROOT + "zsky_military/Jeep.fbx",
	"Juggernaut": ROOT + "zsky_military/Scout_Car.fbx",
	"PyreArchon": ROOT + "cosmo_cars/lamb.glb",
	"SiegeCrawler": ROOT + "zsky_military/Super_Tank.fbx",
}
