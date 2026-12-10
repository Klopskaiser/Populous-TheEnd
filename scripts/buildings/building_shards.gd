class_name BuildingShards extends Node3D

## Pieces that break off a building with an inner skeleton (user spec 2026-12-07):
## shell tiles and beam halves are blasted off lightly, tumble to the ground, lie
## there a moment and sink away. Since 2026-12-07 also the pieces of a destroyed
## vehicle (VehicleWreck). Pure visual, filled by BuildingSkeleton and ticked
## through the UnitManager projectile list like BuildingDamageBurst. top_level: the
## pieces are placed in world space whatever the parent is.

const GRAVITY: float = 14.0
## How long a landed piece lies before it sinks, and how long sinking takes.
const REST_TIME: float = 1.3
const SINK_TIME: float = 0.7
const SINK_DEPTH: float = 0.35
const MAX_TIME: float = 5.0

## Landed pieces lie flat: a beam along its X axis, a tile with its face up.
const LIE_BEAM: int = 0
const LIE_TILE: int = 1
## A vehicle chunk keeps the tilt it lands with (laid back upright it would rebuild
## the vehicle on the ground).
const LIE_KEEP: int = 2

var done: bool = false
var terrain_data: TerrainData = null
## Per wreck (defaults = the constants): the exploding giant golem
## (Golem.explode_overdrive) throws pieces of her size, slower in time.
var gravity: float = GRAVITY
var rest_time: float = REST_TIME
var sink_depth: float = SINK_DEPTH
var max_time: float = MAX_TIME
## Off the disc the pieces fall on into space (no ground to land on).
var fall_off_disc: bool = false

var _pieces: Array[Dictionary] = []
var _time: float = 0.0


func _init() -> void:
	name = "BuildingShards"
	top_level = true


func piece_count() -> int:
	return _pieces.size()


## Adds a piece already placed in world space (`node.transform`).
func add_piece(node: MeshInstance3D, velocity: Vector3, spin: Vector3, lie: int,
		half_height: float) -> void:
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	_pieces.append({"node": node, "vel": velocity, "spin": spin, "lie": lie,
		"half": half_height, "landed": -1.0, "scale": node.transform.basis.get_scale()})


func tick(delta: float) -> void:
	if done:
		return
	_time += delta
	var busy: bool = false
	for p in _pieces:
		var node: MeshInstance3D = p.node
		if not node.visible:
			continue
		busy = true
		var landed: float = p.landed
		if landed < 0.0:
			var vel: Vector3 = p.vel
			vel.y -= gravity * delta
			p.vel = vel
			node.position += vel * delta
			node.rotation += (p.spin as Vector3) * delta
			var ground: float = _ground(node.position)
			if vel.y < 0.0 and node.position.y - float(p.half) <= ground:
				p.landed = _time
				_lay_down(node, int(p.lie), ground + float(p.half), p.scale)
		elif _time - landed > rest_time + SINK_TIME:
			node.visible = false
		elif _time - landed > rest_time:
			node.position.y -= sink_depth / SINK_TIME * delta
	if not busy or _time >= max_time:
		done = true


func _ground(at: Vector3) -> float:
	if terrain_data == null:
		return 0.0
	if fall_off_disc and not terrain_data.has_ground(at.x, at.z):
		return -INF
	return terrain_data.get_height(at.x, at.z)


## Settles a landed piece flat on the ground, keeping its heading.
func _lay_down(node: MeshInstance3D, lie: int, y: float, scale: Vector3) -> void:
	if lie == LIE_KEEP:
		node.position.y = y
		return
	var axis: Vector3 = node.global_transform.basis.x
	var yaw: float = atan2(-axis.z, axis.x)
	var basis: Basis = Basis(Vector3.UP, yaw)
	if lie == LIE_TILE:
		basis = basis * Basis(Vector3.RIGHT, -PI * 0.5)
	node.transform = Transform3D(basis * Basis.from_scale(scale),
		Vector3(node.position.x, y, node.position.z))
