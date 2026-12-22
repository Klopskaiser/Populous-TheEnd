# Kampagne I: Die Werwölfin (Entwurf, sechs Missionen)

Stand 2026-12-20. Ersetzt den Abschnitt I in `02_missionen.md` (dort fünf Missionen, mehrere
Freischaltungen je Mission). Mission I.1 ist gebaut und spielbar, I.2 bis I.6 sind Entwürfe.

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
| I.2 Funkenflug | Zauber **Feuerball** | in die Enge getrieben, bricht er aus ihr heraus |
| I.3 Zweihundert Scheite | Gebäude **Hütte** | die Befreiten brauchen ein Dach, und Bevölkerung ist Mana |
| I.4 Aufstand an der Furt | Gebäude **Kaserne** (Krieger) | die erste Schlacht mit eigenen Leuten |
| I.5 Die drei Steine | Gebäude **Försterei** und Zauber **Baumwachstum** | Ausnahme mit zwei: der Zauber lädt nur, solange eine Försterei steht |
| I.6 Der weite Sprung | Gebäude **Wachturm** | sie muss eine Stellung halten |

Reinkarnationsplatz und Holzstation baut der Spieler in dieser Kampagne nicht selbst; das Skript
stellt sie hin (I.3). So bleibt es bei einer Neuerung je Mission. Was eine Mission erlaubt,
regelt `Tribe.mission_limits` (Gebäude) und der Zaubersatz, den der Stamm bekommt.

## Wie die Welten zusammenhängen

Nur Schamaninnen reisen. Die Leute der Harpie können ihr also **nicht** von Welt zu Welt folgen:
Auf jeder Welt dieser Kampagne steht ein Posten, den die Harpie früher dort abgesetzt hat (Holz,
Totems, Gefangene). Erst in I.6 kommt sie selbst, mit allem, was sie mitnehmen kann.

Die Wölfin springt bis I.5 immer nur eine Welt weiter und nimmt mit, wer bei ihr steht. Gebautes
bleibt zurück; jede Mission mit Basis fängt deshalb klein an. Jede Mission hat eine eigene Welt.

## I.1 Gejagt (gebaut)

Dornwildnis · Flucht, Schleichen, Sturm · ohne Basis · etwa 6 bis 8 Minuten

**Ausgangslage.** Die Wölfin ist allein in ihrem Bau: kein Stamm, kein Zauber, kein
Reinkarnationsplatz. Ihr Tod ist das Ende. Ein Jagdtrupp der Harpie (3 Krieger, 2 Feuerkrieger)
kommt vom Holzweg her.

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

**Zwischensequenzen.** Anfang (Titelkarte, vier Zeilen, Blick auf den Jagdtrupp), eine kurze beim
Überqueren des Kamms (Blick auf das Dorf; entfällt, wenn ihr jemand auf 40 m im Nacken sitzt,
dann kommen nur die Zeilen), Ende am Totem (vier Zeilen, zwei Lichtblitze). Alle lassen sich mit
Leertaste, Enter oder Esc überspringen; was sie in der Welt auslösen, geschieht trotzdem. Seit
2026-12-22 sind Wölfin, Jagdtrupp und Totem nah und von der Seite zu sehen.

**Probeläufe.** Ein einfacher Bot (`tests/diag_mission_wolf1.gd`) gewinnt fünf von sieben Läufen
in 5 bis 7,5 Minuten. Er verliert, wenn er die Holzfällerhütte stehen lässt und durchs Tor geht
(zwei Jäger Nachschub) und einmal im Feuer der Tortürme. Von Hand ist die Mission noch nicht
gespielt.

**Offen.** Der Sprung am Ende ist nur Text und Lichtblitz, die Wölfin verschwindet nicht. Die
Leute der Harpie haben kein eigenes Aussehen. Kein Spielstand in der Mission, kein
Kampagnenfortschritt, kein „weiter zur nächsten Mission“.

## I.2 Funkenflug

Spanwelt (neu) · Sabotage · ohne Basis · etwa 12 Minuten

**Ausgangslage.** Sie landet mitten in einer Arbeitswelt der Harpie: Kahlschlag, Holzlager,
Werkstatt, Aufsehertürme, ein Pferch mit Zwangsarbeitern. Aufseher stellen sie am Rand einer
Klippe. In der Not schleudert sie zum ersten Mal einen Feuerball.

**Ziele.** Drei Holzlager und zwei Katapulte niederbrennen (Feuerzauber zünden Holzstapel und
Katapulte an), dann den Sprungstein am anderen Ende der Welt erreichen.

**Nebenziel.** Den Aufseherturm am Pferch niederreißen. Das befreit die Arbeiter, ohne dass sie
es will; sie laufen ihr nach.

**Kniff.** Allein lädt ein Feuerball fast vier Minuten (25 Mana bei 0,11 Mana je Sekunde). Jeder
Befreite ist Bevölkerung und damit Mana: mit 15 Leuten sind es 14 Sekunden. Wer zuerst den Pferch
öffnet, hat für die Lager genug Feuer; wer es lässt, muss schleichen. Die Befreiten kämpfen nicht
(Braves), man muss sie aus dem Feuer der Türme halten.

**Neu:** Feuerball. **Ende:** Die Arbeiter bitten sie, sie mitzunehmen. Sie springt mit allen, die
bei ihr stehen. **Nebenbei gezählt:** wie viele sie mitbringt (Startbevölkerung von I.3).

**Braucht:** Zauber als Ziel (Brandziele zählen), Mitnahme von Einheiten in die nächste Mission.

## I.3 Zweihundert Scheite

Nebeltal (vorhandene Karte „Große Insel“) · Holzrennen, dann Verteidigung · erster Basisbau ·
etwa 18 Minuten

**Ausgangslage.** Ein stilles Waldtal. Die Befreiten erklären ihr, was sie ist, und errichten
den Reinkarnationsplatz (Skript, in der Eröffnung). Am Talausgang steht ein Holzfort der Harpie,
dessen Streifen bald merken, dass sie nicht mehr allein im Tal sind.

**Ziele.** In 12 Minuten 200 Holz in der Holzstation, danach den Ausfall des Forts überstehen.

**Nebenziel.** Keine Hütte verlieren.

**Kniff.** Hütten bringen Leute, Leute bringen Holz und Mana. Kämpfen können nur sie selbst und
ihr Feuerball; Braves wehren sich bloß. Die Streifen kommen in kleinen Gruppen an die
Holzfäller, die Wölfin muss zwischen Wald und Dorf pendeln.

**Neu:** Hütte. Reinkarnationsplatz und eine Holzstation stellt das Skript. **Ende:** Beim
Ausfall fällt ein Bote des Forts in ihre Hände: an der Furt der Nachbarwelt hält die Harpie die
übrigen Gefangenen.

**Braucht:** Ziel „Holzmenge mit Zeitlimit“, Wellen als Missionsteil.

## I.4 Aufstand an der Furt

Furtwacht (vorhandene Karte „Flusstal“) · Angriff · mit Basis · etwa 20 Minuten

**Ausgangslage.** Eine Garnison der Harpie am Nordufer eines Flusses mit drei Furten. Die Wölfin
landet am Südufer mit denen, die sie mitgebracht hat.

**Ziele.** Die Kommandohalle stürmen und das Gefangenenlager öffnen.

**Nebenziel.** Die Werkstatt der Garnison unzerstört lassen (die Gefangenen darin sind Techniker;
sie zählen später).

**Kniff.** Die erste Schlacht mit eigenen Kriegern; die Kaserne bildet bei der Wölfin doppelt so
schnell aus. Drei Furten, zwei davon mit Türmen: wer die dritte findet, fällt der Garnison in den
Rücken.

**Neu:** Kaserne (Krieger). **Ende:** In der Kommandohalle liegt der Plan. Die Harpie lässt auf
einer nahen Welt alte Totems ausgraben und zusammentragen, um die Mondgöttin zu rufen, die ihr
eine Vision geschickt hat.

**Braucht:** Schonziel, Gefangene als herrenlose Einheiten, die überlaufen.

## I.5 Die drei Steine

Steinhain (neu) · Totems einnehmen · mit Basis · etwa 20 Minuten

**Ausgangslage.** Ein Hain mit drei alten Totems, die Arbeitskolonnen der Harpie gerade
ausgraben. Jedes ist von Türmen umstellt. Die Wölfin will wissen, was am Totem von Federhang mit
ihr geschehen ist.

**Ziele.** Alle drei Totems einnehmen: die Wachen schlagen, dann steht die Wölfin 30 Sekunden am
Totem. Jedes durchflutet sie erneut.

**Nebenziel.** Die Kolonnen nicht töten, sondern vertreiben (sie schließen sich nach der Mission
an).

**Kniff.** Türme kosten Krieger, Krieger kosten Zeit, und der Hain ist schnell kahl. Die
Försterei (bei der Wölfin doppelt so schnell) und Baumwachstum halten die Holzversorgung am
Leben. Nach jedem Totem wird sie stärker: der Sprung trägt weiter, sichtbar als wachsender
Balken in der Zielanzeige.

**Neu:** Försterei und Baumwachstum. **Ende:** Am dritten Totem begreift sie den weiten Sprung.
Im selben Augenblick spürt die Harpie, dass jemand an ihren Totems war.

**Braucht:** Totem als Haltepunkt (Schamanin steht dort), Fortschrittsbalken in der Zielanzeige.

## I.6 Der weite Sprung

Kahle Höhe (neu) · Durchhalten · mit Basis · etwa 15 Minuten

**Ausgangslage.** Sie ist noch einmal eine Welt weiter gesprungen, auf eine kahle Höhe mit einem
alten Steinkreis. Die Harpie ist zurück und folgt ihr mit allem, was sie mitnehmen kann. Zum
ersten Mal steht eine feindliche Schamanin mit Zaubern auf der Karte.

**Ziele.** Kraft für den weiten Sprung sammeln und am Steinkreis springen. Die Kraft kommt aus
der lebenden Bevölkerung wie Mana (etwa 2500, also rund zehn Minuten bei 40 Lebenden). Mit
kommt, wer im Umkreis von 15 m um die Wölfin steht.

**Nebenziel.** 30 Anhänger mitnehmen.

**Kniff.** Jeder Verlust verzögert den Sprung, und wer in Türmen oder Hütten sitzt, zählt weiter
als Bevölkerung, steht aber beim Sprung nicht am Kreis. Wachtürme halten die Hänge, doch am Ende
muss alles zum Kreis laufen, während die Wellen noch kommen.

**Neu:** Wachturm. Der weite Sprung ist kein Zauber, sondern der Balken in der Zielanzeige und
der Befehl am Steinkreis. **Ende:** Sie springt, weit, und landet am Rand einer Welt aus Wasser
und Sand: bei der Lamia (Kampagne II).

**Braucht:** Wellen mit feindlicher Schamanin, Sammelbalken, Mitnahme im Umkreis.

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
- **Benannte Orte** für das Skript (`WorldDornwildnis.sites`): den, road, road_south, road_north,
  trail, trail_south, trail_north, camp, pond, village, gate_top, gate_foot, back_top, back_foot,
  totem.
- **Geprüft** (`tests/test_world_dornwildnis.gd`): alle Orte begehbar und auf der Scheibe; der Weg
  vom Bau über jeden Pass bis zum Totem ist durchgehend; mit zugemauerten Pässen ist vom Bau aus
  nichts jenseits des Kamms erreichbar; die Terrasse ist nur über die Rampen zu betreten.
- **Skirmish:** nein. Zwei ungleiche Hälften, ein Bau statt eines Startplatzes.

## Eigene Zutaten, die du bestätigen müsstest

- Namen: Federhang, Dornkamm, Holzweg, Wildwechsel, Funkenflug, Steinhain, Kahle Höhe.
- Die Leute der Harpie können nicht allein reisen; deshalb steht auf jeder Welt ein Posten, den
  sie früher abgesetzt hat. Das folgt aus „nur Schamaninnen reisen“, steht aber nicht in deiner
  Geschichte.
- Unbewaffnete fliehen vor der Wölfin (I.1), siehe oben.
- Totems machen den Sprung stärker (I.1 eine Welt, I.5 drei Totems, danach der weite Sprung).
  Das verbindet deine Totem-Szene mit dem Teleport am Ende.
- In I.2 kommt Feuer aus der Bevölkerung: Befreite sind Mana. Das ist die Spielregel, keine
  Zutat, aber sie macht die Befreiung zum Kern der Mission.
- Sprecher „Erzählerin“ in den Zwischensequenzen.

## Sprachausgabe

Jede Zeile hat eine Kennung (`w1_intro_1` und so weiter, Liste in
`scripts/missions/mission_wolf_1.gd`, Funktion `lines`). Liegt eine Aufnahme unter
`assets/audio/voice/wolf_1/<Kennung>.ogg` (auch `.wav` oder `.mp3`), wird sie gespielt. Sonst
liest die Sprachausgabe des Systems den Text als Platzhalter vor, mit den deutschen Stimmen von
Windows: Katja für die Wölfin, Hedda für die Erzählerin, Stefan für die Leute der Harpie, je
Sprecher in etwas anderer Tonhöhe. Auf diesem Rechner sind alle drei vorhanden. Ohne deutsche
Stimme bleibt es beim Text. Angehört habe ich die Platzhalter nicht.
