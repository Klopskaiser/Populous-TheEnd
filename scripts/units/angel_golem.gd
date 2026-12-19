class_name AngelGolem extends Golem

## Engelsgolemin (Zauber 17, Nutzervorgabe 2026-12-19): die vierte Golemin — der Ballettgolem aus der
## Figuren-Werkstatt (models/units/golem_angel.glb: Albino-Haut, rosa Anzug, Ballettschuhe an Fuessen, Haenden
## und als Kopf). Stufe 1 der Einfuehrung, "noch keine neuen Mechaniken": sie IST eine normale Golemin (Stufen,
## Kills, Wachstum, Lebenszeit, Ritualkammer, Unterhalt, Angriffe kommen unveraendert von dort) mit drei
## Unterschieden:
##
##  * sie beginnt mit Balance.ANGEL_GOLEM_START_HEIGHT (6 m): ihr Groessenfaktor ist der der Golemin mal
##    6 / GOLEM_HEIGHT, gedeckelt bei GOLEM_MAX_HEIGHT. Alles, was an der Groesse haengt, ist damit das einer
##    6 m grossen Golemin;
##  * was an der STUFE haengt (Schaden, Dauerheilung, Flaechen, Zielzahl, Trampeln, Startleben), bekommt den
##    Weg der Golemin von 4,73 auf 6 m als Startbonus: start_levels() = 1,31 Stufen;
##  * Lauftempo und Haltungswechsel sind Balance.ANGEL_GOLEM_MOVE_SPEEDUP (20 %) schneller.
##
## Kein Overdrive (der gehoert der normalen Golemin). unit_kind() bleibt "golem". Die gemerkten Vorschlaege
## fuer ihre eigene Mechanik (Wachstum nur durch Opfer, 200 m, 1000 Mana ...) stehen in Balance
## (ANGEL_GOLEM_*) und docs/game_spec.md §4 "Engelsgolemin".

## Ground one loop of the walk clip covers in the 4-m model (golem_fein_export.mjs prints it, ballet golem
## 2026-12-19): 2,697 m.
const WALK_CLIP_STRIDE: float = 2.697
## The same for one loop of crab_walk: 1,044 m.
const CRAB_CLIP_STRIDE_ANGEL: float = 1.044


func _init() -> void:
	super._init()
	# The health limit the golem would have gathered on her way to 6 m (5 per kill).
	max_health = Balance.GOLEM_HP + Balance.GOLEM_MAX_HP_PER_KILL * start_kills()
	health = max_health
	speed = current_speed()
	_shown_size = size_factor()   # summoned at 6 m — no growing from the golem's size


func display_name() -> String:
	return "Engelsgolemin"


# --- The 6-m start -------------------------------------------------------------------

## Her size over the golem's at the same level and growth step: 6 m / 4,725 m.
static func start_scale() -> float:
	return Balance.ANGEL_GOLEM_START_HEIGHT / Balance.GOLEM_HEIGHT


## How many of the golem's levels (1,2 each) lie between the golem's start and hers: 1,31.
static func start_levels() -> float:
	return log(start_scale()) / log(1.0 + Balance.GOLEM_LEVEL_GROWTH)


## Kills the golem would have made on her way to 6 m (between level 1 and 2: 5 + 0,31 x 6, rounded: 7).
static func start_kills() -> int:
	var whole: int = int(floor(start_levels()))
	var part: float = start_levels() - float(whole)
	var next: int = Balance.GOLEM_LEVEL_KILLS[mini(whole, Balance.GOLEM_LEVEL_KILLS.size() - 1)]
	return roundi(float(Golem.kills_for_level(whole)) + part * float(next))


## Her level counted as the golem's: her level plus the start bonus.
func effective_level() -> float:
	return float(level) + start_levels()


func size_factor() -> float:
	return minf(super.size_factor() * start_scale(), max_size_factor())


## The golem overdrive is the normal golem's alone (user spec 2026-12-10).
func overdrive_capable() -> bool:
	return false


## A 6-m golem has passed level 1: she tramples (and walks through units) from the start.
func tramples() -> bool:
	return effective_level() >= float(Balance.GOLEM_TRAMPLE_STAGE) - 0.0001


func level_damage_bonus(category: StringName) -> int:
	return roundi(float(Balance.GOLEM_LEVEL_DAMAGE.get(category, 0)) * effective_level())


func regen_per_second() -> float:
	return super.regen_per_second() + Balance.GOLEM_LEVEL_REGEN * start_levels()


## The target table one level further (the start bonus, rounded down: a 6-m golem has level 1's).
func max_targets() -> int:
	return max_targets_for(level + int(floor(start_levels())), growth_steps)


## The levels' slow area growth (1,1 a level) with the start bonus.
func _base_reach_factor() -> float:
	return super._base_reach_factor() * pow(1.0 + Balance.GOLEM_LEVEL_REACH_GROWTH, start_levels())


func _base_slam_scale() -> float:
	return super._base_slam_scale() * pow(1.0 + Balance.GOLEM_LEVEL_REACH_GROWTH, start_levels())


# --- +20 % movement ------------------------------------------------------------------

func current_speed() -> float:
	return super.current_speed() * (1.0 + Balance.ANGEL_GOLEM_MOVE_SPEEDUP)


## Stance changes (crouch, crab stand, sitting down and getting up) 20 % faster: 1 / 1,2 of the time.
func stance_switch_time() -> float:
	return super.stance_switch_time() / (1.0 + Balance.ANGEL_GOLEM_MOVE_SPEEDUP)


func sit_switch_time() -> float:
	return super.sit_switch_time() / (1.0 + Balance.ANGEL_GOLEM_MOVE_SPEEDUP)


func crab_switch_time() -> float:
	return super.crab_switch_time() / (1.0 + Balance.ANGEL_GOLEM_MOVE_SPEEDUP)


# --- Build ---------------------------------------------------------------------------

func model_file() -> String:
	return "models/units/golem_angel.glb"


func walk_clip_speed() -> float:
	return WALK_CLIP_STRIDE * MODEL_SCALE_Y


func crab_stride() -> float:
	return CRAB_CLIP_STRIDE_ANGEL


func rise_depth() -> float:
	return height_m() + 0.2
