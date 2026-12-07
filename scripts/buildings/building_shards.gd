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
			vel.y -= GRAVITY * delta
			p.vel = vel
			node.position += vel * delta
			node.rotation += (p.spin as Vector3) * delta
			var ground: float = _ground(node.position)
			if vel.y < 0.0 and node.position.y - float(p.half) <= ground:
				p.landed = _time
				_lay_down(node, int(p.lie), ground + float(p.half), p.scale)
		elif _time - landed > REST_TIME + SINK_TIME:
			node.visible = false
		elif _time - landed > REST_TIME:
			node.position.y -= SINK_DEPTH / SINK_TIME * delta
	if not busy or _time >= MAX_TIME:
		done = true


func _ground(at: Vector3) -> float:
	if terrain_data == null:
		return 0.0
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
