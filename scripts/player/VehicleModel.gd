class_name VehicleModel
extends Node3D
## A truck's body and wheels, kept as its own scene so a different model is a subscene swap.
## The model must face -Z.

## Spin with speed and steer with input (rotation is set on these nodes, so use pivots).
@export var front_wheels: Array[Node3D] = []
## Spin with speed only.
@export var rear_wheels: Array[Node3D] = []
@export var wheel_radius: float = 0.45
