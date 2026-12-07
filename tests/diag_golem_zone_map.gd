extends SceneTree

## TREFFERZONEN DER GOLEMIN IN DER DRAUFSICHT (Diagnose 2026-12-06, kein Test der Suite)
##
## Eine normale Golemin auf einer bestimmten Hoehe (Standard 31,3 m, die erste Sitzgroesse, ueber Kills gewachsen
## wie im Spiel), stehend und sitzend, Blick nach +z. Schreibt eine JSON-Datei mit:
##   - den Umrissen aller Angriffszonen, wie die Debugansicht (Taste G) sie zeichnet (Golem.stand_zone_outlines,
##     GolemSitCombat.zone_outlines), je Angriff mit Schaden, Zieldeckel, Abklingzeit, Ausholzeit und Flaeche;
##   - Zielkreis, Nahkampfring, Trampelradius, Sitzflaeche;
##   - dem Umriss des Modells in derselben Pose (idle bzw. sit_idle, Bild 0), aus den Knochen des Skeletts im
##     Spiel gerechnet (Haut ueber die Skin-Bindungen) und auf 0,1-m-Zellen gerastert;
##   - je Tritt (stehend kick/kick_l, sitzend sit_kick_r/_l) das tretende Bein (Ober-, Unterschenkel, Fuss, Zehen
##     samt Schuh, nach dem staerksten Knochen je Punkt) beim Treffer und alles, was es ueber den Clip alle 0,05 s
##     ueberstreicht, mit Ausdehnung (kick_fit) - passt die Schneise zum Modell?
## Koordinaten in Metern relativ zu ihrem Standpunkt (sitzend: Mitte der Sitzflaeche): x nach rechts, y nach vorn.
## Die Seite rechts/links ist die der Figur (die Debugansicht zeigt sie von oben, Blick nach oben).
##
## Aufruf (headless genuegt):
##   godot --headless -s res://tests/diag_golem_zone_map.gd -- <ausgabe.json> [hoehe_m] [golem|demon|genesis]
## (drittes Argument seit 2026-12-07: ein anderer Golem; Daemon waechst ueber Kills, Genesis ueber Holz)
## Darstellung: python tools/golem_zonen/zonen_html.py <ausgabe.json> <ausgabe.html>

const GOLEM_SCENE: PackedScene = preload("res://scenes/units/golem.tscn")
const TICK: float = 0.1
const CELL: float = 0.1

const NAMES: Dictionary = {
	&"sit_stomp_l": "Fuß-Stampfer links", &"sit_stomp_r": "Fuß-Stampfer rechts",
	&"sit_kick_l": "Bein strecken links", &"sit_kick_r": "Bein strecken rechts",
	&"sit_wipe_l": "Arm-Wischer links", &"sit_wipe_r": "Arm-Wischer rechts",
	&"sit_hand_slam_l": "Handschlag seitlich links", &"sit_hand_slam_r": "Handschlag seitlich rechts",
	&"sit_hop": "Po-Klatscher", &"sit_clap": "Handstampfer hinten", &"sit_double_stomp": "Doppelstampfer",
	&"kick": "Tritt rechts", &"kick_l": "Tritt links", &"slam": "Handschlag (gebückt)",
	&"drum": "Trommeln (gebückt)", &"stomp": "Sprung", &"swat": "Luftschlag (Luftschiffe)",
}


var _done: bool = false


## The work runs in the first frame: during _initialize the root is not in the tree yet, and the golem builds her
## model only in _ready.
func _process(_delta: float) -> bool:
	if not _done:
		_done = true
		_run()
	return true


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_path: String = args[0] if args.size() > 0 else "user://golem_zone_map.json"
	var height: float = float(args[1]) if args.size() > 1 and args[1].is_valid_float() else Balance.GOLEM_SURVIVAL_HEIGHT
	var w: Dictionary = _world()
	var kind: String = args[2] if args.size() > 2 else "golem"
	var scene: PackedScene = GOLEM_SCENE
	if kind == "demon":
		scene = load("res://scenes/units/demon_golem.tscn")
	elif kind == "genesis":
		scene = load("res://scenes/units/genesis_golem.tscn")
	var g: Golem = w.um.spawn_unit(scene, 0, Vector3(64, 5, 64)) as Golem
	g.facing = Vector3(0, 0, 1)
	g.snap_heading()
	if g is GenesisGolem:
		while g.height_m() < height - 0.05:
			(g as GenesisGolem).grow_by_wood(5.0)
	else:
		while g.height_m() < height - 0.05 and g.kills < 5000:
			g._credit_kill()
	g._stretch_queued = false
	g.health = g.max_health
	g.tick(TICK)
	var data: Dictionary = {"height_m": g.height_m(), "level": g.level, "max_targets": g.max_targets(),
		"model": g.model_file(), "model_scale": g.model_scale().x, "body_width_scale": g.body_width_scale(),
		"body_footprint_scale": g.body_footprint_scale()}
	data["stand"] = _stand(g)
	g.sit_down()
	var n: int = 0
	while not (g.is_sitting() and not g.is_switching_stance()) and n < 400:
		_tick(w)
		n += 1
	g.set_sit_stationary(true)
	data["sit"] = _sit(g)
	var f: FileAccess = FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data, " "))
	f.close()
	print("Zonenkarte %.1f m (Stufe %d) -> %s" % [g.height_m(), g.level, ProjectSettings.globalize_path(out_path)])


func _stand(g: Golem) -> Dictionary:
	var frame: Array[Vector3] = g._heading_frame()
	var forward: Vector3 = frame[0]
	var right: Vector3 = frame[1]
	var zones: Array = []
	var ext: Vector2 = g._kick_extent()
	var half: float = Golem.KICK_HALF_WIDTH * g.reach_factor() + Balance.GOLEM_KICK_LANE_SLACK
	for side in [1.0, -1.0]:
		var mid: float = side * g.kick_leg_offset()
		var lane: PackedVector2Array = PackedVector2Array()
		for c in [Vector2(-half, -ext.y), Vector2(-half, ext.x), Vector2(half, ext.x), Vector2(half, -ext.y)]:
			lane.append(Vector2(mid + c.x, c.y))
		zones.append(_zone(&"kick" if side > 0.0 else &"kick_l", "legs", lane, g.attack_damage(Golem.ATTACK_KICK),
			g.max_targets_of(Golem.ATTACK_KICK), g.cooldown_for(Golem.ATTACK_KICK), g.current_windup(Golem.ATTACK_KICK),
			{"vorn_m": ext.x, "hinten_m": ext.y, "breite_m": 2.0 * half, "versatz_m": g.kick_leg_offset()}))
	var hands: Vector2 = Vector2(0.0, Golem.SLAM_FORWARD * g.limb_factor())
	for kind in [Golem.ATTACK_SLAM, Golem.ATTACK_DRUM]:
		zones.append(_zone(kind, "arms", _circle(hands, g.ground_radius(kind)), g.attack_damage(kind),
			g.max_targets_of(kind), g.cooldown_for(kind), g.current_windup(kind),
			{"radius_m": g.ground_radius(kind), "mitte_vorn_m": hands.y}))
	if g.stomp_enabled:
		zones.append(_zone(Golem.ATTACK_STOMP, "big", _circle(Vector2.ZERO, g.stomp_radius()),
			g.attack_damage(Golem.ATTACK_STOMP), g.max_targets_of(Golem.ATTACK_STOMP),
			g.cooldown_for(Golem.ATTACK_STOMP), g.current_windup(Golem.ATTACK_STOMP), {"radius_m": g.stomp_radius()}))
	if g.can_strike_air():
		zones.append(_zone(Golem.ATTACK_SWAT, "air", _circle(Vector2.ZERO, g.reach(), 64),
			g.attack_damage(Golem.ATTACK_SWAT), g.max_targets_of(Golem.ATTACK_SWAT),
			g.cooldown_for(Golem.ATTACK_SWAT), g.current_windup(Golem.ATTACK_SWAT), {"radius_m": g.reach()}))
	var fits: Array = []
	var kc: Dictionary = Golem.ATTACK_CLIP[Golem.ATTACK_KICK]
	fits.append(_kick_fit(g, &"kick", "right", kc.impact, kc.length, zones[0], g.position, forward, right))
	fits.append(_kick_fit(g, &"kick_l", "left", kc.impact, kc.length, zones[1], g.position, forward, right))
	_pose(g, &"idle")
	return {"zones": zones, "target_radius": g.target_radius(), "melee_ring": g.target_radius() + Unit.MELEE_SLOT_RADIUS,
		"melee_max": g.max_melee_attackers(), "trample_radius": g.trample_radius(), "reach": g.reach(),
		"aggro_radius": g.aggro_radius(), "silhouette": _silhouette(g, g.position, forward, right), "kick_fit": fits}


func _sit(g: Golem) -> Dictionary:
	var c: GolemSitCombat = g.sit_combat if g.sit_combat != null else GolemSitCombat.new(g)
	var forward: Vector3 = c.forward()
	var right: Vector3 = -c.left()
	var zones: Array = []
	for z in c.zone_outlines():
		var kind: StringName = z[0]
		var pts: PackedVector2Array = PackedVector2Array()
		for p in z[1]:
			pts.append(_local(Vector3(p.x, 0.0, p.y), g.position, forward, right))
		zones.append(_zone(kind, GolemSitCombat.debug_group(kind), pts, c.damage(kind), c.max_targets(kind),
			c.cooldown_of(kind), c.windup_of(kind), {"flaeche_m": c.area_of(kind)}))
	var seat: Array = []
	for k in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)]:
		seat.append([g._seat_half.x * k.x, g._seat_half.y * k.y])
	var fits: Array = []
	for z in zones:
		if z.kind == "sit_kick_r" or z.kind == "sit_kick_l":
			var clip: StringName = StringName(z.kind)
			fits.append(_kick_fit(g, clip, "right" if z.kind == "sit_kick_r" else "left",
				GolemSitAnim.SIT_CLIP_IMPACT[clip], GolemSitAnim.SIT_CLIP_LENGTH[clip], z, g.position, forward, right))
	_pose(g, &"sit_idle")
	return {"kick_fit": fits, "zones": zones, "target_radius": g.target_radius(), "melee_ring": g.target_radius() + Unit.MELEE_SLOT_RADIUS,
		"melee_max": g.max_melee_attackers(), "seat": seat, "reach": g.sit_reach_radius(),
		"feet": [_local(c.feet_point(), g.position, forward, right).x, _local(c.feet_point(), g.position, forward, right).y],
		"silhouette": _silhouette(g, g.position, forward, right)}


func _zone(kind: StringName, group: String, pts: PackedVector2Array, damage: int, targets: int, cooldown: float,
		windup: float, extra: Dictionary) -> Dictionary:
	var poly: Array = []
	for p in pts:
		poly.append([snappedf(p.x, 0.01), snappedf(p.y, 0.01)])
	var d: Dictionary = {"kind": String(kind), "name": NAMES.get(kind, String(kind)), "group": group, "poly": poly,
		"damage": damage, "targets": targets, "cooldown": snappedf(cooldown, 0.01), "windup": snappedf(windup, 0.01)}
	for k in extra:
		d[k] = snappedf(float(extra[k]), 0.01)
	return d


## World point -> her frame: x to her right, y ahead.
static func _local(p: Vector3, origin: Vector3, forward: Vector3, right: Vector3) -> Vector2:
	var d: Vector3 = p - origin
	return Vector2(d.x * right.x + d.z * right.z, d.x * forward.x + d.z * forward.z)


static func _circle(c: Vector2, r: float, n: int = 48) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(n):
		var a: float = TAU * float(i) / float(n)
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts


## Puts her model into `clip` at `t` seconds (the sit's AnimationTree is switched off, so the player's pose shows).
func _pose(g: Golem, clip: StringName, t: float = 0.0) -> bool:
	var anim: AnimationPlayer = g._anim
	if anim == null:
		push_warning("no AnimationPlayer - silhouette in the rest pose")
		return false
	g.snap_shown_size()   # the model grows toward her size over time; show it at her size now
	g._tick_visual(0.0)   # (places the model on the seat as the game does)
	if g._sit_anim != null and g._sit_anim.tree != null:
		g._sit_anim.tree.active = false
	var name: StringName = clip
	if not anim.has_animation(name):
		name = &""
		for a in anim.get_animation_list():
			if String(a).ends_with(String(clip)):
				name = a
				break
	if name == &"":
		push_warning("clip %s missing" % clip)
		return false
	anim.play(name)
	anim.seek(t, true)
	anim.pause()
	return true


## The model's skinned triangles projected into her frame and rasterised: rows of [y, [x0, x1], ...] runs.
func _silhouette(g: Golem, origin: Vector3, forward: Vector3, right: Vector3) -> Dictionary:
	var cells: Dictionary = _cells(g, origin, forward, right)
	return {"cell": CELL, "rows": _runs(cells), "area_m2": snappedf(float(cells.size()) * CELL * CELL, 0.1)}


## Raster cells (Vector2i -> true) of her skinned body in her frame; `leg` = "right"/"left": only the triangles of
## that leg (upper leg, lower leg, foot, toes and the shoe on them - by each vertex's strongest bone).
func _cells(g: Golem, origin: Vector3, forward: Vector3, right: Vector3, leg: String = "") -> Dictionary:
	var cells: Dictionary = {}
	var leg_re: RegEx = null
	if leg != "":
		leg_re = RegEx.new()
		leg_re.compile("^%s(UpperLeg|LowerLeg|Foot|Toes)$" % leg)
	for m in g.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var skel: Skeleton3D = mi.get_node_or_null(mi.skeleton) as Skeleton3D
		var skin: Skin = mi.skin
		if skel == null or skin == null:
			continue   # the blob shadow and the like: not her body
		var binds: Array[Transform3D] = []
		var bind_leg: Array[bool] = []
		for b in range(skin.get_bind_count()):
			var bone: int = skin.get_bind_bone(b)
			if bone < 0:
				bone = skel.find_bone(skin.get_bind_name(b))
			binds.append(skel.global_transform * skel.get_bone_global_pose(bone) * skin.get_bind_pose(b))
			bind_leg.append(leg_re != null and leg_re.search(skel.get_bone_name(bone)) != null)
		for s in range(mi.mesh.get_surface_count()):
			var arr: Array = mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES] if arr[Mesh.ARRAY_BONES] != null else PackedInt32Array()
			var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS] if arr[Mesh.ARRAY_WEIGHTS] != null else PackedFloat32Array()
			var per: int = bones.size() / maxi(verts.size(), 1)
			if per == 0:
				continue
			var flat: PackedVector2Array = PackedVector2Array()
			flat.resize(verts.size())
			var is_leg: PackedByteArray = PackedByteArray()
			is_leg.resize(verts.size())
			for v in range(verts.size()):
				var p: Vector3 = Vector3.ZERO
				var best: float = -1.0
				var best_b: int = 0
				for k in range(per):
					var wt: float = weights[v * per + k]
					if wt > 0.0:
						p += (binds[bones[v * per + k]] * verts[v]) * wt
						if wt > best:
							best = wt
							best_b = bones[v * per + k]
				flat[v] = _local(p, origin, forward, right)
				is_leg[v] = 1 if bind_leg[best_b] else 0
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			if idx.is_empty():
				idx.resize(verts.size())
				for i in range(verts.size()):
					idx[i] = i
			for t in range(0, idx.size() - 2, 3):
				if leg_re != null and (is_leg[idx[t]] == 0 or is_leg[idx[t + 1]] == 0 or is_leg[idx[t + 2]] == 0):
					continue
				_raster(cells, flat[idx[t]], flat[idx[t + 1]], flat[idx[t + 2]])
	return cells


static func _runs(cells: Dictionary) -> Array:
	var rows: Dictionary = {}
	for key in cells:
		var iy: int = key.y
		if not rows.has(iy):
			rows[iy] = []
		rows[iy].append(key.x)
	var out: Array = []
	for iy in rows:
		var xs: Array = rows[iy]
		xs.sort()
		var runs: Array = []
		var start: int = xs[0]
		var prev: int = xs[0]
		for x in xs.slice(1):
			if x != prev + 1:
				runs.append([start, prev])
				start = x
			prev = x
		runs.append([start, prev])
		out.append([iy, runs])
	return out


static func _extent(cells: Dictionary) -> Dictionary:
	var lo: Vector2 = Vector2(INF, INF)
	var hi: Vector2 = Vector2(-INF, -INF)
	for key in cells:
		lo = Vector2(minf(lo.x, float(key.x) * CELL), minf(lo.y, float(key.y) * CELL))
		hi = Vector2(maxf(hi.x, float(key.x + 1) * CELL), maxf(hi.y, float(key.y + 1) * CELL))
	return {"x0": snappedf(lo.x, 0.01), "x1": snappedf(hi.x, 0.01), "y0": snappedf(lo.y, 0.01), "y1": snappedf(hi.y, 0.01)}


## How the kicking leg of `clip` lies against the zone `zone`: the whole body at the impact (`impact` seconds),
## the leg at the impact, and everything the leg sweeps over the clip (every 0,05 s).
func _kick_fit(g: Golem, clip: StringName, leg: String, impact: float, length: float, zone: Dictionary,
		origin: Vector3, forward: Vector3, right: Vector3) -> Dictionary:
	var sweep: Dictionary = {}
	var t: float = 0.0
	while t <= length + 0.001:
		if _pose(g, clip, t):
			sweep.merge(_cells(g, origin, forward, right, leg))
		t += 0.05
	_pose(g, clip, impact)
	var body: Dictionary = _cells(g, origin, forward, right)
	var at_impact: Dictionary = _cells(g, origin, forward, right, leg)
	return {"clip": String(clip), "leg": leg, "impact_s": impact, "zone": zone, "cell": CELL,
		"body": _runs(body), "leg_at_impact": _runs(at_impact), "sweep": _runs(sweep),
		"leg_impact_ext": _extent(at_impact), "sweep_ext": _extent(sweep)}


static func _raster(cells: Dictionary, a: Vector2, b: Vector2, c: Vector2) -> void:
	var ar: float = (b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y)
	if absf(ar) < 1e-9:
		return
	var x0: int = floori(minf(a.x, minf(b.x, c.x)) / CELL)
	var x1: int = ceili(maxf(a.x, maxf(b.x, c.x)) / CELL)
	var y0: int = floori(minf(a.y, minf(b.y, c.y)) / CELL)
	var y1: int = ceili(maxf(a.y, maxf(b.y, c.y)) / CELL)
	for ix in range(x0, x1 + 1):
		for iy in range(y0, y1 + 1):
			var p: Vector2 = Vector2((float(ix) + 0.5) * CELL, (float(iy) + 0.5) * CELL)
			var w0: float = ((b.x - p.x) * (c.y - p.y) - (c.x - p.x) * (b.y - p.y)) / ar
			var w1: float = ((c.x - p.x) * (a.y - p.y) - (a.x - p.x) * (c.y - p.y)) / ar
			if w0 >= 0.0 and w1 >= 0.0 and w0 + w1 <= 1.0:
				cells[Vector2i(ix, iy)] = true


func _world() -> Dictionary:
	var td: TerrainData = TerrainData.new(TerrainData.SIZE)
	for i in range(td.heights.size()):
		td.heights[i] = 5.0
	var nav: NavGrid = NavGrid.new(td)
	var t0: Tribe = Tribe.new(0)
	var t1: Tribe = Tribe.new(1)
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [t0, t1] as Array[Tribe], tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	root.add_child(um)   # in the tree, so the golem builds her model (_ready)
	return {"td": td, "nav": nav, "um": um, "bm": bm, "tm": tm, "wpm": wpm}


func _tick(w: Dictionary) -> void:
	w.bm.tick(TICK)
	for u in w.um.units.duplicate():
		if is_instance_valid(u):
			u.tick(TICK)
	w.um.tick(TICK)
