# Kampagne I: Die Werwölfin (Entwurf, sechs Missionen)

Stand 2026-12-20. Ersetzt den Abschnitt I in `02_missionen.md` (dort fünf Missionen, mehrere
Freischaltungen je Mission). I.1 bis I.6 sind gebaut und im Kampagnenmenü spielbar (Stand 2026-12-25).

## Vorgaben (2026-12-20)

1. Die Wölfin hat am Anfang **keinen einzigen Zauber**. Sie lernt sie erst aus der Not, weil die
   Leute der Harpie sie als Monster sehen und jagen.
2. Zuerst kämpft sie ohne Magie. An einem **Totem im gegnerischen Dorf**, das sie in die Knie
   zwingen muss, um Ruhe zu haben, durchflutet sie Magie, und sie lernt den Sprung auf die
   nächstgelegene Welt.
3. Dort geht es weiter, und sie lernt die nächsten Zauber, zuerst den Feuerball. Der
   **Weltensprung steht nie in der Zauberleiste**; er ist Geschichte und Missionsziel.
4. Gebäude und Zauber kommen sehr langsam: **eines je Mission**, ausnahmsweise zwei, wenn das
   eine ohne das andere sinnlos ist (Sägewerk ohne Bretterverbrauch).

Aus deiner Geschichte bleibt: allein in der Wildnis, gejagt, Flucht, Schleichen und etwas
Sabotage, geschundene Arbeiter, denen sie zufällig hilft, ein oder zwei Kämpfe mit eigenen
Anhängern, das geplante Ritual für die Mondgöttin, die ganze Armee der Harpie, Flucht mit dem
gerade gemeisterten weiten Sprung.

## Freischaltungen

| Mission | Neu | Warum genau hier |
|---|---|---|
| I.1 Gejagt | nichts (Nahkampf, Gebäude stürmen) | sie hat nur sich selbst |
| I.2 Funkenflug | Zauber **Feuerball** | im Käfig vor dem großen Feuer begreift sie die Flammen |
| I.3 Unter eigenem Dach | Gebäude **Hütte** | die Befreiten brauchen ein Dach, und Bevölkerung ist Mana |
| I.4 Die Hintertür | Gebäude **Kaserne** (Krieger) | das Wissen dazu stiehlt sie in der Mission; danach die erste Schlacht mit eigenen Kriegern |
| I.5 Der Dornenring | Gebäude **Werkstatt** mit der **Feuerramme** | nur die Ramme bricht den magischen Dornenring; die Pläne der Försterei findet sie am Ende |
| I.6 Der weite Sprung | Gebäude **Försterei** (Pläne aus I.5) | auf der kahlen Welt wächst sonst kein Holz |

Reinkarnationsplatz und Holzstation baut der Spieler in dieser Kampagne nicht selbst; das Skript
stellt sie hin (I.3). So bleibt es bei einer Neuerung je Mission. Was eine Mission erlaubt,
regelt `Tribe.mission_limits` (Gebäude) und der Zaubersatz, den der Stamm bekommt.

## Wie die Welten zusammenhängen

Nur Schamaninnen reisen. Die Leute der Harpie können ihr also **nicht** von Welt zu Welt folgen:
Auf jeder Welt dieser Kampagne steht ein Posten, den die Harpie früher dort abgesetzt hat (Holz,
Totems, Gefangene). Erst in I.6 kommt sie selbst, mit allem, was sie mitnehmen kann.

Die Wölfin springt bis in I.6 hinein immer nur eine Welt weiter und nimmt mit, wer bei ihr steht. Gebautes
bleibt zurück; jede Mission mit Basis fängt deshalb klein an. Jede Mission hat eine eigene Welt.

## I.1 Gejagt (gebaut)

Dornwildnis · Jagd, Flucht, Schleichen, Sturm · ohne Basis · etwa 8 bis 10 Minuten

**Ausgangslage.** Die Wölfin ist allein in ihrem Bau: kein Stamm, kein Zauber, kein
Reinkarnationsplatz. Ihr Tod ist das Ende.

**Anfang (neue Fassung des Nutzers, 2026-12-23).** Sie hat Hunger, und auf der Lichtung vor dem Bau
grast ein Reh. Sie soll es erlegen; es ist erst schneller als sie und ermüdet nach fünf Sekunden.
Ein Sammler sieht, wie sie es tötet, und rennt in Panik weg (Zwischensequenz). Sie denkt sich nicht
viel dabei und jagt ein zweites Reh. Dabei taucht der Jagdtrupp der Harpie auf (3 Krieger,
2 Feuerkrieger): „Dieses Monster frisst uns unser Essen weg!“ Damit beginnt die Verfolgung.

**Ziele.**
1. *Entkomme den Jägern über den Dornkamm.* Der Trupp ist zu stark (im Probelauf stirbt sie nach
   rund zehn Sekunden, wenn sie sich stellt). Der Holzweg im Südosten ist breit, aber dahinter steht ein
   Hornposten mit zwei Feuerkriegern. Der Wildwechsel im Nordwesten ist schmal und unbewacht. Der
   Trupp verfolgt sie, solange er sie auf 40 m hat, und folgt ihr nicht über den Kamm.
2. *Reiße die Jagdhalle von Federhang nieder* und *besiege alle Bewaffneten des Dorfes.* Das Dorf
   liegt auf einer Terrasse mit harter Kante: vorn das Tor mit zwei bemannten Türmen und einem
   Krieger, hinten ein schmaler Steig, an der Halle ein weiterer Krieger. Turmbesatzungen
   erreicht sie erst, wenn der Turm fällt.
3. *Geh zum Totem über dem Dorf.* Dort durchflutet sie die Magie, und sie springt eine Welt
   weiter.

**Nebenziel.** *Reiße die Holzfällerhütte am Holzweg nieder.* Solange Hütte und Jagdhalle stehen,
rüstet die Halle neue Jäger aus: den ersten 150 s nach dem Überqueren, dann alle 90 s, höchstens
zwei. Sie stellen sich abwechselnd ans Tor und an die Halle.

**Regeln dieser Mission.**
- Sie stürmt Gebäude allein, nur in dieser Mission mit dreifachem Schaden (18 statt 6 Leben je
  Sekunde, seit 2026-12-22). Die Gebäude der Mission haben außerdem wenig Leben: Jagdhalle 240
  (13 s), Türme 90 (5 s), Holzfällerhütte 120 (7 s). Im Gebäude ist sie nicht angreifbar.
- Unbewaffnete (Braves) laufen in Panik davon, wenn sie auf 10 m herankommt. Nur Bewaffnete
  kämpfen. Das ist meine Zutat zu „sie sehen sie als Monster“; ohne sie haben im Probelauf die
  Dorfbewohner die Wölfin totgeschlagen.
- Wachen gehen nach einem Kampf auf ihren Posten zurück.

**Zwischensequenzen.** Anfang (Titelkarte, Wölfin, Reh), der Sammler nach dem ersten Riss, der
Jagdtrupp beim zweiten Reh, eine kurze beim
Überqueren des Kamms (Blick auf das Dorf; entfällt, wenn ihr jemand auf 40 m im Nacken sitzt,
dann kommen nur die Zeilen), Ende am Totem (vier Zeilen, zwei Lichtblitze). Alle lassen sich mit
Leertaste, Enter oder Esc überspringen; was sie in der Welt auslösen, geschieht trotzdem. Seit
2026-12-22 sind Wölfin, Jagdtrupp und Totem nah und von der Seite zu sehen.

**Probeläufe.** Ein einfacher Bot (`tests/diag_mission_wolf1.gd`) gewinnt fünf von sieben Läufen
in 5 bis 7,5 Minuten. Er verliert, wenn er die Holzfällerhütte stehen lässt und durchs Tor geht
(zwei Jäger Nachschub) und einmal im Feuer der Tortürme. Von Hand ist die Mission noch nicht
gespielt.

Mit dem neuen Anfang (2026-12-23) kam der Bot in fünf von fünf Läufen ohne nennenswerten Schaden
über den Kamm, 110 bis 125 s nach dem Start; zwei gewannen, drei verloren im Dorf.

**Offen.** Der Sprung am Ende ist nur Text und Lichtblitz, die Wölfin verschwindet nicht. Die
Leute der Harpie haben kein eigenes Aussehen. Kein Spielstand in der Mission, kein
Kampagnenfortschritt, kein „weiter zur nächsten Mission“.

## I.2 Funkenflug (gebaut)

Spanwelt (neu) · Ausbruch und Befreiung · ohne Basis · etwa 12 bis 15 Minuten

Neue Fassung des Nutzers vom 2026-12-22, ausgearbeitet in `06_mission_1_2_funkenflug.md`. Kurz: Der
erste Sprung misslingt, die Wölfin fällt ins Lager der Harpie und wird gefangen. Im Eisenkäfig soll sie
über einem großen Feuer gebraten werden; beim Anblick der Flammen lernt sie den Feuerball und sprengt
sich frei.

**Ziele.** Vier Käfige mit Anhängern zerstören, zwei Katapulte anzünden, dann den Sprungstein erreichen.
**Nebenziel.** Die Kaserne erobern; Braves werden dort Krieger, so viele man will.
**Niederlage.** Die Wölfin stirbt oder kein Anhänger lebt mehr. **Neu:** Feuerball.

## I.3 Unter eigenem Dach (Arbeitstitel)

Nebeltal · Dorf bauen, dann Patrouille abfangen · erster Basisbau · etwa 15 Minuten

Neue Fassung des Nutzers vom 2026-12-23, gebaut am selben Tag, ausführlich in `07_mission_1_3_dorf.md`. Kurz: Die Entkommenen bauen
ein Dorf. Eine Patrouille entdeckt es und muss gestellt werden, bevor sie Verstärkung holt. Ein Totem
zeigt der Wölfin, was aus ihr werden kann, und sie zieht zum ersten Mal freiwillig weiter.

**Ziele.** Mindestens 5 Hütten und 50 Anhänger, danach die Patrouille auslöschen, bevor sie das Tal
durchquert hat; sie rastet dreimal. **Neu:** Hütte. **Ende:** Acht Braves begleiten sie, wohin, ist Zufall.

## I.4 Die Hintertür (Arbeitstitel)

Furtwacht (neu) · Wissen stehlen, dann eine Armee abwehren · mit Basis · etwa 20 bis 25 Minuten

Neue Fassung des Nutzers vom 2026-12-23, gebaut, vorerst abgenommen 2026-12-26, Einzelheiten in `08_mission_1_4_hintertuer.md`. Kurz: Zwei
Basen der Harpie, davor eine Streitmacht an beiden Flussübergängen. Ein Holzfäller verrät den Bergpfad um die
Quelle. Durch die Hintertür zerstört die Wölfin die Technikerhütte und gewinnt das Wissen für die Kaserne.
Fünf Minuten später greift die Armee an.

**Ziele.** Technikerhütte zerstören, dann die Armee der Harpie besiegen. **Neu:** Kaserne, erst nach dem
Diebstahl. **Ende:** Verstärkung ist zu erwarten, sie ziehen ab. Eine Zeichnung gibt die erste Spur zum Ritual.

## I.5 Der Dornenring (Arbeitstitel, bisher „Die drei Steine“)

Dornenwelt (neu) · Weg freibrennen, Ring durchbrechen, Verteidiger schlagen · mit Basis · etwa 25 bis 30 Minuten

Neue Fassung des Nutzers vom 2026-12-24, Konzept in `09_mission_1_5_drei_steine.md`, nichts gebaut. Kurz: Die Wölfin
landet mitten in Dornen und muss sich freischlagen. Vom Hügel sieht sie den Weg, und ab da wächst das Heer des Gegners
auf bis zu 300 Leute. Den magischen Dornenring um die Grabungsstätte bricht nur die Feuerramme; die Pläne dafür liegen in einem
zugewachsenen Dorf.

**Neu:** Werkstatt mit Feuerramme. **Ende:** Die Schriftsteine sind schon fort. Der Hauptmann sagt, wer die Harpie ist und
worum es geht, und droht. Der Spieler entscheidet, ob er ihn tötet. Die Wölfin wittert die Truppen mit dem Stein und springt mit
bis zu 30 Leuten hinterher. Die Pläne der Försterei nimmt sie mit.

## I.6 Der weite Sprung

Kahle Höhe (neu) · Lieferung abfangen, Siedlung verteidigen, allein entkommen · mit Basis · etwa 15 bis 20 Minuten

Neue Fassung des Nutzers vom 2026-12-24, Konzept in `10_mission_1_6_weiter_sprung.md`; gebaut, vom Nutzer abgenommen und im Menü seit 2026-12-25. Kurz: Die Wölfin fängt den Wagen mit
den Steinen vor der Festung der Harpie ab, zieht mit allen ans andere Ende der Welt und studiert sie dort, bis die Harpie da ist (gut sechs Minuten, abzukürzen, wenn man ihr mit Kriegern entgegengeht). Ihre Anhänger bauen im Regen
eine Verteidigung auf der kahlen Welt; Holz kommt aus zwei Förstereien. Das Gespräch mit der Harpie scheitert, die Schlacht ist zu
gewinnen, der Krieg nicht. Verstärkte Wachtürme stören ihren Sprung. Ein Reh führt sie zu einem Totem, wo sie den langen Sprung lernt.

**Neu:** Försterei. **Ende:** Sie entkommt allein. Ihre Anhänger werden vernichtet, die Harpie hat die Steine zurück und beginnt das Ritual.

## Steckbrief Dornwildnis

Gebaut als `WorldDornwildnis` (`scripts/missions/worlds/world_dornwildnis.gd`), Karten-ID
`dornwildnis`. Nur für Missionen; im Skirmish nicht wählbar (`MapGenerator.mission_map_ids()`).

- **Größe:** 288 Zellen, Rand Meer. (Im ersten Umriss standen 144; für Bau, Kamm, Lager und Dorf
  mit Abstand zwischen den Begegnungen war das zu eng.)
- **Gelände:** bewaldetes Flachland auf 6,8 m. Der **Dornkamm** läuft von Nordwest nach Südost
  quer durch die Welt (26 m hoch, 14 m breit, unbegehbar) und trennt den Südwesten vom Nordosten.
- **Zwei Pässe:** der **Holzweg** (12 m breit) und der **Wildwechsel** (7 m breit), 122 m
  auseinander.
- **Bau der Wölfin:** ebene Mulde im Südwesten in einem Hufeisen aus Felszacken (5,6 bis 9 m),
  offen nach Nordosten.
- **Holzfällerlager:** Lichtung hinter dem Holzweg.
- **Federhang:** Terrasse im Nordosten, 3,5 m über dem Land, Radius 27 m, harte Kante. Torrampe
  nach Südwesten (8 m breit), hinterer Steig (knapp 5 m breit). Dahinter der Totemhügel.
- **Teich** im Norden, Felsnasen aus Rauschen im Wald.
- **Aussehen:** dunkelgrünes Wasser, blaugrüner Nebelhimmel (`WorldLook.for_map`).
- **Benannte Orte** für das Skript (`WorldDornwildnis.sites`): den, clearing, road, road_south, road_north,
  trail, trail_south, trail_north, camp, pond, village, gate_top, gate_foot, back_top, back_foot,
  totem.
- **Geprüft** (`tests/test_world_dornwildnis.gd`): alle Orte begehbar und auf der Scheibe; der Weg
  vom Bau über jeden Pass bis zum Totem ist durchgehend; mit zugemauerten Pässen ist vom Bau aus
  nichts jenseits des Kamms erreichbar; die Terrasse ist nur über die Rampen zu betreten.
- **Skirmish:** nein. Zwei ungleiche Hälften, ein Bau statt eines Startplatzes.

## Eigene Zutaten, die du bestätigen müsstest

- Namen: Federhang, Dornkamm, Holzweg, Wildwechsel, Funkenflug, Kahle Höhe (Steinhain heißt seit 2026-12-24 Dornenwelt).
- Die Leute der Harpie können nicht allein reisen; deshalb steht auf jeder Welt ein Posten, den
  sie früher abgesetzt hat. Das folgt aus „nur Schamaninnen reisen“, steht aber nicht in deiner
  Geschichte.
- Unbewaffnete fliehen vor der Wölfin (I.1), siehe oben.
- Totems machen den Sprung stärker (I.1 eine Welt). Seit 2026-12-24 wird er in I.5 präziser, der weite Sprung folgt in I.6.
  Das verbindet deine Totem-Szene mit dem Teleport am Ende.
- In I.2 kommt Feuer aus der Bevölkerung: Befreite sind Mana. Das ist die Spielregel, keine
  Zutat, aber sie macht die Befreiung zum Kern der Mission.
- Sprecher „Erzählerin“ in den Zwischensequenzen.

## Sprachausgabe

Jede Zeile hat eine Kennung (`w1_intro_1` und so weiter, Liste in
`scripts/missions/mission_wolf_1.gd`, Funktion `lines`). Liegt eine Aufnahme unter
`assets/audio/voice/wolf_1/<Kennung>.ogg` (auch `.wav` oder `.mp3`), wird sie gespielt. Als
Platzhalter liegen dort `.mp3`, vorab gesprochen von den deutschen Stimmen von Windows
(`tools/stimmen/LIESMICH.md`): Katja für die Wölfin, Hedda für die Erzählerin, Stefan für alle
anderen, je Sprecher in etwas anderer Tonhöhe. Eine `.ogg` oder `.wav` geht vor. Angehört habe
ich die Platzhalter nicht.
