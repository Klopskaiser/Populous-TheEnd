extends RefCounted

## Trailer Nr. 8, zweite Fassung (2026-12-26): gemeinsame Zeiten (s ab Beginn der Einstellung) und Orte. Ablauf: Dunst reisst auf, Schwenk ueber das
## Moor nach links bis zur Schlange; Krieger der Fuchsmagierin zwingen Braves hinein; die Schlange zieht bis zum Schluss weiter in den Schrein. Sie liest
## am Pult aus einem Buch, dann stroemt das Mana des Schreins als ein Strom in sie. Augen zu, blau wieder auf; die Kamera faehrt ohne Halt bis hinein.
## 08.wav laeuft ungeschnitten ab SATZ: SATZ1 „Und die Goettin der Anmut raunt der Fuchsmagierin zu:“, SATZ2 „Vollkommenheit ist jedes Opfer wert.“

const DAUER: float = 15.0
const SATZ: float = 4.0
const SATZ1: Vector2 = Vector2(4.08, 7.70)
const SATZ2: Vector2 = Vector2(8.30, 11.42)
## Der weisse Dunst vom Ende der Lamia faerbt sich violett und reisst auf
const DUNST: Vector2 = Vector2(0.0, 1.7)
## Schwenk der Kamera vom offenen Moor (rechts) zur Schlange (links)
const SCHWENK: Vector2 = Vector2(0.6, 4.2)
## Krieger stossen einen Brave in die Schlange: der deutlichste Stoss, da steht die Gruppe frei im Bild
const STOSS: float = 4.3
## Die Braves gehen ohne Halt in den Schrein und loesen sich dabei auf: der erste zu OPFER_AB, dann alle OPFER_TAKT Sekunden einer, bis zum Schluss
const OPFER_AB: float = 5.0
const OPFER_TAKT: float = 1.15
const AUFLOESEN: float = 1.0
## Sie liest; Blatt umgeschlagen; der Strom verlaesst die Kugel des Schreins (x) und erreicht ihre Brust (y)
const LIEST_BIS: float = 7.7
const BLATT: Vector2 = Vector2(5.6, 6.6)
const STROM: Vector2 = Vector2(6.5, 7.9)
## Sie wird durchstroemt: Beginn, Hoehepunkt (aufgerichtet, Kopf im Nacken, Arme offen), Ende (Gesicht zur Kamera, ganz ruhig)
const DURCH: Vector3 = Vector3(7.9, 9.7, 11.4)
## Lider: zu von .. bis, wieder offen von .. bis; die Augen werden hinter den geschlossenen Lidern blau (nach dem Satz!)
const LIDER_ZU: Vector2 = Vector2(11.50, 11.85)
const LIDER_AUF: Vector2 = Vector2(12.25, 12.75)
const LEUCHTEN: Vector2 = Vector2(11.90, 12.80)
## Das Blau ihres Auges fuellt das Bild
const BLAU: Vector2 = Vector2(14.10, 14.92)

## Fuchsmagierin: Ort (x, z) und Drehung; sie steht schraeg zur Schlange, die Kamera sieht sie halb von der Seite
const FUECHSIN: Vector2 = Vector2(2.35, 6.7)
const FUECHSIN_DREHUNG: float = -0.80
## Buch auf dem Pult, im Raum der Fuechsin (vorn +z, ihre Linke +x, y ab ihren Sohlen): Mitte der offenen Seiten, Neigung zu ihr hin (Grad, der
## hintere Rand liegt hoeher), Groesse einer Seite (breit, hoch)
const BUCH: Vector3 = Vector3(0.0, 1.10, 0.50)
const BUCH_NEIGUNG: float = 26.0
const BUCH_SEITE: Vector2 = Vector2(0.21, 0.30)


## Es wird dunkler, damit das Blau der Augen wirkt.
static func dunkel(zeit: float) -> float:
	return smoothstep(9.8, 12.0, zeit)
