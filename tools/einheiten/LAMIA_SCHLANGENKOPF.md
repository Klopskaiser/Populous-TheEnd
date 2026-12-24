# Schlangenkopf der Lamia (2026-12-24, Kopfform abgenommen)

**Vorgabe des Nutzers:** Das Gesicht der Lamia sieht nicht gut aus. Gleiches Rezept wie bei der Harpie: ein schlangenhafter
Kopf, recht flach, aber groß genug für den Menschenoberkörper. Die Fangzähne sind immer sichtbar.

**Rückmeldung zum Entwurf:** Hals 10 % kürzer, sonst gut. Kein Oberteil, das Haar fällt über die Brust; Haut darf zu sehen sein.
Halskette weg, Schuppen am Hals weiter nach unten, Übergang vom Schwanz zur Haut gradueller.

**Stand:** im Menümodell eingebaut (`lamia_kopf.py`, `lamia_fein.py`), Abnahme dort offen. Die Sprites im Spiel und das Medaillonbild im Menü
zeigen noch das Menschengesicht. Bilder: `bilder\lamia_schlange_*.png` (aus `lamia_kopf_probe.py`).

## Form

- Flacher Keil einer Viper: vorn schmal, hinten durch die Giftdrüsen am breitesten. Rund 22 cm breit, 13 cm hoch, 25 cm lang
  (Menschenkopf vorher rund 17 × 23 × 21 cm). Die Breite trägt den Kopf auf den Schultern, die Höhe bleibt flach.
- Der Hals ist etwas länger als beim Menschenkopf, sie ist rund 6 cm kleiner als vorher.
- Bernsteinaugen mit Schlitzpupille, seitlich, unter einer schrägen Leiste (strenger Blick). Keine Nase, Lippen, Brauen, Wimpern.
- Abstand zur Drachenmaid: kein Kragen, keine Dornen, breit und flach statt hoch und schmal. Deshalb auch kein Kobraschild.

## Fangzähne

- Zwei gebogene Fänge, rund 6 cm sichtbar, fest am Oberkopf. Der Unterkiefer ist schmaler, sie hängen außen an ihm vorbei und bleiben
  so auch bei geschlossenem Maul frei. Beim Zischen klappt nur der Unterkiefer.
- **In Spielgröße (rund 45 px je Meter) sind sie nicht zu sehen**, sie sind dort keinen Pixel breit. Die Sheets brauchen eine eigene
  Fassung: Fänge mindestens doppelt so dick und länger, dahinter ein dunklerer Unterkiefer. Noch nicht ausprobiert.

## Farbe und Übergang

- Oben das Rot des Schwanzes mit dunkler Zeichnung, Lippen, Kehle und Halsschilde im Rosa seiner Unterseite.
- An Brust und Schultern lösen sich die Schuppen einzeln in Haut auf (wie die Federn der Harpie). Rumpf, Arme und Schwanz bleiben.
- Die Schuppen des Schwanzes verlieren sich an der Hüfte ebenso.
- Das lange Haar bleibt als Träger der Stammesfarbe, ebenso die spitzen Ohren.

## Bewegung im Menü

- Züngeln durch die Kerbe in der Oberlippe bei geschlossenem Maul (`zuengeln`), Blinzeln mit weiter schließenden Lidern.
- Am Ende der Geste faucht sie mit offenen Armen (Unterkiefer 30°).

## Klauenhand (Versuch, Entscheidung offen)

Vorgabe: keine Finger mit langen Nägeln, sondern starre, fingerlange Klauen, zwei Fingerklauen und eine Daumenklaue, etwas dicker als Finger,
Handfläche etwas kleiner. `lamia_klauen.py`, Vergleich mit der jetzigen Hand: `bilder\lamia_schlange_hand_vergleich.png`. Im Modell sind noch
die Finger; umgeschaltet wird mit `MASS.klauen = True`, danach Hände neu messen.

## Nächste Schritte

1. Sheets aus der feinen Figur: `fuer_sheets` wie in `harpie_fein.py`, Clips aus `lamia_clips.py`, kräftigere Fänge.
2. Medaillonbild (`portraets.py`) aus derselben Ausgabe, dann `assets\units\shaman_lamia` ersetzen.
