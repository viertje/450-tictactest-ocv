Version: X.Y.Z
Umgebung: staging
Abnahmedatum: JJJJ-MM-TT
Testende Person: Name
Entscheid: freigegeben | freigegeben mit Auflagen | abgelehnt
Widerruf:

<!--
Vorlage für ein Abnahmeprotokoll. Kopieren nach docs/abnahme/<Version>.md (z. B. 1.2.0.md).

Die ersten Zeilen sind maschinenlesbar. Die Pipeline (scripts/check-release-protocol.sh,
Workflow "Deploy") liest sie von main und blockiert prod, wenn:
  - die Datei fehlt,
  - "Entscheid:" nicht "freigegeben" oder "freigegeben mit Auflagen" ist (genau ein Wert, ohne die anderen),
  - "Widerruf:" nicht leer ist,
  - "Abnahmedatum:" bei einer Promotion älter als 7 Tage ist (nicht bei einem Rollback).
Eine Zeile pro Schlüssel, Schlüssel am Zeilenanfang, nur die erste Zeile je Schlüssel zählt.

"Widerruf:" bleibt leer. Wird von diesem Release auf eine ältere Version zurückgesetzt, wird hier
Datum und Grund eingetragen (z. B. "Widerruf: 2026-12-20 Spielende können nicht mehr verbinden").
Danach kann der Release weder befördert noch als Rollback-Ziel verwendet werden.

Dieses Protokoll wird per Pull Request (oder im Notfall mit einem Commit nur dieser Datei) nach
main gebracht. Der Link zum Protokoll steht in der Zusammenfassung des Laufs "Deploy".
-->

# Abnahmeprotokoll TicTacTest vX.Y.Z

## 1. Grundlagen

| | |
|---|---|
| Release | [vX.Y.Z](https://github.com/viertje/450-tictactest-ocv/releases/tag/vX.Y.Z) |
| Umgebung | staging, URL: |
| Zustand von staging | Backend X.Y.Z, Frontend X.Y.Z (aus dem Lauf "Deploy" ersichtlich) |
| Testende Person | |
| Dauer der Abnahme | |
| Release erstellt von | |

## 2. Automatisierte Gates (G1 bis G3)

| Gate | Nachweis (Link) | Ergebnis |
|---|---|---|
| G1 Build und Tests | Lauf `Build`: | |
| G1 Mutation Coverage | Lauf `Mutation testing`: | |
| G2/G3 Release, Smoke-Tests | Lauf `Release`: | |
| G3 Umgebungsprüfungen staging | Artifact `environment-test-report-staging-X.Y.Z`: | |

## 3. Testfälle der Abnahme

| ID | Testziel | Erwartetes Ergebnis | Tatsächliches Ergebnis | bestanden / nicht bestanden |
|---|---|---|---|---|
| AB-01 | | | | |

## 4. Gefundene Fehler

| Nr. | Beschreibung | Klasse (kritisch / hoch / mittel / gering) | Folge |
|---|---|---|---|
| | | | |

## 5. Validierung

Rückmeldungen aus Dogfooding und Beta-Tests (Verweis auf Issues, Zusammenfassung):

## 6. Freigabeentscheid

Entscheid: siehe Kopfzeile. Begründung:

Auflagen (nur bei «freigegeben mit Auflagen», mit Frist):
