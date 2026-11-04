class_name ShadowProjection
extends RefCounted

## Data-only projection helper migrated from the HTML prototype's continuous
## three-wall perimeter. A room's receiver walls are LEFT, BACK, and RIGHT.
const WALL_LIMIT: float = 10.0
const LIGHT_SIZE: float = 13.0

static func wall_u(wall: String, x: float, z: float, room_back_z: float) -> float:
	if wall == "LEFT":
		return room_back_z + 20.0 - z
	if wall == "BACK":
		return 20.0 + x + WALL_LIMIT
	if wall == "RIGHT":
		return 40.0 + z - room_back_z
	return -1.0

static func u_to_world(u: float, room_back_z: float) -> Dictionary:
	var offset := 0.08
	if u <= 20.0:
		return {"position": Vector3(-WALL_LIMIT + offset, 0.0, room_back_z + 20.0 - u), "rotation": PI / 2.0, "wall": "LEFT"}
	if u <= 40.0:
		return {"position": Vector3(u - 30.0, 0.0, room_back_z - offset), "rotation": 0.0, "wall": "BACK"}
	return {"position": Vector3(WALL_LIMIT - offset, 0.0, room_back_z + u - 40.0), "rotation": -PI / 2.0, "wall": "RIGHT"}

static func zone(center_u: float, y_center: float, width: float = LIGHT_SIZE, height: float = LIGHT_SIZE) -> Dictionary:
	return {"u_min": center_u - width * 0.5, "u_max": center_u + width * 0.5,
		"y_min": maxf(0.0, y_center - height * 0.5), "y_max": y_center + height * 0.5}

static func is_illuminated(u: float, y: float, zones: Array[Dictionary]) -> bool:
	for item in zones:
		if u >= item.u_min and u <= item.u_max and y >= item.y_min and y <= item.y_max:
			return true
	return false

static func box_platform(center_u: float, width: float, low_y: float, high_y: float, zone_data: Dictionary) -> Dictionary:
	return {"u_min": maxf(center_u - width * 0.5, zone_data.u_min),
		"u_max": minf(center_u + width * 0.5, zone_data.u_max),
		"y_min": low_y, "y_max": high_y}
