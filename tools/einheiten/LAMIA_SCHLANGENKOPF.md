# Schlangenkopf der Lamia (2026-12-24, abgenommen)

**Vorgabe des Nutzers:** Das Gesicht der Lamia sieht nicht gut aus. Gleiches Rezept wie bei der Harpie: ein schlangenhafter
Kopf, recht flach, aber groß genug für den Menschenoberkörper. Die Fangzähne sind immer sichtbar.

**Rückmeldung zum Entwurf:** Hals 10 % kürzer, sonst gut. Kein Oberteil, das Haar fällt über die Brust; Haut darf zu sehen sein.
Halskette weg, Schuppen am Hals weiter nach unten, Übergang vom Schwanz zur Haut gradueller.

**Stand:** im Menümodell eingebaut (`lamia_kopf.py`, `lamia_fein.py`). Seit 2026-12-24 auch in den Sprites im Spiel
(`assets\units\shaman_lamia`) und im Icon der Kampagnenauswahl, alles abgenommen am 2026-12-24. Bilder: `bilder\lamia_schlange_*.png` (aus `lamia_kopf_probe.py`; am 2026-12-25 bis auf die Vergleiche und die Klauenhand gelöscht).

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
- Das lange Haar bleibt als Träger der Stammesfarbe, die spitzen Ohren sind seit 2026-12-25 weg.

## Bewegung im Menü

- Züngeln durch die Kerbe in der Oberlippe bei geschlossenem Maul (`zuengeln`), Blinzeln mit weiter schließenden Lidern.
- Am Ende der Geste faucht sie mit offenen Armen (Unterkiefer 30°).

- **Handgelenke (2026-12-24):** In der Andacht knickte die Hand 75 Grad ab und verdrehte sich um 85 Grad, weil sie in fester Weltrichtung
  ausgerichtet war. Jetzt liegen die Unterarme schräg nach oben, die Handflächen oben, und `greifen(..., knick=18)` begrenzt den Winkel; den
  größten Teil der Drehung macht der Unterarm. Schlag, Stoß und Zauber hatten 40 bis 50 Grad, dort streckt sich jetzt der Arm. Höchstens
  20 Grad in allen Clips. Nachmessen: `lamia_fein handgelenke [clip,menue:clip]` (rund 15 s, `*` = über 35 Grad).

- **Einlagen (`lamia_menue.py`, abgenommen am 2026-12-24):** `yawn` Gähnen, `threat` Drohen, `tail` Schwanzpflege, `dance` Schlangentanz, `spring` Sprungfeder. Jeder
  Clip ist eine Liste von Schlüsselwerten je Stellgröße (`RUHE` nennt alle) und beginnt und endet in der Anfangshaltung des Idle.
- **Haar vor der Brust (2026-12-24):** `haar_gewichte` in `lamia_fein.py` gibt dem vorderen Haar die Gewichte der Haut darunter (Schulter, Oberarm),
  vorher hing es nur an Hals, Brust und Hüfte und lag beim Armheben bis 15 mm in der Brust. Danach steckt nirgends mehr Haut im Haar. Rest: in `tail`
  schwingt der rechte Arm bei 7,4 s für zwei Bilder hindurch. Die Sheets sind seit 2026-12-24 mit dem neuen Haar gerendert.
- **Zweiter Ruheteil `idle_b` (2026-12-24, Abnahme offen):** Dafür gibt es eine lose Strähne (`Haar_locke`, zehn Knochen, nur im Menümodell). `STRAEHNE` stellt sie an fünf
  Stellen vom Ansatz zur Spitze (Neigung, Ausschlag); beim Werfen und Fallen muss der Ansatz vorangehen und die Spitze nachkommen, sonst
  steht sie steif ab. `GREIFT` ist die Stelle unter der Klaue, `STREICHT` der Körper.
- **Kiefer aushaken:** `maul` öffnet bis 64 Grad, `hak` schiebt den Kiefer nach vorn und unten, `hak_quer` zur Seite. Die Fänge hängen am eigenen
  Knochen `fang` und klappen nach vorn. In den Mundwinkeln spannt sich `maulhaut` (nur im Menümodell, nicht in den Sheets). Der Kopf muss
  dabei zurück, sonst drückt der Kiefer in den Hals. Probebild: `lamia_kopf_probe.py`, Modus `gaehnen`.
- **Schlangentanz:** Das Schwanzende in der Luft windet sich sichtbar mit (Nutzervorgabe 2026-12-24): `s_quer` (50 Grad) und `s_tiefe` in
  `ende_linie`, Wellenlänge `WELLE`. Die Welle läuft quer zum Betrachter; die alte lief in die Tiefe und war von vorn kaum zu sehen.
- **Schwanzpflege:** Sie bückt sich (`TIEF`, Nutzervorgabe: so hat sie mehr Schwanz vor sich), das Ende läuft in zwei Bögen vom Boden über den
  Schoß (`SCHOSS`) zur Spitze (`WICKEL`). `auflegen` setzt die Hand quer zum Schwanz. Die Klauen sind starr: Dick hält sie ihn zwischen den
  Klauenspitzen, dünn umfasst sie ihn ganz (`STREICHEN['mass']`).
- **Sprungfeder:** Die Linie des Schwanzes steht als Laufrichtung und Steigung je Punkt (`_feder`), gemischt zwischen Ruhelage und enger Wicklung
  (`RING`, `FEDER_AUF`). Am Boden ergibt sich die Höhe der Hüfte aus der Linie, sie berührt ihn also immer genau; dazwischen gilt eine Wurfparabel
  (`FALL`), danach eine gedämpfte Schwingung (`SETZEN`). Beim Einrollen legt sich das Schwanzende erst hin und schiebt sich dann unter die Schnecke
  (`_stapeln`). Höher als 1,34 m darf die Schwanzwurzel nicht steigen, sonst verlässt der Kopf das Bild im Menü.
- **Messen:** `menue messen [clip]` prüft den Schwanz jetzt mit seinem elliptischen Querschnitt gegen Körper und Hände; `menue messen schwanz
  [clip]` nur das (rund 10 s). Die alte Handmessung lässt den Schwanz aus und meldet dort immer „frei“.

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

## Überarbeitung am 2026-12-25 (im Spiel, abgenommen am selben Tag)

Nutzervorgabe: Ohren weg wie bei der Harpie, Kante am Halsansatz weg, Hals ggf. etwas kürzer, aber nicht gedrungen, Kopf runder (Vorschläge).

- **Kopfformen** in `lamia_arten.py` (`sanft`, `python`, `natter`, `rund`; Zusatz `_hals15` = Hals 15 mm kürzer). Ansehen:
  `lamia_kopf_probe.py -- bueste|nackt|maul rund_hals15` (rund 30 s). Vergleiche: `bilder\lamia_schlange_vergleich_koepfe.png`, `_hals.png`, `_maul.png`.
  **Gewählt am 2026-12-25: `sanft_hals15`** (`IM_SPIEL`, gilt für alle Läufe von `lamia_fein` außer `probe`). Gähnen im Probebild geprüft; `MASS.nacken`
  (Übergang vom Hals in den Kopf) wandert mit der Halslänge.
- **Pferdeschwanz** (Nutzerwunsch, gewählt: hoch gebunden, `_zopfhoch` in `IM_SPIEL`): nur das hintere Haar läuft durch einen goldenen Haarring, die vorderen Strähnen bleiben.
  `ZOPF_HOCH`, `ZOPF_TIEF` in `lamia_fein.py`; ansehen mit `lamia_kopf_probe.py -- zopf sanft_hals15_zopfhoch|_zopftief`, Bild
  `bilder\lamia_schlange_vergleich_zopf.png`.
- **Zopf in Bewegung** (`lamia_zopf.py`): Kette `zopf1` bis `zopf10`, die erste hängt am Kopf. `stellen()` lässt sie je Bild fallen und hält sie hinter Kopf und
  Rücken; in den Menüclips schwingt sie gedämpft nach. `menue messen zopf` prüft das: überall frei, in `tail` 4 mm bei 3,00 s.
- **Haarfarbe auf der Haut:** `lamia_kopf.HAARGRUND` lässt sie hinten 2 cm höher beginnen. Das hochgebundene Haar deckt den Rand nicht mehr, dort war sonst ein
  violetter Streifen auf den roten Schuppen.
- **Kante am Halsansatz**, zwei Ursachen, beide in `lamia_fein.py` behoben: Kopf- und Rumpfnetz lagen 6 mm unverbunden übereinander
  (`vernaehen()` schneidet und verbindet sie), und der Rumpf endete in einer flachen Kappe (`MASS.rumpf` läuft jetzt im Hals aus).
- **Reif:** ohne Ohren liegt er am Kopf an und läuft an der Schläfe unter das Haar (`REIF`).
- `frau.SCHNELL` rechnet das Netz nur nahe der Oberfläche fein (Bild pixelgleich, 6 statt 100 s); an bei allen Läufen von `lamia_fein`.
