# Testkonzept TicTacTest

## 1. Einleitung

| Feld | Wert |
|---|---|
| Projekt | TicTacTest (`450-tictactest-ocv`) |
| Repository | https://github.com/viertje/450-tictactest-ocv |
| Modul | M450 – Applikationen testen |
| Autor | Olivier |
| Reviewer / Auftraggeber | Dominik Berner (`bernedom`), Lehrperson |
| Version Testkonzept | 0.5 |
| Stand | 14.12.2026 |
| Referenzstand Code | Branch `main`, Stand 14.12.2026 |
| Umgebungskonzept | [`environments.md`](environments.md) (Auftrag 324-1): Umgebungsmatrix, Promotion-Ablauf, Szenarien |

**Kurzbeschreibung:** TicTacTest ist eine Konsolenanwendung, die ein Tic-Tac-Toe-Spiel
zwischen zwei Spielern austrägt. Das Spielbrett ist ein flaches Array mit neun Feldern
(`Stone[9]`, Index = Zeile * 3 + Spalte). Die Spiellogik liegt in `TicTacToeMain`, die
Spieler (`HumanPlayer`, `GreedyPlayer`, `PerfectPlayer`) implementieren das Interface
`TicTacToePlayer`.

**Scope:** Dieses Dokument beschreibt den **IST-Zustand** der Testpraxis im Repository.
Es hält fest, was heute tatsächlich vorhanden ist, und weist Lücken in Abschnitt 8 offen aus.
Seit Version 0.5 legt es zusätzlich fest (**SOLL**), welche Tests auf welcher Umgebung laufen,
unter welchen Bedingungen ein Release in die nächste Stufe darf und wer das entscheidet
(Abschnitte 6 und 10 bis 13). Die Umgebungen, den Promotion-Ablauf und die Szenarien beschreibt
dieses Dokument bewusst nicht noch einmal: Dafür gilt [`environments.md`](environments.md). Wo
dort ein Entscheidungspunkt steht, nennt dieses Dokument die Kriterien dafür.

### Änderungshistorie

| Version | Datum | Autor | Änderung |
|---|---|---|---|
| 0.5 | 14.12.2026 | Olivier | Erweiterung auf mehrere Umgebungen (Auftrag 450-1): Tests pro Umgebung (Abschnitt 6), Quality Gates mit Fehlerklassifikation (10), Freigabe nach prod (11), Rollback (12), Kapazität (13); neue Testziele TZ-S, TZ-U, TZ-R, TZ-A, TZ-V, TZ-N; Verweis auf `environments.md` |
| 0.4 | 23.10.2026 | Olivier | Aktualisierung auf den IST-Zustand (Coverage-Gate, PIT, E2E-Tests, `PerfectPlayer`, ArchUnit), Kürzung |
| 0.1 bis 0.3 | Oktober 2026 | Olivier | frühere Fassungen, siehe Git-Historie von `docs/Testkonzept.md` |

---

## 2. Testziele

Die Testziele sind nummeriert, damit die Testfälle in Abschnitt 7 darauf verweisen können.

| ID | Testziel |
|---|---|
| TZ-01 | Die Gewinnerkennung erkennt alle acht Gewinnlinien (3 Zeilen, 3 Spalten, 2 Diagonalen). |
| TZ-02 | Die Gewinnerkennung meldet keinen Gewinn bei unvollständigen, unterbrochenen oder durch den Gegner blockierten Linien. |
| TZ-03 | Die Gewinnregel gilt für beide Farben gleich, und ein Gewinn einer Farbe ist nie ein Gewinn der Gegenfarbe. |
| TZ-04 | Ungültige Spielzüge und ungültige Aufrufe führen zu definiertem Fehlerverhalten (Exception mit aussagekräftiger Meldung). |
| TZ-05 | Ein vollständiger Spielablauf liefert ein korrektes Resultat: Gewinnfarbe oder `null` bei Unentschieden. |
| TZ-06 | Der `GreedyPlayer` wählt deterministisch das erste freie Feld und meldet ein volles Brett als Fehler. |
| TZ-07 | Die Kernfunktionen bleiben bei Änderungen stabil (Regression), da die Testsuite jederzeit wiederholbar ist. |
| TZ-08 | Die textuelle Darstellung des Bretts (`toString`) zeigt für jedes Feld den korrekten Inhalt. |
| TZ-09 | Der `PerfectPlayer` verliert nie, gewinnt sofort, wenn möglich, und blockiert sonst einen drohenden Gewinn des Gegners. |
| TZ-10 | Der `HumanPlayer` bleibt bei Fehleingaben (Text, leere Zeile, Zahl, die kein gültiger `int` ist, Steuerzeichen) handlungsfähig und fragt erneut. Eine gültige Zahl ausserhalb von 0 bis 8 oder ein besetztes Feld beendet die Partie bewusst (TZ-04). |
| TZ-11 | Architekturregeln bleiben eingehalten: Alle Klassen im Paket `players` implementieren `TicTacToePlayer`, und nur der `HumanPlayer` liest von `System.in`. |
| TZ-R01 | Ein Release ist nachvollziehbar: Der Tag liegt auf einem geprüften Stand (`main` oder `hotfix-*`), der Changelog beschreibt ihn, und die Versionsnummer folgt SemVer. |
| TZ-S01 | Nach einem Deployment meldet das Backend (Versionsabfrage) genau die deployte Version. *(Smoke-Test)* |
| TZ-S02 | Nach einem Deployment ist das Frontend erreichbar, `version.txt` nennt die erwartete Version, und `config.js` enthält die Konsolen-URL. *(Smoke-Test)* |
| TZ-S03 | Nach einem Deployment ist die Web-Konsole erreichbar. *(Smoke-Test)* |
| TZ-U01 | Auf prod ist Port 22 von aussen nicht erreichbar. *(Umgebungsprüfung)* |
| TZ-U02 | Das Frontend verwendet die Web-Konsole und die Versionsabfrage der eigenen Umgebung (das prod-Frontend zeigt nicht auf staging und umgekehrt). *(Umgebungsprüfung)* |
| TZ-U03 | Auf staging ist der STAGING-Hinweis sichtbar. *(Umgebungsprüfung)* |
| TZ-U04 | Auf prod ist kein staging-Hinweis sichtbar. *(Umgebungsprüfung)* |
| TZ-U05 | Auf prod gibt es keine Debug-Ausgaben und keine internen Informationen (Stacktraces, Quellcode-Stellen, Serverpfade, lokale Adressen). *(Umgebungsprüfung)* |
| TZ-A01 | Ein Release erfüllt auf staging die Testfälle der Abnahme-Testsuite (Spielregeln im Frontend, Darstellung und Bedienbarkeit im Browser). Die Testfälle stehen in Abschnitt 14. |
| TZ-V01 | Spielerinnen und Spieler verstehen die Bedienung und können das Spiel so verwenden, wie es gedacht ist. *(Validierung, Abschnitt 11)* |
| TZ-N01 | prod trägt die geforderte Zahl gleichzeitiger Partien mit der geforderten Antwortzeit (Abschnitt 13, theoretisch). |

---

## 3. Teststrategie und Teststufen

### Gewählte Strategie (IST)

Der Schwerpunkt liegt auf **automatisierten Unit-Tests**: schnell, deterministisch, ohne
externe Abhängigkeiten. Darüber liegen wenige Integrationstests, eine kleine
End-to-End-Suite über simulierte Konsole und zwei statische Architekturregeln.

### Einordnung in die Testpyramide

Die Zahlen sind aus dem Quellcode gezählt (Stand 23.10.2026).

| Teststufe | Testfälle | Klassen | Was geprüft wird |
|---|---|---|---|
| Unit | 43 | `TicTacToeMainTest`, `GreedyPlayerTest`, `PerfectPlayerTest` | einzelne Klassen mit vorbereiteten Brettern. `TicTacToeMain.play()` mit `ScriptedPlayer` (Stub) zählt als Unit-Test, weil die Mitspieler ersetzt sind. |
| Integration | 4 | `TicTacToeMainTest`, `PerfectPlayerTest` | `play()` mit **echten** Spielern: zwei `GreedyPlayer`, zwei `PerfectPlayer` (Unentschieden), `PerfectPlayer` gegen `GreedyPlayer` aus beiden Positionen |
| End-to-End | 12 (8 Methoden) | `GameEndToEndTest` | ganze Partien und Fehleingaben über simuliertes `stdin`/`stdout` (JUnit Pioneer `@StdIo`), einmal über den echten Einstiegspunkt `main()` |
| Statische Architekturprüfung | 2 | `ArchitectureTest` | ArchUnit prüft den kompilierten Code, ohne ihn auszuführen (TZ-11) |
| Manuelle Tests | nicht dokumentiert | – | Es existiert kein manuelles Testprotokoll. |

**Abgrenzung:** Massgebend für die Stufe ist, ob die Mitspieler **echt oder ersetzt** sind und
wo der Test einsteigt, nicht wie viele Methoden aufgerufen werden. Derselbe Aufruf
`play(...)` ist ein Unit-Test mit `ScriptedPlayer`, ein Integrationstest mit echten Spielern
und Teil eines E2E-Tests, wenn die Eingabe über die Konsole simuliert wird.
Der exhaustive Test `neverLoses` ruft zusätzlich `TicTacToeMain.isWin()` auf, eine zustandslose
Hilfsfunktion; er wird deshalb als Unit-Test des `PerfectPlayer` gezählt.

**Beurteilung:** Die Basis ist breit, die Mitte dünn: Es gibt mehr E2E- als Integrationsfälle.
Zudem laufen die meisten E2E-Tests über `TicTacToeMain.play()` und nicht über `main()`.

**Qualitätsmasse, keine Teststufen:** JaCoCo (Coverage) und PIT (Mutation Testing) prüfen nicht
die Anwendung, sondern wie gut die Tests sind. Sie gelten für alle Teststufen (Abschnitt 4).

### Teststrukturen

| Struktur | Umsetzung im Projekt |
|---|---|
| Helper (Testdaten) | `TestBoards.boardFrom("XXX", "OO.", "...")` erzeugt ein Board aus einem lesbaren String-Layout; `TestBoards.emptyBoard()` liefert ein leeres Brett |
| Helper (Assertions) | `winFor(color)` ist eine AssertJ-`Condition`; `assertThat(board).has(winFor(CROSS))` liest sich wie ein Satz und meldet bei einem Fehlschlag das Brett |
| Fixture | `@BeforeEach setUp()` baut vor jedem Test Spieler und Brett neu auf, damit sich Tests nicht beeinflussen |
| Test-Double (Stub) | `ScriptedPlayer` spielt eine fest vorgegebene Zugfolge; ohne Mocking-Framework von Hand geschrieben |
| Parameterized Tests | `@MethodSource`, `@CsvSource`, `@EnumSource`, `@ValueSource` – eine Methode, viele Datensätze |
| Exhaustive Test | `neverLoses` spielt alle Partien durch, in denen der Gegner jeden legalen Zug versucht |

### Testdaten

Alle Testdaten stehen **literal im Testcode** (String-Layouts wie `"XXX", "OO.", "..."` oder
Zugfolgen wie `new ScriptedPlayer(0, 2, 3, 7, 8)`); `src/test/resources` ist leer.

- **Positivfälle:** je ein Vertreter pro Gewinnlinie
- **Negativfälle:** unvollständige, unterbrochene und blockierte Linien
- **Grenzwerte:** Feldpositionen `-1` und `9` direkt ausserhalb des Bereichs 0–8, dazu `Integer.MIN_VALUE` und `Integer.MAX_VALUE`; bei der Eingabe eine Zahl, die nicht in einen `int` passt

---

## 4. Testobjekte und Testabdeckung

### Testobjekte

| Klasse / Methode | Getestet | Bemerkung |
|---|---|---|
| `TicTacToeMain.isWin()` | ja, vollständig | alle 8 Gewinnlinien, beide Farben, Negativfälle |
| `TicTacToeMain.play()` | ja | Sieg, Unentschieden, alle Fehlerpfade |
| `TicTacToeMain.toString()` | ja, direkt | zwei Golden-Output-Tests inkl. ANSI-Farbcodes |
| `TicTacToeMain.main()` | ja | E2E-04: Mensch gegen `GreedyPlayer` |
| `GreedyPlayer.play()` | ja, vollständig | Feldwahl, Farbunabhängigkeit, volles Brett |
| `PerfectPlayer.play()` | ja | feste Stellungen (Gewinnen, Blockieren), Tie-Break, Brett bleibt unverändert, volles Brett, exhaustiv "verliert nie" |
| `HumanPlayer.play()` | ja | nur über E2E-Tests (`@StdIo`) |
| Paketstruktur `players` | ja | `ArchitectureTest` (TZ-11) |

### Abdeckung

Drei Zahlen messen Verschiedenes und dürfen nicht verwechselt werden:

| Mass | Werkzeug | Stand | Was es aussagt |
|---|---|---|---|
| **Branch Coverage** | JaCoCo, über Unit- **und** E2E-Tests | **Gate: mindestens 90 %**; der aktuelle Wert steht im Chart auf GitHub Pages | welche Verzweigungen die Tests durchlaufen |
| **Mutation Coverage** | PIT 1.30.1, nur Unit-Tests | 92 %; Gate: mindestens 90 % | ob die Tests Änderungen am Code bemerken |
| **Test Strength** | PIT | 100 % | Anteil erkannter Mutanten in dem Code, den die Tests ausführen |

Das Coverage-Gate (`jacocoTestCoverageVerification`) ist Teil von `check`: Liegt die Branch
Coverage unter 90 %, schlägt `./gradlew build` fehl. Der Report und das Gate lesen die
Coverage-Daten von `test` und `e2eTest` gemeinsam, sonst wäre alles unsichtbar, was nur die
E2E-Tests ausführen (z. B. die Eingabeprüfung im `HumanPlayer`). Die Differenz zwischen
92 % Mutation Coverage und 100 % Test Strength erklärt sich damit: Die nicht erkannten
Mutanten liegen alle im `HumanPlayer`, den nur die E2E-Tests ausführen und PIT bewusst nicht
laufen lässt.

Verlauf: Auf GitHub Pages zeigt ein Chart die Branch Coverage von `main`, ein Punkt pro
Merge (Beschriftung: PR-Nummer), mit der 90-%-Linie. Eine frühere Version hat Line Coverage
gemessen (84.4 %, später 73.1 % nach dem Merge der E2E-Tests). Der Fall zeigt, dass eine
Messgrösse irreführen kann, wenn nicht klar ist, was sie erfasst: Der neue `HumanPlayer`-Code
galt als ungetestet, weil der Report die E2E-Tests nicht einbezog.

### Abdeckung der Testziele

| Testziel | Abdeckung |
|---|---|
| TZ-01 bis TZ-03 | vollständig |
| TZ-04 | gut – doppelter Spieler, besetztes Feld, Positionen ausserhalb des Bretts |
| TZ-05 | gut – Sieg beider Farben, Unentschieden, Spiele mit echten und simulierten Spielern |
| TZ-06, TZ-08 | vollständig |
| TZ-07 | vollständig – die Suite läuft bei jedem Push und Pull Request in der CI |
| TZ-09 | stark – exhaustiver Nachweis "verliert nie" für beide Farben |
| TZ-10 | gut – acht Fehleingabe-Varianten, davon zwei mit Timeout |
| TZ-11 | vollständig für die zwei Regeln |

---

## 5. Testrahmen und Erfolgskriterien

### Rollen

| Rolle | Person | Aufgabe |
|---|---|---|
| Entwickler und Tester | Olivier | schreibt Produktiv- und Testcode, führt die Tests aus |
| Reviewer | Dominik Berner (`bernedom`) | hat die Pull Requests der Unterrichtsaufgaben geprüft |

Entwicklung und Test liegen in derselben Hand. Das birgt das Risiko der Betriebsblindheit:
Wer den Code geschrieben hat, testet tendenziell das, was er ohnehin erwartet. Die späteren
Pull Requests hat Olivier selbst gemergt; ein zweites Augenpaar fehlt dort (Abschnitt 8).
Als Gegenmassnahme dienen der automatische Build, das Coverage-Gate und PIT.

### Zeitfenster

- **Lokal:** vor jedem Commit über `./gradlew build` (Tests, E2E-Tests, Coverage-Gate)
- **Pull Request / Push:** Workflows `Build` und `Mutation testing`, Details in `docs/CI-CD-Pipeline.md`
- **Merge nach `main`:** nur per Pull Request (Branch Protection) mit grünem Status-Check `Build & Test`

### Erfolgskriterien (Pass/Fail)

| Kriterium | Schwelle |
|---|---|
| Bestanden | `./gradlew build` endet mit `BUILD SUCCESSFUL`: alle Testfälle grün, Branch Coverage mindestens 90 %; zusätzlich Mutation Coverage mindestens 90 % im Workflow `Mutation testing` |
| Nicht bestanden | mindestens ein Testfall schlägt fehl, oder eines der beiden Gates wird unterschritten |
| Abbruch | der Build bricht bereits beim Kompilieren ab; die Tests werden dann gar nicht ausgeführt |

Bei einem roten Build wird nicht nach `main` gemergt.

---

## 6. Testumgebung und Testinfrastruktur

### Technischer Rahmen

| Komponente | Version | Festgelegt in |
|---|---|---|
| Sprache / Runtime | Java, Azul (Zulu) 25 | `gradle/gradle-daemon-jvm.properties` |
| Build-Tool | Gradle 9.8.2 (Wrapper, mit SHA-256-Prüfsumme) | `gradle/wrapper/gradle-wrapper.properties` |
| Testframework | JUnit Jupiter 6.1.3 (inkl. Parameterized Tests) | `build.gradle` |
| Assertions | AssertJ 3.27.7 | `build.gradle` |
| Konsole simulieren | JUnit Pioneer 2.3.0 (`@StdIo`) | `build.gradle` |
| Architekturregeln | ArchUnit 1.5.1 (nur Core, ohne eigene Test-Engine) | `build.gradle` |
| Coverage | JaCoCo 0.8.15 | `build.gradle` |
| Mutation Testing | PIT 1.30.1 über `gradle-pitest-plugin` 1.19.0 (JUnit-5-Plugin 1.2.3) | `build.gradle` |

Die Versionen wurden am 23.10.2026 gegen Maven Central und Gradle geprüft; AssertJ 4.0.0
existiert nur als Milestone und wird deshalb nicht verwendet.

### Umgebungen

Die Umgebungen dev, staging und prod, ihre Unterschiede und den Weg eines Releases beschreibt
[`environments.md`](environments.md) (Umgebungsmatrix in Abschnitt 2.1, Promotion-Ablauf in
Abschnitt 4.1). Hier steht nur, **was auf ihnen getestet wird**. CI ist keine Umgebung im Sinne
der Matrix, sondern eine kurzlebige Testumgebung (GitHub Actions in einem versionierten
Container-Image, `ghcr.io/viertje/450-tictactest-ocv:v1.0.2`, Zulu 25; siehe
`docs/DevContainer-Versioning.md`).

### Tests pro Umgebung

| | **lokal / dev** | **CI** | **staging** | **prod** |
|---|---|---|---|---|
| **Teststufen und -arten, die laufen** | Unit-, Integrations-, Architektur- und E2E-Tests (`./gradlew build`), Coverage-Gate; PIT bei Bedarf; exploratives Spielen; Umgebungsprüfungen gegen eine lokale Kopie (`scripts/fake-environment.py`) zum Üben | dieselben Unit-, Integrations-, Architektur- und E2E-Tests, Coverage-Gate (90 % Branch), PIT (90 % Mutation); der Release-Workflow baut und testet vor jedem Release erneut | **Smoke-Tests** nach jedem Deployment; **Umgebungsprüfungen** (`environmentTest`, TZ-U02, TZ-U03); **Abnahme** (Abnahme-Testsuite, manuell); **Validierung** (Abschnitt 11); ein Lasttest wäre hier geplant (Abschnitt 13) | **Smoke-Tests** nach jedem Deployment; **Umgebungsprüfungen** (`environmentTest`, TZ-U01, U02, U04, U05, nur lesend); Beobachtung durch den Betrieb |
| **Bewusst nicht** | Abnahme, Last, Smoke-Tests: Es gibt keine deployte Umgebung | alles, was eine laufende Umgebung braucht (Smoke, Umgebungsprüfung, Abnahme, Last): die CI ist kurzlebig und hat kein AWS | Unit- und E2E-Tests: Sie laufen schon in der CI auf demselben Artefakt, eine Wiederholung auf staging bringt nichts Neues | Unit-, E2E-, Abnahme- und Lasttests sowie alles, was etwas verändert oder Daten erzeugt: Fehler und Testdaten träfen echte Spielende (siehe `environments.md`, Abschnitt 1.3 und 2.3) |
| **Wer testet** | Entwicklerin, automatisch und von Hand | GitHub Actions, automatisch | Pipeline (Smoke, Umgebungsprüfung); Testerin (Abnahme); Team, Product Owner und Beta-Testende (Validierung) | Pipeline, automatisch nach dem Deployment; Betrieb beobachtet |
| **Werkzeuge** | IntelliJ, Gradle, JUnit, AssertJ, Pioneer, ArchUnit, JaCoCo, PIT | GitHub Actions, Gradle, JUnit, JaCoCo, PIT | GitHub Actions (Smoke-Schritte), JUnit `environmentTest`, Browser, Testprotokoll `docs/abnahme/<version>.md` | GitHub Actions (Smoke-Schritte), JUnit `environmentTest`; 📄 Alarme (z. B. CloudWatch) |
| **Testdaten** | im Test erzeugt (`TestBoards`, `ScriptedPlayer`), kein Bezug zu echten Daten. 📄 Mit Spielständen: Seed-Daten, lokal, dürfen verloren gehen | im Test erzeugt, mit dem Lauf wieder weg. 📄 Mit Spielständen wie dev | heute keine Daten (TicTacTest ist zustandslos). 📄 Mit Spielständen oder Rangliste: **keine echten Daten** auf staging, nur synthetische oder anonymisierte Testdaten; sie dürfen verloren gehen, kein Backup nötig | heute keine Daten, die Tests lesen nur. 📄 Mit Spielständen: **keine Testdaten auf prod**; was ein Test an Daten erzeugen würde, gehört auf staging. Smoke-Tests und Umgebungsprüfungen verändern nichts |

**Welche Fehler finden wir auf staging, die Unit- und E2E-Tests in der CI nicht finden können?**
Die CI testet den Code in einem Container. Auf staging läuft dasselbe Artefakt auf der echten
Infrastruktur mit der echten Konfiguration:

1. **Falsche Adressen und CORS.** Das Frontend liest die URL der Web-Konsole aus `config.js`,
   und der Browser liest die Version vom Backend nur, wenn nginx den passenden
   `Access-Control-Allow-Origin`-Header sendet. Eine falsche URL oder ein fehlender Header
   zeigt sich erst mit echtem Browser und echten Adressen (TZ-S02, TZ-U02).
2. **Fehler im Deployment.** Das erste Deployment nach dem Neuaufbau von staging scheiterte mit
   `tictactest-deploy: No such file` (Exit-Code 127), weil das Setup der Instanz noch lief.
   Kein Test in der CI führt das Deployment-Skript auf einer frischen Instanz aus (TZ-S01).
3. **Anderes Java als in der CI.** Die CI testet mit Zulu 25, die Instanz läuft mit Amazon
   Corretto 25. Ein Jar, das dort nicht startet (`UnsupportedClassVersionError`), fällt nur auf
   der Instanz auf; deshalb startet `tictactest-deploy` das Jar vor dem Umschalten kurz zur
   Probe (TZ-S01).
4. **Netzwerk und Rechte.** Security Group, Ports (7681, 80, 22) und Zugriff auf die S3-Buckets
   gibt es in der CI nicht. Ein geschlossener Port 7681 oder ein offener Port 22 bleibt dort
   unbemerkt (TZ-S03, TZ-U01).
5. **Verhalten im Browser.** Die E2E-Tests simulieren `System.in` und `System.out`. Ob ttyd die
   ANSI-Farben des Bretts richtig darstellt und die Eingabe im iframe ankommt, sieht man nur im
   Browser (TZ-A01).
6. **Zu wenig Arbeitsspeicher.** Pro Verbindung startet ttyd eine eigene JVM, und die Instanz
   (`t2.micro`) hat wenig Speicher und begrenzte CPU-Kredite. Das zeigt sich erst unter
   Last (TZ-N01, Abschnitt 13).

DEV und CI unterscheiden sich vor allem in der Historie: Die lokale Maschine ist über Jahre
gewachsen, die CI startet bei jedem Lauf von null. Damit beide dasselbe Ergebnis liefern, sind
Gradle-Version, Prüfsumme und JDK-Anforderung im Repository festgeschrieben, und die CI läuft im
selben versionierten Image wie der lokale Devcontainer.

### CI-Pipeline (IST)

Die Pipeline besteht aus fünf Workflows (Details in `docs/CI-CD-Pipeline.md`, Ablauf der Umgebungen in `environments.md`):

| Workflow | Auslöser | Zweck |
|---|---|---|
| `build.yml` (`Build & Test`) | Push, Pull Request auf `main` | `./gradlew build` (Unit-, E2E-Tests, Coverage-Gate), Upload von JaCoCo- und Test-Report; auf `main` zusätzlich Eintrag in die Coverage-Zeitreihe |
| `mutationtesting.yml` | Push, Pull Request auf `main` | PIT mit Gate, Upload des PIT-Reports |
| `release.yml` | Tag `vX.Y.Z` | Tests, JAR bauen, GitHub Release (`RELEASE.md`) |
| `dockerimageupdate.yml` | Änderung am Dockerfile auf `main` | Image bauen und veröffentlichen, Versionen automatisch nachziehen |
| `deploy.yml` (`Deploy`) | aufgerufen von `release.yml`, oder von Hand | ein Release nach staging oder prod deployen; heute mit Versionsprüfung, Smoke-Tests und Umgebungsprüfungen folgen in Auftrag 324-3 |

Ein roter Test, ein unterschrittenes Gate oder ein roter E2E-Test lassen den Workflow
fehlschlagen.

---

## 7. Testfallbeschreibungen

### Übersicht

Die Unit-, Integrations- und Architekturtests bestehen aus **24 Testmethoden** mit
**49 Testfällen**; dazu kommen 8 E2E-Methoden mit 12 Fällen (Abschnitt 9).

| ID | Testmethode | Klasse | Zielbezug | Fälle |
|---|---|---|---|---|
| TF-01 | `detectsEveryWinningLine` | `TicTacToeMainTest` | TZ-01 | 8 |
| TF-02 | `detectsNoWinOnIncompleteLines` | `TicTacToeMainTest` | TZ-02 | 6 |
| TF-03 | `emptyBoardHasNoWinnerAtAll` | `TicTacToeMainTest` | TZ-02 | 1 |
| TF-04 | `aWinForOneColorIsNeverAWinForTheOpponent` | `TicTacToeMainTest` | TZ-03 | 2 |
| TF-05 | `twoGreedyPlayersLetTheStartingPlayerWin` | `TicTacToeMainTest` | TZ-05 | 1 |
| TF-06 | `aFullBoardWithoutThreeInALineIsADraw` | `TicTacToeMainTest` | TZ-05 | 1 |
| TF-07 | `theSamePlayerTwiceIsRejected` | `TicTacToeMainTest` | TZ-04 | 1 |
| TF-08 | `playingOutsideTheBoardIsRejected` | `TicTacToeMainTest` | TZ-04 | 4 |
| TF-09 | `playingToAnOccupiedFieldIsRejected` | `TicTacToeMainTest` | TZ-04 | 1 |
| TF-10 | `picksTheFirstFreeField` | `GreedyPlayerTest` | TZ-06 | 5 |
| TF-11 | `ignoresTheOwnColor` | `GreedyPlayerTest` | TZ-06 | 2 |
| TF-12 | `throwsWhenTheBoardIsFull` | `GreedyPlayerTest` | TZ-06 | 1 |
| TF-13 | `emptyBoardShowsEveryFieldIndex` | `TicTacToeMainTest` | TZ-08 | 1 |
| TF-14 | `occupiedFieldsShowTheirStoneInsteadOfTheIndex` | `TicTacToeMainTest` | TZ-08 | 1 |
| TF-15 | `findsTheOnlyMoveThatDoesNotThrowTheGameAway` | `PerfectPlayerTest` | TZ-09 | 4 |
| TF-16 | `playsTheFirstFieldWhenAllMovesAreEquallyGood` | `PerfectPlayerTest` | TZ-09 | 1 |
| TF-17 | `doesNotModifyTheBoardItIsGiven` | `PerfectPlayerTest` | TZ-09 | 1 |
| TF-18 | `throwsWhenTheBoardIsFull` | `PerfectPlayerTest` | TZ-09 | 1 |
| TF-19 | `neverLoses` | `PerfectPlayerTest` | TZ-09 | 2 |
| TF-20 | `twoPerfectPlayersEndInADraw` | `PerfectPlayerTest` | TZ-09 | 1 |
| TF-21 | `beatsTheGreedyPlayerWhenStarting` / `...WhenSecond` | `PerfectPlayerTest` | TZ-09 | 2 |
| TF-22 | `everyClassInThePlayersPackageIsAPlayer`, `onlyTheHumanPlayerReadsStandardInput` | `ArchitectureTest` | TZ-11 | 2 |

Alle Methoden tragen über TZ-07 zur Regressionssicherung bei.

### Detaillierte Beschreibungen (Auswahl)

**TF-01 – Gewinnerkennung über alle Linien**

- **Zielbezug:** TZ-01
- **Voraussetzung:** ein Board mit drei gleichen Steinen auf einer der acht Gewinnlinien, erzeugt über `TestBoards.boardFrom(...)`
- **Testschritte:** `TicTacToeMain.isWin(board, Stone.CROSS)` aufrufen
- **Erwartetes Ergebnis:** `true` für jede der acht Linien
- **Datenquelle:** `@MethodSource("winningLinesForCross")`, acht benannte Board-Konstellationen

**TF-08 – Grenzwerte ausserhalb des Bretts**

- **Zielbezug:** TZ-04
- **Voraussetzung:** ein `ScriptedPlayer`, dessen erster Zug auf eine ungültige Position zeigt
- **Testschritte:** `TicTacToeMain.play(...)` mit `-1`, `9`, `Integer.MIN_VALUE` und `Integer.MAX_VALUE`
- **Erwartetes Ergebnis:** `IllegalStateException` mit der Meldung `cannot play to position <Position>`
- **Bemerkung:** `-1` und `9` sind die Grenzwerte direkt neben dem gültigen Bereich 0–8; die Extremwerte zeigen, dass die Prüfung nicht überläuft

**TF-15 – `PerfectPlayer` findet den einzigen vernünftigen Zug**

- **Zielbezug:** TZ-09
- **Voraussetzung:** vier Stellungen, in denen genau ein Zug nicht sofort verliert: eigener Gewinn (X und O) oder Blockieren eines drohenden Gegnergewinns (X und O)
- **Testschritte:** `player.play(board, colorToPlay)`
- **Erwartetes Ergebnis:** Feld 2 in jeder der vier Stellungen

**TF-19 – `PerfectPlayer` verliert nie (exhaustiv)**

- **Zielbezug:** TZ-09
- **Voraussetzung:** Der `PerfectPlayer` spielt einmal als X und einmal als O. Der Gegner probiert in jedem Zug **jedes** legale Feld.
- **Testschritte:** rekursives Durchspielen aller Partien; jede vom Gegner gewonnene Partie wird als Zugfolge gesammelt
- **Erwartetes Ergebnis:** Die Liste der verlorenen Partien ist leer. Zusätzlich wird geprüft, dass mehr als 100 Partien gespielt wurden, damit der Test nicht leer durchläuft.
- **Bemerkung:** Das Spielfeld ist klein genug für einen vollständigen Nachweis. Stichproben mit festen Brettern würden nur einzelne Stellungen belegen.

---

## 8. Testplan und Offene Punkte

### Ablauf

| Schritt | Zeitpunkt | Verantwortlich | Werkzeug |
|---|---|---|---|
| Testfälle schreiben und erweitern | während der Entwicklung | Olivier | IntelliJ, JUnit |
| Testsuite lokal ausführen | vor jedem Commit | Olivier | `./gradlew build` |
| Tests, Coverage und Mutation prüfen | bei jedem Push / PR | GitHub Actions | `Build & Test`, `Mutation testing` |
| Merge nach `main` | nach grünem Build | Olivier | Pull Request, Branch Protection |

### Aktueller Teststand

| Kennzahl | Wert |
|---|---|
| Testklassen | 5 (`TicTacToeMainTest`, `GreedyPlayerTest`, `PerfectPlayerTest`, `ArchitectureTest`, `GameEndToEndTest`) |
| Hilfsklassen im Testcode | 2 (`TestBoards`, `ScriptedPlayer`) |
| Testmethoden | 32 (24 Unit/Integration/Architektur, 8 E2E) |
| Testfälle | 61 (49 und 12) |
| Branch Coverage | Gate 90 %; aktueller Wert im Chart (GitHub Pages) |
| Mutation Coverage / Test Strength | 92 % / 100 % (23.10.2026) |

Die Zahlen sind aus dem Quellcode gezählt; die tagesaktuellen Werte stehen im Build-Bericht
der CI (Tab *Actions*).

### Offene Punkte

Lücken im heutigen Zustand, bewusst nicht als geplante Massnahmen formuliert:

1. **PIT führt die E2E-Tests nicht aus.** Die nicht erkannten Mutanten im `HumanPlayer` sind die Folge; ein Vergleich Unit gegen E2E steht aus.
2. **Dünne Integrationsebene:** nur vier Testfälle; die E2E-Tests laufen mehrheitlich über `play()`, nur E2E-04 über `main()`.
3. **`PerfectPlayer` bevorzugt keine schnelleren Siege.** Alle gewinnenden Züge zählen gleich, der erste gewinnt. Das Ergebnis bleibt optimal, der Sieg kommt nur nicht immer am schnellsten.
4. **`PerfectPlayer` ist im Spiel nicht wählbar:** `main()` spielt Mensch gegen `GreedyPlayer`. Der Originalcode wurde bewusst nicht erweitert.
5. **Kein zweites Augenpaar** bei den späteren Pull Requests (Abschnitt 5).
6. **`HumanPlayer` und Eingabeende:** Ohne weitere Eingabe blockiert er unbegrenzt (Java-`Scanner` kennt kein Lese-Timeout); bei geschlossenem `stdin` bricht `nextLine()` mit `NoSuchElementException` ab (nicht getestet). Für eine lokale Einbenutzer-Konsolenanwendung akzeptiert.
7. **Smoke-Tests und Umgebungsprüfungen laufen noch nicht in der Pipeline.** Die Umgebungsprüfungen gibt es als Gradle-Task `environmentTest`; sie nach jedem Deployment auszuführen und den Report abzulegen, ist Teil von Auftrag 324-3.
---

## 9. End-to-End-Tests

### Werkzeug und Ausführung

Die E2E-Tests liegen in `GameEndToEndTest` (Paket `e2e`, `@Tag("e2e")`) und nutzen
**JUnit Pioneer**: `@StdIo({...})` simuliert `System.in` zeilenweise, `StdOut` zeichnet die
Ausgabe auf. Sie laufen im eigenen Gradle-Task `./gradlew e2eTest`, damit der alltägliche
`./gradlew test` schnell bleibt, und sind über `check.dependsOn e2eTest` trotzdem Teil von
`./gradlew build` und damit der CI.

Die Eingabezeilen von `@StdIo({...})` sind Konstanten und lassen sich nicht aus einem Parameter
füllen. Die parametrisierten und die DoS-Tests setzen `System.in` deshalb von Hand
(`playOneMoveReading`) und verwenden `@StdIo` ohne Werte nur, um die Ausgabe über `StdOut` zu
erfassen. Die DoS-Tests tragen ein `@Timeout` von 5 Sekunden.

### Testfälle

| ID | Testfall | Erwartetes Verhalten | Tatsächliches Verhalten |
|---|---|---|---|
| E2E-01 | Voller Spielablauf: CROSS gewinnt die oberste Reihe | Rückgabe `CROSS`; Ausgabe enthält die Gewinnmeldung | Fehler gefunden (Fehler 2, verlorene Eingaben), behoben |
| E2E-02 | Voller Spielablauf: CIRCLE gewinnt die mittlere Reihe | Rückgabe `CIRCLE`; Ausgabe enthält die Gewinnmeldung | Fehler gefunden (Fehler 2), behoben |
| E2E-03 | Voller Spielablauf: Unentschieden über alle 9 Felder | Rückgabe `null`; Ausgabe `it's a draw!` | Fehler gefunden (Fehler 2), behoben |
| E2E-04 | Echter Einstiegspunkt `main()`: Mensch gegen `GreedyPlayer` | Prompt wird ausgegeben, der Mensch gewinnt | Fehler gefunden (Fehler 2), behoben |
| E2E-05 | Nicht-numerischer Text | Fehlermeldung und erneute Aufforderung statt Absturz | Fehler gefunden (Fehler 1, Absturz mit `NumberFormatException`), test-first behoben |
| E2E-06 | Parametrisiert, fünf Varianten: leere Zeile, Dezimalzahl, nur Leerzeichen, Zahl grösser als `Integer.MAX_VALUE`, Terminal-Escape-Sequenz | erneute Aufforderung; die Sequenz wird nur als Text behandelt, nicht ausgeführt | wie erwartet (nach Fix 1) |
| E2E-07 | DoS: eine Eingabezeile mit 1'000'000 Zeichen | Ablehnung innerhalb von 5 Sekunden (`@Timeout`) | wie erwartet |
| E2E-08 | DoS: 20'000 ungültige Zeilen hintereinander, dann ein gültiger Zug | Verarbeitung innerhalb von 5 Sekunden (`@Timeout`) | wie erwartet |

### Gefundene Fehler

Beide Fehler im `HumanPlayer` fanden sich beim Schreiben der E2E-Tests; sie waren im
ursprünglichen Code bereits vorhanden und wurden erst durch diese Tests sichtbar.

1. **Absturz bei Fehleingabe.** `Integer.parseInt` warf bei nicht-numerischem Text eine
   unbehandelte `NumberFormatException`, ein Tippfehler beendete die ganze Partie. E2E-05 wurde
   zuerst geschrieben und schlug erwartungsgemäss fehl (test-first); danach wurde `play()` so
   angepasst, dass es in einer Schleife erneut fragt. Test und Korrektur liegen im selben Commit
   (`2dd6934`); der Fehlschlag vor der Korrektur ist deshalb nur im Arbeitsablauf belegt, nicht
   in der Git-Historie.
2. **Verlorene Eingaben durch mehrere `Scanner`.** Ein `Scanner` liest in einen eigenen Puffer
   voraus; mehrere Instanzen über demselben `System.in` verschlucken sich gegenseitig Zeilen. Alle
   `HumanPlayer` teilen sich jetzt einen gemeinsamen `Scanner`, der neu erzeugt wird, wenn sich
   `System.in` ändert (nötig, weil `@StdIo` den Strom pro Test ersetzt).

Beide Korrekturen waren ein Eingriff in den Originalcode (`HumanPlayer`, rund 35 Zeilen). Sie sind
nötig, weil der Code sonst nicht testbar war und abstürzte; die Spielregeln und die Bedienung
bleiben gleich.

---

## 10. Quality Gates

Ein Quality Gate legt fest, was erfüllt sein muss, bevor ein Release in die nächste Stufe darf
(Eintrittskriterium) bzw. wann eine Stufe abgeschlossen ist (Austrittskriterium). Die Gates
hängen an den vier Entscheidungspunkten des Promotion-Ablaufs in
[`environments.md`](environments.md), Abschnitt 4.1:

| Entscheidungspunkt in `environments.md` | Gate hier |
|---|---|
| Entscheid 1: CI grün, Review OK? (Merge nach `main`) | **G1** Commit → `main`; **G2** `main` → Release (Tag) |
| Entscheid 2: Abnahme bestanden? | **G3** Release → staging (Austritt: bereit zur Abnahme); **G4** Kriterien 1 bis 6 |
| Entscheid 3: Freigabe prod | **G4** Kriterium 7, das Eintrittskriterium für prod |
| Entscheid 4: Smoke-Test OK? | **G5** nach dem Deployment auf prod |

**Lesehilfe.** *Art:* «automatisch» heisst, ein Werkzeug entscheidet eindeutig bestanden oder
nicht bestanden. «Mensch» steht nur dort, wo das Urteil Verständnis oder Wahrnehmung braucht;
die Begründung steht dabei. *Prüft / Dokumentation:* wer oder was prüft, und wo das Resultat
steht. Die Spalte *Umsetzung in der Pipeline* sagt, wo das Kriterium technisch durchgesetzt wird
(Workflow, Job, Einstellung) oder dass es nur organisatorisch gilt. Wo ein Workflow-Lauf rot
wird, ist die Umgehung nur mit einer Änderung per Pull Request möglich, nicht durch Klicken.

### G1: Commit → `main` (Eintritt in `main`)

| Nr. | Kriterium | Testziele | Prüft / Dokumentation | Art | Bei Nichterfüllung | Umsetzung in der Pipeline |
|---|---|---|---|---|---|---|
| G1-1 | `./gradlew build` ist grün: alle Unit-, Integrations-, Architektur- und E2E-Tests bestanden | TZ-01 bis TZ-11 | Pipeline (`Build & Test`); Workflow-Lauf, Test-Report als Artifact | automatisch | Der Pull Request lässt sich nicht mergen (Branch Protection). Keine Ausnahme. |  **Technisch:** `build.yml`, Job `Build & Test` (auf jedem Push und Pull Request); Branch Protection auf `main` verlangt den Check |
| G1-2 | Branch Coverage (Unit- und E2E-Tests zusammen) mindestens 90 % | TZ-07 | Pipeline (JaCoCo-Gate in `build`); JaCoCo-Report als Artifact | automatisch | wie G1-1. Die Schwelle wird nur per Pull Request mit Begründung geändert. |  **Technisch:** `jacocoTestCoverageVerification` ist Teil von `./gradlew build` (`build.yml`); die Schwelle steht in `build.gradle` |
| G1-3 | Mutation Coverage (PIT, Unit-Tests) mindestens 90 % | TZ-01 bis TZ-03, TZ-06, TZ-09 | Pipeline (`Mutation testing`); PIT-Report als Artifact | automatisch | Workflow rot; Merge erst, wenn die Tests ergänzt sind. Keine Ausnahme. |  **Technisch:** `mutationtesting.yml`, Job `Run PIT mutation testing`; Schwelle in `build.gradle` |
| G1-4 | Eine zweite Person hat den Pull Request durchgesehen (Code Review) | TZ-07, TZ-11 | Reviewerin; Review im Pull Request | Mensch: Ob ein Test das Richtige prüft und der Code verständlich ist, lässt sich nicht mechanisch feststellen | Der Pull Request bleibt offen. Ausnahme als Einzelperson: Abschnitt 11.7. |  **Nur organisatorisch** (als Einzelperson nicht erfüllbar, 11.7). In einem Team: Branch Protection «Require approvals» und `CODEOWNERS` |

### G2: `main` → Release (Tag)

| Nr. | Kriterium | Testziele | Prüft / Dokumentation | Art | Bei Nichterfüllung | Umsetzung in der Pipeline |
|---|---|---|---|---|---|---|
| G2-1 | Der getaggte Commit liegt auf `main` oder auf einem Branch `hotfix-*` | TZ-R01 | Pipeline (`verify` in `release.yml`) | automatisch | Kein Release. Der Tag wird nicht verschoben; Ursache beheben und mit neuer Patch-Version taggen. Keine Ausnahme. |  **Technisch:** `release.yml`, Job `verify`, Schritt «Tagged commit must be on main or on its hotfix branch» (`main`, oder Branch `hotfix-<Version>` mit gleicher Nummer wie der Tag) |
| G2-2 | `CHANGELOG.md` enthält den Eintrag `## X.Y.Z - Datum` für diese Version | TZ-R01 | Pipeline (`verify`) | automatisch | wie G2-1 |  **Technisch:** `release.yml`, Job `verify`, Schritt «CHANGELOG must contain an entry» |
| G2-3 | Build und alle Tests im Release-Workflow sind grün (im gepinnten Image) | TZ-01 bis TZ-11 | Pipeline (`build` in `release.yml`) | automatisch | Es wird nichts veröffentlicht. Keine Ausnahme. |  **Technisch:** `release.yml`, Job `build` (`needs: verify`); `release` und `deploy` laufen nur bei Erfolg |
| G2-4 | Die Versionsnummer passt zur Änderung (PATCH Fehlerkorrektur, MINOR neue Funktion, MAJOR geänderte Bedienung oder Regeln) | TZ-R01 | Ersteller des Releases; Changelog-Eintrag, Prüfung im Review | Mensch: Ob eine Änderung das Verhalten für Spielende ändert, braucht ein Urteil | Falsche Nummer: ein neuer Release mit richtiger Nummer; der Tag bleibt unverändert |  **Nur organisatorisch**: `RELEASE.md` (Tabelle PATCH/MINOR/MAJOR) und Review des Changelog-Eintrags |

### G3: Release → staging (Austritt: bereit zur Abnahme)

Eintrittskriterium: G1 und G2 sind für diese Version erfüllt. Das Deployment nach staging
geschieht automatisch.

| Nr. | Kriterium | Testziele | Prüft / Dokumentation | Art | Bei Nichterfüllung | Umsetzung in der Pipeline |
|---|---|---|---|---|---|---|
| G3-1 | Das Backend meldet die deployte Version (innert 2 Minuten) | TZ-S01 | Pipeline (Smoke-Test nach dem Deployment); Workflow-Lauf | automatisch | Der Release ist nicht abnahmefähig, die Abnahme beginnt nicht. Ursache beheben, neuer Release (Patch). Keine Ausnahme. |  **Technisch:** `deploy.yml`, Job `deploy`, Schritt «Smoke tests» (`scripts/smoke-test.sh`, wartet bis 2 Minuten); Fehler macht den Release-Lauf rot |
| G3-2 | Das Frontend ist erreichbar, `version.txt` nennt die deployte Version, `config.js` enthält die Konsolen-URL | TZ-S02 | Pipeline (Smoke-Test) | automatisch | wie G3-1 |  **Technisch:** wie G3-1 (Prüfung von `version.txt`, `index.html`, `config.js`) |
| G3-3 | Die Web-Konsole ist erreichbar (HTTP 200 innert 5 Sekunden) | TZ-S03 | Pipeline (Smoke-Test) | automatisch | wie G3-1 |  **Technisch:** wie G3-1 (HTTP 200 der Web-Konsole, URL aus `vars.CONSOLE_URL`) |
| G3-4 | Die Umgebungsprüfungen für staging sind grün (TZ-U02, TZ-U03); der Report liegt als Artifact | TZ-U02, TZ-U03 | Pipeline (`environmentTest`); Report als Artifact | automatisch | wie G3-1 |  **Technisch:** `deploy.yml`, Job `environment-checks` (`./gradlew environmentTest`); Report als Artifact `environment-test-report-staging-<Version>` |

### G4: staging → prod (Eintritt in prod)

| Nr. | Kriterium | Testziele | Prüft / Dokumentation | Art | Bei Nichterfüllung | Umsetzung in der Pipeline |
|---|---|---|---|---|---|---|
| G4-1 | G1 bis G3 sind für **genau diese Version** erfüllt | TZ-01 bis TZ-11, TZ-R01, TZ-S01 bis TZ-S03, TZ-U02, TZ-U03 | Pipeline (Prüfung vor dem Deployment nach prod); Workflow-Läufe | automatisch | Das Deployment nach prod wird nicht gestartet. Keine Ausnahme. |  **Technisch:** `deploy.yml`, Job `plan`, Schritt «Gate G4-1» (ein erfolgreicher Lauf von `release.yml` für den Tag, also Build, Tests, Smoke-Tests und Umgebungsprüfungen auf staging); wird auch bei manuellem Start geprüft |
| G4-2 | Alle Testfälle der Abnahme-Testsuite sind auf staging durchgeführt und bestanden | TZ-A01 | Testerin; Testprotokoll `docs/abnahme/<version>.md` | Mensch: Darstellung im Browser, Bedienbarkeit und Spielregeln im Frontend sind Wahrnehmung und nicht sinnvoll mechanisch zu prüfen | Der Release wird abgelehnt (11.6). Notfall-Hotfix: verkürzte Abnahme (11.6). |  **Nur organisatorisch**: Das Testprotokoll `docs/abnahme/<Version>.md` ist die Grundlage. Technisch durchgesetzt wird nur das Ergebnis, der Entscheid (G4-5) |
| G4-3 | Kein offener Fehler der Klasse «kritisch» oder «hoch»; Fehler der Klasse «mittel» nur mit schriftlicher Auflage | TZ-A01 | Testerin klassifiziert, Product Owner bestätigt; Protokoll | Mensch: Die Schwere hängt von der Auswirkung auf Spielende ab und braucht ein Urteil | kritisch oder hoch: abgelehnt. mittel: «freigegeben mit Auflagen» durch den Product Owner, Behebung im nächsten Release |  **Nur organisatorisch** (Einstufung im Protokoll); technisch wirkt sich das Ergebnis über den Entscheid aus (G4-5): «abgelehnt» sperrt prod |
| G4-4 | Die Rückmeldungen der Validierung (Dogfooding, Beta-Testende) liegen vor; keine offene Rückmeldung der Klasse «kritisch» oder «hoch» | TZ-V01 | Product Owner; Zusammenfassung im Protokoll, einzelne Rückmeldungen als Issues | Mensch: Validierung ist die Einschätzung durch Nutzende, nicht «bestanden / nicht bestanden» | Der Product Owner entscheidet (11.5) |  **Nur organisatorisch**: Zusammenfassung im Protokoll, Issues mit Label `staging-feedback` |
| G4-5 | Auf staging läuft genau dieses Artefakt (SHA-256 des Jars auf der Instanz gleich dem Jar im GitHub-Release), und das Protokoll nennt als Entscheid «freigegeben» oder «freigegeben mit Auflagen», ohne Widerruf | TZ-A01, TZ-R01 | Pipeline (Prüfung vor dem Deployment nach prod) | automatisch | Das Deployment wird abgebrochen, auch bei einem manuellen Start. Keine Ausnahme. |  **Technisch:** `deploy.yml`, Job `plan` (`scripts/check-release-protocol.sh`: Entscheid «freigegeben»/«freigegeben mit Auflagen», kein Widerruf) und Job `staging-check` (pro Teil: der Code auf staging ist gleich dem Code des Releases, SHA-256 des Jars auf der Instanz gleich dem Release-Asset, jede ausgelieferte Frontend-Datei gleich der Datei im Archiv); prod erhält genau diese Dateien, und der Job `deploy` wiederholt die Prüfsumme nach dem Deployment auf prod. Gilt für Promotion, manuellen Start und Rollback |
| G4-6 | Die Abnahme ist höchstens 7 Kalendertage alt, und staging läuft noch auf dieser Version | TZ-A01 | Pipeline (Datum im Protokoll, Version auf staging) | automatisch | Neue Abnahme nötig (11.6) |  **Technisch:** `check-release-protocol.sh` (Abnahmedatum höchstens 7 Tage alt, Konfiguration `MAX_AGE_DAYS`) und `staging-check` (staging läuft noch auf dieser Version) |
| G4-7 | Eine berechtigte Person gibt frei; sie hat den Release nicht erstellt | – | Required Reviewer im GitHub Environment `prod`; Freigabe-Eintrag und Kommentar mit Link zum Protokoll | Mensch: Die Freigabe ist eine Entscheidung mit Verantwortung für echte Spielende | Das Deployment wartet auf die Freigabe oder wird abgelehnt. Ausnahme als Einzelperson: 11.7. |  **Technisch:** GitHub Environment `prod`, Required Reviewers, der Job `deploy` wartet auf die Freigabe (`scripts/protect-environments.ps1`); «Prevent self-review» ist für die Einzelperson ausgeschaltet. Wer freigibt, findet den Protokoll-Link in der Zusammenfassung des Laufs (Job `plan`). Dass jemand anderes den Release erstellt hat, ist ohne zweite Person **nur organisatorisch** (11.7) |

### G5: nach dem Deployment auf prod (Austritt)

| Nr. | Kriterium | Testziele | Prüft / Dokumentation | Art | Bei Nichterfüllung | Umsetzung in der Pipeline |
|---|---|---|---|---|---|---|
| G5-1 | Die Smoke-Tests auf prod sind grün (Version, Frontend, Web-Konsole) | TZ-S01 bis TZ-S03 | Pipeline; Workflow-Lauf | automatisch | Workflow rot; der Betrieb entscheidet über Rollback (Abschnitt 12) |  **Technisch:** `deploy.yml`, Job `deploy`, Schritt «Smoke tests» auf prod; rot, wenn ein Check fehlschlägt. Der Rollback selbst ist eine Entscheidung des Betriebs (**organisatorisch**) |
| G5-2 | Die Umgebungsprüfungen für prod sind grün (TZ-U01, U02, U04, U05); der Report liegt als Artifact | TZ-U01, TZ-U02, TZ-U04, TZ-U05 | Pipeline (`environmentTest`) | automatisch | wie G5-1 |  **Technisch:** `deploy.yml`, Job `environment-checks` für prod; Report als Artifact `environment-test-report-prod-<Version>` |

**Ausnahmen.** Die automatischen Kriterien kennen keine Ausnahme; wer sie umgehen will, ändert
sie per Pull Request mit Begründung. Es gibt genau zwei bewilligte Abweichungen:

- **«Freigegeben mit Auflagen»** bei Fehlern der Klasse «mittel» (G4-3). Bewilligt der Product
  Owner, im Protokoll mit Auflage und Frist (spätestens im nächsten Release).
- **Notfall-Hotfix** (Szenario C in `environments.md`): Die Abnahme wird auf den Fehlerbereich,
  den Regressionstest und die Kern-Testfälle verkürzt. G1 bis G3, die Smoke-Tests und die
  Umgebungsprüfungen bleiben unverändert. Bewilligen Product Owner und Betrieb gemeinsam; das
  Protokoll wird spätestens am nächsten Arbeitstag vervollständigt.

### Fehlerklassifikation

| Klasse | Bedeutung | Beispiel aus TicTacTest | Freigabe nach prod |
|---|---|---|---|
| **kritisch** | Das Spiel ist nicht benutzbar, oder prod ist ungeschützt | Das Jar startet auf der Instanz nicht; Port 22 auf prod ist offen | verhindert |
| **hoch** | Eine Kernfunktion liefert ein falsches Ergebnis oder stürzt ab; es gibt keinen Umweg | Die Gewinnerkennung meldet einen falschen Gewinner; ein Tippfehler beendet die Partie (der frühere Fehler im `HumanPlayer`) | verhindert |
| **mittel** | Eine Funktion ist eingeschränkt, aber es gibt einen Umweg, und das Spiel bleibt spielbar | Die Versionsanzeige im Frontend zeigt «nicht verfügbar», obwohl das Spiel läuft; auf staging fehlt der STAGING-Hinweis | nur als «freigegeben mit Auflagen», mit Frist |
| **gering** | Kosmetisch, ohne Auswirkung auf das Spielen | Tippfehler in den Spielregeln auf der Seite; eine Farbe passt nicht | nicht verhindert; ins Backlog |

**Regel:** «kritisch» und «hoch» verhindern jede Freigabe nach prod, auch nach einem
Rollback-Ziel (Abschnitt 12). Rückmeldungen aus der Validierung werden wie Fehler eingestuft.
Die Einstufung nimmt die Testerin vor; im Zweifel gilt die höhere Klasse.

---

## 11. Freigabe nach prod

Der Übergang von staging nach prod ist der kritischste: Danach trifft ein Fehler echte
Spielerinnen und Spieler. Dieser Abschnitt beschreibt den Soll-Ablauf für ein Team von fünf
bis acht Personen mit echten Spielenden und in 11.7, was davon ich allein umsetze.

### 11.1 Rollen

| Rolle | Aufgabe bei der Promotion nach prod |
|---|---|
| **Entwicklerin** | baut und taggt den Release, behebt Fehler, ergänzt Tests; gibt **nicht** frei, was sie selbst erstellt hat |
| **Reviewerin** | prüft Pull Requests (G1-4) |
| **Testerin** | führt die Abnahme-Testsuite auf staging durch, schreibt das Testprotokoll, stuft Fehler ein (G4-2, G4-3) |
| **Product Owner** | validiert neue Funktionen («ist das, was gebaut wurde, das, was gewünscht war?»), fasst Rückmeldungen zusammen (G4-4), entscheidet bei Konflikten zwischen Verifikation und Validierung (11.5) |
| **Betrieb** (Release Manager) | Required Reviewer im Environment `prod`: gibt die Promotion frei (G4-7), löst Rollbacks aus, verwaltet Zugangsdaten und Infrastruktur, beobachtet prod |
| **Beta-Testende** | spielen auf staging und melden zurück, was unklar oder störend ist (G4-4) |

### 11.2 Verifikation oder Validierung?

*Verifikation:* Bauen wir das Produkt richtig (erfüllt es Anforderungen und Spezifikation)?
*Validierung:* Bauen wir das richtige Produkt (hilft es den Nutzenden, und verwenden sie es wie
gedacht)? Bis ein Release auf staging ist, wird vor allem verifiziert. Auf staging läuft er so,
wie ihn später die Spielenden sehen; erst dort ist Validierung möglich.

| Kriterium (Gate G4) | Verifikation oder Validierung | Wer prüft |
|---|---|---|
| G4-1 G1 bis G3 erfüllt (Tests, Gates, Smoke, Umgebungsprüfung) | Verifikation | Pipeline |
| G4-2 Abnahme-Testsuite bestanden | überwiegend Verifikation (Spielregeln im Frontend gegen die Anforderung); Bedienbarkeit im Browser streift die Validierung | Testerin |
| G4-3 Fehlerklassen | Verifikation (Abgleich mit der Anforderung) | Testerin, Product Owner bestätigt |
| G4-4 Rückmeldungen der Nutzenden | **Validierung** | Product Owner, Beta-Testende, Team |
| G4-5 gleiches Artefakt, Entscheid im Protokoll | Verifikation | Pipeline |
| G4-6 Abnahme nicht veraltet | Verifikation | Pipeline |
| G4-7 Freigabe | Entscheid auf Grundlage von beidem | Betrieb |

### 11.3 Validierung auf staging

| Validierung | Wer | Dauer | Rückmeldung ins Team |
|---|---|---|---|
| **Abnahme neuer Funktionen:** Ist das, was gebaut wurde, das, was gewünscht war? | Product Owner | etwa 30 Minuten am Tag des Deployments | Kommentar im Pull Request bzw. im Testprotokoll |
| **Dogfooding:** Das Team spielt die neue Version auf staging selbst, im Arbeitsalltag | alle im Team | 2 Arbeitstage | Issue mit dem Label `staging-feedback` |
| **Beta-Testende:** Verstehen neue Spielerinnen und Spieler die Bedienung im Browser? Macht das Spiel gegen den Computer Spass, oder ist er zu stark (der `PerfectPlayer` verliert nie)? | 3 bis 5 ausgewählte Personen | je etwa 20 Minuten, innerhalb von 2 Tagen | Kurzes Formular mit drei Fragen; der Product Owner überträgt Befunde als Issues und fasst sie im Protokoll zusammen |

Die Validierung läuft parallel zur Abnahme der Testerin. Die Frist von 7 Kalendertagen aus G4-6
umfasst beides.

### 11.4 Wer darf freigeben?

Freigeben darf, wer im Environment `prod` als Required Reviewer eingetragen ist (Rolle
*Betrieb*, mindestens zwei Personen, damit immer jemand erreichbar ist). Die Person, die den
Release **erstellt** hat, darf ihn nicht freigeben (Vier-Augen-Prinzip): Wer Code geschrieben
und getaggt hat, beurteilt ihn mit Betriebsblindheit. GitHub bietet dafür die Einstellung
«Prevent self-review» am Environment. Wer den Release **abgenommen** hat (die Testerin), darf
freigeben: Sie kennt das Testprotokoll am besten und hat den Release nicht gebaut.

### 11.5 Konflikt: Verifikation grün, Beta-Testende finden die Bedienung verwirrend

Ob der Release nach prod darf, **entscheidet der Product Owner**, nicht die Entwicklerin und
nicht der Betrieb. Die Rückmeldung wird wie ein Fehler eingestuft (Fehlerklassifikation):

- Spielende können das Spiel trotz der Verwirrung nutzen (Klasse «mittel»): «freigegeben mit
  Auflagen», die Verbesserung kommt in den nächsten Release, bei Bedarf mit Hinweis auf der Seite.
- Spielende kommen nicht zum Spielen (Klasse «hoch»): abgelehnt.

Der Betrieb gibt gegen ein Nein des Product Owners nicht frei. Die Entscheidung mit Begründung
steht im Protokoll.

### 11.6 Grundlage, Gültigkeit und abgelehnter Release

**Worauf stützt sich die Freigabe?** Auf drei Dinge: (1) die Resultate der Gates G1 bis G3
(Workflow-Läufe), (2) das Testprotokoll der Abnahme `docs/abnahme/<version>.md` mit Entscheid
und Fehlerklassen, (3) die Rückmeldungen der Validierung, zusammengefasst im Protokoll. Der
Link zum Protokoll steht im Freigabe-Kommentar bzw. im Release.

**Wie lange ist eine Freigabe gültig?** Sie gilt nur für **diese Version** (Tag und Prüfsumme
des Jars) und nur, solange (a) die Abnahme höchstens 7 Kalendertage alt ist, (b) staging noch
auf dieser Version läuft und (c) kein «kritischer» oder «hoher» Fehler bekannt wurde. Vergehen
Tage zwischen Abnahme und Promotion, gilt: Läuft eine der Bedingungen ab, wiederholt die
Testerin die Abnahme (mindestens Smoke-Tests, Umgebungsprüfungen und die Kern-Testfälle) und
trägt das Datum im Protokoll nach. Abgelaufene AWS-Zugangsdaten (Learner Lab) ändern die
Gültigkeit nicht; der Workflow bricht mit einer klaren Meldung ab und wird nach der Erneuerung
der Zugangsdaten wiederholt (`docs/deployment.md`).

**Abgelehnter Release (Szenario B in `environments.md`).** Er wird im Protokoll mit dem Entscheid
«abgelehnt» festgehalten, und der GitHub-Release wird als *Pre-release* markiert (Hinweis für
Menschen). Technisch erzwungen wird es dort, wo jedes Deployment nach prod durchläuft: Der
Deploy-Workflow prüft bei `environment = prod` (G4-5), dass das Protokoll der Version den Entscheid
«freigegeben» oder «freigegeben mit Auflagen» enthält und keinen Widerruf. Die Prüfung gilt für
die Promotion **und** für einen manuellen Start (Re-Deploy, Rollback), sodass ein abgelehnter
Release prod auch von Hand nicht erreicht. Behoben wird der Fehler im nächsten Release; prod
erhält dann alle Änderungen seit der laufenden Version, auch die aus dem abgelehnten Release
(Szenario B: die Änderungserkennung vergleicht mit der Version auf prod).

### 11.7 Meine Realität als Einzelperson

| Was ich umsetze | Was nicht geht |
|---|---|
| Alle automatischen Gates (G1-1 bis G1-3, G2, G3, G4-1, G4-5, G4-6, G5) | Code Review durch eine zweite Person (G1-4): Die Pull Requests merge ich selbst (offener Punkt 5) |
| Abnahme-Testsuite und schriftliches Testprotokoll mit Fehlerklassen und Entscheid (G4-2, G4-3) | Vier-Augen-Prinzip bei der Freigabe: «Prevent self-review» schaltet mich aus, deshalb ist es aus |
| Freigabe als bewusster Klick im Environment `prod` (Required Reviewer bin ich selbst) | Rollen Testerin, Product Owner, Betrieb, Beta-Testende: Alles bin ich |
| Schriftliche Abnahme-Testfälle **vor** dem Test, nicht nach Gefühl | Validierung durch echte Nutzende (G4-4) |

**Was geht verloren,** wenn dieselbe Person entwickelt, abnimmt und freigibt: das Gegenlesen
(Betriebsblindheit: Ich teste, was ich ohnehin erwarte), die unabhängige Einschätzung der
Schwere eines Fehlers und die Validierung, ob andere das Spiel verstehen. Die Freigabe ist dann
eher ein Protokoll meiner eigenen Entscheidung als eine Kontrolle.

**Wie ich damit umgehe:** Alles, was sich automatisieren lässt, ist automatisiert und lässt sich
nicht umgehen (auch nicht von mir selbst, G4-5). Die Abnahme folgt einer vorher geschriebenen
Testsuite und einem Protokoll. Zwischen Abnahme und Freigabe liegt eine Pause von mindestens
einer Stunde, in der ich das Protokoll noch einmal lese. Mitlernende oder die Lehrperson
spielen die Version als Beta-Testende, wenn sie Zeit haben, und ihre Rückmeldungen kommen als
Issues ins Protokoll. Die zwei Ausnahmen G1-4 und G4-7 sind hier bewusst als nicht erfüllbar
ausgewiesen und nicht als «erfüllt» abgehakt.

---

## 12. Rollback

Ein Rollback setzt prod auf eine frühere Version zurück. Das technische Vorgehen steht in
[`environments.md`](environments.md), Abschnitt 4.4 (Workflow «Deploy» mit früherer Version,
beide Teile, `environment = prod`). Hier stehen die Bedingungen.

**Gelten dieselben Bedingungen wie bei einer Promotion?** Nein, verkürzt. Ein Rollback ist ein
Notfallmittel und muss in wenigen Minuten gehen; das Artefakt wurde schon einmal geprüft.

| Bedingung | Promotion | Rollback |
|---|---|---|
| Gates G1 bis G3 für die Zielversion | ja, neu | nein (liegen aus der damaligen Promotion vor) |
| Abnahme, Validierung (G4-2 bis G4-4, G4-6) | ja | nein |
| Artefakt aus dem GitHub-Release, nichts neu gebaut | ja | ja |
| Entscheid im Protokoll «freigegeben» oder «freigegeben mit Auflagen», kein Widerruf (G4-5) | ja | **ja, auch hier** |
| Freigabe im Environment `prod` | ja | **ja**, durch den Betrieb (eine zweite berechtigte Person), Begründung im Kommentar |
| Smoke-Tests und Umgebungsprüfungen danach (G5) | ja | **ja** |

**Wie wird ausgelöst?** Workflow `Deploy` von Hand: `environment = prod`, die gewünschte Version, Option `rollback`. Der Workflow prüft, dass die Zielversion älter ist als die laufende (sonst ist es eine Promotion mit allen Gates), dass das Protokoll der Zielversion «freigegeben» sagt und nicht widerrufen ist, wartet auf die Freigabe im Environment `prod` und führt danach Smoke-Tests und Umgebungsprüfungen aus. Das Frontend und das Jar werden aus dem Release der Zielversion geholt, nichts wird neu gebaut.

**Wer darf auslösen?** Der Betrieb (Release Manager, auch dessen Stellvertretung). Jede andere
Person meldet den Fehler und lässt zurücksetzen. Die Freigabe im Environment `prod` ist technisch
nicht umgehbar; mit zwei Berechtigten bleibt das Vier-Augen-Prinzip auch im Notfall in Minuten
möglich.

**Auf welche Versionen darf zurückgesetzt werden?**

- nur auf Versionen mit Entscheid «freigegeben» oder «freigegeben mit Auflagen» im Protokoll,
  also nie auf einen abgelehnten oder widerrufenen Release;
- in der Regel auf die letzte gute Version, die auf prod lief; auf ältere nur, wenn der Betrieb
  Konfiguration (und, falls es Daten gäbe, deren Format) als verträglich geprüft hat;
- nie auf eine Version mit bekanntem Fehler der Klasse «kritisch» oder «hoch».

Der Release, von dem zurückgesetzt wird, bekommt im Protokoll einen **Widerruf** (Datum,
Begründung) und darf nicht erneut befördert werden. Der Fehler wird im normalen Ablauf oder
als Hotfix behoben (Szenario D).

**Wie wird nach einem Rollback geprüft, dass prod wieder funktioniert?** Der Deploy-Workflow
prüft die Versionsabfrage und führt danach dieselben Kriterien aus wie nach einer Promotion
(G5): Smoke-Tests und Umgebungsprüfungen. Zusätzlich spielt der Betrieb eine Partie von Hand.
Ist ein Kriterium rot, wird eskaliert: weiterer Rollback auf die vorletzte gute Version oder
Hotfix. Der Vorfall wird als Issue festgehalten (Version vorher und nachher, Ursache, Zeit).

---

## 13. Kapazität (theoretisch)

Die Web-Konsole startet für jede Verbindung eine eigene JVM, und die Instanz (`t2.micro`) hat
nur wenig Arbeitsspeicher. Dieser Abschnitt ist **theoretisch**; es gibt keine Messwerte und
keinen Lasttest. Die Zahlen sind Annahmen, die geprüft werden müssten.

### Anforderung (TZ-N01)

> prod trägt **10 gleichzeitige Partien** (Verbindungen zur Web-Konsole). Dabei erscheint das
> Spielfeld bei mindestens 95 % der neuen Verbindungen innerhalb von **3 Sekunden**, es gibt
> keinen Out-of-Memory-Abbruch und keinen Neustart des Dienstes, und die Instanz hat
> mindestens **150 MB** verfügbaren Arbeitsspeicher (`MemAvailable`).

**Begründung:** Das Team besteht aus fünf bis acht Personen, dazu kommen einige Beta-Testende;
gleichzeitig spielen werden realistisch höchstens acht. Zehn gibt eine Reserve von gut 25 % und
entspricht dem Limit `max_clients = 10` in OpenTofu. 3 Sekunden sind die Zeit, nach der jemand
auf eine leere Seite zu warten beginnt, sich zu fragen, ob sie kaputt ist.

### Abschätzung

| Grösse | Annahme | Woher die Angabe |
|---|---|---|
| Arbeitsspeicher der Instanz | 1 GB (`t2.micro`) | AWS-Dokumentation zum Instanztyp |
| Grundlast (Betriebssystem, SSM-Agent, nginx, ttyd) | 350 bis 450 MB | `free -m` auf der leeren Instanz (staging) |
| Speicher pro Partie | etwa 40 MB (eine kleine JVM mit Resident Set Size); im Code von OpenTofu steht dieselbe Annahme | `ps -o rss` der `java`-Prozesse bei 1, 5 und 10 Verbindungen; zur Kontrolle `-XX:NativeMemoryTracking=summary` |
| Verfügbar für Partien | 1000 MB − 400 MB = etwa 600 MB | Rechnung |
| Partien, die passen | 600 MB / 40 MB = **etwa 15**; mit Reserve für Spitzen und Dateicache **10 bis 12** | Rechnung |

Ein zweiter Engpass ist die **CPU**: Eine JVM zu starten braucht etwa eine CPU-Sekunde, die
Instanz hat einen Kern, und `t2.micro` rechnet mit CPU-Guthaben (Basisleistung etwa 10 %). Wenn
zehn Personen gleichzeitig verbinden, startet das etwa zehn JVMs auf einem Kern; das Spielfeld
erscheint dann nach mehreren Sekunden, und ein aufgebrauchtes Guthaben verlangsamt alles weiter.
Der Speicher wird also vermutlich nicht der erste Engpass sein, sondern die Startzeit.

### Lasttest planen

- **Umgebung:** staging (gleicher Instanztyp, gleiche Konfiguration), nicht prod: Die Last träfe
  echte Spielende, ein Speichermangel würde den Dienst auf prod beenden, und das verbrauchte
  CPU-Guthaben würde prod danach verlangsamen.
- **Werkzeug:** k6 (Skripte in JavaScript; für WebSockets gibt es das Modul `k6/websockets`).
  Alternativen: Gatling, Locust, Artillery oder JMeter mit WebSocket-Plugin. ttyd spricht
  WebSocket, das Skript muss das Handshake-Format von ttyd nachbilden; Vorlage ist der Code der
  Seite, die ttyd ausliefert.
- **Szenario:** Anstieg von 0 auf 10 gleichzeitige Verbindungen in 30 Sekunden, 5 Minuten halten.
  Jede virtuelle Nutzerin verbindet, wartet auf das Spielfeld, spielt mit 2 bis 5 Sekunden
  Denkpause eine ganze Partie, trennt und verbindet neu. Danach 1 Minute lang 12 Verbindungen,
  um das Verhalten über der Grenze zu sehen.
- **Gemessen wird:** Zeit bis zum ersten Spielfeld (95. Perzentil), Fehlerrate der Verbindungen,
  `MemAvailable` und Anzahl `java`-Prozesse auf der Instanz (alle 10 Sekunden über SSM),
  CPU-Guthaben (CloudWatch), Neustarts von `tictactest.service`.
- **Bestanden**, wenn das 95. Perzentil unter 3 Sekunden bleibt, keine Verbindung bei 10 Nutzenden
  fehlschlägt, `MemAvailable` über 150 MB bleibt und der Dienst nicht neu startet.
  **Abbruch**, wenn die Fehlerrate über 5 % steigt, `MemAvailable` unter 50 MB fällt oder der
  Dienst neu startet.

### Aussagekraft, wenn staging kleiner ist als prod

Ist staging **kleiner**, zeigt ein bestandener Test nur eine untere Schranke: Auf prod würde es
vermutlich ebenfalls reichen, garantiert ist es nicht, weil sich Engpässe verschieben (CPU
statt Speicher, Netzwerk, `max_clients`). Fällt der Test durch, sagt er über prod fast nichts.
Deshalb haben staging und prod denselben Instanztyp (`environments.md`, Abschnitt 2.1); nur
`max_clients` und die Grösse dürfen abweichen, und der Lasttest läuft mit den Werten von prod.

### Verhalten bei Überlast

Wollen mehr Personen spielen, als die Instanz verträgt, passiert ohne Grenze vermutlich Folgendes:
Jede Verbindung startet eine JVM, der Speicher geht aus, der Kernel beendet einen Prozess
(Out-of-Memory-Killer), und **alle** laufenden Partien brechen ab. Mit `max_clients = 10` weist
ttyd weitere Verbindungen ab; die bestehenden Partien laufen weiter. Wünschenswert ist:

- eine **harte Obergrenze** (`max_clients`), die kleiner ist als das, was der Speicher trägt;
- eine **verständliche Meldung** im Frontend («Gerade sind alle Plätze besetzt, bitte später
  noch einmal»), statt eines leeren Rahmens; 📄 das Frontend kennt das heute nicht;
- bestehende Partien bleiben unberührt, die neue Verbindung wird abgewiesen;
- ein Alarm (📄 CloudWatch), wenn die Grenze oft erreicht wird: ein Zeichen für eine grössere
  Instanz.

---

## 14. Abnahme auf staging

Die Abnahme prüft einen Release auf staging, **bevor** er nach prod darf (Gate G4-2). Sie ergänzt
die automatischen Gates um das, was kein Test sieht: das Zusammenspiel von Frontend, Web-Konsole und
Backend im Browser, die Darstellung und die Bedienbarkeit.

### Abnahme-Testsuite

**Auswahl und Begründung.** Die Unit-, Integrations- und E2E-Tests (TF-01 bis TF-22, E2E-01 bis
E2E-08) prüfen die Spiellogik gründlich, aber gegen Klassen, nicht gegen das ausgelieferte
Produkt. Die Smoke-Tests prüfen, dass etwas antwortet, nicht dass ein Spiel gespielt werden kann.
Für das Frontend gibt es keine automatischen Tests. Die Abnahmefälle decken deshalb genau
diese Lücken ab, und sie wiederholen die Logiktests nicht:

| Lücke der automatischen Tests | Abnahmefälle |
|---|---|
| Was ein Mensch im Browser sieht (Banner, Regeln, Versionen, Darstellung) | AB-01 bis AB-03, AB-11 |
| Das Terminal startet wirklich ein Spiel (nicht nur: der Webserver antwortet) | AB-04, AB-05 |
| Ein ganzer Spielablauf über Frontend, Konsole und Backend | AB-06 |
| Verhalten bei Fehleingaben, wie auf der Seite beschrieben | AB-07, AB-08 |
| Bedienung (Neues Spiel, mehrere Partien gleichzeitig) | AB-09, AB-10 |

Wenige Fälle genügen, weil die Logik schon abgesichert ist; der Aufwand liegt bei etwa 15 Minuten.
Der Computergegner (`GreedyPlayer`) wählt immer das erste freie Feld. Deshalb sind die
erwarteten Ergebnisse vorhersagbar.

| ID | Testziel | Testschritte | Erwartetes Ergebnis |
|---|---|---|---|
| AB-01 | TZ-A01, TZ-U03 | Seite von staging im Browser öffnen | Oben der Hinweis «STAGING – Testumgebung, nicht das echte Spiel»; Seitentitel «TicTacTest (Cloud-Version)» |
| AB-02 | TZ-A01 | Abschnitt «Spielregeln» lesen | Fünf Regeln sichtbar und lesbar: Spielerfarben, Feldnummern 0 bis 8, Eingabe, Gewinn, Ende bei ungültigem Feld |
| AB-03 | TZ-S01, TZ-S02 | Fusszeile ansehen | «Backend: X.Y.Z» und «Frontend: X.Y.Z» mit der Version des Releases; weder «…» noch «nicht verfügbar» |
| AB-04 | TZ-A01, TZ-08 | Seite neu laden, auf das Terminal warten | Innert 5 Sekunden erscheint im Rahmen «Willkommen bei TicTacTest!», das Brett mit den Feldnummern 0 bis 8 und die Aufforderung «where to to put the next CROSS? (0-8):» |
| AB-05 | TZ-06 | `4` eingeben, Enter | X steht auf Feld 4, der Computer hat O auf Feld 0 gesetzt, das Brett wird neu angezeigt |
| AB-06 | TZ-01, TZ-05 | Neue Partie, nacheinander `4`, `2`, `6` eingeben | Der Computer spielt Feld 0 und danach Feld 1; nach `6` steht X auf 2, 4, 6 und «...and the winner is: CROSS» erscheint |
| AB-07 | TZ-10 | Neue Partie, `abc` eingeben | Meldung «'abc' is not a valid number -- please enter a value between 0 and 8.» und erneute Aufforderung; die Partie läuft weiter |
| AB-08 | TZ-04 | Neue Partie, `4`, danach nochmals `4` eingeben | Die Partie endet mit der Meldung «cannot play to position 4», wie in den Spielregeln beschrieben |
| AB-09 | TZ-A01 | Nach Spielende «Neues Spiel» klicken | Das Terminal startet eine neue Partie mit leerem Brett (Begrüssung und Feldnummern) |
| AB-10 | TZ-A01, TZ-N01 (Stichprobe) | Die Seite in einem zweiten Browser-Tab öffnen, in beiden Tabs spielen | Zwei unabhängige Partien, keine beeinflusst die andere |
| AB-11 | TZ-A01, TZ-V01 | Browserfenster auf Smartphone-Breite (etwa 390 Pixel) verkleinern | Kein waagrechtes Scrollen, Regeln lesbar, Terminal bedienbar |

**Grenzen:** Alle Fälle laufen von Hand. Die Fälle prüfen nicht, wie sich das Spiel unter Last verhält (Abschnitt 13)
und nicht, wie die Seite in verschiedenen Browsern aussieht (Abnahme in einem Browser, aktuelle
Version; Firefox und Safari bleiben unbeachtet).

### Ablage der Protokolle und Ablauf

- **Ort:** `docs/abnahme/<Version>.md` (z. B. `docs/abnahme/1.2.0.md`), Vorlage
  `docs/abnahme/TEMPLATE.md`. Das Protokoll liegt auf `main`; die Pipeline liest es dort
  (`scripts/check-release-protocol.sh`) und blockiert prod, wenn der Entscheid nicht
  «freigegeben» oder «freigegeben mit Auflagen» lautet.
- **Ablauf:** Release ist auf staging und alle automatischen Gates sind grün (G1 bis G3). Dann:
  Entwurf des Protokolls aus der Vorlage, Abnahmefälle in genau dieser Reihenfolge durchführen,
  Ergebnis pro Fall eintragen, Fehler einstufen (Abschnitt 10), Entscheid mit Begründung,
  Protokoll per Pull Request nach `main`. Erst danach lässt sich die Promotion starten.
- **Nur ein Abnahmeprotokoll pro Version.** Wird die Abnahme wiederholt (z. B. nach Ablauf von
  7 Tagen), wird dasselbe Protokoll ergänzt: neues Abnahmedatum, die Abnahme der früheren Läufe
  bleibt in der Git-Historie.
