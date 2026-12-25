class_name MissionGuide extends RefCounted

## A deer that shows the shaman the way (campaign I.6): it runs ahead along a route, waits
## looking back when she falls behind, and leaves a glowing trail on the ground between them.
## The mission calls tick().

signal arrived   ## both are there, once

var animal: Animal = null
var route: PackedVector3Array = PackedVector3Array()
var length: float = 0.0
## Metres along the route: the animal, and the shaman behind it (the trail glows between).
var ahead: float = 0.0
var behind: float = 0.0
var is_there: bool = false
var trail: GlowTrail = null

var _d: MissionDirector = null
## The AnimalManager, untyped on purpose: its script asks the Events autoload, and the missions
## are loaded through the catalog where there is none yet (as MissionDirector.camera).
var _manager: Object = null
var _marks: PackedFloat32Array = PackedFloat32Array()   # metres at each route point


## The route from the shaman to `goal`, the animal on it `lead` metres ahead of her. Null when
## there is no way, no shaman or no animals in this match.
static func create(director: MissionDirector, kind: Animal.Kind, goal: Vector3, lead: float) -> MissionGuide:
	var s: Unit = director.shaman()
	var manager: Object = AnimalHarm.manager()
	if s == null or manager == null:
		return null
	var way: PackedVector3Array = director.nav.find_path(s.position, goal)
	if way.size() < 2:
		return null
	var guide: MissionGuide = MissionGuide.new()
	guide._d = director
	guide._manager = manager
	guide.route = way
	guide._marks.append(0.0)
	for i in range(1, way.size()):
		guide.length += MissionDirector.flat_distance(way[i - 1], way[i])
		guide._marks.append(guide.length)
	guide.ahead = minf(lead, guide.length)
	guide.animal = manager.add_animal(kind, MissionDirector.along_path(way, guide.ahead))
	manager.make_guide(guide.animal)
	manager.guide_wait(guide.animal, s.position)
	if director.is_inside_tree() and DisplayServer.get_name() != "headless":
		guide.trail = GlowTrail.create(way, director.td)
		director.add_child(guide.trail)
		guide.trail.show_between(0.0, guide.ahead)
	return guide


func tick(delta: float) -> void:
	if animal == null:
		return
	ahead = _metres(animal.position, ahead)
	var s: Unit = _d.shaman()
	if s == null or not s.in_world:
		_manager.guide_wait(animal, animal.position + animal.facing)
	else:
		behind = _metres(s.position, behind)
		var gap: float = MissionDirector.flat_distance(s.position, animal.position)
		var end: float = MissionDirector.flat_distance(animal.position, route[-1])
		if end < 1.0:
			_manager.guide_wait(animal, s.position)
			if not is_there and gap < Balance.MISSION_GUIDE_NEAR:
				is_there = true
				arrived.emit()
		elif animal.is_moving():
			if gap > Balance.MISSION_GUIDE_LEAD and behind < ahead:
				_manager.guide_wait(animal, s.position)
		elif gap < Balance.MISSION_GUIDE_NEAR or behind > ahead:
			_run_on()
		else:
			_manager.guide_wait(animal, s.position)
	if trail != null:
		trail.show_between(behind, ahead, delta)


## The rest of the route from where it stands.
func _run_on() -> void:
	var rest: PackedVector3Array = PackedVector3Array()
	for i in range(route.size()):
		if _marks[i] > ahead + 0.5:
			rest.append(route[i])
	if rest.is_empty():
		rest.append(route[-1])
	_manager.guide_along(animal, rest, Balance.MISSION_GUIDE_SPEED)


## Takes the animal and its trail off the map.
func remove() -> void:
	if animal != null:
		_manager.remove_guide(animal)
		animal = null
	if trail != null:
		trail.queue_free()
		trail = null


## How far along the route `pos` is, looked for around `last` (the route may come past itself).
func _metres(pos: Vector3, last: float) -> float:
	var p: Vector2 = Vector2(pos.x, pos.z)
	var best: float = last
	var best_d: float = INF
	for i in range(1, route.size()):
		if _marks[i] < last - Balance.MISSION_GUIDE_LEAD or _marks[i - 1] > last + Balance.MISSION_GUIDE_LEAD * 2.0:
			continue
		var a: Vector2 = Vector2(route[i - 1].x, route[i - 1].z)
		var b: Vector2 = Vector2(route[i].x, route[i].z)
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, a, b)
		if p.distance_squared_to(q) < best_d:
			best_d = p.distance_squared_to(q)
			best = _marks[i - 1] + a.distance_to(q)
	return best
