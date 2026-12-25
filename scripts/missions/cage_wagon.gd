class_name CageWagon extends Node3D

## The cage on wheels in which the harpy's soldiers cart the werewolf to the great fire
## (campaign I.2, user spec 2026-12-22). A prop of the opening, no unit and no building:
## it follows a path at walking pace, its occupant is a CagedFigure (look only; the real
## shaman is out of the world meanwhile, so nobody attacks her). The mission ticks it.
##
## Model models/decor/cage_wagon.glb (door side +z, wheels are nodes "Wheel*", the door is
## the mesh "door"); without it a plain cage on four discs.

const MODEL: String = "models/decor/cage_wagon.glb"
const SPEED: float = 3.4
## Floor of the cage above the ground, metres (the model's).
const FLOOR_Y: float = 0.62
const WHEEL_R: float = 0.42
const AXLE_HALF: float = 0.8
const TURN_RATE: float = 1.6

var rolling: bool = false
## Metres a second (the wagon with the stones in I.6 is slower).
var speed: float = SPEED
## Metres travelled along the path.
var travelled: float = 0.0
var occupant: CagedFigure = null
var is_open: bool = false

var _td: TerrainData = null
var _path: PackedVector3Array = PackedVector3Array()
var _length: float = 0.0
var _heading: float = 0.0
var _model: Node3D = null
var _wheels: Array[Node3D] = []


static func create(td: TerrainData, path: PackedVector3Array) -> CageWagon:
	var w: CageWagon = CageWagon.new()
	w.name = "CageWagon"
	w._td = td
	w._path = path
	for i in range(1, path.size()):
		w._length += _flat(path[i] - path[i - 1]).length()
	w._model = AssetLibrary.instantiate_model(MODEL)
	if w._model == null:
		w._model = PrisonCage.placeholder_cage(1.7, 1.7)
		w._model.position.y = FLOOR_Y
	w.add_child(w._model)
	for n in w._model.find_children("Wheel*", "Node3D", true, false):
		w._wheels.append(n as Node3D)
	w.put_at(0.0)
	return w


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func path_length() -> float:
	return _length


func at_end() -> bool:
	return travelled >= _length - 0.01


## Stands at `distance` metres of the path at once, facing along it.
func put_at(distance: float) -> void:
	travelled = clampf(distance, 0.0, _length)
	_heading = _heading_at(travelled)
	_settle()


## Puts somebody inside.
func lock_in(kind: StringName, anim: StringName, tint: Color, size: float) -> void:
	if occupant != null:
		occupant.queue_free()
	occupant = CagedFigure.create(kind, anim, tint, size)
	occupant.position = Vector3(0.0, FLOOR_Y + 0.03, 0.0)
	add_child(occupant)


func tick(delta: float) -> void:
	if not rolling or is_open:
		return
	var step: float = minf(speed * delta, _length - travelled)
	travelled += step
	_heading = rotate_toward(_heading, _heading_at(travelled), TURN_RATE * delta)
	for wheel in _wheels:
		wheel.rotate_object_local(Vector3.RIGHT, step / WHEEL_R)
	_settle()
	if at_end():
		rolling = false


## The door flies off, away from whoever sits inside; the occupant is gone from the cage.
func burst(um: UnitManager) -> void:
	if is_open:
		return
	is_open = true
	rolling = false
	if occupant != null:
		occupant.queue_free()
		occupant = null
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	PrisonCage.throw_door(_model, position - front() * 2.0, um, _td)
	ImpactBurst.create(get_parent(), position + front() * 1.2, ImpactBurst.Style.IRON, 2.2, _td, 1.2)


## The door side: forward along the way.
func front() -> Vector3:
	return transform.basis.z.normalized()


## The point of the way nearest to `pos`, looked for from `behind` metres behind the wagon
## to `ahead` metres in front of it.
func nearest_on_way(pos: Vector3, behind: float, ahead: float) -> Vector3:
	var best: Vector3 = _point_at(travelled)
	var best_d: float = INF
	var at: float = maxf(travelled - behind, 0.0)
	var last: float = minf(travelled + ahead, _length)
	while true:
		var p: Vector3 = _point_at(at)
		var off: float = _flat(pos - p).length()
		if off < best_d:
			best_d = off
			best = p
		if at >= last:
			return best
		at = minf(at + 0.5, last)
	return best


func _point_at(distance: float) -> Vector3:
	var left: float = clampf(distance, 0.0, _length)
	for i in range(1, _path.size()):
		var seg: float = _flat(_path[i] - _path[i - 1]).length()
		if left <= seg or i == _path.size() - 1:
			return _path[i - 1].lerp(_path[i], clampf(left / maxf(seg, 0.001), 0.0, 1.0))
		left -= seg
	return _path[0] if not _path.is_empty() else Vector3.ZERO


## The door looks forward along the way: whoever comes towards it sees her face.
func _heading_at(distance: float) -> float:
	var d: Vector3 = _flat(_point_at(distance + 1.5) - _point_at(distance - 1.5))
	return atan2(d.x, d.z) if d.length() > 0.01 else _heading


## On the ground, pitched with the slope under the two axles.
func _settle() -> void:
	var p: Vector3 = _point_at(travelled)
	var dir: Vector3 = Vector3(sin(_heading), 0.0, cos(_heading))
	var a: Vector3 = p + dir * AXLE_HALF
	var b: Vector3 = p - dir * AXLE_HALF
	var ha: float = _td.get_height(a.x, a.z)
	var hb: float = _td.get_height(b.x, b.z)
	position = Vector3(p.x, (ha + hb) * 0.5, p.z)
	rotation = Vector3(-atan2(ha - hb, AXLE_HALF * 2.0), _heading, 0.0)
