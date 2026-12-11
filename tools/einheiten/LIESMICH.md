# Fußeinheiten als 3D-Figur: Brave, Krieger, Techniker, Feuerkrieger und Priester

Seit 2026-12-10. Krieger und Techniker entstehen aus einer gemeinsamen 3D-Figur statt aus dem
Bildgenerator: derselbe Körper mit demselben Lendenschurz wie der Brave, je Einheit andere
Ausrüstung. Seit 2026-12-11 kommt auch der Brave selbst aus dieser Figur (nur Haar und
Lendenschurz, kein Werkzeug); seine Sheets aus dem Generator sind ersetzt. Seit 2026-12-11 abends
kommen auch Feuerkrieger und Priester (im Spiel `preacher`) aus ihr, nach je sechs bzw. sieben
Vorlagenbildern des Auftraggebers; damit stammt keine Fußeinheit mehr aus dem Generator. Figur,
Bewegungen und Sheets kommen aus Code (Blender), es wird keine fremde Grafik geladen. Der Ordner liegt unter `tools\` mit `.gdignore`, Godot importiert hier nichts.

| Datei | Inhalt |
|---|---|
| `einheit_bauen.py` | Blender: Körper, Skelett, Ausrüstung, Bilder, Sheets |
| `bewegung.py` | Haltungen und Clips (von `einheit_bauen.py` geladen), Tabelle `CLIPS` am Ende |
| `vorschau.py` | Python mit Pillow: Sheets vergrößert ansehen, GIF aller Animationen |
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

## Aufrufe

Der Store-Starter von Blender kehrt sofort zurück und gibt nichts aus. Fertig ist ein Lauf, wenn
in `bau_protokoll_<einheit>_<modus>.txt` die Zeile `fertig` steht; bei einem Fehler stehen dort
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
- **Brave:** nichts weiter. In den Trage-Sheets liegt ein Stamm auf der rechten Schulter.
- **Krieger:** Helm mit Kamm und Hörnern, Brustpanzer mit gezacktem Saum, Riemen, Schulterfell,
  Rundschild am linken Unterarm, Schwert (Klinge 55 cm) in der rechten Faust.
- **Techniker:** helles Stirnband, dunkle Lederschürze mit Halsband, Armstulpen, Werkzeugtasche
  hinten rechts, Hammer in der rechten Faust. In den Trage-Sheets ist der Hammer weg und ein
  Stamm liegt auf der rechten Schulter (`zeigen` in `CLIPS`).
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

## Stolpersteine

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
