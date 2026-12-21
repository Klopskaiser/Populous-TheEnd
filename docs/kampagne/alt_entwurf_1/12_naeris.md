# Kampagne III: Das Wort im Wasser (Naeris, Perlenchor)

Naeris, Lamia und Erste Kantorin des Perlenchors, hat einen einfachen Plan gegen den Krieg: Wenn
alle dasselbe Lied singen, schlägt keiner mehr zu. Die Kampagne handelt deshalb vom Bekehren statt
vom Kämpfen und von Wasser und Gelände. Am Anfang zählt Naeris Seelen wie Perlen und hält Schweigen
für Zustimmung. Der Wendepunkt liegt in Mission 4: Sie erfährt, dass ihr schönster Erfolg
(Ereignis B) einen Berg geweckt hat. Am Ende, in der Nacht der Lossagung, hilft weder Predigt noch
Hypnose; sie gewinnt erst, als sie hinsieht, was die Golemin eigentlich will.

Nebenfiguren:
- **Bruder Tropf**, Vorsänger. Er zählt jede Bekehrung auf einer Perlenschnur und verzählt sich
  gern zu Naeris' Gunsten.
- **Altkantorin Murmel**, Gegenspielerin in Mission 2. Ihre Lehre: „Jedes Becken singt sein
  eigenes Lied.“ Sie behält recht, nur später.
- **Ohm Schlack**, Totemwärter der Glutsippe. Er sagt in Mission 3 den wichtigsten Satz der
  Kampagne, und niemand hört hin.
- **Die Novizin**, eine Genesisgolemin, Leihgabe des Funkenzirkels. Aus ihr wird die Hungrige.

Die Gaben der Lamia tragen die Kampagne: Sie schwimmt als Einzige, Tempel und Feuertempel bilden
doppelt so schnell aus (Prediger in 2 s, Feuerkrieger in 1,5 s), fremde Prediger brauchen an
ihren Leuten anderthalbmal so lang, und ihr Stamm heilt außerhalb des Kampfes mit 8 statt 5 LP
je Sekunde.

## Techtree dieser Kampagne

Der Grundstock (Feuerball, Schwarm, Baumwachstum; Hütte bis Stufe 2, Holzstation, Kaserne,
Förster, Wachturm; Brave, Krieger) ist von Beginn an da, soweit die Zeile nichts anderes sagt.

| Mission | Neu freigeschaltet | Leihgaben | Gesperrt bleibt |
|---|---|---|---|
| 1 Bittgang bei Ebbe | Prediger (als feste Truppe) | – | alle Gebäude (kein Basisbau); Hypnose, Absinken, Ebene |
| 2 Drei Kanzeln | Tempel | – | Hypnose, Absinken, Ebene |
| 3 Geliehene Hände | Hypnose | Feuertempel des Vorpostens, ab der Übergabe | Kaserne (Missionsregel); Absinken, Ebene |
| 4 Die stille Flut | Absinken | Feuertempel, 12 Feuerkrieger; Genesisgolemin „Novizin“ | Ebene |
| 5 Die Hungrige | Ebene | – | Feuertempel (die Glutleute sind fort) |

Damit ist das Sechstel des Perlenchors (Hypnose, Absinken, Ebene, Tempel, Prediger) vollständig
und je einmal verteilt. Eine Landbrücke hat der Perlenchor nie; über Wasser kommt sein Volk nur
auf Stegen, die das Skript hebt, und ab Mission 5 mit der Ebene.

## Mission 1: Bittgang bei Ebbe

- **Typ, Karte, Basisbau, Dauer:** Reise mit fester Truppe, Sammeln und Ankommen; Inselreich;
  nein; 18 Minuten.
- **Briefing:** Einmal im Jahr zieht die Ebbe das Wasser aus dem Tausendbecken, und die alten
  Pilgerstege tauchen auf. Auf den Inseln leben Fischerclans, die noch kein Lied haben. Naeris
  nimmt acht Prediger mit und keine einzige Axt. Wo ein Steg noch unter Wasser liegt, muss die
  Kantorin selbst zum Pegelstein schwimmen. In achtzehn Minuten kommt die Flut zurück.
- **Aufbau:** Start auf der Südinsel: Naeris, 8 Prediger, Reinkarnationsplatz, Schwarm mit
  2 Ladungen. Die Inselclans sind ein einziger Stamm ohne KI. Westinsel: 12 Braves, 4 Krieger
  als Streife, 1 bemannter Wachturm. Nordinsel: 16 Braves, 8 Krieger in zwei Streifen,
  2 Türme. Ostinsel (freiwillig): 20 Braves, 12 Krieger, 3 Türme. Der Steg Süd–West liegt
  frei. Die Stege West–Nord, Nord–Mitte und Süd–Ost hebt das Skript, sobald Naeris den
  zugehörigen Pegelstein auf einer Sandbank erreicht.
- **Ziele:** Bringe 30 lebende Bekehrte auf die Mittelinsel, bevor die Ebbe endet; West und
  Nord bieten zusammen 40. Nebenziele: kein Toter auf beiden Seiten; 45 Gläubige. Niederlage:
  Die Flut kommt vor dem dreißigsten Pilger, oder kein Prediger lebt mehr.
- **Verlauf:** Am ersten Dorf lernt man das Zählen: Jeder Prediger bindet sofort einen Gegner
  (er setzt sich), die Bekehrung dauert 4 bis 9 s. Gegen vier Krieger reichen acht Prediger,
  gegen acht wird es eng. Auf der Nordinsel lockt Naeris deshalb eine Streife ans Ufer und
  schwimmt hinaus; die Prediger nehmen die andere Hälfte. Um die Türme (12 m) wirkt kein
  Zauber, und die Besatzung ist nicht zu bekehren. Ab Minute 15 versinken die Stege in der
  Reihenfolge, in der sie aufgetaucht sind. Auf der Mittelinsel steht Wasser in einem Krater
  von der Form einer Schuhsohle; Tropf erklärt ihn zum Taufbecken.
- **Kniff:** Es gibt nichts zu bauen und fast nichts zu töten. Der Weg entsteht erst, wo die
  Lamia schwimmt, und die Truppe wächst nur durch Bekehrte. Die Heilung der Lamia ersetzt die
  Basis zwischen den Dörfern.
- **Ausgang:** Naeris hält die Insel voller Pilger für den Beweis, dass ihr Weg überall trägt.
  Auf der Mittelinsel entsteht die Pilgerstätte (Mission 4).
- **Technik:** B01, B05, B09, B11, B19, B21, B23, B26. Neu: Zonen-Auslöser, der ein Geländestück
  hebt (`TerrainData.raise_line`), und die Zählung „Bekehrte in der Zielzone“. Zu prüfen ist,
  wie weit Wachen ohne KI einen Köder verfolgen. Risiko niedrig bis mittel.

## Mission 2: Drei Kanzeln

- **Typ, Karte, Basisbau, Dauer:** Wettstreit um Haltepunkte; Seenland; ja (Start mit Lager);
  etwa 20 Minuten.
- **Briefing:** Nicht jeder im Perlenchor will nur ein Lied. Altkantorin Murmel hat Naeris zum
  Sängerstreit gefordert, nach altem Brauch: drei Kanzeln am See, und wer sie besingt, sammelt
  Strophen. Geschlagen wird nicht; jeder Tote kostet den Schuldigen Strophen. Baue einen Tempel
  und sing lauter.
- **Aufbau:** Naeris in der Südwestecke: Reinkarnationsplatz, 3 Hütten, Holzstation, 20 Braves.
  Murmels Kantorei in der Nordostecke: Tempel, 4 Hütten, keine Schamanin, kein Zauber. Kanzeln
  am Nordwestufer, am Südostufer und auf einer Sandbank im See, die das Skript mit zwei
  schmalen Furten hebt.
- **Ziele:** Sammle 600 Strophen vor Murmel. Eine Kanzel gehört der Seite, die im Umkreis von
  8 m mehr Prediger stehen hat (mindestens 3), und bringt 1 Strophe je Sekunde. Jeder Tote auf
  der Gegenseite kostet 20 Strophen. Nebenziel: kein einziger Toter. Niederlage: Murmel erreicht 600, oder der eigene Tempel fällt.
- **Verlauf:** Zuerst der Tempel (15 Holz, also fünf Gänge eines Braves). Nach 3 Minuten
  schickt Murmel den ersten Chor aus 6 Predigern, danach alle 90 s einen, jeder um 2 größer.
  Treffen zwei Chöre aufeinander, bekehren sie sich gegenseitig. Bei 300 Strophen ruft Murmel
  die Zugabe aus und wirft alles auf die Seekanzel. Naeris schwimmt quer über den See und ist
  an jeder Kanzel schneller als ein Chor zu Fuß.
- **Kniff:** Der Sieg hängt an zwei Gaben. Naeris' Tempel liefert einen Prediger in 2 statt
  5 s, und ihre Leute kippen erst nach 6 bis 13,5 s; bei gleicher Kopfzahl gewinnt sie jedes
  Duell. Krieger wären das falsche Werkzeug, weil sie Strophen kosten.
- **Ausgang:** Murmel gibt sich geschlagen: „Lauter gesungen hast du. Zugehört hast du nicht.“
  Naeris hört nur den ersten Satz und zieht mit dem Tempel im Gepäck zu den anderen Stämmen.
- **Technik:** B06, B09, B21, B23, B24, B25, B26. Neu: Wertung über Haltepunkte mit Anzeige;
  Murmels Stamm läuft ohne `AIController` über einen Skript-Treiber nach dem Muster
  `MenuBattle`. Tote sind nur ein Abzug und keine Niederlage, weil Prediger schubsen und ein
  Gegner dabei ins Wasser rollen kann. Risiko mittel.

## Mission 3: Geliehene Hände

- **Typ, Karte, Basisbau, Dauer:** Bekehrung eines Dorfes ohne Zerstörung; Vulkanwelt; ja
  (kleines Lager); etwa 25 Minuten. Ereignis B, Partnermission Brasa 2.
- **Briefing:** Am Rand der Aschenschüssel liegt ein Vorposten der Glutsippe. Seine Leute
  schicken einen nach dem anderen in einen Pfahl, aus dem keiner wiederkommt; Naeris nennt das
  Verschwendung. Sie will das Dorf gewinnen, wie es steht: Kein Haus darf fallen, die Kaserne
  bleibt zu. Neu ist die Hypnose. Sie leiht Hände, die Predigt behält sie.
- **Aufbau:** Naeris am Südwestsee: Reinkarnationsplatz, 3 Hütten, Tempel, Holzstation,
  16 Braves, 6 Prediger, Hypnose mit 2 Ladungen. Der Vorposten im Westen (ein Stamm, KI
  defensiv, ohne Schamanin): 6 Hütten, Feuertempel, Kaserne, 3 Wachtürme mit je 2
  Feuerkriegern, das Totem. Draußen 60 Bewohner: 34 Braves, 14 Feuerkrieger, 12 Krieger. Die
  Totem-Uhr läuft nur für den Vorposten.
- **Ziele:** Bekehre 45 der 60 Bewohner. Bilde nach der Übergabe im Feuertempel 8 Feuerkrieger
  aus. Nebenziele: kein Toter beim Gegner; „Leere Schlange“: bekehre alle, die am Totem
  anstehen. Niederlage: Ein Gebäude des Vorpostens wird zerstört, oder der eigene Tempel fällt.
- **Verlauf:** Schlack ruft vom Tor: „Der Pfahl braucht Leute!“ Naeris: „Der Pfahl bekommt ein
  Lied.“ Feuerkrieger schießen 9 m weit, Prediger wirken auf 5 m. Die
  Hypnose (10 m, Quadrat 4 × 4 m, 30 s) holt einen Posten aus der Reihe, man führt ihn zu den
  Predigern, und deren Bekehrung macht es endgültig. Die Türme bannen Zauber auf 12 m, und
  ihre Besatzung ist gegen beides gefeit; Naeris umschwimmt den Torturm durch den See. Ab
  20 Bekehrten macht der Vorposten alle 2 Minuten einen Ausfall mit 8 Kriegern auf ihren
  Tempel. Bei 30 wechselt der Feuertempel die Seite. Alle 4 Minuten geht ein Brave ins Totem;
  die Wartenden stehen schutzlos davor.
- **Kniff:** Jede Waffe ist hier ein Fehler: Ein Zauber, der ein Haus trifft, kann die Mission
  kosten. Jeder Bekehrte bringt Bevölkerung und Mana mit, also die nächste Hypnose. Die
  leichteste Beute ist die Schlange am Totem, und der Spieler räumt sie selbst ab.
- **Ausgang:** Fest laut Rahmen: Der Vorposten gehört dem Perlenchor, samt Feuertempel. Schlack
  zieht mit den Turmwachen und dem Rest ab. Im Schlussbild steht der Pfahl leer, die Anzeige
  springt auf „Das Totem zürnt“, und Naeris ist singend auf dem Heimweg. Den Ausbruch sieht man
  erst in Brasa 2.
- **Technik:** B06, B07, B09, B21, B23, B24, B26. Neu: Gebäude an einen anderen Stamm übergeben
  (bisher wechseln nur leere Fahrzeuge den Besitzer); der Vorposten muss per
  `set_defeat_exempt` vom Ausscheiden ausgenommen sein, sonst würden seine Gebäude zerstört;
  `unit_converted` braucht den alten Stamm; Totem-Uhr für einen einzelnen Stamm, bis
  Missionsende eingefroren. Aufstellung gemeinsam mit Brasa 2. Risiko mittel.

## Mission 4: Die stille Flut

- **Typ, Karte, Basisbau, Dauer:** Verteidigung durch Gelände mit Zielwechsel; Inselreich; ja
  (die Pilgerstätte steht); 16 Minuten.
- **Briefing:** Die Pilgerstätte auf der Mittelinsel ist fertig, die geliehenen Hände haben
  sogar einen Feuertempel gemauert. Der Funkenzirkel hat zum Dank für einen verliehenen Tempel
  eine Golemin geschickt; Naeris nennt sie die Novizin und predigt ihr jeden Morgen. Nun
  kommen Glutleute über die Stege und wollen ihre Verwandten zurück. Naeris hat das Absinken
  gelernt: Ein Steg, der nicht da ist, muss nicht verteidigt werden.
- **Aufbau:** Mittelinsel: Reinkarnationsplatz, Tempel, Feuertempel, 5 Große Hütten,
  2 Holzstationen, 2 Wachtürme, 40 Braves, 8 Prediger, 12 Feuerkrieger, die Novizin (12 m,
  fällt Holz). Absinken mit 2 Ladungen. Vier Stege führen zu den Außeninseln. Die „Heimholer“
  sind ein Wellenstamm ohne Basis und KI.
- **Ziele:** Halte Tempel und Feuertempel 8 Minuten. Versenke dabei viermal einen Steg, auf dem
  niemand steht. Danach: Bringe Naeris allein zu Ohm Schlack und lass sie 40 s zuhören (kein
  eigener Prediger näher als 15 m). Nebenziel: höchstens 15 tote Heimholer. Niederlage: Tempel
  oder Feuertempel fällt, Schlack stirbt, oder die Insel ist entvölkert.
- **Verlauf:** Alle 60 s kommt eine Welle über zwei der vier Stege (13 Köpfe, je Welle 3 mehr;
  40 % Feuerkrieger, sonst Krieger). Ein Absinken reißt 12 m aus einem Steg, und die Welle muss
  außen herum. Wer auf dem Steg steht, ertrinkt; still ist die Flut nur, wenn man früh
  versenkt. Nach 150 s haben Schlacks Leute die Lücke mit Asche zugeschüttet. In Minute 8
  steht Schlack mit 30 Unbewaffneten am Nordsteg. Während Naeris zuhört, kann sie nicht
  zaubern, und zwei letzte Wellen von Hitzköpfen (je 25) kommen über andere Stege: Die Lücken
  müssen vorher sitzen. Schlack erzählt vom leeren Pfahl und vom Berg.
- **Kniff:** Das Gelände ist die Mauer, und sie hält nur zweieinhalb Minuten. Der Feuertempel
  (dank der Gabe 1,5 s je Feuerkrieger) füllt die Reihen dazwischen. Wer der Novizin predigt
  oder sie hypnotisieren will, erreicht nichts; Naeris hält das für Trotz.
- **Ausgang:** Naeris nimmt die Glutleute als Gäste auf, ohne Predigt, und Tropf darf nicht
  mitzählen. Schlack zieht mit allen Feuerkriegern zu Brasa, die ihr Volk ausfliegen lässt
  (Ereignis C). Die Novizin lässt das Holz fallen und sieht lange zum Spiegelmoor hinüber.
- **Technik:** B01, B03, B07, B08, B11, B17, B21, B23, B24, B26. Neu: Wellen entlang fester
  Stege statt vom Ufer; Wiederherstellen eines Stegs nach Zeit; Wellenstamm auf „friedlich“
  schalten; Ziel „Schamanin allein in der Zone“; Leihgolemin im Spielerstamm (ihr Unterhalt von
  5 % und 2 Mana/s ist bei rund 6 Mana/s spürbar). Risiko mittel.

## Mission 5: Die Hungrige

- **Typ, Karte, Basisbau, Dauer:** Riesin aushungern und Dörfer räumen; Seenland; ja (das
  Heimatdorf steht); etwa 22 Minuten. Ereignis N; Partnermissionen sind die anderen fünf
  Sichten der Nacht.
- **Briefing:** In dieser Nacht geht ein Ruck durch die Scherbe, und die Novizin hört auf zu
  gehorchen. Sie ist nicht böse, sie hat Hunger: auf alles, was aus Hütten kommt, und auf
  jeden Baum. Erschlagen lässt sie sich nicht. Bring die
  Dörfer hinter Wasser und nimm ihr den Wald, bis sie einschläft. Erreicht sie 30 m, watet sie
  durch jedes Becken.
- **Aufbau:** Heimatdorf in der Südwestecke: Tempel, 6 Hütten, Holzstationen, 50 Braves,
  10 Prediger, 8 Krieger. Am Seeufer drei Dörfer mit je 4 besetzten Hütten, 15 Braves und etwa
  40 Bäumen. Vor jedem Dorf liegt 8 m im Wasser eine Fluchtinsel. Die Hungrige (19 m, eigener
  Stamm ohne KI) steht beim ersten Dorf. Absinken und Ebene mit je 3 Ladungen.
- **Ziele:** Lass die Hungrige einschlafen: Ihre Müdigkeit steigt um 1 je Sekunde, in der sie
  seit 15 s nichts gefressen hat, und sinkt um 5 je Brave und 1 je Holz; bei 240 schläft sie.
  Nebenziele: 40 der 45 Dorfbewohner überleben; sie bleibt unter 25 m. Niederlage: Sie erreicht
  30 m, oder das Heimatdorf ist entvölkert.
- **Verlauf:** Nach 2 Minuten reißt die Leine. Die Hungrige geht stets zum nächsten Futter:
  eine besetzte Hütte im Umkreis von 40 m (jeder Brave, der dort nachwächst, läuft zu ihr)
  oder das nächste Waldstück (sie fällt, wartet 30 s und frisst 15 Holz je Sekunde bei 1 %
  Wachstum je Sekunde). Drei Stufen, also 70 Braves, bringen sie auf 29,5 m; allein mit Holz
  wären es rund 690, etwa 115 große Bäume. Zwei Ebenen legen einen Steg zur Fluchtinsel, das
  Dorf geht hinüber, ein Absinken nimmt den Steg wieder weg. Braves fällen den Uferwald vor
  ihr (3 Holz je Gang, 25 je Holzstation). Naeris versucht ein letztes Mal die Hypnose; in der
  Nähe der Riesin versagt jeder Zauber. Murmel kommt mit einem Kessel Suppe und der Bemerkung,
  Hunger sei auch ein Lied.
- **Kniff:** Die Gegnerin lässt sich weder töten noch bekehren; gemessen wird, was sie nicht
  bekommt. Die neue Ebene baut Land, das Absinken nimmt es, und das Wasser, in dem nur Naeris
  schwimmt, ist der einzige Zaun.
- **Ausgang:** Fest laut Rahmen: Die Hungrige schläft am Ufer ein, die Schuhe im Wasser. Naeris
  setzt sich daneben und singt nicht. Am Morgen landet eine kleine geflügelte Gestalt auf dem
  Tempeldach (Tülla 4). Im Finale bindet Naeris die Hungrige mit derselben Methode.
- **Technik:** B08, B14, B15, B17, B21, B23, B24, B26. Neu und der größte Posten der Kampagne:
  Futtersuche und Müdigkeit der Boss-Golemin; Braves aus Hütten eines fremden Stamms im Umkreis
  (heute zählen nur Hütten des eigenen Stamms); Schlaf als Sitzen per Skript; Unverwundbarkeit
  und ein Zauberbann um sie nach dem Muster des Wachturms, damit man sie nicht per Absinken
  ertränkt (unter 30 m ertrinken Goleminnen). Hütten räumen geht heute nur über den
  Wachstumsregler des ganzen Stamms; ein Befehl je Hütte wäre neu und klein. Dass die Ebene vom
  Ufer aus Land ins Wasser setzt, ist nur aus dem Code gelesen. Risiko mittel bis hoch.

## Offene Fragen

1. Der Rahmen sagt, Naeris „hypnotisiert sie trotzdem“. Goleminnen sind gegen Hypnose und
   Bekehrung immun; hier scheitert der Versuch sichtbar. Soll der Satz im Rahmen angepasst
   werden?
2. Die Hungrige ist hier eine Leihgabe des Funkenzirkels. Sennas „Leihware“ nennt bisher nur
   Dornrudel und Windnieter. Passt das, oder soll die Hungrige eine Fremde sein?
3. Mission 5 braucht eine neue Fütterungsregel. Die Alternative ohne sie: Die Uferdörfer
   gehören technisch zum Stamm der Hungrigen und müssen bekehrt werden.
4. Tote sind überall nur Abzug oder Nebenziel. Soll „kein einziger Toter“ irgendwo eine harte
   Bedingung sein?
5. Der Perlenchor baut Stege mit der Ebene statt mit der Landbrücke. Ist das als sein
   Markenzeichen gewollt?
