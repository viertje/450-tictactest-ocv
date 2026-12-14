# Changelog

Alle relevanten Änderungen an TicTacTest. Format und Versionierung: siehe `RELEASE.md`.

## 1.2.0 - 2026-12-14

### Added
- Frontend: Auf staging zeigt die Seite den Hinweis «STAGING – Testumgebung, nicht das echte Spiel»; auf prod erscheint er nicht (`config.js` enthält den Namen der Umgebung)
- Umgebungsprüfungen als eigener Gradle-Task `environmentTest` (Testziele TZ-U01 bis TZ-U05: Port 22, Frontend zeigt auf die Web-Konsole der eigenen Umgebung, kein staging-Hinweis und keine Debug-Ausgaben auf prod); nicht Teil von `./gradlew build`
- Smoke-Tests nach jedem Deployment (Backend- und Frontend-Version, Web-Konsole erreichbar), Prüfsumme des Jars auf der Instanz
- Promotion nach prod mit Quality Gates und Freigabe: Workflow `Deploy` für `prod` prüft das Abnahmeprotokoll (`docs/abnahme/<Version>.md`), dass staging dieselben Artefakte betreibt, und wartet auf die Freigabe im GitHub Environment `prod`
- Hotfix-Releases: Tags auf dem Branch `hotfix-<Version>` werden akzeptiert; Anleitung in `docs/deployment.md`
- Testkonzept 0.5: Tests pro Umgebung, Quality Gates, Fehlerklassen, Freigabe, Rollback, Kapazität

### Changed
- Änderungserkennung: Beim Deployment wird pro Teil (Backend, Frontend) mit der Version verglichen, die in der Zielumgebung läuft, nicht mit dem vorherigen Release-Tag; Änderungen unter `src/test/` zählen nicht mehr als Backend-Änderung
- Workflow `Deploy`: Eingabe `parts` (auto, all, backend, frontend) und `rollback`; Releases werden immer über diesen Workflow nach staging deployt
- Infrastruktur: `config.js` enthält `environment`, Output `CONSOLE_URL` für die GitHub-Variablen (benötigt `tofu apply` in `staging` und `prod`)

## 1.1.5 - 2026-12-08

### Added
- Zweite Umgebung `prod` neben `staging`: gleiche OpenTofu-Konfiguration (Modul unter `infra/modules/tictactest`, eine Umgebung pro Ordner unter `infra/envs/`), getrennter State
- GitHub Environments `staging` und `prod` mit eigenen Variablen; Workflow `Show environment` zeigt die Werte pro Umgebung

### Changed
- Release-Deployment: Ein Release wird automatisch in das GitHub Environment `staging` deployt; der Workflow `Deploy` kann von Hand für `staging` oder `prod` gestartet werden
- `scripts/deploy-manual.ps1` und `scripts/set-github-variables.ps1` verlangen bzw. unterstützen die Umgebung

## 1.1.4 - 2026-11-25

### Changed
- Backend: Begrüssung beim Start des Spiels

## 1.1.3 - 2026-11-25

### Changed
- Frontend: Seitentitel erweitert

## 1.1.2 - 2026-11-24

### Changed
- Frontend: Seitentitel angepasst

## 1.1.1 - 2026-11-24

### Changed
- Frontend: neue Akzentfarbe

## 1.1.0 - 2026-11-18

### Added
- Web-Konsole-Frontend (`frontend/`) und Release-Asset `tictactest-frontend-1.1.0.zip`

## 1.0.1 - 2026-10-20

### Fixed
- Ungültige Eingaben (z. B. Buchstaben statt einer Zahl) beenden das Spiel nicht mehr mit einem Absturz; es wird erneut nach einem Feld gefragt
- Mehrere `HumanPlayer` teilen sich einen gemeinsamen `Scanner`, damit keine Eingaben verloren gehen

### Added
- End-to-End-Tests, die ganze Spiele über simulierte Konsoleneingabe durchspielen

## 1.0.0 - 2026-10-20

### Added
- Erste veröffentlichte Version: TicTacToe als Konsolenspiel, als ausführbares JAR (`java -jar tictactest-1.0.0.jar`, benötigt Java 25 oder neuer)
- Zwei Spielertypen: `HumanPlayer` (Eingabe über die Konsole) und `GreedyPlayer`
- Automatisierte Tests (JUnit, AssertJ, parametrisierte Tests) mit JaCoCo-Coverage-Report
- Mutation Testing mit PIT
- CI-Pipeline mit GitHub Actions in einem versionierten Dev-Container-Image (GHCR)
- Zeitlicher Verlauf der Testabdeckung auf GitHub Pages
- Release-Prozess: Release nur per Git-Tag, JAR als GitHub Release
