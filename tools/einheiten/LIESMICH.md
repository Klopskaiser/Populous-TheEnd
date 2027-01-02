# Fußeinheiten als 3D-Figur: Brave, Krieger, Techniker, Feuerkrieger und Priester

Seit 2026-12-10. Krieger und Techniker entstehen aus einer gemeinsamen 3D-Figur statt aus dem
Bildgenerator: derselbe Körper mit demselben Lendenschurz wie der Brave, je Einheit andere
Ausrüstung. Seit 2026-12-11 kommt auch der Brave selbst aus dieser Figur (nur Haar und
Lendenschurz, kein Werkzeug); seine Sheets aus dem Generator sind ersetzt. Seit 2026-12-11 abends
kommen auch Feuerkrieger und Priester (im Spiel `preacher`) aus ihr, nach je sechs bzw. sieben
Vorlagenbildern des Auftraggebers; damit stammt keine Fußeinheit mehr aus dem Generator. Figur,
Bewegungen und Sheets kommen aus Code (Blender), es wird keine fremde Grafik geladen. Der Ordner liegt unter `tools\` mit `.gdignore`, Godot importiert hier nichts.

Seit 2026-12-20 gibt es eine Kopie dieser Baukette im Repo gymnastikschuh (`D:\game\gymnastikschuh\einheiten`,
mit einer LIESMICH zu den Rechenmethoden; Ergebnisse dort in `einheiten\out`). Beide liefern pixelgleiche Sheets; eine
Änderung an der einen Fassung muss von Hand in die andere.

| Datei | Inhalt |
|---|---|
| `einheit_bauen.py` | Blender: Körper, Skelett, Ausrüstung, Bilder, Sheets |
| `bewegung.py` | Haltungen und Clips (von `einheit_bauen.py` geladen), Tabelle `CLIPS` am Ende |
| `wolf.py`, `wolf_clips.py`, `lamia.py`, `lamia_clips.py` | die Schamaninnen: eigene Figur je Modul (Abschnitte „Werwölfin“ und „Lamia“) |
| `wolf_wild.py`, `wolf_wild_clips.py` | die wilde, realistischere Werwölfin (Abschnitt „Wilde Werwölfin“), seit 2026-12-23 im Spiel |
| `bein_natur.py` | Beine und Pfoten nach Vorlagenbild für die realistischeren Schamaninnen, seit 2026-12-23 an der wilden Werwölfin (im Spiel); die Fuchsmagierin folgt |
| `fuchs_natur.py`, `fuchs_natur_clips.py` | die natürliche, realistischere Fuchsmagierin (Abschnitt „Natürliche Fuchsmagierin“), seit 2026-12-23 im Spiel |
| `harpie.py`, `harpie_clips.py` | die Harpie (Abschnitt „Harpie“), Modell und 13 Sheets, im Spiel eingebaut |
| `fuchs.py`, `fuchs_clips.py` | die Fuchsmagierin (Abschnitt „Fuchsmagierin“): Modell abgenommen, 13 Sheets im Spiel |
| `echse.py`, `echse_clips.py` | die Drachenmaid (Abschnitt „Drachenmaid“): Echsenfrau mit kurzem Poncho, Flammenatem als einziger Angriff, 13 Sheets, bis 2026-12-23 im Spiel, seitdem Bauvorlage |
| `echse_natur.py`, `echse_natur_clips.py` | die natürliche, realistischere Drachenmaid (Abschnitt „Natürliche Drachenmaid“), seit 2026-12-23 im Spiel |
| `echse_anmut.py`, `echse_anmut_clips.py` | die stolze Drachenmaid (Abschnitt „Stolze Drachenmaid“), seit 2026-12-23 im Spiel; ihre Menüclips stehen in `drache_menue.py` |
| `fee.py`, `fee_clips.py` | die Feenkönigin (Abschnitt „Feenkönigin“): Ballettgolem mit Flügeln, 13 Sheets, seit 2026-12-19 im Spiel |
| `tiere.py`, `tiere_clips.py` | die neutralen Tiere (Abschnitt „Tiere“): Reh, Hirsch, Affe mit `eat`, `walk`, `fly`, `roll`, `dead`, `attack`, seit 2026-12-21 im Spiel (`assets\animals`) |
| `vorschau.py` | Python mit Pillow: Sheets vergrößert ansehen, GIF aller Animationen; Zellgröße aus dem Manifest |
| `sheets\brave`, `sheets\warrior`, `sheets\technician`, `sheets\firewarrior`, `sheets\preacher` | gerenderte Sheets, Masken und `manifest.json` |
| `bilder\` | Entwürfe, `bilder\vorschau\` die Vorschauen der Sheets |
| `werkbank\<name>.blend` | die Szene zum Ansehen in Blender (aus dem Modus `entwurf`) |

**Vorgaben des Auftraggebers (2026-12-10):** Krieger und Techniker sind derselbe Typ mit anderer
Ausrüstung. Der Lendenschurz ist bei allen gleich und trägt die **Stammesfarbe**. Füße stehen
fest und flach, Zehen leicht nach außen. Vorlage des Kriegers waren vier Bilder aus dem Generator.

**Vorgaben vom 2026-12-11:** Die Leichen sind schräg von der Seite aufgenommen, nicht von oben:
beide in Bauchlage, leicht schräg auf dem Boden, einmal mit dem Kopf links und näher an der
Kamera, einmal mit dem Kopf rechts und etwas weiter weg. Der Flug (Wirbel) sieht aus wie im
Windkanal: die Figur liegt waagerecht mit dem Bauch nach unten in der Luft, ebenfalls schräg von
der Seite gesehen, und dreht sich über die Bilderfolge um ihre Hochachse (keine flache Drehung
in der Bildebene); Arme und Beine bewegen sich leicht, als suche sie das Gleichgewicht. Das
Spiel kippt die Flug-Bilder wie bisher um 90° (ein Zwischenstand, der den Flug aufrecht zeigte,
war ein Missverständnis). Dasselbe gilt für
die Schamanin (`D:\game\gymnastikschuh\einheit_bewegung.mjs`, gerendert mit
`tests\tool_render_unit_sprites.gd`).

Ebenfalls am 2026-12-11: dasselbe für den Brave, alle Animationen; die bisherigen Sheets dürfen
ersetzt werden.

**Vorgaben vom 2026-12-11 zu Feuerkrieger und Priester:** Grundlage ist der Brave. Beim Priester
verdeckt die Robe den Lendenschurz, dort trägt die **Mütze** die Stammesfarbe. Der Feuerkrieger
hat **Feuerbälle als Hände**. Animationen des Priesters: beim Predigen hält er das Buch
aufgeschlagen in einer Hand, gestikuliert mit der anderen und schaut mit ein paar Kopfbewegungen
in die Menge vor ihm; beim Schlagen haut er mit dem Buch zu; im Idle wirft er das Buch hoch und
fängt es wieder. Feuerkrieger: im Idle steckt er die Hände zusammen, und aus den
zusammengesteckten Händen schießt eine Flamme bis zum Kopf hoch; beim Fernangriff steht er leicht
gebückt und fest, die Arme angewinkelt und beide zusammen, daraus schießt der Feuerball.

## 3D-Modell für das Kampagnenmenü (`menue.py`, seit 2026-12-22)

```powershell
& $B --background --factory-startup --python D:\game\Populous-TheEnd\tools\einheiten\einheit_bauen.py -- werwoelfin_wild menue
```

Dieselbe Figur wie in den Sheets, als GLB mit Skelett und Clips nach `assets\models\shamans\werewolf_wild.glb` (rund
eine halbe Minute, Protokoll `bau_protokoll_werwoelfin_wild_menue.txt`). Danach im Spiel `--headless --import`. Das Netz wird
auf rund 48.000 Punkte ausgedünnt, die Felltöne werden an den Grenzen weich. Farbe, Ruhelage und Haarlänge stehen in
Punktfarbe und beiden UV-Sätzen, daraus zeichnet `shaders\campaign_fur.gdshader` das Fell. Stellschrauben:
`wolf_haarlaenge` (Länge je Körperstelle, unter dem Halsband kurz). Eine weitere Schamanin braucht einen Eintrag in `DATEI`, `CLIPS` und, wenn sie Fell hat, in `FELL` und
`HAARLAENGE`. Ohne Fell backt `haut_vorbereiten` die Farben in die Punkte (höchstens `PUNKTE_HAUT`). `portraets.py`
schneidet die Medaillonbilder (Feenkönigin: `tests\render_fairy_portrait.gd`). Diese Dateien und der Modus `menue` liegen nur hier, nicht in der Kopie unter
`gymnastikschuh\einheiten`.

**Bewegungen** seit 2026-12-23 in `menue_clips.py`, unabhängig von den Sheets und länger. Weitere Einlagen stehen seit 2026-12-24 je
Figur in einem eigenen Modul mit einer Liste `CLIPS` (Name, Funktion, Dauer), das `menue.py` (`_weitere`) nur beim Bau dieser Figur lädt:
`wolf_menue.py` (`itch`, `swipe`, `playbow`, `whet`, `chase`), `fuchs_menue.py` (`toss`, `pounce`, `groom`, `twirl`, `ring`, `curl`, `peek`), `harpie_menue.py` (`preen`, `display`, `stretch`, `snap`, `doze`),
`lamia_menue.py`, `drache_menue.py` (alle Clips von `drachenmaid_anmut`), `fee_menue.py` (`wave`, `pirouette`, `stretch`, `idle_b`, in `WEITERE` `arabesque`, `tumble`, `sneak`, `preen`; Knöchel und Hüfte weich über `fee_gelenke.py`).
Nur Clips neu: `<einheit> menue clips bau`; mit `probe` dahinter entsteht `werkbank\probe_<name>.glb`, das Spiel bleibt unberührt. Nach einer
Formänderung einmal ohne `clips` bauen. Regeln:

- Alle Clips einer Figur beginnen und enden in Bild 1 des Idle, das Spiel hängt sie beliebig aneinander.
- Die Ruhe besteht seit 2026-12-24 bei allen sechs aus drei Clips: `idle` und `idle_c` sind unauffällig und wechseln sich ab (`ShamanStage.CALM_IDLES`),
  `idle_b` ist eine kleine Handlung und kommt nur ab und zu (`LIVELY_IDLE`). `idle_c` steht im Modul der Figur: keine Hand geht irgendwohin, kein Fuß
  hebt ab, höchstens zwei sanfte Blicke, und er ist kein Spiegelbild von `idle` (Nutzervorgabe). Am Anfang und Ende muss die Bewegung stehen (oder, wie bei Flügeln und
  Pendeln der Fee, in allen Teilen dasselbe Tempo haben), und der Atem geht in ganzen Zügen auf. Messen: `<einheit> menue messen idle idle_b idle_c`.
- Die Wölfin wird über Schlüsselwerte gestellt (`spur`, `schritt`): Die Ballen stehen fest, `greifen` führt eine Hand zu
  einem Punkt. Ein neuer Clip ist eine Liste von Schlüsseln und ein Eintrag in `CLIPS`; gespielt wird er
  erst, wenn sein Name in `ShamanStage.EXTRAS` steht.
- `menue messen` prüft nur jedes sechste Bild und keine Sprünge. Wird ein Arm mit `greifen` eingeblendet, muss der Anteil in `greifen` selbst stehen; danach nur vorhandene
  Einträge von `p.W` zu mischen, lässt den Arm beim Loslassen springen (72 cm in `preen`, 2026-12-26). Prüfen: im GLB den Weg der Knochen von Bild zu Bild messen.
- Alle Clips einer Figur teilen sich die Namen ihres Moduls: Ein zweites `BODEN` in `fuchs_menue.py` ließ `pounce` abbrechen. Vor dem Export einmal alle Clips als `probe` bauen, ohne `nur=`.
- Drehung auf einem Fuß (`drache_menue.py`, `DREHPUNKT`): Drehmitte unter den Zehen, Hüfte darüber, `l_roll` höchstens so hoch, dass die Zehen aufliegen.
- Fee am Boden (`fee_tumble`): Die Höhe folgt dem tiefsten Punkt des Körpers (`tiefster`), die Flügel sind eigene Objekte und zählen dort nicht mit;
  auf dem Rücken legt `fluegel_stellen` sie flach.
- Sichtbar sind rund 1,2 m Breite und 2,2 m Höhe. Was darüber hinausragt, enger führen oder die Figur in
  `ShamanStage.SIZES` verkleinern (Feenkönigin 0,84, Harpie 0,95).
- Die Drachenmaid brüllt im Menü ohne Flamme; nur in `ember` speit sie eine kleine, die zeichnet das Spiel (`EmberBreath`).
- Hände und Unterarme dringen nirgends ein. `haende_messen` prüft das alle 0,25 s gegen Körper, Kleidung und den anderen Arm;
  im Protokoll steht je Clip „Haende in idle: frei“ oder Zeit, Seite, Tiefe in mm und getroffener Teil.

**Ruten im Menü** (`rute_menue.py`, seit 2026-12-23): `werwoelfin_wild` und `fuchsmagierin_natur` bekommen im Modus `menue` eine
eigene Rute; die Sheets behalten die aus `wolf_wild.py` und `fuchs.py`. `FORM` enthält je Figur Mittellinie, Dicke und Haarlänge.
Acht Knochen (`tail1` bis `tail8`), das erste Stück gehört zum Rumpf. `haltung()` stellt sie als Letztes in jedem Clip aus
`rute_hoch`, `rute_bogen`, `rute_seit` und `rute_wedel`: Die Schwerkraft gibt die Lage vor, jedes Glied folgt 0,075 s nach dem
vorigen. Am Clipende läuft der Nachlauf aus, deshalb sollten die Schlüssel dort schon auf den Ruhewerten stehen. Im Protokoll steht
je Clip „Rute in idle: … frei“ oder wie tief sie in Körper oder Rock steckt. Im Menü hat der Rock der Füchsin hinten nur ein
Loch für die Rute statt des Schlitzes, und der Wölfin fehlen die Fellzacken hinten am Schenkel.

**Feine Figuren** (seit 2026-12-23, seit 2026-12-24 beide auch für die Sheets): `lamia_fein` und `harpie_fein`. Skelett, Schwanz, Schwingen und
Bewegungen kommen aus `lamia.py` und `harpie.py`, Kopf, Oberkörper, Hände, Haar und Oberteil aus `frau.py` (Abstandsfelder,
Farbe je Punkt). Maße und Farben stehen je Figur in der Klasse `MASS`. Zusätzliche Knochen: `jaw`, `lid.L/.R`, bei der Lamia
`tongue1` bis `tongue5`; `blinzeln` und `zuengeln` in `menue_clips.py` bewegen sie. `lamia menue` und `harpie menue` bauen
noch die alten groben Modelle in dieselbe GLB, also nicht mehr verwenden.

**Schultern und Rücken von Lamia und Harpie** (seit 2026-12-25, Form vom Nutzer als Standbild gewählt): `frau.rumpf_feld` legt Schulterblatt, Schulterblattgräte,
Wirbelrinne und Rückenstrecker als flaches Relief auf den Brustkorb, vorher waren es zwei weiche Kugeln, die wie Polster aussahen. Regler: `SCHULTERBLATT`,
`GRAETE`, `RINNE`, `STRECKER`, `KAPUZE` (Meter). `schultermuskel` setzt den Arm an Schlüsselbein, Schulterdach und Gräte an.
- **Gewichte:** `frau.gewichte_glaetten` lässt sie über die Kanten des Netzes glatt laufen, das Armgewicht an der Flanke endet weich um die Achsel (`ACHSEL`), einen
  Teil übernimmt dort die Schulter (`FLANKE`). GLB speichert nur vier Knochen je Punkt: schneidet der Export den fünften hart ab, läuft dort eine gezackte Falte.
  Darum wirken am Rumpf nie mehr als vier. Ausdünnen erst danach, auf ungleich langen Kanten wird das Glätten fleckig.
- **Schulter geht mit:** `bewegung.SCHULTERHUB`, eingeschaltet über `figur.schulterhub`, bei `lamia_fein`, `harpie_fein`, `werwoelfin_wild` und `fuchsmagierin_natur`. Ab 50° Hebung des Oberarms hebt sich
  `shoulder`, bis 150° um 22°, dazu bis 9° nach vorn oder hinten. Der Oberarm behält seine Richtung, nur das Gelenk wandert (rund 5 cm). Ein Clip, der `shoulder`
  selbst stellt, geht vor. `greifen()` rechnet das wandernde Gelenk mit ein (`Figur.gelenk`), Hände bleiben also auf ihrem Ziel.

**Becken der Harpie, Oberkörper der Wölfin, Robe der Füchsin** (seit 2026-12-25, abgenommen und im Spiel):
- **Harpie** (`harpie_becken.py`): Bein, Becken und Rumpf sind ein Abstandsfeld (`ganz`), Shorts und Bund eine Schale darum (`shorts`; Saum `SAUM`, Bund `BUND_OBEN`,
  `BUND_BREIT`). `Traeger` ist ein Hilfsnetz mit glatten Gewichten, aus dem Haut und Stoff gemeinsam ablesen, so bleibt der Stoff auf der Haut. Der Po bleibt voll und die Hotpants liegen eng an, vorn zeichnet sich die Leiste ab (`LEISTE`, `SCHENKEL`). Shorts nicht ausdünnen,
  sonst gibt es Dellen in den Clips.
- **Wölfin** (`wolf_wild.formen`): Brust (`BUSEN`), Schulterblätter, Rückenstrecker und Bauch liegen als weiches Relief auf dem fertigen Netz statt als Kugeln darin.
  Vorgabe: deutlich weiblich, keine übermäßigen Muskeln. Ein kurz geschorener Fleck im Fell lässt die Brust aufgesetzt wirken, darum gibt es dort keinen.
- **Füchsin** (`fuchs_natur.spannen`, `robe_glaetten`): Der Stoff läuft an Flanke und Ausschnitt weich aus. Unter dem Gürtel und an den Ärmeln behält er die Gewichte der
  Haut, sonst tritt der Saum durch den Rock oder das Fell durch den Ärmel. Haut, die immer unter der Robe liegt, entfällt (`verdeckte_haut_weg`).

**Schlangenkopf der Lamia** (`lamia_kopf.py`, seit 2026-12-24 in `lamia_fein.py`): Ober- und Unterkopf als Bahnen (`OBEN`, `UNTEN`), Fänge
in `FANG` (hängen außen am schmaleren Unterkiefer vorbei), Schuppen und Farben in `schuppen()` (läuft über Kopf und Rumpf, nachdem beide
verbunden sind). `MASS.ort` stellt die Kopfhöhe und damit die Halslänge, `MASS.blick` die Pupillen, `MASS.lid_bis` die Länge des Oberlids.
Wo sich die Schuppen auflösen, steht am Ende von `schuppen()` (`hoehe` an Brust und Schultern, `hu` an der Hüfte); der Rumpf wird dafür nicht
ausgedünnt. Schnelle Bilder ohne Bau der Figur: `lamia_kopf_probe.py` (rund eine Minute). Hände mit drei starren Klauen statt
Fingern: `lamia_klauen.py` (`MASS.klauen`). Hintergrund und nächste Schritte: `LAMIA_SCHLANGENKOPF.md`.
Seit 2026-12-25 sanftere Kopfform, Hals 1,5 cm kürzer, ohne Ohren, hoch gebundener Pferdeschwanz: Kopfform und Haar wählt
`lamia_arten.py` (`IM_SPIEL`), die Knochenkette des Zopfs stellt `lamia_zopf.py`. `vernaehen()` in `lamia_fein.py` verbindet Kopf und Rumpf zu
einem Netz.

**Einlagen der Lamia im Menü** (`lamia_menue.py`, seit 2026-12-24): Gähnen, Drohen, Schwanzpflege, Schlangentanz, Sprungfeder; Einzelheiten in
`LAMIA_SCHLANGENKOPF.md`, Abschnitt „Bewegung im Menü“.

**Beine der Harpie im Menü** (`harpie_bein.py`, seit 2026-12-23): ein Abstandsfeld für Schenkel, Lauf, Ballen und drei Zehen, darüber
Schuppen als Zellen um Keimpunkte (`keime`). Maße stehen in `FORM` und `ZEHEN` (Fächer, Länge, Kralle), Töne in `FARBEN`. Je Zehe
zwei Knochen (`zeh1a.L` bis `zeh3b.R`). `vogelbein` in `menue_clips.py` hält die Ballen fest, die Haltung steht in `HARPIE`.
`stand_messen` rechnet je Clip nach, ob der Schwerpunkt des Körpers über den stehenden Ballen und Zehen liegt; Zeile „Stand in idle: …“.

**Harpie mit Schnabel** (seit 2026-12-23 im Menü und in den Sheets, Bewegungen abgenommen; der Kopf ist seit 2026-12-24 der Adler, siehe unten): `harpie_kopf.py` (Vogelkopf mit
Amselschnabel, `gefieder` für Gesicht und Hals) und `STRECKUNG` und `HALS` in `harpie_fein.py` (Rumpf und Hals kürzer, Beine länger, zuletzt
auf Netz und Knochen gerechnet). Die Federn laufen nach `harpie_fein.verlauf()` in die Haut aus, unter Halsband und Trägern flach
(`unter_stoff`); die Naht von Kopf und Rumpf liegt unter dem Halsband (`einstellen()`). Schnabelgröße: `GROSS`, `BREIT`, `LOCH`; das
Kiefergelenk (`MASS.gelenk`) sitzt dicht am Mundwinkel, so klappt der Schnabel als V auf. Nur ansehen: `harpie_fein menue bau entwurf`
schreibt Bild 1 nach `werkbank\entwurf_harpy.glb`, `harpie_fein probe top` nur das Oberteil (rund 30 s).
**Ruckartig wie ein Vogel** (Nutzervorgabe): `ruck()` in `menue_clips.py` macht aus (Zeit, Dauer, Haltung) Schlüssel, die eine Haltung
stehen lassen und in 0,1 bis 0,2 s zur nächsten springen. In den Sheets hat jedes Bild seine eigene Haltung ohne Zwischenbilder.
**Breite:** `SCHMAL` in `harpie_fein.py` (0,85) macht den Rumpf seitlich schmaler als gebaut, `breite()` rückt Hüftgelenke, Beine und Arme nach
innen, ohne sie dünner zu machen. Wer den Wert ändert, muss die Gewichtsverlagerung in den Clips nachstellen (`x` in `ein`, `links`, `rechts`).
**Adlerkopf der Harpie** (`harpie_arten.py`, seit 2026-12-24 die Harpie im Spiel): Der Nutzer fand den Amselkopf zu sehr nach Taube, bekam Rabe
und Adler als Standbild und wählte den Adler (Schnabel nicht zu kurz, Haken flach, Oberteil Leder mit goldener Borte). Ohne Angabe baut
`harpie_fein` in allen Modi `adler_schwingen` (`IM_SPIEL`); Maße und Farben stehen in `ARTEN` und ersetzen beim Start die Werte aus `harpie_kopf.py`,
`harpie_fein.py`, `harpie_bein.py` und `einheit_bauen.FARBEN`. Wer am Aussehen dreht, ändert also `ARTEN`, nicht die Vorgaben dort.
`rabe` (Kolkrabe, dunkle Haut) bleibt als Entwurf: `harpie_fein bild stand 0 rabe`, `harpie_fein probe bueste rabe`,
`harpie_fein menue bau entwurf rabe`; andere Modi bricht `einheit_bauen.py` damit ab, damit er nichts im Spiel überschreibt.
Vergleiche: `bilder\harpie_kopfvarianten.png`, `bilder\harpie_adler_vergleich.png`.
**Mehr Weiß, keine Ohren** (Nutzervorgabe 2026-12-25): Der erste Adler wirkte braun in braun, die spitzen Ohren sollten weg. Gewählt und im Spiel
ist `adler_schwingen` (weiße Schwingen mit braunen Spitzen). Nicht gewählt, aber noch baubar: `adler_decken` (weiße Deckfedern, dunkle Schwingen) und
`adler` (braun, mit Ohren). Beide neuen übernehmen Kopfform und Kleidung aus `ARTEN['adler']` und haben weißen Hals und weiße Schopfspitzen.
Stellen: `schwingen` (Farben), `deckwahl` (Mischung der kleinen Federn), `schopf`, `ohren`. Vergleich: `bilder\harpie_adler_weiss_vergleich.png`.
**Falle Unterschnabel:** Der Haken reicht vor dem Unterschnabel unter die Spalte und muss am Kopf bleiben (`harpie_arten.kiefer`). Trifft die
Regel auch den Rand des Unterschnabels, ziehen sich beim Öffnen gelbe Fäden zwischen beiden Hälften. `LUFT` weitet die Spalte an der Spitze,
damit beide Netze getrennt bleiben. Im Standbild sieht man das nicht: nach jeder Änderung am Schnabel `gesture` bei 1,65 s ansehen. Die
Schnabelspitze für `preen` rechnet `harpie_arten.spitze()` selbst aus.
**Scharren und Flattersprung:** `harpie_scratch` und `harpie_flutter` in `menue_clips.py`, Takt und Zahl der Schläge in `FLATTERN`. In der Luft
hängen die Fußziele an der Höhe des Körpers. `harpie_fein menue messen scratch` prüft Schwerpunkt, tiefsten Punkt (Krallen beim Scharren bis
1 cm im Boden sind gewollt) und Hände.

**Feenkönigin am Boden und in der Luft** (`fee_menue.py`, seit 2026-12-23): `fee_wave`, `fee_pirouette` und `fee_stretch` als Schlüssel je
Stellgröße (`RUHE` nennt alle). `fluss()` läuft ohne Halt durch die Schlüssel; stehen bleibt sie nur zwischen zwei gleichen Werten. Gestellt wird die
**Schuhspitze** (`*_vor`, `*_seit`, `*_hoch`), Fuß und Ballen neigen sich getrennt (`*_fuss`, `*_zeh`; -45 und 0 = halbe Spitze, -58 und -90 = ganz auf der Spitze; das flache Ende liegt nur mit senkrechten Zehen satt auf, 49 × 28 mm); `_schuh` rechnet
aus den Punkten des Schuhs den tiefsten Punkt, deshalb steht sie genau auf dem Boden. `landen()` und `abheben()` sind die Bausteine für weitere
Clips am Boden. `gier` dreht die ganze Figur um die Hochachse (Pirouette: Tabelle `DREHUNG`). Der ebene Teil der Insel reicht am Modell nur rund
0,33 m um die Mitte. Bauen: `feenkoenigin menue clips`; ansehen: `feenkoenigin posen menue:stretch`.
Stehen beide Füße hintereinander, braucht der hintere Schuh gut 5 cm mehr Abstand nach hinten und zur Seite, als es im Bild wirkt, sonst stecken
die Schuhe ineinander (Nutzermeldung 2026-12-24 zu `arabesque`, ebenso `pirouette`). `menue messen` prüft nur die Hände, nicht die Füße.
**Hände der Fee** (Nutzervorgabe 2026-12-24): `handgelenke()` setzt beim Laden je Hand-Schuh zwei Knochen ein (`hand2`, `hand3`, nur im Menümodell).
`mit_haenden` lässt die Hand dem Arm verzögert folgen, `ruhehand` ist die leicht gebogene Ruhe. Zur Sohle hin biegt das Handgelenk bis 26 Grad,
zum Handrücken höchstens 5. `idle_b` liegt mit der Sohle am Anzug an, `menue messen` meldet dort deshalb bis 1,5 mm.
**Bogen des Fußes** (Nutzervorgabe 2026-12-24): `mittelfuss()` setzt beim Laden den Knochen `arch.L/.R` ein (nur im Menümodell) und lässt die Haut am Knöchel
früher ins Schienbein übergehen (`KNOECHEL`). Der Mittelfuß steht halb zwischen Fuß und Zehen, wenn diese steiler zeigen. `fuss_schub()` schiebt den
gestreckten Fuß im Knöchel bis 32 mm nach vorn (`SCHUB`), sonst springt der Spann hinter das Schienbein zurück; ab 50 mm staucht die Achillessehne.
Im Schweben verteilt `fuesse_woelben()` die Streckung auf Knöchel (`KNICK` 32°, bei gebeugtem Knie weniger), Mittelfuß (6°) und Ballen (4°).
In `idle`, `idle_b` und `idle_c` folgen die Füße dem Auf und Ab leicht zeitversetzt. Die Schuhspitzen schwingen noch etwas nach.
Alle drei Ruheclips beginnen und enden in derselben Fußhaltung, die auch `fee_gesture` verwendet.
**Knöchel und Hüfte weich** (`fee_gelenke.py`, nach Nutzermeldung 2026-12-26): `anlegen()` setzt beim Laden Hilfsknochen ein (nur im Menümodell),
`stellen()` führt sie in jedem Bild nach, `_clip` schreibt auch Ort und Skalierung.
- Knöchel: Beim Strecken drehte das Schienbeinende samt modelliertem Knöchel starr mit und blieb als Buckel stehen. `ankle_front` und `ankle_back`
  spannen die Haut jetzt gerade vom Schienbein zum Schuhrand; der Knöchelhöcker ist um höchstens 3 mm geglättet, die Beinbänder folgen.
- Hüfte: Im Sitz drehen sich Becken und Oberschenkel um 168° gegeneinander, in einem Schritt fiel der Querschnitt dort zusammen.
  `hip_half`, `thigh_a` und `thigh_b` verteilen Beugung und Verdrehung.
- `*_kipp` legt den Fuß auf die Außenkante (90 = Sohlen zueinander), `*_folgt` (0 bis 1) richtet ihn seitlich nach dem Schienbein. Ohne eins von beiden
  knickt der Knöchel seitlich ab, sobald das Knie weit nach außen zeigt. Bei `*_frei` geschieht das von selbst.
- Sitz in `fee_tumble` (Nutzervorgabe): Füße kommen seitlich auf, Sohlen zueinander; 3 mm Spalt zwischen den Schuhen.
- Die Golems im Spiel hatten denselben Knöchelfehler; seit 2026-12-26 behoben mit denselben Streckknochen (`gymnastikschuh/golem_fein/knoechel_weich.mjs`,
  `LIESMICH_POPULOUS.md` „Knöchel weich“).
Flügeltakt: `SCHLAEGE` je Teil der Ruhe (9 in 6 s), daraus `SCHLAG`; `abspielen()` lässt die Flügel auch in den Übergängen durchschlagen.

**Fuchsfeuer** (`fuchsfeuer.py`, seit 2026-12-23): Flamme aus drei leuchtenden Schichten an den Knochen `feuer` und `feuer2`. Ein Clip
zeigt sie, indem er `p.feuer` setzt, sonst ist sie auf ein Tausendstel verkleinert. Sie entsteht erst in `menue.laden`, Änderungen
an ihr brauchen darum nur `menue clips`.

| Aufruf hinter `--` | Zweck |
|---|---|
| `<einheit> menue` | voller Bau mit Messung |
| `<einheit> menue bau` | dasselbe ohne Messung (Lamia und Harpie rund 90 s) |
| `<einheit> menue clips [bau]` | nur die Clips neu, auf der Figur vom letzten vollen Bau (`werkbank\menue_<einheit>.blend`) |
| `<einheit> menue rute` | voller Bau, misst nur die Rute, nicht die Hände |
| `<einheit> menue messen [idle]` | nur messen, je Clip ein Lauf nebeneinander möglich |
| `lamia_fein probe kopf` (auch `rumpf`, `hand`, `haar`), `harpie_fein probe arm` (auch `kopf`, `rumpf`, `haar`, `bein`) | Probebilder einzelner Teile nach `bilder\` |

### Später: mehr Skelett für Filmszenen (Vermerk 2026-12-24)

**Zurückgestellt vom Nutzer („das kommt später“), nichts davon ist eingebaut.** Anlass: Zwischensequenzen
zwischen Missionen oder Kampagnen vielleicht einmal in 3D. Empfehlung aus der Untersuchung: nicht alle Figuren auf
Vorrat ausbauen, sondern mit der Werwölfin anfangen und an ihr eine kurze Szene testen. Augen und Lider bringen mehr
als Finger. Die Knochen kommen nur ins Menü- und Filmmodell (in `menue.laden`, Muster `drache_menue.finger_anlegen`),
die Sprites bleiben.

| Reihenfolge | Figur | Was fehlt |
|---|---|---|
| 1 | Werwölfin | Finger, Augen, Lider, Ohren |
| 2 | Fuchsmagierin | dasselbe; gleiche Hand (`wolf.hand_bauen`), also derselbe Fingeraufbau. Für längere Szenen mehr Knochen in der Robe |
| 3 | Drachenmaid | Augen, Lider (Finger und Kiefer sind da) |
| 4 | Harpie | Augen, eventuell Schopf (Lider, Zehen, Schwungfedern sind da; die Flügelhand hat keine Finger) |
| 5 | Feenkönigin | nur je ein Biegegelenk in Hand- und Kopfschuh |
| – | Goleminnen | Spielmodelle nicht ausbauen; für Nahaufnahmen die HD-Golems (`gymnastikschuh\hd`, 34 statt 22 Knochen) |
| – | Lamia | nicht bewertet, wird gerade überarbeitet |

Versuch an Wölfin und Fuchs (nur im Speicher, je Finger zwei Glieder, Gewichte nach Abstand zur Fingerkette):

- Spreizen, Faust und Zeigen gehen mit den vorhandenen Netzen. Bei voller Faust (62° und 82°) stechen die langen Krallen der
  Wölfin durch die Hand; sie braucht eine offenere Faust.
- Augen: das Objekt `Augen` je Seite an einen eigenen Knochen in der Augenmitte; 24° zur Seite und 14° nach oben bleiben in der Höhle.
- Ohren: 30° zur Seite geht gut. Beim Anlegen (48°) verzieht sich der Schädel, vor allem bei der Wölfin; der Übergang muss sauberer werden.
- Lider nicht getestet; sie müssen neu modelliert werden (Vorlage `frau.lider_bauen`, `frau.gesichtsknochen`) und sind der aufwendigste Teil.

## Aufrufe

Der Store-Starter von Blender kehrt sofort zurück und gibt nichts aus. Fertig ist ein Lauf, wenn
in `bau_protokoll_<einheit>_<modus>.txt` (bei `sheets` mit Auswahl zusätzlich `_<clips>`, so können zwei Läufe mit verschiedenen Clips nebeneinander laufen) die Zeile `fertig` steht; bei einem Fehler stehen dort
der Traceback und `ABBRUCH`. Zwei Läufe nebeneinander gehen (je Einheit einer).

```powershell
$B = "$env:LOCALAPPDATA\Microsoft\WindowsApps\BlenderFoundation.Blender_ppwjx1n5r4v9t\blender-launcher.exe"
```

```powershell
& $B --background --factory-startup --python D:\game\Populous-TheEnd\tools\einheiten\einheit_bauen.py -- krieger entwurf
```

```powershell
& $B --background --factory-startup --python D:\game\Populous-TheEnd\tools\einheiten\einheit_bauen.py -- krieger sheets
```

Einheit: `brave`, `krieger`, `techniker`, `feuerkrieger`, `priester` oder `grundfigur` (nur Körper,
Haar, Lendenschurz; nur `entwurf`; der Brave ist dieselbe Figur mit eigenen Clips).
Modus `entwurf` (rund 1 min) schreibt `bilder\<einheit>_entwurf.png` (vier Ansichten der Ruhepose),
`_spielgroesse_x5.png` (acht Blickrichtungen in der Spielzelle, Blau und Rot) und `_ruhe.png`
(A-Pose). Modus `sheets` (rund 2 min je Einheit) schreibt alle Sheets nach `sheets\<ordner>`;
ein drittes Argument rendert nur einzelne (`-- krieger sheets punch,kick`).

Danach ansehen, prüfen, einbauen:

```powershell
python D:\game\Populous-TheEnd\tools\einheiten\vorschau.py D:\game\Populous-TheEnd\tools\einheiten\sheets\warrior D:\game\Populous-TheEnd\tools\einheiten\bilder\vorschau
```

```powershell
python D:\game\Populous-TheEnd\tools\sprites\sheets_pruefen.py D:\game\Populous-TheEnd\tools\einheiten\sheets
```

```powershell
Copy-Item D:\game\Populous-TheEnd\tools\einheiten\sheets\warrior\* D:\game\Populous-TheEnd\assets\units\warrior\
```

(ebenso `brave`, `technician`, `firewarrior`, `preacher`), dann im Spiel `--headless --import`.
So wie das Spiel sie zeichnet (Atlas, Stammesfarbe, gekippte Leichen), zeigt sie
`tests\diag_unit_sprites_look.gd` als Standbilder (ohne `--headless`, Aufruf im Kopf der Datei). `vorschau.py` nimmt auch einen Ordner
aus `assets\units` (etwa `shaman`); Leichen und Flug zeigt es gedreht, wie sie im Spiel liegen.

## Figur

- **Körper** (`koerper_bauen`): Rumpf, Kopf, Arme, Beine, Füße als Schläuche aus Ringen (Tabellen
  `RUMPF`, `KOPF`, Radien in der Funktion), zu einer Haut verschmolzen und geglättet. 1,75 m bis
  zum Scheitel; der Kopf ist um `KOPF_MASS` (1,15) vergrößert, damit er im Sprite lesbar bleibt.
  Gebaut in der A-Pose (Arme 45° abgespreizt), die Figur schaut nach −Y, links ist +X.
- **Skelett** (`skelett_bauen`): `hips`, `spine`, `chest`, `neck`, `head`, je Seite `shoulder`,
  `upper_arm`, `forearm`, `hand`, `thigh`, `shin`, `foot`, `toe`, dazu `flap_front`/`flap_back`
  für die Lappen des Lendenschurzes. Gewichte des Körpers aus Blender (Bone Heat), Kleidung
  übernimmt sie vom Körper (`Haut.gewichte`), starre Teile hängen an einem Knochen (`starr`).
- **Für alle gleich:** Gesicht, Haar (unter dem Helm enger), Gürtel, Lendenschurz.
- **Brave:** nichts weiter. In den Trage-Sheets liegt ein Stamm auf der rechten Schulter, in
  `carry_boards`/`carry_boards_walk` stattdessen zwei Bretter unter dem rechten Arm (siehe unten).
- **Krieger:** Helm mit Kamm und Hörnern, Brustpanzer mit gezacktem Saum, Riemen, Schulterfell,
  Rundschild am linken Unterarm, Schwert (Klinge 55 cm) in der rechten Faust.
- **Techniker:** helles Stirnband, dunkle Lederschürze mit Halsband, Armstulpen, Werkzeugtasche
  hinten rechts, Hammer in der rechten Faust. In den Trage-Sheets ist der Hammer weg und ein
  Stamm liegt auf der rechten Schulter (`zeigen` in `CLIPS`); in den Brett-Sheets ist der Hammer
  ebenso weg und die Bretter sind zu sehen.
- **Bretter** (`bretter_bauen`, Maße in `BRETTER`, seit 2026-12-20): zwei gesägte Bretter, je
  1,40 × 0,20 × 0,03 m, kantig als Quader mit drei Farben (Fläche `brett`, Längskante
  `brett_kante`, Hirnholz `brett_hirn`, helles gelbliches Holz, nicht die Stammesfarbe). Sie liegen
  um 5 cm längs versetzt aufeinander unter dem rechten Arm, Mitte an der rechten Hüfte (1,03 m),
  vorn 40° tiefer, und sind 40° um die Längsachse nach außen gerollt, damit die breite Fläche von
  vorn wie von der Seite zu sehen ist. Starr an `chest`, sie drehen also mit dem Oberkörper. Der
  rechte Oberarm liegt darüber, der Unterarm greift vorn auf die Bretter (`bewegung.arm_bretter`).
  Länger oder flacher passt nicht: um die Achse sind 0,65 m frei, schräg (45°-Ansichten) zählen
  Seitenabstand und Länge zusammen; auf der Schulter stießen sie oben an die Zelle. So bleiben in
  den Schrägansichten 2 px Rand, eingepasst wird nichts.
- **Feuerkrieger:** offener Helm (Kuppel bis zur Stirn, Stirnreif, Nasenschutz, Bügel, große
  gebogene Hörner), Lendenschurz, und um jede Faust eine Flamme (`Flamme`, `flammen_bauen`).
  Eine dritte Flamme sitzt zwischen den Händen: die Flammensäule im Idle und der wachsende
  Feuerball beim Wurf. Die Leichen sind ohne Flammen, im Wasser brennen sie klein.
- **Priester:** Doktorhut (Kappe und Deckel im Material der Stammesfarbe, Quaste grau), ärmellose
  graue Robe mit schrägem Kragenband und Schärpe, Rock bis unters Knie, darunter ein eng
  anliegendes Unterkleid in derselben Farbe (klafft der Rock beim Purzeln oder Sitzen, sieht man
  Stoff statt Haut). Kein Lendenschurz. Das rote Buch hält die linke Hand; beim Predigen ist
  stattdessen das aufgeschlagene Buch zu sehen (`zeigen` in `CLIPS`).
- **Freie Teile:** Flammen und Bücher hängen an keinem Knochen. Nach jeder Haltung ruft die Figur
  `Figur.nach` auf; die Funktionen dort stellen die Teile in der Welt (`buch_stellen`,
  `flammen_bauen`). Was sie tun sollen, sagt die Haltung über `fx` (Tabelle `FX` in
  `bewegung.py`): Größe der Handflammen, Radius, Höhe und Vorhalt der mittleren Flamme, Flughöhe
  und Drehung des Buchs, Flackerphase. So brennt eine Flamme immer nach oben, egal wie die Hand
  steht, und das Buch kann die Hand verlassen.
- **Flammen** bestehen aus drei Schalen (Rand, Glut, Kern). Die inneren sind flach und liegen
  zur Kamera hin vor der äußeren, damit man sie wie gezeichnet ineinander sieht; `aufnehmen_comic`
  richtet sie dafür vor jedem Bild neu aus. Sie bekommen keine Lichtstufen und keine Linien, ihre
  Außenlinie ist rot (`GLUT_KONTUR`).
- Farben stehen in `FARBEN` (sRGB). `STAMMESFARBE = 'tuch'`: dieses Material wird im Farbsheet
  fast weiß (`TUCH_HELL`) und in der Maske weiß; das Spiel multipliziert die Stammesfarbe darauf.

## Bewegungen (`bewegung.py`)

Eine Haltung ist eine Liste von Drehungen je Knochen, gebaut aus `arm()`, `bein()`, `rumpf()`
(was die Stellgrößen bedeuten, steht dort). Die Achsen gelten in der Ruhehaltung, gedreht wird
relativ zum Elternknochen. Ein Clip ist eine Funktion `(figur, einheit, bild, anzahl) -> Pose`;
`figur.folge([(zeit, haltung, kurve), …], t)` blendet zwischen Haltungen.

- **Feste Fußziele** (`fz`, `fuesse`): der Fuß bleibt an seinem Ort, das Bein folgt (das Knie
  beugt sich nach Bedarf). Alle Clips aus dem Stand nutzen das; verlagert sich der Körper
  (`ort`), bleiben die Füße stehen. Gehen, Sitzen, Purzeln, Flug rechnen die Beine direkt.
- **Boden:** nach jeder Haltung wird der tiefste Punkt des Körpers auf den Boden gesetzt
  (`boden=False` für Flug, Leichen, Ertrinken, Sprung). Das Wippen beim Gehen entsteht daraus.
- **Lendenschurz:** die Lappen hängen senkrecht und legen sich auf den Oberschenkel, der nach
  vorn oder hinten geht (`Figur._legen`).
- **Einpassen in die Zelle:** um die Körperachse passen nur 0,65 m in die 64 px breite Zelle.
  Ragt etwas hinaus, verschiebt `Figur._schub` den Körper (bei festen Fußzielen bleiben die Füße
  stehen); das Protokoll nennt die Verschiebung je Bild in cm. Liegt die Figur am Boden, hebt
  `Figur._heben` sie an, bis nichts unter den Zellrand reicht. Ein Schwert oder Hammer darf
  deshalb nie waagerecht gestreckt sein: die Hiebe enden steil nach unten, beim Purzeln liegt das
  Schwert quer vor dem Bauch.

| Sheet | Bilder × fps | Einheit | Inhalt |
|---|---|---|---|
| `stand` | 1 | alle | Ruhepose |
| `idle` | 8 × 6 | alle | Krieger sieht sich um und hebt den Schild; Techniker hebt den Hammer und sieht ihn an; Brave sieht sich um und kratzt sich am Kopf; Feuerkrieger steckt die Hände zusammen, eine Flamme schießt daraus bis zum Kopf; Priester wirft das Buch hoch (eine Umdrehung) und fängt es |
| `walk` | 8 × 10 | alle | Gehen auf der Stelle |
| `punch` | 8 × 10 (0,8 s) | alle | Hieb mit Schwert bzw. Hammer von der Schulter steil nach unten; Brave: Faustschlag mit rechts, die Linke deckt; Feuerkrieger ebenso, die Faust flammt auf; Priester haut mit dem Buch zu (mit links über die Schulter, rechter Fuß vor) |
| `kick` | 8 × 10 (0,8 s) | alle | Tritt mit rechts |
| `shove` | 8 × 10 (0,8 s) | Brave, Feuerkrieger, Priester | Stoß mit beiden Händen auf Brusthöhe, Schritt nach vorn |
| `throw` | 9 × 6 (1,5 s) | Feuerkrieger | Fernangriff: leicht gebückt, fester Stand, Arme angewinkelt, Hände zusammen. **Bild 1 ist der Abschuss** (das Spiel startet die Animation mit dem Schuss), danach wächst zwischen den Händen der nächste Ball |
| `cast` | 12 × 6 (Schleife, 2 s) | Priester | Predigen: Buch aufgeschlagen auf der Linken, die Rechte gestikuliert (weit zur Seite, nach vorn zeigen, hoch, quer), der Blick wandert durch die Menge und geht einmal ins Buch |
| `sit`, `roll`, `drown` | 1, 8 × 8, 4 × 6 | alle | Sitzen, Purzeln, Ertrinken |
| `airborne` | 8 × 8 | alle | eine Zeile: waagerecht mit dem Bauch nach unten, je Bild 45° um die Hochachse weitergedreht, Arme und Beine rudern; liegend schräg von der Seite |
| `dead_back`, `dead_front` | 1, 1 | alle | eine Zeile: Bauchlage, liegend schräg von der Seite; Kopf links und näher bzw. Kopf rechts und weiter weg |
| `attack` | 6 × 6 | Techniker, Brave | Techniker: Hämmern vor sich (Bauen, Reparieren). Brave: „Lufthammer“, die rechte Faust hämmert wie mit einem unsichtbaren Hammer zweimal je Durchlauf auf die vorgehaltene Linke (Hacken, Bauen, Pflanzen) |
| `jump` | 2 | Techniker, Brave | Bild 1 Ruhepose, Bild 2 in der Luft, Knie hoch angezogen, Arme oben. Das Spiel wählt das Bild nach der Hüpfhöhe (`UnitRenderer.HOP_RATE`, `HOP_HEIGHT`) |
| `carry`, `carry_walk` | 1, 8 × 10 | Techniker, Brave | Stamm auf der Schulter, stehend und gehend |
| `carry_meat`, `carry_meat_walk` | 1, 8 × 10 | Techniker, Brave | seit 2026-12-21: Jagdbeute, eine Keule mit Knochen auf der rechten Schulter (`keule_bauen`, Haltung wie beim Stamm), stehend und gehend; im Spiel, Abnahme offen |
| `carry_boards`, `carry_boards_walk` | 1, 8 × 10 | Techniker, Brave | seit 2026-12-20: zwei Bretter unter dem rechten Arm, stehend und gehend; beim Gehen schwingt der linke Arm frei. Im Spiel in `assets\units\brave` und `technician`, Manifest mit `carry_boards` (fps 1) und `carry_boards_walk` (fps 10); der Platzhalter (`PlaceholderSprites.BOARD_CARRIER_KINDS`) nimmt den des Stamms. Umschalten tut die Spiellogik (`Brave`) |

**Flug (`art='flug'`):** gerendert wie die Leichen, die Figur liegt aber in der Luft:
`liegen(-45 − 360·i/n, …, mitte=False)` dreht sie je Bild um die Hochachse durch die Hüfte
weiter, die Haltung schließt nach n Bildern. Kamerahöhe `FLUG_HOEHE` = 28° (flacher als bei den
Leichen, sonst passt die Figur der Länge nach nicht in die 64 px, wenn sie zur Kamera zeigt).
`flug_tief` misst vorab alle Bilder aus und legt sie zusammen mittig ins Querbild; das Protokoll
nennt die Lage und die Größe aller Bilder zusammen (Krieger 93 × 61, Techniker 93 × 57, Brave 93 × 53 von
96 × 64 px). Der Waffenarm liegt am Körper, nur der andere rudert: mit gestrecktem Schwert passt
die Figur nicht in jede Richtung. Beim Brave rudern beide Arme.

**Leichen (`art='liegt'`):** `liegen(drehung, …)` kippt die Figur auf den Bauch und dreht sie um
die Hochachse (−70: Kopf links und näher, die linke Seite liegt zur Kamera; 110: Kopf rechts und
weiter weg). Gerendert wird quer (96 × 64) mit `LIEGE_HOEHE` = 32° Kamerahöhe und gegen den
Uhrzeigersinn in die Zelle gedreht; das Spiel dreht die Zelle zurück (`UnitRenderer.LIE_ROLL`).
Die Mitte der Figur liegt `LIEGE_TIEF` = 9 px unter der Mittellinie, dort ist im Spiel der
Fußpunkt. Arme liegen in der Bodenebene (`dreh=-85` beugt den Ellbogen zum Kopf statt in den
Boden); der Arm auf der Kameraseite liegt am Körper, sonst reicht er unter den Bildrand.
`udreh=-90` legt den Schild flach, `hand_kipp` das Schwert (−24) und den Hammer (−32) in die
Linie des Unterarms.

## Sheets rendern

Workbench, je Zelle zwei Durchgänge (`aufnehmen_comic`): flache Materialfarben, dazu das Licht
auf Weiß in drei Stufen (Schatten, Grundton, Glanz; Schwellen aus `LICHT_BEZUG`); wo zwei Farben
aneinanderstoßen, eine dunkle Linie. Gerechnet wie `tests\tool_render_unit_sprites.gd`: Kamera
22° über dem Horizont, achtfach gerendert und gemittelt, Alpha hart, 1 px Kontur. Maßstab
`PX_JE_M` = 46: der Krieger ist stehend 80–83 px hoch, Techniker und Brave 78–81 (Feuerkrieger: 84).

Das Protokoll meldet je Sheet die Höhe der Figur und jede Zelle, in der oben oder seitlich
weniger als 2 px frei sind (`ANGESCHNITTEN`).

## Stand und Offenes (2026-12-11)

- Alle drei Einheiten sind eingebaut (`assets\units\brave`, `warrior`, `technician`).
  `sheets_pruefen.py`: Brave und Techniker in Ordnung; Krieger ein Hinweis (`walk`, Rückenansicht 4 % höher
  als die Ruhepose, weil der hintere Fuß zur Kamera hin tiefer reicht).
- Die vier Krieger-Sheets aus dem Generator (`airborne`, `dead_back`, `dead_front`, `sit`) sind
  durch die gerenderten ersetzt; die alten stehen in der Git-Historie.
- Angesehen sind die Sheets als Standbilder und im GIF, **nicht im laufenden Spiel**. Das gilt
  auch für Flug und Leichen vom 2026-12-11. Am Spielcode ist dafür nichts geändert: es kippt
  Leichen und Flug wie bisher um 90°.
- Brave (2026-12-11): alle 16 Sheets gerendert, die neun Sheets aus dem Generator sind ersetzt
  (alte Fassung in der Git-Historie). Die Haltungen sind ohne eigene Abnahme entstanden.
  Rückmeldung des Auftraggebers vom selben Tag: die erste Arbeitsbewegung (beide Arme schlagen
  mit einer Kniebeuge nach unten) war schlecht, er „haut nur die Arme runter“; gewünscht war
  etwa ein Lufthammer mit einer oder beiden Händen. Beim Hüpfen sollten die Beine höher, und das
  Hüpfen im Spiel darf etwas langsamer laufen. Umgesetzt: `attack` als Lufthammer mit der
  rechten Faust, `jump` mit angezogenen Knien (auch beim Techniker, gleiche Haltung), Hüpfen im
  Spiel 393 statt 262 ms je Sprung.
- Feuerkrieger und Priester (2026-12-11 abends): je 13 Sheets gerendert und in
  `assets\units\firewarrior` und `preacher` eingebaut; die Sheets aus dem Generator sind ersetzt
  (alte Fassung in der Git-Historie). Entwurf und Haltungen sind ohne eigene Abnahme entstanden.
  Angesehen als Standbilder, im GIF und über `tests\diag_unit_sprites_look.gd` im Renderer des
  Spiels, nicht in einer laufenden Partie. `sheets_pruefen.py` meldet nur Hinweise: `throw` und
  `cast` beginnen absichtlich nicht in der Ruhepose (Abschuss bzw. Schleife), beim Feuerkrieger
  `walk` von hinten 4 % höher als die Ruhepose.
- Der Feuerkrieger schlägt im Spiel nie mit der Faust, der Priester tritt nie
  (`Balance.FIREWARRIOR_*_CHANCE`, `PREACHER_KICK_CHANCE`); `punch` bzw. `kick` sind trotzdem
  gerendert, falls sich das ändert.
- Bretter (2026-12-20): `-- brave sheets carry_boards,carry_boards_walk` und dasselbe für
  `techniker`, nach `assets\units\brave` und `technician` kopiert (nur die vier neuen PNGs und
  `manifest.json`). Zur Probe sind `stand`, `idle`, `walk`, `carry`, `carry_walk` mit dem neuen Code
  neu gerendert: Bildpunkt für Bildpunkt gleich mit den Sheets im Spiel (das versteckte Teil
  `Bretter` ändert nichts). Kein Bild angeschnitten, nichts eingepasst; `sheets_pruefen.py`: beide
  in Ordnung. Angesehen als Standbilder und im GIF, nicht in einer laufenden Partie. Die Haltung ist
  ohne Abnahme entstanden. Die Kopie der Baukette in `gymnastikschuh\einheiten` ist **nicht**
  nachgezogen.

## Werwölfin (`wolf.py`, Einheit `werwoelfin`)

**Seit 2026-12-23 nicht mehr im Spiel, nur noch Bauvorlage der wilden Werwölfin (nächster Abschnitt).** Was hier zum Einbau
steht, ist der frühere Stand.

Seit 2026-12-11. **Stand: Modell vom Auftraggeber abgenommen (zweite Fassung), alle 13 Sheets
gerendert nach `sheets\shaman_werewolf` und seit 2026-12-11 abends im Spiel eingebaut
(`assets\units\shaman_werewolf`, nur das Aussehen); Abnahme der Animationen offen.**
Einbauen wie bei den Fußeinheiten, Zielordner `assets\units\shaman_werewolf`; Bild aus dem
Spiel-Renderer: `tests\diag_shaman_looks.gd` (ohne `--headless`).
Die Werwölfin ist die erste der drei wählbaren Schamaninnen (`docs\game_spec.md` §4 „Drei
Schamaninnen zur Wahl“, im Spiel später `assets\units\shaman_werewolf`).

**Vorgaben des Auftraggebers (2026-12-11):** weibliche Figur, Fell silbergrau, keine Kleidung außer
Halsband und zwei Armreifen, die die Stammesfarbe tragen. Grobvorlage war sein früherer Entwurf
`ronja.blend` (dort nur die große Insel im Objekt `body`; `body.001`, `kopf` und die losen
Krallen, Zähne und Augen sind Kopiervorlagen). Der Kopf der Vorlage sollte neu, der Rest durfte es.
Erst das Modell abnehmen lassen, dann Animationen.

```powershell
& $B --background --factory-startup --python D:\game\Populous-TheEnd\tools\einheiten\einheit_bauen.py -- werwoelfin entwurf
```

```powershell
& $B --background --factory-startup --python D:\game\Populous-TheEnd\tools\einheiten\einheit_bauen.py -- werwoelfin sheets
```

`entwurf` schreibt (rund 1,5 min) `bilder\werwoelfin_entwurf.png`, `_kopf.png` (Kopf groß aus vier
Richtungen), `_spielgroesse_x5.png`, `_ruhe.png` und `werkbank\werwoelfin.blend`. `sheets` (rund
4 min, einzelne mit drittem Argument wie bei den Fußeinheiten) schreibt nach
`sheets\shaman_werewolf`; Vorschau und Prüfung wie oben (`vorschau.py`, `sheets_pruefen.py`).

- **Aus der Vorlage übernommen:** Zehengänger-Beine (Knie vorn, Sprunggelenk hinten, langer
  Mittelfuß, Pfote), buschige Rute, breite Hüften, schmale Taille, Wolfskopf mit Stehohren. Neu
  aus Code gebaut, kein Netz der Vorlage ist geladen. Scheitel 1,74 m, Ohrspitzen 1,85 m.
- **Rückmeldung zum ersten Entwurf (2026-12-11):** alles wirkte dürr und schmal. Gewünscht: Hände
  größer, mehr Klauen als normale Hände und fließend aus dem Arm; mehr Struktur und etwas mehr
  Muskeln an Armen und Beinen; Füße größer und mächtiger; Schultern etwas breiter, aber nicht zu
  männlich, die Arme wirkten angeklebt. Umgesetzt am selben Tag: Schultergürtel (Kappenmuskel,
  Schlüsselbein, Füllung zur Achsel), Schulter 12 mm weiter außen, Muskelpakete an Oberarm,
  Unterarm, Schenkel und Wade, Rumpf breiter und tiefer, Pranke mit Handwurzel im Querschnitt des
  Unterarms (rund 18 cm ohne Krallen), Pfote rund ein Drittel größer. Vorher und nachher von vorn:
  `bilder\werwoelfin_vergleich.png`. Diese Fassung hat er am selben Tag abgenommen („Passt, animieren“).
- **Aufbau:** Rumpf, Arme, Beine und Rute sind eine Haut wie bei den Fußeinheiten (Voxel-Netz
  6 mm, Gewichte aus Bone Heat). Kopf, Hände und Pfoten sind feiner gebaut (3 bis 3,5 mm), hängen
  starr an `head`, `hand`, `toe` und sind in dasselbe Objekt `Koerper` gefügt. Die Naht am
  Handgelenk verdeckt der Armreif. Ohren sind saubere Schläuche (nicht verschmolzen), damit das
  Innenohr passt. Der Kopf ist um `KOPF_MASS` (1,10) vergrößert.
- **Fell:** drei Materialien desselben Netzes, nach der Lage der Fläche vergeben (`ton_koerper`,
  `ton_kopf`): `pelz` silbergrau, `pelz_hell` (Kehle, Brust, Bauch, Backen, Schnauze unten,
  Hände, Pfoten, Rutenspitze), `pelz_dunkel` (Scheitel, Aalstrich, Ohrspitzen). Zwischen den
  Felltönen zieht der Renderer keine Linie (`PELZ`, `ohne_pelzgrenzen` in `einheit_bauen.py`).
  Fellzacken (`buschel`): Backen, Nacken, Schopf, Brust, Ellbogen, Rute.
- **Stammesfarbe:** Halsband und beide Armreife im Material `tuch`. In der Spielzelle sind das
  je 2 bis 3 Bildpunkte, deutlich weniger Fläche als der Lendenschurz der Fußeinheiten.
- **Skelett:** dieselben Knochennamen wie die Fußeinheiten, damit `bewegung.py` passt: `foot`
  ist der Mittelfuß (Sprunggelenk bis Ballen), `toe` die Pfote; als „Knöchel“ der festen
  Fußziele gilt das Sprunggelenk (`HOCKE`). Dazu `tail1` bis `tail4`. Die Schurzknochen gibt
  es, sie verformen nichts. Ohren und Kiefer haben keine Knochen.
- **Ruhepose** (`bewegung.stand`): Arme 14° ab, die Rute schwingt zu ihrer Linken, damit sie
  von vorn nicht zwischen den Beinen hängt.
- **Clips** stehen in `wolf_clips.py` (von `bewegung.py` am Ende geladen, `CLIPS['werwoelfin']`).
  Die Stellgrößen von `bein()` gelten gegen die Ruhehaltung, in der Knie (rund 50°) und
  Sprunggelenk (rund 55°) schon gebeugt sind; was die Werte bei der Werwölfin bedeuten, steht im
  Kopf der Datei. `rute()` stellt die vier Rutenknochen, `hals()` den Hals.

  | Sheet | Bilder × fps | Inhalt |
  |---|---|---|
  | `stand` | 1 | Ruhepose |
  | `idle` | 8 × 6 | heult: duckt sich kurz, wirft Kopf und Brust zurück, Klauen nach unten hinten, Rute hoch |
  | `walk` | 8 × 10 | rennt auf der Stelle, Oberkörper vorgebeugt, Arme angewinkelt, die Rute pendelt |
  | `cast` | 8 × 8 (Schleife) | beide Klauen erhoben und auseinander, dann stößt sie sie vor |
  | `punch` | 8 × 10 | Klauenhieb mit rechts, neben dem Kopf ausgeholt, schräg nach unten |
  | `kick` | 8 × 10 | Tritt mit rechts: Knie hoch, die Pfote schnellt vor |
  | `shove` | 8 × 10 | Stoß mit beiden Klauen |
  | `sit` | 1 | sitzt am Boden, Beine nach vorn, Hände stützen zwischen den Knien, Rute neben ihr |
  | `roll`, `drown` | 8 × 8, 4 × 6 | Purzeln, Ertrinken |
  | `airborne` | 8 × 8 | Flug wie bei den Fußeinheiten, die Rute weht hinterher (alle Bilder 91 × 59 px) |
  | `dead_back`, `dead_front` | 1, 1 | Bauchlage wie bei den Fußeinheiten, Rute am Boden |

  `attack`, `jump`, `carry` gibt es nicht: die Schamanin arbeitet, hüpft und trägt nicht.
- **Zellrand:** Rute nach hinten und Arme nach vorn zusammen sind schnell breiter als die Zelle
  (1,3 m). In `cast`, `shove`, `walk` hängt die Rute deshalb tief, und die Arme bleiben
  angewinkelt. Beim Heulen rückt der Körper 10 cm vor (Protokoll: „eingepasst“), das liest sich
  als Brust heraus. Der Tritt ist kurz gehalten, sonst rutscht der Körper 22 cm zurück.
- **Prüfung 2026-12-11:** kein Bild angeschnitten; `sheets_pruefen.py` meldet zwei Hinweise
  (`cast` beginnt als Schleife nicht in der Ruhepose, `walk` von hinten 4 % höher als die
  Ruhepose). Angesehen als Standbilder und im GIF (`bilder\vorschau\shaman_werewolf.gif`),
  nicht im Spiel.
- **Offen:** Abnahme der Animationen (alle Haltungen sind meine Wahl). Einbau im Spiel: die
  Sheets nach `assets\units\shaman_werewolf` kopieren und `Unit.sprite_kind()` aus
  `plans\10n_shaman_kinds.md` Schritt 7 umsetzen; bis dahin zeigt das Spiel die alte Schamanin.
  Ohren und Kiefer haben keine Knochen (das Maul bleibt beim Heulen zu).

## Wilde Werwölfin (`wolf_wild.py`, `wolf_wild_clips.py`, Einheit `werwoelfin_wild`)

Seit 2026-12-23. **Abgenommen („Passt, einbauen“) und im Spiel: so sieht die Werwölfin jetzt überall aus.** Die Werwölfin
oben gibt es nur noch als Bauvorlage (`wolf.py` liefert Rumpf, Arme und Hände); ihre Sheets und ihr Modell sind seit 2026-12-23 aus `assets` gelöscht
(im Git-Verlauf bis `50935b6`).

**Einbau:** Die Kennung bleibt `shaman_werewolf`; `UnitSpriteLibrary.ART_FOLDERS` leitet nur den Bilderordner auf
`assets\units\shaman_werewolf_wild` um. Dazu `ShamanStage.MODELS` (3D-Modell im Kampagnenmenü), das Medaillon
(`portraets.py <bilder> werewolf`) und das Handbuchbild (`tests\render_handbook_images.gd`).

**Vorgaben des Auftraggebers (2026-12-23):** Werwölfin und Fuchsmagierin wirken zu comicartig, besonders der Kopf;
realistischer, ohne viel mehr Geometrie, Zähne sichtbar, Kopfgröße und Halslänge passend; zunächst nur die Werwölfin.
Referenz ist sein Bild eines fast schwarzen Wolfs mit gefletschten Zähnen. Die Zähne sind nicht die ganze Zeit
gefletscht; in Ruhe schauen nur die oberen Eckzähne heraus. Augen leuchtend gelb. Körper etwas muskulöser, Busen etwas betonter. Kein goldener Anhänger am Halsband.

```powershell
& $B --background --factory-startup --python D:\game\Populous-TheEnd\tools\einheiten\einheit_bauen.py -- werwoelfin_wild entwurf
```

Ebenso `sheets` (nach `sheets\shaman_werewolf_wild`, von dort nach `assets\units\shaman_werewolf_wild` kopieren) und `menue`
(direkt nach `assets\models\shamans\werewolf_wild.glb`), danach `--headless --import`. `entwurf` zeigt den Kopf in `bilder\werwoelfin_wild_kopf.png` oben ruhig, unten gefletscht. Das 3D-Modell mit dem
Fell des Spiels zeigt `modell_ansehen.gd` (Aufruf im Kopf der Datei).

- **Aus `wolf.py`:** Rumpf, Arme, Hände, Skelett. `rumpf_bauen(mehr=..., bein=...)` nimmt zusätzliche Teile vor dem
  Verschmelzen auf: Hals, Mähne, Rute (`rumpf_mehr`), Muskeln (`muskeln`) und die Beine aus `bein_natur.py`.
- **Hinterkopf (abgenommen 2026-12-23):** Scheitel 2 cm höher, hinten 1,7 cm voller (`HIRN_ORT`, `HIRN_R`), Ohren
  mit angehoben (`OHR_FUSS_Z`), Nackenfell (`NACKEN`). Anlass: die Schnauze war 66 % so hoch wie der ganze Kopf, jetzt 60 % (Fuchsmagierin 54 %).
  Danach das Gesicht angepasst (mit dem hohen Schädel sah es nach Neandertaler aus): Augen 1 cm höher und weiter zur Seite gedreht
  (`AUGE_Z`, `augen_achsen`), Brauenwulst fast weg, Stirn steigt flacher an, Grau vom Nasenrücken bis auf den Scheitel. Kiefer unverändert.
- **Beine und Pfoten (`bein_natur.py`, abgenommen 2026-12-23):** kräftiger Oberschenkel, Sprunggelenk als Ecke nach hinten
  (Gelenk 4 cm weiter hinten als in `wolf.py`), schmaler Mittelfuß, der zur Pfote breiter wird, vier hohe Zehen, längere Krallen, Fellzotteln.
  Nahaufnahme: `bilder/werwoelfin_wild_beine.png` (Modus `entwurf`). Wer die Beine an eine andere Figur setzt, prüft Sitzen und Flug neu: die Winkel
  gelten gegen die Ruhehaltung, dort steht das Sprunggelenk weiter hinten (hier eigene Clips `c_sit`, `c_airborne`).
  Abwandeln: `bein(schlank=…, fell=…, zotteln=…)` und `pfote_bauen(kralle=…, mass=…)`; ohne Angaben kommt das Bein der Werwölfin heraus.
- **Kopf:** Volumenform aus Abstandsfunktionen (`kopf_feld`), als Netz abgetastet (`feld_netz`). Formen in `SCHNAUZE`, `KIEFER`,
  `KRAUSE`, `_grundform`; Größe `KOPF_MASS`, Lage `KOPF_ORT`. Auf Wunsch des Auftraggebers (2026-12-23) Augen 15 % größer
  (`AUGE_MASS`) und Oberkiefer 10 % dünner (`SCHNAUZE_MASS`, Breite; `SCHNAUZE_HOEHE` 0,855, zum Auge hin auslaufend). Zähne, Zunge, Augen und Nase sind eigene kleine Teile.
- **Maul:** gebaut ist der Kopf gefletscht. Zwei Knochen schließen es: `jaw` (Unterkiefer) und `lefze` (Oberlippe legt sich
  über die Zähne). `maul(0)` = zu, `maul(1)` = gefletscht, 1,5 = weit offen; je Clip in `MAUL`. Beim Ändern der Zahnlängen
  den Kopf mit `maul(0)` ansehen, sonst schauen Spitzen heraus. Nur die oberen Eckzähne sollen das: sie sitzen außen vor
  dem Unterkiefer (x 0,0282, bewusst nicht mit der Schnauze verschmälert) und sind länger, als die Lefze herunterreicht.
- **Sitzen** ist ein eigener Clip (`c_sit`, `EIGENE`): Gesäß, Füße und Rute am Boden, je eine Hand liegt auf jedem Knie (am Netz
  gemessen: je Hand 1 cm Abstand zum Knie, nichts durchdringt sich). In
  `wolf_clips.c_sit` drückt die nach unten zeigende Rute die Figur vom Boden hoch, die Hände hängen dann in der Luft
  unter den Beinen (Hinweis des Auftraggebers, 2026-12-23).
- **Farbe und Haarlänge** stehen je Punkt im Netz (Attribute `farbe`, `haar`). Die Sheets nehmen dafür `wolf_wild.aufnehmen`
  statt `aufnehmen_comic`: weiches Licht, Linien nur um die Stammesfarbe, in Spielgröße heller und mit verbreiterter Iris.
- **Netzgröße im 3D-Modell:** Körper 48.000 Punkte wie bei der Werwölfin (`menue.PUNKTE_WILD`), dazu rund 6.000 Flächen für Zähne,
  Zunge, Augen und Nase.
- **Prüfung 2026-12-23:** kein Bild angeschnitten; `sheets_pruefen.py` meldet dieselben zwei Hinweise wie bei der Werwölfin.
  Werwölfin und Fuchsmagierin nach dem Umbau stichprobenweise (`stand`, `punch`) pixelgleich mit `assets\units`.
- Diese Variante liegt nur hier, nicht in der Kopie unter `gymnastikschuh\einheiten`.

## Lamia (`lamia.py`, `lamia_clips.py`, Einheit `lamia`)

**Seit 2026-12-24 kommen die Sheets im Spiel aus der feinen Figur `lamia_fein`** (Schlangenkopf, Klauen, Abschnitt oben):
`lamia_fein sheets [clip,clip]` schreibt nach `sheets\shaman_lamia`. Die Clips sind die aus `lamia_clips.py`; `lamia_fein_clips.py`
öffnet dazu das Maul (`MAUL`, Grad je Bild) und hält die Klauen offen statt gefaltet. `fuer_sheets()` in `lamia_fein.py` legt Farbe und
Stammesfarbe je Punkt an, das Bild macht `echse_natur.aufnehmen()`. Nur für die Sheets übertrieben, weil ein Bildpunkt gut 2 cm breit ist:
Fänge (`lamia_kopf.SPIEL_FANG`), Klauen 25 % größer, Augen ganz gelb und 1,6-mal so groß, Kiefer hinter den Fängen dunkler, helle Töne
gedeckter (`GEDECKT`). `lamia sheets` schreibt nur noch nach `sheets\shaman_lamia_alt`; der Rest dieses Abschnitts beschreibt die alte
Figur, deren Skelett, Schwanz und Clips weiter verwendet werden.

Seit 2026-12-11. **Stand: das Modell ist abgenommen („ja, passt, kannst die Animationen umsetzen“,
2026-12-11). Alle 13 Sheets sind gerendert (`sheets\shaman_lamia`), die Abnahme der Animationen
ist offen; seit 2026-12-11 spätabends im Spiel eingebaut (`assets\units\shaman_lamia`, nur das
Aussehen).** Die Lamia ist die vierte wählbare Schamanin (`plans\10n_shaman_kinds.md`,
`docs\game_spec.md` §4; Zielordner steht in `ORDNER_IM_SPIEL`).

**Vorgaben des Auftraggebers (2026-12-11):** eine Lamia, „etwas religiös angehaucht“. Ab der Hüfte
ein **roter Schuppenschwanz mit rosa Unterseite**, länger als Beine, aber etwas geschlängelt, damit
er nicht zu viel Platz braucht. Ab der Hüfte aufwärts ein **menschlicher, weiblicher Oberkörper**.
**Haare in Stammesfarbe**, keine Kleidung, lange Kopfhaare verdecken die Brust etwas. **Spitze
Ohren**, die unter dem Haar hervorragen. Erst das Modell abnehmen lassen, dann Animationen.

**Vorgaben zu den Animationen (2026-12-11):** den Schwanz für die Beinarbeit benutzen.
**Schlängeln statt Laufen**; der **Tritt ist ein Hauen mit dem Schwanz**; im **Idle** soll sich
auch der Schwanz bewegen; beim **Rollen und im Flug muss der Schwanz im Bild bleiben**, darf es
aber ausnutzen.

```powershell
& $B --background --factory-startup --python D:\game\Populous-TheEnd\tools\einheiten\einheit_bauen.py -- lamia entwurf
& $B --background --factory-startup --python D:\game\Populous-TheEnd\tools\einheiten\einheit_bauen.py -- lamia sheets [walk,kick]
```

`entwurf` schreibt (wenige Minuten) `bilder\lamia_entwurf.png`, `_kopf.png` (Kopf und Brust groß aus
vier Richtungen), `_spielgroesse_x5.png`, `_ruhe.png` und `werkbank\lamia.blend`. `sheets`
schreibt nach `sheets\shaman_lamia` (je Sheet mit acht Bildern rund 20 s, dazu jedes Mal der Bau der
Figur).
`bilder\lamia_animationen.png` zeigt alle Clips auf einem Blatt (von Hand aus den Sheets
zusammengesetzt), `bilder\vorschau\shaman_lamia*.png` und `.gif` kommen aus `vorschau.py`.

- **Nicht vorgegeben, meine Wahl (zur Abnahme):** Was „religiös angehaucht“ heißt, war offen. Da
  Kleidung ausgeschlossen ist, steckt es im Schmuck: ein goldener **Stirnreif mit Sonnenscheibe**,
  eine **Gebetskette** aus goldenen Perlen mit rundem Amulett (roter Stein) und goldene Reife an
  Handgelenk und Oberarm. Für die Animationen gedacht: im Idle faltet sie die Hände, beim Zaubern
  eine Segensgeste. Ebenfalls meine Wahl: helle Haut, bernsteinfarbene Augen mit Schlitzpupille,
  das Rautenmuster der Schuppen, die Form des Schwanzes am Boden.
- **Maße:** Scheitel 1,80 m (Kopf der Grundfigur, `E.KOPF`, `E.KOPF_MASS`), Hüfte auf 0,93 m,
  Schwanz **2,80 m** lang (Beine der Fußeinheiten: 0,9 m). In der Spielzelle 81 bis 83 px hoch.
- **Rückmeldung zum ersten Entwurf (2026-12-11):** der Schwanz sollte noch etwas länger und dafür
  mehr gekringelt sein. Die erste Fassung hatte 1,91 m und lag als offener Ring rechts hinter
  ihr; jetzt 2,80 m als Schnecke.
- **Schwanz** (`SCHWANZ`, Mittellinie mit halber Breite und Höhe; `bahn()` tastet sie als
  Catmull-Rom-Kurve ab): unter der Hüfte steht er in einem S (der Bauch wölbt sich vor, die Mitte
  schwingt nach rechts), dreht sich wie eine Wendeltreppe nach vorn links auf den Boden und liegt
  dort als Schnecke (`schnecke()`, `SCHNECKE_*`): eine volle Windung um ihren Fuß, die nach außen
  weiter wird (Radius 0,14 bis 0,31 m) und dabei dünner; die Spitze hebt sich und dreht nach
  innen. Die Windung läuft vorn am Fuß vorbei. Als gerade Säule las er sich in der Spielgröße von
  hinten wie ein rotes Bein, deshalb das S.
- **Zelle:** am Boden darf nichts weiter als 0,347 m von der Zellachse liegen, sonst hebt
  `Figur._heben` die ganze Figur an (was der Kamera näher ist, erscheint tiefer). Länger wird der
  Schwanz deshalb nur durch Rollen, nicht durch Auslegen. Die fertige Figur wird um `VERSATZ`
  (3 cm nach rechts, 1 cm nach hinten) verschoben, damit die Schnecke um die Achse liegt. Das
  Protokoll nennt den Grundriss je Blickrichtung („Grundriss am Boden“, jetzt 0,340 m). In der
  Höhe ist mehr Platz: dort darf der Schwanz weiter ausschwingen, und die Spitze ist angehoben.
  Zwischen den Windungen bleiben mindestens 1,5 cm Luft, sonst verschmilzt das Voxel-Netz sie.
- **Aufbau:** Rumpf, Kopf, Arme und Schwanz sind eine Haut (Voxel-Netz 6 mm, Gewichte am
  Oberkörper aus Bone Heat, am Schwanz nach der Länge, siehe „Skelett“), Schultergürtel und
  Muskeln wie bei der Werwölfin. Die Hände sind feiner gebaut (3 mm),
  hängen starr an `hand` und sind in `Koerper` gefügt; die Naht verdeckt der Armreif.
- **Farben:** fünf Materialien desselben Netzes, nach der Lage der Fläche am Schwanz vergeben
  (`ton_koerper`: Winkel um die Mittellinie und Länge in Schuppen): `haut_hell`, `schuppe` rot,
  `schuppe_dunkel` (Rautenmuster), `bauch` rosa (Unterseite, stehend ±58° um die Bauchlinie,
  liegend ±42°, `BAUCH_W`), `bauch_dunkel` (Querlinien der Bauchschilde). Die Unterseite zeigt am
  stehenden Teil nach vorn und ab dem Aufsetzpunkt nach unten. Eine Fläche gehört zu dem Stück
  des Schwanzes, auf dessen Oberfläche sie liegt, nicht zur nächsten Mittellinie: neben einer
  dicken Windung liegt die dünne Spitze näher, die Windung bekam so einen rosa Fleck. Die Schuppen reichen an der Hüfte in Bögen bis 0,96 m, vorn tiefer
  (`grenze`). Zwischen Schuppe und Muster zieht der Renderer keine Linie (`OHNE_GRENZEN` in
  `einheit_bauen.py`, dieselbe Behandlung wie die Felltöne der Werwölfin); zwischen Rot und Rosa
  und zwischen Haut und Schuppen bleibt die Linie.
- **Stammesfarbe:** das ganze **Haar** im Material `tuch`: Kappe mit Mittelscheitel, fünf Strähnen
  über den Rücken bis zur Hüfte, je Seite zwei über die Schulter nach vorn auf die Brust, dazu
  zwei seitliche. Viel mehr Fläche als Halsband und Armreife der Werwölfin. Haut (`#E6B08A`) und
  Rosa (`#F2A7B4`) liegen weit genug vom Tuch (Abstand 0,15 bzw. 0,19 statt der Grenze 0,03).
- **Ohren:** lange, flache Blätter (rund 15 cm), seitlich nach hinten oben durch das Haar; eigene
  Schläuche, starr am Kopf.
- **Skelett:** Oberkörper mit den Knochennamen der Fußeinheiten (`hips` bis `head`, `shoulder`,
  `upper_arm`, `forearm`, `hand`), der Schwanz als Kette `tail1` bis `tail48` an `hips`
  (`SCHWANZ_KNOCHEN`, je 5,8 cm; mit den 16 Knochen des Entwurfs ließ er sich nicht schlängeln).
  Beine gibt es nicht: `thigh.L/R` und die Schurzknochen sind Attrappen, die `bewegung.Figur`
  erwartet; sie verformen nichts. `bein()`, `fz()`, `fuesse()` sind für sie nicht zu gebrauchen
  (keine `shin`/`foot`/`toe`).
- **Gewichte am Schwanz** (`schwanz_gewichte`): nicht Bone Heat, sondern nach der Länge. Jeder
  Punkt hängt an den zwei Knochen, zwischen deren Mitten er auf der Mittellinie liegt
  (`zuordner()` sucht das Stück, auf dessen Oberfläche er liegt; dieselbe Zuordnung wie für die
  Farben). Bone Heat rechnet mit dem Abstand im Raum; in der Schnecke liegen die Windungen dicht
  nebeneinander, beim Entrollen zöge eine an der anderen. Nur an der Hüfte (bis 11 cm unter dem
  Anfang) wird mit Bone Heat gemischt. Das Protokoll nennt die Zahl der Kanten zwischen
  entfernten Windungen; ist sie nicht 0, sind Windungen im Voxel-Netz verschmolzen, und der Bau
  bricht ab.
- **Ruhepose** (`bewegung.stand`): Arme 14° ab; der Schwanz liegt so, wie er gebaut ist.
- Ohren und Haar haben keine eigenen Knochen; das lange Haar folgt Hals, Brust und Lende, hebt
  sie einen Arm weit, geht er durch die Strähnen.

### Clips der Lamia (`lamia_clips.py`)

Von `bewegung.py` am Ende geladen (`CLIPS['lamia']`). Die 48 Schwanzknochen stellt kein Clip
einzeln: er beschreibt die **Mittellinie**, der der Schwanz folgen soll (Punkte in der Welt ab
der Wurzel unter der Hüfte, dazu je Punkt die Richtung der Unterseite oder `None` = dreht sich
ohne Verwindung mit), und `anlegen()` legt die Kette darauf und trägt die Knochen als `@tailN`
(Lage in der Welt) in die Haltung ein. Der Oberkörper kommt wie überall aus `pose()`,
`rumpf()`, `arm()` und `Figur.folge`. Drei Wege zu einer Mittellinie:

| Weg | Wofür | Wie |
|---|---|---|
| `ruhelinie()` + `formen()` | Idle, Zaubern, Schlag, Stoß, Hieb, Ertrinken | die Schnecke der Ruhepose; der Stamm folgt der Hüfte (Ort und Drehung), ab 0,8 m liegt er wie gebaut. Eine `Form` ändert ab einer Stelle Steigung (`el`) und Krümmung (`ka`, `kb`) je Punkt; Formen lassen sich mischen (`form_folge`, Zeiten wie `Figur.folge`). `Form()` ohne Angaben ist die Ruhepose, Bild 1 dieser Clips deckt sich deshalb mit `stand` |
| `schlaengeln()`, `sitz()` | Gehen, Sitzen | neu gezogen: ein Bogen von der Hüfte auf den Boden (`kurve`), dort Schlangenlinie bzw. Ring |
| `welle()`, Rad in `c_roll` | Flug, Leichen, Purzeln | in den Maßen der Ruhepose gezogen und mit der Hüfte gedreht (`im_koerper`) |

| Clip | Bilder, fps | Was sie tut |
|---|---|---|
| `idle` | 8, 6 | Andacht: Hände vor der Brust zusammen, Kopf gesenkt; das Schwanzende (ab 1,92 m) richtet sich neben ihr auf wie ein Krummstab (`aufgerichtet`) und wiegt hin und her, sie sieht hin, es legt sich wieder ab |
| `walk` | 8, 10 | Schlängeln: Hüfte 17 cm vor der Achse, Oberkörper vorgebeugt und wiegend; hinter ihr läuft eine Schlangenlinie (Wellenlänge 1,7 m, `WELLE`) durch den Schwanz zur Spitze, das Ende ist aufgerichtet und schwingt mit |
| `cast` | 8, 8 | Schleife: beide Hände erhoben und offen (Anrufung), dann stößt sie den Zauber vor; das Schwanzende richtet sich mit den Armen auf und senkt sich beim Stoß |
| `punch`, `shove` | 8, 10 | Schlag mit der Rechten, Stoß mit beiden Händen; der Stamm geht mit der Hüfte, die Schwanzspitze schnellt als Gegenschwung hoch (`spitze`) |
| `kick` | 8, 10 | Rundschlag statt Tritt (`hieb`): der äußere Ring (ab 1,05 m) hebt sich rund 25 cm vom Boden, sie dreht den Oberkörper weg; dann schnellt der Ring auf (Bogen mit 0,38 m Halbmesser) und fegt vor ihr herum, das Ende läuft an ihrer Linken von hinten nach vorn |
| `sit` | 1 | Hüfte 33 cm tiefer im Ring, Hände im Schoß gefaltet; der Rest des Schwanzes liegt als Schlinge auf dem Ring |
| `roll` | 8, 8 | Rad: Oberkörper vorgebeugt auf dem Radkranz, der Schwanz fast ein voller Kreis (Halbmesser 0,52 m, `RAD`), das Ende läuft innen am Oberkörper vorbei; das Ganze dreht sich vorwärts um die Radmitte über der Zellachse. Von der Seite 55 px hoch und fast so breit wie die Zelle |
| `drown` | 4, 6 | Arme rudern, der Körper windet sich, durch den Schwanz laufen Wellen nach oben |
| `airborne` | 8, 8 | Bauchlage, je Bild 45° weitergedreht; Schlangenlinie mit eingeringelter Spitze (`welle(..., ringel=0.8)`), reicht 0,84 m von der Hüfte, so weit wie der Kopf auf der anderen Seite. Alle Bilder zusammen 93 x 50 von 96 x 64 px |
| `dead_back`, `dead_front` | 1 | Bauchlage, der Schwanz als schlaffe Schlangenlinie am Boden, die Spitze eingeringelt (einmal links, einmal rechts herum) |

- **Was in die Zelle passt, bestimmt jede Schwanzhaltung:** um die Achse 0,65 m, am Boden nur
  0,35 m (siehe „Zelle“ oben). Ein 2,8 m langer Schwanz kann deshalb nie gestreckt liegen oder
  schlagen. Folgen: Im Schlängeln hebt sich alles, was weiter außen liegt, an (`schale()`: je
  10 cm weiter außen 4 cm höher; von der Kamera aus liegt es dann genau am unteren Zellrand,
  man sieht es nicht als Schweben). Der Hieb ist ein waagerechter Rundschlag um sie herum und
  kein Schlag nach vorn: ein erster Versuch als senkrechter Bogen nach vorn reichte 0,8 m weit,
  und auf dem Weg dorthin steht das Ende schräg und reicht noch weiter. In die Höhe ist Platz,
  deshalb richten sich die Enden auf.
- `melden()` schreibt ins Protokoll, wenn eine Mittellinie über 0,65 m von der Achse reicht oder
  die Figur anheben würde; „eingepasst“ in der Zeile des Sheets muss 0/0 bleiben, sonst hat
  `Figur._schub` die Figur verschoben. Stand: nur `cast` (bis 4 cm), `punch` (2 cm) und `shove`
  (6 cm) schieben in einzelnen Bildern, dort reicht der vorgestreckte Arm aus der Zelle (wie bei
  der Werwölfin).
- **Prüfung** (`tools\sprites\sheets_pruefen.py sheets\shaman_lamia`): keine Fehler. Zwei
  Hinweise bleiben und sind so gewollt: `cast` beginnt als Schleife nicht in der Ruhepose (wie
  bei der Werwölfin), und im `walk` ist die Figur von vorn 13 % niedriger, von hinten 6 % höher
  als im Stand. Das ist der Umriss, nicht die Größe: im Stand liegt die Schnecke vor ihr, im
  Schlängeln liegt der Schwanz hinter ihr, und der Oberkörper steht 17 cm vor der Achse.
- **Offen:** Abnahme der Animationen. Eingebaut ist sie seit 2026-12-11 spätabends (Sheets in
  `assets\units\shaman_lamia`, `tests\test_shaman_kinds.gd` prüft die eigenen Sheets; Bild aus dem
  Spiel: `tests\diag_shaman_looks.gd -- <ordner> lamia`). Neue Sheets dorthin kopieren und
  `--headless --import` laufen lassen. `vorschau.py` nimmt `cast` und `shove` nicht ins
  GIF auf (feste Liste `reihenfolge`); die Einzelblätter gibt es.

## Harpie (`harpie.py`, `harpie_clips.py`, Einheit `harpie`)

**Seit 2026-12-23 kommen die Sheets im Spiel aus der feinen Figur `harpie_fein`** (Vogelkopf, neue Beine, Abschnitt „Harpie mit
Schnabel“ oben): `harpie_fein sheets [clip,clip]` schreibt nach `sheets\shaman_harpy`, die Clips stehen in `harpie_fein_clips.py`.
Die Beine stehen wie im Menü auf festen Ballen (`steht()` nimmt die Stellgrößen von `menue_clips.HARPIE`). `walk`: der Kopf bleibt je
Schritt drei Bilder stehen und schnellt nach; `punch`: Schnabelhieb; `sit`: Vogelhocke; `idle`: 16 Bilder mit 7 fps. `roll` (enge
Kugel), `airborne` (Beine angezogen) und `fly` (vorgeneigt, die Fänge hängen wie bei einem Greifvogel) haben eigene Beine, weil die
längeren sonst nicht in die Zelle passen. `fly` hat einen festen Platz in der Zelle: einzeln eingepasst zittert der Körper bis 18 cm,
nur die Flügelspitzen sind wie bisher angeschnitten. `drown`, der Flügelschlag und die Leichen kommen von hier, dazu eingerollte
Krallen und der Schnabel. Farben: `fuer_sheets()`
legt je Punkt Farbe und Stammesfarbe an (Haar, Scheitelfedern), das Bild macht `echse_natur.aufnehmen()`. Schnelle Vorschau ohne
Bau: `harpie_fein posen walk,punch` (Figur aus dem letzten Bau mit `menue`). `harpie sheets` schreibt nur noch nach
`sheets\shaman_harpy_alt`; der Rest dieses Abschnitts beschreibt die alte Figur, deren Skelett und Schwingen weiter verwendet werden.

Seit 2026-12-11. **Stand: das Modell (zweite Fassung, längere und dünnere Beine) ist abgenommen
(„Passt, animieren“, 2026-12-11). Alle 13 Sheets sind gerendert (`sheets\shaman_harpy`), die
Abnahme der Animationen ist offen; seit 2026-12-11 spätabends im Spiel eingebaut
(`assets\units\shaman_harpy`, nur das Aussehen).** Im Spiel ist die Harpie
die zweite wählbare Schamanin (`ShamanKind.HARPY`); ihre Sheets gehören nach
`assets\units\shaman_harpy` (`ORDNER_IM_SPIEL`).

**Vorgaben des Auftraggebers (2026-12-11):** Vorlage ist ein Bild (Frau mit Flügeln an den
Armen und Vogelbeinen). **Flügel wachsen aus den Unterarmen, keine richtigen Hände.**
**Vogeltextur auf den Beinen, Vogelkrallen als Fuß.** Beine „low digitigrade“ wie im Bild: sie
**steht auf dem Fußballen, der Fuß ist lang**. Kleidung: **Shorts und Crop-Top**. **Haarfarbe ist
die Stammesfarbe.** Zuerst nur das stehende Modell zur Abnahme, dann Animationen.

**Nicht vorgegeben, von mir gewählt und zur Abnahme vorgelegt:** helle Haut; weißes Gefieder
mit dunkelbraunen Spitzen und beigen Deckfedern (die Vorlage ist blaugrau); gelbe Vogelhaut mit
dunklem Band am Sprunggelenk; schieferblaues Neckholder-Top, braune Shorts mit dunklem Bund;
schulterlanges, zotteliges Haar mit Pony und einem Federschopf, der vom Scheitel nach hinten
steht; bernsteinfarbene Augen; die Vogelhaut beginnt wie in der Vorlage auf halber Höhe des
Oberschenkels; an der Flügelhand zwei kleine Krallen (Handgelenk und Spitze); kein Schwanzgefieder.

**Rückmeldung zum ersten Entwurf (2026-12-11):** die Beine im Vergleich zum Körper rund 10 %
länger; sie können auch etwas dünner sein; die Füße sind in Ordnung. Sonst nichts beanstandet
(das ist keine ausdrückliche Abnahme der übrigen Teile). Umgesetzt am selben Tag: Ober- und
Unterschenkel zusammen 9 cm länger (das Bein vom Hüftgelenk zum Boden 1,01 statt 0,92 m), der
Oberkörper unverändert, die Figur dadurch 9 cm größer; Schenkel und Wade rund 10 % schlanker;
Fuß und Krallen unverändert. Vorher und nachher von vorn und von der Seite:
`bilder\harpie_vergleich.png`.

```powershell
& $B --background --factory-startup --python D:\game\Populous-TheEnd\tools\einheiten\einheit_bauen.py -- harpie entwurf
```

`entwurf` schreibt (rund 1,5 min) `bilder\harpie_entwurf.png` (vier Ansichten der Ruhepose),
`_spielgroesse_x5.png`, `_ruhe.png` (A-Pose, Flügel offen wie gebaut), `_kopf.png`, `_fuss.png`
(Beine und Krallenfüße groß), `_fluegel.png` (Arme zur Seite, Flügel offen; passt nicht in die
Zelle, nur zum Ansehen) und `werkbank\harpie.blend`.

- **Aufbau:** Rumpf, Arme und Beine sind eine Haut wie bei der Werwölfin (Voxel-Netz 6 mm,
  Gewichte aus Bone Heat, Schultergürtel wie dort). Der Kopf (3,5 mm) und die Krallenfüße (3 mm)
  sind feiner gebaut, hängen starr an `head` und `toe` und sind in das Objekt `Koerper` gefügt.
  Scheitel rund 1,89 m, Spitze des Federschopfs 1,94 m; der Kopf ist wie bei den Fußeinheiten um
  `E.KOPF_MASS` vergrößert und nutzt deren Kopftabelle oberhalb der Ohren (damit `E.haar_punkt`
  passt), das Kinn ist schmaler (`KINN`).
- **Arme und Flügel:** Oberarm Haut; ab dem Ellbogen ein gefiederter Ärmel mit Federkragen,
  statt der Hand ein spitzer Stummel (`HAND`, 10,5 cm) mit zwei Krallen. Die Schwingen sind
  einzelne Federn (`feder`, flache Blätter mit dunkler Spitze), dazu drei Reihen Deckfedern;
  Tabelle `SCHWINGEN`: sechs Armschwingen am Unterarm, sieben Handschwingen an der Flügelhand
  (bis 54 cm). Gebaut ist der Flügel **offen**; seine Hinterkante zeigt in der A-Pose nach
  hinten (Elle hinten, wie beim hängenden Arm). Spannweite mit gestreckten Armen rund 2,5 m.
- **Flügelknochen:** je Seite `sec1`–`sec3` (an `forearm`) und `prim1`–`prim3` (an `hand`), je
  zwei bis drei Federn starr daran. Um `harpie.falt_achse(s)` gedreht schließt sich der Fächer;
  `harpie_clips.fluegel(s, zu, rund)` stellt alle sechs (`zu` 0 = offen, 1 = geschlossen: die
  Federn liegen am Unterarm entlang und reichen bis unters Knie). `rund` wölbt
  den geschlossenen Flügel um den Unterarm (`RUND`): Armschwingen nach außen, Handschwingen nach
  innen hinter die Beine. Ohne das ist er eine ebene Platte und aus einer der schrägen
  Blickrichtungen nur ein Strich.
- **Arm und Flügelfläche:** `arm(udreh=+)` dreht die Hinterkante nach außen; `arm(dreh=-90)` ist
  „Handfläche nach vorn“: bei seitlich gehobenem Arm hängen die Schwingen dann nach unten, und
  der Ellbogen beugt nach oben (`harpie_clips.fluegel_offen`, das Bild `_fluegel.png`).
- **Beine:** Knie in der Ruhe rund 20° gebeugt, das Sprunggelenk (`HOCKE`) 25 cm über dem Boden,
  von dort der lange Fuß (23 cm) nach vorn unten zum Ballen. Gebaut wird mit dem Boden unter
  null (`GRUND` = −9,15 cm): so blieben beim Verlängern der Beine alle Höhen des Oberkörpers und
  die Kopftabelle der Fußeinheiten, wie sie waren. `figur_bauen` hebt am Ende alle Netze und das
  Skelett um diesen Betrag an; die Maße in `harpie.py` gelten vor dem Anheben. `foot` ist der
  lange Fuß, `toe` der Krallenfuß am Boden (drei Zehen vorn, eine hinten, große Krallen); als
  „Knöchel“ der festen Fußziele gilt das Sprunggelenk, wie bei der Werwölfin. Die Schurzknochen
  sind Attrappen.
- **Vogelhaut:** Materialien desselben Netzes nach der Lage (`ton_bein`): Grundton, vorn breite
  Schilde in zwei Tönen (je 4,2 cm), dunkles Band am Sprunggelenk; die Grenze am Oberschenkel
  ist gezackt (`SCHUPPEN_AB`). Auf den Zehen liegen die Schilde als Bögen um den Ballen.
- **Linien:** zwischen den beiden Tönen der Schwingen und denen der Deckfedern zieht der Renderer
  keine Linie (`harpie.OHNE_GRENZEN`, eingehängt in `einheit_bauen.OHNE_GRENZEN`). Mit Linie je
  Feder wurde das Gefieder in der Spielzelle grau. Die Schilde der Beine behalten ihre Linien.
- **Kleidung:** Top und Shorts sind aus der Haut geschnitten (`aus_haut`: dieselben Flächen,
  an Ebenen beschnitten, 3,5 mm nach außen versetzt), Gewichte vom Körper; sie drücken deshalb
  nicht durch. Das Halsband mit den zwei Trägern ist eigene Geometrie.
- **Stammesfarbe:** das ganze Haar (Schale `Haar` und Strähnen `Haarzotteln`) im Material `tuch`,
  deutlich mehr Fläche als bei der Werwölfin. Alle Farben der Harpie stehen in `harpie.FARBEN`
  (Namen mit `hp_`) und werden in `einheit_bauen.FARBEN` eingehängt.
- **Ruhepose** (`harpie_clips.stand`): Arme 11° ab, Ellbogen 22° gebeugt, Flügel geschlossen und
  32° nach außen gedreht. In der Spielzelle 89–90 px hoch (von hinten 83), oben bleiben 4 px frei, seitlich
  mindestens 6 px frei.
- **Clips** (`harpie_clips.py`, seit 2026-12-11; derselbe Satz wie bei der Werwölfin, die Posen
  sind von mir gewählt und zur Abnahme vorgelegt):

  | Clip | Bilder, fps | Inhalt |
  |---|---|---|
  | `stand` | 1 | Ruhepose |
  | `idle` | 8, 6 | legt den Kopf schief, öffnet die hängenden Flügel zum Fächer, schüttelt sie einmal nach links und rechts, legt sie an |
  | `walk` | 8, 10 | Gehen auf den Ballen, die Flügel liegen an und pendeln gegengleich |
  | `cast` | 8, 8 (Schleife) | Flügelschlag: entfaltet die Fächer zur Seite, Brust und Kopf zurück, schlägt sie vor dem Körper zusammen |
  | `punch` | 8, 10 | Flügelhieb mit rechts: offenen Flügel hinter sich ausholen, mit dem Handgelenk voran durchziehen |
  | `kick` | 8, 10 | Krallentritt mit rechts, die Flügel öffnen sich hängend zum Fächer |
  | `shove` | 8, 10 | gefaltete Flügel an die Brust, Schritt vor, beide Handgelenke vorstoßen, die Fächer davor wie ein Schild |
  | `sit` | 1 | sitzt, Knie hoch, die langen Füße flach nach vorn, die gefalteten Flügel auf den Oberschenkeln |
  | `roll` | 8, 8 | Kugel mit gefalteten Flügeln |
  | `drown` | 4, 6 | rudert mit den gebreiteten Flügeln abwechselnd vor und zurück, Kopf im Nacken |
  | `airborne` | 8, 8 | Bauchlage, Flügel flach und halb offen, Beine angewinkelt |
  | `fly` | 8, 10 (Schleife) | **Abgenommen 2026-12-12, im Spiel** (`assets\units\shaman_harpy`, Flug über Klippen): Fliegen. Körper 26° nach vorn geneigt, Kopf schaut nach vorn, Beine halb nach hinten angezogen; ein Flügelschlag je Durchlauf (oben halb gefaltet und steil, Abschlag durch die volle Breite, unten vor dem Körper, gefaltet wieder hoch). Die Spitzen des offenen Flügels und die Krallen reichen in einigen Zellen bis an den Zellrand (`ANGESCHNITTEN`, um die Körperachse passen nur 0,65 m). Vorschau `bilder\vorschau\shaman_harpy_fly.gif` |
  | `dead_back`, `dead_front` | 1 | Bauchlage; der Flügel auf der Kameraseite gefaltet am Körper, der andere halb offen am Boden, die Knie seitlich angewinkelt |

- **Flügel in der Zelle** (um die Körperachse passen 0,65 m, nach oben rund 1,98 m; ein offener
  Flügel misst ab dem Ellbogen 0,85 m): gestreckt zur Seite oder über den Kopf passt er nie.
  Drei Haltungen passen und tragen die Clips:
  - **hängender Fächer** `beide(zu=0…0,4)`: Arm wie im Stand, der Fächer öffnet sich nach hinten
    außen (halbe Breite 0,57 m). Von vorn zwei lange Fächer, von der Seite ein voller Flügel.
  - **gebreitet** `breit(s)`: Oberarm 30° ab, `dreh=-90`, Unterarm waagerecht nach außen, die
    Handschwingen in der Handwurzel nach unten geknickt (`hand_kipp=-90`): halbe Breite 0,64 m,
    größer geht es nicht (`beuge` über 60 oder `zu` über 0,2 ragt hinaus). Von der Seite ist
    der Fächer dann nur ein Strich; mit `dreh=-30` steht er längs vor den Hüften und ist von der
    Seite zu sehen. `cast` und `drown` schwenken deshalb `dreh` zwischen beiden.
  - **gefaltet** `gefaltet()` bzw. `hand_kipp=-105…-130`: die Handschwingen liegen zurück, der
    Flügel ist nur noch so lang wie der Unterarm. Damit schlägt und stößt sie mit dem
    Handgelenk voran; ein geschlossener, gestreckter Flügel reicht nach vorn geschwenkt 1,07 m
    weit und ragt hinaus (deshalb das Zwischenbild `kurz` in `c_shove`).
- **Höhe:** oben sind im Stand nur 4 px frei. Jede Verschiebung nach hinten hebt die Figur in
  der Ansicht von vorn (15 cm = 2,6 px): Tritt und Hieb gehen deshalb etwas in die Knie
  (`ort` z negativ). Im Gehen ist der Abdruck über die Krallen flach gehalten (`fuss` bis −22°),
  sonst hebt er die Figur im Doppelstand um 8 cm.
- **Liegend:** die Figur ist mit Krallen länger als das Querbild (96 px = 2,09 m). Im Flug sind
  die Knie deshalb 54° gebeugt (alle Bilder zusammen 92 px), bei den Leichen liegen beide Knie
  seitlich angewinkelt (`dreh` 65–70; ohne `dreh` stehen die Unterschenkel in die Luft).
- **Prüfstand 2026-12-11:** `harpie sheets` ohne `ANGESCHNITTEN`; eingepasst wird nur bei Hieb
  (Bild 5: 10 cm), Tritt (bis 12 cm), Stoß (bis 12 cm), Sitzen (17 cm) und Rollen (bis 24 cm).
  `tools\sprites\sheets_pruefen.py sheets\shaman_harpy` meldet nur den Hinweis, dass `cast` nicht
  in der Ruhepose beginnt (Schleife). Vorschau: `bilder\vorschau\shaman_harpy_<anim>.png` und
  `shaman_harpy.gif` (`vorschau.py` zeigt seitdem auch `cast` und `shove` im GIF).
- **Offen:** Abnahme der Animationen; danach Einbau ins Spiel (Sheets nach
  `assets\units\shaman_harpy`). Haar, Schopf und
  Krallen haben keine eigenen Knochen. Die Fußeinheiten haben am Hinterkopf
  einen schmalen Schlitz in der Haarschale (zu sehen in `bilder\grundfigur_entwurf.png`, zweite
  Ansicht; `haar_bauen`, `behalten` mittelt die Winkel über den Sprung π/−π und landet vorn). Bei
  der Harpie ist das behoben, an `einheit_bauen.py` ist es nicht angefasst.

## Fuchsmagierin (`fuchs.py`, `fuchs_clips.py`, Einheit `fuchsmagierin`)

Seit 2026-12-11. **Stand: Modell abgenommen (2026-12-11), 13 Sheets gerendert und vom
Auftraggeber zum Einbau freigegeben („ja, sprites einbauen“); im Spiel vom 2026-12-11 bis
2026-12-23.** Abgelöst von der natürlichen Fassung (nächster Abschnitt); diese hier gibt es nur noch als Bauvorlage
(`fuchs_natur.py` baut darauf auf), ihre Sheets sind aus `assets` gelöscht (im Git-Verlauf bis `50935b6`). Im Spiel ist sie die dritte wählbare Schamanin
(`ShamanKind.FOX_MAGE`, `&"fox_mage"`); ihre Sheets lagen in `assets\units\shaman_fox_mage`
(`ORDNER_IM_SPIEL`, `Shaman.sprite_kind`).

**Vorgaben des Auftraggebers (2026-12-11):** die **Statur der Werwölfin** übernehmen (die abgenommene
zweite, kräftigere Fassung), aber eine **andere Felltextur**. Sie trägt eine **Robe, nicht zu lang:
die Beine bleiben zu sehen**, mit **kurzen Ärmeln**. **Halsband und Armreife der Werwölfin nicht
übernehmen.** Die **Stammesfarbe liegt auf der Robe**. Erst das Modell abnehmen lassen, dann
animieren.

**Rückmeldung zum ersten Entwurf (2026-12-11):** den Hals etwas kürzen. Umgesetzt am selben Tag:
der Hals ist 3,5 cm kürzer (`HALS_KUERZER`, `hals_kuerzen`): der Rumpf wird zwischen 1,44 und
1,55 m gestaucht, Kopf, Gesicht, Ohren und der Kopfknochen sitzen um denselben Betrag tiefer, die
Schultern bleiben. Vorher (oben) und nachher (unten): `bilder\fuchsmagierin_hals_vergleich.png`.

```powershell
& $B --background --factory-startup --python D:\game\Populous-TheEnd\tools\einheiten\einheit_bauen.py -- fuchsmagierin entwurf
```

`entwurf` schreibt (rund 2 min) `bilder\fuchsmagierin_entwurf.png`, `_kopf.png` (Kopf groß aus vier
Richtungen), `_spielgroesse_x5.png`, `_ruhe.png` und `werkbank\fuchsmagierin.blend`.

- **Nicht vorgegeben, meine Wahl (zur Abnahme):** Fuchsrot (`fx_pelz`) mit cremeweißer Kehle,
  Backen, Schnauzenunterseite und Rutenspitze (`fx_hell`); dunkelbraune Hände bis zur Mitte des
  Unterarms und dunkle „Strümpfe“ von der Pfote bis über das Sprunggelenk, dunkle Ohrspitzen
  (`fx_dunkel`); helle Krallen, damit sie auf den dunklen Pfoten zu sehen sind. Kopf mit schmalerer,
  spitzerer und etwas längerer Schnauze als die Wölfin, größere und breitere Ohren (Spitzen bei rund
  1,84 m), ein breiter weißer Backenbart (der Kopf ist von vorn ein Dreieck), bernsteinfarbene Augen
  mit Schlitzpupille. Rute dicker (Radius bis 10,6 statt 8,2 cm) und buschig, weiße Spitze. Die
  **ganze Robe in der Stammesfarbe**: Kittel mit V-Ausschnitt, kurzen Ärmeln (13,5 cm ab der
  Schulter) und Rock bis zur Mitte der Oberschenkel (Saum auf 0,665 m; das Knie liegt bei 0,59 m),
  dunkelviolette Borten (`fx_borte`) an Ausschnitt, Ärmeln, Saum und Schlitz, ein breiter Gürtel
  in derselben Farbe mit Knoten und zwei Enden vorn links. Kein Stab und kein anderes Zubehör.
- **Aus `wolf.py` übernommen** (nicht kopiert): Rumpf, Arme und Beine (`rumpf_bauen`), Skelett
  (`skelett_bauen`), Pranken (`hand_bauen`) und Pfoten (`pfote_bauen`; Material auf `fx_dunkel` und
  `fx_kralle` getauscht), Kopfgröße (`KOPF_FUSS`, `KOPF_MASS`; der Hals ist 3,5 cm kürzer, siehe
  oben), `buschel`, `netz`. Dafür hat
  `wolf.py` Stellschrauben bekommen, deren Vorgaben die Werwölfin unverändert bauen:
  `rumpf_bauen(mit_rute, ton, mats, brustfell)`, `skelett_bauen(rute)`, `toenen(..., mats)`.
  Geprüft mit `werwoelfin entwurf` vorher und nachher: alle vier Bilder Bildpunkt für Bildpunkt
  gleich, Protokoll gleich; in `werkbank\werwoelfin.blend` alle Punkte, Gewichte, Materialien und
  Knochen gleich (bei `Gesicht` und `Marke` stehen dieselben Flächen in anderer Reihenfolge; das
  wechselt auch zwischen zwei Läufen mit demselben Code).
- **Eigen:** Kopf (`KOPF`), Ohren (`OHR`), Gesicht, Rute (`RUTE`), Felltöne (`ton_koerper`,
  `ton_kopf`), Robe. Alle Farben heißen `fx_…` (`fuchs.FARBEN`, in `einheit_bauen.FARBEN`
  eingehängt). Zwischen den drei Felltönen zieht der Renderer keine Linie (`fuchs.OHNE_GRENZEN`,
  eingehängt in `einheit_bauen.OHNE_GRENZEN`); zwischen Fell und Robe bleibt sie.
- **Rute:** eigenes Netz (Voxel 5 mm), nicht mit dem Rumpf verschmolzen; ihre Wurzel liegt unter
  der Robe. Gewichte nach der Länge (`rute_gewichte`, wie bei der Lamia): jeder Punkt hängt an den
  zwei Rutenknochen, zwischen deren Mitten er auf der Mittellinie liegt, an der Wurzel mit `hips`
  gemischt. Beim Gewichten des Rumpfs (Bone Heat) sind die Rutenknochen ausgeschaltet. Knochen
  `tail1`–`tail4` über dieselben Abschnitte wie bei der Werwölfin, `rute()` in `fuchs_clips.py`
  stellt sie wie `wolf_clips.rute()`.
- **Robe:** Oberteil und Ärmel sind aus der Haut geschnitten (`aus_haut`: die Flächen des
  Körpers, Ränder gerundet, 4,5 mm nach außen), sie folgen der Haut also genau. Unter der Brust
  spannt der Stoff gerade zum Gürtel (`spannen`), sonst läge er in der Falte. Der Rock ist eine
  Glocke (`rock_bauen`): oben aus Strahlen auf den Körper (ohne Arme), unter der breitesten Stelle
  der Hüfte zieht er nicht mehr ein und wird zum Saum 5 cm weiter. Hinten ein Schlitz (6,4 cm breit)
  von der Rutenwurzel bis zum Saum und ein Loch um die Wurzel. Die Borten laufen als Wulst entlang
  der Randschleifen (`randschleifen`, `borte`).
- **Gewichte des Rocks** (`misch_gewichte`): wo er an Taille und Hüfte anliegt (über 1,00 m), die
  der Haut darunter, wo er frei hängt (unter 0,90 m), feste: links und rechts der Mitte an
  `thigh.L`/`thigh.R`, hinten nur zu 60 %, der Rest an `hips`. Mit festen Gewichten auch oben stieß
  die Hüfte beim Heulen vorn durch den Rock.
- **Probe in Haltungen der Werwölfin** (`wolf_clips`: Gehen, Tritt, Hieb, Stoß, Zaubern, Heulen,
  Sitzen; nur angesehen, nichts gespeichert): der Rock geht beim Gehen und Treten mit den
  Oberschenkeln und stößt nicht durch. Für die eigenen Clips bleibt zu beachten: die Hände der
  Werwölfin-Haltungen streifen beim Gehen den Rock seitlich (die Arme müssen weiter ab); beim
  Sitzen mit hochgezogenen Knien verschwindet der vordere Rock unter den Oberschenkeln (daher
  sitzt sie in `fuchs_clips` im Fersensitz, siehe Clips).
- **Ruhepose** (`fuchs_clips.stand`): Arme 19° ab, Ellbogen 20° gebeugt; die Rute schwingt wie bei
  der Werwölfin zu ihrer Linken. In der Spielzelle 81–84 px hoch (von hinten 77), oben mindestens
  9 px frei, seitlich mindestens 10 px.
- **Stammesfarbe:** die ganze Robe (Oberteil, Ärmel, Rock) im Material `tuch`, viel mehr Fläche als
  Halsband und Armreife der Werwölfin. Das Cremeweiß des Fells (`#F3EDE4`) und die hellen Krallen
  (`#D9D0C2`) liegen weit genug vom Tuch (`#E9D7A8`).
- **Clips** (`fuchs_clips.py`, nach denen der Werwölfin; `-- fuchsmagierin sheets`, rund 4 min,
  einzelne mit `sheets walk,cast`):

  | Clip | Bilder | Abweichung von der Werwölfin |
  |---|---|---|
  | `stand` | 1 | Arme 19° ab statt 17° |
  | `idle` | 8 × 6 fps | statt Heulen: hebt die rechte Hand offen vor die Brust und betrachtet sie mit schräg gelegtem Kopf, die Rute schwingt |
  | `walk` | 8 × 10 fps | Gehen statt Rennen: aufrecht (5° statt 14° vor), Schritt ±22° statt ±30°, Arme 24° ab, damit die Hände nicht am Rock streifen |
  | `cast` | 8 × 8 fps, Schleife | statt Klauenstoß: Hände vor der Brust sammeln, geöffnet bis vor das Gesicht heben, die Rechte mit offener Hand vorstoßen, die Linke zur Hüfte |
  | `punch`, `kick`, `shove` | 8 × 10 fps | wie bei der Werwölfin, Arme etwas weiter ab |
  | `sit` | 1 | Fersensitz (kniet, sitzt auf den Unterschenkeln, Hände auf den Oberschenkeln) statt Wolfssitz mit hohen Knien: dabei stießen die Oberschenkel von unten durch den Rock |
  | `roll`, `drown`, `airborne`, `dead_back`, `dead_front` | wie dort | unverändert übernommen |

  Protokoll: nichts angeschnitten; eingepasst nur wenig (cast bis 4 cm, kick 2 cm), roll wie bei
  der Werwölfin bis 15 cm. `sheets_pruefen.py` meldet nur zwei Hinweise, dieselben wie bei der
  Werwölfin: `cast` beginnt nicht in der Ruhepose (Schleife), `walk` von hinten 4 % höher als
  `stand`. Vorschau: `bilder\vorschau\shaman_fox_mage*.png`, `.gif`.
- **Einbau:** die Sheets aus `sheets\shaman_fox_mage` nach `assets\units\shaman_fox_mage` kopiert,
  `--headless --import`; sonst kein Spielcode (der Ordner war schon vorgesehen). In
  `tests\test_shaman_kinds.gd` prüft der Atlas-Test seither, dass sie aus ihren eigenen Sheets zeichnet
  (vorher: dass sie ohne Sheets die klassische zeigt). Bild aus dem Spiel-Renderer:
  `tests\diag_shaman_looks.gd -- <ordner> fox_mage` (ohne `--headless`).
- **Offen:** Ohren und Kiefer haben keine Knochen. Von hinten zeigt
  der Rock beim Gehen am Schlitz kurz einen kleinen Spalt.

## Natürliche Fuchsmagierin (`fuchs_natur.py`, `fuchs_natur_clips.py`, Einheit `fuchsmagierin_natur`)

Extravariante neben `fuchs.py`, seit 2026-12-23. **Modell abgenommen und im Spiel: so sieht die Fuchsmagierin jetzt überall aus**
(Abnahme von Menümodell und Bewegungen mit dem neuen Kopf offen). Die alten Sheets sind gelöscht.

**Einbau** wie bei der wilden Werwölfin: `UnitSpriteLibrary.ART_FOLDERS` leitet auf `assets\units\shaman_fox_mage_natural` um,
`ShamanStage.MODELS` nennt `fox_mage.glb` (vorher gab es keines; zu sehen erst, wenn ihre Kampagne Missionen hat, bis dahin
mit `modell_ansehen.gd`), Medaillon mit
`portraets.py <bilder> fox_mage`, Handbuchbild mit `tests\render_handbook_images.gd`.

Vorgabe des Auftraggebers: realistischer wie die wilde Werwölfin, aber „nicht ganz so wild“. Daraus: wacher statt böser Blick, Maul in
Ruhe ganz geschlossen und ohne sichtbare Zähne, offen nur bei Zauber, Angriff und Not, kein Fletschen, keine zusätzlichen Muskeln,
kürzere Krallen. Schnitt der Robe und Stammesfarbe bleiben.

```bash
& $B --background --factory-startup --python D:\game\Populous-TheEnd\tools\einheiten\einheit_bauen.py -- fuchsmagierin_natur entwurf
```

Ebenso `sheets` (danach nach `assets\units` kopieren) und `menue` (schreibt direkt nach `assets\models\shamans`).

`bilder\fuchsmagierin_natur_kopf.png` zeigt den Kopf oben ruhig, unten mit offenem Maul.

- **Schlankere Arme, breitere Schnauze** (Nutzervorgabe 2026-12-24, Form gutgeheißen): `arme_schlank` zieht die Arme der Wölfin zur Achse hin zusammen (Umfang
  Oberarm 350 auf 278 mm, Unterarm 332 auf 240), `HAND_MASS` verkleinert die Hände, `SCHULTER` und `BRUSTKORB` machen den Rumpf oben schmaler.
  `SCHNAUZE`, `KIEFER` und `NASE_MASS`: Schnauze vorn 63 statt 39 mm breit, Nase 41 statt 34. Seit 2026-12-24 auch in den 13 Sheets,
  im Medaillon und im Handbuchbild.
- **Herkunft der Teile:** Statur und Hände aus `wolf.py`, Beine und Pfoten aus `bein_natur.py`, Robe und Lage der Rute aus `fuchs.py`, Werkzeug (Abstandsfunktionen,
  Farbe und Haarlänge je Punkt) aus `wolf_wild.py`. Die Rockfalten sind dafür in `fuchs.py` als Funktion `falte` herausgezogen;
  die alte Fuchsmagierin rendert unverändert (Sheet `punch` bitgleich mit dem Bestand im Spiel).
- **Hinterkopf (abgenommen und im Spiel seit 2026-12-23):** wie bei der Werwölfin zu klein, aber weniger ausgeprägt. Ohne Fell
  gemessen: Scheitel 12 mm höher, Hinterkopf 20 mm tiefer, hinter den Ohren 152 statt 125 mm breit (`HIRN_ORT`, `HIRN_R`), Nacken aufgefüllt.
  Ohren mit angehoben (`OHR_FUSS`), Augen 3 mm höher (`AUGE_Z`), Stirn und Braue leicht nachgezogen. Schnauze, Kiefer und Backenbart unverändert.
- **Beine und Pfoten (abgenommen und im Spiel seit 2026-12-23):** Beinform der wilden Werwölfin, weil dem Auftraggeber die
  früheren Beine nicht gefielen; für die Füchsin abgewandelt: Lauf 16 bis 20 % dünner (`BEIN_SCHLANK`), schmalere, kürzere Pfoten
  (`PFOTE_MASS`), kurze Krallen (`PFOTE_KRALLE`), Fellzacken nur am Sprunggelenk (`BEIN_ZOTTELN`; am Schenkel weggelassen, dort liegt die Robe darüber).
  Der dunkle Strumpf reicht vorn höher als hinten (`koerper_faerben`). Nahaufnahme: `bilder/fuchsmagierin_natur_beine.png`. Anders als bei der Werwölfin
  passten Sitzen (Fersensitz) und Flug ohne eigene Clips.
- **Verdeckte Haut:** Hüfte und Leiste unter dem Rock entfallen (`verdeckte_haut_weg`, `VERDECKT`), sonst drückt die Hautfalte beim Tritt und
  beim Rollen durch den Stoff. Hinten in der Mitte bleibt sie, dort sind Schlitz und Rute.
- **Lippen:** Beide Lippen sind aus einer Rohform (`LEFZE`, `KIEFERWULST`) eben abgeschnitten, die Oberlippe hängt um `UEBERHANG` über.
  Die Maulhöhle misst ihre Wandstärke an derselben Rohform. Mit fester Breite oder festem Winkel gerechnet frisst sie die Lippe an,
  und das geschlossene Maul zeigt Zähne.
- **Kiefergewicht** richtet sich nach der Oberlippe (`kopf_gewichte`), sonst wandert sie am Mundwinkel mit dem Kiefer hoch.
- **Schnauzenlänge:** `kurz()`. Tabellen, Zähne und Nase rechnen damit; neue Orte vor f = 0,105 auch durch `kurz()` schicken.
- **Fellrelief am Hals** erst über dem Kragen (`koerper_struktur`): Darunter bricht es die Borte der Robe auf.
- **Augengröße:** `AUGE_MASS` (1,15 – auf Wunsch des Auftraggebers 15 % größer als im ersten Entwurf, 2026-12-23).
- **Menümodell** (`menue.py`): `unter_stoff` nimmt die Rute zum Körper, damit sie Fell bekommt, und lässt die Haare unter der Robe
  weg. Clips `fuchs_idle` und `fuchs_gesture` (Haltungen aus `c_cast`).
- **Augen in Spielgröße:** `aufnehmen` verbreitert die Iris und legt einen dunklen Rand darum, sonst geht das Gelb im Fuchsrot unter.

## Feenkönigin (`fee.py`, `fee_clips.py`, Einheit `feenkoenigin`)

Seit 2026-12-19. **Stand: Modell und 13 Sheets gerendert (`sheets\shaman_fairy_queen`), vom
Auftraggeber zum Einbau freigegeben („Ja, einbauen“), seit 2026-12-19 im Spiel
(`assets\units\shaman_fairy_queen`, nur Aussehen); abgenommen 2026-12-25 mit den neuen Flügeln.** Im
Spiel ist sie `ShamanKind.FAIRY_QUEEN`, seit 2026-12-19 im Skirmish wählbar, noch ohne Gaben; zu
sehen über das Menü, mit `-- shamans=fairy_queen` oder `tests\diag_shaman_looks.gd -- <ordner> fairy_queen` (ohne
`--headless`).

**Vorgaben des Auftraggebers (2026-12-19):** sie ist der **Ballettschuh-Golem** aus
`gymnastikschuh\ballett_variante` mit **Flügeln hinten (wie eine Fee)**. Sie **schwebt knapp über
dem Boden** und hat deshalb eine **durchgehende Idle-Animation**.

```powershell
& $B --background --factory-startup --python D:\game\Populous-TheEnd\tools\einheiten\einheit_bauen.py -- feenkoenigin entwurf
& $B --background --factory-startup --python D:\game\Populous-TheEnd\tools\einheiten\einheit_bauen.py -- feenkoenigin sheets
```

`entwurf` schreibt `bilder\feenkoenigin_entwurf.png`, `_spielgroesse_x5.png`, `_ruhe.png`,
`_fluegel.png` (Flügel groß aus vier Richtungen), `_schweben.png` (Seite und Front mit Bodenlinie)
und `werkbank\feenkoenigin.blend`. `sheets` braucht rund 4 min.

- **Vorlage:** der abgenommene Ballettgolem, seit 2026-12-28 aus `D:\game\gymnastikschuh\out\golem_groesse\stufen\engel.hart.glb`
  (wird nur gelesen; ein anderer Pfad über die Umgebungsvariable `FEE_VORLAGE`). Wird der Golem in
  gymnastikschuh neu gebaut, die Feenkönigin neu rendern. `golem_laden` importiert die GLB,
  skaliert sie von 4 m auf **1,70 m** (Sohle bis Spitze des Kopfschuhs; mit 1,74 m stießen
  Kopfschuh und Flügel oben an), benennt die VRM-Gruppen in die Knochennamen der Einheiten um
  (`KNOCHEN`), löscht Golem-Skelett und Aktionen und baut ein eigenes Skelett an den Gelenken des
  Golems (`skelett_bauen`). Gewichte, Form und Bänder kommen unverändert aus dem Golem.
- **Farben (meine Wahl, zur Abnahme):** statt der Texturen flache Farben, gemessen als Median der
  Golem-Texturen: Haut `fk_haut` (Albino-Elfenbein), Anzug und Schuh-Latex `fk_rosa`, Einfassung
  `fk_rand`, Bänder `fk_band`, Sohle `fk_sohle` (goldgelb). Die **Raute auf der Brust** (`Flag`)
  bleibt die **Stammesfarbe**, ebenso die **Flügelhaut**; Adern und Rand der Flügel in Flieder
  (`fk_ader`), zwischen Ader und Tuch zieht der Renderer keine Linie (`fee.OHNE_GRENZEN`).
- **Flügel** (`fluegel_bauen`, `FLUEGEL`): je Seite ein Vorderflügel (0,44 m, 46° nach oben) und
  ein Hinterflügel (0,30 m, 48° nach unten), blattförmig, als Fächer aus Ringen mit Adern, leicht
  nach hinten gewölbt (sonst von der Seite nur ein Strich), 4 mm dick. Die Wurzel sitzt per
  Strahl auf dem Rücken in Höhe von `upper_chest`. Jeder Flügel hängt starr an einem eigenen
  Knochen (`wing_up.L/R`, `wing_low.L/R` unter `upper_chest`; sie müssen verformen, sonst bleiben
  die Flügel in jeder Haltung stehen).
- **Schweben:** in allen stehenden Clips `hoch` über `boden=True`: die Fußspitzen hängen in der
  Ruhe 13 cm über dem Boden (`SCHWEBE`), Füße gestreckt (Spitze), das rechte Knie leicht angezogen.
  In der Spielzelle 75–80 px hoch, oben 4–7 px frei, unten 10–15 px (der Spalt zum Boden ist zu
  sehen).
- **Ruhepose** (`fee_clips.stand` = `schwebe(0)`): Arme in Bras bas (der Golem steht im T, daher
  `arm(ab - 45)` in `fee_clips.arm`), Hand-Schuhe leicht geknickt, Flügel halb nach hinten
  (`RUHE_PH`), damit sie von der Seite als Fläche zu sehen sind.
- **Clips** (`fee_clips.py`):

  | Clip | Bilder | Inhalt |
  |---|---|---|
  | `stand` | 1 | Ruhepose |
  | `idle` | 12 × 10 fps | **Schleife ohne Naht**: drei Flügelschläge (18–62°), Heben und Senken um 2 cm, Arme und Beine wiegen leicht; Bild 1 ist die Ruhepose |
  | `walk` | 8 × 10 fps | gleitet vorgeneigt (12°), Beine hängen nach hinten, zwei schnellere Flügelschläge |
  | `cast` | 8 × 8 fps | Port de bras: Bras bas → avant → Arme über den Kopf (Flügel zusammen, sie sinkt etwas) → Arme auseinander, Flügel weit → zurück |
  | `punch` | 8 × 10 fps | rechter Arm stößt vor |
  | `kick` | 8 × 10 fps | Grand battement mit dem rechten Bein |
  | `shove` | 8 × 10 fps | beide Arme vor |
  | `sit` | 1 | sitzt in der Luft (10 cm über dem Boden) |
  | `roll` | 8 × 8 fps | Flügel flach auf dem Rücken |
  | `drown` | 4 × 6 fps | |
  | `airborne` | 8 × 8 fps | Flug (`art='flug'`) |
  | `dead_back`, `dead_front` | 1 | liegt, Flügel flach auf dem Rücken |

- **Prüfstand 2026-12-19 (alte Flügel):** `feenkoenigin sheets` ohne `ANGESCHNITTEN` bis auf `cast` Bild 6 in
  zwei Ansichten (oben 1 px); eingepasst bei kick bis 12 cm, shove 7, punch 5 cm.
  `sheets_pruefen.py` meldet zwei Hinweise: `cast` berührt in 2 von 64 Bildern den Rand, `walk` ist
  von hinten und rechts 4–6 % höher als `stand` (die Flügel schlagen höher). Vorschau:
  `bilder\vorschau\shaman_fairy_queen*.png`, `.gif`.
- **Einbau (2026-12-19):** die Sheets aus `sheets\shaman_fairy_queen` nach
  `assets\units\shaman_fairy_queen` kopiert, `--headless --import`. Die **durchgehende Idle**:
  sonst spielt `UnitRenderer.idle_frame` die Idle nur etwa alle 8 s einmal und zeigt dazwischen
  `stand`. Für Aussehen in `UnitRenderer.LOOPING_IDLE_KINDS` (nur `shaman_fairy_queen`) liefert
  `UnitRenderer.idle_interval_ms` 0, die Idle läuft dann als Schleife. Am Aussehen und nicht in
  `Shaman._idle_anim_interval`, weil der Renderer das Intervall bei der Anmeldung liest, bevor die
  Schamanin ihren Stamm kennt. Test: `tests\test_shaman_kinds.gd`, `test_fairy_queen_look`.
- **Neu gerendert (2026-12-19 abends):** Auftrag „der Ballettgolem hat sich geändert, auf der Basis von
  ihm erneut, die Flügel waren aber schon gut“. Ohne Codeänderung neu gebaut (`entwurf`, `sheets`) auf
  dem `ballett_golem.glb` von 17:55 (hoher Hüftausschnitt, Halsbänder und Streben, Hand-Schuhe mit
  Armbändern, Kopfschuh 290 mm); Flügel, Farben und Clips unverändert, alle Materialien des Golems
  zugeordnet. Prüfstand wie oben (`cast` Bild 6 oben 1 px in zwei Ansichten), Sheets ins Spiel kopiert.
- **Handgelenk des Golems (2026-12-25):** `ballett_golem.glb` hat die Hilfsknochen `left/rightHandHalb`; `fee.halb_verteilen` legt ihr
  Gewicht je zur Hälfte auf Unterarm und Hand. Die Kopie in `gymnastikschuh\einheiten` kennt das erst nach `abgleich.py holen`.
- **Feine Figur im Kampagnenmenü (`fee_fein.py`, seit 2026-12-25, abgenommen am selben Tag):** `feenkoenigin menue bau` baut sie jetzt immer, mit den
  Flügeln des Falters (Nutzervorgabe, `fee_fein.IM_SPIEL`). Die Flügel sind eine gewölbte Membran mit Adern und einem Ansatz aus Haut am Rücken, dazu
  kommen glatte Schultern, eine saubere Hüftkante und die Texturen des Golems (Latex, Gummiband, Sohle mit Noppen). Die Sheets
  zeigen dieselben Flügel vereinfacht, siehe unten.
  - Die nicht gewählten Formen: `feenkoenigin menue bau probe fein <libelle|elfe>`, nur nach `werkbank\`, ohne `probe` bricht es ab. Mit
    `nur=idle,wave` baut jede Probe nur diese Clips. Tafeln: `bilder\fee_fein_fluegel.png`, `bilder\fee_fein_koerper.png`.
  - **Biegsame Spitzen:** Jeder Flügel hat drei Knochen (`wing_up`, `wing_up2`, `wing_up3`, ebenso `wing_low`). Die Clips stellen wie bisher nur den ersten,
    `fee_fein.nachschwingen` biegt die anderen, wenn ein Clip fertig ist: Jedes Glied steht so, wie das davor `NACHLAUF` (0,06 s) früher stand. Das wirkt beim Schlag
    (rund 12 Grad je Glied) und ebenso bei Drehungen (Pirouette bis 31, `GRENZE` 32). Zum Ende geht die Biegung auf die der Ruhe über, damit die Clips
    in jeder Reihenfolge passen.
  - Die Membran zeichnet im Spiel `shaders\fairy_wing.gdshader` (`ShamanStage.wing_material`, Materialname `fee_fluegel...`).
  - Gemessen über alle acht Menüclips (alle 0,25 s): Die Flügel berühren nur den Rücken an der eigenen Wurzel, nicht Hüfte, Kopfschuh,
    Arme oder einander. Die alten steckten je nach Clip 70 bis 100 % der Zeit in der Hüfte, meist 3 bis 4 cm.
  - Bewegtes Bild: `bilder\fee_falter_menue.gif`.
  - **Falter in den Sheets (seit 2026-12-25 im Spiel, helle Adern vom Nutzer gewählt, abgenommen am selben Tag):** `feenkoenigin sheets` rendert den Falter
    vereinfacht (`fee_fein.fluegel_sprite`): deckend in der Stammesfarbe, breiter Rand, zwei Adern, drei Tupfen, oben kürzer und flacher (`SPRITE_FORM`),
    sonst stößt er in der Zelle von 96 Bildpunkten oben an. Die Spitzen biegen sich im Takt des Schlags (`biegung_im_schlag`), der Körper ist der aus
    `fee.py`. In cast, punch und kick steht sie dafür 2 bis 3,5 cm tiefer; oben bleibt in allen Bögen mindestens 1 px für die Kontur.
    `falter dunkel` rendert die nicht gewählten dunklen Adern nach `sheets\shaman_fairy_queen_falter_dunkel`. Vergleich: `bilder\fee_sprite_*.png`.
  - **Porträt:** aus der Menüfigur mit `tests\render_fairy_portrait.gd` (ohne `--headless`), nicht mehr über `portraets.py`; die Flügel der Sheets sind dafür
    zu grob. Handbuchbild: `tests\render_handbook_images.gd -- <ordner> sprites`. Nach jeder Änderung an der Figur beide neu, dann `--headless --import`.
  - In der Pirouette bleibt vorn an der Hüftkante eine kleine Stufe.
- **Kopfform (Nutzervorgabe 2026-12-28, im Spiel):** Der Kopfschuh ist gegen den Golem 8 % breiter und 5 % kürzer (`fee.KOPF`, `fee.kopf_formen`), in Menü, Sheets,
  Porträt und Handbuch. Haut, Bänder und Schleife gehen mit, am Hals läuft es bis zu den Schultern weich aus.
  Die Engelsgolemin hat dieselbe Form, gerechnet in `gymnastikschuh\golem_fein\kopf_form.mjs`; Maße immer in beiden ändern.
- **Hals (Nutzervorgabe 2026-12-29, im Spiel, Abnahme offen):** rund 10 % schlanker, die dunkle Falte an der Kehle ist weg. Kommt fertig aus der Vorlage
  (`gymnastikschuh\golem_fein\hals_form.mjs`, ein Schritt vor `engel.hart.glb`), gilt darum ohne eigene Rechnung für Feenkönigin und Engelsgolemin.
- **Vorlage seit 2026-12-28:** `D:\game\gymnastikschuh\out\golem_groesse\stufen\engel.hart.glb`, derselbe Körper wie bisher. `ballett_golem.glb` hat seit 2026-12-26 die
  Streckknochen der weichen Knöchel (`knoechel_weich.mjs`); damit bricht `golem_laden` ab, die Fee macht ihre Knöchel im Menü selbst (`fee_gelenke.py`).
- **Offen:** Gaben der Feenkönigin.

## Natürliche Drachenmaid (`echse_natur.py`, `echse_natur_clips.py`, Einheit `drachenmaid_natur`)

Seit 2026-12-23. **Abgenommen („Passt, einbauen“); seit dem Abend zeigt das Spiel die stolze Drachenmaid (nächster Abschnitt), diese
hier bleibt als Variante (Sheets und Menümodell liegen noch in `assets`).** Vorlage sind sechs Bilder des
Auftraggebers: Echsenfrau mit Schuppenhaut, dunklen Panzerplatten, Kopfkamm und gezacktem Kragen („Kopfschuppen“). Vorgabe: so, nur
in Grün, weniger Detail ist in Ordnung, Kopf mit Kragen. Anlass ist vor allem das Kampagnenmenü.

```bash
& $B --background --factory-startup --python D:\game\Populous-TheEnd\tools\einheiten\einheit_bauen.py -- drachenmaid_natur entwurf
```

`entwurf grob` rechnet mit doppelter Rasterweite (schnelle Probe), `sheets [clip,clip]` schreibt nach
`sheets\shaman_dragon_maid_natural`. Für das Menü: `menue probe bau` schreibt das Modell mit allen Clips nach
`werkbank\probe_dragon_maid.glb`, ansehen mit `modell_ansehen.gd`. **`menue` ohne `probe` überschreibt `dragon_maid.glb` im Spiel.**

- **Aufbau:** Haut, Kopf und Kiefer sind Abstandsfelder wie in `wolf_wild.py`, ausgewertet nur nahe der Oberfläche. Schuppen sind
  Zellen um zufällig verteilte Keimpunkte (`zellen`), als Relief und als Farbe je Punkt (`farbe`). Die 167 Platten legt `Panzer.platte` auf die Haut.
- **Stammesfarbe:** nur die Haut des Kragens, je Punkt im Attribut `maske`; `aufnehmen` rendert dafür einen eigenen Maskendurchgang,
  für das Menümodell rechnet `stammesfarbe_backen` sie in die Farbe ein. Der Poncho der ersten Fassung entfällt.
- **Kragen:** zwei Knochen `kragen.L/R`; `kragen(grad)` in den Clips: 0 aufgestellt, + angelegt, − nach vorn gerissen. Angelegt beim
  Laufen und Luftholen, aufgerissen beim Flammenatem.
- **Zelle:** Der Kragen reicht fast bis an den oberen Rand (64 × 96). Wer die oberen Rippen (`RIPPEN`) verlängert oder den Kopf
  stärker neigt oder nickt, bekommt `ANGESCHNITTEN`. In `sit` und `roll` ist das Schwanzende dafür stärker eingerollt (`EINROLLEN`).
- **Bewegungen (Vorgabe vom 2026-12-23):** Ruhehaltung wie auf den Vorlagenbildern, großes Hohlkreuz, ein Arm angewinkelt, der andere
  lang (`stand`). Laufen wie ein Model: ruhiger Oberkörper, geschmeidige Hüfte, aristokratisch, die Füße fast auf einer Linie (`gang`).
  Auch im Kampf elegant wie Raubkatze und Tänzerin: tief laden, lang gestreckt vorschnellen, die Arme fließen nach.
  Die Flamme bleibt in den Sprites klein am Maul, den langen Strahl zeichnet die Spielwelt (Vorgabe).
  Eigene Clips sind `stand`, `idle`, `walk`, `cast`, `punch`, `kick`, `shove` (`EIGENE`), der Rest kommt aus `echse_clips.py`.
  Bausteine: `leib` (Hohlkreuz, Becken und Brust getrennt), `tatze` (Fuß rollt über den Ballen), `rute` (Schwanz als Welle).
- **Einpassen in die Zelle:** `Pose.mitziehen` lässt die Fußziele mitwandern, wenn `setzen` den Körper verschiebt. Ohne das bleiben die
  Füße stehen, und die Figur sackt ein.
- **Handgelenke messen:** `<einheit> handgelenke [punch,menue:idle]` (`handgelenk_messen.py`, rund 15 s) schreibt je Clip den größten Winkel
  zwischen Unterarm und Hand ins Protokoll, `*` markiert mehr als 35 Grad. Braucht einen früheren `menue`-Bau.
- **Schnelle Vorschau:** `posen walk,punch,menue:idle` zeigt Clips aus drei Richtungen in `bilder\posen` (rund 25 s, ohne Netzbau; braucht
  einen früheren `menue`-Bau). Gilt für jede Einheit mit Menümodell.

**Nach einer Änderung neu einspielen:** Sheets nach `assets\units\shaman_dragon_maid_natural` kopieren, `menue`, Medaillon
(`portraets.py`), Handbuchbild, `--headless --import`, Tests. Ändert sich der Atem (`shove`), die Maulposition nachmessen
(`Shaman.BREATH_MOUTH_FORWARD` und `BREATH_MOUTH_HEIGHT`, Bild mit `tests\diag_dragon_breath_look.gd`).

## Stolze Drachenmaid (`echse_anmut.py`, `echse_anmut_clips.py`, Einheit `drachenmaid_anmut`)

Neue Variante neben der natürlichen, seit 2026-12-23. **Abgenommen am 2026-12-23 und im Spiel; die natürliche bleibt als Variante.** Sheets
`shaman_dragon_maid_graceful`, Menümodell `dragon_maid_graceful.glb`. Vergleich: `bilder\drachenmaid_anmut_vergleich.png`.

**Vorgaben des Auftraggebers:** Schenkel leicht nach vorn, Brust nach hinten geneigt, von der Seite liegen die Schultern auf einer Ebene
mit dem Schwanzansatz, noch stärkeres Hohlkreuz; der Hals gleicht aus, der Kopf ist gerade. Der hängende Arm geht hinter dem
Oberschenkel vorbei. Halsansatz und Material näher an die Vorlagenbilder. Dorn am Knie kleiner. Nach dem ersten Entwurf: Kopf etwas
weiter nach vorn, damit sich der Hals nicht so stark biegen muss.

- **Aufbau:** Beide Dateien laden ihre Vorlage (`echse_natur*.py`) in den eigenen Namensraum und überschreiben nur, was anders ist.
  Änderungen an der Vorlage wirken also auf beide Figuren.
- **Haltung:** `BECKEN`, `LENDE`, `BRUST`, `NICK` in `echse_anmut_clips.py`; `arm` gleicht die Neigung der Brust aus. `posen` und
  `entwurf` schreiben die Seitenlinie ins Protokoll (`linie_messen`: Schulter, Schwanzansatz, Kopf, Hand in cm nach hinten).
- **Form:** `RUMPF`, `HALS`, `SCHULTER`: der Rumpf schwingt schon in der Ruhelage, der Hals ist unten breit und geht über den
  Nackenmuskel in abfallende Schultern über, oben biegt er sich nach vorn zum Kopf. `KNIEDORN` = Länge und Dicke.
- **Material:** Platten breiter, dunkelgrau und narbig wie Leder (`plattenrelief`, `plattenfarbe`), Schuppen als weiche Buckel, Hals und
  Schultern fast glatt, zwischen den Platten sattes Grün. Haut, Platten, Kamm und Kragen glänzen verschieden (`RAU`).
- **Bewegungen im Menü** (`drache_menue.py`, seit 2026-12-24, vorerst in Ordnung (Nutzer, 2026-12-24), Änderungen folgen später): `idle` und acht Einlagen als Schlüsselwerte. `RUHE` nennt alle
  Stellgrößen, jeder Clip beginnt und endet dort. Eine ganze Drehung (`gier` 0 bis 360) endet bei 360, sonst dreht sie sich zurück.
  Die Füße haben eigenes `l_gier`, `r_gier`; beim Drehen stehen sie eng (`eng`). `greifen` legt die Hand auf Schwanz und Maul. Fingerknochen (`finger_anlegen`,
  `hand_f1a.L` …) gibt es nur im Menümodell. Beim Armwechsel schwingt die Hand außen um den Schenkel (`WEG`).
  Die Zeiten der Flamme (`GLUT`) stehen auch in `ember_breath.gd` (`FIRE_FROM`, `FIRE_TO`).
- **Schwanz im Menü** (seit 2026-12-24, Vorgabe „zu starr“): zwölf Knochen statt vier, nur im Menümodell (`schwanz_anlegen`); die Sheets
  behalten `tail1` bis `tail4`. `schwanz_stellen` dreht jedes Glied einzeln, jedes hinkt dem vorigen etwas nach (`NACHLAUF`). Stellgrößen:
  `s_hoch` hebt, `s_quer` schwingt den ganzen Schwanz zur Seite, **`s_ende` nur das hintere Stück** (`stalk`: vorn ruhig, hinten deutlich,
  Nutzervorgabe), `s_bogen` krümmt, `s_amp` Welle in Ruhe, `s_zuck` schnelles Zucken, `s_seit` dreht ihn um die Hochachse (hängt er
  senkrecht, verdrillt ihn das nur).
- **Geführter Schwanz** (`tail`, `clip(…, bahn=)`): folgt drei Linien `HINTEN`, `AUSGESTRECKT`, `VORN`. Gemischt wird die Biegung je Glied
  (`_abschreiten`), nicht die Punkte: Beim Mischen der Punkte klappte die Spitze um 180° in einem Bild um. Die linke Hand hält das Ende
  (`schwanz_ort`, Lage 0,86), die rechte streicht zweimal bis dorthin.
- **Prüfen:** `drachenmaid_anmut menue messen <clip>` misst Schwanz und Hände, mit `schwanz` am Ende nur den Schwanz;
  `posen menue:<clip>@2-4.5` zeigt nur dieses Zeitfenster. Menü- und Sheet-Clips nicht in einem Aufruf mischen (verschiedene Schwanzknochen).
- **`idle` im Sheet ohne Feuer** (Nutzervorgabe 2026-12-24: Feuer nur im Kampf und beim Zaubern): Sie hebt die linke Hand, mustert die
  Krallen, lässt sie sinken und sieht hochmütig weg.
- **Ein Angriff:** nur `shove` (Vorgabe), `punch` und `kick` fehlen in `CLIPS`; das Spiel zeigt dafür `shove`. Bild 0 bis 2 Luft holen,
  3 bis 5 der Strahl im Ausfallschritt (Schleife, solange sie speit), 6 und 7 aufrichten. Diese Aufteilung kennt
  `Shaman` (`BREATH_ANIM_OPEN_MS`, `BREATH_ANIM_OPEN_SPAN_MS`, `BREATH_ANIM_CLOSE_MS`).
- **Schwanz:** Er hängt in der Ruhelage steiler als bei der natürlichen. Winkel aus `echse_clips.py` passen deshalb nicht: Im Sitzen hob
  er den Körper an, bei den Leichen stach er in den Boden. Eigene Fassungen: `sit`, `airborne`, `dead_back`, `dead_front`.

**Nach einer Änderung neu einspielen:** wie bei der natürlichen, mit den Namen oben.

## Drachenmaid (`echse.py`, `echse_clips.py`, Einheit `drachenmaid`)

**Seit 2026-12-23 nicht mehr im Spiel, ersetzt durch die natürliche Drachenmaid (voriger Abschnitt), ihre Sheets sind aus `assets`
gelöscht; die meisten ihrer Clips braucht
die neue Fassung weiter.** Das Folgende beschreibt den Stand davor.

Seit 2026-12-19. **Stand: Modell abgenommen, 13 Sheets gerendert (`sheets\shaman_dragon_maid`),
vom Auftraggeber zum Einbau freigegeben, seit 2026-12-19 im Spiel (`assets\units\shaman_dragon_maid`,
nur Aussehen); Abnahme der Animationen offen.** Im Spiel ist sie `ShamanKind.DRAGON_MAID`, seit 2026-12-19
im Skirmish wählbar, noch ohne Gaben; zu sehen über das Menü, mit `-- shamans=dragon_maid` oder
`tests\diag_shaman_looks.gd -- <ordner> dragon_maid` (ohne `--headless`). Test:
`tests\test_shaman_kinds.gd`, `test_dragon_maid_look`.

**Vorgaben des Auftraggebers (2026-12-19):** kein Maid-Kostüm, sondern eine **weibliche Echse**
(gedacht an die Echsenfrauen eines bekannten Rollenspiels, hier eine eigene Gestaltung):
**schlank, hochgewachsen, elegant**; die **langen Beine** sollen zu sehen sein; sie trägt **nur
einen kurzen Poncho**. Erst den Entwurf vorlegen.

```powershell
& $B --background --factory-startup --python D:\game\Populous-TheEnd\tools\einheiten\einheit_bauen.py -- drachenmaid entwurf
```

`entwurf` schreibt (rund 1,5 min) `bilder\drachenmaid_entwurf.png`, `_kopf.png`, `_spielgroesse_x5.png`,
`_ruhe.png` und `werkbank\drachenmaid.blend`. `sheets` braucht rund 5 min. Ein einzelnes Bild eines
Clips groß (vier Ansichten, Spielgröße, Kopf nah) liefert der Modus `bild`, z. B. `-- drachenmaid bild
punch 4` → `bilder\drachenmaid_punch4_entwurf.png`, `_spielgroesse_x5.png`, `_kopf.png` (geht für jede
Einheit).

- **Aufbau** wie bei der Werwölfin, aber eigene Maße (nichts aus `wolf.py` verändert, nur dessen
  Hilfen `netz`, `buschel`, `_alle` und aus `fuchs.py` `randschleifen`, `borte` benutzt): Rumpf,
  Arme, Beine und Schwanz eine Haut (Voxel 6 mm, Bone Heat), Kopf, Hände und Füße fein gebaut und
  starr an `head`, `hand`, `toe` in den Körper gefügt; Hörner, Krallen und Gesicht starr.
  Dieselben Knochennamen wie die Werwölfin, dazu `tail1`–`tail4` am Schwanz.
- **Rückmeldung zum ersten Entwurf (2026-12-19):** die Form eher wie die linke Figur auf dem
  Vorlagenbild des Auftraggebers (`Downloads\Lizard.avif`, eine Echsenfrau aus einem Rollenspiel). Übernommen ist nur
  die Form, nicht deren Kopffächer oder Farben: Sanduhr (Brustkorb 28 cm breit, Taille 18 cm,
  Hüfte 35 cm), Oberschenkel oben kräftig (Radius 9,6 statt 7,8 cm) und zum Knie stark verjüngt,
  Knie enger als die Hüften, dünnere Unterschenkel und Arme, Hals länger und dünner und nach oben
  leicht vorgeneigt, Kopf kleiner (`KOPF_MASS` 0,98 statt 1,08; der Kopf ist um `KOPF_BAU`
  gezeichnet und wird nach `KOPF_FUSS` versetzt), Schwanz fällt schräger und schleift länger am
  Boden, kleine Dornen an den Ellbogen. Der erste Entwurf liegt in der Sitzungsablage, nicht im Repo.
  Die schmale Taille liegt unter dem Poncho.
- **Zweite Rückmeldung (2026-12-19):** Hals dünner und etwas länger, Füße und Klauenhände größer,
  Arme 10 % länger. Umgesetzt: Hals oben 3 cm Radius statt 4 (`HALS`), 3 cm länger; Hände und Füße
  ×1,25 (`HAND_GROESSE`, `FUSS_GROESSE`; die Hand wächst weich ab dem Handgelenk, der Fuß um den
  Ballen), Krallen länger; Oberarm 31,4, Unterarm 29,2 cm (`OBERARM`, `UNTERARM`). Damit die
  Figur oben in der Zelle bleibt, sitzt der Oberkörper oben 1,5 cm tiefer und die großen Hörner
  liegen flacher. Der zweite Entwurf liegt in der Sitzungsablage.
- **Maße:** Hornspitzen rund 1,85 m (Werwölfin 1,74). Zehengänger-Beine mit Hüfte bei 0,99 m
  (Knie 0,645, Sprunggelenk 0,40): die Beine sind gut die Hälfte der Figur. Schultern bei 1,43 m,
  der Hals reicht von 1,44 bis gut 1,70 m. In der Spielzelle 84–89 px hoch, oben mindestens 3 px
  frei.
- **Kopf (meine Wahl):** Echsenkopf mit mittellanger Schnauze (beim ersten Versuch zu lang und flach,
  gekürzt), flache Brauenwülste, bernsteinfarbene Augen mit Schlitzpupille schräg nach vorn,
  Nasenlöcher, lange Maullinie; zwei lange Hörner nach hinten, darunter zwei kleine, je zwei
  Wangenzacken, ein kleiner Kamm am Hinterkopf und vier Zacken im Nacken (`KOPF_MASS` 0,98).
- **Schwanz:** rund 1,1 m, hängt hinten herab und liegt mit dem Ende am Boden; in der Ruhepose
  schwingt er zu ihrer Linken (`echse_clips.schwanz`). Dunkle Ringe zur Spitze hin, Unterseite hell.
- **Farben (meine Wahl):** Jadegrün (`dm_schuppe`), Kehle, Bauch und Unterkiefer blassgrün
  (`dm_hell`), Scheitel, Nacken, Rückenstreif und Schwanzringe dunkelgrün (`dm_dunkel`), Hörner und
  Krallen dunkel (`dm_horn`). Zwischen den Schuppentönen keine Linie (`echse.OHNE_GRENZEN`).
- **Poncho** (`poncho_bauen`): der ganze Poncho in der **Stammesfarbe**, dazu zwei dunkle Streifen
  über dem Saum, Borte an Saum und Halsausschnitt und Fransen (`dm_borte`, Pflaume). Eine Schale
  aus Strahlen auf den Körper ohne Arme: oben liegt er auf Schultern und Brust, unter 1,47 m fällt
  er gerade und wird zum Saum weiter; zur Seite deckt er wie ein Cape den Oberarm der Ruhepose.
  Der **Saum ist eine durchgehende V-Linie**: vorn spitz bis 1,02 m, zu den Armen hin bis knapp unter
  die Schultern (1,29 m), hinten 1,18 m über der Schwanzwurzel. Die Arme kommen unter dem Saum
  heraus. Erste Fassungen: eng an den Armen (wirkte wie ein T-Shirt), dann seitlich offen (Weste);
  verworfen. Am 2026-12-19 auf Wunsch kleiner (vorher Saum 0,905 / 1,215 / 1,10 m, zum Saum
  3 + 5 cm weiter, jetzt 2 + 3 cm, `FALL_WEITE`, `FALL_SEITE`). Seitdem endet der helle Bauch über
  der Hüftbeuge (`BAUCH` ab 1,04 m, die Zacken laufen mit der Breite aus), sonst zeigte sich unter
  dem kurzen Poncho ein heller Fleck im Schritt; seit den Clips ab 1,10 m, weil sich beim Vorbeugen
  die Ponchospitze hebt. Gewichte: am Halsausschnitt die der Haut, sonst an `chest`; die Cape-Seiten
  über den Oberarmen (ab 15 cm neben der Mitte, unter 1,44 m) zu 60 % am Oberarm (`ARM_ANTEIL`), damit
  gehobene Arme sie mitnehmen statt durchzustoßen.
- **Angriff (Vorgabe des Auftraggebers, 2026-12-19):** ihr einziger Angriff ist ein **Flammenatem**, er
  ersetzt alle anderen Angriffe. Die Angriffs-Clips `punch`, `kick` und `shove` zeigen deshalb alle den
  Flammenatem (Kopf vor, Maul auf), keinen Schlag, Tritt oder Stoß.
- **Kiefer** (`kiefer_gewichte`, Knochen `jaw` am Kopf, Drehpunkt am Kieferwinkel): unter der
  Maullinie hängt der Kopf am Unterkiefer, darüber am Kopf, vor dem Kieferwinkel mit harter Grenze.
  Die Flächen, die über die Grenze reichen, sind ein schmaler Streifen an der Maullinie in
  `dm_maul` (dunkles Rot): geschlossen verschwindet er unter der Maullinie, beim Öffnen dehnt er sich
  zum Maulinneren. Gestellt über `echse_clips.maul(grad)`.
- **Flammenatem** (`echse.Atem`, meine Wahl: die Flamme steckt im Sprite): eine Flammenzunge aus dem
  Maul in Blickrichtung zwischen Ober- und Unterkiefer, 34 cm lang bei `fx atem` = 1 (`ATEM_LAENGE`),
  am Ende 30 % der Länge breit (`ATEM_WEITE`), dazu zwei Ballen, die mit der Phase nach vorn wandern.
  Drei Schalen in den Glutfarben wie die Handflamme des Feuerkriegers, ohne Lichtstufen und Linien;
  sie hängt in `E.FLAMMEN`, damit `aufnehmen_comic` sie vor jedem Bild zur Kamera richtet. Länger
  passt sie in der Seitenansicht mit dem Körper nicht in die Zelle. `bewegung.FX` hat dafür den
  Schlüssel `atem` (Vorgabe 0).
- **Clips** (`echse_clips.py`, alle meine Wahl, Abnahme offen):
  - `idle` (8 Bilder, 6 fps): neigt den Kopf neugierig zur Seite, schnaubt dann eine kleine Flamme.
  - `walk`: Lauf der Werwölfin, aufrechter, Arme schwingen knapp.
  - `cast` (Schleife): Klauen vor der Brust erhoben, Kopf zurück, im Maul glimmt eine kleine Flamme;
    dann stößt sie die Klauen vor.
  - `punch` **Feuerstoß**: holt mit zurückgelegtem Kopf Luft, stößt den Kopf vor, kurzer Strahl.
  - `kick` **fegender Atem**: geduckt, schwenkt den Strahl von ihrer Rechten nach links.
  - `shove` **großer Strahl**: tiefer Atemzug mit gehobener Brust, Schritt vor, längerer Strahl
    (`atem` 1,15).
  - `sit`, `roll`, `drown`, `airborne`, `dead_back`, `dead_front` nach denen der Werwölfin.
  - **Schwanz:** über 1 m lang. Gerade nach hinten passt er mit Kopf, Armen oder Flamme nicht in die
    64 px breite Zelle; in Bewegung liegt er deshalb im Bogen zur Seite (`schwanz(..., bogen=)`), im
    Flug etwas gehoben (sonst wirkt der Bogen nicht), die Beine dort angezogen.
- **Prüfstand 2026-12-19:** `drachenmaid sheets` ohne `ANGESCHNITTEN`; `sheets_pruefen.py` meldet nur,
  dass `cast` nicht in der Ruhepose beginnt (Schleife, wie bei der Werwölfin).
- **Einbau (2026-12-19):** Sheets nach `assets\units\shaman_dragon_maid` kopiert, `--headless --import`.
  Der Atlasplatz `shaman_dragon_maid` war schon angelegt; `attack` und `jump` kommen weiter von der
  klassischen Schamanin.
- **Offen:** Abnahme der Animationen; Gaben (Flammenstoß als Spielmechanik, Feuerimmunität, billigere
  Hausausbauten, Konzept in `plans\10n_shaman_kinds.md`) und Wählbarkeit.

## Tiere (`tiere.py`, `tiere_clips.py`, Einheiten `reh`, `hirsch`, `affe`)

Seit 2026-12-21, Nutzervorgabe: neutrale Tiere für die Welt, zuerst Rehe und Affen, nur Fressen und
Gehen, in acht Blickrichtungen und im Stil der Fußeinheiten. Spielseite in `docs\game_spec.md` §4 „Tiere“.

- **Reh und Hirsch** sind ein Körper mit zwei Sheet-Sätzen: `reh` (Hirschkuh, ohne Geweih, Ordner
  `animal_deer`) und `hirsch` (mit Geweih, `animal_stag`), dieselben Clips. Begründung: Körperbau und Gang
  sind gleich, nur das Geweih unterscheidet sie; im Spiel führt jedes Rehrudel genau ein Hirsch an.
- **Affe** (`affe`, `animal_monkey`): kleiner Primat mit langem Schwanz, frisst hockend eine Frucht aus der
  rechten Hand (Teil `Frucht`, nur im Clip `eat` sichtbar), geht auf allen vieren.
- Körper aus Querschnitt-Tabellen (`H_*`, `A_*`) als Voxelhaut, eigenes Skelett, automatisch gewichtet
  (`tiere.figur_bauen`, bricht bei ungewichteten Punkten ab). Augen, Nase, Geweih hängen starr am Kopf.
  Farben `rh_*` und `af_*` in `tiere.FARBEN`; keine Stammesfarbe, keine Masken im Spiel.
- Clips (`tiere_clips.py`): `eat` 8 Bilder, 5 fps (Rehe: Kopf am Boden, beißen, Ohren- und Wedelzucken; Affe:
  Frucht zum Mund), `walk` 8 Bilder, 10 fps (Rehe Trab mit diagonalen Beinpaaren, Affe Vierfüßergang).
  Vorzeichen der Drehungen: +X = Bein nach hinten, Hals/Kopf nach unten, Schwanz nach oben.
- Seit 2026-12-21 (plans/10p Stufe 1b) auch `fly` (8 Bilder, 8 fps: auf der Seite, Beine zappeln), `roll`
  (8 Bilder, 10 fps: einmal um die Längsachse, Beine angezogen) und `dead` (1 Bild: auf der Seite, Hals
  gestreckt). Alle drei sind **liegend gerendert** (`'liegt': True`, `_laengs(grad)` dreht den ganzen Körper um
  die Längsachse durch die Hüfte; `fly` zusätzlich `'boden': False`). `TierFigur.setzen` mittelt liegende Posen
  waagerecht in der Zelle, sonst stießen Rücken oder Beine an. Im Spiel stehen sie deshalb nicht in
  `AnimalRenderer.ROLLED_ANIMS`.
- **Zellen:** Hirschkuh 96 × 96, Hirsch 112 × 112 (seit 2026-12-21: mit Geweih passte er geworfen nicht in
  96 px), Affe 64 × 64 (`tiere.ZELLEN`), Maßstab wie die Einheiten (`PX_JE_M` 46). Der
  Fußpunkt liegt 10 px über dem Zellboden (`tiere.FUSS_PX`, im Manifest `foot_px`), sonst stießen die Hufe
  in den Rückansichten unten an. Der Rehkörper sitzt um 0,14 m versetzt in der Zelle (`tiere.VERSATZ`), damit
  Kopf und Hinterteil in den Seitenansichten gleich viel Rand haben. Der Entwurf nimmt eine Querformat-Kamera
  (`tiere.ENTWURF`).
- Der `UnitRenderer` des Spiels kann diese Zellen nicht (ein Atlas mit einer Zellgröße für alle Einheiten,
  festes Quad 0,96 × 1,44 m, Fußpunkt 7 px); die Tiere zeichnet deshalb der eigene `AnimalRenderer`, der Größe
  und Fußpunkt aus dem Manifest liest.

```powershell
& $B --background --factory-startup --python D:\game\Populous-TheEnd\tools\einheiten\einheit_bauen.py -- reh entwurf
```

```powershell
& $B --background --factory-startup --python D:\game\Populous-TheEnd\tools\einheiten\einheit_bauen.py -- reh sheets
```

(ebenso `hirsch` und `affe`; ein Sheets-Lauf dauert rund 1 min.) Ansehen mit `vorschau.py` (liest die
Zellgröße aus dem Manifest), dann ins Spiel kopieren, nur Bilder und Manifest (die Masken braucht das Spiel
nicht):

```powershell
foreach ($p in @(@('animal_deer','deer'), @('animal_stag','stag'), @('animal_monkey','monkey'))) { foreach ($f in @('eat.png','walk.png','fly.png','roll.png','dead.png','attack.png','manifest.json')) { Copy-Item "D:\game\Populous-TheEnd\tools\einheiten\sheets\$($p[0])\$f" "D:\game\Populous-TheEnd\assets\animals\$($p[1])\" } }
```

danach `--headless --import`. Im Spiel ansehen: `tests\diag_animals_look.gd` (ohne `--headless`; mit `harm=1`
die Bilder von Brand, Wurf, Rollen und Leiche).

Stand 2026-12-21: alle drei gerendert und im Spiel (Dornwildnis), Abnahme der Optik durch den Nutzer offen.
Größen im Sheet: Reh `eat` 43–54 px, `walk` 55–75 px breit; Hirsch `walk` 68–87 px; Affe 27–47 px.
Die Kopie der Baukette in gymnastikschuh (`einheiten`) hat die Tiere noch nicht.

Seit 2026-12-21 auch `fly`, `roll`, `dead` gerendert und im Spiel (Abnahme offen). Neue Clips in
`tiere_clips.CLIPS` eintragen; das Spiel lädt jede Animation aus dem Manifest.

Seit 2026-12-22 `attack` (8 Bilder, 10 fps, ein Schlagtakt von 0,8 s) für die Plagetiere: `h_schlagen` (Hirschkuh steigt
und schlägt mit den Vorderhufen), `h_stossen` (Hirsch mit dem Geweih), `a_schlagen` (Affe mit beiden Händen). Der Treffer
liegt in Bild 2 und 3, denn das Spiel startet den Clip mit dem Schlag. Der Affe holt mit gebeugten Armen aus, gestreckt
ragte er aus der 64er-Zelle. Beim Kopieren ins Spiel `attack.png` mitnehmen. Abnahme offen.

## Hirschkrieger (`hirschkrieger.py`, Einheit `hirschkrieger`)

Stand 2026-12-29: Form abgenommen; Skelett, elf Clips und Sheets gebaut, Bewegungen abgenommen. Seit demselben Tag im
Spiel (`StagWarrior`, `docs/game_spec.md` §4 „Hirschkrieger“).
Vorgabe: menschlich ist nur die grobe Gestalt auf zwei Beinen, alles andere Hirsch und Affe.

- Hirsch: Kopf, Lauscher, Geweih mit Schaufeln, Hinterläufe mit hoher Ferse und Hufen, Kitzflecken.
- Affe: Mandrillgesicht, Hauer, lange schwere Arme, Mantelfell, Greifschwanz.
- Hände (Vorgabe 2026-12-29): lange schmale Handfläche, lange Finger, kurzer Daumen weit hinten am
  Handgelenk, Fell auf dem Handrücken, Knöchel glatt ohne Wülste oder Hornplatten.
- Hufe (Vorgabe 2026-12-29): durchgehend dunkel, keine Streifen.
- Stammesfarbe: breite Wickel mit Bändern am Geweih, Unterarmwickel, Wangenwülste. Kein Lendenschurz (Vorgabe
  2026-12-29, er störte das Bild); die Knochen `flap_*` bleiben leer, weil `bewegung.Figur` sie erwartet.
- `SPIELMASS = 1.30`: so viel kleiner steht die Figur in der 64×96-Zelle, sie füllt sie mit bis zu 90 px fast aus.
  Die Größe im Spiel ist davon unabhängig: `sprite_scale` je Einheit, wie bei der Schamanin. Vorgabe 2026-12-29:
  1,5-mal `Balance.UNIT_SPRITE_SCALE` (`Balance.STAG_WARRIOR_SIZE`, rund 2,7 m mit Geweih). Eine größere Zelle
  nur für ihn geht nicht: `UnitSpriteLibrary.build_atlas` legt alle Fußeinheiten in einen Atlas mit einer Zellgröße.
- Gebaut wird in der Bindehaltung `G` (Arme 45° abgespreizt, Beine gleich). Die abgenommene Haltung `G_STAND` ist der
  Clip `stand`; Fell, Mähne und Farben rechnen über `stand_lage()` in ihr und werden zurückgedreht.
- Gewichte: Bone Heat auf einem groben Netz, dazu Rampen für Hals, Schwanz, Hand, Finger und Huf. Jede Fellsträhne
  nimmt ganz die Gewichte ihrer Wurzel; Geweih, Augen und Kopffell hängen starr am Kopf, die Ohren an eigenen Knochen.
- Clips in `hirschkrieger_clips.py`: `huf()` stellt die Hufspitze auf den Boden und rollt über sie ab, `sprung()` führt ein
  Bein in der Luft, `faust()` ballt die Finger. Nur `punch` (Hammerschlag) und `kick`, kein `shove`. `walk` läuft mit 12 fps
  und Flugphase, passend zu 6 m/s. `zurueck()` versetzt Lauf samt Hufen, damit das Einpassen nicht ruckt.

    einheit_bauen.py -- hirschkrieger bau [grob]          # Figur mit Skelett nach werkbank/hirschkrieger_rig.blend, rund 80 s
    einheit_bauen.py -- hirschkrieger entwurf             # Standbilder nach bilder/hirschkrieger_*.png
    einheit_bauen.py -- hirschkrieger posen walk,punch    # Kontaktbögen nach bilder/posen
    einheit_bauen.py -- hirschkrieger sheets [walk,punch] # Sheets nach sheets/stag_warrior, je bewegtem Clip 40 bis 110 s

  `posen` und `sheets` nehmen das gesicherte Rig: nach Änderungen an `hirschkrieger.py` erst `bau`.

## Stolpersteine

- Mengen von Blender-Elementen (`{e for e in bm.edges …}`) haben keine feste Reihenfolge: `set.pop()` zieht nach
  Speicheradresse. Bis 2026-12-20 begann `fuchs.randschleifen` so jede Randschleife woanders, und die Fransen am Poncho
  der Drachenmaid (jeder dritte Randpunkt) saßen bei jedem Lauf anders. Seitdem wird nach Index sortiert; die Sheets
  sind von Lauf zu Lauf pixelgleich. Wer Elemente aus einer Menge nimmt, sortiert sie vorher.
  Drachenmaid und Feenkönigin sind am 2026-12-20 danach neu gerendert und eingespielt (die Feenkönigin damit auch auf dem
  Ballettschuh-Golem vom 2026-12-19, 18:16); die Fuchsmagierin im Spiel weicht davon in 4 Pixeln ab und blieb, wie sie ist.

- Gleichmäßige Wandstärke (`dicke(..., gleich=True)`) zieht an Schalen mit geglätteten Rändern
  Stacheln. Helm und Brustpanzer nehmen deshalb `gleich=False`.
- Kleidung am Rumpf über `Haut.rumpf` bauen, nicht über die Tabelle `RUMPF`: Brust und Gesäß
  stehen über die Tabelle hinaus und drücken sonst durch.
- `haar_punkt` statt `kopf_punkt` fürs Haar: die Kopftabelle läuft unten ins Kinn, das Nackenhaar
  landete sonst dort.
- Die Fußdrehung `FUSS_AUSSEN` steht an zwei Stellen mit demselben Vorzeichen (Körper und
  Skelett). Am ersten Entwurf zeigten die Zehen nach innen.
- Zum Ansehen einer neuen Haltung reicht ein einzelnes Sheet (`-- krieger sheets punch`, 15 s).
- Die Maske der Stammesfarbe entsteht aus der Farbe des Materials `tuch` (Abstand unter 0,03).
  Eine andere helle Farbe darf ihr nicht zu nahe kommen: die Hörner sind deshalb etwas grauer.
- Der Feuerball beim Abschuss darf nicht weit vor dem Körper liegen: um die Körperachse passen
  0,65 m in die Zelle, ragt er hinaus, rutscht der ganze Körper in diesem einen Bild zurück
  (Protokoll: „eingepasst“). Jetzt sind es 6 cm, das liest sich als Rückstoß.
- Ein Teil ohne Elternobjekt gilt als freies Teil (`Figur._netz` rechnet seine Matrix ein). Wer
  ein neues Teil frei baut, darf es nicht ans Skelett hängen, sonst zählt es doppelt verschoben.
