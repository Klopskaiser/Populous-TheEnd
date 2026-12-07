# Populous — The End: Spielmechaniken

> **Werte-Quelle:** `scripts/core/balance.gd` (zentrale Balance-Datei) — bei
> Balance-Änderungen dieses Dokument mitziehen. Ergänzende Quellen:
> `scripts/units/unit.gd` (Zustände, Nahkampf), `scripts/buildings/building.gd`
> (Zerstörungsstufen).
>
> **Referenz-Einheiten:** 1 Brave-Leben = **60 HP**. Zeiten in Sekunden,
> Reichweiten/Distanzen in Metern (1 Zelle = 1 m), Schaden in HP.

---

## 1. Wirtschaft & Stamm

### Holz
**Holz ist die einzige physische Ressource.** Es stammt von wilden (oder vom
Förster gepflanzten) Bäumen und wird für Bau, Reparatur und Katapulte benötigt.
Holz wird nicht abstrakt abgebucht, sondern **physisch geliefert**: Braves
fällen Bäume bzw. holen Holzstapel ab und tragen das Holz zur Baustelle
(Tragekapazität: 3 Holz je Brave).

- **Baumwachstum:** 5 Wachstumsstufen (0–4), im Mittel **75 s** pro Stufe
  (real ±50 % gestreut).
- **Holzertrag je Stufe:** 0 / 1 / 2 / 3 / 4 Holz (Stufe 0–4) — ausgewachsene
  Bäume lohnen sich am meisten.
- **Vermehrung:** alle 5 s werden **12 % aller Bäume** (mindestens min(12, Bestand),
  `TREE_REPRO_SAMPLE_SHARE`, seit 2026-12-06; vorher fest 12 auf der ganzen Karte) als
  Elternbaum gezogen. Chance je Ziehung `0,004 × n^1,5` (n = Nachbarn im 17×17-Feld),
  höchstens 20 %, dann × Baumartfaktor und × Faktor des Zaubers Baumwachstum. Über der
  Dichtegrenze (6, Bambus 18) gibt es keinen Spross.

### Mana
Mana lädt **passiv** und skaliert allein mit der eigenen Bevölkerung — seit
Phase 10k **gedämpft**, damit große Stämme nicht beliebig viel Magie bekommen:

> **Mana/s = 0,11 × P(n)**, mit
> **P(n) = n** für n ≤ 100 und
> **P(n) = 100 × (1 + ln(1 + (n − 100)/10000) / ln(1,04))** darüber

Bis 100 Anhängern zählt also jeder Kopf voll, danach nur noch **~25 %**. Die
Kurve trifft die Balancing-Vorgaben exakt: **500 Anhänger = 2,00×**, **1000
Anhänger = 3,20×** der Produktion von 100. Die Schamanin zählt mit; Braves, die
in einer Hütte versteckt arbeiten, zählen **nicht**. **Beten gibt es nicht
mehr** — es war die einzige Möglichkeit, die Kurve zu umgehen.

Vom Einkommen geht **zuerst der Unterhalt** ab, erst der Rest lädt Zauber
(`Tribe.charging_income()`):

| Unterhalt | Rate |
|---|---|
| **Förster** je Arbeiter | 0,6 Mana/s (voll besetzt 2,4) |
| **Trainingsgebäude**, das **aktiv** ausbildet | 0,6 Mana/s |

Wer in der Warteschlange steht, kostet nichts; **Fahrzeugbau und
Hüttenbevölkerung kosten überhaupt kein Mana**. **Kein Mana-Banking:**
Einkommen ohne Abnehmer (alles voll oder abgeschaltet) verfällt.

### Bevölkerung & Limits
- **Hardcap: 1000 Einheiten pro Stamm** (zusätzlich zum Bevölkerungslimit der
  Hütten). Der Cap zählt **alles** — Armee, Schamanin, Fahrzeuge, Besatzung —,
  als reine Zivilbevölkerung sind also ~700 erreichbar.
- **Hütten-Ausbaustufen** (Phase 10f): Bevölkerungsplätze **10 / 18 / 26 / 34 /
  45**, Arbeiterplätze **2 / 3 / 4 / 5 / 6**.
- **Hütten-Besatzung:** Eine Hütte produziert nur **mit Besatzung** (Braves, im
  Gebäude versteckt; sie zählen zur Bevölkerung, erzeugen aber **kein** Mana).
  Die Rate ist **linear in der Besatzung** — 30 s je Brave, also 15 s auf
  Stufe 0 und 5 s im Wohnpalast; leere Hütte = keine Produktion.
- **Wachstumsregler** (pro Stamm, UI bei Bevölkerung/Mana): **Kein** (leert
  alle Hütten), **Minimal** (1 Besatzung je Hütte), **Maximum** (füllt bis zur
  Stufen-Kapazität). Automatisch eingezogen werden nur **nahe, untätige** Braves.

---

## 2. Einheiten

| Einheit | HP | Tempo | Kampfwerte | Besonderheiten |
|---|---|---|---|---|
| **Brave** | 60 | 4,0 m/s | Nahkampf ×1,0 | Arbeiter: baut, sammelt Holz, betet, bemannt Hütten/Förster/Werkstatt. Wehrt sich nur, greift nicht selbst an (Idle-Aggro nur 3 m „Dorfwache"). |
| **Techniker** | 60 | 4,0 m/s | Nahkampf ×1,0; 50 % Tritt / 50 % Schlag, kein Schubser | Arbeiter: baut und repariert wie ein Brave, **fällt aber keine Bäume** und bemannt keine Hütten. Bemannt er ein Fahrzeug: **+33 % Tempo** (einmalig), Katapult **+33 % Feuerrate** (+10 % je weiterem), Feuerramme **+10 % je weiterem** und Feuer-/Panik-/Bekehrungsresistenz für die Techniker an Bord, Luftschiff Hüllenreparatur (1 Treffer je 30 s) und ab dem zweiten Techniker **Stärke** für alle Insassen. |
| **Krieger** | 120 | 4,0 m/s | Nahkampf ×3,0 | Stärkster Nahkämpfer; schubst fast nie (4 % statt 15 %), schlägt lieber zu. Aggro-Radius 8 m. |
| **Feuerkrieger** | 60 | 4,0 m/s | Feuerball: 10 HP (Einheiten) / 5 HP (Gebäude), Reichweite 9 m, alle 1,5 s, dazu **Flächenschaden 3 HP (30 %) im Umkreis 1,3 m** | Fernkämpfer; großer Aggro-Radius (13 m). Kann Wachtürme bemannen (+3 m Reichweite). Der Flächenschaden trifft **nur Feinde** und schleudert Umstehende nicht (Phase 10i); Fahrzeuge sind ausgenommen, sie haben eigene Schadensmodelle. Der Radius folgt der Einheitengeometrie — 1,2 m fasst genau ein 6er-Pack (max. 1,10 m breit) bzw. eine Nahkampfgruppe (0,9-m-Ring), die Nachbargruppe (2,2 m Abstand) bleibt außen. Gemessen **flach in XZ**: ein senkrechter Zylinder, ein Bodeneinschlag trifft also auch Fliegende darüber. **Die Wirkung skaliert mit der Dichte** — im 200er-Klumpen nimmt fast jeder Ball ~3 Umstehende mit, bei 20 gegen 20 meist keinen: Feuerkrieger sind bewusst eine Masseneinheit. |
| **Prediger** | 85 | 4,0 m/s | konvertiert statt zu kämpfen | **Bekehrt** Feinde (Reichweite 5 m, Dauer zufällig 4–9 s). Mehrere Prediger verteilen sich auf verschiedene Ziele; Einheiten **in Bekehrung sind kein gültiges Ziel** für Nah-/Fernkampf (Katapult ausgenommen). **Eine kämpfende feindliche Schamanin im Umkreis von 6 m unterbricht die Predigt** (Phase 10i): laufende Bekehrungen brechen ab und verlieren ihren Fortschritt, neue beginnen nicht — und das gilt für **alle** Prediger in ihrem Radius, nicht nur den, den sie angreift. „Kämpfend" heißt: sie schlägt zu oder wird im Nahkampf angegriffen; bloßes Herumstehen stört nicht. |
| **Schamanin** | 240 (4× Brave) | 4,0 m/s | Nahkampf ×2,0; einzige Zauberwirkerin (Wind-up 0,5 s) | Genau eine pro Stamm. Stirbt sie, **respawnt** sie nach **20 s** am Reinkarnationsplatz; der Stamm des Tötenden erhält einmalig **15 %** seiner Ladungskapazität als Manaboost. |
| **Katapult** | — (nicht direkt angreifbar) | 2,0 m/s | Schuss: Reichweite 3–16 m, Aggro 22 m; Einschlag 30 HP im 3,5-m-Radius (**Friendly Fire!**); Gebäude +1 Zerstörungsstufe; Raider im eigenen Gebäude: 30 HP + Rauswurf | Fahrzeug mit Crew (bis 6): Schuss-Cooldown 6 s bei 2 Crew → 2,5 s bei voller Crew. Dreht wie die Feuerramme mit 2 rad/s und schießt erst ausgerichtet; gegen laufende Einheiten **Vorhalt** (Zielgeschwindigkeit × Flugzeit, Stein fliegt fest 12 m/s — Techniker ändern nur die Nachladezeit). Bekämpft wird die **Crew**, nicht das Fahrzeug; ein unbemanntes Katapult kann jeder Stamm übernehmen. |

---

## 3. Einheiten-Zustände (State-Machine)

Enum `Unit.State` in `scripts/units/unit.gd`:

| Zustand | Bedeutung |
|---|---|
| `IDLE` | Untätig; Kampfeinheiten greifen Feinde im Aggro-Radius selbstständig an. |
| `MOVE` | Läuft einen NavGrid-Pfad ab (auch Wegpunkt-Routen/Patrouillen und Attack-Move). |
| `GATHER` | Brave fällt einen Baum bzw. holt Holz (loses Hacken per Rechtsklick auf Baum). |
| `PRAY` | Brave betet am Reinkarnationsplatz (Mana-Bonus für den Stamm). |
| `BUILD` | Brave arbeitet an einer Baustelle/Reparatur (mit Sub-Tasks, s. u.). |
| `ATTACK` | Kämpft im Nahkampf/Fernkampf gegen ein Einheitenziel. |
| `TRAIN` | In einem Trainingsgebäude; kommt als Kampfeinheit wieder heraus. |
| `PANIC` | Flieht kopflos vor der Panikquelle; nicht steuerbar (Details §6 Statuseffekte). |
| `CAST` | Schamanin wirkt einen Zauber: 0,5 s Wind-up (sie spricht die Zauberformel), dann Release. Schwere Zauber treten **nach** dem Release ein (§7). |
| `THROWN` | Durch die Luft geschleudert (Feuerball, Tornado) — Wurfparabel bis zur Landung. |
| `DEAD` | Tot; Leiche liegt 6 s und versinkt dann im Boden (1 s Animation). |
| `SIT` | Von einem feindlichen Prediger fixiert (Bekehrung läuft). |
| `ROLL` | Rollt/purzelt bis zum Ausrollen; nicht steuerbar, Rollschaden über Zeit (Details §6 Statuseffekte). |
| `FORESTER` | Beim Förster einquartiert bzw. kurz draußen einen Setzling pflanzend. |
| `CREW` | Bemannt ein Katapult (läuft an dessen Seitenslot mit, wehrt sich bei Angriff). |
| `RAID` | Nahkampf-Abreißer **im Inneren** eines feindlichen Gebäudes; steigt lebend aus, wenn es einstürzt. |
| `GARRISON` | Auf dem Weg in einen / stationiert in einem eigenen Wachturm (geschützte Reserve). |

**Brave-Sub-Tasks** (`Brave.Task`): `FLATTEN` (Fundamentzelle einebnen), `CHOP`
(Baum fällen), `PICKUP` (Holzstapel holen), `DELIVER` (Holz zur Baustelle
tragen), `CONSTRUCT` (bauen), `REPAIR` (reparieren), `PRODUCE` (Werkstatt).
Der Förster-Job hat eigene Phasen (einziehen → Pflanzstelle → knien → zurück).

---

## 4. Gebäude

Der Eingang liegt stets auf der Südseite; beim Platzieren kann gedreht werden
(Taste R). Baukosten werden als Holz physisch angeliefert.

> **HP-Spalte auf Stand 2026-09-08** (+50 % gegenüber der Vorversion). Die
> übrigen Zahlen dieser Tabelle sind teils älter als der Code — maßgeblich ist
> immer `scripts/core/balance.gd`.

| Gebäude | Footprint | Holz | HP | Funktion |
|---|---|---|---|---|
| **Hütte** | 4×4 | 12 | 450 | +40 Bevölkerungsplatz; spawnt Braves (10 s bei voller Besatzung von 4; leer = nichts). |
| **Kaserne** | 5×5 | 10 | 600 | Bildet Braves in **3 s** zu **Kriegern** aus. |
| **Tempel** | 6×6 | 15 | 660 | Bildet Braves in **5 s** zu **Predigern** aus. |
| **Ausbildungshalle** | 4×4 | 10 | 450 | Bildet Braves in **10 s** zu **Technikern** aus. |
| **Feuertempel** | 8×8 | 20 | 900 | Bildet Braves in **4 s** zu **Feuerkriegern** aus. |
| **Förster** | 5×2 | 18 | 375 | Bis 4 Arbeiter pflanzen Setzlinge (60 Arbeiter-Sekunden je Baum → 4 Arbeiter = alle 15 s einer). **Unterhalt: 1,5 Mana/s je aktivem Arbeiter** — reicht das Mana nicht, pausieren Arbeiter. |
| **Werkstatt** | 8×4 | 15 | 525 | Baut **Katapulte**: 60 Arbeiter-Sekunden (3 Arbeiter → 20 s) + 5 Holz je Stück. |
| **Wachturm** | 2×2 | 4 | 300 | 2 Plätze für Kampfeinheiten/Schamanin (keine Braves); stationierte Fernkämpfer/Prediger erhalten **+3 m Reichweite**. Klein: max. 5 gleichzeitige Abreißer statt 15. **Zauberbann:** bemannt (egal mit wem) kann keine gegnerische Schamanin in **12 m** um den Turm zaubern (Zielpunkt bzw. Mittelpunkt bei Flächenzaubern; `WATCHTOWER_SPELL_WARD_RADIUS` = 9 + 3). |
| **Holzstation** | 1×1 | 1 | 180 | Lager für **25 Holz** (5 Stapel à 5, der fünfte in der Mitte; bis 2026-12-06 20 Holz). Untätige Braves tragen das Holz eines Genesisgolems in 24 m Reichweite hinein (bis 4 je Station), aber erst nach Baustellen, Ausbauten und Werkstätten in seiner Nähe. |
| **Reinkarnationsplatz** | 3×3 | — | 750 | Respawn-Ort der Schamanin; Braves beten hier (Mana-Bonus). Kann **nicht von Einheiten gestürmt** werden (nur Beschuss/Zauber). Erscheint die Schamanin, wird der Kreis auf mindestens 1 m über das Meer gehoben und der Umkreis von 7 m auf seine Höhe eingeebnet (Böschung 1 m je Meter, andere Gebäude bleiben). |

**Ausbildung:** Brave per Rechtsklick ins Trainingsgebäude schicken → nach der
Trainingszeit kommt die Kampfeinheit heraus und läuft zum **Rally Point**.
Rally Points sind für alle Gebäude per Rechtsklick setzbar (bei Selektion
mehrerer Gebäude für alle gleichzeitig).

---

## 5. Gebäudeschaden & Zerstörungsstufen

Gebäude haben **4 Zerstörungsstufen** (`Building.destruction_stage()`), je
**30 % Schadensanteil** eine Stufe:

| Stufe | Schaden | Zustand |
|---|---|---|
| 0 | < 30 % | Intakt, voll nutzbar. |
| 1–3 | ≥ 30 / 60 / 90 % | **Nicht nutzbar** (keinerlei Produktion), per Rechtsklick durch Arbeiter **reparierbar**. Visuell brechen zunehmend Stücke aus dem Modell. |
| 4 | 100 % | Zerstört: das Gebäude **versinkt im Boden**, der Bauplatz ist wieder frei betret- und bebaubar. |

- **Reparaturkosten:** Holz proportional zum reparierten Schaden —
  `floor(Schadensanteil × Holzkosten)` (z. B. 90 % Schaden an der Hütte →
  10 Holz).
- **Stufen-Treffer:** Blitz +2 Stufen, Erdbeben +2, Katapultkugel +1, Tornado
  +1 alle 2 s, Lavakontakt +1 je 5 volle Kontaktsekunden. **Baustellen sind
  fragil:** jeder Stufen-Treffer zerstört sie sofort.
- **Sturmangriff (Raid):** Nahkämpfer dringen ins Gebäude ein und reißen es von
  innen ab — **6 HP/s je Raider**, max. **15** gleichzeitig (Wachturm: 5).
  Katapultbeschuss auf das **eigene** geraidete Gebäude wirft Raider lebend
  hinaus (30 HP Schaden je Treffer, kostet das eigene Gebäude 1 Stufe).
- **Insassen bei Beschuss:** Schaltet **Fernkampf** (Feuerkrieger, Katapult)
  ein besetztes Gebäude aus, werden die Insassen hinausgeworfen und rollen vom
  Gebäude weg — mit **1 Brave-Leben (60 HP) Schaden**, plus dem üblichen
  Rollschaden. Braves und Feuerkrieger (60 HP) sterben daran beim Ausrollen
  (aufgeschobener Roll-Tod, §6); zähere Einheiten wie Krieger, Prediger oder
  die Schamanin **können den Rauswurf verletzt überleben**. **Zauber und
  Nahkampf-Sturm** werfen die Insassen dagegen unverletzt hinaus.

---

## 6. Schadenssystem

**Es gibt keine Rüstung und keine Schadensmultiplikatoren am Ziel** — jeder
Schaden wird flach von den HP abgezogen. Variation entsteht auf Angreiferseite:

- **Nahkampf:** Jeder Schlag ist zufällig einer von drei Typen —
  **Punch 6 HP** (65 %), **Kick 8 HP** (20 %), **Schubser 3 HP** (15 %; wirft
  das Ziel kurz ins Rollen). Der Basiswert wird mit der `melee_strength` der
  Einheit multipliziert: Brave ×1, Schamanin ×2, Krieger ×3 (Krieger schubsen
  nur zu 4 %). Angriffs-Cooldown: **0,8 s** zwischen zwei Schlägen.
- **Kampfgruppen:** Maximal **3 Nahkampf-Angreifer** gleichzeitig pro Ziel;
  weitere warten in zweiter Reihe und rücken nach.
- **Regeneration:** **8 s** nach dem letzten Kampfkontakt heilen Einheiten mit
  **2 HP/s** selbst.
- **Klippensturz:** Wer über eine Kante (≥ 1,6 m Höhendifferenz) gestoßen wird
  oder rollt, stürzt: **6 HP je Meter Fallhöhe**, gedeckelt auf 30 HP
  (½ Brave-Leben), danach Rollen (Dauer wächst mit der Fallhöhe, max. 3 s).
  Sturz **ins Wasser = Sofort-Tod**.

### Statuseffekte

Alle vier Effekte machen die Einheit **unsteuerbar** (sie nimmt keine Befehle
an, bis der Effekt endet). Panik und Rollen brechen den laufenden Kampf ab und
**löschen die Wegpunkt-Route** — die Einheit steht danach untätig (`IDLE`) da
und braucht neue Befehle. Auch eine laufende Bekehrung durch einen Prediger
wird zurückgesetzt. Angreifbar bleibt die Einheit währenddessen normal.

**Panik** — Auslöser: Insektenschwarm (6 s) und Brand (für die Brenndauer).
- Die Einheit flieht in kurzen, zufällig wechselnden Richtungshüpfern **von der
  Panikquelle weg** (kopfloses Rennen, keine Wegfindung); sie kämpft nicht und
  wehrt sich nicht.
- Erneute Panik **verlängert** den Timer (kein Stapeln).
- Die **Schamanin ist immun** — sie brennt z. B. stehend weiter und bleibt
  steuerbar. Geschleuderte/rollende Einheiten beenden erst ihren Sturz/Roller,
  Panik greift dann nicht mehr rückwirkend.

**Rollen** — Auslöser: Schubser im Nahkampf (25 % Umwerf-Chance), Landung nach
Feuerball-/Tornado-Schleudern, Blitz (angrenzende Einheiten), Klippensturz,
sowie von selbst beim Hinablaufen sehr steiler Hänge (Stolpern).
- Rollt mit **5,5 m/s** (Hangneigung addiert Tempo) und folgt an Hängen der
  Falllinie, bis der Boden flach genug ist; Wurf-Landungen rollen mit ihrem
  Schwung weiter, der über Reibung abklingt. Auf flachem Boden endet ein
  Mini-Roller nach ~0,35 s.
- **Rollschaden: 5 HP/s.** Tödlicher Schaden wird bis zum Ende des Rollers
  **aufgeschoben** — die Einheit stirbt erst beim Ausrollen, nicht mittendrin.
- Rollen **ins Wasser = Sofort-Tod**; Gebäude stoppen den Roller; rollt die
  Einheit über eine Klippenkante, geht der Roller in einen **Sturz** über
  (Fallschaden, §oben). Harte Sicherheitsgrenze: 30 s, danach endet jeder
  Roller.
- Sonderfall **Stolpern** (steiler Hang, ohne Kampfeinwirkung): harmlos — die
  Einheit nimmt ihre vorherige Tätigkeit danach wieder auf (ein Brave lässt
  getragenes Holz fallen und hebt es wieder auf). Ein Treffer während des
  Stolperns macht daraus einen normalen Kampf-Roller inkl. Befehlsverlust.

**Schleudern (`THROWN`)** — Auslöser: Feuerball-Rückstoß, Tornado.
- Wurfparabel durch die Luft, bei der Landung Fallschaden (je nach Höhe),
  danach Schwung-Roller. Landung **im Wasser = Sofort-Tod**.

**Brand** — Auslöser für Einheiten: **nur Lavakontakt** (Vulkan, Lavaströme).
- Erstkontakt mit Lava kostet sofort **20 HP**, dann brennt die Einheit:
  **80 HP über 4 s** (für Braves und Feuerkrieger immer noch tödlich, wenn
  nichts dazwischenkommt). Erneuter Lavakontakt frischt den Brand auf,
  stapelt aber nicht.
- Brand **löst Panik aus** (für die Brenndauer): die Einheit rennt brennend
  umher. Die panik-immune Schamanin brennt stehend und bleibt steuerbar.
- **Feuerregen** zündet Einheiten seit Phase 10k **doch** an (er ist die
  Verbotszone, §7); der einzelne **Feuerball nicht**. Feuerzauber setzen
  außerdem **Bäume, Holzstapel und Katapulte** in Brand (das hölzerne Fahrzeug
  brennt ab und versinkt; die Crew erleidet nur den normalen Flächenschaden).

**Hypnose** (Phase 10k) ist kein Effekt dieser Art: die Einheit ist **normal
steuerbar** — nur eben vom Hypnotiseur (§7). Sie trägt dafür ein eigenes
**Zeichen über dem Kopf** (`StatusFxRenderer.FX_HYPNOTIZED`, wie Panik-, Brand-
und Verletzungs-Glyphen ohne Schattenwurf).

---

## 7. Zauber & Magiesystem

**Ladungssystem:** Mana wird automatisch in Zauber-Ladungen umgewandelt (je
Zauber `charge_cost` Mana pro Ladung, gespeichert bis `max_charges`). Casts
verbrauchen Ladungen; es gibt **keinen separaten Cooldown**. Nur die Schamanin
zaubert.

**Alle aktiven Zauber laden gleichzeitig** und teilen sich das Einkommen
(§1) zu **gleichen Teilen**. Weil die Ladungen unterschiedlich viel kosten,
ergeben sich die Ladezeiten von selbst — billige Zauber sind schneller wieder
da. **Per Rechtsklick abschaltbar:** ein abgeschalteter Zauber lädt nicht mehr
(sein Anteil geht an die übrigen), behält aber seine Ladungen und seinen
angefangenen Balken. Ein **voller** Zauber lädt ebenfalls nicht. Da die
schweren Zauber seit Phase 10k ein Vielfaches kosten, ist dieser Schalter die
**Hauptmechanik** des Magiesystems: 12 Zauber gleichzeitig zu laden heißt, dass
keiner davon rechtzeitig fertig wird. Die KI schaltet ebenfalls ab.

**Ladeanzeige** (nach dem Originalspiel): **blau** der echte Fortschritt der
nächsten Ladung, dahinter ein **gelber**, schneller durchlaufender Balken, der
nur den offenen Teil füllt — seine Umlaufzeit zeigt die **Rate**, sodass man
ohne Zahlen abschätzen kann, wie lange es noch dauert.

**Zauberzeit:** Das Wind-up ist **0,5 s** (`Balance.SHAMAN_CAST_TIME`), in dem
die Schamanin die **Zauberformel** spricht (Sound `spell_voice_<id>`); die
**Ladung ist damit verbraucht** und die Schamanin danach in jedem Fall wieder
frei. Der Effekt tritt je Zauber **verzögert** ein (`Spell.effect_delay`):

| Verzögerung | Zauber | Gesamt |
|---|---|---|
| **sofort** | Feuerball, Blitz, Schwarm, Hypnose, Tornado, Landbrücke, Ebene, Golem beschwören | 0,5 s |
| **+0,5 s** | Feuerregen, Absinken | 1,0 s |
| **+1,0 s** | Vulkan, Erdbeben, Supertornado | 1,5 s |

Den verzögerten Effekt zündet ein kleiner Träger auf der Projektilliste
(`Spell.DelayedEffect`), der auch den Tod der Schamanin überlebt. Der Sound des
Effekts (`spell_<id>`) kommt erst, wenn der Effekt **tatsächlich eintritt**.
Aus einem Wachturm oder vom Luftschiffdeck zaubert sie **ohne** Wind-up.

Die Schamanin läuft für einen Zauber nur bis auf **85 %** der Reichweite heran
(`Shaman.APPROACH_RANGE_FRACTION`) und zielt auf einen Punkt **neben** dem
Ziel: ein Weg *in* eine Gebäudefläche schlägt in A* immer fehl, und sie blieb
sonst vor angehobenen Gebäuden (Vulkan) stehen, statt zu zaubern.

| Taste | Zauber | Mana/Ladung | Max. Ladungen | Reichweite | Effekt |
|---|---|---|---|---|---|
| 1 | **Feuerball** | 30 | 4 | 8 m | Direkttreffer 20 HP (r ≤ 0,8 m), Fläche 10 HP (r ≤ 2,5 m). **Verfolgt** ein Ziel in 2 m um den Zielpunkt (bis 6 m Drift). Getroffene werden zurückgeschleudert und gewirbelt (direkt 4 m, Fläche 2 m Höhe), landen im Rollzustand. |
| 2 | **Blitz** | 200 | 4 | 12 m | Einheit: **240 HP** (4× Brave; Angrenzende rollen kurz). Gebäude: **+2 Zerstörungsstufen**. |
| 3 | **Schwarm** | 100 | 4 | 10 m | Zufällig wandernder Insektenschwarm (10 s, r = 3 m): Gegner geraten in **Panik (6 s)** und erleiden 5 HP/s. Schamanin ist gegen die Panik immun. |
| 4 | **Landbrücke** | 150 | 4 | 9 m | Kein Schaden. Hebt Terrain in breiter Linie (Halbbreite 1,6 m) an: über Wasser auf Küstenniveau, sonst auf Zielpunkt-Niveau; bei Höhendifferenz entsteht eine begehbare Schräge. |
| 5 | **Tornado** | 220 | 3 | 11 m | Windhose (10 s, r = 2,2 m), wandert zufällig; Gebäude **+1 Stufe alle 2 s**. Einheiten werden hochgewirbelt und weggeschleudert (Sturzschaden 30 HP + Rollschaden; ins Wasser = Tod). |
| 6 | **Erdbeben** | 400 | 2 | 11 m | Hebt/senkt Terrain entlang einer zufälligen Verwerfung (r = 7 m); Gebäude **+2 Stufen**, Einheiten 15 HP, Lava in der Spalte. |
| 7 | **Vulkan** | 1600 | 1 | 12 m | Teuerster Zauber: hebt einen Vulkankegel mit **echtem Krater** (r = 7 m, Rand bei 0,55 × R, Kratertiefe 1,5 m), **eine** Lavawelle (8 s), die den Krater zu einem Plateau **auffüllt**; aktive Zone 20 s. |
| 8 | **Feuerregen** | 775 | 2 | 12 m | **Verbotszone** über **20 s**: Bälle in zufälligen Abständen (Ø 0,3 s) auf Zufallspunkte im Gebiet (r = 7,2 m), je 20/10 HP, **kein** Hochwirbeln, dafür **Brand** und **20 HP Gebäudeschaden je Ball**. **Trifft auch eigene Einheiten und Gebäude** (kennt keine Freunde). Wer außen herum zusieht (bis 11,5 m) und **Gegner** ist, gerät in **Panik**. |
| 9 | **Ebene** | 300 | 3 | 10 m | Ebnet das Zielquadrat (9×9 m) exakt ein, harte Kanten. |
| 0 | **Absinken** | 350 | 3 | 10 m | Senkt das Zielgebiet (r = 6 m) um bis zu 3 m ab — nie unter den Meeresboden. |
| 11 | **Supertornado** | 1200 | 1 | 12 m | Doppelt so breite (r = 4,4 m) und 12 m hohe Windhose über 16 s, mit **2 Satelliten**-Tornados im Abstand von 6 m. |
| 12 | **Hypnose** | 210 | 3 | 10 m | Übernimmt für **30 s** alle feindlichen Einheiten im **4×4-m**-Quadrat: sie gehorchen dem Zauberer und tragen ein Zeichen über dem Kopf. **Prediger können sie bekehren** — das gewinnt und ist dauerhaft. Der Stammeswechsel ist der **volle** (Bevölkerung, Manaerzeugung, Selektion wandern mit), wer also die **letzten** Einheiten eines Stammes hypnotisiert, beendet ihn. **Immun:** die Schamanin und Wachturm-Besatzung. Nach Ablauf fällt die Einheit zurück — außer der Ursprungsstamm ist inzwischen ausgeschieden, dann bleibt sie. |
| 13 | **Golem beschwören** | 900 | 2 | 10 m | Beschwört einen **Golem**: eine Riesin mit 3D-Modell (so hoch wie der Wachturm: 5,25 m, Körperbox 1,55 m breit × 1,22 m tief; Stammesfarbe an der Krawattenschleife), **800 LP**, 3,5 m/s, lebt **180 s + 6 s je Kill** und **heilt 10 LP je Kill**; jeder Kill hebt außerdem die **Lebensobergrenze um 5** (höchstens 1000; Heilung endet an der Obergrenze). Auch ein zerstörtes Gebäude zählt als Kill. **Stufen 0–6, nach 5, 6, 7, 7, 8 und 9 Kills je eine (zusammen 42):** je Stufe +20 s Lebenszeit, +3 LP/s Dauerheilung, +5 Schaden, der Körper 20 % größer als davor (aufgezinst: Stufe 6 ist das 2,99-Fache, 14,1 m), die Wirkflächen 10 % (Stufe 6: 1,77-fach), die Reichweite mit den Gliedern (Größe hoch 0,83, der Zuwachs noch einmal 10 % stärker — Stufe 6: 7,9 m, Stufe 7: 11,2 m, bei 100 m: 41,6 m; daran hängen auch die Länge der Tritt-Schneise und der Abstand des Handschlags; der Radius von Handschlag und Trommeln wächst nach Stufe 7 bis auf 12 m bei 100 m), das Tempo mit der Wurzel der Größe (3,5 → 6,05 m/s); auch die Angriffsanimationen werden mit der Größe langsamer, aber höchstens so weit, dass sie die 1,8 s Abklingzeit füllen (Ausholzeit dann 0,96 s beim Handschlag, 0,75 s beim Tritt). Ab Stufe 1 läuft er durch Einheiten hindurch und **trampelt** Feinde unter sich (Schaden = Körperhöhe in Metern / 5, gerundet, mindestens 1 — Stufe 1: 1, Stufe 7: 4, bei 100 m: 20; nur im Laufen, je Opfer höchstens einmal je Sekunde). Auf Stufe 6 keine Lebenszeitbegrenzung mehr, und er schlägt bemannte feindliche Luftschiffe in Reichweite aus der Luft (eigener Schlag nach oben, seit 2026-12-06 erst wenn er dem Schiff bis auf 25° zugewandt ist; je Treffer ein Hüllentreffer, zwei zerstören das Schiff) und verfolgt sie im Umkreis von 25 m, sofern er sie zu Fuß erreichen kann. **Stufe 7 (87 Kills):** Körper +50 % (21 m), Reichweite und Wirkflächen +25 %, Heilung 21/s, kein weiterer Schaden; wo er steht, senkt sich der Boden auf die tiefste Stelle unter ihm. Der Gigant **trampelt auch Gebäude** (eine Zerstörungsstufe alle 2 s je feindlichem Gebäude unter ihm, im Laufen) und **läuft in geraden Linien**: Gebäude, Bäume und normales Gelände halten ihn nicht mehr auf — nur noch Meer, Kartenrand und große Klippen (über 20 % seiner Körperhöhe auf einem Meter Weg). Seine Angriffe und Schritte treffen auch **fremde Bodenfahrzeuge**: Katapult sofort zerstört, Feuerramme nach 3 Treffern. Greift von sich aus an, was im Umkreis von 8 m × Größe steht (Stufe 7: 36 m, höchstens 60 m). Greift alle **1,8 s** an, mit Ausholzeit; Der Angriffstakt wächst langsam mit der Größe (1,8 s, Stufe 7: 2,2 s, bei 100 m: 4 s), und der Körper dreht sich umso träger, je größer er ist (bei 100 m: 70 % der Feuerrammen-Drehrate). Welchen Angriff sie nimmt, entscheidet der erwartete Schaden je Sekunde (was der Angriff jetzt träfe, ohne Überschaden, geteilt durch seine Abklingzeit): Tritt, wenn in der Schneise so viel steht wie im Kreis; ein Bodenangriff, sobald im Kreis mehr Ziele stehen; Trommeln (drei Schläge zu je 14 Schaden, je Stufe +1 je Schlag zusätzlich zu den +5 gesamt — Stufe 6: 90; Abklingzeit 1,8 s) gegen gesunde Ziele — ab Stufe 2 ist es auch gegen ein Einzelziel der stärkste Angriff —, der einfache Handschlag gegen angeschlagene. **Haltung:** Handschlag und Trommeln schlägt sie nur gebückt — schneller (0,35 s Ausholen, Handschlag alle 1,25 s), aber sie kann so weder laufen noch treten; Bücken und Aufstehen kosten je 0,4 s (mit der Größe mehr, höchstens 2 s). Sie wechselt von selbst und frühestens 3 s nach dem letzten Wechsel; zum Laufen steht sie sofort auf. je Aufschlag trifft sie höchstens 5 bis 8 Ziele (nach Stufe, der Tritt eines weniger; Einheiten zuerst, ihr Angriffsziel immer); **Einebnen (ab 30 m):** um jedes Gebäude, auch gegnerische, bleibt eine Schutzzone mit doppelter Breite und Tiefe; nur Gelände bis 4 m über dem Einebnungspunkt wird gesenkt, höhere Klippen bleiben; **Zielpriorität:** wer sie gerade aktiv angreift, zählt doppelt — sein Schaden doppelt in der Angriffswahl, seine Entfernung halb bei Zielwahl und Zieldeckel; die gegnerische Schamanin ist immer das Topziel (im selbst gewählten Kampf wechselt sie zu ihr, sobald sie in Angriffsreichweite steht, Prüfung alle 0,5 s — außer Reichweite im Aggro-Radius bleibt das laufende Ziel; ohne Ziel wird sie im Aggro-Radius zuerst gewählt; befohlene Ziele bleiben); Golems können nicht ineinander stehen; Zielkreis und Sitzflächen der Golemin seit 2026-12-06 ×0,95 (Grundfläche ihres neuen Modells, `GOLEM_FINE_BODY_SCALE`; Dämon und Genesis unverändert), dazu einzeln (`GOLEM_FINE_SIT_AREA`) Handstampfer hinten ×0,9, Arm-Wischer-Reichweite ×0,9, Handschlag seitlich ×1,1 (bei 31,3 m 5,14 / 13,38 / 3,62 m); beim Wachsen streckt er sich 0,5 s und greift solange nicht an: **Handschlag** (Feinde, feindliche Gebäude und Fahrzeuge in seiner Fläche; Kreis **2,6 m** rundherum, **25 Schaden**, je **30 %** Hochwirbeln/Rollen vom Golem weg, Aufschlag nach 0,8 s) oder **Tritt** (sonst; Schneise **1,8 m breit, 4,25 m nach vorn und 2,98 m nach hinten** (das Ausholen), **45 Schaden**, jeder Überlebende fliegt weit davon — vorn in Trittrichtung, hinten nach hinten —, Aufschlag nach 0,5 s). **1 Gebäudestufe** je feindlichem Gebäude in der Wirkfläche. Keine Kampfgruppen, steuerbar wie jede Einheit, immun gegen Bekehrung/Hypnose/Panik/Wurf/Rollen, brennt mit vollem Schaden (15/s), der Blitz trifft ihn doppelt, ein Katapult-Volltreffer macht mit seiner Größe mehr Schaden (bis 80) — erst der ausgewachsene 100-m-Golem ist dagegen gehärtet (Brand 5/s, einfacher Blitz, Katapult höchstens 40). Kein Anhänger (kein Mana, kein Wohnraum). Ausgewählt zeigt die Seitenleiste Stufe, Größe, Leben und Lebenszeit. Kein Platz oder Hardcap → Ladung bleibt. |
| 16 | **Baumwachstum** (2026-12-06) | 187 | 3 | 10 m | Wachstumskreis 8 m Durchmesser für 60 s: Bäume wachsen ×2, Sprosschance ×2; überlappende Kreise multiplizieren sich (×2, ×4, ×8), jeder läuft für sich ab. KI: 1 Ladung Vorrat (Ökonom 2), wirkt ihn ohne Gegner in Reichweite mit der Schamanin daheim auf den besten Kreis im Umkreis von 30 m um die Basis (wachsender Baum 1 Punkt, ausgewachsener ½, mindestens 3). |

**Terrainverformung** (Landbrücke, Erdbeben, Vulkan, Ebene, Absinken) ändert
Heightmap, Kollision und Navigation zur Laufzeit.

---

## 8. Steuerung

Alle Tastenbelegungen sind im Hauptmenü unter **Optionen → Steuerung**
einsehbar und frei umbelegbar (persistent in `user://settings.cfg`). Defaults:

| Eingabe | Funktion |
|---|---|
| **Linksklick / Ziehen** | Einheit wählen / Box-Selektion; Klick auf Boden deselektiert |
| **Doppelklick** auf Einheit | Alle sichtbaren Einheiten desselben Typs wählen |
| **Rechtsklick** | Kontextbefehl: Bewegen, Angreifen (Ziel blinkt rot), Baum hacken, Gebäude betreten/bemannen/reparieren; bei selektiertem Gebäude: Rally Point setzen |
| **Shift + Rechtsklick** | Wegpunkt anhängen (Routen/Patrouillen) |
| **W / A / S / D** | Kamera bewegen |
| **Q / E** | Kamera drehen |
| **Mausrad** | Zoom |
| **F** | Angriffsbewegung scharfstellen (nächster Rechtsklick = Attack-Move) |
| **P** | Patrouille an/aus |
| **G** | Reichweiten anzeigen |
| **H** | Hütte bauen |
| **R** | Gebäude drehen (im Platzierungsmodus) |
| **B** | Alle Hütten wählen |
| **K** | Alle Kasernen wählen |
| **T** | Alle Tempel wählen |
| **J** | Alle Feuertempel wählen |
| **1–9, 0** | Zauber wirken (Reihenfolge wie §7) |
| **Esc** | Abbrechen (Baumodus, Zauber-Ziel, Angriffs-Modus) / Pausemenü |

Die Gebäude-Hotkeys (B/K/T/J) selektieren **kartenweit** alle eigenen, fertigen
Gebäude des Typs; ein Rechtsklick setzt dann den Rally Point für **alle**
gleichzeitig. Nicht umbelegbar sind Maustasten, Esc und die Debug-Tasten
(F1 Stresstest, F2 Zeitraffer).
