class_name SteamTankParts extends RefCounted

## Steam engine of the steam tank models (assets/models/units/steam_tank_*.glb, built by
## tools/fahrzeuge/dampfpanzer_bauen.py; node contract in tools/fahrzeuge/LIESMICH.md,
## "Dampfpanzer"). Pure visual: SteamTank._tick_visual feeds it the flywheel angle.
##
## - Flywheel and Pulley (on the crank shaft) turn with the angle t about local X;
##   PulleyDrive turns with t x pulley_share (radius ratio).
## - Piston slides in the lying cylinder: z0 - (r(1 - cos t) + L - sqrt(L^2 - r^2 sin^2 t)).
## - ConRod has its origin in the crank pin, which lies r ahead of the shaft at rest:
##   position (x, yW - r sin t, zW + r cos t), rotation.x = -asin(r sin t / L).
## - Belt: its texture runs belt_uv_per_turn in v per turn of the crank.
## - Chimney*: one steam puff per turn of the flywheel from each chimney top
##   (tick_puffs, airship); the tanks use the timed smoke of tick_smoke.
## - Propeller (airship since 2026-12-20, tools/fahrzeuge/luftschiff_antrieb.py): turns
##   about local Z with t x propeller_ratio. The airship's crank is smaller
##   (crank_radius 0.05, setup's last argument).

const CRANK_RADIUS: float = 0.06
const PUFF_ANGLE: float = TAU
const PUFF_COUNT: int = 8
const PUFF_LIFE: float = 1.3

## Tank smoke (user spec 2026-12-20, tick_smoke): only with the full crew aboard.
## Calm (standing) it is at least as strong as the stationary Bolzenwerfer while it
## fires (CrossbowFlak: ENGINE_FIRE 14 rad/s = 2.2 puffs/s, 0.16 -> 0.55 m, white);
## driving or firing (heat 1) it turns black and grows stronger. Values per chimney.
const SMOKE_CALM_RATE: float = 2.6
const SMOKE_HOT_RATE: float = 4.2
const SMOKE_CALM_LIFE: float = 1.5
const SMOKE_HOT_LIFE: float = 2.0
const SMOKE_CALM_SIZE: Vector2 = Vector2(0.22, 0.75)
const SMOKE_HOT_SIZE: Vector2 = Vector2(0.32, 1.1)
const SMOKE_CALM_COLOR: Color = Color(0.8, 0.8, 0.78, 0.8)
const SMOKE_HOT_COLOR: Color = Color(0.13, 0.12, 0.11, 0.9)
const SMOKE_POOL_PER_CHIMNEY: int = 10

var flywheel: Node3D = null
var pulley: Node3D = null
var pulley_drive: Node3D = null
var piston: Node3D = null
var conrod: Node3D = null
var belt: MeshInstance3D = null
var chimneys: Array[Node3D] = []
var propeller: Node3D = null
var propeller_ratio: float = 2.0
var crank_radius: float = CRANK_RADIUS

var pulley_share: float = 0.5
var belt_uv_per_turn: float = 3.3
var conrod_length: float = 0.24

var _flywheel_rest_x: float = 0.0
var _pulley_rest_x: float = 0.0
var _drive_rest_x: float = 0.0
var _propeller_rest_z: float = 0.0
var _piston_rest_z: float = 0.0
var _conrod_rest: Vector3 = Vector3.ZERO
var _belt_mat: BaseMaterial3D = null
var _belt_v: float = 0.0
var _last_angle: float = 0.0

var _puffs: Array[MeshInstance3D] = []
var _puff_age: PackedFloat32Array = PackedFloat32Array()
var _puff_next: int = 0
var _puff_due: float = 0.0
## Smoke bursts so far (one puff per chimney each) and the heat of the last one —
## counted even while the model is not shown (tests, fog).
var smoke_bursts: int = 0
var smoke_last_heat: float = 0.0
var _puff_heat: PackedFloat32Array = PackedFloat32Array()   # heat at emission (tank smoke)


func setup(model: Node3D, p_share: float, p_uv: float, p_rod: float,
		p_crank: float = CRANK_RADIUS) -> void:
	pulley_share = p_share
	belt_uv_per_turn = p_uv
	crank_radius = p_crank
	conrod_length = maxf(p_rod, crank_radius * 1.5)
	propeller = model.find_child("Propeller", true, false) as Node3D
	if propeller != null:
		_propeller_rest_z = propeller.rotation.z
	flywheel = model.find_child("Flywheel", true, false) as Node3D
	pulley = model.find_child("Pulley", true, false) as Node3D
	pulley_drive = model.find_child("PulleyDrive", true, false) as Node3D
	piston = model.find_child("Piston", true, false) as Node3D
	conrod = model.find_child("ConRod", true, false) as Node3D
	belt = model.find_child("Belt", true, false) as MeshInstance3D
	for n in model.find_children("Chimney*", "Node3D", true, false):
		chimneys.append(n as Node3D)
	if flywheel != null:
		_flywheel_rest_x = flywheel.rotation.x
	if pulley != null:
		_pulley_rest_x = pulley.rotation.x
	if pulley_drive != null:
		_drive_rest_x = pulley_drive.rotation.x
	if piston != null:
		_piston_rest_z = piston.position.z
	if conrod != null:
		_conrod_rest = conrod.position
	if belt != null and belt.mesh != null and belt.mesh.get_surface_count() > 0:
		var src: BaseMaterial3D = belt.mesh.surface_get_material(0) as BaseMaterial3D
		if src != null:
			_belt_mat = src.duplicate() as BaseMaterial3D
			belt.set_surface_override_material(0, _belt_mat)


## Crank angle t (rad, keeps growing).
func pose_engine(t: float) -> void:
	var turned: float = t - _last_angle
	_last_angle = t
	if flywheel != null:
		flywheel.rotation.x = _flywheel_rest_x + wrapf(t, -PI, PI)
	if pulley != null:
		pulley.rotation.x = _pulley_rest_x + wrapf(t, -PI, PI)
	if pulley_drive != null:
		pulley_drive.rotation.x = _drive_rest_x + wrapf(t * pulley_share, -PI, PI)
	if propeller != null:
		propeller.rotation.z = _propeller_rest_z + wrapf(t * propeller_ratio, -PI, PI)
	var r: float = crank_radius
	var rs: float = r * sin(t)
	var l: float = conrod_length
	if piston != null:
		piston.position.z = _piston_rest_z - (r * (1.0 - cos(t)) + l - sqrt(maxf(l * l - rs * rs, 0.0)))
	if conrod != null:
		var y_w: float = _conrod_rest.y
		var z_w: float = _conrod_rest.z - r
		conrod.position = Vector3(_conrod_rest.x, y_w - rs, z_w + r * cos(t))
		conrod.rotation.x = -asin(clampf(rs / l, -1.0, 1.0))
	if _belt_mat != null and absf(turned) > 0.0 and absf(turned) < PI:
		_belt_v = fposmod(_belt_v - turned / TAU * belt_uv_per_turn, 1.0)
		_belt_mat.uv1_offset = Vector3(0.0, _belt_v, 0.0)


## Steam from every chimney: one puff per PUFF_ANGLE of the flywheel (no randomness).
func tick_puffs(owner: Node3D, delta: float, turned: float, shown: bool) -> void:
	if chimneys.is_empty():
		return
	if _puffs.is_empty():
		_create_puffs(owner)
	_puff_due += turned
	if _puff_due >= PUFF_ANGLE and shown:
		_puff_due = fmod(_puff_due, PUFF_ANGLE)
		for c in chimneys:
			var p: MeshInstance3D = _puffs[_puff_next]
			p.global_position = c.global_position
			_puff_age[_puff_next] = 0.0
			_puff_next = (_puff_next + 1) % PUFF_COUNT
	for i in range(PUFF_COUNT):
		var age: float = _puff_age[i]
		if age >= PUFF_LIFE:
			_puffs[i].visible = false
			continue
		age += delta
		_puff_age[i] = age
		var t: float = age / PUFF_LIFE
		var puff: MeshInstance3D = _puffs[i]
		puff.visible = t < 1.0
		var drift: float = float(i % 3) - 1.0
		puff.global_position += Vector3(0.12 * drift, 0.9 - 0.5 * t, 0.08 * float(i % 2)) * delta
		puff.scale = Vector3.ONE * lerpf(0.2, 0.7, sqrt(t))
		(puff.material_override as StandardMaterial3D).albedo_color.a = \
			0.75 * (1.0 - t) * minf(t * 8.0, 1.0)


## Tank smoke, timed instead of per flywheel turn: `on` = the full crew is aboard (no
## smoke otherwise), `heat` 0 (standing) .. 1 (driving or firing: black and stronger).
## Every puff keeps the heat it was born with, so a black burst rises as one.
func tick_smoke(owner: Node3D, delta: float, on: bool, heat: float, shown: bool) -> void:
	if chimneys.is_empty():
		return
	if _puffs.is_empty():
		_create_puffs(owner, SMOKE_POOL_PER_CHIMNEY * chimneys.size())
		_puff_heat.resize(_puffs.size())
		_puff_age.fill(SMOKE_HOT_LIFE)   # all spent: none rises before its first burst
	var count: int = _puffs.size()
	if on:
		_puff_due += delta * lerpf(SMOKE_CALM_RATE, SMOKE_HOT_RATE, heat)
		if _puff_due >= 1.0:
			_puff_due = minf(_puff_due - 1.0, 1.0)
			smoke_bursts += 1
			smoke_last_heat = heat
			if shown:
				for c in chimneys:
					var p: MeshInstance3D = _puffs[_puff_next]
					p.global_position = c.global_position
					_puff_age[_puff_next] = 0.0
					_puff_heat[_puff_next] = heat
					var col: Color = SMOKE_CALM_COLOR.lerp(SMOKE_HOT_COLOR, heat)
					col.a = 0.0
					(p.material_override as StandardMaterial3D).albedo_color = col
					_puff_next = (_puff_next + 1) % count
	else:
		_puff_due = 0.0
	for i in range(count):
		var h: float = _puff_heat[i]
		var life: float = lerpf(SMOKE_CALM_LIFE, SMOKE_HOT_LIFE, h)
		var age: float = _puff_age[i]
		if age >= life:
			_puffs[i].visible = false
			continue
		age += delta
		_puff_age[i] = age
		var t: float = age / life
		var puff: MeshInstance3D = _puffs[i]
		puff.visible = t < 1.0
		var drift: float = float(i % 3) - 1.0
		puff.global_position += Vector3(0.14 * drift, (1.0 + 0.3 * h) - 0.55 * t,
			0.08 * float(i % 2)) * delta
		var size: Vector2 = SMOKE_CALM_SIZE.lerp(SMOKE_HOT_SIZE, h)
		puff.scale = Vector3.ONE * lerpf(size.x, size.y, sqrt(t))
		var mat: StandardMaterial3D = puff.material_override as StandardMaterial3D
		mat.albedo_color.a = lerpf(SMOKE_CALM_COLOR.a, SMOKE_HOT_COLOR.a, h) \
			* (1.0 - t) * minf(t * 8.0, 1.0)


func _create_puffs(owner: Node3D, count: int = PUFF_COUNT) -> void:
	var quad: QuadMesh = QuadMesh.new()
	var soft: GradientTexture2D = GradientTexture2D.new()
	var ramp: Gradient = Gradient.new()
	ramp.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	ramp.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	ramp.add_point(0.55, Color(1.0, 1.0, 1.0, 0.7))
	soft.gradient = ramp
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.width = 32
	soft.height = 32
	_puff_age.resize(count)
	for i in range(count):
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true
		mat.albedo_texture = soft
		mat.albedo_color = Color(0.93, 0.93, 0.9, 0.0)
		var puff: MeshInstance3D = MeshInstance3D.new()
		puff.name = "Puff%d" % i
		puff.mesh = quad
		puff.material_override = mat
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.top_level = true
		puff.visible = false
		owner.add_child(puff)
		_puffs.append(puff)
		_puff_age[i] = PUFF_LIFE
