extends RefCounted
## Which imported model each vehicle in the game wears. The builders read this, fit each model to
## the game's collision box and turn it to face -Z (every pack models its front toward +Z).

const ROOT := "res://assets/"

const PLAYER := ROOT + "sami_truck/Truck 2.0.fbx"
const PLAYER_ALTERNATIVE := ROOT + "rgs_vehicles/monster_truck/Monster Truck.fbx"

## Enemy and boss scene name -> model path. Picked so each silhouette reads differently.
const ENEMIES := {
	"RammerEnemy": ROOT + "cosmo_cars/armor.glb",
	"FireCaster": ROOT + "cosmo_cars/rally.glb",
	"MortarBuggy": ROOT + "zsky_military/Jeep.fbx",
	"Juggernaut": ROOT + "zsky_military/Scout_Car.fbx",
	"PyreArchon": ROOT + "cosmo_cars/lamb.glb",
	"SiegeCrawler": ROOT + "zsky_military/Super_Tank.fbx",
}
