class_name FogOfWar extends Node

## Fog of war (user spec 2026-12-20): every tribe sees only what its own units and
## buildings see. Child of Main, published as FogOfWar.active; null or `enabled == false`
## means "everybody sees everything" (survival, sandboxes, bare test worlds), and every
## query then answers true — the callers need no second code path.
##
## PER TRIBE
## - visible: what its sources see right now. Rebuilt from scratch every
##   Balance.FOG_UPDATE_INTERVAL (tribes round robin, one per slot), never per frame.
## - explored: every cell it ever saw. Only grows.
## - memory: the enemy buildings it has seen (RTS rule: a building once seen is known).
##   A record keeps the building, its centre, tribe and whether it can be attacked. It
##   outlives the building: destroyed out of sight it stays a GHOST (b invalid) until the
##   tribe sees the spot again. The AI aims its waves at these records.
##
## GRID: Balance.FOG_CELL_SIZE metres per cell (2 m; the 144 map = 72 x 72). The grids
## are LA8 images: a sight source is ONE native Image.blit_rect_mask of a cached disc
## brush (about 1 us, a GDScript loop over the disc took six times as long), units on the
## same cell with the same sight are stamped once. visible's bytes are copied out once
## per refresh for the per-position queries.
##
## The PLAYER VIEW (player_overlay: alpha = darkness) is composed with three blits after
## every refresh of the player tribe; FogView (3D) and the Minimap draw it.

## Emitted after the player tribe's sight was rebuilt (the view, minimap and the hiding
## of enemy units follow it).
signal player_view_changed

## Darkness of the player overlay (alpha 0..1): never seen, seen before, in sight.
const DARK_UNEXPLORED: float = 0.92
const DARK_EXPLORED: float = 0.55
const DARK_VISIBLE: float = 0.0

## Spell effects and projectiles that show only in the player's sight (FogView hides the
## rest each frame). Added by the effect nodes themselves.
const FX_GROUP: StringName = &"fog_fx"

## The fog of the running match (set by Main, cleared when it leaves the tree). A static
## instead of an autoload field: the renderers are compiled into -s tool scripts too,
## where the autoload names do not exist yet. null = no fog (bare test worlds).
static var active: FogOfWar = null
## Eight unit directions for sees_animal.
const ANIMAL_RING: Array[Vector2] = [Vector2(1, 0), Vector2(0.7071, 0.7071), Vector2(0, 1),
	Vector2(-0.7071, 0.7071), Vector2(-1, 0), Vector2(-0.7071, -0.7071), Vector2(0, -1),
	Vector2(0.7071, -0.7071)]

var enabled: bool = false
## Whose sight the screen and the minimap show.
var player_tribe: int = 0
## Cells per side and metres per cell.
var grid_w: int = 0
var cell_m: float = Balance.FOG_CELL_SIZE
## Bumped with every player refresh (FogView/renderers re-check what they hide).
var version: int = 0

var _tribes: Array[Tribe] = []
var _unit_manager: UnitManager = null
var _building_manager: BuildingManager = null

var _vis_img: Array[Image] = []
var _exp_img: Array[Image] = []
## visible bytes per tribe (LA8: two bytes per cell, the first one is read).
var _vis: Array[PackedByteArray] = []
## Per tribe: record key -> {b, pos, tribe, attackable, site}.
var _memory: Array[Dictionary] = []
## Key of the next record for a building that has none yet (instance ids are not stable
## across a save; the keys only have to be unique per tribe and match).
var _record_keys: Dictionary = {}   # building instance id -> key
var _next_key: int = 1

## Seconds until each tribe's next refresh (<= 0: due).
var _due: PackedFloat32Array = PackedFloat32Array()
## Per grid cell: the refresh generation and sight (half-metre steps) it was last stamped
## with — units on a cell already stamped at least as far are skipped.
var _mark_gen: PackedInt32Array = PackedInt32Array()
var _mark_steps: PackedInt32Array = PackedInt32Array()
var _gen: int = 0

## Brushes: half-metre radius steps -> [src, mask, half] / building id -> [src, mask, dst].
var _disc_brushes: Dictionary = {}
var _building_brushes: Dictionary = {}
var _full_white: Image = null
var _full_rect: Rect2i = Rect2i()

## The player's view as an LA8 image (alpha = darkness), rebuilt per player refresh.
var player_overlay: Image = null
var _overlay_explored: Image = null
var _overlay_clear: Image = null

## Scripted eyes (add_eye): {"tribe", "cx", "cz", "steps", "left"}.
var _eyes: Array[Dictionary] = []

## Telemetry: sight sources stamped / skipped as duplicates in the last refresh.
var dbg_stamped: int = 0
var dbg_deduped: int = 0


## Sets the fog up for a world of `terrain_size` cells (1 m) per side. `p_enabled` false
## keeps everything visible (no grids, no cost).
func setup(terrain_size: int, tribes: Array[Tribe], unit_manager: UnitManager,
		building_manager: BuildingManager, p_enabled: bool) -> void:
	enabled = p_enabled
	_tribes = tribes
	_unit_manager = unit_manager
	_building_manager = building_manager
	grid_w = maxi(1, int(ceil(float(terrain_size) * TerrainData.CELL_SIZE / cell_m)))
	_full_rect = Rect2i(0, 0, grid_w, grid_w)
	_vis_img.clear()
	_exp_img.clear()
	_vis.clear()
	_memory.clear()
	_record_keys.clear()
	_next_key = 1
	_due.resize(tribes.size())
	for i in range(tribes.size()):
		# Staggered start: the refreshes spread over the interval.
		_due[i] = interval_for(i) * float(i) / float(maxi(1, tribes.size()))
	if not enabled:
		return
	_mark_gen.resize(grid_w * grid_w)
	_mark_gen.fill(-1)
	_mark_steps.resize(grid_w * grid_w)
	for _t in tribes:
		var v: Image = Image.create_empty(grid_w, grid_w, false, Image.FORMAT_LA8)
		_vis_img.append(v)
		_exp_img.append(Image.create_empty(grid_w, grid_w, false, Image.FORMAT_LA8))
		_vis.append(v.get_data())
		_memory.append({})
	_full_white = _white(grid_w, grid_w)
	player_overlay = Image.create_empty(grid_w, grid_w, false, Image.FORMAT_LA8)
	_overlay_explored = Image.create_empty(grid_w, grid_w, false, Image.FORMAT_LA8)
	_overlay_explored.fill(Color(0, 0, 0, DARK_EXPLORED))
	_overlay_clear = Image.create_empty(grid_w, grid_w, false, Image.FORMAT_LA8)
	_overlay_clear.fill(Color(0, 0, 0, DARK_VISIBLE))
	_compose_player_overlay()


## World extent the grid covers (metres, from 0): textures map world.xz / extent.
func extent() -> float:
	return float(grid_w) * cell_m


func _exit_tree() -> void:
	if active == self:
		active = null


# --- Ticking -------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	tick(delta)


## Refresh interval of a tribe: the player's view more often than an AI's decisions need.
func interval_for(tribe_id: int) -> float:
	return Balance.FOG_UPDATE_INTERVAL if tribe_id == player_tribe \
		else Balance.FOG_UPDATE_INTERVAL_AI


## Refreshes at most ONE tribe per step, the most overdue one, so the cost spreads over
## the frames (player every FOG_UPDATE_INTERVAL, AIs every FOG_UPDATE_INTERVAL_AI).
func tick(delta: float) -> void:
	if not enabled or _tribes.is_empty():
		return
	for i in range(_eyes.size() - 1, -1, -1):
		_eyes[i]["left"] = float(_eyes[i]["left"]) - delta
		if float(_eyes[i]["left"]) <= 0.0:
			_eyes.remove_at(i)
	var pick: int = -1
	for i in range(_due.size()):
		_due[i] -= delta
		if _due[i] <= 0.0 and (pick < 0 or _due[i] < _due[pick]):
			pick = i
	if pick < 0:
		return
	_due[pick] = maxf(_due[pick] + interval_for(pick), interval_for(pick) * 0.5)
	refresh_tribe(pick)


## Recomputes `tribe_id`'s sight and memory now (tests, setup, load).
func refresh_tribe(tribe_id: int) -> void:
	if not enabled or tribe_id < 0 or tribe_id >= _tribes.size():
		return
	var t: Tribe = _tribes[tribe_id]
	if not t.eliminated:
		_stamp(tribe_id)
		_update_memory(tribe_id)
	elif tribe_id < _vis_img.size():
		_vis_img[tribe_id].fill(Color(0, 0, 0, 0))
		_vis[tribe_id] = _vis_img[tribe_id].get_data()
	if tribe_id == player_tribe:
		_compose_player_overlay()
		version += 1
		player_view_changed.emit()


## Every tribe at once (start of a match, after loading).
func refresh_all() -> void:
	for i in range(_tribes.size()):
		refresh_tribe(i)


# --- Sight ---------------------------------------------------------------------------

## `radius` in the present weather: fog and storm take Balance.WEATHER_SIGHT_LOSS off every
## sight (user spec 2026-12-22), watchtowers and buildings included.
static func in_weather(radius: float) -> float:
	return maxf(radius - Weather.sight_loss(), 1.0)


## Sight radius of a unit in metres (0 = sees nothing). Balance.FOG_SIGHT_*.
static func sight_of(u: Unit) -> float:
	if u is Golem:
		return in_weather(maxf(Balance.FOG_SIGHT_GOLEM_MIN, (u as Golem).reach()))
	if u is CrewedVehicle:
		if (u as CrewedVehicle).is_neutral():
			return 0.0   # nobody aboard serves: an abandoned vehicle is blind
		var r: float = Balance.FOG_SIGHT_VEHICLE_MIN
		if u is SiegeEngine:
			r = maxf(r, Balance.SIEGE_FIRE_RANGE)
		elif u is CrossbowFlak:
			r = maxf(r, Balance.FLAK_FIRE_RANGE)
		elif u is FireRam:
			r = maxf(r, Balance.FIRERAM_FIRE_RANGE)
		elif u is SteamTank:
			r = maxf(r, (u as SteamTank).fire_range() + 2.0)
		return in_weather(r)
	var cap: float = u.tribe.sight_cap if u.tribe != null else INF
	if u.unit_kind() == &"shaman":
		return in_weather(minf(Balance.FOG_SIGHT_SHAMAN, cap))
	return in_weather(minf(Balance.FOG_SIGHT_UNIT, cap))


## `explore` false (loading): the explored grid stays exactly as saved.
func _stamp(tribe_id: int, explore: bool = true) -> void:
	var img: Image = _vis_img[tribe_id]
	img.fill(Color(0, 0, 0, 0))
	var t: Tribe = _tribes[tribe_id]
	dbg_stamped = 0
	dbg_deduped = 0
	_gen += 1
	var gen: int = _gen
	var inv: float = 1.0 / cell_m
	var last: int = grid_w - 1
	var shaman: Unit = t.shaman
	var dead: int = Unit.State.DEAD
	var foot_steps: int = int(round(in_weather(minf(Balance.FOG_SIGHT_UNIT, t.sight_cap)) * 2.0))
	var shaman_steps: int = int(round(in_weather(minf(Balance.FOG_SIGHT_SHAMAN, t.sight_cap)) * 2.0))
	var margin: float = in_weather(Balance.FOG_SIGHT_BUILDING_MARGIN)
	# Hot loop (1000 units per tribe): the plain foot unit takes no call at all.
	for u: Unit in t.units:
		if u.state == dead or u.doomed or not u.in_world:
			continue
		var steps: int = foot_steps
		if u == shaman:
			steps = shaman_steps
		elif u is Golem or u is CrewedVehicle:
			steps = int(round(sight_of(u) * 2.0))
			if steps <= 0:
				continue
		var cx: int = mini(maxi(int(u.position.x * inv), 0), last)
		var cz: int = mini(maxi(int(u.position.z * inv), 0), last)
		var idx: int = cz * grid_w + cx
		if _mark_gen[idx] == gen and _mark_steps[idx] >= steps:
			dbg_deduped += 1
			continue
		_mark_gen[idx] = gen
		_mark_steps[idx] = steps
		_blit_disc(img, cx, cz, steps)
	var live: Dictionary = {}
	for b in t.buildings:
		if not is_instance_valid(b) or b._destroyed or b.health <= 0:
			continue
		var id: int = b.get_instance_id()
		live[id] = true
		if b is Watchtower and not b.under_construction:
			var c: Vector3 = b.center_world()
			_blit_disc(img, clampi(int(c.x / cell_m), 0, grid_w - 1),
				clampi(int(c.z / cell_m), 0, grid_w - 1),
				int(round(in_weather((b as Watchtower).sight_radius()) * 2.0)))
			continue
		var brush: Array = _building_brushes.get(id, [])
		if brush.is_empty() or brush[3] != b.footprint_rect() or brush[4] != margin:
			brush = _make_building_brush(b.footprint_rect(), margin)
			_building_brushes[id] = brush
		img.blit_rect_mask(brush[0], brush[1], Rect2i(Vector2i.ZERO, brush[1].get_size()),
			brush[2])
		dbg_stamped += 1
	if _building_brushes.size() > live.size() * 2 + 64:
		for id in _building_brushes.keys():
			if not live.has(id) and not _is_foreign_live(id):
				_building_brushes.erase(id)
	# Scripted eyes (campaign cutscenes, 2026-12-20): sight without a unit.
	for eye: Dictionary in _eyes:
		if int(eye["tribe"]) == tribe_id:
			_blit_disc(img, clampi(int(eye["cx"]), 0, last), clampi(int(eye["cz"]), 0, last),
				int(eye["steps"]))
	_vis[tribe_id] = img.get_data()
	# Everything seen now is explored from now on: one blit with visible as the mask.
	if explore:
		_exp_img[tribe_id].blit_rect_mask(_full_white, img, _full_rect, Vector2i.ZERO)


func _is_foreign_live(id: int) -> bool:
	var o: Object = instance_from_id(id)
	return o != null and is_instance_valid(o) and not (o as Building)._destroyed


func _blit_disc(img: Image, cx: int, cz: int, steps: int) -> void:
	var brush: Array = _disc_brushes.get(steps, [])
	if brush.is_empty():
		brush = _make_disc_brush(float(steps) * 0.5)
		_disc_brushes[steps] = brush
	var half: int = brush[2]
	img.blit_rect_mask(brush[0], brush[1], Rect2i(0, 0, half * 2 + 1, half * 2 + 1),
		Vector2i(cx - half, cz - half))
	dbg_stamped += 1


## Disc of `radius` metres around a cell centre, cell centres inside count.
func _make_disc_brush(radius: float) -> Array:
	var half: int = int(ceil(radius / cell_m))
	var n: int = half * 2 + 1
	var mask: Image = Image.create_empty(n, n, false, Image.FORMAT_LA8)
	var r2: float = radius * radius
	for z in range(n):
		for x in range(n):
			var dx: float = float(x - half) * cell_m
			var dz: float = float(z - half) * cell_m
			if dx * dx + dz * dz <= r2:
				mask.set_pixel(x, z, Color(1, 1, 1, 1))
	return [_white(n, n), mask, half]


## The footprint (1 m cells) grown by `m` metres (FOG_SIGHT_BUILDING_MARGIN, less in fog),
## rounded corners. [src, mask, dst, footprint, m].
func _make_building_brush(fp: Rect2i, m: float) -> Array:
	var x0w: float = float(fp.position.x) * TerrainData.CELL_SIZE
	var z0w: float = float(fp.position.y) * TerrainData.CELL_SIZE
	var x1w: float = float(fp.end.x) * TerrainData.CELL_SIZE
	var z1w: float = float(fp.end.y) * TerrainData.CELL_SIZE
	var gx0: int = int(floor((x0w - m) / cell_m))
	var gz0: int = int(floor((z0w - m) / cell_m))
	var gx1: int = int(floor((x1w + m) / cell_m))
	var gz1: int = int(floor((z1w + m) / cell_m))
	var w: int = gx1 - gx0 + 1
	var h: int = gz1 - gz0 + 1
	var mask: Image = Image.create_empty(w, h, false, Image.FORMAT_LA8)
	for z in range(h):
		for x in range(w):
			var px: float = (float(gx0 + x) + 0.5) * cell_m
			var pz: float = (float(gz0 + z) + 0.5) * cell_m
			var nx: float = clampf(px, x0w, x1w)
			var nz: float = clampf(pz, z0w, z1w)
			if (px - nx) * (px - nx) + (pz - nz) * (pz - nz) <= m * m:
				mask.set_pixel(x, z, Color(1, 1, 1, 1))
	return [_white(w, h), mask, Vector2i(gx0, gz0), fp, m]


static func _white(w: int, h: int) -> Image:
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_LA8)
	img.fill(Color(1, 1, 1, 1))
	return img


# --- Memory of enemy buildings --------------------------------------------------------

func _update_memory(tribe_id: int) -> void:
	var mem: Dictionary = _memory[tribe_id]
	if _building_manager != null:
		for b in _building_manager.buildings:
			if not is_instance_valid(b) or b.tribe_id == tribe_id or b._destroyed \
					or b.health <= 0:
				continue
			if _building_in_sight(tribe_id, b):
				_remember(tribe_id, b)
	# Forget what is gone (or changed hands to this tribe) once its spot is in sight
	# again; until then it stays a ghost.
	for key in mem.keys():
		var rec: Dictionary = mem[key]
		var owner_id: int = rec["tribe"]
		if owner_id >= 0 and owner_id < _tribes.size() and _tribes[owner_id].eliminated:
			mem.erase(key)   # the fall of a tribe razes all it had — known to everyone
			continue
		var b = rec["b"]
		var alive: bool = b != null and is_instance_valid(b) and not b._destroyed \
			and b.health > 0 and b.tribe_id != tribe_id
		if alive:
			rec["tribe"] = b.tribe_id
			continue
		if _cell_visible(tribe_id, rec["pos"]):
			mem.erase(key)


## Adds (or refreshes) `b` in `tribe_id`'s memory.
func _remember(tribe_id: int, b: Building) -> void:
	var id: int = b.get_instance_id()
	var key: int = _record_keys.get(id, 0)
	if key == 0:
		key = _next_key
		_next_key += 1
		_record_keys[id] = key
	_memory[tribe_id][key] = {"b": b, "pos": b.center_world(), "tribe": b.tribe_id,
		"attackable": b.is_attackable(), "site": b is ReincarnationSite}


## A building is in sight when its centre or a footprint corner is.
func _building_in_sight(tribe_id: int, b: Building) -> bool:
	var fp: Rect2i = b.footprint_rect()
	var c: float = TerrainData.CELL_SIZE
	var pts: Array[Vector2] = [
		Vector2(float(fp.position.x) + float(fp.size.x) * 0.5,
			float(fp.position.y) + float(fp.size.y) * 0.5) * c,
		Vector2(float(fp.position.x) + 0.5, float(fp.position.y) + 0.5) * c,
		Vector2(float(fp.end.x) - 0.5, float(fp.position.y) + 0.5) * c,
		Vector2(float(fp.position.x) + 0.5, float(fp.end.y) - 0.5) * c,
		Vector2(float(fp.end.x) - 0.5, float(fp.end.y) - 0.5) * c]
	for p in pts:
		if _cell_visible_xz(tribe_id, p.x, p.y):
			return true
	return false


## Start knowledge (user spec 2026-12-20): every tribe knows the enemy reincarnation
## sites from the beginning — remembered and their own ground explored, the land around
## them stays dark. Skirmish start only (a save brings its memory).
func reveal_start_sites() -> void:
	if not enabled or _building_manager == null:
		return
	for t in _tribes:
		for b in _building_manager.buildings:
			if not is_instance_valid(b) or not (b is ReincarnationSite) or b.tribe_id == t.id:
				continue
			_remember(t.id, b)
			var fp: Rect2i = b.footprint_rect()
			var g0: Vector2i = Vector2i(int(float(fp.position.x) / cell_m),
				int(float(fp.position.y) / cell_m))
			var g1: Vector2i = Vector2i(int(ceil(float(fp.end.x) / cell_m)),
				int(ceil(float(fp.end.y) / cell_m)))
			_exp_img[t.id].fill_rect(Rect2i(g0, g1 - g0), Color(1, 1, 1, 1))
	_compose_player_overlay()
	version += 1
	player_view_changed.emit()


## A scripted eye (campaign cutscenes, 2026-12-20; the spell Göttervision since
## 2026-12-22): for `seconds` the tribe sees the disc of `radius` metres around `pos` as if
## a unit stood there. Saved with the fog (save_state "eyes") since 2026-12-22.
func add_eye(tribe_id: int, pos: Vector3, radius: float, seconds: float) -> void:
	if not enabled or tribe_id < 0 or tribe_id >= _tribes.size():
		return
	_eyes.append({"tribe": tribe_id, "cx": int(pos.x / cell_m), "cz": int(pos.z / cell_m),
		"steps": maxi(1, int(round(radius * 2.0))), "left": seconds})
	refresh_tribe(tribe_id)


## Scripted knowledge (campaign missions, 2026-12-20): `tribe_id` gets the ground within
## `radius` metres of `pos` explored and remembers the buildings standing there, as if a
## scout had been there once. Nothing is in sight for it afterwards.
func reveal_area(tribe_id: int, pos: Vector3, radius: float) -> void:
	if not enabled or tribe_id < 0 or tribe_id >= _exp_img.size():
		return
	_blit_disc(_exp_img[tribe_id], int(pos.x / cell_m), int(pos.z / cell_m),
		maxi(1, int(round(radius * 2.0))))
	if _building_manager != null:
		for b in _building_manager.buildings:
			if is_instance_valid(b) and not b._destroyed \
					and b.center_world().distance_to(pos) <= radius:
				_remember(tribe_id, b)
	if tribe_id == player_tribe:
		_compose_player_overlay()
	version += 1
	player_view_changed.emit()


# --- Queries -------------------------------------------------------------------------

## Does `tribe_id` see the point right now? (true without fog)
func is_visible(tribe_id: int, pos: Vector3) -> bool:
	if not enabled:
		return true
	return _cell_visible(tribe_id, pos)


func _cell_visible(tribe_id: int, pos: Vector3) -> bool:
	return _cell_visible_xz(tribe_id, pos.x, pos.z)


func _cell_visible_xz(tribe_id: int, x: float, z: float) -> bool:
	if tribe_id < 0 or tribe_id >= _vis.size():
		return false
	var cx: int = clampi(int(x / cell_m), 0, grid_w - 1)
	var cz: int = clampi(int(z / cell_m), 0, grid_w - 1)
	return _vis[tribe_id][(cz * grid_w + cx) * 2] != 0


## Does `tribe_id` see an ANIMAL at `pos`? Animals are noticed ANIMAL_SIGHT_BONUS metres
## beyond the normal sight (plans/10p stage 5): a deer flees at 11 m and a unit sees 10 m,
## so nobody could ever click one. Tested on a ring of eight points around it.
func sees_animal(tribe_id: int, pos: Vector3) -> bool:
	if not enabled or _cell_visible(tribe_id, pos):
		return true
	for dir in ANIMAL_RING:
		if _cell_visible_xz(tribe_id, pos.x + dir.x * Balance.ANIMAL_SIGHT_BONUS,
				pos.z + dir.y * Balance.ANIMAL_SIGHT_BONUS):
			return true
	return false


## Has `tribe_id` ever seen the point? (true without fog)
func is_explored(tribe_id: int, pos: Vector3) -> bool:
	if not enabled:
		return true
	if tribe_id < 0 or tribe_id >= _exp_img.size():
		return false
	var cx: int = clampi(int(pos.x / cell_m), 0, grid_w - 1)
	var cz: int = clampi(int(pos.z / cell_m), 0, grid_w - 1)
	return _exp_img[tribe_id].get_pixel(cx, cz).a > 0.5


## May `tribe_id` know about `unit`? Own units always, enemies only in sight.
func sees_unit(tribe_id: int, unit: Unit) -> bool:
	if not enabled or unit.tribe_id == tribe_id:
		return true
	return _cell_visible(tribe_id, unit.position)


## The fog of war while it limits whom units of `tribe_id` may pick as a target: only in fog
## and storm (Weather.limits_targeting) — with the shorter sight they would otherwise open
## fire on foes the player cannot see. null = no limit, as in clear weather. For searches
## that weigh many candidates: ask once, then is_visible per candidate.
static func veil(tribe_id: int) -> FogOfWar:
	if active == null or tribe_id < 0 or not active.enabled or not Weather.limits_targeting():
		return null
	return active


## Is `u` hidden from `tribe_id`'s target search by fog or storm (veil)? Orders and hitting
## back do not ask: whoever is told to, or was struck, goes for it all the same.
static func veiled(tribe_id: int, u: Unit) -> bool:
	var fog: FogOfWar = veil(tribe_id)
	return fog != null and not fog.sees_unit(tribe_id, u)


## Does `tribe_id` know `b` (own, or a remembered enemy building)? (true without fog)
func knows_building(tribe_id: int, b: Building) -> bool:
	if not enabled or b.tribe_id == tribe_id:
		return true
	if tribe_id < 0 or tribe_id >= _memory.size():
		return false
	var key: int = _record_keys.get(b.get_instance_id(), 0)
	return key != 0 and _memory[tribe_id].has(key)


## The records of `tribe_id`'s memory (ghosts included): {b, pos, tribe, attackable,
## site}; `b` is invalid or destroyed for a ghost. Do not modify.
func memory_of(tribe_id: int) -> Array:
	if not enabled or tribe_id < 0 or tribe_id >= _memory.size():
		return []
	return _memory[tribe_id].values()


## Is `rec` a ghost (its building gone, not yet seen gone)?
static func is_ghost(rec: Dictionary) -> bool:
	var b = rec["b"]
	return b == null or not is_instance_valid(b) or (b as Building)._destroyed


## Is the record `key` (record_key_of) still in `tribe_id`'s memory?
func remembers_key(tribe_id: int, key: int) -> bool:
	return enabled and tribe_id >= 0 and tribe_id < _memory.size() and _memory[tribe_id].has(key)


## The memory key of a building (0 = never remembered by anyone).
func record_key_of(b: Building) -> int:
	return _record_keys.get(b.get_instance_id(), 0)


# --- Player view ---------------------------------------------------------------------

## Player view: hide this unit? (enemy and out of the player's sight)
func hides_unit(u: Unit) -> bool:
	return enabled and u.tribe_id != player_tribe and not _cell_visible(player_tribe, u.position)


## Player view: is the point in the player's sight?
func player_sees(pos: Vector3) -> bool:
	return not enabled or _cell_visible(player_tribe, pos)


## Player view: show this building? Own always; an enemy one once remembered, a wreck
## only while in sight (its ghost takes over otherwise).
func player_shows_building(b: Building) -> bool:
	if not enabled or b.tribe_id == player_tribe:
		return true
	if b._destroyed:
		return _cell_visible(player_tribe, b.center_world())
	return knows_building(player_tribe, b)


func _compose_player_overlay() -> void:
	if player_overlay == null or player_tribe >= _exp_img.size():
		return
	player_overlay.fill(Color(0, 0, 0, DARK_UNEXPLORED))
	player_overlay.blit_rect_mask(_overlay_explored, _exp_img[player_tribe], _full_rect,
		Vector2i.ZERO)
	player_overlay.blit_rect_mask(_overlay_clear, _vis_img[player_tribe], _full_rect,
		Vector2i.ZERO)


# --- Save game -----------------------------------------------------------------------

## Explored grids and memories; `building_index` maps live buildings to save indices
## (GameSnapshot). Ghost records keep only their data.
func save_state(building_index: Dictionary) -> Dictionary:
	var explored: Array = []
	var memory: Array = []
	for i in range(_exp_img.size()):
		explored.append(_exp_img[i].get_data())
		var recs: Array = []
		var keys: Array = _memory[i].keys()
		keys.sort()
		for key in keys:
			var rec: Dictionary = _memory[i][key]
			var b = rec["b"]
			var index: int = -1
			if not is_ghost(rec) and building_index.has(b):
				index = int(building_index[b])
			recs.append({"key": int(key), "b": index, "pos": rec["pos"],
				"tribe": int(rec["tribe"]), "attackable": bool(rec["attackable"]),
				"site": bool(rec["site"])})
		memory.append(recs)
	var eyes: Array = []
	for eye: Dictionary in _eyes:
		eyes.append(eye.duplicate())
	return {"grid": grid_w, "explored": explored, "memory": memory, "next_key": _next_key,
		"due": _due.duplicate(), "eyes": eyes}


## Restores save_state() after the buildings are back (`buildings` in save order). The
## current sight is recomputed, the memories are taken as saved.
func load_state(data: Dictionary, buildings: Array) -> void:
	if not enabled or int(data.get("grid", -1)) != grid_w:
		return
	var explored: Array = data.get("explored", [])
	for i in range(mini(explored.size(), _exp_img.size())):
		var bytes: PackedByteArray = explored[i]
		if bytes.size() == grid_w * grid_w * 2:
			_exp_img[i] = Image.create_from_data(grid_w, grid_w, false, Image.FORMAT_LA8, bytes)
	_record_keys.clear()
	var memory: Array = data.get("memory", [])
	for i in range(mini(memory.size(), _memory.size())):
		_memory[i].clear()
		for r in memory[i]:
			var key: int = int(r.get("key", 0))
			var index: int = int(r.get("b", -1))
			var b: Building = null
			if index >= 0 and index < buildings.size():
				b = buildings[index] as Building
			if b != null:
				_record_keys[b.get_instance_id()] = key
			_memory[i][key] = {"b": b, "pos": r.get("pos", Vector3.ZERO),
				"tribe": int(r.get("tribe", -1)), "attackable": bool(r.get("attackable", true)),
				"site": bool(r.get("site", false))}
	_next_key = int(data.get("next_key", _next_key))
	var due: PackedFloat32Array = data.get("due", PackedFloat32Array())
	if due.size() == _due.size():
		_due = due.duplicate()
	_eyes.clear()
	for e in data.get("eyes", []):
		var eye: Dictionary = e
		_eyes.append({"tribe": int(eye.get("tribe", -1)), "cx": int(eye.get("cx", 0)),
			"cz": int(eye.get("cz", 0)), "steps": int(eye.get("steps", 1)),
			"left": float(eye.get("left", 0.0))})
	for i in range(_tribes.size()):
		if not _tribes[i].eliminated:
			_stamp(i, false)
	_compose_player_overlay()
	version += 1
	player_view_changed.emit()


## Fingerprint lines (GameSnapshot.fingerprint): explored cells and memories per tribe.
static func fingerprint_lines(data: Dictionary) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	var explored: Array = data.get("explored", [])
	var memory: Array = data.get("memory", [])
	for i in range(explored.size()):
		var bytes: PackedByteArray = explored[i]
		var items: PackedStringArray = PackedStringArray()
		if i < memory.size():
			for r in memory[i]:
				var p: Vector3 = r.get("pos", Vector3.ZERO)
				items.append("%d:%d:%d:%.1f,%.1f" % [int(r.get("b", -1)), int(r.get("tribe", -1)),
					int(r.get("attackable", true)), p.x, p.z])
		items.sort()
		lines.append("fog %d explored %d memory %s" % [i, bytes.count(255),
			",".join(items)])
	var eyes: PackedStringArray = PackedStringArray()
	for e in data.get("eyes", []):
		eyes.append("%d:%d:%d:%d:%.2f" % [int(e.get("tribe", -1)), int(e.get("cx", 0)),
			int(e.get("cz", 0)), int(e.get("steps", 1)), float(e.get("left", 0.0))])
	lines.append("fog eyes %s" % ",".join(eyes))
	return lines
