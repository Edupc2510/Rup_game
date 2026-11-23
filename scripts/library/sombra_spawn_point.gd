@tool
class_name SombraSpawnPoint
extends Marker3D
## Where the body appears in the underground world. `spawn_id` matches the return_spawn_id of
## the door/fragment the player comes back from ("arrival", "installation_1"...). The node's
## -Z axis (Godot forward) is the direction the body faces.

@export var spawn_id := "arrival"
@export_multiline var arrival_message := ""
