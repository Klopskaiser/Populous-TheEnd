# Schlangenkopf der Lamia (2026-12-24, abgenommen)

**Vorgabe des Nutzers:** Das Gesicht der Lamia sieht nicht gut aus. Gleiches Rezept wie bei der Harpie: ein schlangenhafter
Kopf, recht flach, aber groß genug für den Menschenoberkörper. Die Fangzähne sind immer sichtbar.

**Rückmeldung zum Entwurf:** Hals 10 % kürzer, sonst gut. Kein Oberteil, das Haar fällt über die Brust; Haut darf zu sehen sein.
Halskette weg, Schuppen am Hals weiter nach unten, Übergang vom Schwanz zur Haut gradueller.

**Stand:** im Menümodell eingebaut (`lamia_kopf.py`, `lamia_fein.py`). Seit 2026-12-24 auch in den Sprites im Spiel
(`assets\units\shaman_lamia`) und im Icon der Kampagnenauswahl, alles abgenommen am 2026-12-24. Bilder: `bilder\lamia_schlange_*.png` (aus `lamia_kopf_probe.py`).

## Form

- Flacher Keil einer Viper: vorn schmal, hinten durch die Giftdrüsen am breitesten. Rund 22 cm breit, 13 cm hoch, 25 cm lang
  (Menschenkopf vorher rund 17 × 23 × 21 cm). Die Breite trägt den Kopf auf den Schultern, die Höhe bleibt flach.
- Der Hals ist etwas länger als beim Menschenkopf, sie ist rund 6 cm kleiner als vorher.
- Augen auf Wunsch 15 % größer als im Entwurf (`auge_r`, `lid`). `glanz_r` hält den Lichtpunkt so klein, dass er nicht durch das
  geschlossene Lid sticht.
- Bernsteinaugen mit Schlitzpupille, seitlich, unter einer schrägen Leiste (strenger Blick). Keine Nase, Lippen, Brauen, Wimpern.
- Abstand zur Drachenmaid: kein Kragen, keine Dornen, breit und flach statt hoch und schmal. Deshalb auch kein Kobraschild.

## Fangzähne

- Zwei gebogene Fänge, rund 6 cm sichtbar, fest am Oberkopf. Der Unterkiefer ist schmaler, sie hängen außen an ihm vorbei und bleiben
  so auch bei geschlossenem Maul frei. Beim Zischen klappt nur der Unterkiefer.
- **In Spielgröße (rund 45 px je Meter)** wären sie keinen Bildpunkt breit. Die Sheets haben deshalb eine eigene Fassung: Fänge gut
  doppelt so dick und anderthalbmal so lang (`SPIEL_FANG`), dahinter ein dunklerer Unterkiefer (`kiefer_dunkel`).

## Farbe und Übergang

- Oben das Rot des Schwanzes mit dunkler Zeichnung, Lippen, Kehle und Halsschilde im Rosa seiner Unterseite.
- An Brust und Schultern lösen sich die Schuppen einzeln in Haut auf (wie die Federn der Harpie). Rumpf, Arme und Schwanz bleiben.
- Die Schuppen des Schwanzes verlieren sich an der Hüfte ebenso.
- Das lange Haar bleibt als Träger der Stammesfarbe, ebenso die spitzen Ohren.

## Bewegung im Menü

- Züngeln durch die Kerbe in der Oberlippe bei geschlossenem Maul (`zuengeln`), Blinzeln mit weiter schließenden Lidern.
- Am Ende der Geste faucht sie mit offenen Armen (Unterkiefer 30°).

## Klauenhand (seit 2026-12-24 im Modell)

Vorgabe: keine Finger mit langen Nägeln, sondern starre, fingerlange Klauen: zwei Fingerklauen und eine Daumenklaue, etwas dicker als
Finger. Die ganze Hand ist auf Wunsch 20 % größer als im ersten Entwurf (`GROESSE = 1.15`, vorher 0,96), das Handgelenk wächst nicht
mit (`GELENK`), damit Unterarm und Armreife passen. Die Daumenklaue sitzt innen an der Handfläche, den beiden Fingerklauen gegenüber. `lamia_klauen.py`,
Tabelle `KLAUEN`; Bild: `bilder\lamia_schlange_hand_klauen.png`.
`MASS.klauen = False` bringt die Fingerhand zurück, danach Hände neu messen. Der Unterarm endet unter den Armreifen (`rumpf_netz`),
sonst sticht sein Ende durch den Handrücken.

## Sheets und Icon (seit 2026-12-24)

- `lamia_fein sheets` (rund 5 min), Clips in `lamia_fein_clips.py`; Einzelheiten in `LIESMICH.md`, Abschnitt „Lamia“. Kein Bild angeschnitten;
  im Flug sind die Arme enger angewinkelt als bei der alten Figur, sonst reichen die Klauen über die Zelle.
- Icon: `lamia_fein bild stand 0`, dann `python portraets.py bilder lamia`.
- Nach Änderungen an Kopf oder Händen alle drei neu rechnen: `menue bau`, `sheets`, `bild stand 0`.

## Offen

- Vordere Haarsträhnen: kleiner Knick in Schulterhöhe; hebt sie beim Fauchen den Arm, schaut die Schulter kurz durch.
