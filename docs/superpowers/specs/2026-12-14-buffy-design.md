# Buffy – Design

Stand: 2026-12-14 · Autor: Sven (Conoar) mit Claude

## 1. Worum es geht und warum

Buffy ist eine Raid-Buff-Checkliste für **WoW Forever** (Client-Interface 16001, Patch 1.60.x). Sie zeigt in einem
kleinen Fenster, welche Consumables du für deine Klasse und Spec nutzen solltest, was davon aktiv ist, was du
in den Taschen hast und was nicht stapelt. Ein Klick benutzt das Item.

Buffy ist der Nachfolger von **ElixirBoard** (Autor Bruno, installiert unter
`C:\Spiele\World of Warcraft\_forever_\Interface\AddOns\ElixirBoard`). Das Konzept bleibt gleich, siehe die
Screenshots im ersten Gesprächsbeitrag: große Ansicht mit einer Zeile pro Stapelgruppe, kompakte Spalte mit einem
Icon pro Zeile. ElixirBoard funktioniert aber nicht zuverlässig:

- **Rollenerkennung kaputt:** ElixirBoard liest Talente über `C_SpecializationInfo.GetSpecializationInfo(tab)`.
  Forever hat kein `GetTalentTabInfo`, und `C_SpecializationInfo` kennt dort nur eine Spec pro Klasse. Die
  Talentpunkte stecken im Trait-System (`C_ClassTalents`/`C_Traits`), siehe GuildY `Game/Talents.lua`.
  Folge: Die Rolle stimmt oft nicht, und Zeilen werden falsch gefiltert oder verschwinden (z. B. Agility).
- **Stapelregeln falsch:** Elixiere mit „+Wert und +2 % Krit“ gelten dort in zwei Gruppen als Konflikt. Laut
  Wowhead stapelt aber der Wert-Teil, nur der Krit-Bonus zählt einmal.
- **Daten falsch:** Zanza-Items (gibt es in Forever nicht), ID 9185 als „Mind-numbing Poison“ (ist in Forever ein
  Totem-Buch), fehlende Forever-Items (Imbue-Scrolls, Spellstone/Firestone, Munition, Restored Mana Potion).

ElixirBoard hat keine Lizenzdatei. **Buffy wird neu geschrieben**; übernommen wird nur Code aus Svens eigenen
Addons (GuildY: Talent-Erkennung, Widget-Toolkit, Optionsfenster, Testgerüst; GPL-3.0-or-later).

### Erfolg heißt

- Klasse und Spec werden beim Einloggen und nach jeder Talentänderung richtig erkannt, ohne Zutun.
- Jedes angezeigte Item existiert in Forever und wird für diese Spec von Wowhead empfohlen (oder ist eine
  gleichwertige Alternative aus derselben Stapelgruppe).
- Status (aktiv / in der Tasche / fehlt) stimmt für jedes Item, auch für Food, Waffenbuffs und Klassenbuffs.
- Klicken benutzt das Item, auch Agility-Elixiere und Pots (die bei ElixirBoard „nicht gingen“).

### Nicht-Ziele

- Keine Raid-weite Übersicht über andere Spieler (nur der eigene Charakter). Überholt seit 2026-12-15:
  `2026-12-15-buffy-readycheck-design.md`.
- Kein Einkaufs- oder Crafting-Planer, keine Preise.
- Keine Verzauberungen, Edelsteine, Ausrüstung.
- Keine anderen WoW-Versionen als Forever.
- **Kein Leveln** (Sven, 2026-12-14): nur Raid-Consumables für Stufe 60. Niedrige Ränge (Lesser/Minor …) kommen
  nur hinein, wo ein Raid-Guide sie ausdrücklich nennt (z. B. Lesser Mana Oil für Heiler). Unter Stufe 60 zeigt
  Buffy dasselbe Board; ein Hinweis im Tooltip sagt, dass es für Stufe 60 gedacht ist.

### Anti-Ziele (würde als Fehlschlag gelten, auch wenn es technisch läuft)

- Items anzeigen, die es in Forever nicht gibt oder die für die Spec falsch sind.
- Taint oder Lua-Fehler im Kampf (das Board ist ein Secure-Frame; im Kampf wird nichts umgebaut).
- Eine Wand aus 40 Icons: Situatives (Schutztränke, Sprengstoffe, Blasted Lands, Scrolls, Munition) ist
  standardmäßig aus.

## 2. Vorgehensweisen

| | Ansatz | Abwägung |
|---|---|---|
| **A (gewählt)** | Daten in `Data.lua` von Hand gepflegt, pro Spec mit Wowhead-Link; Python-Prüfskript gegen Forever-Tooltips; reine Lua-Logik mit luajit-Tests; UI auf GuildYs Toolkit | Guide-Änderungen trägst du von Hand nach, das Skript zeigt Abweichungen |
| B | `Data.lua` automatisch aus den Guides erzeugt | Guides sind uneinheitlich (Tabellen, Fließtext, Copy-Paste-Reste wie Zanza bei Warlocks) und brauchen sowieso eine Korrekturschicht |
| C | Eine Datei ohne Tests wie ElixirBoard | So ist ElixirBoard zu seinen Bugs gekommen |

Sven hat **A** gewählt (2026-12-14), außerdem: Alternativen pro Zeile anzeigen (Variante „A mit Alternativen“) und
das Board automatisch öffnen.

## 3. Was Sven entschieden hat

1. **Alternativen pro Zeile:** Vorne die Empfehlung aus dem Spec-Guide, dahinter Alternativen derselben
   Stapelgruppe, sortiert von gut nach schwach, so dass man nutzen kann, was man gerade dabei hat.
2. **Automatisch zeigen:** Das Board öffnet sich auch selbst, nicht nur per Minimap/Befehl (Details 5.6).
3. **Gleiches Konzept wie ElixirBoard:** große Ansicht, kompakte Ansicht, Klick = benutzen, Rechtsklick = für die
   kompakte Ansicht pinnen.
4. **Optionsmenü nach Vorbild GuildY** (`UI/Options.lua`).
5. **Nur Forever-Consumables, Quelle Wowhead-Forever-Guides.**
6. **Ansatz A** (Abschnitt 2).
7. **Nur Stufe 60**, kein Leveln (Nicht-Ziele).

### Entscheidungen von Claude (bitte prüfen)

- Feste Spec in den Optionen als Ausweg zur Automatik.
- Zeile ≠ Gruppe; zusammengelegte Zeilen nur `AGILITY+CRIT` und `HEALTH+ARMOR` (5.2).
- Optionale Zeilen für alle Specs gleich, standardmäßig aus: Blasted Lands, situative Pots, Sprengstoffe, Scrolls,
  Munition (5.3).
- Rogues: keine Wetzsteine, obwohl sie mit Giften stapeln (Guide nennt sie nicht).
- Automatisches Schließen beim Pull nur, wenn Buffy sich selbst geöffnet hat.
- Sprachen zum Start enUS und deDE; Addon-Name `Buffy`, Befehl `/buffy`.
- ElixirBoard-Code wird nicht übernommen (keine Lizenz), nur GuildY-Code.

## 4. Rahmenbedingungen

- **Client:** WoW Forever, `## Interface: 16001`. Moderne API: `C_Item`, `C_Spell`, `C_UnitAuras`,
  `C_Container`, `C_ClassTalents`/`C_Traits`. Kein `UnitBuff`, kein `GetTalentTabInfo`.
  API-Nachschlagen über das MCP `wow-api` mit Flavor `forever`.
- **Secure-Frames:** Item-Buttons sind `SecureActionButtonTemplate` (`type="item"`, `item="item:<id>"`).
  Attribute, Anzahl, Größe und Position der Buttons ändern sich nur außerhalb des Kampfes. Statusfarben,
  Zähler und Cooldowns dürfen sich im Kampf ändern.
- **Lizenz:** GPL-3.0-or-later wie GuildY.
- **Sprachen:** enUS und deDE zum Start; Item- und Spellnamen kommen vom Client.
- **Repo:** `C:\_dev\workspace\buffy`, Git, später GitHub `svengabr/Buffy` und CurseForge. Addon-Ordner und
  `.toc`-Name: `Buffy`. Slash: `/buffy` (Alias `/bfy`).

## 5. Verhalten

### 5.1 Spec-Erkennung

- Talentpunkte pro Baum wie GuildY `Game/Talents.lua` (`ReadTabs`: `GetTalentTabInfo` falls vorhanden, sonst
  Trait-Config des Spielers, Bäume per `posX`-Blöcken). Der Code wird übernommen und auf den eigenen Charakter
  reduziert (kein Inspect, kein Sync).
- Hauptbaum = Baum mit den meisten Punkten (mindestens 5, wie GuildY `Talents.Decide`). Unter 5 Punkten oder bei
  Gleichstand verschiedener Specs: zuletzt erkannte Spec aus den SavedVariables, sonst erster Baum.
- **Feral:** Katze oder Bär nach der angelegten Ausrüstung wie GuildY (`Feral(worn)`: Verteidigung ≥ 10 oder
  Ausdauer ≥ 1,2 × (Beweglichkeit + Stärke) → Bär).
- **Manuelle Festlegung** in den Optionen: „Automatisch“ (Standard) oder eine der Specs der Klasse
  (z. B. Feral Bär / Feral Katze).
- Neu lesen bei `PLAYER_ENTERING_WORLD`, `TRAIT_CONFIG_UPDATED`, `ACTIVE_TALENT_GROUP_CHANGED`,
  `CHARACTER_POINTS_CHANGED`, `PLAYER_EQUIPMENT_CHANGED` (nur für Feral), entprellt.

### 5.2 Stapelgruppen

Laut [Wowhead: Consumables Stacking](https://www.wowhead.com/forever/guide/consumables-elixirs-stacking-overview-guide)
(Auszug in `research/wowhead/_stacking-overview.md`). Jedes Item hat einen oder mehrere **Effekte**; jeder
Effekt gehört zu genau einer Gruppe. Eine Gruppe nimmt einen aktiven Effekt auf.

| Gruppe | Art | Inhalt (Beispiele) |
|---|---|---|
| `FLASK` | Buff | alle Flasks |
| `STRENGTH`, `AGILITY`, `ATTACKPOWER`, `SPELLPOWER`, `HEALING`, `INTELLECT`, `SPIRIT`, `HEALTH`, `ARMOR`, `MANAREGEN`, `HEALTHREGEN`, `PHYSICAL`, `ENEMYDMG` | Buff (Elixier/Juju) | je ein Wert |
| `CRIT` | Buff | der +2 %-Krit-Teil von Mongoose, Grizzly, Owl, Sages, Whale |
| `SCHOOL_SHADOW`, `SCHOOL_FIRE`, `SCHOOL_FROST`, `SCHOOL_NATURE` | Buff | Schulelixiere, stapeln mit `SPELLPOWER` und untereinander |
| `FOOD` | Buff | ein Well-Fed-Buff |
| `CHILI` | Buff | Dragonbreath Chili, stapelt mit Food |
| `ALCOHOL` | Buff | ein Alkohol-Buff |
| `BLASTED` | Buff | ein Blasted-Lands-Buff |
| `WEAPON_MH`, `WEAPON_OH` | Waffe | Öl oder Stein pro Hand (Öle nur Haupthand/Zweihand) |
| `IMBUE_MH`, `IMBUE_OH` | Waffe | Gifte, Spellstone/Firestone, Imbue-Scrolls (nur Stäbe); stapeln mit Öl/Stein |
| `SCROLL` | Buff | Scroll of Protection, Cat Familiar |
| `POTION` | Vorrat, 2 min geteilter CD | alle Pots |
| `RUNE` | Vorrat, 2 min geteilter CD | Healthstones, Runen, Mana-Gems, Thistle Tea, Whipper Root, Night Dragon's Breath, Tea with Sugar |
| `EXPLOSIVE` | Vorrat, 1 min geteilter CD | Bomben, Granaten, Dynamit, Sapper |
| `AMMO` | Vorrat | Pfeile/Kugeln nach Fernkampfwaffe |

**Zeile ≠ Gruppe** (*Claude*, nach dem Builder-Check): Eine **Zeile** ist pro Spec definiert und deckt eine oder
mehrere Gruppen ab. Meist ist es genau eine. Zusammengelegt werden nur Gruppen, die dieselben Items füllen:
`AGILITY+CRIT` (Beweglichkeit + 2 % Krit, wie bei ElixirBoard für Rogue/Hunter/Feral) und `HEALTH+ARMOR` (Phalanx).
Schulelixiere stapeln untereinander und bekommen deshalb je eine eigene Zeile.

Regeln:
- **Mehrfach-Effekte:** Ein Item mit zwei Effekten (Mongoose = `AGILITY` + `CRIT`, Phalanx = `HEALTH` + `ARMOR`,
  Wicked Regeneration = `MANAREGEN` + `HEALTHREGEN`) erscheint in der **ersten Zeile der Spec**, die eine seiner
  Gruppen abdeckt (Reihenfolge der Zeilen in `Data/Specs.lua`). Bei einem Mage landet Grizzly so in der
  `CRIT`-Zeile, bei einem Warrior in der `STRENGTH`-Zeile. Es belegt immer alle seine Gruppen.
- **Zeilenstatus bei mehreren Gruppen:** grün, wenn alle Gruppen der Zeile belegt sind; gelb, wenn ein Item in der
  Tasche mindestens eine noch leere Gruppe der Zeile füllen würde.
- **Item gelb oder grau:** Ein Item zählt als „bereit“ nur, wenn es eine noch leere Gruppe **der Zeile, in der es
  steht,** füllt. Grizzly beim Mage mit aktivem Mongoose ist also nicht bereit (Tooltip: „Krit schon belegt“).
- **Konflikt** gibt es nur, wenn **alle** Effekte des Items schon von etwas anderem belegt sind. Ist nur ein Teil
  belegt (Grizzly bei aktivem Mongoose: `CRIT` belegt, `STRENGTH` frei), zeigt der Tooltip „Krit-Teil zählt nicht“,
  aber kein rotes Kreuz. Das ist der Kernfehler von ElixirBoard.
- **Gleiche Gruppe, anderes Item:** In der eigenen Zeile ist das kein Konflikt, sondern „Zeile ist belegt durch X“.
  Juju Power überschreibt Greater Strength laut Wowhead; beide sind `STRENGTH`.
- **Klassenbuffs** belegen die Gruppe: Arcane Intellect/Brilliance → `INTELLECT`, Divine Spirit/Prayer of Spirit →
  `SPIRIT`. Die Zeile ist dann grün mit dem Icon des Klassenbuffs.

### 5.3 Zeilen und Items pro Spec

- Die Zeilen und die Empfehlung jeder Zeile kommen aus dem Wowhead-Guide der Spec (Anhang A).
- **Alternativen** = weitere Items derselben Hauptgruppe, die zur Spec passen (Filter: Rolle, Waffenart,
  Schule, Ingenieurskunst), nach einer festen Güte-Reihenfolge pro Gruppe in `Data.lua`.
- Eine Zeile ohne passendes Item wird nicht gezeigt.
- **Optional** ist eine Eigenschaft einer **Zeile** (*Claude*). Jede Spec bekommt dieselben optionalen Zeilen,
  standardmäßig aus und in den Optionen einzeln zuschaltbar: `BLASTED`, `SITUATIONAL` (situative Pots: Schutz,
  Free/Living Action, Limited Invulnerability, Swiftness, Slaying, Dragonfire, Caustic Smog, Venomous Blood,
  Elemental Purging), `EXPLOSIVE`, `SCROLL`, `AMMO` (nur Jäger). `SITUATIONAL` ist eine eigene Zeile, teilt aber
  den Cooldown mit `POTION`: Die Cooldown-Spirale läuft in beiden Zeilen. AoE-Pots wie Dragonfire stehen nur dort,
  nicht in der normalen `POTION`-Zeile.
- **Waffenart:** Sharpening Stone nur bei Klingen, Weightstone nur bei stumpfen Waffen; Elemental Sharpening
  Stone bei beiden. Imbue-Scrolls nur bei Stab. Öle nur Haupthand/Zweihand. Die Off-Hand-Zeilen gibt es nur mit
  einer Waffe in der Nebenhand. Munition nach Bogen/Armbrust (Pfeile) bzw. Gewehr (Kugeln).
- **Ingenieurskunst:** Sapper, Dense Dynamite, Dark Iron Bomb, Thorium Grenade und Arcane Bomb nur für Ingenieure;
  EZ-Thro und SAF-T für alle.
- **Natural Flasks** wirken (+2 %) nur in Mount Hyjal, Hyjal Summit und Barrow Deeps; sonst nur +30 Ausdauer.
  Sie stehen wie im Guide sortiert, mit diesem Hinweis im Tooltip.

### 5.4 Status

Pro Zeile:
- **Grün (aktiv):** Die Gruppe ist belegt (eigener Buff, Klassenbuff, Waffen-Enchant). Bei Vorratszeilen: mindestens
  eins dabei.
- **Gelb (bereit):** Nicht aktiv, aber ein passendes Item in der Tasche, das nicht komplett im Konflikt steht.
- **Rot (fehlt):** Nichts aktiv, nichts dabei.

Pro Icon: Anzahl in der Tasche (mit Ladungen), grüner Rahmen wenn aktiv, Restzeit neben der Zeile, rotes Kreuz bei
vollem Konflikt, grau wenn nicht vorhanden, Cooldown-Spirale bei Vorratsgruppen.

**Buff-Erkennung:**
- Elixiere, Flasks, Jujus, Alkohol, Blasted, Scrolls: über die **Buff-Spell-ID**. Sie steht in `Data.lua` (aus dem
  Forever-Tooltip, vom Prüfskript gepflegt). Zur Laufzeit wird zusätzlich `C_Item.GetItemSpell` gefragt, falls die
  ID im Client abweicht.
- **Food:** Forever-Food benutzt einen gemeinsamen Ess-Spell („Nutritious Food“); der Buff danach ist ein eigener
  Well-Fed-Spell. Die Zeile ist aktiv bei jedem Well-Fed-Buff. Welcher es ist, erkennt Buffy an der Spell-ID, sobald
  sie bekannt ist (siehe Abschnitt 7). Bis dahin zeigt die Zeile „aktiv“ ohne Zuordnung zum Icon.
- **Waffe:** `GetWeaponEnchantInfo` (Haupt- und Nebenhand, Restzeit, Ladungen). Öl/Stein und Imbue sind getrennte
  Gruppen; welcher Enchant welches Items ist, sieht man über die Enchant-ID des Rückgabewerts. Wenn der Client
  nur einen Enchant pro Hand meldet, gilt die Hand als belegt durch „Waffenbuff“.

### 5.5 Benutzen

- Linksklick = `type="item"`, wie aus der Tasche. Öle, Steine, Gifte und Scrolls öffnen den Ziel-Cursor; Buffy
  setzt bei Haupt-/Nebenhand-Zeilen `target-slot` 16 bzw. 17, so dass der Klick direkt die richtige Waffe trifft.
- Rechtsklick = Item für die kompakte Ansicht pinnen bzw. lösen (nicht secure).
- Im Kampf: Klicks funktionieren, aber Buffy baut das Board nicht um. Änderungen werden nach dem Kampf angewendet.

### 5.6 Anzeigen und Ausblenden

- Manuell: Minimap-Button (Linksklick auf/zu, Rechtsklick Optionen), `/buffy`, Keybinding.
- **Automatisch** (jede Option einzeln abschaltbar, alle standardmäßig an):
  - beim Betreten einer Raid-Instanz,
  - bei einem Ready-Check (`READY_CHECK`),
  - schließt beim Kampfbeginn (`PLAYER_REGEN_DISABLED`), aber nur wenn Buffy sich selbst geöffnet hat, und
    höchstens außerhalb des Lockdowns (das Schließen wird vor dem Lockdown ausgelöst oder nach dem Kampf
    nachgeholt).
- Hat der Spieler es von Hand geöffnet, bleibt es offen.

### 5.7 Ansichten

- **Groß:** Status · Gruppenname · Icons (Empfehlung zuerst) · Restzeit. Breite passt sich der längsten Zeile an.
- **Kompakt:** Status · ein Icon (gepinntes, sonst das beste vorhandene, sonst das beste überhaupt) · Restzeit.
- Umschalten mit dem Pfeil oben rechts; die obere rechte Ecke bleibt dabei stehen.
- Fenster verschiebbar, sperrbar, Skalierung einstellbar, Position pro Charakter.

### 5.8 Optionen

Fenster wie GuildY (`ButtonFrameTemplate`, Tabs oben, Widget-Toolkit `UI/Widgets.lua`, EllesmereUI-Skin wenn
vorhanden):
- **Allgemein:** Spec (Automatisch / feste Spec), automatisch zeigen (Raid, Ready-Check, beim Pull schließen),
  Minimap-Button, Sprache (Auto/enUS/deDE), Skalierung, Fenster sperren, Position zurücksetzen.
- **Zeilen:** jede Zeile der aktuellen Spec an/aus; optionale Gruppen zuschalten (situative Pots, Sprengstoffe,
  Blasted Lands, Scrolls, Munition); „nur zeigen, was ich dabei habe“ (nie / nur im Raid / immer).
- **FAQ:** warum ein Item fehlt, was „Krit-Teil zählt nicht“ heißt, Natural Flasks nur in Raidzonen.

### 5.9 Befehle

`/buffy` (auf/zu), `/buffy options`, `/buffy reset` (Position), `/buffy debug` (Klasse, erkannte Punkte pro Baum,
Spec, aktive Auren mit Spell-IDs, Waffen-Enchants mit Enchant-IDs), `/buffy scan` (Consumables in der Tasche, die
Buffy nicht kennt, mit ID).

## 6. Aufbau (Ansatz A)

```
Buffy/
  Buffy.toc
  Locales/enUS.lua, deDE.lua, Locales.lua
  Data/Items.lua        Items: id, Name (Kommentar), Effekte (Gruppe + Buff-Spell-ID), Filter
  Data/Groups.lua       Gruppen, Art, Güte-Reihenfolge, Klassenbuffs
  Data/Specs.lua        28 Specs: Zeilen + Empfehlungen, Quelle (Wowhead-Link)
  Core/Spec.lua         reine Logik: Punkte → Spec (aus GuildY Core/Talents.Decide)
  Core/Board.lua        reine Logik: Zustand → Zeilen/Icons/Status/Konflikte
  Game/Talents.lua      Talentpunkte lesen (aus GuildY Game/Talents.lua, gekürzt)
  Game/State.lua        Auren, Taschen, Waffen-Enchants, Ausrüstung, Berufe, Zone lesen
  Game/Events.lua       Events, Entprellen, Auto-Show
  UI/Widgets.lua, UI/Skin.lua   aus GuildY
  UI/Board.lua          großes und kompaktes Board, Secure-Buttons
  UI/Options.lua        Optionsfenster
  UI/Minimap.lua        Minimap-Button (LibDBIcon oder eigener, Builder entscheidet)
tests/                  luajit, Muster wie GuildY tests/lib.lua + run.lua
tools/verify_items.py   prüft Data/Items.lua gegen nether.wowhead.com/forever/tooltip/item/<id>
research/               Wowhead-Auszüge, item-verification.json (Stand 2026-12-14)
```

- `Core/*` hat keine WoW-Aufrufe; alles Spielabhängige kommt als Zustandstabelle herein. Tests decken ab:
  Spec-Entscheidung (inkl. Gleichstand, < 5 Punkte, Feral), jede Stapelregel aus 5.2, Status aus 5.4,
  Filter aus 5.3, alle 28 Specs ergeben nicht-leere Boards nur mit existierenden Items.
- `tools/verify_items.py`: für jedes Item Name und Use-Spell gegen Forever-Tooltip; Fehler, wenn der Name nicht
  passt, das Item fehlt oder die Buff-Spell-ID abweicht. Höflich (Pause zwischen Abrufen), nutzt `curl_cffi`
  wie Svens WoWheadScraper. Läuft vor jedem Release.

## 7. Dem Builder überlassen

- Minimap: LibDBIcon (wie ElixirBoard) oder eigener Button.
- Genaue Pixelmaße, Schriften, Farben im Rahmen von GuildYs Toolkit und der Screenshots.
- **Well-Fed-Spell-IDs** von Forever: über `/buffy debug` im Spiel ermitteln (Sven isst einmal pro Food-Typ) oder
  über Wowhead-Spellseiten der Ess-Spells (`nether.wowhead.com/forever/tooltip/spell/<id>`) herausfinden und in
  `Data/Items.lua` eintragen. Bis dahin gilt die Fallback-Regel aus 5.4.
- **Enchant-IDs der Waffenbuffs** (Öle, Steine, Gifte, Spellstone/Firestone, Scrolls) für die Zuordnung zum Icon:
  gleiches Vorgehen.
- Ob `GetWeaponEnchantInfo` in Forever Öl und Imbue auf derselben Hand getrennt meldet: im Spiel prüfen; davon
  hängt ab, ob `WEAPON_*` und `IMBUE_*` getrennt grün werden können.
- Güte-Reihenfolge innerhalb einer Gruppe, wo kein Guide eine nennt: nach Effektstärke aus dem Tooltip.

## Anhang A – Zeilen pro Spec (aus den Wowhead-Forever-Guides, Stand 2026-12-14)

Schreibweise: **Gruppe:** Empfehlung (› weitere Empfehlungen aus dem Guide). Alternativen derselben Gruppe kommen
nach 5.3 automatisch dazu. *(opt)* = optionale Gruppe, standardmäßig aus. Quelle je Spec:
`https://www.wowhead.com/forever/guide/classes/<klasse>/<spec>/enchants-consumables-pve-<rolle>`, Auszüge in
`research/wowhead/`. *Claude:* markiert eigene Entscheidungen, wo der Guide schweigt oder widerspricht.
`BLASTED`, situative Pots, `EXPLOSIVE`, `SCROLL` und `AMMO` sind überall optional (5.3), auch wo die Tabelle sie
ohne *(opt)* nennt; die Tabelle legt dann nur die Reihenfolge fest. `SCHOOL_NATURE/FIRE/SHADOW` bei Enhancement sind
drei Zeilen.

**Leben und Lebensregeneration bei allen Specs (Sven, 2026-12-15):** Die Guides sind von Klasse zu Klasse uneinheitlich.
Jede Spec hat deshalb HEALTH (oder HEALTH/ARMOR) und HEALTHREGEN: Major Troll's Blood (20 alle 5 s, Rezept
erst mit Zul'Gurub) › Troll's Blood (12). Das ersetzt die Angaben dazu in der Tabelle unten, auch „Fury ohne HEALTHREGEN“.

**Noch nicht erhältlich (Sven, 2026-12-15):** Items aus Zul'Gurub und vom Zandalari-Ruf (`later` in `Data/Items.lua`)
zeigt das Board erst, wenn man eins dabei oder aktiv hat.

**Zweite Quelle wowsims (Sven, 2026-12-15):** Die Voreinstellungen von `wowsims/forever` (`ui/specs/*/presets.ts`, MIT)
füllen Lücken der Guides. Sie sind von Hand gewählt, kein errechnetes Optimum; für sieben Specs gibt es dort keine.

**CRIT bei Castern und Heilern (Sven, 2026-12-15):** Mongoose steht immer vorne, dahinter die Elixiere aus dem Guide.
Intelligenz- und Willenskraft-Elixiere stapeln nicht mit Arcane Intellect und Divine Spirit, im Raid bleibt nur der Krit.
Elemental bekommt dafür eine CRIT-Zeile (Guide: „Cheapest Option“).

**Magier und Priester in der Gruppe (Sven, 2026-12-15):** Ohne Magier lohnen sich Intelligenz-Elixiere, ohne Priester
Willenskraft-Elixiere. `State.Read().group` nennt die Klassen der anderen; `buffedBy` in `Data/Groups.lua` sagt, wer den
Buff bringt (auch der Spieler selbst). Ist die Klasse da, entfällt die Zeile INTELLECT bzw. SPIRIT. Fehlt sie, steht in
CRIT das passende Krit-Elixier vorne, Willenskraft vor Intelligenz: Sages/Whale plus Greater Intellect geben je 25, Owl
plus Greater Spirit nur 25 und 18. Die Krit-Elixiere stehen auch in der Zeile ihres Werts (SPIRIT, INTELLECT). Läuft der Buff von außerhalb der Gruppe, zählt er wie bisher.

**Eine Liste für alle Heiler, eine für alle Tanks (Sven, 2026-12-15):** `HEALER` und `TANK` in `Data/Specs.lua` sind
vollständig und ersetzen die Tabelle unten für diese acht Specs. Tanks unterscheiden sich nur in Wut/Mana, Waffe und beim
Paladin Zauberkraft und Heiligmacht. Flask bei allen Tanks: Titans vor Natural Precision (so Paladin- und Bären-Guide;
der Krieger-Guide nennt Natural Precision zuerst).

**Gemeinsame Bausteine**
- *Str-Nahkampf:* STRENGTH: Juju Power › Greater Strength › Grizzly · AGILITY: Mongoose › Greater Agility ›
  Cunning · ATTACKPOWER: Juju Might › Winterfall Firewater › Distilled Firewater · HEALTH/ARMOR: Phalanx ›
  Greater Fortitude / Greater Defense · PHYSICAL: Elixir of Minor Force › Bogling Root
- *Caster-Basis:* FLASK: Supreme Power · SPELLPOWER: Greater Arcane › Arcane · FOOD: Lobster Stew = Baked Salmon ·
  WEAPON_MH: Wizard Oil (› Brilliant Wizard Oil) · POTION: Major Spellblasting › Major Mana · RUNE: Demonic Rune =
  Dark Rune, Major Healthstone
- *Heiler-Basis:* FLASK: Distilled Wisdom (Resto: › Natural Aggression › Natural Swiftness) · HEALING: Greater Cleric's ·
  MANAREGEN: Greater Mageblood · FOOD: Sage's Tea › Wicked Smoothie · WEAPON_MH: Lesser Mana Oil › Wizard Oil ·
  POTION: Major Mana › Major Mender's · RUNE: Dark Rune = Demonic Rune
- *Vorrat (opt):* EXPLOSIVE: Goblin Sapper Charge › Dense Dynamite › SAF-T Clever Dynamite › EZ-Thro Dark Bomb ›
  Ez-Thro Dynamite II · situative POTION: Free Action, Limited Invulnerability, Living Action, Swiftness,
  Greater X Protection, Demon/Beast Slaying, Dragonfire, Caustic Smog, Venomous Blood, Elemental Purging (Caster)

| Spec | Zeilen |
|---|---|
| Warrior Arms | FLASK: Titans · Str-Nahkampf · HEALTHREGEN: Troll's Blood · FOOD: Smoked Desert Dumplings › Bear Bruscitti › Steaming Stag Steak · CHILI · ALCOHOL: Rumsey Rum Black Label › Warmed Rumsey Rum › Gordok Green Grog · WEAPON_MH/OH: Dense Sharpening/Weightstone › Frost/Shadow Oil · BLASTED: R.O.I.D.S. › Scorpok · POTION: Mighty Rage › Great Rage › Major Frenzy · RUNE: Major Healthstone › Whipper Root Tuber › Tea with Sugar |
| Warrior Fury | wie Arms ohne HEALTHREGEN |
| Warrior Prot | FLASK: Natural Precision › Titans (› Chromatic, opt) · Str-Nahkampf · ENEMYDMG: Gift of Arthas · HEALTHREGEN: Troll's Blood · FOOD: Clam Linguine › Savory Turtle Stew › Str-Food · CHILI · ALCOHOL: Rumsey Black Label · BLASTED: Lung Juice › Scorpok › R.O.I.D.S. · WEAPON: wie Arms · POTION: Greater Stoneshield › Mighty Rage › Major Healing · RUNE: Healthstone › Whipper Root |
| Paladin Holy | Heiler-Basis · CRIT: Owl · (kein Alkohol im Guide) |
| Paladin Prot | FLASK: Titans › Natural Precision › Supreme Power · SPELLPOWER: Greater Arcane · SCHOOL_FIRE: Elixir of Holy Power (21546, laut Stacking-Guide Feuer) · Str-Nahkampf · ENEMYDMG: Gift of Arthas · MANAREGEN: Greater Mageblood › Wicked Regeneration · FOOD: Clam Linguine/Turtle Stew › Lobster Stew/Baked Salmon · CHILI · ALCOHOL: Rumsey · BLASTED: Lung Juice › Scorpok › R.O.I.D.S. · WEAPON_MH: Frost Oil › Shadow Oil › Wizard Oil · POTION: Greater Stoneshield › Major Mana › Major Spellblasting › Major Healing · RUNE: Healthstone › Dark/Demonic Rune |
| Paladin Ret | FLASK: Supreme Power · SPELLPOWER: Greater Arcane · SCHOOL_FIRE: Elixir of Holy Power · AGILITY+CRIT: Mongoose · HEALTH/ARMOR: Phalanx · STRENGTH: Juju Power · ATTACKPOWER: Juju Might › Winterfall · WEAPON_MH: Shadow Oil › Brilliant Wizard Oil · FOOD: Lobster Stew/Baked Salmon · CHILI · ALCOHOL: Rumsey › Gordok Green Grog · BLASTED: R.O.I.D.S. › Scorpok › Cerebral Cortex · POTION: Major Spellblasting › Major Healing › Major Mana · RUNE: Demonic/Dark Rune, Healthstone |
| Hunter BM / MM | FLASK: Natural Aggression › Distilled Wisdom · AGILITY+CRIT: Mongoose · ATTACKPOWER: Juju Might · MANAREGEN: Greater Mageblood · HEALTH: Greater Fortitude · INTELLECT: Greater Intellect (Hinweis: nicht mit Arcane Intellect) · BLASTED: Scorpok · POTION: Major Frenzy › Major Mana · RUNE: Demonic Rune · WEAPON_MH: Lesser Mana Oil · FOOD: Swiftstrike Steak · CHILI · AMMO (opt): Swiftfeather Arrow / Swiftstrike Shot · EXPLOSIVE (opt): Ez-Thro Dynamite II › Sapper |
| Hunter Survival | wie BM, dazu STRENGTH: Greater Strength · FLASK: Natural Aggression › Natural Precision › Distilled Wisdom · WEAPON_MH/OH: Dense Sharpening Stone |
| Rogue (alle drei) | AGILITY+CRIT: Mongoose › Greater Agility · STRENGTH: Juju Power › Greater Strength · ATTACKPOWER: Juju Might › Winterfall › Distilled · BLASTED: Scorpok › R.O.I.D.S. · FLASK: Natural Precision › Natural Aggression › Natural Accuracy › Natural Swiftness › Titans · FOOD: Poached Sunscale Salmon = Mightfish Steak (+40 AP in Forever) › Flank au Poivre = Swiftstrike Steak · CHILI · IMBUE_MH: Instant Poison VI · IMBUE_OH: Deadly Poison IV (› V) · POTION: Major Frenzy › Dragonfire › Caustic Smog · HEALTH: Greater Fortitude › Phalanx · RUNE: Thistle Tea › Healthstone · WEAPON_MH/OH: Dense Sharpening/Weightstone (stapeln mit Giften; aus wowsims, Sven 2026-12-15) |
| Priest Disc / Holy | Heiler-Basis · CRIT: Whale (Disc: › Sages › Owl) · WEAPON_MH: Lesser Mana Oil › Lesser Wizard Oil · ALCOHOL: Kreeg's Stout Beatdown |
| Priest Shadow | Caster-Basis · SCHOOL_SHADOW: Shadow Power · CRIT: Owl · MANAREGEN: Greater Mageblood · HEALTH: Greater Fortitude |
| Shaman Elemental | Caster-Basis · SCHOOL_NATURE: Nature Power · SCHOOL_FIRE: Fire Power · MANAREGEN: Greater Mageblood · INTELLECT: Greater Intellect · SPIRIT: Greater Spirit · BLASTED: Cerebral Cortex |
| Shaman Enhancement | FLASK: Supreme Power · AGILITY+CRIT: Mongoose · STRENGTH: Greater Strength › Juju Power · SPELLPOWER: Greater Arcane · HEALTH/ARMOR: Phalanx · MANAREGEN: Greater Mageblood · ATTACKPOWER: Winterfall › Distilled › Juju Might · BLASTED: R.O.I.D.S. · SCHOOL_NATURE/FIRE/SHADOW: Nature › Fire › Shadow Power · POTION: Major Mana · RUNE: Demonic/Dark Rune · WEAPON_MH: Shadow Oil · FOOD: Bat Hachee · CHILI |
| Shaman Resto | Heiler-Basis · CRIT: Sages › Whale · HEALTH/ARMOR: Phalanx · HEALTHREGEN: Troll's Blood · ALCOHOL: Kreeg's › Rumsey · BLASTED: Gizzard Gum › Cerebral Cortex · RUNE: › Night Dragon's Breath |
| Mage Arcane | Caster-Basis · SCHOOL_FIRE: Fire Power (so im Guide) · CRIT: Sages › Grizzly › Owl › Whale › Mongoose (billigstes) · MANAREGEN: Greater Mageblood · BLASTED: Cerebral Cortex · HEALTH/ARMOR: Phalanx › Greater Fortitude · IMBUE_MH (Stab): Scroll of Imbue Precision · SCROLL (opt): Protection IV, Cat Familiar · RUNE: Mana Ruby › Citrine › Jade › Agate, Dark/Demonic Rune, Healthstone · POTION: Major Mana › Elemental Purging › Spellblasting |
| Mage Fire | wie Arcane, IMBUE_MH (Stab): Scroll of Imbue Greater Flame |
| Mage Frost | wie Arcane, SCHOOL_FROST: Frost Power statt Fire Power, ohne BLASTED; POTION dazu Swiftness, Invisibility (opt) |
| Warlock Affliction | Caster-Basis · SCHOOL_SHADOW: Shadow Power · CRIT: Owl · IMBUE_MH: Major Spellstone · MANAREGEN: Greater Mageblood · BLASTED: Cerebral Cortex · HEALTH: Greater Fortitude · EXPLOSIVE (opt): Ez-Thro Dynamite II › Sapper › Dense Dynamite |
| Warlock Demonology | wie Affliction, dazu SCHOOL_FIRE: Fire Power; IMBUE_MH: Spellstone › Firestone |
| Warlock Destruction | wie Demonology; IMBUE_MH: Major Firestone |
| Druid Balance | Caster-Basis · FLASK: Supreme Power › Natural Accuracy › Natural Aggression · SCHOOL_NATURE: Nature Power · CRIT: Owl › Sages › Whale · MANAREGEN: Greater Mageblood · INTELLECT: Greater Intellect · FOOD: Baked Salmon › Soaring Pamplona |
| Druid Feral Katze | POTION: Mighty Rage › Major Mana › Major Frenzy · RUNE: Thistle Tea › Demonic Rune › Healthstone › Dark Rune › Whipper Root · AGILITY+CRIT: Mongoose › Greater Agility · STRENGTH: Juju Power › Greater Strength · ATTACKPOWER: Juju Might › Winterfall · MANAREGEN: Greater Mageblood › Mageblood · HEALTH: Phalanx › Greater Fortitude · WEAPON_MH: Dense Weightstone/Sharpening (skaliert in Forever mit Feral) › Frost Oil · FOOD: Swiftstrike Steak › Flank au Poivre › Str-Food · ALCOHOL: Kreeg's › Rumsey › Gordok · BLASTED: Scorpok › R.O.I.D.S. · ENEMYDMG: Gift of Arthas · CHILI |
| Druid Feral Bär | wie Warrior Prot, dazu MANAREGEN: Greater Mageblood › Wicked Regeneration; FLASK: Titans › Natural Precision; RUNE dazu Thistle Tea, Dark/Demonic Rune |
| Druid Resto | wie Shaman Resto, CRIT: Sages › Whale; FOOD: Sage's Tea › Wicked Smoothie |

Bewusst **nicht** aufgenommen: Zanza (gibt es in Forever nicht), Elixir of the Sages 13447 (Classic, nur in einem
Guide erwähnt), Sweetpaw Jam (nur Laufgeschwindigkeit in Hyjal), Blessed Sunfruit, Target Dummy, Love Fool,
Goblin Glider, Rocket Boots, Jumper Cables (Werkzeuge, keine Buffs).
