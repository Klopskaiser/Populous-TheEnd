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
(Tragekapazität: **2 Holz je Arbeiter**, seit 2026-12-20, vorher 3; `Balance.WORKER_CARRY_CAPACITY`).
Jeder Sammelweg füllt die Ladung, solange Quelle und Bedarf reichen: Baustelle, Ausbau,
Reparatur und Werkstatt genauso wie Flächenauftrag, Einzelbaum, Lager und Nachschub.

**Bretter** (seit 2026-12-20): zweites Baumaterial aus dem Sägewerk (2 Holz → 1 Brett).
Die Sägewerksbesatzung holt Holz von sicheren, erreichbaren Stapeln bis **24 m** um die Gebäudemitte.
Mehrere Sägewerke können dieselbe Holzstation nutzen. Bei Holzmangel prüft die Besatzung jede
Sekunde, ob ein Stapel verfügbar ist.
Bretter liegen gemischt mit Holz in Stapeln (zusammen 5 Stück), brennen und fliegen mit dem
Wirbelsturm, passen gemischt in die Holzstation. Ein Arbeiter trägt **2 Bretter**, nie
Holz und Bretter zugleich. Ein Gebäude kostet entweder Holz oder Bretter
(`Building.builds_with_boards`); Bretter werden nur aus Stapeln geholt (60 m um die Baustelle). Bauzeit je Brett
halb so lang wie je Holz (`BUILD_WORK_PER_BOARD` 1 Arbeitersekunde), der feste Abschluss bleibt.

- **Baumwachstum:** 5 Wachstumsstufen (0–4), im Mittel **75 s** pro Stufe
  (real ±50 % gestreut).
- **Holzertrag je Stufe:** 0 / 1 / 2 / 3 / 4 Holz (Stufe 0–4) — ausgewachsene
  Bäume lohnen sich am meisten.
- **Vermehrung:** alle 5 s werden **12 % aller Bäume** (mindestens min(12, Bestand),
  `TREE_REPRO_SAMPLE_SHARE`, seit 2026-12-06; vorher fest 12 auf der ganzen Karte) als
  Elternbaum gezogen. Chance je Ziehung `0,004 × n^1,5` (n = Nachbarn im 17×17-Feld),
  höchstens 20 %, dann × Baumartfaktor und × Faktor des Zaubers Baumwachstum. Über der
  Dichtegrenze (6, Bambus 18) gibt es keinen Spross.
- **Obergrenze** (seit 2026-12-22, Skirmish-Karten): **1000** Bäume auf kleinen, **4000** auf mittleren, **8000** auf
  riesigen Karten, dort anteilig je 72 × 72 Zellen; Farne Wurzel daraus × 15 (474 / 949 / 1342). Kampagne: 1000.
  Wilde Tiere: eins je zwei Bäume oder Farne, höchstens **500**.
- **Baumarten:** Nadelbaum (Fichte oder Kiefer, nur Optik) überall; Laubbaum (Linde oder Birke, nur Optik) auf Gras Wachstum × 1,5, sonst × 0,75; Bambus nur auf
  Gras, höchstens 2 Holz, Vermehrung × 3; **Palme** (seit 2026-12-11) nur auf Sand, Wachstum
  × 1,5, höchstens 3 Holz. Am Kartenstart sind 75 % der Bäume auf Sand Palmen.
  **Dornbusch** (seit 2026-12-21, Kampagne und seit 2026-12-22 einige Skirmish-Karten): wächst und sprosst
  nicht, 2 Holz, sperrt 3 × 3 Zellen für Wege und Bauplätze, bis Braves ihn roden oder Feuer ihn abbrennt.
  **Magische Dornen** (seit 2026-12-24, nur Kampagne): sperren ebenso, kein Holz, nur die Flamme einer Feuerramme
  schadet ihnen (3 Flammenstöße je Busch); Rechtsklick der Ramme räumt alle Dornen im Umkreis von 5 m.
  **Farn** (seit 2026-12-22): überall außer auf Sand, Wachstum × 2, Vermehrung × 2 (× 1 mit einem anderen Baum
  im Umkreis von 5 Zellen), 1 Holz nur auf der höchsten Stufe; darunter von Fällaufträgen unberührt. Hält
  niemanden auf, Arbeiter räumen ihn vom Bauplatz. Zählt nicht in die Obergrenze der Bäume.

### Mana
Mana lädt **passiv** und skaliert allein mit der eigenen Bevölkerung — seit
Phase 10k **gedämpft**, damit große Stämme nicht beliebig viel Magie bekommen:

> **Mana/s = 0,11 × P(n)**, mit
> **P(n) = n** für n ≤ 100 und
> **P(n) = 100 × (1 + ln(1 + (n − 100)/10000) / ln(1,04))** bis 500 und
> **P(n) = 200 + 0,15 × (n − 500)** darüber (seit 2026-12-29)

Bis 100 Anhängern zählt also jeder Kopf voll, danach nur noch **~25 %**, ab
500 fest **15 %** (`MANA_LATE_CAP`, `MANA_LATE_SHARE`; vorher weiter ~24 %).
**500 Anhänger = 2,00×**, **1000 Anhänger = 2,75×** (vorher 3,20×) der Produktion
von 100. Die Schamanin zählt mit; Braves, die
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
- **Fahrzeuglimits** (Katapult, Feuerramme, Luftschiff, Bolzenwerfer Ausf. A): es zählen nur
  Fahrzeuge **mit Besatzung** (an Bord oder auf dem Weg); unbesetzte zählen seit 2026-12-21
  nicht mehr (`Tribe._crewed`, `CrewedVehicle.has_own_crew`). Panzer haben kein Limit.
- **Angriffsbewegung von Panzern und Luftschiffen** (2026-12-21): Halt bei Reichweite − 1 m
  (`ATTACK_MOVE_RANGE_MARGIN`), solange das Ziel in Reichweite ist; flieht es, wird es 8 s übergangen
  (`ATTACK_MOVE_FLED_IGNORE_TIME`) und die Fahrt geht auf dem Weg weiter.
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
| **Techniker** | 70 | 4,0 m/s | Nahkampf ×1,0; 50 % Tritt / 50 % Schlag, kein Schubser | Arbeiter: baut und repariert wie ein Brave, **fällt aber keine Bäume** und bemannt keine Hütten. Bemannt er ein Fahrzeug: **+33 % Tempo** (einmalig, auf der Feuerramme +5 % je weiterem). Auf Katapult, Feuerramme und Bolzenwerfer sind **die Techniker an Bord** feuer-, panik- und bekehrungsresistent; der erste gibt dort keine Feuerrate (Katapult seit 2026-12-12, vorher +20 %). Je weiterem: Katapult **+15 % Feuerrate**, Feuerramme **+12 %**, Bolzenwerfer **+15 %** und −20 % Nachladezeit; das Katapult schießt mit dem ersten Techniker 1 m weiter. Luftschiff Hüllenreparatur (1 Treffer je 30 s) und ab dem zweiten Techniker **Stärke** für alle Insassen. Knopf „Mit Technikern besetzen“ am eigenen Fahrzeug: Techniker im Umkreis von 15 m tauschen mit der übrigen Besatzung und füllen auf (nicht im Kampf). |
| **Krieger** | 120 | 4,0 m/s | Nahkampf ×2,5 | Stärkster Nahkämpfer; schubst nie, tritt in 35 % der Schläge. Aggro-Radius 8 m (gegen Goleminnen wie bei allen Fußeinheiten und der Feuerramme ab Rand des Zielkreises, seit 2026-12-25). |
| **Hirschkrieger** (Naturhain, aus **2 Braves**; seit 2026-12-29) | 200 | **6,0 m/s** | Nahkampf ×4,0; 65 % Schlag / 35 % Tritt, kein Schubser | 1,5-mal so groß wie die anderen. Größeres Ziel: Angreifer und Schützen erreichen ihn 0,45 m vor der Körpermitte; Flächenzauber messen wie bei allen zur Mitte. **Bekehrungsresistent** (2026-12-29, wie Techniker an Bord): erst 3 s Predigt, dann beginnt die Bekehrung. Aggro wie der Krieger. |
| **Feuerkrieger** | 60 | 4,0 m/s | Feuerball: 10 HP (Einheiten) / 5 HP (Gebäude), Reichweite 9 m, alle 1,4 s, dazu **Flächenschaden 3 HP (30 %) im Umkreis 1,3 m** | Fernkämpfer; großer Aggro-Radius (13 m). Kann Wachtürme bemannen (+3 m Reichweite). Der Flächenschaden trifft **nur Feinde** und schleudert Umstehende nicht (Phase 10i); Fahrzeuge sind ausgenommen, sie haben eigene Schadensmodelle. Der Radius folgt der Einheitengeometrie — 1,2 m fasst genau ein 6er-Pack (max. 1,10 m breit) bzw. eine Nahkampfgruppe (0,9-m-Ring), die Nachbargruppe (2,2 m Abstand) bleibt außen. Gemessen **flach in XZ**: ein senkrechter Zylinder, ein Bodeneinschlag trifft also auch Fliegende darüber. **Die Wirkung skaliert mit der Dichte** — im 200er-Klumpen nimmt fast jeder Ball ~3 Umstehende mit, bei 20 gegen 20 meist keinen: Feuerkrieger sind bewusst eine Masseneinheit. |
| **Prediger** | 90 | 4,0 m/s | bekehrt bevorzugt, wehrt sich im Nahkampf | **Bekehrt bis zu 10 Feinde gleichzeitig** pro Prediger, auch im Turm und auf dem Luftschiff (Reichweite am Boden 5 m, Dauer zufällig 4–9 s). Ohne bekehrbares Ziel greift er an. Am Boden bricht der erste direkte Nahkampftreffer die Predigt ab. Der Prediger wehrt sich und kann währenddessen niemanden bekehren. Reiner Fernkampfschaden unterbricht ihn nicht. Am Boden teilen Prediger neue Ziele möglichst gleichmäßig auf. Bei einem resistenten Gegner bleiben während des Vorlaufs höchstens drei Prediger, davon bekehrt einer. Die beiden anderen bevorzugen freie Ziele und ziehen spätestens weiter, sobald der Gegner sitzt. Einheiten **in Bekehrung sind kein gültiges Ziel** für Nah-/Fernkampf (Katapult ausgenommen). **Eine kämpfende feindliche Schamanin im Umkreis von 6 m unterbricht die Predigt** (Phase 10i): laufende Bekehrungen brechen ab und verlieren ihren Fortschritt, neue beginnen nicht — und das gilt für **alle** Prediger in ihrem Radius, nicht nur den, den sie angreift. „Kämpfend" heißt: sie schlägt zu oder wird im Nahkampf angegriffen; bloßes Herumstehen stört nicht. |
| **Schamanin** | 240 (4× Brave) | 4,0 m/s | Nahkampf ×2,0; einzige Zauberwirkerin (Wind-up 0,5 s) | Genau eine pro Stamm. Stirbt sie, **respawnt** sie nach **20 s** am Reinkarnationsplatz; der Stamm des Tötenden erhält einmalig **10 %** der Manaproduktion einer Minute des getöteten Stammes. Im Skirmish wählbar als Werwölfin, Harpie, Fuchsmagierin, Lamia, Drachenmaid oder Feenkönigin mit eigenen Boni (Tabelle unten). |
| **Katapult** | — (nicht direkt angreifbar) | 2,0 m/s | Schuss: Reichweite 3–16 m, Aggro 22 m, gegen Goleminnen beides ab Rand des Zielkreises (seit 2026-12-25) und +2 m je volle 10 m Höhe; Einschlag 30 HP im 3,5-m-Radius (**Friendly Fire!**, eigene Einheiten seit 2026-12-12 nur 15); Gebäude +1 Zerstörungsstufe; Raider im eigenen Gebäude: 30 HP + Rauswurf | Fahrzeug mit Crew (bis 6): Schuss-Cooldown 6 s bei 2 Crew → 2,5 s bei voller Crew. Dreht wie die Feuerramme mit 2 rad/s und schießt erst ausgerichtet; gegen laufende Einheiten **Vorhalt** (Zielgeschwindigkeit × Flugzeit, Stein fliegt fest 12 m/s — Techniker ändern nur die Nachladezeit). Bekämpft wird die **Crew**, nicht das Fahrzeug; ein unbemanntes Katapult kann jeder Stamm übernehmen. |
| **Bolzenwerfer Ausf. A** (Werft, 5 Holz; bis 2026-12-11 „Armbrust-Flak“, bis 2026-12-21 „Bolzenwerfer“) | — (nicht direkt angreifbar) | 3,5 m/s | Angriff 14 m (Mindestabstand 0,5 m ab der Turmachse, seit 2026-12-12; vorher 1,5 m ab der Wagenmitte), fährt er ein Ziel an, rückt er auf 12 m heran; Aggro 16 m (was er von hier trifft zuerst: Einheit, dann Gebäude; erst dann fährt er einer Einheit bis 16 m nach; abgestellt hält er die Stellung, solange er von dort etwas trifft, seit 2026-12-13), Bolzen fliegt 14 m; 160 Schuss/min (seit 2026-12-12, vorher 150; unabhängig von der Besatzung), Magazin 25 (seit 2026-12-12 abends, davor 20, 30), Nachladen 4 s mit 4 Mann, 6 s mit 3, 8 s mit 2 (auch nach derselben Zeit ohne Schuss); Volltreffer 20 HP (≤ 0,5 m neben der Bahn, seit 2026-12-12 abends, vorher 0,4 m), Streifschaden 10 HP (≤ 0,7 m, vorher 0,6 m; seit 2026-12-12 abends, davor 5 HP, ursprünglich 10 HP / 3 HP bei 0,3 / 0,5 m); durchschlägt bis zu 6 Einheiten oder Bäume (Baum: Volltreffer kostet eine Wachstumsstufe ohne Holz, auf der letzten Stufe gefällt; seit 2026-12-12); Gebäude 5 HP und Panzer 10 HP pro Bolzen (auch Ausf. B und Turmbolzen); **Friendly Fire!** (eigene Einheiten seit 2026-12-12 halber Schaden, aufgerundet: 10 / 5) | Besatzung bis 4 (1 fahren, 2 feuern). Zum Feuern 1 s abstellen (seit 2026-12-12, vorher 0,5 s), zum Fahren 0,5 s aufnehmen (automatisch); Schalter „Verankern“: bleibt abgestellt, bis man ihn ausschaltet, fährt nicht und schießt nur im Schwenkbereich (nur mit eigener Besatzung); abgestellt bleibt der Wagen stehen und nur der Drehturm schwenkt, ±100° mit 5 rad/s; ein Ziel außerhalb: aufnehmen, Wagen drehen (2 rad/s), wieder abstellen (seit 2026-12-12, vorher drehte der ganze Wagen mit 8 rad/s). Vorhalt wie das Katapult. Schwenkfeuer (seit 2026-12-12): der Bolzen fliegt entlang der Armbrust, gefeuert wird, sobald diese Linie das Ziel bis 0,7 m verfehlt, also schon für einen Streifschuss (nah früh im Schwenk, weit genau). Bolzen gleitet 0,9 m über dem Boden, Wände stoppen ihn, in Gebäude fliegt er die halbe Schnittlänge; geschossen wird nur bei freier Linie. Trefferreaktion wie der Feuerkrieger-Feuerball mit Zufall in den Stärken: 20 % keine, 5 % Uppercut, 25 % Umwerfen, 50 % Schubser; rollt das Ziel schon: 20 % keine, 10 % Uppercut, 55 % weiterrollen, 15 % lenken (seit 2026-12-12). Techniker: der erste wie auf der Feuerramme (+33 % Tempo, Resistenzen) und +1 m Reichweite (schießt und Bolzen fliegt 15 m, Heranfahren bleibt 12 m; seit 2026-12-12), jeder weitere −20 % Nachladezeit und +15 % Feuerrate. Auf Befehl gegen ein Fahrzeug schießt er dessen Besatzung ab; Luftschiffe nie. Zerstört (schon beim ersten Feuertreffer) explodiert er sofort wie die Feuerramme: 30 HP + Rückstoß im Feld 3 m breit, 2 m vor / 4 m hinter der Mitte, Gebäude +1 Zerstörungsstufe (**Friendly Fire!**). |
| **Bolzenwerfer Ausf. B** (Dampfmaschinenhalle, 4 Bretter; seit 2026-12-20, bis 2026-12-21 „Bolzenpanzer“) | **500 LP**, 3 Zerstörungsstufen | 3,0 m/s (rückwärts 60 %), Wanne dreht 1,5 rad/s, gerade Wege (Stufe < 2 m), Angriffsbewegung hält bei Reichweite − 1 m | Bolzen wie der Bolzenwerfer, **150 Schuss/min**, Magazin 25, 3 s Nachladen, **13 m**; Drehturm ±100°, fährt und schießt zugleich (hält auch bei der Angriffsbewegung nicht an, schießt auf Feinde und Gebäude am Weg) | Genau **4 Techniker** (kein Techniker-Bonus), nur Techniker, geschützt im Inneren; ohne 4 weder Fahren noch Schießen. Von allen angreifbar, höchstens 4 Nahkämpfer; Feuerkrieger ×0,5, Bolzen 10 HP; Katapultstein, Kanonenkugel, Feuerramme je eine Stufe (⅓ LP). Bei 0 LP Explosion, Besatzung tot. Trampelt Fußvolk mit 8 Schaden/s, Fußvolk geht hindurch; ×2 Schaden gegen Goleminnen. Die eigene Waffe trifft ihn nie (andere eigene Panzer und Katapulte schon). **Selbstheilung** seit 2026-12-21: mit Besatzung an Bord 8 s nach dem letzten Treffer, Schuss oder Überfahren **5 LP/s**; unbesetzt keine. |
| **Dampfpanzer** (Dampfmaschinenhalle, **7 Bretter** (bis 2026-12-21 6); seit 2026-12-20, bis 2026-12-21 „Kanonenpanzer“) | **700 LP**, 3 Zerstörungsstufen | 3,0 m/s | Eisenkugel wie der Katapultstein (ohne Lava), **1 Schuss je 1,9 s**, Magazin 3, 3 s Nachladen, **15 m** (min. 3 m), gegen Goleminnen +1,5 m je volle 10 m Höhe (seit 2026-12-25, ab Rand des Zielkreises); Drehturm ±80°; schießt wie das Katapult auch auf Luftschiffe (Rumpf, Luftschuss) und direkt auf bemannte Fahrzeuge | Wie der Bolzenwerfer Ausf. B. Explodiert zerstört wie die Feuerramme (30 HP + Rückstoß, Gebäude +1 Stufe, Fahrzeuge ein Feuertreffer, **Friendly Fire**), Feld seit 2026-12-21 ab den Rumpfkanten: 2 m vor, 4 m hinter, 1,5 m neben dem Rumpf. |

**Kollisionsabstand der Fahrzeuge** (Mittenabstand, bei dem sich zwei Fahrzeuge berühren; Stand 2026-12-12): Katapult 2,8 m, Feuerramme 2,5 m, Bolzenwerfer 2,0 m, Luftschiff 2,0 m (nur gegen Luftschiffe). Fußeinheiten weichen ab der Hälfte aus.

---

### Schamaninnen im Skirmish (Phase 10n, Stand 2026-12-11)

| Schamanin | Gebaut | Boni |
|---|---|---|
| **Harpie** | ja | Werkstatt, Feuerrammenwerkstatt, Werft, Dampfmaschinenhalle (seit 2026-12-22) ×2 Arbeitstempo; Ausbildungshalle ×2 (Techniker 3,5 s); ab Beginn alle 30 s (0:30, 1:00 …) 2 Holz am Reinkarnationsplatz, solange sie lebt; selbst kein Fallschaden; fliegt über Klippen, wenn der Fußweg fehlt oder ≥ 1,5× so lang ist: läuft bis an die Klippe, fliegt nur darüber (4 m/s entlang der Flugbahn), läuft weiter; nicht über Wasser; im Flug nur Fernkampf und Zauber treffen |
| **Fuchsmagierin** | ja | +1,5 Mana/s, solange sie lebt; Ritualkammer ×2 (0,75 s, 0,9 Mana je Opfer; sonst 1,5 s, 1,8 Mana, seit 2026-12-29); Wiederbelebung 10 s; Golem-Overdrive für ihre Golems (ab 2000 Kills alle 250 Kills +8 %, bis 1 km bei 10250 Kills) |
| **Werwölfin** | ja | 300 Leben, je Kill (Einheit oder Tier) 20 HP Heilung (10 sofort, 10 über 5 s; seit 2026-12-22 statt +3 HP/s), 4,8 m/s (+20 %), Nahkampf ×4,0; Kaserne ×2 (Krieger 1 s); Försterei ×2 |
| **Lamia** | ja | Tempel ×2 (Prediger 2 s), Feuertempel ×2 (Feuerkrieger 1,5 s); alle Leute und sie selbst heilen immer 1 HP/s, auch im Kampf (außerhalb zusammen 6; seit 2026-12-22, ohne Golems und Fahrzeuge); schwimmt selbst (ertrinkt nicht, gerader Weg übers Wasser, im Wasser 0,5 m tiefer gezeichnet) |
| **Drachenmaid** | ja (2026-12-21) | 2,2 m (×1,1); Feueratem statt aller Angriffe = Flammenstoß der Feuerramme mit 4 Leuten (1,1 s, Nachladen 1,4 s, 1–5 m, Kegel 2 → 3 m, 5 Schaden + Brand, Gebäude Lavakontakt, zündet Bäume/Stapel), verschont eigene Leute und Gebäude, nicht gegen Luftziele; Brand höchstens 5 HP/s; Sägewerk ×2; Reparatur von Dampfpanzer und Bolzenwerfer Ausf. B 10 statt 5 HP/s |
| **Feenkönigin** | ja (2026-12-21) | 2,2 m (×1,1); fliegt über Klippen (kein Fallschaden) und schwimmt (ertrinkt nicht, gerader Weg übers Wasser), ohne Einsinken und ohne Fluganimation; Tierzucht ×2; Hüttenausbau 2 statt 4 Holz (4 Arbeiter-s; seit 2026-12-22, vorher 3); Neubauten ohne 4-s-Abschluss |

„×2" heißt doppeltes Tempo (`Balance.SHAMAN_BUILDING_SPEED`); Mana für Ausbildung läuft je Sekunde
weiter, die Einheit kostet dann die Hälfte. Alle anderen Modi haben die klassische Schamanin ohne Boni.

### Sichtweiten (Nebel des Krieges, seit 2026-12-20)

Im Skirmish immer an, sonst aus (`MatchConfig.fog_of_war`); Regeln in `docs/game_spec.md` §3 „Nebel des Krieges“.

| Sichtquelle | Sicht | Konstante |
|---|---|---|
| Fußeinheit (Brave, Techniker, Krieger, Feuerkrieger, Prediger) | 10 m | `FOG_SIGHT_UNIT` |
| Schamanin | 15 m | `FOG_SIGHT_SHAMAN` |
| Wachturm (fertig) | 15 m ab der Mitte | `FOG_SIGHT_WATCHTOWER` |
| Jedes andere Gebäude, auch Baustellen | 8 m über den Grundriss hinaus | `FOG_SIGHT_BUILDING_MARGIN` |
| Katapult / Bolzenwerfer / Feuerramme / Luftschiff | 16 / 14 / 10 / 10 m (Reichweite, mind. 10 m); unbemannt keine | `FOG_SIGHT_VEHICLE_MIN` |
| Golemin | ihre Reichweite, mind. 10 m | `FOG_SIGHT_GOLEM_MIN` |

Sichtgitter 2 m (`FOG_CELL_SIZE`), aufgefrischt beim Spieler alle 0,25 s (`FOG_UPDATE_INTERVAL`), bei den KIs alle
0,5 s (`FOG_UPDATE_INTERVAL_AI`). Die KI sieht nur, was ihr Stamm sieht, und merkt sich einmal gesehene Gebäude;
die Reinkarnationsplätze der Gegner sind von Anfang an bekannt.

### Wetter (seit 2026-12-23)

Im Skirmish ist das Wetter standardmäßig ausgeschaltet. Bei „Wechselhaft“ ist es im Mittel 2/3 der Zeit
sonnig, 1/6 regnet es und je 1/12 entfallen auf Nebel und Sturm. Alle 3 bis 5 Minuten wird neu entschieden.
Nach Regen, Nebel oder Sturm klart es auf. Die Regeln stehen in `docs/game_spec.md` §3 „Wetter“.

| | Neblig | Regen | Sturm |
|---|---|---|---|
| Sicht aller Quellen | −3 m | – | −3 m |
| Fernschaden (Feuerkrieger, Katapult, Bolzen, Dampfpanzer) | – | ×0,8 | ×0,8 |
| Branddauer | – | 4 → 2 s | 4 → 2 s |
| Baumwachstum und Vermehrung | – | ×1,5 | – |
| Blitzeinschläge wie der Zauber, gegen jeden | – | – | alle 8–18 s |

### Tiere (neutral, seit 2026-12-21)

Keine Einheiten, gehören keinem Stamm, keine Einheit nimmt sie von sich aus ins Ziel, wilde Tiere wehren sich nicht; Schaden über `AnimalManager.hurt`. Jeder Flächen-, Trampel- und Nahkampfschaden trifft sie mit den Werten der Quelle (über `AnimalHarm`, außerhalb von Zielhöchstzahlen, ohne Würfel). Rechtsklick auf ein Tier: Braves jagen es und tragen die Beute zum Reinkarnationsplatz (`HUNT_*`), alle anderen Einheiten mit Angriff töten es ohne Fleisch, Golems und Bodenfahrzeuge mit ihrer eigenen Waffe (das Luftschiff nicht). Jedes heimgebrachte Tier ist 1 Fleisch: **10 Hüttenbewohner 90 s +25 %** Nachwuchs (`HUNT_MEAT_BONUS`), bei jeder Bevölkerungsgröße, nur für Bewohner ohne Zuchtfleisch; kein Lager, es verfällt, wenn alle versorgt sind oder die Bevölkerung voll ist. Regeln in `docs/game_spec.md` §4 „Tiere“.

| Wert | Reh / Hirsch | Affe | Konstante |
|---|---|---|---|
| Lebenspunkte | 30 / 30 | 20 | `ANIMAL_HP_DEER`, `_STAG`, `_MONKEY` |
| Fluchtradius (jede Einheit jedes Stammes) | 11 m | 8 m | `ANIMAL_FLEE_RADIUS_*` |
| Gehen / Fliehen | 1,1 / 6,5 m/s | 0,9 / 4,5 m/s | `ANIMAL_WALK_SPEED_*`, `ANIMAL_FLEE_SPEED_*` |
| Sprint, dann erschöpft (Flucht im Gehtempo) | 5 s / 30 s | 5 s / 30 s | `ANIMAL_SPRINT_TIME`, `ANIMAL_EXHAUST_TIME` |
| Brand (Kontakt + über 4 s), immer tödlich | 20 + 60 | 20 + 60 | `LAVA_CONTACT_DAMAGE`, `BURN_TOTAL_DAMAGE`, `BURN_DURATION` |
| Rollen | 5 Schaden/s | 5 Schaden/s | `ROLL_DPS` (wie Einheiten) |
| Leiche liegt / sinkt | 6 s / 1 s | 6 s / 1 s | `CORPSE_DURATION`, `CORPSE_SINK_DURATION` |
| Rudelgröße | 2–4 (davon 1 Hirsch) | 3–5 | `ANIMAL_*_HERD_MIN/MAX` |
| Bäume in 8 m nötig beim Start | 2 | 5 | `ANIMAL_SPAWN_TREES_*`, `ANIMAL_TREE_RADIUS` |

Fluchtweite 16 m (`ANIMAL_FLEE_DISTANCE`), Ruhe nach 4 s ohne Bedrohung (`ANIMAL_CALM_TIME`), das Rudel in 14 m
flieht mit (`ANIMAL_ALARM_RADIUS`). Grasen 6–16 s, dann 3–9 m weiter, Heimatradius 18 m, Rudelzusammenhalt 6 m
(`ANIMAL_GRAZE_TIME_*`, `ANIMAL_ROAM_STEP_*`, `ANIMAL_ROAM_RADIUS`, `ANIMAL_HERD_KEEP`). Abstand zu Gebäuden 20 m
beim Grasen, 32 m beim Start; 26 m zu Einheiten beim Start (`ANIMAL_BUILDING_AVOID`, `ANIMAL_SPAWN_BUILDING_CLEAR`,
`ANIMAL_SPAWN_UNIT_CLEAR`). jedes Rudel ist mit 45 % Wahrscheinlichkeit ein Affentrupp (`ANIMAL_MONKEY_SHARE`).
Dichte je Welt `WorldLook.animal_density`: Dornwildnis 0,00018 Rudel/m² (rund 11 Rudel); Skirmish-Karten außer der
Vulkanwelt 0,00015 (`ANIMAL_DENSITY_SKIRMISH`), abschaltbar im Skirmish-Menü („Wilde Tiere“, `MatchConfig.animals`).
Im Nebel sind Tiere 8 m weiter zu sehen als alles andere (`ANIMAL_SIGHT_BONUS`), Jäger folgen der Fährte bis 30 m
(`HUNT_TRACK_RADIUS`). Taste `L` „Tiere jagen“: Rechteck, Rudel daraus bis 70 m darum (`HUNT_AREA_*`), ohne Pause, bis kein Tier mehr da ist; sind alle versorgt, setzt Jagdfleisch den ältesten Jagdbuff wieder auf 90 s, es verfällt nur, wenn Zuchtfleisch alle versorgt (seit 2026-12-22). KI: höchstens 3 Jäger, Umkreis 60 m, lässt jedem Rudel 2 erwachsene Tiere (`AI_HUNT_*`).

**Plagetiere** (Zauber Stampede, `PLAGUE_*`, seit 2026-12-22): Obergrenze ×4, Vermehrung und Wachstum ×7, Lebenspunkte
×2 (60 / Affe 40), keine Flucht außer brennend, nächster Baum oder Holzstapel egal wo (seit 2026-12-28 auch Vorräte an Gebäuden, keine Bretter); wer sie angreift, wird gebissen (6, Affen 8 Schaden alle
0,8 s, Leine 20 m), bei Fahrzeugen die äußere Mannschaft, beim Dampfpanzer der Rumpf (seit 2026-12-28); das Ziel wehrt sich
wie gegen feindliche Einheiten, Fahrzeuge feuern schon beim Anlauf. Junge sind Plage, wenn ein Elternteil es ist, und kosten **2 Holz** (hat der Baum
nur noch eins, dann eins). Fleisch geben sie nur in 1 von 10 Fällen.

Vermehrung: die Welt trägt 1 Tier je 2 Bäume (`ANIMAL_TREES_PER_ANIMAL`; Lebende bleiben). Darunter
alle 90–150 s je Rudel ein Junges, bei 4 Tieren zu 20 % zwei, bei 5 zwei (zu 50 % drei), ab 6 drei zugleich (ab 5 nur Affen)
(`ANIMAL_BIRTH_TIME_*`, `ANIMAL_SECOND_MOTHER_CHANCE`, `ANIMAL_THIRD_MOTHER_CHANCE`; zwei Erwachsene, ruhig, kein Gebäude in 20 m). Vorher frisst
die Mutter 8 s an einem Baum mit Holz in 8 m (`ANIMAL_FEED_TIME`, `ANIMAL_FEED_RADIUS`, `ANIMAL_FEED_REACH` 1,6 m):
der Baum verliert **1 Holz** (eine Stufe, das letzte fällt ihn); ohne solchen Baum, bei Flucht oder beanspruchtem Baum
kein Junges. Das Junge wächst in
150 s von 60 % auf volle Größe (`ANIMAL_GROW_TIME`, `ANIMAL_YOUNG_SCALE`). Über der Höchstgröße (Rehe 4, Affen 6) teilt sich das
Rudel, die Hälfte zieht 30–60 m weiter (`ANIMAL_SPLIT_DISTANCE_*`), wo Bäume stehen (Rehe 2, Affen 4 in 8 m); ohne Platz
versucht es das bei jedem Geburtstakt wieder. Keine Zuwanderung (tot ist tot); nur mit
`MatchConfig.animal_immigration` (nie im Skirmish) wandert unter 50 % der Tragfähigkeit alle 240 s ein kleines Rudel
ungesehen ein (`ANIMAL_IMMIGRATION_*`).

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

**Bauzeit** (seit 2026-12-15): **2 Arbeitersekunden je Holz**, geteilt durch die
Arbeiter, plus **4 s Abschluss** am Ende, den mehr Arbeiter nicht verkürzen
(`BUILD_WORK_PER_WOOD`, `BUILD_FINISH_TIME`). Wachturm (5 Holz) mit 1 / 5 / 20
Arbeitern 14 / 6 / 4,5 s, Kaserne (10) 24 / 8 / 5 s, Ritualkammer (25) 54 / 14 /
6,5 s. Hüttenausbau nur 4 Holz × 2 = **8 Arbeitersekunden**, ohne Abschluss. Abriss
unverändert. Vorher pauschal 5 Arbeitersekunden je Gebäude.

> **HP-Spalte auf Stand 2026-12-21** (einheitliche Formel, siehe unter der Tabelle). Die
> übrigen Zahlen dieser Tabelle sind teils älter als der Code — maßgeblich ist
> immer `scripts/core/balance.gd`.

| Gebäude | Footprint | Holz | HP | Funktion |
|---|---|---|---|---|
| **Hütte** | 4×4 | 12 | **420** (Ausbau 660 / 900 / 1140 / 1380) | +40 Bevölkerungsplatz; spawnt Braves (10 s bei voller Besatzung von 4; leer = nichts). |
| **Kaserne** | 5×5 | 10 | **1200** (verstärkt) | Bildet Braves in **3 s** zu **Kriegern** aus. |
| **Tempel** | 6×6 | 15 | **900** | Bildet Braves in **5 s** zu **Predigern** aus. |
| **Ausbildungshalle** | 4×4 | 10 | **300** (fragil) | Bildet Braves in **7 s** zu **Technikern** aus. |
| **Feuertempel** | 8×8 | 20 | **1080** | Bildet Braves in **4 s** zu **Feuerkriegern** aus. |
| **Förster** | 5×2 | 18 | **450** (fragil) | **Braucht eine fertige Kaserne** (seit 2026-12-20). Bis 4 Arbeiter pflanzen Setzlinge (60 Arbeiter-Sekunden je Baum → 4 Arbeiter = alle 15 s einer). **Unterhalt: 1,5 Mana/s je aktivem Arbeiter** — reicht das Mana nicht, pausieren Arbeiter. |
| **Werkstatt** | 8×4 | 15 | **720** | Baut **Katapulte** (60 Arbeiter-Sekunden, 6 Holz, bis 2026-12-29 5) und **Feuerrammen** (40 Arbeiter-Sekunden, 3 Holz), je nach Fertigungsschalter im Wechsel (seit 2026-12-11; die Feuerrammenwerkstatt ist ausgemustert). |
| **Luftschiffwerft** | 8×8 | 18 | **1080** | Nur **Techniker** (4 Plätze; fällen dafür auch Holz). Baut **Luftschiffe** (80 Arbeiter-Sekunden, 7 Holz) und **Bolzenwerfer Ausf. A** (60 Arbeiter-Sekunden, 5 Holz) im Wechsel; Fertigungsschalter in der Werkstatt, gültig für alle. Baubar nur, solange eine fertige **Ausbildungshalle** steht. |
| **Wachturm** | 2×2 | **5** (bis 2026-12-21 4) | **300** | Braucht seit 2026-12-21 einen fertigen **Tempel oder Feuertempel** und ist selbst Voraussetzung der **Ritualkammer** (Manazweig). 2 Plätze für Kampfeinheiten/Schamanin (keine Braves); stationierte Fernkämpfer/Prediger erhalten **+3 m Reichweite**. Klein: max. 5 gleichzeitige Abreißer statt 15. Besatzung fliegt seit 2026-12-28 erst in **Schadensstufe 2** hinaus (vorher 1), beim Sturm sofort. **Zauberbann:** bemannt (egal mit wem) kann keine gegnerische Schamanin in **12 m** um den Turm zaubern (Zielpunkt bzw. Mittelpunkt bei Flächenzaubern; `WATCHTOWER_SPELL_WARD_RADIUS` = 9 + 3). |
| **Sägewerk** | 7×7 | 12 | **720** | Seit 2026-12-20. Braucht eine fertige **Ausbildungshalle**. Schaltet seit 2026-12-29 den Zauber **Baumwachstum** frei. 4 Braves sägen aus **2 Holz 1 Brett** (20 Arbeitersekunden; 4 Arbeiter 5 s). Lager **20 Bretter**; voll: ein Arbeiter trägt es ganz leer zum Sammelpunkt, sonst zum nächsten Holzstapel/zur Holzstation in 25 m, sonst 3 m vor den Eingang (Rechtsklick mit Braves auf ein volles Sägewerk ebenso). „Sägen aus“ = Stillstand. Zerstört: Lager und Material in Arbeit bleiben liegen. |
| **Verstärkter Wachturm** | 3×3 | **7 Bretter** | **2100** (verstärkt) | Seit 2026-12-28 **Bolzenwerfer** auf der Drehplattform (erste 2 der Besatzung; Rate wie Ausf. B, einer allein die halbe; 1–15 m rundum; steiler Einschlag: 10 Schaden im Umkreis von 1 m); Besatzung fliegt erst in **Stufe 3** hinaus, beim Sturm sofort. Seit 2026-12-20. Braucht ein fertiges **Sägewerk**. Wie der Wachturm, aber **3 Plätze**, **18 m Sicht**, **Zauberbann 15 m**; Abreißer 5. Bau und Reparatur nur mit Brettern. |
| **Dampfmaschinenhalle** | 8×10 | **13 Bretter** (bis 2026-12-21 15) | **1950** | Seit 2026-12-20. Braucht ein fertiges **Sägewerk**. **3 Techniker** bauen Bolzenwerfer Ausf. B (4 Bretter, 20 Arbeitersekunden) und Dampfpanzer (7 Bretter, 35 Arbeitersekunden): 5 Arbeitersekunden je Brett. Kein Panzerlimit, Fertigungsschalter je Panzer. |
| **Naturhain** | 5×5 | 20 | **1200** | Seit 2026-12-29. Braucht eine fertige **Tierzucht**. **2 Braves** gehen zusammen hinein und kommen nach **5 s** als ein **Hirschkrieger** heraus. Ein einzelner Brave wartet vor dem Eingang auf den zweiten. |
| **Tierzucht** | 7×5 | **20** (bis 2026-12-29 25) | **600** (fragil) | Seit 2026-12-20. Braucht eine fertige **Försterei**. Schaltet seit 2026-12-29 den **Naturhain** frei (bis dahin den Zauber Genesisgolemin, der wieder an der Ritualkammer hängt). **3 Braves** (bis 2026-12-21 6, dann 5): **3 Holz → 1 Fleisch** in 30 Arbeitersekunden; bis 25 Holz Vorrat vor der Farm, bis **10 Fleisch** auf dem Gestell. Ein Fleisch: **10 Hüttenbewohner 90 s +75 %** Nachwuchs (ab 200 Anhängern +50 %; bis 2026-12-21 +50/+35 %), stapelt nicht; ruht bei voller Bevölkerung (Buff läuft nicht ab, kein Verbrauch); neues Fleisch wird genommen, solange Bewohner ungebufft sind. |
| **Holzstation** | 1×1 | 1 | **120** (verstärkt) | Lager für **25 Holz** (5 Stapel à 5, der fünfte in der Mitte; bis 2026-12-06 20 Holz). Untätige Braves tragen das Holz eines Genesisgolems in 24 m Reichweite hinein (bis 4 je Station), aber erst nach Baustellen, Ausbauten und Werkstätten in seiner Nähe. |
| **Reinkarnationsplatz** | 3×3 | — | 750 | Respawn-Ort der Schamanin; Braves beten hier (Mana-Bonus). Kann **nicht von Einheiten gestürmt** werden (nur Beschuss/Zauber). Erscheint die Schamanin, wird der Kreis auf mindestens 1 m über das Meer gehoben und der Umkreis von 7 m auf seine Höhe eingeebnet (Böschung 1 m je Meter, andere Gebäude bleiben). Zum Kartenstart erscheint die Schamanin ebenso aus dem Kreis, nach **2 s** (`SHAMAN_START_SPAWN_DELAY`). |

**Lebenspunkte der Gebäude** (Nutzervorgabe 2026-12-21): **LP = Kosten × Satz × Faktor**, Satz
**60 je Holz** (`BUILDING_HP_PER_WOOD`) bzw. **150 je Brett** (`BUILDING_HP_PER_BOARD` = 2,5 × 60),
Faktor **0,5 fragil** (Ausbildungshalle, Försterei, Ritualkammer, Tierzucht), **1 normal** oder
**2 verstärkt** (Kaserne, Holzstation, verstärkter Wachturm). Die Hütte rechnet ihr verbautes Holz
samt Ausbaustufen zum Vollpreis (7 + 4 je Stufe; der Rabatt der Feenkönigin zählt nicht).
Ritualkammer 25 × 60 × 0,5 = **750**. Reinkarnationsplatz und Totem rechnen nicht mit.
`test_boards.gd` (`test_building_hp_rule`) prüft die Regel für alle Gebäude des Baumenüs.

**Ausbildung:** Brave per Rechtsklick ins Trainingsgebäude schicken → nach der
Trainingszeit kommt die Kampfeinheit heraus und läuft zum **Rally Point**.
Rally Points sind für alle Gebäude per Rechtsklick setzbar (bei Selektion
mehrerer Gebäude für alle gleichzeitig).

**Skirmish-KI (2026-12-29)** prüft alle 10 Sekunden die Arbeitskräfte. Bei Überschuss leiten
60–90 % der Hütten den Nachwuchs direkt in die Ausbildung. Mindestens eine Hütte bleibt frei.
Ab 150 m Abstand zum nächsten Gegner gilt nach Aufbau der Hauswache bis zu 120 Anhängern wieder
der normale Anteil des jeweiligen Wesens. Kleine Überfälle während einer Angriffswelle fangen
nahe Kämpfer ab. Ab fünf Gegnern nach Kampfgewicht hat die Dorfverteidigung Vorrang.

**Bauen über Bäumen (2026-12-10):** ein Bauplatz darf auf Bäumen liegen; die Arbeiter fällen sie
zuerst, erst dann wird eingeebnet. Startbasen und KI-Platzsuche verlangen weiter freien Boden.

**Verbrannter Boden (2026-12-10):** alles, worüber Lava läuft. Erholt sich ohne neue Lava in
180 s (`SCORCH_RECOVER_TIME`); solange die Stufe mindestens 0,35 beträgt (`SCORCH_BLOCK_LEVEL`,
etwa 117 s), kann dort nichts gebaut werden und nichts wachsen. Stehende Gebäude bleiben.

**Totem (nur Karte Vulkanwelt, 2026-12-10):** 3 × 3, je Stamm eines ab Spielbeginn, unzerstörbar,
nicht baubar. Steht seit 2026-12-12 4 m außerhalb der Ascheebene in der Mitte, in Reichweite ihrer Lavabomben.
Ein hineingeschickter Brave zählt als Opfer, sobald er hineingeht, bleibt 3:50 darin und ist dann fort, ohne
Manakosten; die nächsten stellen sich derweil an.

| Wert (`Balance.TOTEM_*`) | |
|---|---|
| Ruhe nach einem Opfer und zu Beginn (`CALM_TIME`) | 240 s |
| Dauer im Totem (`SACRIFICE_TIME`, Opfer zählt beim Eintritt) | 230 s (vorher 2 s) |
| Abstand des Totems vom Rand der Ascheebene (`PLAIN_GAP`) | 4 m |
| Warnung ab Restzeit (`WARNING_TIME`) | 60 s |
| Erster Vulkan nach Ablauf (`UNREST_FIRST_DELAY`) | 15 s |
| Abstand der Vulkane (`UNREST_INTERVAL`) | 40 s |
| Entfernung zur Siedlungsmitte (`UNREST_START_DISTANCE` → `MIN_DISTANCE`) | 52 m → 8 m in 300 s |
| Mindestabstand zu jedem Totem (`SAFE_RADIUS`) | 13 m |
| Mitte: erster Ausbruch, dann Abstand (`CENTER_*`) | 60 s, dann 70–110 s |
| Mitte: Einebnen nach Ausbruch, Dauer | 30 s, 8 s |
| KI opfert ab Restzeit (`AI_LEAD`) | 60 s |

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
- **Turmbesatzung** ist auf der Plattform beider Wachtürme vor jedem Schaden geschützt.
  Beim Einzug erlischt ein bestehender Brand. Der Schutz endet beim Verlassen des Turms.
  Schon der Treffer, der die Besatzung hinauswirft, kann sie verletzen.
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
- **Gegenwehr bei Beschuss** funktioniert auch außerhalb des eigenen Aggroradius.
  Untätige Einheiten und Einheiten auf Angriffsmarsch greifen den Schützen an.
  Bei Katapult, **Bolzenwerfer Ausf. A** und Feuerramme wählen sie das nächste
  angreifbare Besatzungsmitglied. Beim **Bolzenwerfer Ausf. B** und beim
  **Dampfpanzer** greifen sie das Fahrzeug selbst an, auch nach einem Niederschlag.
  Ein normaler Marschbefehl erlaubt weiterhin den Rückzug unter Beschuss.
- **Regeneration:** **8 s** nach dem letzten Kampfkontakt heilen Einheiten mit
  **2 HP/s** selbst.
- **Klippensturz:** Wer über eine Kante (≥ 1,6 m Höhendifferenz) gestoßen wird
  oder rollt, stürzt: **6 HP je Meter Fallhöhe**, gedeckelt auf 30 HP
  (½ Brave-Leben), danach Rollen (Dauer wächst mit der Fallhöhe, max. 3 s).
  Sturz **ins Wasser = Sofort-Tod**.

### Statuseffekte

Alle vier Effekte machen die Einheit **unsteuerbar** (sie nimmt keine Befehle
an, bis der Effekt endet). Panik und Rollen unterbrechen den Kampf und
**löschen die Wegpunkt-Route**. Nach dem Aufstehen oder dem Ende der Panik
nimmt die Einheit die Gegenwehr wieder auf, sofern der Angreifer noch feindlich
und angreifbar ist. Bei Fahrzeugen prüft sie die Besatzung erneut. Ein Treffer
während des Sturzes kann die Gegenwehr ebenfalls auslösen. Eine laufende Bekehrung
durch einen Prediger wird zurückgesetzt. Die Einheit bleibt angreifbar.

**Panik** — Auslöser: Insektenschwarm (6 s) und Brand (für die Brenndauer).
- Die Einheit flieht in kurzen, zufällig wechselnden Richtungshüpfern **von der
  Panikquelle weg** (kopfloses Rennen, keine Wegfindung); sie kämpft nicht und
  wehrt sich nicht.
- Erneute Panik **verlängert** den Timer (kein Stapeln).
- Die **Schamanin ist immun** — sie brennt z. B. stehend weiter und bleibt
  steuerbar. Geschleuderte oder rollende Einheiten beenden erst ihren Sturz.
  Brennen sie danach noch, fliehen sie für die restliche Brenndauer.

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
- Lavakontakt kostet sofort und dann **jede Sekunde 20 HP** (Goleminnen **40**, auch
  gehärtete; seit 2026-12-22, ohne Obergrenze). Nach dem Kontakt brennt die Einheit:
  **60 HP über 4 s** (für Braves und Feuerkrieger immer noch tödlich, wenn
  nichts dazwischenkommt). Solange sie in der Lava steht, ruht
  der Brand. Bei Goleminnen zählt der Trefferkreis, bei Fahrzeugen der Rumpf;
  Fahrzeuge nehmen höchstens einen Treffer je Sekunde und einen je Lavaquelle.
- Brand **löst Panik aus** (für die Brenndauer): die Einheit rennt brennend
  umher. Die panik-immune Schamanin brennt stehend und bleibt steuerbar.
- **Feuerregen** zündet Einheiten seit Phase 10k **doch** an (er ist die
  Verbotszone, §7); der einzelne **Feuerball nicht**. Feuerzauber setzen
  außerdem **Bäume, Holzstapel und Katapulte** in Brand (das hölzerne Fahrzeug
  brennt ab und versinkt; die Crew erleidet nur den normalen Flächenschaden).
- **Wegfindung meidet flüssige Lava** (2026-12-07): Lavafelder (+0,7 m Rand) kosten
  im A* das **20-fache**; Umwege werden vorgezogen, ohne anderen Weg geht es
  hindurch. Laufende Einheiten planen neu, wenn Lava auf den nächsten **8 m** ihrer
  Route auftaucht.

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

**Zaubersperre** (seit 2026-12-20): Golemin, Dämonen-, Genesis- und Engelsgolemin laden nur, solange
eine **fertige Ritualkammer** steht (die Genesisgolemin vom 2026-12-21 bis 2026-12-29 an der Tierzucht), Baumwachstum
seit 2026-12-29 nur mit einem **fertigen Sägewerk** (vorher Försterei), Stampede seit 2026-12-29 nur mit einer **fertigen Försterei**
(`Tribe.SPELL_PREREQUISITES`). Gesperrt nehmen sie kein Mana; gespeicherte Ladungen
bleiben einsetzbar. Die Golemzauber halten seitdem nur **1 Ladung** (vorher 2).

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
| 1 | **Feuerball** | 30 | 4 | 10 m | Direkttreffer 20 HP (r ≤ 1,0 m), Fläche 15 HP (r ≤ 3,0 m), bis 3,5 m nur Schub (seit 2026-12-11; vorher 0,8 / 2,5 / 3,2 m, Fläche 10 HP). Gemessen samt Sturz: direkt ~45, Fläche ~28 Schaden. **Verfolgt** ein Ziel in 2 m um den Zielpunkt (bis 6 m Drift). Getroffene werden zurückgeschleudert und gewirbelt (direkt 4 m, Fläche 2 m Höhe), landen im Rollzustand. Goleminnen werden seit 2026-12-22 von allen Schadenszaubern am Trefferkreis getroffen, bis dorthin zählt auch die Reichweite. |
| 2 | **Blitz** | 200 | 4 | 13 m | Einheit: **240 HP** (4× Brave; Angrenzende rollen kurz). Gebäude: **+2 Zerstörungsstufen**. |
| 3 | **Schwarm** | 90 | 4 | 10 m | Insektenschwarm (10 s, r = 3 m, **3 m/s**, seit 2026-12-11 vorher 1,5), der zur **größten Menge aus Menschen und Tieren** in 10 m zieht (mind. 3 Leute zu Fuß oder Tiere im Stichradius, **egal welchen Stammes**, auch die eigenen; 75 % Zug, 25 % Zufall; ohne Menge zufällig): Gegner geraten in **Panik (6 s)** und erleiden **10 HP/s** (seit 2026-12-22, vorher 5), Tiere fliehen (auch Plagetiere), Fahrzeuge und Panzer bleiben unberührt. Schamanin ist gegen die Panik immun. |
| 4 | **Landbrücke** | 140 | 4 | 10 m | Kein Schaden. Hebt Terrain in breiter Linie (Halbbreite 1,6 m) an: über Wasser auf Küstenniveau, sonst auf Zielpunkt-Niveau; bei Höhendifferenz entsteht eine begehbare Schräge. |
| 5 | **Tornado** | 220 | 3 | 11 m | Windhose (10 s, r = 2,2 m), wandert zufällig; Gebäude **+1 Stufe alle 2 s**. Einheiten werden hochgewirbelt und weggeschleudert (Sturzschaden 30 HP + Rollschaden; ins Wasser = Tod). Ungehärtete Goleminnen am Bodenkreis: **20 HP/s** (seit 2026-12-22). |
| 6 | **Erdbeben** | 360 | 2 | 12 m | Hebt/senkt Terrain entlang einer zufälligen Verwerfung (r = 7 m); Gebäude **+2 Stufen**, Einheiten 15 HP, Lava in der Spalte. |
| 7 | **Vulkan** | 1400 | 1 | 12 m | Teuerster Zauber: hebt einen Vulkankegel mit **echtem Krater** (r = 7 m, Rand bei 0,55 × R, Kratertiefe 1,5 m), **eine** Lavawelle (12 s, bis 3,5 m über den Bergfuß = 10,5 m ab der Mitte), die den Krater zu einem Plateau **auffüllt**; dazu **14 Feuerbälle** über rund 7 s (Katapultgeschosse, 5–12 m ab dem Bergfuß = 12–19 m ab der Mitte, alle 0,25–0,75 s); aktive Zone 20 s. |
| 8 | **Feuerregen** | 700 | 2 | 12 m | **Verbotszone** über **20 s**: Bälle in zufälligen Abständen (Ø 0,3 s) auf Zufallspunkte im Gebiet (r = 7,2 m), je 20/10 HP, **kein** Hochwirbeln, dafür **Brand** und **20 HP Gebäudeschaden je Ball**. **Trifft auch eigene Einheiten und Gebäude** (kennt keine Freunde). Wer außen herum zusieht (bis 11,5 m) und **Gegner** ist, gerät in **Panik**. |
| 9 | **Ebene** | 200 | 3 | 10 m | Ebnet das Zielquadrat (15,6×15,6 m) exakt ein, harte Kanten. |
| 0 | **Absinken** | 320 | 3 | 11 m | Senkt das Zielgebiet (r = 6 m) um bis zu 3 m ab — nie unter den Meeresboden. |
| 11 | **Supertornado** | 900 | 1 | 12 m | Doppelt so breite (r = 4,4 m) und 12 m hohe Windhose über 16 s, mit **2 Satelliten**-Tornados im Abstand von 6 m. Ungehärtete Goleminnen: **30 HP/s** (Satelliten je 20). |
| 12 | **Hypnose** | 240 | 2 | 10 m | Übernimmt für **30 s** alle feindlichen Einheiten im **4×4-m**-Quadrat: sie gehorchen dem Zauberer und tragen ein Zeichen über dem Kopf. **Prediger können sie bekehren** — das gewinnt und ist dauerhaft. Der Stammeswechsel ist der **volle** (Bevölkerung, Manaerzeugung, Selektion wandern mit), wer also die **letzten** Einheiten eines Stammes hypnotisiert, beendet ihn. **Immun:** die Schamanin und Wachturm-Besatzung. Nach Ablauf fällt die Einheit zurück — außer der Ursprungsstamm ist inzwischen ausgeschieden, dann bleibt sie. |
| 13 | **Golemin beschwören** | 800 | 1 | 10 m | Golemin, **4,7 m**, **800 LP**, 3,5 m/s, lebt **180 s + 6 s je Kill + 20 s je Stufe**; je Kill +15 LP und +5 Lebensobergrenze, je Stufenaufstieg (auch Wachstumsstufe, nicht Overdrive) **+100 LP sofort** (2026-12-11) (bis 1000; ein zerstörtes Gebäude zählt als Kill). **Stufen 1–7 nach 5, 11, 18, 25, 33, 42, 62 Kills:** je Stufe Körper +20 % (Stufe 7 nur +20 % auf Stufe 6: **16,9 m**), Flächen/Reichweite +10 %, +3 LP/s, +5 Schaden (Trommeln +8). Ab Stufe 1 trampeln und durch Einheiten laufen (wie alle Goleminnen ab ihrer ersten Stufe, `GOLEM_TRAMPLE_STAGE`); **ab Stufe 6** keine Lebenszeit mehr, Luftschlag gegen Luftschiffe (ohne Vorrang: ein Schiff zählt wie 7 Einheiten, 2026-12-10); **Stufe 7 = Gigantin:** trampelt Gebäude, trifft Fahrzeuge, gerade Wege. Danach je Wachstumsstufe +8 % Größe (21, 22, 23 … Kills je Stufe), +40 LP, +3 LP/s, +1,5 Ziele; 30 m nach 264 Kills, **80 m (Maximum) nach 912 Kills:** gehärtet, +120 LP, +10 LP/s — 2000 LP, 100 LP/s. Optional **Golem-Overdrive** (Optionen, 2026-12-10, nur die normale Golemin): ab 3000 Kills alle 150 Kills +8 % Größe, +1 Schaden je Angriff (nicht Trampeln), +2 Ziele, +100 LP, +10 LP/s; Takt, Drehen, Haltungswechsel und Hinsetzen werden nur bis 120 m langsamer (Tempodeckel für alle Goleminnen, 2026-12-21); ab 150 m trifft sie auch Eigenes (kein Kill); bei **1 km (7950 Kills)** explodiert sie (ohne Schaden, kein Kill), dann zerbricht die Welt und die Partie endet **unentschieden**. Für alle drei Goleminnen (Stand 2026-12-07; Einzelheiten und Herleitung in `docs/game_spec.md` §4, Werte aller Größen drucken `tests/diag_golem_values.gd` / `diag_demon_golem_values.gd`): kein Anhänger, immun gegen Bekehrung/Hypnose/Panik/Wurf/Rollen, Dauerheilung ab 6 LP/s auch im Kampf. **Unterhalt** solange sie lebt: 8 % des Brutto-Manaeinkommens + 2 Mana/s (Genesis 5 % + 2/s), vor dem Laden der Zauber. **Ab 30 m:** Sitzen (Taste V), Boden einebnen, ertrinkt nicht und watet durchs Wasser. **Gerade Wege** (Gigantin, Dämon und Genesis ab 30 m): Gebäude, Bäume und Hänge halten nicht auf, nur Meer, Kartenrand und Stufen über **15 %** der Körperhöhe auf einem Meter Weg (seit 2026-12-07, vorher 20 %). Gebäudeschaden über Lebenspunkte (halber Einheitenschaden). Trampelschaden = Körperhöhe / 2,67 m (80 m: 30). Brand 15/s, Blitz doppelt, Katapult-Volltreffer bis 80 — gehärtet (Brand 5/s, einfacher Blitz, Katapult höchstens 40) nur die ausgewachsene Golemin (80 m) und die Genesisgolemin ab 100 m. Panel seit 2026-12-21: **Stufe x/28** (Stufe + Wachstumsstufen, mit Overdrive x/61). **Tempodeckel 120 m** (alle Goleminnen, 2026-12-21): Takt, Ausholen, Haltungswechsel, Hinsetzen, Krebsgang und Drehen werden bis 120 m langsamer (Takt 3,0 s bei 80 m, 3,64 s ab 120 m), darüber nicht; Laufen unverändert. |
| 14 | **Dämonengolemin beschwören** | 580 | 1 | 10 m | Beschworen mit der ersten Wachstumsstufe: **5 m, 520 LP**, keine Lebenszeit, keine Stufen. Je Wachstumsstufe **+3 m**, +20 LP, +0,5 LP/s, +2 Ziele (ab 60 m +1 je zwei Stufen); Kills je Stufe 4, 4, 6, 6 … bis 22 (Stufe über 60 m), danach je Paar 2 weniger. Kill heilt die Lebensobergrenze des Opfers (Hälfte sofort, Rest über 5 s), jede Stufe zusätzlich 90 + 135 über 5 s. Alles 15 % schneller als die Golemin gleicher Größe; 25 % breiter. Trampelt und läuft durch Einheiten sofort (seit 2026-12-12; vorher erst ab 30 m durch Einheiten); ab 20 m Luftschlag; ab 30 m Riesenpaket (Gebäude niedertrampeln, Fahrzeuge, gerade Wege). Nie gehärtet. **Bei 120 m zerfällt sie** (478 Kills); lebend höchstens 119 m (1280 LP, 25,5 LP/s). Panel „Stufe x/40“; mit dem Tempodeckel (120 m) in jeder Größe 15 % schneller (Takt höchstens 3,09 s). |
| 15 | **Genesisgolemin beschwören** | 720 | 1 | 10 m | **5 m, 1000 LP**, keine Lebenszeit, wächst nicht durch Kills: jeder Brave aus einer eigenen Hütte geht an sie (heilt 10 sofort + 10 über 5 s, seit 2026-12-11); **8 Stufen** zu 10, 12, 14, 17, 20, 23, 27, 31 Braves (zusammen 154), je Stufe +3,5 m (Stufe 8: **33 m**), +40 LP, +2 LP/s, **+100 LP sofort** (Stufenheilung 2026-12-11; nicht beim Holzwachstum). Schaden, Flächen, Reichweite und Ziele wachsen je Meter wie beim Dämon, aber nur zu 2/3. Trampelt und läuft durch Einheiten ab Stufe 1 (seit 2026-12-12; vorher durch Einheiten erst ab Stufe 4); ab Stufe 4 Luftschlag; ab 30 m Gebäude niedertrampeln und gerade Wege. **Holz:** fällt Bäume mit einem Schlag (+50 %, ab Stufe 7 auch im Trampeln), trägt es bei sich, Braves holen es ab; liegt es 30 s, isst sie 15 Holz/s und wächst 1 %/s **bis 100 m** (je Meter +20 LP, +1 LP/s); ab 100 m gehärtet. Halbe Aggroreichweite; ein zerstörtes Gebäude bringt die Hälfte seiner Baukosten als Holz, ein zerstörtes Fahrzeug die Hälfte seiner Holzkosten (abgerundet: Katapult 3, Feuerramme 1, Luftschiff 3). |
| 16 | **Baumwachstum** (2026-12-06) | 180 | 3 | 12 m | **Lädt nur mit fertigem Sägewerk** (seit 2026-12-29, vorher Försterei). Wachstumskreis 12 m Durchmesser für 60 s: Bäume wachsen ×3, Sprosschance ×3; überlappende Kreise multiplizieren sich (×3, ×9, ×27; Nutzervorgabe 2026-12-29, vorher 210 Mana, 10 m, 10 m Durchmesser, ×4), jeder läuft für sich ab. KI: 1 Ladung Vorrat (der Ökonom stapelt 3 auf einen Hain und schickt einen Fälltrupp nach), wirkt ihn ohne Gegner in Reichweite mit der Schamanin daheim auf den besten Kreis im Umkreis von 30 m um die Basis (wachsender Baum 1 Punkt, ausgewachsener ½, mindestens 3). |
| 17 | **Engelsgolemin beschwören** | 1000 | 1 | 10 m | Der Ballettgolem (Taste M; eigene Stufen seit 2026-12-21). Wächst **nur durch Ritualkammer-Opfer** (jedes Opfer zählt reihum für eine Engelsgolemin, immer, zusätzlich zur Belohnung; Kills bringen ihr seit 2026-12-29 nichts, vorher 15 LP und 6 s). **31 Stufen**, Stufe s kostet 10 + (s − 1) Opfer (775 bis 140 m); Höhe **6 m** × 1,15 je Stufe bis 60 m (Stufe 17), dann +10 m bis 80 m und +5 m bis **140 m** (seit 2026-12-22, vorher 200 m). **1200 LP + 60** und **10 + 3 LP/s** je Stufe, Stufenaufstieg heilt 200, jedes Opfer heilt 10 und gibt +7 s (seit 2026-12-29, vorher 8). Lebenszeit 180 s, nie unbegrenzt. Schaden und Ziele der Startgolemin; Riesin ab 30 m (Stufe 12), gehärtet ab 60 m, Luftschlag ab 14,1 m. **In jeder Größe 20 % schneller:** Laufen und Drehen ×1,2, Haltungswechsel/Hinsetzen/Krebsgang ×0,8. Sprung ×0,8 der Zeit, keine 3 s Mindestzeit zwischen Haltungswechseln, steht zum Springen aus der Hocke auf (seit 2026-12-29). Unterhalt 10 % + 4 Mana/s. Kein Overdrive. |
| O | **Göttervision** (2026-12-22) | 300 (seit 2026-12-29, vorher 450) | 2 | unbegrenzt | **Lädt nur mit fertigem verstärktem Wachturm.** Deckt am Ziel **20 s** (seit 2026-12-29, vorher 10 s) lang **20 m** Radius auf, als stünde dort eine eigene Einheit; die Schamanin zaubert, wo sie steht. Nur im Nebel des Krieges, die KI nutzt ihn nicht. |
| U | **Stampede** (2026-12-22) | 170 | 4 | 11 m | **Lädt seit 2026-12-29 nur mit fertiger Försterei.** **16 Plagetiere** (8 Affen, 8 Rehe), verstreut auf 15 m, die sich siebenmal so schnell vermehren und dabei den Wald fressen; die KI nutzt sie nicht. |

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
| **Doppelklick** auf eigenes Gebäude | Alle sichtbaren Gebäude desselben Typs wählen (Hütten jeder Stufe); Rechtsklick setzt dann den Sammelpunkt für alle |
| **Rechtsklick** | Kontextbefehl: Bewegen, Angreifen (Ziel blinkt rot), Baum hacken, Gebäude betreten/bemannen/reparieren; bei selektiertem Gebäude: Rally Point setzen |
| **Shift + Rechtsklick** | Wegpunkt anhängen (Routen/Patrouillen) |
| **W / A / S / D** | Kamera bewegen |
| **Q / E** | Kamera drehen |
| **Mausrad** | Zoom (unter 8 m bis 4 m neigt sich die Kamera zur Seitenansicht) |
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
