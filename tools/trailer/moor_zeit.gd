extends RefCounted

## Trailer Nr. 8: gemeinsame Zeiten (s ab Beginn der Einstellung). 08.wav laeuft ungeschnitten ab SATZ; die Satzteile liegen bei
## SATZ1 („Und die Goettin der Anmut raunt der Fuchsmagierin zu:“) und SATZ2 („Vollkommenheit ist jedes Opfer wert.“).

const DAUER: float = 12.0
const SATZ: float = 2.0
const SATZ1: Vector2 = Vector2(2.08, 5.70)
const SATZ2: Vector2 = Vector2(6.30, 9.42)
## Der weisse Dunst vom Ende der Lamia faerbt sich violett und reisst auf
const DUNST: Vector2 = Vector2(0.0, 1.7)
## Sie sieht den Leuten zu, weist zum Altar (Arm oben von .. bis), lauscht (Kopf schief, waehrend „raunt ... zu“), wendet sich zur Kamera
const ZEIGT: Vector2 = Vector2(2.9, 4.4)
const LAUSCHT: Vector2 = Vector2(4.5, 5.8)
const ZUR_KAMERA: Vector2 = Vector2(6.0, 7.2)
## So loesen sich die Braves am Altar in Licht auf (Beginn), jeder braucht AUFLOESEN Sekunden; danach zieht sein Licht FADEN Sekunden zu ihr
const OPFER: Array[float] = [5.9, 6.9, 7.9, 8.9]
const AUFLOESEN: float = 1.1
const FADEN: float = 1.3
## Lider: zu von .. bis, wieder offen von .. bis; die Augen leuchten erst unter den geschlossenen Lidern auf (nach dem Satz!)
const LIDER_ZU: Vector2 = Vector2(9.55, 9.80)
const LIDER_AUF: Vector2 = Vector2(10.15, 10.50)
const LEUCHTEN: Vector2 = Vector2(9.95, 10.55)
## Das Blau ihres Auges fuellt das Bild
const BLAU: Vector2 = Vector2(11.3, 11.95)


## Es wird dunkler, damit das Blau der Augen wirkt.
static func dunkel(zeit: float) -> float:
	return smoothstep(8.4, 10.2, zeit)
