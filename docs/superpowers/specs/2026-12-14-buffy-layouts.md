# Buffy – Layouts (kurzes Design)

Stand: 2026-12-14 · Wunsch von Sven: mehr Layout-Optionen, weniger schwarzer Hintergrund, ein Layout-Schalter wie in
Cooldowny.

## Entschieden (Sven)

- **Drei Layouts:** groß (Zeilen mit Namen und allen Icons), Spalte (Status · ein Icon · Restzeit, wie ElixirBoard),
  **Leiste** (ein Icon pro Zeile nebeneinander, Status klein in der Ecke, Restzeit darunter).
- **Layout-Tab** im Optionsfenster wie bei Cooldowny: Karten mit Vorschau, Klick wählt das Layout, darunter die
  Einstellungen.

## Einstellungen (Claude)

- Für alle Layouts: Größe (wandert aus „Allgemein“ hierher), **Hintergrund-Deckkraft 0–100 %** (Standard 95),
  **Rahmen an/aus** (Standard an).
- Pro Layout: **Icon-Größe** 20–44 px (Standard groß 30, Spalte 32, Leiste 32); groß: **Zeilennamen an/aus**;
  Spalte und Leiste: **Restzeit an/aus**.
- Der Pfeil am Board wechselt zwischen groß und dem zuletzt gewählten kleinen Layout (Spalte oder Leiste).
- Alte Einstellung `compact = true` wird zu Layout „Spalte“.

## Aufbau (Claude)

- `Core/Layout.lua`, rein: `Layout.Compute(layout, rows, opts)` liefert Größe des Boards und die Lage jedes
  Statussymbols, Namens, Icons und jeder Restzeit. Getestet mit luajit.
- `UI/Board.lua` zeichnet nach dieser Rechnung (nur außerhalb des Kampfes), Deckkraft und Rahmen über die
  Backdrop-Farben.
- Die Vorschau-Karten zeichnen dieselbe Rechnung mit einfachen Texturen (keine Secure-Buttons), mit den Zeilen
  der aktuellen Spec, verkleinert auf die Karte.
