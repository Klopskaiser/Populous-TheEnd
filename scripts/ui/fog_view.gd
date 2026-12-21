class_name FogView extends Node3D

## What the player sees of the fog of war in 3D (user spec 2026-12-20). FogOfWar
## computes; this node only shows:
## - the darkening: a full-screen quad (shaders/fog_of_war.gdshader) dims every pixel by
##   the player's fog grid — never seen dark, seen before dimmed, in sight normal. The
##   last two grids are blended over the refresh interval.
## - enemy units, vehicles, golems, spell effects and projectiles only in sight: sprite
##   units are hidden by the UnitRenderer, the 3D ones (vehicles, golems: the short
##   UnitManager.vehicles list) here every frame, the effects (group FogOfWar.FX_GROUP)
##   too. Terrain, trees and remembered buildings stay.
## - enemy buildings only once seen; one destroyed out of sight leaves a GHOST (a copy of
##   its meshes as last drawn) until the player sees the spot again.
## Not created headless (Main): the hiding of sprites and the minimap read FogOfWar
## directly.

var _fog: FogOfWar = null
var _unit_manager: UnitManager = null
var _building_manager: BuildingManager = null
var _quad: MeshInstance3D = null
var _material: ShaderMaterial = null
var _tex_prev: ImageTexture = null
var _tex_cur: ImageTexture = null
var _last: Image = null
var _since_change: float = 0.0
## Player memory key -> ghost node.
var _ghosts: Dictionary = {}


func setup(fog: FogOfWar, unit_manager: UnitManager, building_manager: BuildingManager) -> void:
	_fog = fog
	_unit_manager = unit_manager
	_building_manager = building_manager
	if _fog == null or not _fog.enabled:
		set_process(false)
		return
	_last = _fog.player_overlay.duplicate() as Image
	_tex_prev = ImageTexture.create_from_image(_last)
	_tex_cur = ImageTexture.create_from_image(_last)
	_material = ShaderMaterial.new()
	_material.shader = load("res://shaders/fog_of_war.gdshader") as Shader
	_material.render_priority = Material.RENDER_PRIORITY_MAX   # after every transparent pass
	_material.set_shader_parameter(&"fog_prev", _tex_prev)
	_material.set_shader_parameter(&"fog_cur", _tex_cur)
	_material.set_shader_parameter(&"extent", _fog.extent())
	_material.set_shader_parameter(&"blend", 1.0)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_quad = MeshInstance3D.new()
	_quad.name = "FogQuad"
	_quad.mesh = quad
	_quad.material_override = _material
	_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The vertex shader puts it over the whole screen: never cull it.
	_quad.custom_aabb = AABB(Vector3(-1.0e5, -1.0e5, -1.0e5), Vector3(2.0e5, 2.0e5, 2.0e5))
	add_child(_quad)
	_fog.player_view_changed.connect(_on_view_changed)
	var events: Node = get_node_or_null("/root/Events")
	if events != null:
		events.building_destroyed.connect(_on_building_destroyed)
	_on_view_changed()


func _on_view_changed() -> void:
	_tex_prev.update(_last)
	_last = _fog.player_overlay.duplicate() as Image
	_tex_cur.update(_last)
	_since_change = 0.0
	_material.set_shader_parameter(&"blend", 0.0)
	_apply_units()
	_apply_buildings()
	_prune_ghosts()


func _process(delta: float) -> void:
	_since_change += delta
	_material.set_shader_parameter(&"blend",
		clampf(_since_change / Balance.FOG_UPDATE_INTERVAL, 0.0, 1.0))
	# Vehicles and golems are 3D nodes that move every frame.
	if _unit_manager != null:
		for u in _unit_manager.vehicles:
			if is_instance_valid(u):
				var show: bool = not _fog.hides_unit(u)
				if u.visible != show:
					u.visible = show
	for n in get_tree().get_nodes_in_group(FogOfWar.FX_GROUP):
		var fx: Node3D = n as Node3D
		if fx != null and fx.is_inside_tree():
			var show_fx: bool = _fog.player_sees(fx.global_position)
			if fx.visible != show_fx:
				fx.visible = show_fx


## Every unit node (their child markers follow); the sprites themselves are the
## UnitRenderer's job.
func _apply_units() -> void:
	if _unit_manager == null:
		return
	for u in _unit_manager.units:
		if not is_instance_valid(u) or u.tribe_id == _fog.player_tribe:
			continue
		var show: bool = not _fog.hides_unit(u)
		if u.visible != show:
			u.visible = show


func _apply_buildings() -> void:
	if _building_manager == null:
		return
	for b in _building_manager.buildings:
		if is_instance_valid(b):
			_apply_building(b)


func _apply_building(b: Building) -> void:
	if b.tribe_id == _fog.player_tribe:
		return
	var show: bool = _fog.player_shows_building(b)
	if b._destroyed and not b.visible:
		return   # a vanished wreck stays gone
	if b.visible != show:
		b.visible = show


## A remembered enemy building destroyed out of the player's sight: its meshes stay as a
## ghost, the wreck itself is hidden.
func _on_building_destroyed(b) -> void:
	if not is_instance_valid(b) or b.tribe_id == _fog.player_tribe:
		return
	if not _fog.knows_building(_fog.player_tribe, b) or _fog.player_sees(b.center_world()):
		return
	var key: int = _fog.record_key_of(b)
	if key == 0 or _ghosts.has(key):
		return
	var ghost: Node3D = Node3D.new()
	ghost.name = "FogGhost%d" % key
	add_child(ghost)
	_copy_meshes(b, ghost)
	_ghosts[key] = ghost
	b.visible = false


static func _copy_meshes(from: Node, into: Node3D) -> void:
	for child in from.get_children():
		var n3: Node3D = child as Node3D
		if n3 != null and not n3.visible:
			continue
		var mi: MeshInstance3D = child as MeshInstance3D
		if mi != null and mi.mesh != null:
			var copy: MeshInstance3D = MeshInstance3D.new()
			copy.mesh = mi.mesh
			copy.material_override = mi.material_override
			for s in range(mi.get_surface_override_material_count()):
				copy.set_surface_override_material(s, mi.get_surface_override_material(s))
			copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			into.add_child(copy)
			copy.global_transform = mi.global_transform
		_copy_meshes(child, into)


func _prune_ghosts() -> void:
	for key in _ghosts.keys():
		if not _fog.remembers_key(_fog.player_tribe, key):
			(_ghosts[key] as Node).queue_free()
			_ghosts.erase(key)
