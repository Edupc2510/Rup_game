extends "res://tools/builder_base.gd"
## AUTHORING TOOL — writes the new reusable library scenes (enemy, hiding places, hazards, shadow
## tutorial pieces, entrances, vehicles, industrial set dressing, hint notes). Run once:
##   Godot --headless --path . --script res://tools/build_library.gd
## Every model here is a primitive PLACEHOLDER grouped under named nodes: replace the meshes
## (or drop a .glb inside) in the editor; scripts never depend on the mesh shapes.

const RUST := Color(0.24, 0.12, 0.07)
const IRON := Color(0.1, 0.1, 0.11)
const AMBER := Color(1.0, 0.68, 0.38)

func _initialize() -> void:
	_parse_args()
	build(LIB + "Enemy/extractor.tscn", _extractor)
	build("res://archive/shadow_tutorial_3d/library/Enemy/extractor_silhouette.tscn", _extractor_silhouette)
	build(LIB + "Hiding/locker.tscn", _locker)
	build(LIB + "Hiding/boiler_hideout.tscn", _boiler_hideout)
	build(LIB + "Hazards/steam_vent.tscn", _steam_vent)
	build(LIB + "Hazards/wall_spikes.tscn", _wall_spikes)
	build(LIB + "Hazards/wall_crusher.tscn", _wall_crusher)
	build(LIB + "Hazards/wall_saw.tscn", _wall_saw)
	build("res://archive/shadow_tutorial_3d/library/Runner/runner_lamp.tscn", _runner_lamp)
	build("res://archive/shadow_tutorial_3d/library/Runner/runner_crate.tscn", _runner_crate.bind(Vector2(1.6, 1.4)))
	build("res://archive/shadow_tutorial_3d/library/Runner/runner_crate_tall.tscn", _runner_crate.bind(Vector2(1.6, 2.8)))
	build("res://archive/shadow_tutorial_3d/library/Runner/runner_girder.tscn", _runner_girder)
	build("res://archive/shadow_tutorial_3d/library/Runner/runner_shutter.tscn", _runner_shutter)
	build("res://archive/shadow_tutorial_3d/library/Runner/runner_lever.tscn", _runner_lever)
	build("res://archive/shadow_tutorial_3d/library/Runner/runner_marker.tscn", _runner_marker)
	build(LIB + "Tutorial/hint_note.tscn", _hint_note)
	build(LIB + "World/installation_entrance.tscn", _entrance)
	build(LIB + "World/core_gate.tscn", _core_gate)
	build(LIB + "World/star_socket.tscn", _star_socket)
	build(LIB + "World/light_portal.tscn", _portal)
	build(LIB + "World/spawn_point.tscn", _spawn_point)
	build(LIB + "Vehicles/abandoned_truck.tscn", _truck)
	build(LIB + "Vehicles/mine_cart.tscn", _mine_cart)
	build(LIB + "Industrial/shack.tscn", _shack)
	build(LIB + "Industrial/smokestack.tscn", _smokestack)
	build(LIB + "Industrial/water_tank.tscn", _water_tank)
	build(LIB + "Industrial/lamp_post.tscn", _lamp_post)
	build(LIB + "Industrial/rock_spire.tscn", _rock_spire)
	build(LIB + "Industrial/gear_wheel.tscn", _gear_wheel)
	build(LIB + "Industrial/wall_pipe_bank.tscn", _wall_pipe_bank)
	build(LIB + "Movable_Lanterns/blinking_lantern.tscn", _blinking_lantern)
	build(LIB + "Hazards/smoke_vent.tscn", _smoke_vent)
	build(LIB + "Hazards/smoke_pipe.tscn", _smoke_pipe)
	build(LIB + "Hazards/red_searchlight.tscn", _red_searchlight)
	build(LIB + "Hazards/red_window_lights.tscn", _red_windows)
	build(LIB + "World/descent_hole.tscn", _descent_hole)
	build(LIB + "Levers/machine_stand.tscn", _machine_stand)
	build(LIB + "Levers/lever_tower.tscn", _lever_tower)
	for item in KIT:
		build(LIB + "Industrial/kit_%s.tscn" % item[0], _kit.bind(item[0], item[1], item[2]))
	print("Library done.")
	quit(0)

# ---------------------------------------------------------------- enemy
func _extractor() -> Node:
	var mon := begin(Node3D.new(), "Extractor", "res://scripts/library/sombra_monster.gd")
	mon.set_meta("keep_in_shadow_view", true)
	var rust := pbr("rusted_metal")
	var dark := col(IRON, 0.55, 0.8)
	var body := node3d(mon, "Body", Vector3(0, 4.3, 0))
	cyl(body, "Hull", 0.95, 1.35, 2.3, Vector3.ZERO, rust)
	cyl(body, "Collar", 1.45, 1.45, 0.25, Vector3(0, -1.1, 0), dark)
	# The soul drum: a glass chamber on its chest where the extracted light swirls.
	cyl(body, "SoulDrum", 0.55, 0.55, 0.9, Vector3(0, -0.1, 1.05), glow(Color(0.55, 0.85, 0.75), 1.6), Vector3(90, 0, 0))
	for i in range(3): box(body, "DrumBar_%d" % i, Vector3(0.06, 1.2, 0.06), Vector3(-0.35 + i * 0.35, -0.1, 1.55), dark)
	box(body, "Hood", Vector3(1.5, 0.9, 1.7), Vector3(0, 1.55, 0.3), dark, false, Vector3(-12, 0, 0))
	box(body, "Jaw", Vector3(1.2, 0.25, 0.9), Vector3(0, 0.95, 0.85), rust, false, Vector3(8, 0, 0))
	ball(body, "Eye", 0.3, Vector3(0, 1.45, 1.18), glow(Color(0.85, 0.75, 0.45), 4.0))
	spot(body, "Searchlight", Vector3(0, 1.45, 1.3), Vector3(0, -4.3, 9.0), Color(1.0, 0.85, 0.6), 3.0, 16.0, 24.0)
	cyl(body, "Stack_L", 0.14, 0.2, 1.9, Vector3(-0.6, 2.0, -0.7), rust)
	cyl(body, "Stack_R", 0.14, 0.2, 1.6, Vector3(0.6, 1.9, -0.75), rust)
	var arm := node3d(mon, "Arm", Vector3(1.3, 5.0, 0.3))
	box(arm, "Upper", Vector3(0.24, 0.24, 2.6), Vector3(0, -0.4, 1.2), rust, false, Vector3(20, 0, 0))
	box(arm, "Fore", Vector3(0.2, 0.2, 2.2), Vector3(0, -1.7, 2.7), dark, false, Vector3(55, 0, 0))
	for i in range(3):
		box(arm, "Claw_%d" % i, Vector3(0.07, 0.07, 0.9), Vector3(-0.18 + i * 0.18, -2.5, 3.45), dark, false, Vector3(70, -20 + i * 20, 0))
	var legs := node3d(mon, "Legs")
	var corners := [Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1)]
	for i in range(4):
		var c: Vector2 = corners[i]
		var leg := node3d(legs, "Leg%d" % i, Vector3(c.x * 0.9, 3.4, c.y * 0.8))
		box(leg, "Thigh", Vector3(0.22, 2.0, 0.22), Vector3(c.x * 0.45, -0.85, c.y * 0.25), rust, false, Vector3(c.y * -14.0, 0, c.x * -16.0))
		box(leg, "Shin", Vector3(0.16, 2.0, 0.16), Vector3(c.x * 0.8, -2.5, c.y * 0.45), dark)
		box(leg, "Foot", Vector3(0.5, 0.12, 0.65), Vector3(c.x * 0.8, -3.33, c.y * 0.5), dark)
	return mon

func _extractor_silhouette() -> Node:
	var chaser := begin(Node3D.new(), "ExtractorSilhouette", "res://archive/shadow_tutorial_3d/scripts/runner_chaser.gd")
	var shade := ink()
	var shape := node3d(chaser, "Shape")
	box(shape, "Body", Vector3(2.6, 2.4, 0.02), Vector3(-1.4, 5.0, 0), shade, false, Vector3(0, 0, -6))
	box(shape, "Hood", Vector3(1.8, 1.0, 0.02), Vector3(-0.6, 6.6, 0), shade, false, Vector3(0, 0, -14))
	box(shape, "Stack", Vector3(0.3, 1.8, 0.02), Vector3(-2.3, 6.9, 0), shade)
	for i in range(4):
		box(shape, "Leg_%d" % i, Vector3(0.22, 4.2, 0.02), Vector3(-2.6 + i * 0.85, 2.0, 0), shade, false, Vector3(0, 0, -18 + i * 12))
	box(shape, "Arm", Vector3(3.2, 0.24, 0.02), Vector3(0.6, 4.2, 0), shade, false, Vector3(0, 0, -24))
	for i in range(3): box(shape, "Claw_%d" % i, Vector3(0.9, 0.08, 0.02), Vector3(2.3, 3.4 + i * 0.12, 0), shade, false, Vector3(0, 0, -40 + i * 25))
	ball(chaser, "Eye", 0.24, Vector3(-0.1, 6.5, 0.05), glow(Color(1.0, 0.2, 0.1), 6.0))
	omni(chaser, "EyeGlow", Vector3(-0.1, 6.5, 0.6), Color(1.0, 0.25, 0.1), 2.0, 5.0)
	return chaser

# ---------------------------------------------------------------- hiding
func _locker() -> Node:
	var spot_node := begin(StaticBody3D.new(), "Locker", "res://scripts/library/sombra_hide_spot.gd")
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(1.1, 2.3, 0.8)
	shape.shape = box_shape
	shape.position = Vector3(0, 1.15, 0)
	add(spot_node, shape, "Collision")
	var model := node3d(spot_node, "Model")
	box(model, "Cabinet", Vector3(1.1, 2.3, 0.75), Vector3(0, 1.15, -0.02), pbr("rusted_metal"))
	box(model, "Top", Vector3(1.16, 0.06, 0.8), Vector3(0, 2.32, 0), col(IRON, 0.6, 0.7))
	var door := node3d(spot_node, "Door", Vector3(-0.55, 0, 0.38))
	box(door, "Panel", Vector3(1.08, 2.2, 0.05), Vector3(0.54, 1.12, 0), col(Color(0.2, 0.22, 0.2), 0.7, 0.6))
	for i in range(5): box(door, "Vent_%d" % i, Vector3(0.6, 0.035, 0.02), Vector3(0.54, 1.75 + i * 0.07, 0.03), col(Color(0.02, 0.02, 0.02)))
	box(door, "Handle", Vector3(0.05, 0.2, 0.05), Vector3(0.95, 1.1, 0.05), col(IRON, 0.4, 0.9))
	return spot_node

func _boiler_hideout() -> Node:
	var spot_node := begin(StaticBody3D.new(), "BoilerHideout", "res://scripts/library/sombra_hide_spot.gd")
	spot_node.set("exit_offset", Vector3(0, 0, 1.7))
	spot_node.set("prompt_text", "E   Meterse en la caldera")
	var shape := CollisionShape3D.new()
	var cshape := CylinderShape3D.new()
	cshape.radius = 1.15
	cshape.height = 2.8
	shape.shape = cshape
	shape.position = Vector3(0, 1.15, 0)
	shape.rotation_degrees = Vector3(0, 0, 90)
	add(spot_node, shape, "Collision")
	var model := node3d(spot_node, "Model")
	cyl(model, "Drum", 1.15, 1.15, 2.8, Vector3(0, 1.15, 0), pbr("rusted_metal"), Vector3(0, 0, 90))
	for x in [-1.1, 0.0, 1.1]: cyl(model, "Band_%d" % int(x * 10), 1.2, 1.2, 0.12, Vector3(x, 1.15, 0), col(IRON, 0.6, 0.8), Vector3(0, 0, 90))
	box(model, "CradleL", Vector3(0.3, 0.5, 2.0), Vector3(-0.9, 0.25, 0), col(IRON))
	box(model, "CradleR", Vector3(0.3, 0.5, 2.0), Vector3(0.9, 0.25, 0), col(IRON))
	var door := node3d(spot_node, "Door", Vector3(-0.45, 0.7, 1.15))
	box(door, "Hatch", Vector3(0.9, 0.9, 0.06), Vector3(0.45, 0.45, 0), col(Color(0.18, 0.15, 0.12), 0.7, 0.6))
	return spot_node

# ---------------------------------------------------------------- hazards
func _steam_vent() -> Node:
	var hazard := begin(Node3D.new(), "SteamVent", "res://scripts/library/sombra_hazard.gd")
	hazard.set("size", Vector3(1.6, 2.4, 1.6))
	hazard.set("active_time", 1.4)
	hazard.set("inactive_time", 2.2)
	hazard.set("death_message", "El vapor quema la tela. Espera a que se apague antes de cruzar.")
	box(hazard, "Grate", Vector3(1.6, 0.06, 1.6), Vector3(0, 0.03, 0), col(IRON, 0.5, 0.8))
	for i in range(5): box(hazard, "Slat_%d" % i, Vector3(1.5, 0.07, 0.08), Vector3(0, 0.05, -0.6 + i * 0.3), col(Color(0.02, 0.02, 0.02)))
	var active := node3d(hazard, "ActiveVisual")
	particles(active, "Steam", Vector3(0, 0.1, 0), Color(0.85, 0.88, 0.9, 0.35), 40, 4.0, 12.0, 0.8, 0.8)
	var column := cyl(active, "SteamColumn", 0.75, 0.55, 2.4, Vector3(0, 1.2, 0), smoke_material(Color(0.85, 0.87, 0.9, 0.4)))
	column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	omni(active, "Glow", Vector3(0, 0.6, 0), Color(0.9, 0.85, 0.7), 0.6, 3.0)
	var sound := AudioStreamPlayer3D.new()
	sound.stream = load("res://assets/audio/steam_hiss.wav")
	sound.volume_db = -8.0
	add(hazard, sound, "Sound")
	return hazard

func _wall_spikes() -> Node:
	var hazard := begin(Node3D.new(), "WallSpikes", "res://scripts/library/sombra_hazard.gd")
	hazard.set("size", Vector3(2.5, 0.7, 1.4))
	hazard.set("affects_body", false)
	hazard.set("affects_shadow", true)
	hazard.set("death_message", "Los pinchos desgarran la sombra.")
	var iron := col(Color(0.22, 0.2, 0.18), 0.45, 0.9)
	var strip := inst(hazard, LIB + "Industrial/kit_spike_strip.tscn", "SpikeStrip", Vector3(0, 0, 0.3))
	(strip as Node3D).scale = Vector3(1.25, 1.1, 1.0)
	return hazard

func _wall_crusher() -> Node:
	var hazard := begin(Node3D.new(), "WallCrusher", "res://scripts/library/sombra_hazard.gd")
	hazard.set("size", Vector3(1.8, 3.2, 1.4))
	hazard.set("affects_body", false)
	hazard.set("affects_shadow", true)
	hazard.set("active_time", 1.1)
	hazard.set("inactive_time", 1.6)
	hazard.set("death_message", "La prensa aplasta la silueta. Cruza cuando suba.")
	box(hazard, "Housing", Vector3(2.2, 1.0, 1.2), Vector3(0, 4.0, 0.6), pbr("rusted_metal"))
	cyl(hazard, "Piston", 0.18, 0.18, 2.0, Vector3(0, 3.0, 0.6), col(IRON, 0.4, 0.9))
	var raised := node3d(hazard, "RaisedHead")
	box(raised, "Head", Vector3(1.8, 0.6, 1.0), Vector3(0, 3.1, 0.6), col(IRON, 0.5, 0.8))
	var active := node3d(hazard, "ActiveVisual")
	box(active, "Head", Vector3(1.8, 3.1, 1.0), Vector3(0, 1.55, 0.6), col(Color(0.16, 0.14, 0.12), 0.6, 0.8))
	var sound := AudioStreamPlayer3D.new()
	sound.stream = load("res://assets/audio/monster_step.wav")
	sound.volume_db = -10.0
	add(hazard, sound, "Sound")
	return hazard

func _wall_saw() -> Node:
	# For the rooms: a saw blade on a receiver wall that tears the shadow while it spins.
	var hazard := begin(Node3D.new(), "WallSaw", "res://scripts/library/sombra_hazard.gd")
	hazard.set("size", Vector3(1.6, 1.6, 1.0))
	hazard.set("affects_body", false)
	hazard.set("affects_shadow", true)
	hazard.set("active_time", 1.3)
	hazard.set("inactive_time", 1.9)
	hazard.set("death_message", "La sierra corta la silueta.")
	cyl(hazard, "Hub", 0.15, 0.15, 0.3, Vector3(0, 0.8, 0.15), col(IRON), Vector3(90, 0, 0))
	var active := node3d(hazard, "ActiveVisual")
	cyl(active, "Blade", 0.8, 0.8, 0.04, Vector3(0, 0.8, 0.25), col(Color(0.5, 0.48, 0.45), 0.3, 1.0), Vector3(90, 0, 0), false, 16)
	omni(active, "Sparks", Vector3(0, 0.8, 0.6), Color(1.0, 0.6, 0.25), 1.2, 3.0)
	var sound := AudioStreamPlayer3D.new()
	sound.stream = load("res://assets/audio/column_grind.wav")
	sound.volume_db = -12.0
	add(hazard, sound, "Sound")
	return hazard

# ---------------------------------------------------------------- shadow tutorial pieces
func _runner_lamp() -> Node:
	var light := begin(Node3D.new(), "RunnerLamp", "res://archive/shadow_tutorial_3d/scripts/runner_light.gd")
	var spot_light := SpotLight3D.new()
	spot_light.light_color = AMBER
	spot_light.light_energy = 42.0
	spot_light.spot_attenuation = 0.6
	spot_light.shadow_enabled = false
	add(light, spot_light, "Lamp")
	var model := node3d(light, "LampModel")
	cyl(model, "Shade", 0.12, 0.55, 0.45, Vector3.ZERO, pbr("rusted_metal"))
	ball(model, "Bulb", 0.16, Vector3(0, -0.18, 0), glow(AMBER, 5.0))
	box(model, "Chain", Vector3(0.04, 6.0, 0.04), Vector3(0, 3.2, 0), col(IRON))
	return light

func _runner_crate(size: Vector2) -> Node:
	var caster := begin(Node3D.new(), "RunnerCrate", "res://archive/shadow_tutorial_3d/scripts/runner_caster.gd")
	caster.set("size", size)
	var planks := pbr("worn_planks")
	box(caster, "Crate", Vector3(size.x, size.y, 1.6), Vector3(0, size.y * 0.5, 0), planks)
	box(caster, "BraceA", Vector3(0.1, size.y * 1.1, 0.04), Vector3(0, size.y * 0.5, 0.81), col(Color(0.2, 0.14, 0.08)), false, Vector3(0, 0, 40))
	box(caster, "BraceB", Vector3(0.1, size.y * 1.1, 0.04), Vector3(0, size.y * 0.5, 0.81), col(Color(0.2, 0.14, 0.08)), false, Vector3(0, 0, -40))
	return caster

func _runner_girder() -> Node:
	var caster := begin(Node3D.new(), "RunnerGirder", "res://archive/shadow_tutorial_3d/scripts/runner_caster.gd")
	caster.set("size", Vector2(2.6, 0.4))
	var rust := pbr("rusted_metal")
	box(caster, "Flange", Vector3(2.6, 0.08, 0.5), Vector3(0, 0.36, 0), rust)
	box(caster, "Web", Vector3(2.6, 0.26, 0.1), Vector3(0, 0.2, 0), rust)
	box(caster, "Bottom", Vector3(2.6, 0.08, 0.5), Vector3(0, 0.04, 0), rust)
	for x in [-1.0, 1.0]: box(caster, "Chain_%d" % int(x), Vector3(0.04, 8.0, 0.04), Vector3(x, 4.4, 0), col(IRON))
	return caster

func _runner_shutter() -> Node:
	var caster := begin(Node3D.new(), "RunnerShutter", "res://archive/shadow_tutorial_3d/scripts/runner_caster.gd")
	caster.set("size", Vector2(1.2, 6.5))
	caster.set("mechanism_offset", Vector3(0, 6.3, 0))
	box(caster, "Plate", Vector3(1.2, 6.5, 0.2), Vector3(0, 3.25, 0), pbr("rusted_metal"))
	for i in range(8): box(caster, "Rib_%d" % i, Vector3(1.24, 0.06, 0.24), Vector3(0, 0.4 + i * 0.8, 0), col(IRON))
	return caster

func _runner_lever() -> Node:
	var lever := begin(Node3D.new(), "RunnerLever", "res://archive/shadow_tutorial_3d/scripts/runner_lever.gd")
	# A physical mechanism standing in front of the wall (not bolted to it); the shadow world
	# sees its projection (drawn by shadow_runner.gd at this node's wall position).
	inst(lever, LIB + "Industrial/kit_lever_machine.tscn", "Machine", Vector3(0, -0.88, 1.4))
	var handle := node3d(lever, "Handle", Vector3(0, 0, 1.4), Vector3(0, 0, 35))
	box(handle, "Bar", Vector3(0.08, 0.75, 0.08), Vector3(0, 0.37, 0), col(IRON, 0.4, 0.9))
	ball(handle, "Knob", 0.09, Vector3(0, 0.76, 0), glow(Color(0.9, 0.3, 0.15), 1.5))
	return lever

func _runner_marker() -> Node:
	return begin(Node3D.new(), "RunnerMarker", "res://archive/shadow_tutorial_3d/scripts/runner_marker.gd")

func _hint_note() -> Node:
	var hint := begin(Node3D.new(), "HintNote", "res://scripts/library/sombra_hint_trigger.gd")
	hint.set("drawing", load("res://assets/hints/hint_lever.png"))
	return hint

# ---------------------------------------------------------------- world
func _entrance() -> Node:
	var door := begin(Node3D.new(), "InstallationEntrance", "res://scripts/library/sombra_sequence_door.gd")
	var concrete := pbr("damaged_concrete")
	var model := node3d(door, "Model")
	box(model, "PillarL", Vector3(1.0, 5.5, 1.2), Vector3(-2.6, 2.75, -0.6), concrete, true)
	box(model, "PillarR", Vector3(1.0, 5.5, 1.2), Vector3(2.6, 2.75, -0.6), concrete, true)
	box(model, "Lintel", Vector3(6.4, 1.2, 1.4), Vector3(0, 6.0, -0.6), pbr("rusted_metal"), true)
	box(model, "Void", Vector3(4.2, 5.4, 0.1), Vector3(0, 2.7, -1.2), ink(Color(0.0, 0.0, 0.0, 1.0)))
	box(model, "Back", Vector3(6.4, 7.0, 0.6), Vector3(0, 3.5, -1.5), concrete, true)
	cyl(model, "Shade", 0.1, 0.4, 0.35, Vector3(0, 6.9, 0.2), pbr("rusted_metal"))
	var bulb := ball(model, "Bulb", 0.14, Vector3(0, 6.7, 0.2), glow(AMBER, 5.0))
	var light := omni(model, "EntranceLight", Vector3(0, 6.2, 1.2), AMBER, 2.2, 9.0, true)
	door.set("available_visuals", paths(door, [light, bulb]))
	return door

func _core_gate() -> Node:
	var door := begin(Node3D.new(), "CoreGate", "res://scripts/library/sombra_sequence_door.gd")
	door.set("target_sequence", "boss")
	door.set("required_fragments", 2)
	door.set("radius", 3.4)
	door.set("prompt_text", "E   Usar la estrella")
	door.set("locked_message", "Una cerradura con forma de estrella. Hacen falta los dos fragmentos.")
	var rust := pbr("rusted_metal")
	var model := node3d(door, "Model")
	box(model, "Frame", Vector3(10, 12, 2.0), Vector3(0, 6, -1.4), pbr("damaged_concrete"), true)
	box(model, "LeafL", Vector3(3.6, 9.0, 0.5), Vector3(-1.85, 4.5, -0.2), rust)
	box(model, "LeafR", Vector3(3.6, 9.0, 0.5), Vector3(1.85, 4.5, -0.2), rust)
	for i in range(5):
		var a := 90.0 + i * 72.0
		box(model, "StarRay_%d" % i, Vector3(0.22, 1.3, 0.1), Vector3(cos(deg_to_rad(a)) * 0.65, 5.2 + sin(deg_to_rad(a)) * 0.65, 0.1), glow(Color(1.0, 0.85, 0.5), 1.5), false, Vector3(0, 0, a - 90.0))
	var red := omni(model, "WarningLight", Vector3(0, 10.2, 1.0), Color(1.0, 0.18, 0.1), 3.0, 14.0)
	var star_light := omni(model, "StarGlow", Vector3(0, 5.2, 1.2), Color(1.0, 0.85, 0.5), 2.0, 6.0)
	door.set("available_visuals", paths(door, [star_light]))
	red.light_energy = 2.5
	return door

func _star_socket() -> Node:
	var socket := begin(Node3D.new(), "StarSocket", "res://scripts/library/sombra_star_socket.gd")
	box(socket, "Plinth", Vector3(1.4, 1.1, 1.4), Vector3(0, 0.55, 0), pbr("aged_stone"), true)
	box(socket, "Plate", Vector3(1.0, 0.06, 1.0), Vector3(0, 1.13, 0), col(IRON, 0.4, 0.9))
	var star := node3d(socket, "Star", Vector3(0, 1.8, 0))
	for i in range(5):
		var a := 90.0 + i * 72.0
		box(star, "Ray_%d" % i, Vector3(0.18, 0.7, 0.12), Vector3(cos(deg_to_rad(a)) * 0.33, sin(deg_to_rad(a)) * 0.33, 0), glow(Color(1.0, 0.9, 0.6), 4.0), false, Vector3(0, 0, a - 90.0))
	omni(star, "StarLight", Vector3.ZERO, Color(1.0, 0.9, 0.6), 3.0, 8.0)
	return socket

func _portal() -> Node:
	var portal := begin(Node3D.new(), "LightPortal")
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 2.0
	torus.outer_radius = 2.4
	ring.mesh = torus
	ring.material_override = glow(Color(1.0, 0.92, 0.7), 6.0)
	ring.rotation_degrees = Vector3(90, 0, 0)
	ring.position = Vector3(0, 2.6, 0)
	add(portal, ring, "Ring")
	box(portal, "Veil", Vector3(4.0, 4.0, 0.02), Vector3(0, 2.6, 0), ink(Color(1.0, 0.95, 0.82, 0.55)))
	omni(portal, "PortalLight", Vector3(0, 2.6, 1.0), Color(1.0, 0.92, 0.7), 6.0, 16.0)
	particles(portal, "Motes", Vector3(0, 0.5, 0), Color(1.0, 0.9, 0.6, 0.6), 30, 1.2, 30.0, 3.0, 0.12)
	return portal

func _spawn_point() -> Node:
	return begin(Marker3D.new(), "SpawnPoint", "res://scripts/library/sombra_spawn_point.gd")

# ---------------------------------------------------------------- vehicles and industry
func _truck() -> Node:
	var truck := begin(StaticBody3D.new(), "AbandonedTruck")
	var shape := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(2.6, 2.6, 6.2)
	shape.shape = s
	shape.position = Vector3(0, 1.3, 0)
	add(truck, shape, "Collision")
	var rust := pbr("rusted_metal")
	var model := node3d(truck, "Model", Vector3.ZERO, Vector3(0, 0, 4))
	box(model, "Chassis", Vector3(2.2, 0.4, 6.0), Vector3(0, 0.75, 0), col(IRON))
	box(model, "Cab", Vector3(2.4, 1.8, 1.9), Vector3(0, 1.85, 2.0), rust)
	box(model, "Windshield", Vector3(2.0, 0.7, 0.05), Vector3(0, 2.3, 2.96), ink(Color(0.02, 0.03, 0.04, 0.9)))
	box(model, "Bed", Vector3(2.4, 0.9, 3.8), Vector3(0, 1.4, -1.0), rust)
	box(model, "BedTarp", Vector3(2.3, 1.1, 2.0), Vector3(0, 2.3, -1.6), col(Color(0.2, 0.18, 0.12)), false, Vector3(6, 0, 3))
	for p in [Vector3(-1.15, 0.5, 2.0), Vector3(1.15, 0.5, 2.0), Vector3(-1.15, 0.5, -1.8), Vector3(1.15, 0.45, -1.8)]:
		cyl(model, "Wheel_%d_%d" % [int(p.x * 10), int(p.z * 10)], 0.5, 0.5, 0.35, p, col(Color(0.05, 0.05, 0.05)), Vector3(0, 0, 90))
	ball(model, "HeadlightL", 0.15, Vector3(-0.8, 1.3, 3.0), glow(AMBER, 0.6))
	ball(model, "HeadlightR", 0.15, Vector3(0.8, 1.3, 3.0), col(Color(0.1, 0.1, 0.1)))
	return truck

func _mine_cart() -> Node:
	var cart := begin(StaticBody3D.new(), "MineCart")
	var shape := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(1.4, 1.2, 2.0)
	shape.shape = s
	shape.position = Vector3(0, 0.6, 0)
	add(cart, shape, "Collision")
	var model := node3d(cart, "Model")
	box(model, "Tub", Vector3(1.3, 0.8, 1.9), Vector3(0, 0.75, 0), pbr("rusted_metal"))
	box(model, "Ore", Vector3(1.1, 0.25, 1.6), Vector3(0, 1.1, 0), col(Color(0.12, 0.11, 0.1)))
	for z in [-0.6, 0.6]:
		for x in [-0.6, 0.6]: cyl(model, "Wheel_%d_%d" % [int(x * 10), int(z * 10)], 0.22, 0.22, 0.1, Vector3(x, 0.22, z), col(IRON), Vector3(0, 0, 90))
	return cart

func _shack() -> Node:
	# A worker's shelter: corrugated walls, slanted roof, a lit window. Someone lived here.
	var shack := begin(StaticBody3D.new(), "Shack")
	var shape := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(6.0, 4.0, 5.0)
	shape.shape = s
	shape.position = Vector3(0, 2.0, 0)
	add(shack, shape, "Collision")
	var model := node3d(shack, "Model")
	box(model, "Walls", Vector3(6.0, 3.8, 5.0), Vector3(0, 1.9, 0), pbr("rusted_metal"))
	box(model, "Roof", Vector3(6.6, 0.15, 5.8), Vector3(0, 4.15, 0), col(Color(0.16, 0.12, 0.09), 0.8, 0.5), false, Vector3(9, 0, 0))
	box(model, "Door", Vector3(1.2, 2.3, 0.06), Vector3(-1.6, 1.15, 2.52), col(Color(0.06, 0.05, 0.04)))
	box(model, "Window", Vector3(1.4, 0.9, 0.06), Vector3(1.2, 2.2, 2.52), glow(Color(1.0, 0.62, 0.3), 1.4))
	box(model, "WindowBars", Vector3(0.06, 0.9, 0.08), Vector3(1.2, 2.2, 2.55), col(IRON))
	cyl(model, "Chimney", 0.18, 0.2, 2.2, Vector3(2.2, 4.8, -1.4), pbr("rusted_metal"))
	omni(model, "WindowLight", Vector3(1.2, 2.2, 3.4), Color(1.0, 0.6, 0.3), 1.3, 6.0)
	return shack

func _smokestack() -> Node:
	var stack := begin(StaticBody3D.new(), "Smokestack")
	var shape := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = 1.8
	s.height = 6.0
	shape.shape = s
	shape.position = Vector3(0, 3.0, 0)
	add(stack, shape, "Collision")
	var model := node3d(stack, "Model")
	cyl(model, "Column", 1.3, 1.8, 28.0, Vector3(0, 14.0, 0), pbr("damaged_concrete"))
	for i in range(4): cyl(model, "Band_%d" % i, 1.5 - i * 0.05, 1.5 - i * 0.05, 0.4, Vector3(0, 6.0 + i * 6.0, 0), pbr("rusted_metal"))
	omni(model, "Beacon", Vector3(0, 28.4, 0), Color(1.0, 0.2, 0.1), 2.0, 18.0)
	return stack

func _water_tank() -> Node:
	var tank := begin(StaticBody3D.new(), "WaterTank")
	var shape := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(4.0, 4.0, 4.0)
	shape.shape = s
	shape.position = Vector3(0, 2.0, 0)
	add(tank, shape, "Collision")
	var model := node3d(tank, "Model")
	for p in [Vector3(-1.5, 2.5, -1.5), Vector3(1.5, 2.5, -1.5), Vector3(-1.5, 2.5, 1.5), Vector3(1.5, 2.5, 1.5)]:
		box(model, "Leg_%d_%d" % [int(p.x), int(p.z)], Vector3(0.2, 5.0, 0.2), p, col(IRON))
	cyl(model, "Tank", 2.2, 2.2, 3.4, Vector3(0, 6.7, 0), pbr("rusted_metal"))
	cyl(model, "Cap", 0.2, 2.3, 0.9, Vector3(0, 8.85, 0), pbr("rusted_metal"))
	return tank

func _lamp_post() -> Node:
	var post := begin(StaticBody3D.new(), "LampPost")
	var shape := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(0.3, 4.0, 0.3)
	shape.shape = s
	shape.position = Vector3(0, 2.0, 0)
	add(post, shape, "Collision")
	var model := node3d(post, "Model")
	cyl(model, "Pole", 0.08, 0.12, 4.4, Vector3(0, 2.2, 0), col(IRON, 0.6, 0.8))
	box(model, "Arm", Vector3(0.08, 0.08, 1.0), Vector3(0, 4.3, 0.45), col(IRON, 0.6, 0.8))
	cyl(model, "Shade", 0.08, 0.35, 0.3, Vector3(0, 4.15, 0.9), pbr("rusted_metal"))
	ball(model, "Bulb", 0.12, Vector3(0, 4.0, 0.9), glow(AMBER, 4.0))
	omni(model, "Light", Vector3(0, 3.8, 0.9), AMBER, 1.6, 9.0, true)
	return post

func _rock_spire() -> Node:
	var rock := begin(StaticBody3D.new(), "RockSpire")
	var shape := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(6.0, 20.0, 6.0)
	shape.shape = s
	shape.position = Vector3(0, 10.0, 0)
	add(rock, shape, "Collision")
	var stone := col(Color(0.16, 0.15, 0.15), 0.98)
	var model := node3d(rock, "Model")
	box(model, "Base", Vector3(6.5, 8.0, 6.0), Vector3(0, 4.0, 0), stone, false, Vector3(0, 12, 4))
	box(model, "Mid", Vector3(5.0, 9.0, 4.8), Vector3(0.4, 11.5, 0.3), stone, false, Vector3(3, 31, -5))
	box(model, "Top", Vector3(3.4, 8.0, 3.2), Vector3(-0.3, 18.5, -0.2), stone, false, Vector3(-6, 57, 7))
	return rock

func _gear_wheel() -> Node:
	var gear := begin(Node3D.new(), "GearWheel")
	var rust := pbr("rusted_metal")
	cyl(gear, "Disc", 1.6, 1.6, 0.3, Vector3.ZERO, rust, Vector3(90, 0, 0), false, 24)
	cyl(gear, "Hub", 0.4, 0.4, 0.5, Vector3.ZERO, col(IRON, 0.5, 0.9), Vector3(90, 0, 0))
	for i in range(12):
		var a := TAU * i / 12.0
		box(gear, "Tooth_%d" % i, Vector3(0.36, 0.4, 0.3), Vector3(cos(a) * 1.75, sin(a) * 1.75, 0), rust, false, Vector3(0, 0, rad_to_deg(a)))
	return gear

func _wall_pipe_bank() -> Node:
	# Pipes, valves and junction boxes covering the lower band of a wall. On a receiver wall it
	# explains why the shadow cannot be released there (SombraRoom.release_on_*).
	var bank := begin(Node3D.new(), "WallPipeBank")
	bank.set_meta("receiver_wall", "AUTO")
	var rust := pbr("rusted_metal")
	for i in range(4): cyl(bank, "Pipe_%d" % i, 0.16, 0.16, 8.0, Vector3(0, 0.3 + i * 0.38, 0.22 + (i % 2) * 0.12), rust, Vector3(0, 0, 90))
	for x in [-3.0, 0.0, 3.0]:
		box(bank, "Clamp_%d" % int(x), Vector3(0.18, 1.7, 0.5), Vector3(x, 0.85, 0.25), col(IRON, 0.6, 0.8))
	box(bank, "Junction", Vector3(1.0, 0.8, 0.35), Vector3(1.6, 1.4, 0.5), col(Color(0.25, 0.27, 0.22), 0.7, 0.6))
	cyl(bank, "Valve", 0.25, 0.25, 0.05, Vector3(-1.4, 1.2, 0.62), glow(Color(0.7, 0.2, 0.1), 0.4), Vector3(90, 0, 0))
	return bank

func _blinking_lantern() -> Node:
	# Inherited from the static lantern: same object, blinking on its own (intermittent light).
	var packed := load(LIB + "Static_Lanterns/static_lantern.tscn") as PackedScene
	var lantern := packed.instantiate(PackedScene.GEN_EDIT_STATE_MAIN_INHERITED)
	lantern.name = "BlinkingLantern"
	scene_owner = lantern
	lantern.set("lit", true)
	lantern.set("interaction", 0)
	lantern.set("light_size", 8.0)
	lantern.set("blink_on_time", 3.0)
	lantern.set("blink_off_time", 2.0)
	return lantern

# ---------------------------------------------------------------- smoke and red lights
const SMOKE := Color(0.32, 0.3, 0.27, 0.5)

func _smoke_state_lamp(parent: Node, pos: Vector3) -> void:
	box(parent, "LampHousing", Vector3(0.3, 0.3, 0.2), pos - Vector3(0, 0, 0.06), col(IRON, 0.5, 0.8))
	ball(parent, "StateLamp", 0.11, pos + Vector3(0, 0, 0.05), glow(Color(0.35, 0.8, 0.45), 1.0))

func _smoke_vent() -> Node:
	# Floor vent: a column of toxic smoke. Its lamp and the hatched floor mark say when it is safe.
	var hazard := begin(Node3D.new(), "SmokeVent", "res://scripts/library/sombra_hazard.gd")
	hazard.set("size", Vector3(1.8, 3.0, 1.8))
	hazard.set("active_time", 2.0)
	hazard.set("inactive_time", 2.5)
	hazard.set("blockable_by_crates", true)
	hazard.set("death_message", "El humo quema la tela. Observa el conducto: cuando la luz está verde, se puede pasar.")
	var rust := pbr("rusted_metal")
	box(hazard, "Frame", Vector3(1.8, 0.12, 1.8), Vector3(0, 0.06, 0), rust)
	box(hazard, "Grate", Vector3(1.5, 0.14, 1.5), Vector3(0, 0.07, 0), col(Color(0.03, 0.03, 0.03)))
	for i in range(5): box(hazard, "Slat_%d" % i, Vector3(1.5, 0.15, 0.08), Vector3(0, 0.08, -0.6 + i * 0.3), col(IRON, 0.5, 0.8))
	box(hazard, "LampPost", Vector3(0.08, 1.2, 0.08), Vector3(0.95, 0.6, -0.95), col(IRON))
	_smoke_state_lamp(hazard, Vector3(0.95, 1.3, -0.95))
	var active := node3d(hazard, "ActiveVisual")
	particles(active, "Smoke", Vector3(0, 0.15, 0), SMOKE, 70, 5.0, 14.0, 1.0, 1.4)
	var column := cyl(active, "SmokeColumn", 1.0, 0.75, 3.0, Vector3(0, 1.5, 0), smoke_material())
	column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var warning := node3d(hazard, "WarningVisual")
	particles(warning, "Puffs", Vector3(0, 0.15, 0), Color(0.4, 0.38, 0.34, 0.35), 12, 1.6, 25.0, 0.6, 0.6)
	var sound := AudioStreamPlayer3D.new()
	sound.stream = load("res://assets/audio/steam_hiss.wav")
	sound.volume_db = -4.0
	add(hazard, sound, "Sound")
	return hazard

func _smoke_pipe() -> Node:
	# A pipe in a side wall that blows smoke across a corridor (along +X from the left end).
	var hazard := begin(Node3D.new(), "SmokePipe", "res://scripts/library/sombra_hazard.gd")
	hazard.set("size", Vector3(6.0, 2.4, 1.8))
	hazard.set("active_time", 2.0)
	hazard.set("inactive_time", 2.0)
	hazard.set("death_message", "El chorro de humo te alcanza. Espera a que el conducto se apague.")
	var rust := pbr("rusted_metal")
	cyl(hazard, "Pipe", 0.45, 0.45, 1.2, Vector3(-3.3, 1.1, 0), rust, Vector3(0, 0, 90))
	cyl(hazard, "Mouth", 0.6, 0.55, 0.25, Vector3(-2.7, 1.1, 0), col(IRON, 0.5, 0.8), Vector3(0, 0, 90))
	box(hazard, "Bracket", Vector3(0.4, 1.1, 0.5), Vector3(-3.3, 0.55, 0), col(IRON))
	_smoke_state_lamp(hazard, Vector3(-3.3, 1.9, 0.45))
	var active := node3d(hazard, "ActiveVisual")
	var jet := particles(active, "Jet", Vector3(-2.6, 1.1, 0), SMOKE, 80, 9.0, 8.0, 0.7, 1.2)
	(jet.process_material as ParticleProcessMaterial).direction = Vector3.RIGHT
	(jet.process_material as ParticleProcessMaterial).gravity = Vector3(0, 0.6, 0)
	var core := cyl(active, "JetCore", 1.0, 0.5, 5.6, Vector3(0.2, 1.1, 0), smoke_material(), Vector3(0, 0, -90))
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var warning := node3d(hazard, "WarningVisual")
	var puffs := particles(warning, "Puffs", Vector3(-2.6, 1.1, 0), Color(0.4, 0.38, 0.34, 0.35), 14, 2.0, 20.0, 0.5, 0.5)
	(puffs.process_material as ParticleProcessMaterial).direction = Vector3.RIGHT
	var sound := AudioStreamPlayer3D.new()
	sound.stream = load("res://assets/audio/steam_hiss.wav")
	sound.volume_db = -3.0
	add(hazard, sound, "Sound")
	return hazard

func _red_searchlight() -> Node:
	# A lamp high on a wall or on the machine: its red circle sweeps the floor.
	var light := begin(Node3D.new(), "RedSearchlight", "res://scripts/library/sombra_red_light.gd")
	light.set("pattern", "SWEEP")
	cyl(light, "Housing", 0.25, 0.4, 0.6, Vector3(0, 0, 0), pbr("rusted_metal"), Vector3(90, 0, 0))
	ball(light, "Lens", 0.24, Vector3(0, 0, -0.3), glow(Color(1.0, 0.1, 0.06), 4.0))
	var lamp := SpotLight3D.new()
	lamp.light_color = Color(1.0, 0.08, 0.05)
	lamp.light_energy = 9.0
	lamp.light_volumetric_fog_energy = 3.0
	lamp.shadow_enabled = true
	add(light, lamp, "Lamp")
	return light

func _red_windows() -> Node:
	# Three openings in a wall; the red light jumps from one to the next.
	var light := begin(Node3D.new(), "RedWindowLights", "res://scripts/library/sombra_red_light.gd")
	light.set("pattern", "WINDOWS")
	var lamp := SpotLight3D.new()
	lamp.light_color = Color(1.0, 0.08, 0.05)
	lamp.light_energy = 10.0
	lamp.light_volumetric_fog_energy = 3.0
	lamp.shadow_enabled = true
	add(light, lamp, "Lamp")
	for i in range(3):
		var window := node3d(light, "Window%d" % i, Vector3(-5.0 + i * 5.0, 6.0, 0), Vector3(-45, 0, 0))
		box(window, "Frame", Vector3(1.8, 1.3, 0.2), Vector3(0, 0, 0.05), col(IRON, 0.6, 0.7))
		box(window, "Pane", Vector3(1.5, 1.0, 0.1), Vector3(0, 0, 0.1), glow(Color(1.0, 0.1, 0.06), 0.5))
	return light

func _descent_hole() -> Node:
	# The way down into an installation: a crater in the ground, a ladder and a glow from below.
	var door := begin(Node3D.new(), "DescentHole", "res://scripts/library/sombra_sequence_door.gd")
	door.set("radius", 3.2)
	door.set("prompt_text", "E   Descender")
	var stone := col(Color(0.16, 0.15, 0.14), 0.98)
	var model := node3d(door, "Model")
	cyl(model, "Hole", 2.4, 2.0, 0.1, Vector3(0, 0.03, 0), ink(Color(0.0, 0.0, 0.0, 1.0)), Vector3.ZERO, false, 28)
	cyl(model, "Shaft", 2.4, 2.4, 6.0, Vector3(0, -3.0, 0), ink(Color(0.01, 0.01, 0.012, 1.0)), Vector3.ZERO, false, 28)
	for i in range(9):
		var a := TAU * i / 9.0
		box(model, "RimRock_%d" % i, Vector3(1.4, 0.6 + (i % 3) * 0.25, 1.0), Vector3(cos(a) * 2.9, 0.3, sin(a) * 2.9), stone, true, Vector3(0, -rad_to_deg(a), 8))
	box(model, "LadderRailL", Vector3(0.08, 3.5, 0.08), Vector3(-0.35, -0.6, -2.2), pbr("rusted_metal"), false, Vector3(-12, 0, 0))
	box(model, "LadderRailR", Vector3(0.08, 3.5, 0.08), Vector3(0.35, -0.6, -2.2), pbr("rusted_metal"), false, Vector3(-12, 0, 0))
	for i in range(6): box(model, "Rung_%d" % i, Vector3(0.7, 0.05, 0.05), Vector3(0, -2.0 + i * 0.5, -2.25 + i * 0.1), pbr("rusted_metal"))
	var glow_light := omni(model, "GlowFromBelow", Vector3(0, -1.0, 0), Color(1.0, 0.6, 0.3), 3.0, 7.0)
	var ring := cyl(model, "GlowRing", 2.3, 2.3, 0.02, Vector3(0, 0.06, 0), glow(Color(1.0, 0.55, 0.25), 0.6), Vector3.ZERO, false, 28)
	particles(model, "Updraft", Vector3(0, -1.0, 0), Color(1.0, 0.8, 0.6, 0.3), 16, 1.0, 20.0, 3.0, 0.1)
	door.set("available_visuals", paths(door, [glow_light, ring]))
	return door

# ---------------------------------------------------------------- Blender industrial kit
## [model, collision size (zero = none), collision center]
const KIT := [
	["lever_machine", Vector3(0.9, 0.88, 0.8), Vector3(0, 0.44, 0)],
	["machine_press", Vector3(2.3, 2.95, 1.6), Vector3(0, 1.47, 0)],
	["control_cabinet", Vector3(1.2, 2.0, 0.6), Vector3(0, 1.0, 0)],
	["boiler_tank", Vector3(1.8, 3.0, 1.8), Vector3(0, 1.5, 0)],
	["pipe_rack", Vector3.ZERO, Vector3.ZERO],
	["catwalk", Vector3.ZERO, Vector3.ZERO],
	["observation_window", Vector3.ZERO, Vector3.ZERO],
	["girder_truss", Vector3.ZERO, Vector3.ZERO],
	["spike_strip", Vector3.ZERO, Vector3.ZERO],
	["lever_tower", Vector3.ZERO, Vector3.ZERO],
]

func _kit(model: String, collision: Vector3, center: Vector3) -> Node:
	var root_node: Node3D = StaticBody3D.new() if collision != Vector3.ZERO else Node3D.new()
	begin(root_node, model.to_pascal_case(), "res://scripts/library/model_skin.gd")
	inst(root_node, "res://assets/models/industrial/%s.glb" % model, "Model")
	if collision != Vector3.ZERO:
		var shape := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = collision
		shape.shape = s
		shape.position = center
		add(root_node, shape, "Collision")
	return root_node

func _machine_stand() -> Node:
	# A lever mechanism's body: a fixed shadow caster (not solid: the figure passes in front of its
	# silhouette) that a pillar lever sits on top of, at the height of the short iron post.
	var stand := begin(StaticBody3D.new(), "MachineStand", "res://scripts/library/sombra_movable_box.gd")
	stand.set("pushable", false)
	stand.set("solid_shadow", false)
	var shape := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(0.9, 0.88, 0.8)
	shape.shape = s
	shape.position = Vector3(0, 0.44, 0)
	add(stand, shape, "Collision")
	inst(stand, LIB + "Industrial/kit_lever_machine.tscn", "Machine")
	return stand

func _lever_tower() -> Node:
	# A tall lever support that stands free in the room (never against a wall): a braced steel
	# tower whose deck carries the lever machine, so a pillar lever placed at y = 3.9 sits on top.
	# Like the machine stand it is a fixed, non-solid shadow caster: its silhouette is scenery
	# the figure passes in front of, while the lever on top throws its own silhouette.
	var tower := begin(StaticBody3D.new(), "LeverTower", "res://scripts/library/sombra_movable_box.gd")
	tower.set("pushable", false)
	tower.set("solid_shadow", false)
	var shape := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(1.2, 3.88, 1.1)
	shape.shape = s
	shape.position = Vector3(0, 1.94, 0)
	add(tower, shape, "Collision")
	inst(tower, LIB + "Industrial/kit_lever_tower.tscn", "Tower")
	inst(tower, LIB + "Industrial/kit_lever_machine.tscn", "Machine", Vector3(0, 3.0, 0))
	return tower
