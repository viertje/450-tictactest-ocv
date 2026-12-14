# Deployment von TicTacTest (Auftrag 2 und 3, 324-3)

Stand: 24.11.2026. Die Abschnitte mit "Ergebnis:" werden nach dem jeweiligen Test
mit den eigenen Beobachtungen ergänzt.

## Überblick

```
Browser --> Frontend (S3 Static Website, bettet das Terminal ein)
   |
   v
EC2-Instanz: ttyd (Port 7681) --> java -jar <Jar aus dem Release>
             nginx (Port 80)  --> /version (laufende Backend-Version)
```

**Grundregel: Infrastruktur und Anwendung sind getrennt.**

| | Infrastruktur | Anwendung |
|---|---|---|
| Was | Instanz, feste IP, Buckets, Security Group, Dienst, nginx, Frontend-Konfiguration | Jar und Frontend-Archiv eines Releases |
| Werkzeug | OpenTofu (`infra/`), `tofu apply` nur lokal | Deployment aus dem Release (`deploy.yml`) |
| Änderung | selten, bewusst | bei jedem Release |

Ein neuer Release braucht weder `tofu apply` noch eine neue Instanz.

## Entscheidungen

**Wie kommt das Jar auf die Instanz?** Die Pipeline lädt das Jar aus dem
GitHub-Release herunter und kopiert es in einen privaten S3-Bucket. Per
AWS Systems Manager (SSM) führt die Instanz dann das Skript
`tictactest-deploy <Version>` aus, holt das Jar über ihr Instance Profile aus
dem Bucket und startet den Dienst neu.

- Das Repository ist privat. Die Instanz müsste sich sonst bei GitHub mit einem
  Token anmelden, das dauerhaft auf dem Server läge.
- Es liegen keine Access Keys auf der Instanz: das Instance Profile genügt.
- Verworfene Alternativen: Direktdownload vom GitHub-Release (Token nötig),
  Kopieren per SSH (Port 22 für die Pipeline öffnen, privater Schlüssel in GitHub).

**Warum steht das Jar nicht in `user_data`?** `user_data` läuft nur beim ersten
Start der Instanz. Eine neue Version würde dort nicht ankommen. Mit
`user_data_replace_on_change = true` würde jede Änderung die Instanz löschen und neu
erstellen. Das widerspricht der Grundregel: die laufende Version ginge verloren und
jeder Release bräuchte ein `tofu apply`. Darum installiert `user_data` nur die
Umgebung (Java, ttyd, nginx, Dienst, Deploy-Skript) und enthält keine Version.

**Welche Version läuft nach einem Neustart?** Das Jar liegt auf der Platte der Instanz
(`/opt/tictactest/releases/`), der Link `current.jar` zeigt auf die aktive Version und
`VERSION` enthält die Nummer. Der systemd-Dienst ist aktiviert und startet beim Booten
genau dieses Jar. Nach `tofu destroy` und `tofu apply` ist die Platte leer: dann muss
die gewünschte Version neu deployt werden.

**Security Group: jede offene Port-Regel begründet**

| Port | Wer | Warum |
|---|---|---|
| 7681 | alle | Die Web-Konsole: Spielende verbinden sich mit ihrem Browser |
| 80 | alle | Versionsabfrage (nginx): Frontend und Pipeline lesen die laufende Version |
| 22 | nur eigene IP, standardmässig geschlossen | Nur zur Fehlersuche. Deployments laufen über SSM, nicht über SSH |

**SSM oder SSH für GitHub Actions?**

| | SSM `send-command` | SSH |
|---|---|---|
| Dafür | kein offener Port, kein Schlüssel in GitHub, Zugriff über AWS-Rechte steuerbar | einfach und überall verfügbar |
| Dagegen | braucht den SSM-Agent und passende Rechte der Rolle | Port 22 müsste für wechselnde GitHub-IP-Adressen offen sein, langlebiger privater Schlüssel als Secret |

**Frontend-Konfiguration.** OpenTofu schreibt `config.js` (URL der Web-Konsole und der
Versionsabfrage) in den Bucket, denn nur die Infrastruktur kennt die Adresse. Das
Frontend-Deployment synchronisiert mit `--delete`, aber mit `--exclude config.js`:
ausgeschlossene Dateien werden weder hochgeladen noch gelöscht. Das Archiv enthält
zwar ein `config.js` mit lokalen Werten, es überschreibt die Datei in der Cloud aber nie.

**Was darf nie in den öffentlichen Bucket?** Zugangsdaten, Schlüssel, State-Dateien,
`.tfvars` und das Backend-Jar (liegt im privaten Artefakt-Bucket).

**Outputs: vertraulich oder nicht?** Keiner der Werte ist ein Secret. Adressen und
Namen (Spiel-URL, Konsolen-URL, Elastic IP) sieht jede Besucherin ohnehin. Bucket-Namen
und Instanz-ID sind nicht geheim, aber auch nicht für die Öffentlichkeit gedacht. Sie
liegen deshalb in GitHub **Variables**, nicht in der Dokumentation oder im Code.

## Deployment von Hand (Auftrag 2, Teil 3)

Das Skript `scripts/deploy-manual.ps1` führt dieselben Schritte aus wie später die
Pipeline. Voraussetzungen: Lab gestartet, `aws-school` aktiv, `gh` angemeldet.

| Schritt | Befehl |
|---|---|
| 0. Infrastruktur erstellen (einmalig) | `tofu init`, `tofu plan`, `tofu apply` im Ordner `infra` |
| 1. Release-Dateien herunterladen | `gh release download v<Version> --repo viertje/450-tictactest-ocv --dir <Ordner>` |
| 2. Jar in den privaten Bucket | `aws s3 cp tictactest-<Version>.jar s3://<artifact_bucket>/releases/<Version>/` |
| 3. Instanz deployt das Jar | `aws ssm send-command --instance-ids <id> --document-name AWS-RunShellScript --parameters file://params.json` (Befehl: `/usr/local/bin/tictactest-deploy <Version>`) |
| 4. Auf das Ende warten, Ausgabe lesen | `aws ssm wait command-executed ...`, `aws ssm get-command-invocation ...` |
| 5. Version prüfen | Abfrage der Versionsadresse (`version_url`) liefert `<Version>` |
| 6. Frontend entpacken und hochladen | `aws s3 cp <Ordner> s3://<frontend_bucket> --recursive --exclude "config.js"`, danach `aws s3 sync ... --delete --exclude "config.js"` (nur zum Löschen alter Dateien; `sync` allein überspringt Dateien mit gleicher Grösse und älterem Zeitstempel) |
| 7. Frontend prüfen | `<game_url>/version.txt` liefert `<Version>` |

Aufruf: `.\scripts\deploy-manual.ps1 -Version 1.1.0`, nur Frontend mit `-SkipBackend`.

**Release A** (Version): Ergebnis: _(eintragen: Version, ob die richtigen Versionen im Browser angezeigt werden)_

**Release B** (Version, sichtbare Änderung im Frontend): Ergebnis: _(eintragen)_ `tofu plan`
zeigt danach: _(eintragen: "No changes")_

## Robustheit (Auftrag 2, Teil 4)

1. **Session beenden und neu starten.** Ergebnis: _(läuft die App wieder? gleiche URL? gleiche Version?)_
2. **Einrichtung der Instanz ändern** (z. B. `max_clients` in `user_data`). Ergebnis: _(was zeigt `tofu plan`, was passiert mit Instanz, IP und Version?)_
   Hintergrund: Mit `user_data_replace_on_change = false` wird die Instanz nicht ersetzt,
   das neue `user_data` läuft aber nicht erneut (cloud-init führt es nur beim ersten Start aus).
3. **`tofu destroy`, dann `tofu apply`.** Ergebnis: _(welche Werte ändern sich: IP, Bucket-Namen, Instanz-ID? Was ist nötig, bis wieder dieselbe Version läuft?)_

## Secrets-Konzept (Auftrag 3, Teil 1)

**Welche Zugangsdaten braucht die Pipeline?**

| Zugangsdaten | Woher | Gültigkeit |
|---|---|---|
| `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` | AWS Learner Lab, "AWS Details" | bis zum Ende der Lab-Session (etwa 4 Stunden) |
| `GITHUB_TOKEN` | wird von GitHub pro Lauf automatisch erzeugt | nur für die Dauer des Laufs, nur Lesezugriff auf Inhalte |

**Wohin gehört was?**

| | GitHub Secrets | GitHub Variables |
|---|---|---|
| Inhalt | verschlüsselt, nach dem Speichern nicht mehr lesbar, in Logs maskiert | normaler Klartext, einsehbar |
| Unsere Werte | die drei AWS-Zugangsdaten | `AWS_REGION`, `INSTANCE_ID`, `ARTIFACT_BUCKET`, `FRONTEND_BUCKET`, `VERSION_URL`, `FRONTEND_URL` |

**Abgelaufene Credentials.** Die Zugangsdaten laufen nach jeder Session ab.

- Nach "Start Lab" setzt `scripts/refresh-aws-secrets.ps1` die drei Secrets neu (aus
  `~/.aws-school/credentials`).
- Löst ein Release mit abgelaufenen Zugangsdaten das Deployment aus, schlägt der Schritt
  "Check AWS credentials" mit einer klaren Meldung fehl. Der Release selbst existiert dann
  trotzdem. Nach dem Auffrischen der Secrets wird die Version mit dem Workflow "Deploy"
  (Run workflow, Version eingeben) nachgeholt.
- Ergebnis des Tests mit abgelaufenen Credentials: _(eintragen)_

**Wer sieht oder nutzt die Secrets?**

- Wer Schreibrechte im Repository hat, kann Workflows ändern, die ein Secret verwenden.
  Gelesen werden kann es nach dem Speichern nicht.
- In Logs werden Secrets maskiert (`***`). Trotzdem werden sie nie mit `echo` ausgegeben,
  und die Logs werden nach jedem Lauf geprüft.
- Pull Requests aus Forks erhalten keine Secrets. Das Deployment läuft ausserdem nur bei
  einem Tag-Push, nicht bei Pull Requests.

**Schaden bei einem Leak.** Mit den Zugangsdaten könnte jemand bis zum Ende der Session
im Lern-Konto Ressourcen anlegen oder löschen und das Budget aufbrauchen. Die Folgen sind
begrenzt, weil das Konto eine Sandbox ist und die Zugangsdaten bald ablaufen.
Reaktion: Lab-Session beenden (das macht die Zugangsdaten ungültig), Secrets in GitHub
löschen oder ersetzen, Konto auf unbekannte Ressourcen prüfen.

**Wie macht man es in einem echten Unternehmen?** Mit **OIDC** (OpenID Connect): GitHub
Actions weist sich bei AWS mit einem kurzlebigen Token aus und übernimmt damit eine
IAM-Rolle, deren Vertrauensrichtlinie auf Repository, Branch oder Environment
eingeschränkt ist. Es gibt keine gespeicherten, langlebigen Schlüssel. Im Learner Lab
geht das nicht, weil dort keine IAM-Rollen erstellt werden dürfen.

## GitHub Environments: Secrets-Konzept für staging und prod (Auftrag 324-2, Teil 4)

Die Pipeline muss wissen, **wohin** sie deployt. Dafür gibt es die GitHub Environments
`staging` und `prod`. Ein Job, der `environment: staging` angibt, sieht nur die Variablen
und Secrets von staging. Gibt es einen Namen im Repository und im Environment, gilt der Wert
des Environments. Dieser Abschnitt ersetzt die Tabelle «Wohin gehört was?» weiter oben.

**Wohin gehört was?**

| Wert | Ort | Begründung |
|---|---|---|
| `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` | **Repository-Secrets** | gleich für beide Umgebungen, weil beide im selben Learner-Lab-Konto liegen. Sie laufen nach der Session ab und werden mit `scripts/refresh-aws-secrets.ps1` erneuert. Ein Environment-Secret müsste man doppelt pflegen. |
| `AWS_REGION` | **Repository-Variable** | gleich für beide Umgebungen |
| `INSTANCE_ID`, `ARTIFACT_BUCKET`, `FRONTEND_BUCKET`, `VERSION_URL`, `FRONTEND_URL` | **Environment-Variablen** `staging` und `prod`, in beiden mit **denselben Namen** | unterscheiden sich pro Umgebung. Keine Geheimnisse (Adressen und Namen), deshalb Variablen. Dank gleicher Namen ist der Deploy-Job für beide Umgebungen identisch, nur `environment:` unterscheidet sich. |
| `GITHUB_TOKEN` | wird von GitHub pro Lauf erzeugt | nur Lesezugriff auf den Inhalt |
| Environment-Secrets | **keine nötig** | Die Pipeline deployt über SSM, nicht über SSH. Es gibt keinen Schlüssel, den ein Environment kennen müsste. Würde man über SSH deployen, bekäme jede Umgebung einen eigenen privaten Schlüssel als Environment-Secret. |
| State-Dateien, `.tfvars`, private SSH-Schlüssel | **nicht in GitHub** (und nicht im Repository) | State kann sensible Werte enthalten, die Schlüssel liegen nur auf dem eigenen Rechner |

**Setzen.** `scripts/set-github-variables.ps1 -Environment staging|prod` liest die Outputs
(`github_variables`) aus `infra/envs/<umgebung>`, legt das Environment bei Bedarf an und setzt
die Variablen dort. Die Umgebung ist ein Pflichtparameter ohne Vorgabe, und die Werte stammen
immer aus dem State derselben Umgebung. So landet kein Wert von staging versehentlich in prod.

**Nach dem Setzen die alten Variablen auf Repository-Ebene löschen** (`INSTANCE_ID`, `ARTIFACT_BUCKET`,
`FRONTEND_BUCKET`, `VERSION_URL`, `FRONTEND_URL`). Fehlt in einem Environment ein Wert, würde sonst
stillschweigend der alte Repository-Wert verwendet. Ohne die alten Werte bricht der Schritt
«Check inputs» mit einer klaren Meldung ab.

**Frage: Welche Werte müssen nach `tofu destroy` und `tofu apply` angepasst werden? Wie vergisst man keinen?**

- **Sicher neu:** `INSTANCE_ID` (neue Instanz) und `VERSION_URL` (enthält die neue Elastic IP).
- **Meist gleich:** `ARTIFACT_BUCKET`, `FRONTEND_BUCKET` und `FRONTEND_URL`, weil sie nur vom
  `name_prefix` und der Konto-ID abhängen. Sie ändern sich aber, sobald das Konto oder der Präfix wechselt.
- **Deshalb nicht einzeln entscheiden:** Nach jedem `apply` wird das Skript für die betroffene Umgebung ausgeführt
  und setzt **alle** Werte aus den Outputs. Danach zeigt es `gh variable list` an, zum Vergleichen mit `tofu output`.
- **Zweites Netz:** Der Deploy-Job bricht ab, wenn eine Variable leer ist, und prüft nach dem Deployment die Versionsabfrage.
  Eine veraltete `INSTANCE_ID` oder `VERSION_URL` fällt damit beim nächsten Deployment sofort auf.
- **Nach dem Skript:** Wird nach dem Neuaufbau einer Instanz sofort deployt, kann das Deploy-Skript noch fehlen, weil das
  First-Boot-Skript noch läuft (siehe `environments.md`, Abschnitt 6.3). Ein paar Minuten warten, dann wiederholen.

**Nachweis: derselbe Job, andere Werte.** Der Workflow `show-environment.yml` (Start von Hand mit Auswahl der Umgebung) gibt
nur Variablen aus, keine Secrets. Läufe: [staging](https://github.com/viertje/450-tictactest-ocv/actions/runs/48094421960) (Job «Show staging», Umgebungs-URL `tictactest-frontend-…`), [prod](https://github.com/viertje/450-tictactest-ocv/actions/runs/48094441893) (Job «Show prod», Umgebungs-URL `tictactest-prod-frontend-…`).

## Änderungen zwischen Releases erkennen (Auftrag 3, Teil 2)

> **Seit Auftrag 324-3 überholt:** Die Erkennung vergleicht nicht mehr mit dem vorherigen
> Release-Tag, sondern pro Teil mit der Version, die **in der Zielumgebung** läuft
> (Abschnitt «Änderungserkennung pro Umgebung» unten). Die Pfadregeln gelten weiterhin,
> ausser dass `src/test/` nicht mehr zum Backend zählt (Tests sind nicht im Jar).

Das ursprüngliche Skript `scripts/detect-changes.sh` verglich den neuen Tag mit dem **vorherigen
Release-Tag**:

| Pfad | Gehört zu |
|---|---|
| `src/`, `build.gradle`, `settings.gradle`, `gradle.properties`, `gradle/`, `gradlew` | Backend (Jar) |
| `frontend/` | Frontend |
| `.github/workflows/release.yml`, `.github/workflows/deploy.yml` | beides: sie ändern, wie deployt wird, und nur ein vollständiges Deployment beweist, dass sie noch funktionieren |
| `docs/`, `CHANGELOG.md`, `README.md`, andere Skripte | nichts |

- **Warum der vorherige Tag und nicht der letzte Commit?** Zwischen zwei Releases liegen
  meist mehrere Commits. Der letzte Commit könnte nur eine Doku-Änderung sein und eine
  frühere Frontend-Änderung verdecken. Der Release muss alles ausliefern, was seit dem
  letzten Release geändert wurde.
- **Erster Release:** Es gibt keinen vorherigen Tag, also gilt alles als neu und beide
  Teile werden deployt.
- **Warum hilft der `paths`-Filter von GitHub Actions nicht?** Er prüft die Dateien der
  gepushten Commits und wird bei einem Tag-Push nicht ausgewertet. Er kennt den
  vorherigen Release nicht.
- Das Skript wurde mit einer Testhistorie geprüft: nur Doku, nur Backend, nur Frontend,
  beides, Frontend plus spätere Doku-Änderung, Workflow-Änderung und erster Release.

## Backend und Frontend deployen (Auftrag 3, Teil 3 und 4)

**Backend:** Jar in den Bucket, SSM-Befehl, dann Warten auf das Ende des Befehls und
Prüfen der Versionsabfrage. Meldet die Instanz die neue Version nicht innerhalb von
2 Minuten, schlägt der Workflow fehl. Das Skript auf der Instanz startet das neue Jar
vorher kurz: lässt es sich nicht starten, bleibt die laufende Version aktiv.

**Gleichzeitige Deployments** verhindert `concurrency: group: deploy-tictactest-<Umgebung>`
(am Job `deploy`): ein zweiter Lauf in dieselbe Umgebung wartet, bis der erste fertig ist.
staging und prod haben verschiedene Gruppen und dürfen gleichzeitig laufen.

**Was passiert mit Spielenden beim Neustart?** Der Dienst wird neu gestartet, die
Verbindungen brechen ab und laufende Partien gehen verloren. Verhindern könnte man das
mit einem sanften Wechsel: neue Version auf einem zweiten Port starten, neue Verbindungen
dorthin leiten und die alte Version beenden, wenn ihre letzten Partien fertig sind.
Einfacher: nur ausserhalb der Spielzeiten deployen. (Nur beschrieben, nicht umgesetzt.)

**Frontend:** Der Inhalt des Archivs ersetzt das bisherige Frontend (`--delete` entfernt
nicht mehr vorhandene Dateien), `config.js` bleibt erhalten. Danach prüft die Pipeline,
dass `version.txt` die neue Version liefert und `config.js` noch die Konsolen-URL enthält.

**Was passiert, wenn das Deployment `config.js` löscht?** Das Frontend kennt die URL der
Web-Konsole nicht mehr: es zeigt eine Fehlermeldung und kein Terminal. Verhindert wird das
durch `--exclude config.js`. Die Prüfung nach dem Deployment würde es zusätzlich melden.

## Gezielt eine Version deployen (Auftrag 3, Teil 5)

Der Workflow "Deploy" lässt sich unter *Actions* mit "Run workflow", der Versionsnummer und
der Umgebung starten. Er deployt Backend und Frontend dieser Version (Option `parts`). Für
prod laufen dabei alle Gates und die Freigabe (Abschnitt «Promotion nach prod»).

- **Rollback** (v1.3.0 läuft, v1.2.0 wird deployt): Ergebnis: _(eintragen)_
- **Kaputter Release:** Ergebnis: _(eintragen: schlägt die Prüfung fehl? wie lange bis wieder eine funktionierende Version läuft?)_
- **Nach `tofu destroy` und `tofu apply`:** Ergebnis: _(eintragen: GitHub Variables mit `scripts/set-github-variables.ps1` neu setzen, Secrets auffrischen, aktuelle Version mit "Deploy" einspielen)_

## Nachweis der Trennung (Auftrag 3, Teil 6)

| Fall | Erwartung | Workflow-Lauf |
|---|---|---|
| nur Frontend geändert | Frontend-Version neu, Backend-Version gleich | _(Link oder Screenshot)_ |
| nur Backend geändert | Backend-Version neu, Frontend nicht neu deployt | _(Link oder Screenshot)_ |
| beides geändert | beide neu | _(Link oder Screenshot)_ |
| Push auf `main` ohne Tag | es wird nichts deployt | _(Link oder Screenshot)_ |

## Reflexion und Ausblick: Umgebungen und Promotion (Auftrag 3, Teil 7)

**Weg einer Änderung bis in die Umgebung**

```
Backend:   Commit -> Pull Request -> Tests grün -> Merge nach main
           -> CHANGELOG-Eintrag + Tag vX.Y.Z -> Workflow "Release": verify, build (Tests + Jar), release
           -> changes (Backend geändert) -> deploy: Jar -> S3 -> SSM -> Dienst neu gestartet -> Versionsprüfung

Frontend:  Commit -> Pull Request -> Tests grün -> Merge nach main
           -> CHANGELOG-Eintrag + Tag vX.Y.Z -> Workflow "Release": ... Frontend-Archiv im Release
           -> changes (Frontend geändert) -> deploy: Archiv -> S3-Bucket (ohne config.js) -> Prüfung
```

**Automatisch:** Tests, Jar und Archiv bauen, Release erstellen, Änderungen erkennen,
deployen, Version prüfen. **Noch von Hand:** `tofu apply`, Secrets nach jedem Lab-Start
auffrischen, GitHub Variables nach neuer Infrastruktur setzen, CHANGELOG und Tag setzen.

**Dieselbe Infrastruktur dreimal (dev, staging, prod)**

- Der Code bleibt derselbe, die Umgebung wird zur Variable (`environment`, z. B. über
  `name_prefix` und eine `.tfvars`-Datei pro Umgebung). Jede Umgebung braucht ihren
  eigenen State, am besten in einem Remote-Backend.
- Gleich: Aufbau (Instanz, Dienst, nginx, Buckets, Deploy-Skript).
- Unterschiedlich: Namen, Adressen, Instanzgrösse und Client-Limit, Zugriffsregeln
  (prod strenger), eigene Secrets und Variables pro Umgebung (GitHub Environments).

**Promotion-Strategie.** Ein Release wird **einmal** gebaut. Dieselben Artefakte (Jar,
Frontend-Archiv) wandern von dev über staging nach prod, es wird nicht pro Umgebung neu
gebaut. Sonst testet man in staging etwas anderes als das, was in prod läuft, und der
Satz "bei mir funktioniert es" kehrt zurück.

| Umgebung | Auslöser | Voraussetzung |
|---|---|---|
| dev | Tag-Push (automatisch) | Build und Tests grün |
| staging | automatisch nach erfolgreichem Test in dev | Smoke-Test: Versionsabfrage stimmt, ein Testspiel über die Web-Konsole läuft durch |
| prod | manuell | Test in staging bestanden und Freigabe durch eine zweite Person |

- **Geeignete Prüfung vor der nächsten Umgebung:** ein End-to-End- oder Smoke-Test gegen die
  laufende Umgebung, nicht nur Unit-Tests.
- **Wer darf nach prod?** GitHub Environments mit **Required Reviewers** schützen die
  Umgebung `prod`: der Workflow wartet auf die Freigabe.
- **Änderungserkennung bei mehreren Umgebungen:** Sie dürfte nicht gegen den vorherigen
  Release-Tag vergleichen, sondern gegen die Version, die in **dieser Umgebung** gerade
  läuft (die Versionsabfrage liefert sie). Staging und prod können unterschiedlich weit
  hinter dev zurückliegen, und beim Nachziehen müssen alle Änderungen dazwischen
  mitgenommen werden.

---

# Pipeline bis prod (Auftrag 324-3)

## Ablauf

```mermaid
flowchart TD
  T["Tag vX.Y.Z<br/>(auf main oder hotfix-X.Y.Z)"] --> V["release.yml: verify, build, release"]
  V --> S["Deploy staging (automatisch)<br/>deploy.yml, parts=auto"]
  S --> SM["Smoke-Tests<br/>Umgebungsprüfungen staging"]
  SM --> A["Abnahme auf staging<br/>Protokoll docs/abnahme/X.Y.Z.md"]
  A --> P["Run workflow: Deploy<br/>environment=prod"]
  P --> G["Job plan: Gates<br/>Job staging-check: gleiche Artefakte"]
  G --> R["Freigabe im Environment prod<br/>(Required Reviewer)"]
  R --> D["Job deploy: geänderte Teile,<br/>Smoke-Tests, Prüfsumme"]
  D --> E["Job environment-checks prod<br/>Report als Artifact"]
```

| Workflow | Auslöser | Was er tut |
|---|---|---|
| `build.yml`, `mutationtesting.yml` | jeder Push, Pull Request | Tests, Coverage, Mutation Coverage (Gates G1) |
| `release.yml` | Tag `vX.Y.Z` | prüft den Tag, baut, veröffentlicht den Release, ruft `deploy.yml` für **staging** auf. Nie für prod |
| `deploy.yml` | von `release.yml` (staging) oder von Hand | deployt in **eine** Umgebung; für prod mit Gates und Freigabe |

Ein Push auf `main` löst nichts davon aus ausser `build.yml` und `mutationtesting.yml`. Es wird
nichts deployt.

## Schutz von prod (Teil 1)

Eingerichtet mit `scripts/protect-environments.ps1` (einmalig, wiederholbar):

| Einstellung | prod | staging | Warum |
|---|---|---|---|
| Deployment branches and tags | nur Branch `main` und Tags `v*` | gleich | Ein Release läuft auf einem Tag (`v1.2.1` auch für den Hotfix, deshalb `v*`), ein manueller Lauf auf `main`. Ein anderer Branch mit geändertem `deploy.yml` könnte die Gates überspringen |
| Required reviewers | ja (Olivier) | nein | Freigabe-Regel G4-7 im Testkonzept |
| Prevent self-review | aus | aus | Als Einzelperson würde es jede Freigabe verhindern (Testkonzept 11.7). In einem Team: einschalten |
| Variablen und Secrets | je Umgebung | je Umgebung | Die Jobs lesen `vars.*` ihrer Umgebung (Instanz, Buckets, URLs); nichts steht im Workflow |
| AWS-Zugangsdaten | Repository-Secrets | | Ein Learner-Lab-Konto für beide Umgebungen, deshalb nicht pro Umgebung (Abschnitt «GitHub Environments») |

Die Hotfix-Tags sind kein Sonderfall: ein Hotfix wird mit `vX.Y.Z` getaggt, also erfasst die Regel
`v*` ihn. Dass der Tag trotzdem nicht von irgendeinem Branch kommen kann, prüft `release.yml`
(Job `verify`).

> **Grenze:** GitHub bietet diese Schutzregeln für **private** Repositories nur mit einem
> bezahlten Plan an (Pro, Team, Enterprise). Das Skript meldet das, falls es nicht geht. Ergebnis
> für dieses Repository: _(eintragen: `gh api repos/viertje/450-tictactest-ocv --jq .private` und die Ausgabe von
> `.\scripts\protect-environments.ps1 -ShowOnly`)_

## Smoke-Tests und Umgebungsprüfungen (Teil 2)

Nach **jedem** Deployment, auch wenn nichts deployt werden musste:

1. **Smoke-Tests** (`scripts/smoke-test.sh`, im Job `deploy`): Backend meldet die erwartete
   Version (TZ-S01), Frontend erreichbar und `version.txt` stimmt, `config.js` ist intakt
   (TZ-S02), Web-Konsole antwortet mit HTTP 200 (TZ-S03). Nur GET-Anfragen. Alle Adressen
   kommen aus den Variablen der Umgebung.
2. **Umgebungsprüfungen** (Job `environment-checks`): `./gradlew environmentTest` gegen die
   Umgebung (TZ-U01 bis TZ-U05, siehe Testkonzept). Der Report liegt als Artifact
   `environment-test-report-<Umgebung>-<Version>` am Lauf.

«Erwartete Version» ist pro Teil die neue Version, wenn der Teil deployt wurde, sonst die
Version, die dort weiterläuft. Ein reines Frontend-Release lässt das Backend auf der alten
Version, und der Smoke-Test erwartet genau das.

Beide Schritte lassen den Workflow fehlschlagen. Bei einem Release heisst das: Der Lauf von
`release.yml` ist rot, und die Promotion lässt sich nicht starten (Gate G4-1, siehe unten).

## Änderungserkennung pro Umgebung (Teil 3)

`deploy.yml` liest zuerst, was **in dieser Umgebung** läuft (`scripts/running-versions.sh`:
Backend über `/version`, Frontend über `version.txt`), und fragt für jeden Teil einzeln
`scripts/detect-changes.sh <Teil> <laufende Version> <neue Version>`. Verglichen werden die
beiden Tags, egal ob einer Vorfahre des anderen ist.

| Fall | Was geschieht |
|---|---|
| staging läuft 1.2.0, Release 1.3.0 mit Änderung nur im Frontend | nur das Frontend wird deployt |
| prod läuft 1.1.5, Promotion von 1.3.0 (1.2.0 wurde abgelehnt) | alles, was seit **1.1.5** geändert wurde (Szenario B) |
| Hotfix 1.2.1 auf prod, das 1.2.0 läuft | nur die Dateien des Fixes |
| leere Umgebung (nach `tofu destroy` und `apply`) | alles |
| Rollback von 1.3.0 auf 1.2.0 | die Teile, die sich zwischen den beiden unterscheiden |

Das Skript wurde mit einer Testhistorie geprüft (nur Tests und Doku, nur Frontend, nur Backend,
Workflow-Änderung, Hotfix-Linie, Rollback, unbekannte und fehlende Version).

## Promotion nach prod (Teil 3)

**Bedienung:** *Actions*, Workflow *Deploy*, *Run workflow* (Branch `main`), `version`
= der abgenommene Release, `environment` = `prod`, `parts` = `auto`, `rollback` aus.

Ein Lauf hat vier Jobs:

| Job | Läuft in | Prüft oder tut | Gate (Testkonzept) |
|---|---|---|---|
| `plan` | – | Release mit Jar und Frontend-Archiv existiert; `release.yml` war für den Tag erfolgreich; Protokoll `docs/abnahme/<Version>.md` auf `main` sagt «freigegeben» oder «freigegeben mit Auflagen», ist nicht widerrufen und höchstens 7 Tage alt; schreibt den **Link zum Protokoll** in die Zusammenfassung | G4-1, G4-5, G4-6 |
| `staging-check` | Environment `staging` | pro Teil: der Code auf staging ist gleich dem des Releases (`detect-changes.sh`); SHA-256 des Jars auf der Instanz = Release-Asset der Version, die dort läuft; jede ausgelieferte Frontend-Datei = Datei im Archiv dieser Version | G4-5, G4-6 |
| `deploy` | Environment `prod` | **wartet auf die Freigabe**; danach geänderte Teile deployen, Smoke-Tests, Prüfsumme | G4-7, G5-1 |
| `environment-checks` | – | `environmentTest` gegen prod, Report als Artifact | G5-2 |

Die Freigebende sieht in der Zusammenfassung des Laufs, **bevor** sie freigibt: den Link zum
Protokoll, den Entscheid darin und den Lauf von `release.yml`. Schlägt eines der automatischen Gates
fehl, wird gar keine Freigabe verlangt.

**Dieselben Artefakte:** Der Workflow baut nichts. Prod erhält pro Teil **genau die Dateien, die
auf staging laufen**: Der Job `staging-check` stellt fest, welcher Release das ist, und der Job
`deploy` lädt sie mit `gh release download` von genau diesem Release. Der Beweis ist die Prüfsumme:
`staging-check` und `deploy` berechnen beide den SHA-256 des Release-Assets und vergleichen ihn mit
dem Jar auf der jeweiligen Instanz. Die Zusammenfassung beider Läufe nennt denselben Wert.

**Pro Teil, nicht pro Release:** Ein Teil, der sich in einem Release nicht geändert hat, wird auf
staging übersprungen und läuft dort in der Version eines früheren Releases weiter (z. B. das Backend
in 1.2.0, wenn 1.3.0 nur das Frontend ändert). Das ist kein Problem, solange der **Code gleich**
ist: `staging-check` vergleicht den Code der laufenden Version mit dem des Releases, der befördert
wird. Gleicher Code: das Jar von staging geht nach prod. Anderer Code (z. B. ein Hotfix-Release,
während auf staging ein neuerer Stand läuft): Die Promotion bricht ab, und *Deploy* für staging mit
`parts` = `all` und der Version des Releases bringt dort die richtigen Dateien. Genau dadurch nimmt
ein Hotfix nichts von `main` oder von staging mit.

**Abgelehnter Release:** `plan` bricht ab («not approved»). Das gilt für jeden Start, auch von
Hand, und auch als Rollback-Ziel.

**Manuelles Deployment, jetzt mit Umgebung:** Dieselbe Maske. `staging` hat keine Gates, für
`prod` gilt alles oben Beschriebene. Das PowerShell-Skript `scripts/deploy-manual.ps1`
umgeht die Gates und verlangt für prod deshalb `-EmergencyBypassGates` und eine getippte
Bestätigung. Dass man dieses Skript verwendet, ist **nur organisatorisch** begrenzt (wer die
Zugangsdaten hat, kommt auch ohne Pipeline an die Instanz).

**Gleichzeitigkeit:** Siehe `concurrency` oben: pro Umgebung höchstens ein Deployment, ein
zweites wartet.

## Rollback nach prod (Teil 3)

*Deploy* von Hand, `environment` = `prod`, `version` = ältere, **freigegebene** Version,
`rollback` an, `parts` = `auto` (oder `all`). Der Job `deploy` prüft zuerst (vor jeder Änderung),
dass die Version wirklich **älter** ist als die laufende. Ein neuerer Release lässt sich nicht
über die Rollback-Option an den Promotion-Gates vorbeischleusen. Es gelten die Rollback-Regeln
des Testkonzepts (Abschnitt 12): Protokoll «freigegeben» und nicht widerrufen, Freigabe im
Environment, danach Smoke-Tests und Umgebungsprüfungen. Nicht verlangt werden Abnahme-Alter,
Release-Lauf und `staging-check`. Danach: im Protokoll der zurückgesetzten Version die Zeile
`Widerruf:` mit Datum und Grund eintragen.

## Abgelaufene Learner-Lab-Credentials (Teil 3)

*Frage:* Die Freigabe für prod kann Stunden oder Tage nach dem staging-Deployment erfolgen. Die
Zugangsdaten des Learner Labs sind dann abgelaufen.

**Was passiert:**

- Credentials werden nur **gebraucht**, wo wirklich auf AWS zugegriffen wird: `staging-check`
  (lesen), `deploy` (schreiben). Der Job `deploy` prüft sie als **ersten Schritt**, vor jeder
  Änderung. Sind sie abgelaufen, bricht er mit klarer Meldung ab. In prod wurde nichts verändert.
- Die **Freigabe selbst läuft nicht ab** (ein wartender Lauf bleibt bis zu 30 Tage wartend). Auch
  das Protokoll gilt 7 Tage, unabhängig von den Credentials.

**Wie ich damit umgehe:**

1. Vor dem Start der Promotion: Lab starten, `scripts\refresh-aws-secrets.ps1` ausführen (die
   Secrets sind danach für alle Läufe gültig, bis das Lab-Fenster endet).
2. Erst **dann** im Fenster *Review deployments* freigeben. Die Reihenfolge «Lab starten, Secrets
   erneuern, freigeben» verhindert den Abbruch.
3. Ist es trotzdem passiert: Lab starten, `refresh-aws-secrets.ps1`, im Lauf *Re-run failed jobs*.
   Die Secrets werden beim Start des Jobs gelesen, der neue Wert gilt also. Dass GitHub dafür
   die Freigabe erneut verlangt, ist möglich und ist eine bewusste zweite Bestätigung.
4. Die Prüfung von `staging-check` (Jar und Dateien auf staging) liegt dann evtl. Stunden zurück.
   Bei einem Neustart des Laufs wird sie wiederholt, weil sie Teil des Laufs ist. Der Job
   `deploy` berechnet nach dem Deployment die Prüfsumme auf prod ein weiteres Mal.

**Was man in einem richtigen Betrieb tun würde:** keine langlebigen Schlüssel in GitHub, sondern
**OpenID Connect**: GitHub stellt dem Job einen kurzlebigen Token aus, AWS tauscht ihn gegen
temporäre Rechte einer Rolle, deren Vertrauensstellung auf dieses Repository und das Environment
`prod` begrenzt ist (`aws-actions/configure-aws-credentials`). Es gibt dann nichts, das ablaufen
oder gestohlen werden könnte. Im Learner Lab lassen sich keine eigenen IAM-Rollen und
Identity-Provider anlegen, deshalb bleibt es bei den Secrets.

## Hotfix (Teil 4)

### Prüfung der Vermutungen aus Auftrag 324-1

| Frage | Befund (am Stand von v1.1.5, aus dem Workflow gelesen) | Folge |
|---|---|---|
| Entsteht ein Release auch, wenn der Tag nicht auf `main` liegt? | **Nein.** Der Job `verify` prüfte `git merge-base --is-ancestor "$GITHUB_SHA" origin/main` und brach ab; `build`, `release` und `deploy` brauchen `verify` (`needs`). Ein Tag auf einem Hotfix-Branch hätte also **keinen** Release erzeugt. Gut für normale Releases, falsch für Hotfixes | `verify` lässt jetzt auch den Branch `hotfix-<Version>` zu, aber nur mit derselben Nummer wie der Tag |
| Mit welchem Tag vergleicht die Änderungserkennung bei einem Hotfix-Tag? | `git describe --tags --abbrev=0 "$TAG^"` liefert den **nächsten Tag in der Vorgeschichte**. Für `v1.2.1` auf `hotfix-1.2.1` ab `v1.2.0` ist das `v1.2.0`: richtig. Aber nur zufällig: Es ist der Vorgänger im Git-Graphen, nicht die Version in der Umgebung | Vergleich neu pro Umgebung und Teil (Abschnitt oben). Für den Hotfix auf prod ist das die laufende Version |
| Welcher Release ist nach dem Hotfix «Latest»? | `gh release create` wurde ohne `--latest` aufgerufen. Dann entscheidet GitHub (laut Dokumentation nach Erstellungsdatum und Versionsnummer). Ein Hotfix `v1.2.1`, der **nach** `v1.3.0` entsteht, könnte den Hinweis bekommen | `release.yml` setzt für Releases ausserhalb von `main` `--latest=false`. Für das **Deployment** spielt es keine Rolle: `deploy.yml` lädt immer `v<Version>` herunter, und beim Neustart der Instanz läuft das Jar weiter, das auf der Platte liegt (`current.jar`). Nach `tofu destroy` wird die Version explizit angegeben |
| Was steht im Changelog? | `verify` verlangt `## 1.2.1 - <Datum>` **im getaggten Commit**, und die Release Notes stammen daraus. Der Hotfix-Branch geht von `v1.2.0` aus und kennt die Einträge für 1.3.0 nicht | Der Eintrag für 1.2.1 steht auf dem Hotfix-Branch und wird danach mit dem Fix nach `main` übernommen (dort unterhalb von 1.3.0: sortiert nach Version, nicht nach Datum) |

> Als Negativtest für die erste Frage gehört in den Nachweis: ein Tag auf einem Branch, der nicht
> `hotfix-<Version>` heisst, erzeugt keinen Release (Job `verify` rot).

### Notfall-Anleitung: Hotfix nach prod

Voraussetzung: prod läuft mit einem Release, der **diese Pipeline** enthält. Ein Hotfix-Branch
bringt die Workflow-Dateien des Standes mit, von dem er ausgeht, und `release.yml` des Tags läuft
mit **diesen** Dateien. Ältere Stände ohne Hotfix-Unterstützung brauchen zuerst die Dateien
`release.yml`, `deploy.yml` und `scripts/` aus dem aktuellen `main` im Hotfix-Branch.

Zuerst entscheiden: Hilft ein Rollback auf eine freigegebene Version? Dann ist das schneller und
weniger riskant (Testkonzept 12, `environments.md` Szenario D). Ein Hotfix nur, wenn der Fehler
auch in der vorherigen Version steckt oder ein Rollback nicht möglich ist.

1. **Stand von prod feststellen.** `curl <VERSION_URL von prod>` oder *Actions*, Deployments.
   Beispiel: prod läuft **1.2.0**. Dann `git fetch --tags`.
2. **Alle informieren:** staging wird für den Hotfix gebraucht, die laufende Abnahme (hier 1.3.0)
   wird pausiert und im Protokoll vermerkt.
3. **Hotfix-Branch vom Tag in prod:** `git switch -c hotfix-1.2.1 v1.2.0` (Patch-Nummer + 1).
   Nie von `main` aus: dort liegen unfertige Änderungen.
4. **Regressionstest zuerst.** Test schreiben, der den Fehler zeigt, committen und pushen. Er muss
   fehlschlagen (`build.yml` auf dem Branch ist rot). Das ist der Beleg, dass er den Fehler wirklich
   findet.
5. **Fix**, committen. `./gradlew build` lokal grün, dann pushen: `build.yml` ist grün.
6. **Changelog:** Eintrag `## 1.2.1 - <Datum>` mit einer Zeile unter *Fixed* in `CHANGELOG.md`
   **auf dem Hotfix-Branch**.
7. **Tag setzen und pushen:**
   `git tag -a v1.2.1 -m "Hotfix v1.2.1"` und `git push origin hotfix-1.2.1 v1.2.1`.
   `release.yml` prüft (Tag auf `hotfix-1.2.1`), baut, testet, veröffentlicht (nicht als *Latest*)
   und deployt nach **staging**.
8. **Abnahme auf staging:** verkürzt (Fehlerbereich, Regressionstest, Kern-Testfälle; Testkonzept
   Abschnitt 10, Ausnahme «Notfall-Hotfix»). Protokoll `docs/abnahme/1.2.1.md` (Vorlage
   `TEMPLATE.md`), Entscheid «freigegeben», **per Commit nur dieser Datei nach `main`**.
9. **Promotion:** *Actions*, *Deploy*, `version` 1.2.1, `environment` prod, `parts` auto. Prüfen in
   der Zusammenfassung: nur die Teile mit Fix, Protokoll-Link. Lab starten und Secrets erneuern,
   dann freigeben. Danach Smoke-Tests und Umgebungsprüfungen kontrollieren.
10. **Fix nach `main`** (der Hotfix gilt erst dann als abgeschlossen): per Cherry-Pick
    (Test, Fix und Changelog-Eintrag) in einem Branch ab `main`, Pull Request, normaler Review.
    Der Changelog-Eintrag 1.2.1 steht dort unter dem neusten.
11. **staging wiederherstellen:** staging läuft jetzt 1.2.1. Zurück auf den Stand der Abnahme:
    neuer Release von `main` mit dem Fix (hier **1.3.1**, nie den Tag 1.3.0 verschieben), er
    landet automatisch auf staging, die Abnahme beginnt neu.
12. **Aufräumen:** `git push origin --delete hotfix-1.2.1` (der Tag bleibt), Vorfall als Issue
    festhalten (Ursache, Version vorher und nachher, Zeiten).

## Nachweis der fünf Fälle (Teil 5)

Die Abnahmen und Testprotokolle zu 1 und 2 gehören in Auftrag 450-2 (`docs/abnahme/`).

| Fall | Version vorher (staging / prod) | Version nachher (staging / prod) | Workflow-Läufe | Beobachtung |
|---|---|---|---|---|
| 1 Normale Promotion | | | _(Links)_ | gleiche SHA-256 auf staging und prod |
| 2 Abgelehnter Release, Überspringen | | | _(Links)_ | prod bleibt; nächster Release bringt alles seit der laufenden Version |
| 3 Fehlgeschlagenes Gate | | | _(Links)_ | |
| 4 Hotfix | | | _(Links)_ | prod nur der Fix; Fix auf `main` und im nächsten Release |
| 5 Rollback | | | _(Links)_ | |
