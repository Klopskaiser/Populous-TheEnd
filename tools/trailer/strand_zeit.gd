extends RefCounted

## Trailer Nr. 7, gemeinsamer Zeitplan des Sturms (10,5 bis 20 s). Alle Bausteine lesen ihre Werte hier, damit Himmel, Palmen, Wasserhose, Floss
## und Ton zusammenpassen (ton_7.py hat dieselben Zeiten als Zahlen).
##   10,4 Wirbel laufen hinaus | 11,9 die Hose waechst | 14,0 bis 15,6 zieht sie zum Floss | ab RISS zerreisst die Attrappe
##   FAUST: die Klaue schliesst sich, die Hose faellt zusammen | bis 18,6 regnet es Tropfen und Stroh | ab DUNST zieht weisser Dunst zu

const HINAUS: float = 10.4
const HOSE_AB: float = 11.9
const RISS: float = 15.5
const FAUST: float = 17.1
const DUNST: float = 18.9
const ENDE: float = 20.0
## Fuss der Wasserhose: Zeit, Ort (x, z). Das Floss liegt bei (-26, -30).
const BAHN: Array = [[11.9, Vector2(-32.0, -13.0)], [13.9, Vector2(-31.0, -14.5)], [15.6, Vector2(-26.4, -29.6)], [17.2, Vector2(-25.6, -30.6)], [30.0, Vector2(-25.4, -30.8)]]


static func dunkel(t: float) -> float:
	return 0.92 * smoothstep(11.6, 14.8, t) * (1.0 - 0.72 * smoothstep(17.3, 19.4, t))


static func wind(t: float) -> float:
	return smoothstep(11.3, 14.0, t) * (1.0 - 0.88 * smoothstep(17.2, 18.6, t))


## Groesse der Wasserhose 0..1
static func kraft(t: float) -> float:
	return smoothstep(HOSE_AB, 15.4, t)


## 0..1: sie reisst auf und faellt zusammen
static func zerfall(t: float) -> float:
	return smoothstep(FAUST, FAUST + 1.15, t)


static func hose_ort(t: float) -> Vector2:
	var i: int = 0
	while i < BAHN.size() - 2 and t > BAHN[i + 1][0]:
		i += 1
	return (BAHN[i][1] as Vector2).lerp(BAHN[i + 1][1], smoothstep(BAHN[i][0], BAHN[i + 1][0], t))
