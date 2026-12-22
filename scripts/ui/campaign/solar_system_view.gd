class_name SolarSystemView extends SubViewportContainer

## The solar system all campaigns share (user spec 2026-12-22): CampaignCatalog.ORBITS drawn
## orbits around a gigantic blue sun, and on some of them the world discs of the shown
## campaign. The camera rides along with ONE of them, so one sees that world move, never the
## whole system; fly_to() flies over to another, also out of a flight that is still going on.
##
## The worlds of a campaign stay in each other's neighbourhood (user spec 2026-12-22): the
## next one hangs small in the distance, now to the left, now straight ahead, now to the
## right, sometimes far along its orbit. So every flight looks different.
##
## The camera turns with the planet around the sun: the sun stays where it is in the
## picture, the stars, the marks on the orbit lines and the drifting rocks go by.
##
## The journey starts at the outer rim and leads inwards. A picture of the whole system:
## tests/diag_solar_system_concept.gd.

signal arrived(index: int)

## Radius of orbit 1; every orbit is wider than the next inner one by the same factor (user
## spec 2026-12-22: close together inside, far apart outside). So the sun grows in the
## picture by the same share from world to world.
const ORBIT_INNER: float = 390.0
const ORBIT_GROWTH: float = 1.075
const SUN_RADIUS: float = 275.0
## Speed of the worlds along their orbits (units/s). They all go around at the same rate, or
## the neighbours would lose each other; the swing below moves them against each other.
const ORBIT_SPEED: float = 4.2
## Where the next world inwards stands, seen from the one before: sideways in shares of the
## gap between the two orbits, + = left in the picture. CAM_YAW puts 0 in front of the sun
## and 0.2 right behind the old world. One entry per orbit, over and over.
const SIDE_STEPS: Array[float] = [0.52, -0.75, 0.21, 1.9, -0.12, 0.85, -1.6]
## Two neighbours are never closer sideways (units): near the sun the gaps are narrower than
## the camera's distance, and the old world would hang in the camera.
const SIDE_MIN: float = 28.0
## How far a world swings along its orbit around its place (share of the gap), and how long
## one swing takes at least (s).
const SWING: float = 0.16
const SWING_TIME: float = 150.0
## The orbits are so wide that the stars would stand still: the sky turns on its own (rad/s).
const SKY_DRIFT: float = 0.012
## The planet's own turn (rad/s).
const SPIN_SPEED: float = 0.055

## Camera: distance to the planet, how far it looks down, and how far it is turned out of
## the line to the sun (that puts the sun to the upper right of the planet).
const CAM_DISTANCE: float = 32.5
const CAM_PITCH: float = 0.19
const CAM_YAW: float = 0.21
const CAM_FOV: float = 34.0
## The disc leans towards the camera on top of the camera's pitch.
const DISC_TILT: float = 0.30
## The camera's shift in world units: moves the planet between the panels and above the
## pearl board without moving the sky.
const FRAME_SHIFT: Vector2 = Vector2(-0.55, -1.35)

## A flight takes FLY_BASE + FLY_PER_ROOT * sqrt(distance) seconds: about 3 to the next
## world, 4 across the whole campaign (user spec 2026-12-22: not rushed, not endless).
const FLY_BASE: float = 1.9
const FLY_PER_ROOT: float = 0.065
## How high a flight climbs over the worlds: at least, and more per unit of distance.
const FLY_CLIMB: float = 11.0
const FLY_CLIMB_FAR: float = 0.021
## No closer than this above a world the camera happens to cross.
const CLEARANCE: float = 7.5
const LAYER_OPEN: int = 1
const LAYER_LOCKED: int = 2
## What is left of an orbit line in the distance: with 30 of them hardly anything, or they
## pile up to a bar in front of the sun. The orbits next to the shown world keep more.
const FAR_LINES: float = 0.015
const NEXT_LINES: float = 0.16
const GROW_TIME: float = 0.9
## Rocks per orbit with a world, and how long (s) a planet has rocks ahead of it.
const ROCKS_PER_ORBIT: int = 800
const ROCK_TIME: float = 900.0
const ROCK_SIGHT: float = 260.0

var current: int = 0
var _viewport: SubViewport = null
var _camera: Camera3D = null
var _sky: MeshInstance3D = null
var _sun_light: DirectionalLight3D = null
var _dim_light: DirectionalLight3D = null
var _fill_light: DirectionalLight3D = null
## One entry per mission; missions on the same world share the planet.
var _planets: Array[DiscPlanet] = []
var _orbits: Array[int] = []
## The drawn lines, orbit 1 first.
var _lines: Array[MeshInstance3D] = []
var _rocks: MultiMeshInstance3D = null
var _looks: Array[StringName] = []
var _locked: Array[bool] = []
var _time: float = 0.0
## Per orbit with a world: the angle of its place in the campaign's turning frame.
var _rest: Dictionary = {}
## The frame's turn (rad/s).
var _turn: float = 0.0
## The camera's place: angle around the sun, orbit radius, climb.
var _cam: Vector3 = Vector3.ZERO
## A flight as polynomials in _fly (0..1), relative to the world it leads to: so its place,
## speed and acceleration go on when it is sent somewhere else on the way.
var _path: PackedVector3Array = PackedVector3Array()
var _fly: float = 1.0
var _fly_time: float = 1.0
## 0..1 per orbit: how much its line is the shown one, and how much a neighbour of it.
var _line_shown: PackedFloat32Array = PackedFloat32Array()
var _line_next: PackedFloat32Array = PackedFloat32Array()
## How long each world stands already (it grows in the distance instead of popping up).
var _age: PackedFloat32Array = PackedFloat32Array()
var _to_build: Array[int] = []


func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_2X
	_viewport.handle_input_locally = false
	_viewport.positional_shadow_atlas_size = 0
	add_child(_viewport)
	_build_space()


## Sets up the planets of a campaign: look and orbit per mission; `locked[i]` darkens world i
## (a world with several missions is dark while all of them are locked). The worlds
## themselves are built one per frame, the shown one first, then its neighbours.
func setup(looks: Array[StringName], orbits: Array[int], locked: Array[bool], start: int) -> void:
	for planet in _planets:
		planet.queue_free()
	_planets.clear()
	_to_build.clear()
	_looks = looks
	_orbits = orbits
	_locked = locked.duplicate()
	current = clampi(start, 0, maxi(looks.size() - 1, 0))
	_fly = 1.0
	for i in range(looks.size()):
		var first: int = orbits.find(orbits[i])
		if first < i:
			_planets.append(_planets[first])
			_locked[first] = _locked[first] and locked[i]
			continue
		var planet: DiscPlanet = DiscPlanet.new()
		_viewport.add_child(planet)
		planet.visible = false
		_planets.append(planet)
		_to_build.append(i)
	_age.resize(looks.size())
	_age.fill(0.0)
	_to_build.sort_custom(func(a: int, b: int) -> bool: return absi(a - current) < absi(b - current))
	_place_worlds()
	if not looks.is_empty():
		_build_now(current)
		_age[_orbits.find(_orbits[current])] = GROW_TIME
	_dress_lines()
	_place_rocks()
	_update_scene()


func fly_to(index: int) -> void:
	if index == current or index < 0 or index >= _planets.size():
		return
	var same_world: bool = _orbits[index] == _orbits[current]
	current = index
	if same_world:
		return
	_build_now(index)
	_start_flight()


func is_flying() -> bool:
	return _fly < 1.0


## Seconds the running (or last) flight takes.
func fly_time() -> float:
	return _fly_time


## The flight from wherever the camera is, at whatever speed it has, to the current world.
func _start_flight() -> void:
	var goal: Vector3 = _place(_orbits[current], _time)
	var from: Vector3 = _cam - goal
	var speed: Vector3 = _cam_speed() - _place_speed(_orbits[current])
	var push: Vector3 = _path_at(2) / (_fly_time * _fly_time) if is_flying() else Vector3.ZERO
	var distance: float = Vector2(from.x * goal.y, from.y).length()
	_fly_time = FLY_BASE + FLY_PER_ROOT * sqrt(distance)
	_fly = 0.0
	speed *= _fly_time
	push *= _fly_time * _fly_time
	# Comes to rest at the world (quintic), plus the climb: 64 (u - u²)³ is 1 half way and
	# touches neither place, speed nor acceleration at the ends.
	var climb: Vector3 = Vector3(0, 0, 64.0 * (FLY_CLIMB + FLY_CLIMB_FAR * distance))
	_path = PackedVector3Array([from, speed, push * 0.5,
		-from * 10.0 - speed * 6.0 - push * 1.5 + climb,
		from * 15.0 + speed * 8.0 + push * 1.5 - climb * 3.0,
		-from * 6.0 - speed * 3.0 - push * 0.5 + climb * 3.0,
		-climb])


## The path's place (0), or its first or second derivative, at _fly.
func _path_at(derivative: int) -> Vector3:
	var out: Vector3 = Vector3.ZERO
	for k in range(_path.size() - 1, derivative - 1, -1):
		var factor: float = 1.0
		for d in range(derivative):
			factor *= k - d
		out = out * _fly + _path[k] * factor
	return out


## The camera's speed in the turning frame (angle, radius, climb per second).
func _cam_speed() -> Vector3:
	var out: Vector3 = _place_speed(_orbits[current])
	return out + _path_at(1) / _fly_time if is_flying() else out


## Orbit 1 is the innermost, CampaignCatalog.ORBITS the rim.
static func orbit_radius(orbit: int) -> float:
	return ORBIT_INNER * pow(ORBIT_GROWTH, orbit - 1)


## Gives every orbit with a world its place, from the outermost inwards (SIDE_STEPS).
func _place_worlds() -> void:
	_rest.clear()
	var worlds: Array[int] = []
	for orbit in _orbits:
		if not worlds.has(orbit):
			worlds.append(orbit)
	worlds.sort()
	worlds.reverse()
	var angle: float = 0.0
	for k in range(worlds.size()):
		var radius: float = orbit_radius(worlds[k])
		if k > 0:
			var step: float = SIDE_STEPS[(CampaignCatalog.ORBITS - 1 - worlds[k]) % SIDE_STEPS.size()]
			var gap: float = orbit_radius(worlds[k - 1]) - radius
			# Only where the orbits are close: outside, straight ahead has to stay possible.
			var least: float = SIDE_MIN if gap < CAM_DISTANCE * 2.5 else 0.0
			angle += signf(step) * maxf(absf(step) * gap, least) / radius
		_rest[worlds[k]] = angle
	_turn = ORBIT_SPEED / orbit_radius(worlds[0]) if not worlds.is_empty() else 0.0


## Where the world of `orbit` stands in the turning frame: angle, radius, 0.
func _place(orbit: int, time: float) -> Vector3:
	var radius: float = orbit_radius(orbit)
	var gap: float = radius - radius / ORBIT_GROWTH
	var swing: float = sin(TAU * time / (SWING_TIME + orbit * 37 % 90) + orbit * 2.4)
	return Vector3(float(_rest[orbit]) + swing * SWING * gap / radius, radius, 0.0)


func _place_speed(orbit: int) -> Vector3:
	return (_place(orbit, _time + 0.05) - _place(orbit, _time - 0.05)) / 0.1


## The angle around the sun a world of the campaign has now.
func _world_angle(orbit: int) -> float:
	return _place(orbit, _time).x + _time * _turn


## Builds the world of mission `index` unless it stands already.
func _build_now(index: int) -> void:
	var first: int = _orbits.find(_orbits[index])
	if _to_build.has(first):
		_to_build.erase(first)
		_planets[first].build(_looks[first], LAYER_LOCKED if _locked[first] else LAYER_OPEN)
		_planets[first].visible = true


func _process(delta: float) -> void:
	if _planets.is_empty() or not is_visible_in_tree():
		return
	# Building a world costs a moment: not in the first frames and not during a flight.
	if not _to_build.is_empty() and _time > 0.4 and not is_flying():
		_build_now(_to_build[0])
	advance(minf(delta, 0.05))


## Moves everything on by `step` seconds.
func advance(step: float) -> void:
	_time += step
	if is_flying():
		_fly = minf(_fly + step / _fly_time, 1.0)
		if not is_flying():
			arrived.emit(current)
	for i in range(_planets.size()):
		if _planets[i].visible:
			_age[i] = minf(_age[i] + step, GROW_TIME)
	_blend_lines(1.0 - exp(-step * 2.2))
	_update_scene()


func _update_scene() -> void:
	if _planets.is_empty():
		return
	_cam = _place(_orbits[current], _time)
	var sideways: float = 0.0
	if is_flying():
		_cam += _path_at(0)
		sideways = _path_at(1).x * _cam.y / _fly_time
	var angle: float = _cam.x + _time * _turn
	var view: Basis = _view_basis(angle)
	# Every disc leans towards the camera, the far ones too: nobody sees one from below.
	var lean: Basis = Basis(view.x, DISC_TILT)
	var at: Vector3 = on_orbit(angle, _cam.y) + view.z * CAM_DISTANCE + view.x * FRAME_SHIFT.x + view.y * FRAME_SHIFT.y
	at.y += _cam.z
	for i in range(_planets.size()):
		var orbit: int = _orbits[i]
		var a: float = _world_angle(orbit)
		var place: Vector3 = on_orbit(a, orbit_radius(orbit))
		if _orbits.find(orbit) == i:
			var grown: float = maxf(smoothstep(0.0, GROW_TIME, _age[i]), 0.01)
			_planets[i].transform = Transform3D(lean.scaled(Vector3.ONE * grown), place)
			_planets[i].set_spin(_time * SPIN_SPEED + (CampaignCatalog.ORBITS - orbit) * 1.3)
			(_lines[orbit - 1].material_override as ShaderMaterial).set_shader_parameter("head", fposmod(a / TAU, 1.0))
		var beside: float = Vector2(at.x - place.x, at.z - place.z).length()
		at.y = maxf(at.y, CLEARANCE * smoothstep(30.0, 7.0, beside))
	# A little more view and a look down from up there, and the camera leans into the curve.
	var turned: Basis = view.rotated(view.x, -0.007 * _cam.z)
	_camera.transform = Transform3D(turned.rotated(turned.z, 0.07 * tanh(sideways / 220.0)), at)
	_camera.fov = CAM_FOV + 0.45 * _cam.z
	_sky.position = _camera.position
	_sky.rotation.y = _time * SKY_DRIFT
	# The light comes from the sun's side but from higher up, or the discs would only be
	# grazed: the sun stands in the plane they lie in.
	var right: Vector3 = view.x
	var away: Vector3 = Vector3.UP.cross(right).normalized()
	_aim(_sun_light, -right * 0.62 - away * 0.50 - Vector3.UP * 0.80)
	_aim(_dim_light, -right * 0.70 - away * 0.40 - Vector3.UP * 0.70)
	_aim(_fill_light, away * 0.80 + right * 0.50 + Vector3.UP * 0.25)


static func on_orbit(angle: float, radius: float) -> Vector3:
	return Vector3(cos(angle), 0.0, sin(angle)) * radius


## The camera's basis for a place on the orbit: from outside towards the sun, turned by
## CAM_YAW and looking down by CAM_PITCH (z points back to the camera).
static func _view_basis(angle: float) -> Basis:
	var out: Vector3 = on_orbit(angle, 1.0).rotated(Vector3.UP, CAM_YAW)
	var right: Vector3 = Vector3.UP.cross(out).normalized()
	var z: Vector3 = out.rotated(right, -CAM_PITCH)
	return Basis(right, z.cross(right).normalized(), z)


static func _aim(light: DirectionalLight3D, direction: Vector3) -> void:
	light.basis = Basis.looking_at(direction.normalized(), Vector3.UP)


# --- Space -----------------------------------------------------------------------------------

func _build_space() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.40, 0.46, 0.68)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.0
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = env
	_viewport.add_child(world)

	_camera = Camera3D.new()
	_camera.fov = CAM_FOV
	_camera.near = 1.0
	_camera.far = 16000.0
	_camera.current = true
	_viewport.add_child(_camera)

	_sun_light = _add_light(Color(0.80, 0.90, 1.0), 2.9, LAYER_OPEN)
	_sun_light.shadow_enabled = true
	_sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun_light.directional_shadow_max_distance = 46.0
	_sun_light.shadow_blur = 0.6
	_dim_light = _add_light(Color(0.45, 0.58, 1.0), 0.34, LAYER_LOCKED)
	_fill_light = _add_light(Color(0.40, 0.52, 1.0), 0.22, LAYER_OPEN | LAYER_LOCKED)

	_build_sky()
	_build_sun()
	_build_rocks()
	for orbit in range(1, CampaignCatalog.ORBITS + 1):
		_add_line(orbit)


func _add_light(tint: Color, energy: float, layers: int) -> DirectionalLight3D:
	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.light_color = tint
	light.light_energy = energy
	light.light_cull_mask = layers
	_viewport.add_child(light)
	return light


## The nebula is painted once into a texture of its own, the dome shows it.
func _build_sky() -> void:
	var paint: SubViewport = SubViewport.new()
	paint.size = Vector2i(2048, 1024)
	paint.disable_3d = true
	paint.render_target_update_mode = SubViewport.UPDATE_ONCE
	var canvas: ColorRect = ColorRect.new()
	canvas.size = Vector2(2048, 1024)
	var nebula: ShaderMaterial = ShaderMaterial.new()
	nebula.shader = load("res://shaders/campaign_nebula.gdshader")
	canvas.material = nebula
	paint.add_child(canvas)
	_viewport.add_child(paint)
	var dome: SphereMesh = SphereMesh.new()
	dome.radius = 7000.0
	dome.height = 14000.0
	dome.radial_segments = 48
	dome.rings = 24
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load("res://shaders/campaign_sky.gdshader")
	mat.set_shader_parameter("nebula", paint.get_texture())
	_sky = _add_still(dome, mat)


func _build_sun() -> void:
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = SUN_RADIUS
	ball.height = SUN_RADIUS * 2.0
	ball.radial_segments = 96
	ball.rings = 48
	var surface: ShaderMaterial = ShaderMaterial.new()
	surface.shader = load("res://shaders/campaign_sun.gdshader")
	surface.set_shader_parameter("cool", Vector3(0.01, 0.07, 0.75))
	surface.set_shader_parameter("hot", Vector3(0.08, 0.34, 1.0))
	surface.set_shader_parameter("rim_glow", Vector3(0.06, 0.26, 0.9))
	surface.set_shader_parameter("grains", 1.0)
	_add_still(ball, surface)
	_add_still(DiscPlanet.glow_quad(SUN_RADIUS * 6.0), DiscPlanet.glow_material(Color(0.12, 0.36, 1.0), 1.0, 3.2, 0.45))
	_add_still(DiscPlanet.glow_quad(SUN_RADIUS * 10.0), DiscPlanet.glow_material(Color(0.16, 0.34, 1.0), 0.16, 2.4))


func _add_still(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_viewport.add_child(inst)
	return inst


## Rocks that drift along the way: something near that goes by.
func _build_rocks() -> void:
	var rock: SphereMesh = SphereMesh.new()
	rock.radius = 0.5
	rock.height = 0.8
	rock.radial_segments = 6
	rock.rings = 3
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = rock
	_rocks = MultiMeshInstance3D.new()
	_rocks.multimesh = multi
	_rocks.material_override = DiscPlanet._plain_material(Color(0.30, 0.28, 0.30))
	_rocks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_viewport.add_child(_rocks)


## The system is far too wide to fill: rocks lie only beside the piece of orbit the
## campaign's planets run through while somebody looks.
func _place_rocks() -> void:
	var multi: MultiMesh = _rocks.multimesh
	multi.instance_count = ROCKS_PER_ORBIT * _orbits.size()
	for i in range(multi.instance_count):
		var r: Array[float] = []
		for salt in range(8):
			r.append(float(hash(Vector2i(i, salt)) & 0xffff) / 65535.0)
		var orbit: int = _orbits[i / ROCKS_PER_ORBIT]
		var ring: float = orbit_radius(orbit)
		var gap: float = ring - ring / ORBIT_GROWTH
		# Mostly on the sun's side of the planet: that is where the camera looks.
		var aside: float = minf(lerpf(11.0, 190.0, r[1] * r[1]), gap * lerpf(0.35, 0.85, r[1]))
		var radius: float = ring + (lerpf(9.0, 20.0, r[1]) if r[7] < 0.12 else -aside)
		var along: float = lerpf(-ROCK_SIGHT, ROCK_SIGHT + ROCK_TIME * ORBIT_SPEED, r[0])
		var up: float = (r[2] - 0.5) * (r[3] + 0.15) * 34.0
		var size: Vector3 = Vector3(lerpf(0.6, 1.3, r[5]), lerpf(0.5, 1.0, r[6]), 1.0) * lerpf(0.10, 0.62, pow(r[5], 4.0))
		var turn: Basis = Basis(Vector3(r[2], r[3], r[5] + 0.1).normalized(), TAU * r[6])
		var at: Vector3 = on_orbit(_world_angle(orbit) + along / ring, radius)
		multi.set_instance_transform(i, Transform3D(turn.scaled(size), at + Vector3(0, up, 0)))


## Orbits without a world of this campaign are plain lines.
func _dress_lines() -> void:
	for orbit in range(1, CampaignCatalog.ORBITS + 1):
		var line: ShaderMaterial = _lines[orbit - 1].material_override
		var used: bool = _orbits.has(orbit)
		line.set_shader_parameter("gap", DiscPlanet.RADIUS * 1.05 / (TAU * orbit_radius(orbit)) if used else 0.0000001)
	_line_shown.resize(CampaignCatalog.ORBITS)
	_line_next.resize(CampaignCatalog.ORBITS)
	_line_shown.fill(0.0)
	_line_next.fill(0.0)
	_blend_lines(1.0)


## The shown world's orbit is the brightest, those of its neighbours can be seen up to the
## world on them; `share` = how far the lines go there in this frame.
func _blend_lines(share: float) -> void:
	var shown: int = _orbits[current] if not _orbits.is_empty() else 0
	for orbit in range(1, CampaignCatalog.ORBITS + 1):
		var k: int = orbit - 1
		var near: bool = false
		for other in [current - 1, current + 1]:
			near = near or (other >= 0 and other < _orbits.size() and _orbits[other] == orbit)
		_line_shown[k] = lerpf(_line_shown[k], 1.0 if orbit == shown else 0.0, share)
		_line_next[k] = lerpf(_line_next[k], 1.0 if near else 0.0, share)
		var line: ShaderMaterial = _lines[k].material_override
		var trail: float = 0.35 if _orbits.has(orbit) else 0.0
		line.set_shader_parameter("strength", lerpf(0.26, 0.50, _line_shown[k]))
		line.set_shader_parameter("trail_strength", lerpf(trail, 1.1, _line_shown[k]))
		line.set_shader_parameter("far_strength", lerpf(FAR_LINES, NEXT_LINES, maxf(_line_shown[k], _line_next[k])))


func _add_line(orbit: int) -> void:
	var radius: float = orbit_radius(orbit)
	var steps: int = 720
	var points: PackedVector3Array = PackedVector3Array()
	var tangents: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	for i in range(steps + 1):
		var a: float = TAU * i / steps
		for side in range(2):
			points.append(on_orbit(a, radius))
			tangents.append(Vector3(-sin(a), 0.0, cos(a)))
			uvs.append(Vector2(float(i) / steps, side))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays)
	mesh.custom_aabb = AABB(Vector3(-radius, -5, -radius), Vector3(radius * 2, 10, radius * 2))
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load("res://shaders/campaign_orbit.gdshader")
	mat.set_shader_parameter("ticks", roundf(radius * 1.6))
	mat.set_shader_parameter("trail", 20.0 / radius)
	mat.set_shader_parameter("far_strength", FAR_LINES)
	_lines.append(_add_still(mesh, mat))
