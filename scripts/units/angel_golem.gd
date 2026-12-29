class_name AngelGolem extends Golem

## Engelsgolemin (Zauber 17, Nutzervorgabe 2026-12-19, eigene Stufen seit 2026-12-21): die vierte Golemin —
## der Ballettgolem aus der Figuren-Werkstatt (models/units/golem_angel.glb: Albino-Haut, rosa Anzug,
## Ballettschuhe an Fuessen, Haenden und als Kopf).
##
## Sie waechst NUR durch Opfer in den Ritualkammern ihres Stammes (credit_sacrifice, verteilt von
## RitualChamber.angel_for), nicht durch Kills. Ihre Stufe steht in `growth_steps` (0 .. panel_max_stage(), 31),
## `level` bleibt 0 (der Spielstand nimmt die Stufe mit den Feldern der Golemin mit; dazu `sacrifices`).
## Seit 2026-12-21 (Nutzer) je Stufe +2 Ziele und +3 Schaden (Trommeln +4) bis 70 / 100 / 110 / 70, die
## Schlagflaechen in jeder Groesse x 0,85 im Radius gegen die gleich grosse Golemin. Alle Werte: Balance ANGEL_GOLEM_*.
##
## In JEDER Groesse ANGEL_GOLEM_MOVE_SPEEDUP schneller als die gleich grosse Golemin: Lauftempo und Drehrate
## x 1,2, Haltungswechsel, Hinsetzen/Aufstehen und Krebsgang x 0,8 der Zeit (die Zeiten der Golemin sind ab
## GOLEM_TEMPO_MAX_HEIGHT gedeckelt, die 20 % gelten also auch bei 140 m). Kein Overdrive.
## Seit 2026-12-29 (Nutzer) springt sie auch 20 % schneller, wechselt die Haltung ohne die 3 s Mindestzeit und
## richtet sich aus der gebueckten Haltung auf, um wieder zu springen.
## unit_kind() bleibt "golem".

## Ground one loop of the walk clip covers in the 4-m model (golem_fein_export.mjs prints it, ballet golem
## 2026-12-19): 2,697 m.
const WALK_CLIP_STRIDE: float = 2.697
## The same for one loop of crab_walk: 1,044 m.
const CRAB_CLIP_STRIDE_ANGEL: float = 1.044

## Sacrifices credited to her so far (her stage follows from them).
var sacrifices: int = 0


func _init() -> void:
	super._init()
	max_health = max_health_cap()
	health = max_health
	speed = current_speed()
	_shown_size = size_factor()   # summoned at 6 m — no growing from the golem's size


func display_name() -> String:
	return "Engelsgolemin"


# --- Stages ---------------------------------------------------------------------------

## Her stage (0 at the summoning).
func panel_stage() -> int:
	return growth_steps


## The last stage: 140 m.
func panel_max_stage() -> int:
	return AngelGolem.max_stages()


## Stages from ANGEL_GOLEM_START_HEIGHT to ANGEL_GOLEM_MAX_HEIGHT: the fast ones to 60 m (17), then
## one per ANGEL_GOLEM_LATE_GROWTH_M to 80 m (2) and one per ANGEL_GOLEM_SLOW_GROWTH_M (12) — 31.
static func max_stages() -> int:
	return slow_from_stage() + int(ceil((Balance.ANGEL_GOLEM_MAX_HEIGHT - Balance.ANGEL_GOLEM_SLOW_GROWTH_HEIGHT)
		/ Balance.ANGEL_GOLEM_SLOW_GROWTH_M - 0.000001))


## The stage that reaches ANGEL_GOLEM_SLOW_GROWTH_HEIGHT (19: 80 m); from there 5 m a stage.
static func slow_from_stage() -> int:
	return fast_stages() + int(ceil((Balance.ANGEL_GOLEM_SLOW_GROWTH_HEIGHT - Balance.ANGEL_GOLEM_FAST_GROWTH_HEIGHT)
		/ Balance.ANGEL_GOLEM_LATE_GROWTH_M - 0.000001))


## The stage at which the 15-% growth reaches ANGEL_GOLEM_FAST_GROWTH_HEIGHT (17: 6 x 1,15^17 would be
## 64,6 m, it stops at 60).
static func fast_stages() -> int:
	return int(ceil(log(Balance.ANGEL_GOLEM_FAST_GROWTH_HEIGHT / Balance.ANGEL_GOLEM_START_HEIGHT)
		/ log(1.0 + Balance.ANGEL_GOLEM_STAGE_GROWTH) - 0.000001))


## Body height at stage `s`: 6 m x 1,15^s up to 60 m, then +10 m a stage up to 80 m and
## +5 m up to 140 m (user spec 2026-12-22).
static func height_for_stage(s: int) -> float:
	var fast: int = fast_stages()
	if s <= fast:
		return minf(Balance.ANGEL_GOLEM_START_HEIGHT * pow(1.0 + Balance.ANGEL_GOLEM_STAGE_GROWTH, float(s)),
			Balance.ANGEL_GOLEM_FAST_GROWTH_HEIGHT)
	var slow: int = slow_from_stage()
	if s <= slow:
		return minf(Balance.ANGEL_GOLEM_FAST_GROWTH_HEIGHT + Balance.ANGEL_GOLEM_LATE_GROWTH_M * float(s - fast),
			Balance.ANGEL_GOLEM_SLOW_GROWTH_HEIGHT)
	return minf(Balance.ANGEL_GOLEM_SLOW_GROWTH_HEIGHT + Balance.ANGEL_GOLEM_SLOW_GROWTH_M * float(s - slow),
		Balance.ANGEL_GOLEM_MAX_HEIGHT)


## Sacrifices stage `s` costs by itself: 10, 11, 12 ...
static func sacrifices_for_stage(s: int) -> int:
	return Balance.ANGEL_GOLEM_SACRIFICES_FIRST + Balance.ANGEL_GOLEM_SACRIFICES_RISE * (s - 1)


## Sacrifices the first `s` stages cost together (31 stages: 775).
static func sacrifices_for_stages(s: int) -> int:
	var total: int = 0
	for i in range(1, s + 1):
		total += sacrifices_for_stage(i)
	return total


## The stage `p_sacrifices` sacrifices are worth.
static func stage_for_sacrifices(p_sacrifices: int) -> int:
	var s: int = 0
	while s < max_stages() and p_sacrifices >= sacrifices_for_stages(s + 1):
		s += 1
	return s


## Body radius of the largest angel golem there can be (the catapult's query).
static func max_body_radius() -> float:
	return Balance.GOLEM_BODY_HALF_WIDTH * Balance.ANGEL_GOLEM_MAX_HEIGHT / Balance.GOLEM_HEIGHT


func size_factor() -> float:
	return height_for_stage(growth_steps) / Balance.GOLEM_HEIGHT


## A sacrifice in one of her tribe's ritual chambers (RitualChamber.angel_for picks her): heals
## ANGEL_GOLEM_SACRIFICE_HEAL at once, buys ANGEL_GOLEM_SACRIFICE_LIFE and counts toward the next stage;
## every stage reached raises the health limit and heals ANGEL_GOLEM_STAGE_HEAL more.
func credit_sacrifice() -> void:
	if state == State.DEAD or doomed:
		return
	sacrifices += 1
	life_left += Balance.ANGEL_GOLEM_SACRIFICE_LIFE
	var target: int = stage_for_sacrifices(sacrifices)
	var ups: int = maxi(target - growth_steps, 0)
	if ups > 0:
		growth_steps = target
		max_health = max_health_cap()
		_apply_speed()
		_sync_soa_flags()
		_queue_stretch()
	health = mini(health + Balance.ANGEL_GOLEM_SACRIFICE_HEAL + Balance.ANGEL_GOLEM_STAGE_HEAL * ups, max_health)


## Kills only count (user spec 2026-12-29): no healing, no lifetime, no growth — all that comes from the
## sacrifices alone.
func _credit_kill(_victim_hp: int = -1) -> void:
	kills += 1


func status_text() -> String:
	var at: int = panel_stage()
	var next: String = ""
	if at < panel_max_stage():
		next = "   noch %d Opfer bis Stufe %d" % [sacrifices_for_stages(at + 1) - sacrifices, at + 1]
	var extra: String = "Lebenszeit: %d s   Opfer: %d" % [int(ceil(maxf(life_left, 0.0))), sacrifices]
	return status_lines("Engelsgolemin   Stufe %d/%d%s" % [at, panel_max_stage(), next], extra)


# --- Values by stage and height ---------------------------------------------------------

func max_health_cap() -> int:
	return Balance.ANGEL_GOLEM_HP + Balance.ANGEL_GOLEM_STAGE_HP * growth_steps


func regen_per_second() -> float:
	return Balance.ANGEL_GOLEM_BASE_REGEN + Balance.ANGEL_GOLEM_STAGE_REGEN * float(growth_steps)


## The starting golem's target count plus ANGEL_GOLEM_STAGE_TARGETS a stage (5 ... 67).
func max_targets() -> int:
	return Golem.max_targets_for(0, 0) + Balance.ANGEL_GOLEM_STAGE_TARGETS * growth_steps


# --- Damage by stage (user spec 2026-12-21) -------------------------------------------------

## No level bonuses: her stages bring their own (damage_value).
func level_damage_bonus(_category: StringName) -> int:
	return 0


## What attacks of `category` gain over the starting golem's at most: up to ANGEL_GOLEM_MAX_DAMAGE
## (slam 45, kick 55, drum 68, swat 45).
static func damage_room(category: StringName) -> int:
	if not Balance.ANGEL_GOLEM_MAX_DAMAGE.has(category):
		return 0
	var row: Dictionary = Golem.stand_attack(category)
	return maxi(int(Balance.ANGEL_GOLEM_MAX_DAMAGE[category]) - int(row.get("damage", 0.0)), 0)


## The gain of `stages` stages for attacks of `category`, capped by damage_room.
static func stage_damage_for(category: StringName, stages: int) -> int:
	return mini(int(Balance.ANGEL_GOLEM_STAGE_DAMAGE.get(category, 0)) * stages, damage_room(category))


## Standing: the table's damage (the starting golem's) plus her stages' gain. Trampling from the height.
func damage_value(row: Dictionary) -> float:
	var category: StringName = row["category"]
	if category == CATEGORY_TRAMPLE:
		return super.damage_value(row)
	return float(row["damage"]) + float(stage_damage_for(category, growth_steps))


## Stages that began at GOLEM_SIT_MIN_HEIGHT (30 m) or more (like the demon golem's sit_steps): stage 12
## (27,9 -> 32,1 m) does not count, stage 13 does.
func sit_steps() -> int:
	var n: int = 0
	for k in range(1, growth_steps + 1):
		if height_for_stage(k - 1) >= Balance.GOLEM_SIT_MIN_HEIGHT - 0.0001:
			n += 1
	return n


## Seated: the 30-m table plus the gain of the stages begun at 30 m or more, never more than the standing cap
## leaves room for.
func sit_damage_growth(category: StringName) -> float:
	if category == CATEGORY_TRAMPLE:
		return 0.0
	return float(stage_damage_for(category, sit_steps()))


## Her lifetime never stops running out (user spec 2026-12-21).
func has_lifetime() -> bool:
	return true


## Never "full-grown": the golem's full-size bonuses (health, healing, damage) are not hers.
func is_full_size() -> bool:
	return false


func is_hardened() -> bool:
	return height_m() >= Balance.ANGEL_GOLEM_HARDENED_HEIGHT - 0.0001


## The golem's giant package (levelling, straight lines, trampling buildings and vehicles) from 30 m.
func is_giant() -> bool:
	return height_m() >= Balance.ANGEL_GOLEM_GIANT_HEIGHT - 0.0001


## Summoned at 6 m, past the golem's level-1 size: she tramples (and walks through units) from the start.
func tramples() -> bool:
	return true


## Airships from the height the golem has at level GOLEM_FINAL_BONUS_LEVEL (14,1 m).
func can_strike_air() -> bool:
	return height_m() >= Balance.GOLEM_HEIGHT * Golem.size_factor_for(Balance.GOLEM_FINAL_BONUS_LEVEL) - 0.0001


## The golem overdrive is the normal golem's alone (user spec 2026-12-10).
func overdrive_capable() -> bool:
	return false


# --- Strike areas: ANGEL_GOLEM_AREA_FACTOR of the golem's of the same height (user spec 2026-12-21) ---

## Radius and width of the strike areas: the same-sized golem's x 0,85 — below 30 m the golem's curve over the
## height (golemin_reach_for_size), from 30 m with the body like every golem's (Golem.body_scaled).
func reach_factor() -> float:
	return super.reach_factor() * Balance.ANGEL_GOLEM_AREA_FACTOR


func slam_scale() -> float:
	return super.slam_scale() * Balance.ANGEL_GOLEM_AREA_FACTOR


## Seated areas: x 0,85 on the golem's own factor (the trample circle and the jump's stay at the body).
func sit_area_factor(key: StringName) -> float:
	return super.sit_area_factor(key) * Balance.ANGEL_GOLEM_AREA_FACTOR


func _base_reach_factor() -> float:
	return AngelGolem.golemin_reach_for_size(size_factor())


func _base_slam_scale() -> float:
	return AngelGolem.golemin_slam_for_size(size_factor())


## The normal golem's reach_factor (lane width) at size `s` below 30 m, continuous over the height: up to
## its level 7 (16,9 m) 1,1 for every 1,2 of size (exactly its levels), beyond with its growth steps
## (growth_area_factor) — at the golem's own heights the same values.
static func golemin_reach_for_size(s: float) -> float:
	var s7: float = Golem.size_factor_for(Balance.GOLEM_MAX_LEVEL)
	if s <= s7:
		return pow(s, log(1.0 + Balance.GOLEM_LEVEL_REACH_GROWTH) / log(1.0 + Balance.GOLEM_LEVEL_GROWTH))
	return Golem.reach_factor_for(Balance.GOLEM_MAX_LEVEL) * pow(s / s7, Balance.GOLEM_GROWTH_AREA_EXPONENT)


## The same for the slam's circle (Golem._base_slam_scale): beyond level 7 an even growth per growth step
## toward GOLEM_SLAM_RADIUS_AT_MAX, the steps counted continuously from the size.
static func golemin_slam_for_size(s: float) -> float:
	var s7: float = Golem.size_factor_for(Balance.GOLEM_MAX_LEVEL)
	if s <= s7:
		return golemin_reach_for_size(s)
	var base: float = Golem.reach_factor_for(Balance.GOLEM_MAX_LEVEL)
	var steps: float = float(Golem.max_growth_steps())
	var g: float = log(s / s7) / log(1.0 + Balance.GOLEM_GROWTH_SIZE)
	var at_max: float = Balance.GOLEM_SLAM_RADIUS_AT_MAX / SLAM_RADIUS
	return base * pow(at_max / base, g / steps)


func mana_upkeep_share() -> float:
	return Balance.ANGEL_GOLEM_MANA_UPKEEP_SHARE


func mana_upkeep_flat() -> float:
	return Balance.ANGEL_GOLEM_MANA_UPKEEP_FLAT


# --- 20 % faster at every size ------------------------------------------------------------

func current_speed() -> float:
	return Golem.speed_for_size(size_factor()) * (1.0 + Balance.ANGEL_GOLEM_MOVE_SPEEDUP)


func turn_rate() -> float:
	return super.turn_rate() * (1.0 + Balance.ANGEL_GOLEM_MOVE_SPEEDUP)


## Stance changes (crouch, crab stand, sitting down and getting up) take 80 % of the time.
func stance_switch_time() -> float:
	return super.stance_switch_time() * (1.0 - Balance.ANGEL_GOLEM_MOVE_SPEEDUP)


func sit_switch_time() -> float:
	return super.sit_switch_time() * (1.0 - Balance.ANGEL_GOLEM_MOVE_SPEEDUP)


func crab_switch_time() -> float:
	return super.crab_switch_time() * (1.0 - Balance.ANGEL_GOLEM_MOVE_SPEEDUP)


# --- The jump (user spec 2026-12-29) --------------------------------------------------------
# Her quick crouch made the jump — the other way down — a poor bargain; she hardly ever jumped.

## The jump comes faster than the same-sized golem's (its clip with it, attack_speed); everything
## else at the golem's rhythm.
func cooldown_for(kind: StringName) -> float:
	var t: float = super.cooldown_for(kind)
	return t * Balance.ANGEL_GOLEM_STOMP_COOLDOWN_FACTOR if kind == ATTACK_STOMP else t


## No waiting time between two stance changes (GOLEM_STANCE_MIN_TIME): the cost of the switch in the
## attack choice alone keeps her from rocking up and down.
func stance_settled() -> bool:
	return true


## She gets up from the crouch to jump again when that is her best plan.
func rises_to_stomp() -> bool:
	return true


# --- Build ---------------------------------------------------------------------------

func model_file() -> String:
	return "models/units/golem_angel.glb"


func walk_clip_speed() -> float:
	return WALK_CLIP_STRIDE * MODEL_SCALE_Y


func crab_stride() -> float:
	return CRAB_CLIP_STRIDE_ANGEL


func rise_depth() -> float:
	return height_m() + 0.2
