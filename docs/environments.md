# Umgebungskonzept für TicTacTest

Auftrag 324-1 · Modul 324 DevOps · Grundlage für die Aufträge 324-2 (staging und prod), 324-3 (Promotion und Hotfix) und 450-1 (Testkonzept und Quality Gates)

> **Legende:** 🔧 = wird in diesem Projekt umgesetzt · 📄 = gilt nur konzeptionell

## Inhalt

1. [Wozu mehrere Umgebungen?](#1-wozu-mehrere-umgebungen)
2. [Umgebungsmatrix](#2-umgebungsmatrix)
3. [Szenarien durchgespielt](#3-szenarien-durchgespielt)
4. [Unser Ablauf: verbindliche Regeln](#4-unser-ablauf-verbindliche-regeln)
5. [Verweis auf das Testkonzept](#5-verweis-auf-das-testkonzept)

---

## 1. Wozu mehrere Umgebungen?

### 1.1 Ausgangslage

Heute hat TicTacTest effektiv zwei Umgebungen, auch wenn sie nicht so heissen:

| Was wir haben | Was es künftig ist |
|---|---|
| Devcontainer bzw. lokale Web-Konsole (Web-App-Auftrag 1) | **dev** |
| EC2-Instanz und Frontend in AWS, mit OpenTofu aufgebaut (Web-App-Auftrag 2) | **staging** |
| Release-Prozess: Tag `v*` → GitHub-Release → automatisches Deployment (Web-App-Auftrag 3) | der Weg von dev nach staging |
| — | **prod** (neu, Auftrag 324-2) |

Heute geht jeder Release direkt in die einzige Umgebung in AWS. Ein fehlerhafter Release trifft sofort alle, die TicTacTest spielen.

### 1.2 Was gehört zu unserer AWS-Umgebung?

Eine Umgebung ist mehr als ein Server. Zuordnung zu den fünf Bestandteilen:

| Bestandteil | Bei TicTacTest |
|---|---|
| **Infrastruktur** | EC2-Instanz (`t2.micro`) mit ttyd (Port 7681, Web-Konsole) und nginx (Port 80, Versionsabfrage `/version`), Elastic IP, Security Group, Instance Profile, SSM-Zugang, S3-Bucket für das Frontend (Static Website), privater S3-Bucket für die Jars. Alles mit OpenTofu (`infra/`) aufgebaut, State lokal (nicht in Git). |
| **Konfiguration** | `config.js` im Frontend-Bucket (URL der Web-Konsole und der Versionsabfrage, schreibt OpenTofu), OpenTofu-Variablen (`name_prefix`, `instance_type`, `max_clients`, `ttyd_version`, Region), GitHub Variables (`INSTANCE_ID`, `ARTIFACT_BUCKET`, `FRONTEND_BUCKET`, `VERSION_URL`, `FRONTEND_URL`, `AWS_REGION`) und GitHub Secrets (AWS-Zugangsdaten aus dem Learner Lab) |
| **Artefakt** | `tictactest-X.Y.Z.jar` (Backend) und `tictactest-frontend-X.Y.Z.zip` (Frontend) aus dem GitHub-Release, z. B. `v1.1.4`. Auf der Instanz unter `/opt/tictactest/releases/`, aktiv ist der Link `current.jar`. |
| **Daten** | Heute keine (TicTacTest ist zustandslos). Es entstehen nur Logs und die abgelegten Jars auf der Instanzplatte. 📄 Bei Spielständen: Datenbank bzw. Bucket mit den Spielständen |
| **Personen** | Entwickelnde (dev), Entwickelnde und Abnehmende (staging), Spielerinnen und Spieler (prod), eng begrenzter Kreis mit AWS-Zugriff (Learner-Lab-Konto, Secrets in GitHub) |

### 1.3 Diskussionsfragen

**Welche Probleme aus den Web-App-Aufträgen hätte eine zweite Umgebung verhindert? Welche nicht?**

- *Verhindert:* Fehler, die erst in AWS auftreten (falsche Pfade, fehlende Rechte, ttyd nicht gestartet, CORS bzw. falsche URL im Frontend, kaputtes Deployment-Skript). Diese wären auf staging aufgefallen, bevor Spielende betroffen waren. Ebenso fehlerhafte Releases, die heute sofort alle treffen.
- *Nicht verhindert:* Logikfehler, die auf staging niemand bemerkt, weil nicht getestet wurde. Fehler, die nur bei echter Last oder echten Daten auftreten. Fehler in der Pipeline selbst, die auf staging identisch laufen. Und Unterschiede zwischen staging und prod, die wir nicht erkannt haben (fehlende Parität).

Eine zweite Umgebung ist also nur so gut wie die Prüfung, die darauf stattfindet (siehe Testkonzept).

**Warum genügt es nicht, lokal oder im Devcontainer zu prüfen?**

Dev unterscheidet sich von prod in Betriebssystem, Netzwerk, Rechten, Konfiguration und Deployment-Weg. Lokal wird das Jar nicht über die Release-Pipeline ausgeliefert, und die AWS-Infrastruktur (Security Groups, IAM, DNS) existiert dort nicht. Ein lokaler Test prüft den Code, aber nicht das Zusammenspiel von Artefakt, Infrastruktur und Konfiguration.

**Warum testet man nicht einfach direkt auf prod?**

- Fehler treffen sofort echte Nutzende (Ausfall, Vertrauensverlust).
- Man kann nicht gefahrlos kaputtmachen oder ausprobieren, auch nicht destruktive Tests.
- Testdaten würden echte Daten verfälschen. 📄 Bei Spielständen oder einer Rangliste wären das gefälschte Einträge.
- Rollback und Fehlersuche müssen unter Zeitdruck passieren.

**Wer arbeitet in welcher Umgebung? Wer bemerkt einen Fehler auf staging, wer auf prod?**

| Umgebung | Wer arbeitet dort | Wer bemerkt Fehler |
|---|---|---|
| dev | jede Entwicklerin und jeder Entwickler allein | die Person selbst |
| staging | Team, Abnehmende (Lehrperson, Product Owner, Testende) | Team und Abnehmende, bevor es Spielende sehen |
| prod | Spielerinnen und Spieler | zuerst die Spielenden (Beschwerden), im Idealfall vorher Monitoring und Alarme |

Das Ziel ist, dass Fehler bei den Personen in dev oder staging auffallen und nicht bei den Spielenden.

**Was wird komplizierter mit mehreren Umgebungen? (mind. drei Punkte)**

1. **Mehrere Versionen gleichzeitig:** dev, staging und prod laufen auf verschiedenen Ständen. Man muss jederzeit wissen, was wo läuft.
2. **Mehr Konfiguration und mehr Infrastruktur:** jede Umgebung muss aufgebaut, aktuell gehalten und überwacht werden (OpenTofu-Code, Variablen, Secrets).
3. **Verwechslungsgefahr:** Man testet versehentlich auf prod oder deployt auf die falsche Umgebung.
4. **Kosten:** Jede Umgebung in AWS kostet Geld (EC2, Speicher, Traffic).
5. **Pipeline und Prozess:** Promotion, Freigaben, Hotfix-Weg und Rollback müssen definiert und gebaut werden.
6. **Drift:** Staging und prod laufen auseinander, wenn Änderungen nur an einer Stelle gemacht werden.

**Gibt es Situationen, in denen eine einzige Umgebung genügt?**

Ja: ein reines Lernprojekt, ein persönlicher Prototyp oder ein internes Werkzeug ohne echte Nutzende, bei dem ein Ausfall nichts kostet und Neuaufbau schnell geht. Auch sehr kleine Projekte, bei denen Aufwand und Kosten einer zweiten Umgebung den Nutzen übersteigen. Dann sollte man aber mindestens CI als kurzlebige Umgebung haben und einen schnellen Rollback. Bei TicTacTest ist das nur vertretbar, solange es keine echten Nutzenden gibt, deshalb führen wir prod ein.

### 1.4 Ergänzungen aus dem Plenum

> **Hinweis:** Dieser Abschnitt ist nach dem Plenum zu ergänzen.

- Die wichtigsten Gründe unserer Gruppe: _(eintragen)_
- Etwas, das dadurch komplizierter wird: _(eintragen)_
- Gründe aus der Klasse, die wir übernehmen: _(eintragen)_

---

## 2. Umgebungsmatrix

### 2.1 Matrix

| Kriterium | dev | staging | prod |
|---|---|---|---|
| **Zweck** | entwickeln, ausprobieren | Release prüfen und abnehmen, bevor ihn echte Nutzende sehen; Pipeline und Infrastruktur testen | echten Spielenden einen stabilen Dienst bieten |
| **Wer benutzt die Umgebung?** | einzelne Entwicklerin bzw. einzelner Entwickler | Team, Abnehmende | Spielerinnen und Spieler |
| **Wo läuft sie?** | Devcontainer, lokal | AWS (unsere bestehende Umgebung) | AWS (neu, separater Aufbau) |
| **Was wird deployt?** | lokaler Build (aktueller Arbeitsstand) | Release-Artefakt (Jar und Frontend aus dem GitHub-Release) | dasselbe Release-Artefakt, das auf staging abgenommen wurde |
| **Was löst ein Deployment aus?** | manuell (Entwicklerin startet lokal) | ein Release (Tag `v*`): `release.yml` ruft `deploy.yml` automatisch auf | bewusste Freigabe nach Abnahme auf staging: manueller Start des Workflows «Deploy» (`workflow_dispatch`, Version angeben), geschützt durch ein GitHub Environment `prod` mit Required Reviewers |
| **Debug-Ausgaben, Fehlermeldungen, Log-Level** | `DEBUG`, ausführliche Fehlermeldungen | `INFO` (bei Bedarf `DEBUG`), Fehlermeldungen wie prod | `INFO`/`WARN`, keine Stacktraces oder internen Details für Spielende |
| **Daten: Welche gibt es, dürfen sie verloren gehen? Backup?** | 🔧 keine; Testdaten, dürfen verloren gehen, kein Backup · 📄 bei Spielständen: Seed-Daten | 🔧 keine; · 📄 synthetische/anonymisierte Testdaten, dürfen verloren gehen, kein Backup nötig | 🔧 keine (nur Logs) · 📄 echte Spielstände bzw. Rangliste: dürfen nicht verloren gehen, regelmässiges Backup, Restore getestet |
| **Zugriff: Wer darf was (Applikation, Logs, SSH)?** | Entwicklerin: alles | Applikation: alle mit der URL (Team, Abnehmende) · Logs/Shell: Team über SSM · SSH (Port 22): standardmässig geschlossen, nur für die eigene IP und nur zur Fehlersuche · Deployment über die Pipeline | Applikation: alle Spielenden · Logs/Shell: nur wenige Berechtigte über SSM, nur im Notfall · SSH: geschlossen · Deployment nur über die Pipeline mit Freigabe |
| **Grösse der Infrastruktur** | lokaler Rechner | klein: `t2.micro`, `max_clients = 10` | gleiche Instanzart wie staging, Client-Limit und Grösse nach erwarteter Last (Variable in OpenTofu) |
| **Darf die Umgebung jederzeit abgebaut werden?** | ja | ja, sie lässt sich mit OpenTofu neu aufbauen (kurze Unterbrechung der Abnahme, sonst unkritisch) | nein, nur geplant und abgesprochen |
| **Woran erkennt man, in welcher Umgebung man ist?** | `localhost`, Versionsserver `scripts/dev-version-server.py` | 🔧 Umgebungsname in `config.js` (von OpenTofu pro Umgebung geschrieben) → Banner `STAGING` im Frontend, eigene URL, Tag `Environment = staging`, Ressourcen mit `name_prefix` `tictactest` (ursprüngliche Namen, siehe Abschnitt 6.2) | 🔧 kein Banner (Spielende sehen keinen Hinweis; `config.js` nennt `prod`), eigene URL, Tag `Environment = prod`, Ressourcen mit `name_prefix` `tictactest-prod`. Die Versionsabfrage (`VERSION_URL`) und `version.txt` zeigen auf jeder Umgebung die laufende Version. |
| **Überwachung / Alarme** | keine | 🔧 Logs ansehen, einfache Gesundheitsprüfung | 🔧 Gesundheitsprüfung nach Deployment · 📄 Alarme (z. B. CloudWatch), Benachrichtigung des Teams |
| **Secrets und Zugangsdaten** | lokal (`~/.aws-school`), nie im Repository | eigene GitHub Secrets und Variables im Environment `staging` | eigene Secrets und Variables im Environment `prod`, nie mit staging geteilt. Im Learner Lab laufen die AWS-Zugangsdaten nach der Session (ca. 4 h) ab und werden mit `scripts/refresh-aws-secrets.ps1` erneuert. |
| **Rollback möglich?** | nicht nötig (lokal neu bauen) | ja: Workflow «Deploy» mit einer früheren Version | ja: Workflow «Deploy» mit einer früheren Version (nichts wird neu gebaut, Ziel: wenige Minuten) |
| **Kosten** | keine | tief (`t2.micro`); 📄 kann ausserhalb der Abnahme heruntergefahren werden | laufend, Hauptposten |
| **Welche Tests laufen?** | Unit-, E2E- und Architekturtests lokal (`./gradlew build`) | dieselben Tests in CI vor dem Release (Coverage-Gate 90 % Branch, PIT 90 %), danach Smoke-Tests nach dem Deployment (Version stimmt, `config.js` intakt), Umgebungsprüfungen und Abnahme (Details: Testkonzept, Abschnitt 6) | nur Smoke-Tests und Umgebungsprüfungen nach dem Deployment (lesend, verändern nichts); keine Unit-, E2E-, Abnahme-, Last- oder destruktiven Tests (Details: Testkonzept, Abschnitt 6) |
| **Isolation** | Rechner der Entwicklerin | eigenes Ressourcen-Set (`name_prefix`), eigener OpenTofu-State, eigene Variables | eigenes Ressourcen-Set (`name_prefix`), eigener OpenTofu-State, eigene Variables · 📄 eigener AWS-Account (im Learner Lab gibt es nur ein Konto) |

### 2.2 Was ist umgesetzt, was nur konzeptionell?

| Anforderung | Status |
|---|---|
| Eigene Umgebungen staging und prod in AWS mit OpenTofu | 🔧 umgesetzt (Aufträge 324-2/324-3) |
| Gleiches Artefakt für staging und prod (build once, deploy many) | 🔧 umgesetzt |
| Konfiguration pro Umgebung (Name, URL, Log-Level) | 🔧 umgesetzt |
| Erkennbarer Umgebungsname (Banner, Suffix) | 🔧 umgesetzt |
| Freigabe vor prod (Promotion) | 🔧 umgesetzt (Bedingungen: Testkonzept, Abschnitte 10 und 11) |
| Rollback über früheres Artefakt | 🔧 umgesetzt |
| Daten, Backups, Restore, Datenmigration | 📄 konzeptionell (TicTacTest speichert heute keine Daten) |
| Alarme/Monitoring (CloudWatch o. Ä.) | 📄 konzeptionell |
| Separater AWS-Account für prod | 📄 konzeptionell |
| Staging herunterfahren ausserhalb der Abnahme | 📄 konzeptionell |

### 2.3 Staging und prod: gleich oder verschieden?

**Was muss auf staging und prod identisch sein?**

- **Artefakt:** dasselbe Jar und dasselbe Frontend-Archiv aus demselben GitHub-Release. Es wird nicht für prod neu gebaut.
- **Betriebssystem und Image:** dieselbe AMI bzw. Betriebssystemversion.
- **Java-Version** (Java 25) und **ttyd-Version** (in OpenTofu mit `ttyd_version` und SHA-256 festgeschrieben).
- **Aufbau der Infrastruktur:** derselbe OpenTofu-Code (`infra/`), nur mit anderen Variablen. Gleiche Struktur von Netzwerk, Ports (7681, 80, 22 geschlossen) und Security-Group-Regeln, gleiches `user_data`.
- **Deployment-Ablauf:** derselbe Mechanismus (`deploy.yml`: Jar in den Artefakt-Bucket, SSM-Befehl `tictactest-deploy <Version>`, Versionsprüfung) und dasselbe Deploy-Skript auf der Instanz.
- **Art der Konfiguration:** dieselben Konfigurationsschlüssel (`config.js`, GitHub Variables), nur andere Werte.

**Was darf oder muss sich unterscheiden?**

| Unterschied | Kommt aus | Begründung |
|---|---|---|
| Umgebungsname, URLs, Banner | Konfiguration | Verwechslung vermeiden, getrennte Adressen |
| Log-Level | Konfiguration | mehr Details auf staging, weniger Rauschen auf prod |
| Secrets und Zugangsdaten | Konfiguration | Isolation, kleinere Auswirkung bei einem Leck |
| Instanzgrösse, `max_clients` | Infrastruktur (OpenTofu-Variable) | Kosten, Last |
| Umgebungsname im Banner | Konfiguration (`config.js`, von OpenTofu geschrieben) | Verwechslung vermeiden. Das Frontend-Archiv bleibt dabei identisch, weil `config.js` bei der Bereitstellung nie überschrieben wird (`--exclude config.js`). |
| Zugriffsrechte (wer darf SSH, Deployment) | Infrastruktur/Rechte | prod strenger geschützt |
| Daten | Daten | prod echte Daten, staging Testdaten |
| Monitoring/Alarme | Infrastruktur | Alarme nur dort, wo jemand reagiert |

**Wichtig:** Unterschiede dürfen **nie aus dem Artefakt** kommen. Wenn sich Jar oder Frontend zwischen staging und prod unterscheiden, ist die Abnahme auf staging wertlos.

**Wie stellen wir sicher, dass niemand aus Versehen auf prod testet?**

1. **Sichtbare Kennzeichnung:** staging (und eine lokale Kopie) zeigen oben auf der Seite ein auffälliges Banner mit dem Umgebungsnamen. prod zeigt bewusst keinen Hinweis, damit Spielende nichts Verwirrendes sehen; wer auf einer Seite ohne Banner testet, ist auf prod. Dazu kommen eigene URL und eigene Ressourcennamen.
2. **Getrennte Zugangsdaten und Rechte:** prod-Zugriff nur für wenige und nur bei Bedarf; Deployment nach prod nur über die Pipeline.
3. **Freigabe in der Pipeline:** Deployment nach prod nur nach manueller Freigabe (GitHub Environment `prod` mit Required Reviewers).
4. **Version abfragbar:** Ein Endpunkt bzw. eine Datei zeigt Umgebung und Version, damit man vor jedem Test prüfen kann, wo man ist.
5. **Keine Tests mit Schreibzugriff auf prod:** automatisierte Tests laufen nur gegen dev/staging. Auf prod laufen nur Smoke-Tests und Umgebungsprüfungen, die lesen und nichts verändern.

### 2.4 Vergleich mit einer anderen Gruppe

> **Hinweis:** Nach dem Plenum ergänzen.

- Wo haben wir unterschiedlich entschieden? _(eintragen)_
- Welche eigenen Zeilen der anderen Gruppe übernehmen wir? _(eintragen)_
- Strittigste Punkte der Klasse: _(eintragen)_

---

## 3. Szenarien durchgespielt

In allen Szenarien gelten diese Annahmen:

- Releases entstehen durch einen Tag `vX.Y.Z` und werden **einmal** gebaut (GitHub-Release mit Jar und Frontend-Bundle).
- Die Artefakte eines Releases sind unveränderlich. Ein Fehler wird durch einen **neuen** Release behoben, nie durch Verschieben eines Tags.
- Jeder Schritt nach prod ist eine bewusste Freigabe. Die Kriterien (was geprüft wird, wer entscheidet) stehen im Testkonzept (Abschnitte 10 und 11).

### Szenario A: Normale Promotion

v1.2.0 läuft auf staging und prod. Wir erstellen v1.3.0, nehmen es auf staging ab und befördern es nach prod.

| Schritt | main | dev | staging | prod |
|---|---|---|---|---|
| Ausgangslage | v1.2.0 + 3 Commits | lokal (main) | v1.2.0 | v1.2.0 |
| Tag `v1.3.0` gesetzt, Release gebaut | v1.3.0 | lokal (main) | v1.2.0 | v1.2.0 |
| Automatisches Deployment nach staging | v1.3.0 | lokal (main) | **v1.3.0** | v1.2.0 |
| Abnahme auf staging bestanden (**Entscheidungspunkt 2**) | v1.3.0 | lokal (main) | v1.3.0 | v1.2.0 |
| Promotion freigegeben (**Entscheidungspunkt 3**) und deployt | v1.3.0 | lokal (main) | v1.3.0 | **v1.3.0** |

**Was ist das Artefakt, das befördert wird?** Das Release-Artefakt aus dem GitHub-Release v1.3.0 (Jar und Frontend-Bundle). Für prod wird **nicht neu gebaut**: Was wir auf staging geprüft haben, muss exakt das sein, was auf prod läuft. Ein neuer Build könnte (andere Abhängigkeiten, andere Build-Umgebung) ein anderes Ergebnis liefern, und die Abnahme würde nichts mehr aussagen (build once, deploy many).

**Was löst das Deployment aus?**

| Ziel | Auslöser |
|---|---|
| dev | manuell (lokaler Build) |
| CI | jeder Push (Build und Tests, kein Deployment) |
| staging | Tag `v*` → GitHub-Release → automatisches Deployment |
| prod | manuelle Freigabe (Promotion) eines Releases, der auf staging abgenommen wurde |

**Entscheidungspunkte im Ablauf:**

1. **Vor dem Release:** CI muss grün sein (Build und Tests), bevor ein Tag gesetzt wird.
2. **Vor der Promotion:** Abnahme auf staging (Tests und manuelle Prüfung).
3. **Vor dem Deployment nach prod:** explizite Freigabe (GitHub Environment `prod` mit Reviewer).
4. **Nach dem Deployment nach prod:** Smoke-Test/Gesundheitsprüfung entscheidet über Rollback.

(Was dort geprüft wird und wer entscheidet: Testkonzept, Abschnitt 10.)

### Szenario B: Abgelehnter Release

v1.3.0 ändert nur das Backend und fällt auf staging bei der Abnahme durch. v1.4.0 ändert nur das Frontend, enthält aber auch die Änderungen von v1.3.0 (inklusive Korrektur) und wird freigegeben.

| Schritt | main | dev | staging | prod |
|---|---|---|---|---|
| Ausgangslage | v1.2.0 | lokal | v1.2.0 | v1.2.0 |
| v1.3.0 (Backend) deployt | v1.3.0 | lokal | **v1.3.0** | v1.2.0 |
| v1.3.0 abgelehnt, Korrektur auf main | v1.3.0 + Fix | lokal | v1.3.0 (abgelehnt) | v1.2.0 |
| v1.4.0 (Frontend + Korrektur) getaggt, auf staging | v1.4.0 | lokal | **v1.4.0** | v1.2.0 |
| v1.4.0 abgenommen und nach prod befördert | v1.4.0 | lokal | v1.4.0 | **v1.4.0** |

**Was muss nach prod deployt werden: nur das Frontend oder beides?** **Beides.** Auf prod läuft noch v1.2.0. Der Unterschied v1.3.0 → v1.4.0 betrifft nur das Frontend, aber der Unterschied v1.2.0 → v1.4.0 enthält auch die Backend-Änderungen aus v1.3.0. Prod hat v1.3.0 nie gesehen.

**Funktioniert der Vergleich mit dem vorherigen Release-Tag noch?** **Nein.** `scripts/detect-changes.sh` sucht mit `git describe` den vorherigen Release-Tag (hier v1.3.0) und vergleicht `v1.3.0..v1.4.0`. Das ergibt «nur Frontend geändert»: Der Job `deploy` würde das Backend **nicht** deployen. Prod bliebe im Backend auf v1.2.0, obwohl wir v1.4.0 ausrollen, und das neue Frontend träfe auf ein Backend, das es nicht erwartet.

**Womit müssen wir künftig vergleichen?** Mit der Version, die **in der Ziel-Umgebung tatsächlich läuft**, nicht mit dem vorherigen Tag. Diese Information gibt es schon: Das Backend meldet seine Version über `VERSION_URL` (nginx `/version`), das Frontend über `<FRONTEND_URL>/version.txt`. Wichtig: Es sind **zwei Versionen**, weil nur der geänderte Teil deployt wird. Backend und Frontend können auf derselben Umgebung verschieden sein (z. B. Backend 1.3.0, Frontend 1.4.0). Die Änderungserkennung vergleicht deshalb pro Teil: Backend-Pfade zwischen laufender Backend-Version und neuem Tag, Frontend-Pfade zwischen laufender Frontend-Version und neuem Tag. Ist eine Version unbekannt (Abfrage nicht erreichbar), wird der Teil deployt.

### Szenario C: Hotfix

Auf prod läuft v1.2.0. Spielende melden einen Fehler (die Web-Konsole stürzt bei einer bestimmten Eingabe ab), der sofort behoben werden muss. Gleichzeitig liegt v1.3.0 auf staging in der Abnahme, und main hat weitere unfertige Commits für v1.4.0. Weder v1.3.0 noch main dürfen jetzt nach prod.

| Schritt | main | dev | staging | prod |
|---|---|---|---|---|
| Ausgangslage | v1.3.0 + WIP für v1.4.0 | lokal (main) | v1.3.0 (in Abnahme) | v1.2.0 |
| Fehlerbericht, Branch `hotfix-1.2.1` ab Tag `v1.2.0`, Fix gebaut | v1.3.0 + WIP | lokal (Hotfix-Branch) | v1.3.0 | v1.2.0 |
| Tag `v1.2.1` auf dem Hotfix-Branch, Release gebaut | v1.3.0 + WIP | lokal | v1.3.0 | v1.2.0 |
| v1.2.1 temporär auf staging getestet (Abnahme von v1.3.0 pausiert) | v1.3.0 + WIP | lokal | **v1.2.1** | v1.2.0 |
| v1.2.1 freigegeben und nach prod | v1.3.0 + WIP | lokal | v1.2.1 | **v1.2.1** |
| Fix per Cherry-Pick nach main, Fix auch in `v1.3.1` (v1.3.0 + Fix) | v1.3.0 + WIP + Fix | lokal (main) | v1.2.1 | v1.2.1 |
| v1.3.1 auf staging, Abnahme wird fortgesetzt | v1.3.0 + WIP + Fix | lokal (main) | **v1.3.1** | v1.2.1 |

```mermaid
gitGraph
  commit id: "Stand v1.2.0" tag: "v1.2.0"
  branch "hotfix-1.2.1"
  checkout main
  commit id: "Feature A"
  commit id: "Release 1.3" tag: "v1.3.0"
  branch "hotfix-1.3.1"
  checkout main
  commit id: "WIP 1.4.0 (a)"
  commit id: "WIP 1.4.0 (b)"
  checkout "hotfix-1.2.1"
  commit id: "Fix Absturz"
  commit id: "Hotfix-Release" tag: "v1.2.1"
  checkout main
  cherry-pick id: "Fix Absturz"
  checkout "hotfix-1.3.1"
  cherry-pick id: "Fix Absturz"
  commit id: "Release 1.3.1" tag: "v1.3.1"
```

**Von welchem Stand aus korrigieren wir den Fehler? Was passiert, wenn wir den Fix einfach auf main committen und einen neuen Release erstellen?**
Wir korrigieren vom Stand, der auf prod läuft: dem Tag `v1.2.0`, in einem Hotfix-Branch. Nur so enthält der Release **ausschliesslich** den Fix. Würden wir den Fix auf main committen und taggen, nähme der Release alle unfertigen Commits für v1.4.0 (und die ungeprüften Änderungen aus v1.3.0) mit nach prod. Das wäre eine ungeprüfte Promotion durch die Hintertür.

**Welche Versionsnummer bekommt der Hotfix? Wo wird der Tag gesetzt?**
`v1.2.1` (Patch-Version von v1.2.0, Semantic Versioning). Der Tag wird **auf dem Hotfix-Branch** gesetzt, nicht auf main. Die Version v1.2.1 ist damit eine Release-Linie, die nicht auf main liegt.

**Wo testen wir den Hotfix, bevor er nach prod geht? Möglichkeiten:**

| Möglichkeit | Vorteile | Nachteile |
|---|---|---|
| **a) Auf staging deployen** (Abnahme von v1.3.0 wird pausiert) | schnell, keine neue Infrastruktur, staging ist prod-ähnlich | blockiert die laufende Abnahme von v1.3.0, nach dem Hotfix muss staging wieder auf v1.3.x gebracht werden |
| **b) Temporäre dritte Umgebung** (z. B. `hotfix`, mit OpenTofu in kurzer Zeit aufgebaut und danach abgebaut) | staging bleibt unberührt, beide Prüfungen laufen parallel | Aufwand und Kosten, Aufbau dauert, Umgebung muss prod ähnlich sein, sonst wenig Aussagekraft |
| **c) Nur lokal/CI testen** | am schnellsten | prüft die Infrastruktur nicht, hohes Risiko bei einem Notfall-Release |

**Entscheidung:** Wir nehmen **a)**: Der Hotfix wird auf staging getestet. Das ist schnell und aussagekräftig, und für ein kleines Projekt sind Aufwand und Kosten von b) nicht gerechtfertigt. Die Abnahme von v1.3.0 wird dokumentiert pausiert. 📄 Bei grösseren Projekten wäre b) denkbar. c) kommt nie in Frage, ohne Test in AWS geht nichts nach prod.

**Was passiert danach mit staging?** Nach dem Hotfix wird staging wieder auf den Stand gebracht, der abgenommen werden soll, hier `v1.3.1` (siehe unten). Danach läuft die Abnahme neu, weil sich das Artefakt geändert hat.

**Wie kommt der Fix zurück nach main? Was passiert, wenn wir das vergessen?**
Der Fix-Commit wird per **Cherry-Pick** (über einen Pull Request) auf main übernommen. Vergessen wir das, enthält die nächste Promotion (v1.4.0 ab main) den Fehler wieder: ein **Regress**. Prod wäre erst repariert und dann wieder kaputt, und das ausgerechnet mit einem Release, der auf staging «grün» war. Regel: Ein Hotfix gilt erst als abgeschlossen, wenn der Fix auf main ist.

**Wie kommt der Fix in v1.3.0 bzw. in den nächsten Release, der nach prod geht? Darf v1.3.0 ohne Fix noch nach prod?**
**Nein.** v1.3.0 wurde vor dem Fix gebaut und würde den Fehler nach prod bringen. Der Tag `v1.3.0` darf nicht verschoben werden. Wir erstellen daher `v1.3.1`: Branch `hotfix-1.3.1` ab `v1.3.0`, Fix per Cherry-Pick, Tag `v1.3.1`. Auf main liegen die unfertigen Commits für v1.4.0, deshalb können wir nicht einfach von main aus taggen. Alle späteren Releases ab main enthalten den Fix, weil er per Cherry-Pick auf main liegt.

**Welche Teile des heutigen Release-Prozesses gehen davon aus, dass jeder Release-Tag auf main liegt?** (Aus dem Lesen von `release.yml` und `detect-changes.sh`; getestet wird in Auftrag 324-3.)

- **Sicher betroffen: Job `verify` in `release.yml`.** Der Schritt «Tagged commit must be on main» prüft mit `git merge-base --is-ancestor "$GITHUB_SHA" origin/main`. Ein Tag `v1.2.1` auf `hotfix-1.2.1` besteht diese Prüfung nicht, der Release würde abbrechen. In 324-3 muss die Prüfung angepasst werden, z. B. «Commit liegt auf `main` **oder** auf einem Branch `hotfix-*`».
- **Changelog:** `verify` verlangt einen Eintrag `## 1.2.1 - <Datum>` in `CHANGELOG.md` **auf dem getaggten Commit**, und die Release Notes werden daraus extrahiert. Der Hotfix-Branch geht von v1.2.0 aus und kennt die Einträge für 1.3.0 nicht. Der Eintrag für 1.2.1 muss also auf dem Hotfix-Branch stehen und danach auch nach main kommen. Dort steht er unterhalb von 1.3.0, die Reihenfolge ist nach Version, nicht nach Datum.
- **Änderungserkennung:** `detect-changes.sh` nimmt per `git describe` den nächsten Tag **in der Vorgeschichte** des Commits. Für `v1.2.1` ist das `v1.2.0`, und das passt für einen Hotfix. Es funktioniert hier also zufällig richtig, ist aber nicht auf die Umgebung bezogen (siehe Szenario B).
- **`deploy.yml`:** Es gibt nur eine Umgebung, und «Deploy» hat keinen Parameter dafür. Für den Test des Hotfixes auf staging und für prod braucht der Workflow eine Eingabe `environment` (324-2/324-3).
- **«Latest» auf GitHub:** `gh release create` wird ohne `--latest` aufgerufen. Welcher Release als jüngster markiert wird, wenn v1.2.1 nach v1.3.0 entsteht, ist zu prüfen (Vermutung). Sonst `--latest=false` für Hotfix-Releases.
- **`build.yml`:** läuft auf jedem Push (ausser `gh-pages`), also auch auf Hotfix-Branches. Der Pull Request mit dem Cherry-Pick geht nach `main` und wird dort normal geprüft.

**Verglichene Vorgehen und Entscheidung:**

| Vorgehen | Beschreibung | Vorteile | Nachteile |
|---|---|---|---|
| **Hotfix-/Release-Branch + Cherry-Pick** | Branch ab dem Tag in prod, Fix, Tag auf dem Branch, Fix zurück auf main | Release enthält nur den Fix, klar und gut kontrollierbar | zusätzliche Branches, Cherry-Pick nötig, Gefahr, die Rückführung zu vergessen |
| **Trunk-based, fix forward** | Fix auf main, neuer Release ab main (evtl. mit Feature-Flags) | einfach, nur ein Branch | main muss immer releasefähig sein; unfertige Änderungen gehen mit oder brauchen Feature-Flags; bei uns mit WIP auf main nicht möglich |
| **GitFlow** | dauerhafte Branches `develop`, `release/*`, `hotfix/*` | klare Regeln für alles | viel Aufwand und Overhead für ein kleines Projekt |

**Entscheidung:** Hotfix-Branch ab dem Tag in prod mit Cherry-Pick zurück nach main. Fix forward reicht nicht, weil main unfertige Arbeit enthält und wir den Fix sofort und ohne WIP ausliefern müssen. GitFlow ist für unser Team zu schwer. Im Normalfall arbeiten wir trunk-based, Hotfix-Branches sind die Ausnahme und kurzlebig.

### Szenario D: Rollback oder Hotfix?

Nach der Promotion von v1.4.0 nach prod tritt ein Fehler auf.

| Schritt | main | dev | staging | prod |
|---|---|---|---|---|
| Ausgangslage | v1.4.0 | lokal | v1.4.0 | v1.4.0 |
| Fehler auf prod entdeckt | v1.4.0 | lokal | v1.4.0 | v1.4.0 (fehlerhaft) |
| Rollback: v1.3.x (letzter guter Stand) wird deployt | v1.4.0 | lokal | v1.4.0 | **v1.3.x** |
| Fix auf main, neuer Release v1.4.1, auf staging abgenommen | v1.4.1 | lokal | **v1.4.1** | v1.3.x |
| v1.4.1 nach prod befördert | v1.4.1 | lokal | v1.4.1 | **v1.4.1** |

**Wann genügt ein Rollback, wann braucht es einen Hotfix?**

| | Rollback | Hotfix |
|---|---|---|
| Wann? | Fehler wurde durch die neue Version eingeführt, der alte Stand ist bekannt gut und weiter verträglich (Konfiguration, Daten) | Der Fehler liegt auch in der alten Version, oder ein Rollback ist nicht möglich (inkompatible Datenänderung, Sicherheitslücke, die schon in der Vorversion steckt) |
| Ergebnis | prod läuft wieder auf der alten Version, der Fehler bleibt im neuen Release | prod läuft auf einer neuen Version mit dem Fix |

**Was ist schneller? Was ist riskanter?** Ein Rollback ist in der Regel **schneller**: Das Artefakt existiert bereits und wurde schon einmal auf prod betrieben, es braucht keinen Code, Build oder neuen Test. Ein Hotfix braucht Fehlersuche, Code, Build und Test. **Riskanter** ist der Hotfix: neuer, wenig getesteter Code unter Zeitdruck. Beim Rollback ist das Risiko tiefer, aber nicht null (z. B. Daten- oder Schnittstellen-Kompatibilität).

**Wie läuft ein Rollback technisch ab?** Das **bestehende Artefakt** des früheren Releases (z. B. `tictactest-1.3.1.jar` und `tictactest-frontend-1.3.1.zip` aus dem GitHub-Release v1.3.1) wird erneut nach prod deployt, ohne neuen Build. Das geht mit dem vorhandenen Workflow «Deploy» (`workflow_dispatch`, Eingabe `version`, beide Teile aktiviert): Er lädt die Assets mit `gh release download`, kopiert das Jar in den Artefakt-Bucket, startet per SSM `tictactest-deploy 1.3.1` und prüft danach die Versionsabfrage. Das Skript auf der Instanz startet das Jar zuerst kurz zum Test. Scheitert das, bleibt die laufende Version aktiv.

Die **Änderungserkennung** (`detect-changes.sh`) wird bei diesem Weg nicht benutzt, weil sie nur im Release-Workflow läuft. Das ist hier ein Vorteil: Beim Rollback sollen immer **beide** Teile auf die alte Version gesetzt werden, auch wenn sie nur in einem Teil verschieden sind. Würde man die Erkennung nach vorne vergleichen (v1.3.1 gegen v1.4.0), wären Backend und Frontend je nach Änderung falsch eingeschätzt. Für 324-3 gilt: Rollback deployt immer beide Teile, und es gibt eine Eingabe `environment`.

**Wie wäre es, wenn TicTacTest Spielstände speichern würde und v1.4.0 das Datenformat geändert hätte?** 📄 Dann ist ein Rollback **gefährlich oder unmöglich**: v1.4.0 hat Spielstände im neuen Format geschrieben, und das alte Backend kann sie vielleicht nicht lesen oder beschädigt sie. Auch ein Restore des Backups würde alle neuen Spielstände seit der Promotion löschen. Gegenmassnahmen:

- **Abwärtskompatible Änderungen** am Datenformat (expand/contract: erst erweitern, später aufräumen), sodass die alte und die neue Version mit denselben Daten arbeiten können.
- **Backup vor jeder Promotion** und getesteter Restore.
- Bei inkompatiblen Änderungen: **Hotfix (fix forward)** statt Rollback, oder Datenmigration in beide Richtungen.
- Datenmigration auf staging mit realistischen (anonymisierten) Daten testen.

---

## 4. Unser Ablauf: verbindliche Regeln

### 4.1 Promotion-Ablauf

```mermaid
flowchart LR
  subgraph DEV["dev (lokal / Devcontainer)"]
    A["Entwickeln auf Feature-Branch<br/>lokaler Build"]
  end
  subgraph CI["CI (kurzlebig)"]
    B["Build und Tests<br/>bei jedem Push / PR"]
  end
  A -->|"Push / PR"| B
  B --> D1{{"Entscheid 1:<br/>CI grün, Review OK?"}}
  D1 -->|"ja: Merge nach main"| C["Tag vX.Y.Z auf main<br/>GitHub-Release: Jar + Frontend<br/>(einmal gebaut)"]
  D1 -->|"nein"| A
  C -->|"automatisch"| S["staging (AWS)<br/>Artefakt vX.Y.Z"]
  S --> D2{{"Entscheid 2:<br/>Abnahme bestanden?<br/>(Kriterien: Testkonzept)"}}
  D2 -->|"nein: abgelehnt"| A
  D2 -->|"ja"| D3{{"Entscheid 3:<br/>Freigabe prod<br/>(manuell, Reviewer)"}}
  D3 -->|"Freigabe"| P["prod (AWS)<br/>dasselbe Artefakt vX.Y.Z"]
  D3 -->|"abgelehnt"| A
  P --> D4{{"Entscheid 4:<br/>Smoke-Test OK?"}}
  D4 -->|"nein"| R["Rollback auf letzte gute Version"]
  D4 -->|"ja"| OK["Release abgeschlossen"]
```

**Kernregeln:**

1. Ein Release wird **einmal** gebaut (Tag `vX.Y.Z`). Staging und prod erhalten **dasselbe** Artefakt.
2. Unterschiede zwischen Umgebungen stehen **nur** in Konfiguration und Infrastruktur.
3. Nach prod geht nur ein Release, der auf staging abgenommen wurde.
4. Die Änderungserkennung vergleicht mit der **in der Ziel-Umgebung laufenden Version**, nicht mit dem vorherigen Tag.
5. Jede Umgebung zeigt ihre Version und ihren Namen an (Banner, Version-Endpunkt).

### 4.2 Branching und Tagging

| Thema | Regel |
|---|---|
| **Normalfall** | Trunk-based, wie heute: kurzlebige Branches mit kurzem Namen in Kleinbuchstaben (z. B. `fix-changelog`, `testkonzept-update`), Pull Request nach `main`, CI muss grün sein, Merge als Merge-Commit (`Merge pull request #N from ...`), Branch danach löschen |
| **Commit-Meldungen** | Conventional Commits auf Englisch, wie bisher (`docs: ...`, `feat(frontend): ...`, `fix: ...`, `ci: ...`) |
| **Releases** | Tag `vX.Y.Z` (Semantic Versioning) auf `main`, nachdem der Eintrag `## X.Y.Z - Datum` in `CHANGELOG.md` auf `main` liegt (`RELEASE.md`). Reine Doku-Änderungen (wie dieses Konzept) lösen keinen Release aus. Nach dem Taggen werden Tags nie verschoben oder gelöscht. |
| **Hotfix-Branch** | `hotfix-X.Y.Z` (z. B. `hotfix-1.2.1`), erstellt vom **Tag, der auf prod läuft** |
| **Hotfix-Tag** | `vX.Y.Z` (Patch-Erhöhung) **auf dem Hotfix-Branch** |
| **Nachbesserung eines Releases in Abnahme** | ebenfalls `hotfix-X.Y.Z` (z. B. `hotfix-1.3.1`), erstellt vom Tag in Abnahme (hier `v1.3.0`); nur nötig, wenn `main` schon unfertige Änderungen enthält |
| **Hotfix-Tag und `release.yml`** | Der Job `verify` muss Tags auf `hotfix-*`-Branches zulassen (heute nur `main`). Der Eintrag in `CHANGELOG.md` steht auf dem Hotfix-Branch **und** wird nach `main` übernommen. Umsetzung in Auftrag 324-3. |
| **Fix zurück nach main** | Cherry-Pick des Fix-Commits per Pull Request nach `main`. **Der Hotfix ist erst abgeschlossen, wenn der Fix auf main ist.** |
| **Fix in staging-Release** | Ist ein Release in der Abnahme, wird er mit dem Fix neu getaggt (neue Patch-Version), nie verändert |
| **Aufräumen** | Hotfix-Branches werden nach der Rückführung gelöscht (die Tags bleiben) |

### 4.3 Hotfix-Weg

```mermaid
flowchart TD
  F["Fehlerbericht von Spielenden"] --> T{"Fehler auf prod<br/>bestätigt und kritisch?"}
  T -->|"nein"| N["Normaler Ablauf: Fix auf main, regulärer Release"]
  T -->|"ja"| RB{"Rollback möglich<br/>und ausreichend?"}
  RB -->|"ja"| ROLL["Rollback auf letzte gute Version<br/>(Fix danach im normalen Ablauf)"]
  RB -->|"nein"| H["Branch hotfix-X.Y.Z<br/>ab Tag, der auf prod läuft"]
  H --> FIX["Fix + Test + Review"]
  FIX --> TAG["Tag vX.Y.Z auf dem Hotfix-Branch<br/>GitHub-Release bauen"]
  TAG --> STG["Deployment auf staging<br/>(laufende Abnahme pausiert)"]
  STG --> D1{{"Test bestanden?"}}
  D1 -->|"nein"| FIX
  D1 -->|"ja"| D2{{"Freigabe prod"}}
  D2 --> PROD["Deployment auf prod<br/>(dasselbe Artefakt)"]
  PROD --> SM{{"Smoke-Test OK?"}}
  SM -->|"nein"| ROLL
  SM -->|"ja"| BACK["Cherry-Pick des Fixes nach main (PR)"]
  BACK --> REL["Fix in den Release in Abnahme:<br/>neuer Tag, z. B. v1.3.1"]
  REL --> RS["staging wieder auf den Stand in Abnahme,<br/>Abnahme neu starten"]
  RS --> DONE["Hotfix abgeschlossen<br/>Branch löschen"]
```

### 4.4 Rollback

- **Wann:** Nach einer Promotion zeigt der Smoke-Test oder die Beobachtung einen Fehler, und die Vorversion ist bekannt gut und mit Konfiguration und Daten kompatibel (siehe Szenario D).
- **Wie:** Workflow «Deploy» (`workflow_dispatch`) mit der Version der letzten guten Version und **beiden** Teilen (Backend und Frontend). Es wird das bestehende Artefakt aus dem GitHub-Release deployt: kein neuer Build, kein `tofu apply`. Danach prüft der Workflow die Versionsabfrage.
- **Wohin:** Nur in die betroffene Umgebung (meistens prod), über die Eingabe `environment` des Workflows (324-3). Staging bleibt auf dem Stand, auf dem der Fehler reproduziert werden kann.
- **Änderungserkennung:** wird beim Rollback nicht benutzt, es werden immer beide Teile gesetzt.
- **Danach:** Der Fehler wird im normalen Ablauf (oder als Hotfix, falls nötig) behoben. Der fehlerhafte Release wird als nicht freigegeben markiert und darf nicht erneut befördert werden. Die Bedingungen für einen Rollback (wer, auf welche Versionen, Prüfung danach) stehen im Testkonzept, Abschnitt 12.
- **Grenze:** 📄 Bei Datenformat-Änderungen ist ein Rollback nur möglich, wenn die Daten abwärtskompatibel sind (siehe Szenario D). Sonst Hotfix.

---

## 5. Verweis auf das Testkonzept

Welche Prüfungen auf welcher Umgebung laufen, welche Bedingungen für die Promotion von dev über staging nach prod erfüllt sein müssen (Quality Gates) und wer darüber entscheidet, steht im Testkonzept (ab Version 0.5): [`Testkonzept.md`](Testkonzept.md). Abschnitt 6 beschreibt die Tests pro Umgebung, Abschnitt 10 die Quality Gates mit Fehlerklassifikation, Abschnitt 11 die Freigabe nach prod, Abschnitt 12 den Rollback und Abschnitt 13 die Kapazität.

Weiterführende Dokumente: [`deployment.md`](deployment.md) (Aufbau und Deployment der Umgebung), [`../RELEASE.md`](../RELEASE.md) (Release-Prozess), [`CI-CD-Pipeline.md`](CI-CD-Pipeline.md) (Workflows).

Die Entscheidungspunkte 1 bis 4 aus Abschnitt 4.1 sind dort mit konkreten Kriterien hinterlegt (Gates G1 bis G5, Testkonzept Abschnitt 10).

## 6. Umgebungen mit OpenTofu umsetzen (Auftrag 324-2)

### 6.1 Ansatz: eine Konfiguration für mehrere Umgebungen

Verglichen wurden drei Ansätze. Entscheidend sind die zwei Fragen aus dem Auftrag.

| | Modul + ein Verzeichnis pro Umgebung | Ein Root-Modul + eine `.tfvars`-Datei pro Umgebung | Workspaces |
|---|---|---|---|
| **Aufbau** | Ressourcen einmal in `infra/modules/tictactest`, pro Umgebung ein kleines Root in `infra/envs/<umgebung>/` mit eigenem State | ein Root, `tofu apply -var-file=staging.tfvars` | ein Root, `tofu workspace new prod`, State pro Workspace |
| **Wo liegt der State?** | im Verzeichnis der Umgebung, durch den Ort der Befehle bestimmt | standardmässig eine einzige Datei, für getrennte Stände braucht man `-state=...` oder Backend-Optionen | `terraform.tfstate.d/<workspace>/` |
| **Falsche Umgebung `tofu destroy`?** | Man müsste im falschen Ordner stehen. Ordnername und Prompt zeigen die Umgebung. | Wer `-var-file` oder `-state` vergisst oder verwechselt, wendet prod-Werte auf den staging-State an (oder umgekehrt). Das kann beide Umgebungen beschädigen. | Man muss den richtigen Workspace gewählt haben. Der aktive Workspace ist unsichtbar, ein Vergessen zerstört die falsche Umgebung. |
| **Aufwand, die bestehende Umgebung zu übernehmen** | mittel: Dateien verschieben, `moved`-Blöcke für jede Ressource (12), State-Datei in den neuen Ordner | gering: nichts wird verschoben, nur Variablen ergänzen | gering bis mittel: der bestehende State wird zum Workspace `default`, der dann «staging» sein müsste |
| **Unterschiede pro Umgebung (z. B. Schutzregeln)** | ein eigenes Root pro Umgebung kann eigene Werte und Provider-Tags setzen | nur über Variablen | nur über Variablen und den Workspace-Namen |

**Entscheid: Modul + ein Verzeichnis pro Umgebung.** Die Isolation hängt hier nicht an einem Parameter, den man vergessen kann, sondern am Ordner, in dem man arbeitet. Der State liegt neben der Konfiguration der Umgebung, ein `tofu destroy` in `envs/staging` kann prod nicht kennen. Die Ressourcen sind nur einmal beschrieben (Modul), die Roots enthalten nur Werte, Provider, Tags und Ausgaben. Der Mehraufwand bei der Übernahme (`moved`-Blöcke) fällt einmal an.

**Grenze des Ansatzes:** `lifecycle { prevent_destroy }` akzeptiert nur feste Werte, keine Variablen. Es lässt sich daher nicht nur für prod aktivieren, solange die Ressource im gemeinsamen Modul steht. Für einen Schutz nur auf prod braucht es ein Attribut, das eine Variable annimmt (z. B. `disable_api_termination` der Instanz).

### 6.2 Bestehende Umgebung wird staging (ohne Neuaufbau)

**Vorgehen**

1. **State gesichert**, ausserhalb des Repositorys: Kopie von `terraform.tfstate` nach `~\tofu-backup\staging-before-324-2.tfstate`.
2. **Ausgangslage geprüft:** `tofu plan` auf der alten Struktur ergab «No changes», Spiel und Versionsabfrage (1.1.4) erreichbar. So ist spätere Abweichung dem Umbau zuzuordnen.
3. **Dateien verschoben** (`git mv`): `compute.tf`, `network.tf`, `storage.tf`, `variables.tf`, `outputs.tf`, `main.tf` und `user_data.sh.tftpl` nach `infra/modules/tictactest/`. Provider und `terraform`-Block (mit Version) wanderten ins Root, da ein Modul den Provider nicht festlegen soll.
4. **State-Datei und Lock-Datei verschoben** nach `infra/envs/staging/`. Die State-Datei bleibt per `.gitignore` aus dem Repository.
5. **Root `infra/envs/staging`** erstellt: Provider mit `default_tags` (neu: `Environment = staging`), Aufruf des Moduls, Ausgaben (dieselben Namen wie bisher) und **zwölf `moved`-Blöcke**, einer pro verwaltete Ressource, z. B. `aws_instance.app` → `module.tictactest.aws_instance.app`. Die `data`-Quellen brauchen keinen, sie werden neu gelesen.
6. `tofu init`, `tofu validate`, `tofu plan` im Ordner `infra/envs/staging`, danach `tofu apply`.

**Ergebnis von `tofu plan`:** `Plan: 0 to add, 5 to change, 0 to destroy.`

| Was | Anzahl | Warum |
|---|---|---|
| Ressourcen verschoben (`has moved to`) | 12 | neue Adresse im Modul, gleiche Objekte in AWS |
| Ressourcen in place geändert | 5 | der neue Tag `Environment = staging` aus den `default_tags` (Tags lassen sich ohne Neuerstellung ändern) |
| Ressourcen neu erstellt oder gelöscht | **0** | |

Nach dem `apply`: `tofu plan` meldet «No changes», die Spiel-URL ist unverändert erreichbar, die Versionsabfrage liefert weiterhin 1.1.4.

**Neue Namen und Tags: Wo wird eine Neuerstellung in Kauf genommen?** Nirgends. Die Namen enthalten Teile, die eine Neuerstellung auslösen oder die URL verändern würden:

- Die **Bucket-Namen** leiten sich aus `name_prefix` ab. Sie sind Teil der Frontend-URL und des Artefakt-Buckets. Ein neuer Name würde die Buckets neu erstellen und die URL ändern. Das widerspricht dem Ziel des Auftrags.
- Der **Name des Key Pairs** ist ein Attribut der Instanz. Eine Änderung ersetzt die Instanz, das Jar ginge verloren und müsste neu deployt werden.
- Der **Name der Security Group** erzwingt deren Neuerstellung, die an der laufenden Instanz hängt.

Staging behält deshalb `name_prefix = "tictactest"`. Die Zuordnung zur Umgebung geschieht über den Tag `Environment = staging` (in place änderbar). Neue Ressourcen für prod erhalten `name_prefix = "tictactest-prod"` und den Tag `Environment = prod`. Die Namen von staging und prod unterscheiden sich damit weiterhin eindeutig. Der Preis: Der Name von staging enthält das Wort «staging» nicht. Bei einem späteren Neuaufbau von staging (`destroy`/`apply`) liesse sich der Präfix ohne Risiko anpassen, weil dann ohnehin alles neu entsteht.

---

### 6.3 prod aufbauen und Isolation nachweisen

**prod aufbauen.** Das Root `infra/envs/prod` ruft dasselbe Modul auf wie staging. Es unterscheidet sich nur in den Werten:

| | staging | prod |
|---|---|---|
| Ordner und State | `infra/envs/staging` | `infra/envs/prod` (eigene State-Datei) |
| `name_prefix` | `tictactest` (ursprüngliche Namen) | `tictactest-prod` |
| Tag `Environment` | `staging` | `prod` |
| SSH (Port 22) | nur über `ssh_allowed_cidrs`, standardmässig zu | fest geschlossen, nicht als Variable (eine `.tfvars`-Datei kann ihn nicht öffnen) |
| SSH-Schlüssel | `~/.ssh/tictactest-aws` | eigener Schlüssel `~/.ssh/tictactest-prod` |

Die Ressourcen sind nur einmal beschrieben, im Modul. Die beiden Roots enthalten Provider, Aufruf des Moduls und die Ausgaben. Eine Änderung am Modul wirkt auf beide Umgebungen, bleibt aber eine bewusste Aktion pro Ordner (`tofu apply` in der jeweiligen Umgebung).

Danach wurde der aktuelle Release **1.1.4 von Hand** auf prod deployt: `.\scripts\deploy-manual.ps1 -Version 1.1.4 -Environment prod`. Beide Umgebungen melden danach die Version 1.1.4, die Adressen unterscheiden sich:

- staging: `http://tictactest-frontend-<Konto-ID>.s3-website-…`
- prod: `http://tictactest-prod-frontend-<Konto-ID>.s3-website-…`

**Isolation: staging abbauen und neu aufbauen, während prod läuft.** In einem zweiten Terminal prüfte ein Skript alle 5 Sekunden die Versionsabfrage und das Frontend von prod sowie das Frontend von staging (Log `isolation-proof.log`). Im ersten Terminal wurde in `infra/envs/staging` `tofu destroy` und danach `tofu apply` ausgeführt, anschliessend Release 1.1.4 wieder deployt.

```text
16:12:22  prod version=1.1.4  prod frontend=200  staging frontend=200
16:12:28  prod version=1.1.4  prod frontend=200  staging frontend=200
16:12:33  prod version=1.1.4  prod frontend=200  staging frontend=NO ANSWER   <- staging wird abgebaut
   ...
16:17:37  prod version=1.1.4  prod frontend=200  staging frontend=NO ANSWER
16:17:42  prod version=1.1.4  prod frontend=200  staging frontend=200         <- staging wieder da
16:17:48  prod version=1.1.4  prod frontend=200  staging frontend=200
```

| Beobachtung | Ergebnis |
|---|---|
| staging | ca. 5 Minuten nicht erreichbar (16:12:33 bis 16:17:42), danach wieder mit Version 1.1.4 |
| prod Frontend | in der ganzen Zeit `200` |
| prod Versionsabfrage | in der ganzen Zeit `1.1.4`, mit **einer** Ausnahme: um 16:15:16 antwortete sie einmal nicht innerhalb von 5 Sekunden. Beim nächsten Check, 5 Sekunden später, war sie wieder da. |

Die eine Ausnahme wurde geprüft: Auf der prod-Instanz lief seit dem Start (14:38 UTC) alles unverändert. nginx ist seit 14:39 UTC aktiv, der Dienst seit dem Deployment um 14:59 UTC. Beides liegt vor 15:15 UTC (= 16:15 Ortszeit). Die Instanz und die Dienste wurden also nicht neu gestartet. Wir werten die Ausnahme als einzelnen Netzwerk-Timeout. Staging und prod teilen keine Ressourcen, ein Zusammenhang ist nicht erkennbar, aber aus dem Log allein auch nicht auszuschliessen.

**Was sich nach dem Neuaufbau von staging geändert hat**

| Wert | Nach dem Neuaufbau |
|---|---|
| Elastic IP, Instanz-ID | neu (die Instanz und die IP wurden neu erstellt) |
| `console_url`, `version_url` | neu (enthalten die IP) |
| Frontend-URL (`game_url`), Bucket-Namen | **gleich** (Bucket-Namen hängen nur von `name_prefix` und der Konto-ID ab) |
| Jar auf der Instanz | weg, Release 1.1.4 musste neu deployt werden |
| GitHub-Variablen (Instanz-ID, Versions-URL) | **veraltet**, müssen neu gesetzt werden (siehe Abschnitt 7) |

**Beobachtung beim ersten Deployment auf eine neue Instanz.** Der erste Versuch, 1.1.4 auf das neue staging zu deployen, schlug fehl: `tictactest-deploy: No such file or directory` (Exit 127). Der SSM-Agent nimmt Befehle schon an, bevor das First-Boot-Skript (`user_data`) fertig ist, und das Deploy-Skript wird erst am Ende von `user_data` installiert. Nach ein paar Minuten und einem zweiten Aufruf klappte das Deployment. Für die Pipeline heisst das: Direkt nach `tofu apply` muss man warten oder das Deployment wiederholen.

---

## 7. GitHub Environments (Auftrag 324-2, Teil 4)

Die Pipeline deployt in ein GitHub Environment. Ein Job mit `environment: staging` sieht nur die
Werte von staging, einer mit `environment: prod` nur die von prod. Die Namen der Variablen sind in
beiden gleich, der Deploy-Job ist deshalb für beide identisch.

| | |
|---|---|
| Environments | `staging` und `prod` (angelegt durch `scripts/set-github-variables.ps1`) |
| Environment-Variablen | `INSTANCE_ID`, `ARTIFACT_BUCKET`, `FRONTEND_BUCKET`, `VERSION_URL`, `FRONTEND_URL` aus den OpenTofu-Outputs der jeweiligen Umgebung |
| Repository-Ebene | die drei AWS-Secrets und `AWS_REGION` (gleich für beide, ein Learner-Lab-Konto) |
| Release-Deployment | `release.yml` ruft `deploy.yml` mit `environment: staging` auf. Ein Release landet wie bisher automatisch auf staging. |
| Manuelles Deployment | Workflow «Deploy» mit Auswahl `staging` oder `prod`. Für prod gelten Gates, Freigabe und erlaubte Branches und Tags (Auftrag 324-3, `docs/deployment.md`). |
| Nachweis: unterschiedliche Werte | Workflow `show-environment.yml` gibt die Variablen beider Environments aus (nur Variablen, keine Secrets). Läufe: [staging](https://github.com/viertje/450-tictactest-ocv/actions/runs/48094421960), [prod](https://github.com/viertje/450-tictactest-ocv/actions/runs/48094441893) |
| Nachweis: Release nach staging | Release `v1.1.5` ([Lauf #8](https://github.com/viertje/450-tictactest-ocv/actions/runs/48095998209)): Der Job «Deploy 1.1.5 to staging» lief automatisch nach dem Tag-Push (19 s) und verlinkt die staging-Adresse. Danach meldete staging die Version 1.1.5, prod weiterhin 1.1.4. Die Änderungserkennung stufte Backend und Frontend als geändert ein, weil `deploy.yml` und `release.yml` angepasst wurden. |

Das Secrets-Konzept (was wohin gehört, was nicht in GitHub gehört, was nach `destroy`/`apply` angepasst werden muss)
steht in [`deployment.md`](deployment.md).

---

## Checkliste

- [x] Diskussionsfragen aus Teil 1 beantwortet (Ergänzungen aus dem Plenum noch offen)
- [x] Matrix vollständig ausgefüllt, mindestens zwei eigene Zeilen (Vergleich mit anderer Gruppe noch offen)
- [x] Umgesetzte und nur konzeptionelle Anforderungen gekennzeichnet
- [x] Gemeinsamkeiten und Unterschiede staging/prod begründet
- [x] Szenarien A–D mit Versionstabellen durchgespielt
- [x] Hotfix: Ausgangsstand, Version, Testort, Rückführung nach main geklärt, drei Vorgehen verglichen
- [x] Rollback und Hotfix voneinander abgegrenzt
- [x] Promotion-Ablauf und Hotfix-Weg als Diagramme, Branching- und Tagging-Regeln festgehalten
- [x] Verweis auf die Promotion-Bedingungen im Testkonzept (Auftrag 450-1)

### Auftrag 324-2

- [x] Mindestens zwei Ansätze verglichen, Entscheid begründet (6.1)
- [x] Bestehende Umgebung als staging übernommen, `tofu plan` vorher geprüft, keine Neuerstellung (6.2)
- [x] Getrennter State, Namen und Tags zeigen die Umgebung, Ressourcen nur einmal beschrieben (6.1, 6.3)
- [x] Isolation nachgewiesen: staging neu aufgebaut, prod lief weiter (6.3)
- [x] GitHub Environments mit Variablen pro Umgebung, gleiche Namen in beiden (7), Läufe von `show-environment.yml` verlinkt
- [x] Release deployt automatisch nach staging, mit den Werten von staging (7)
- [x] Keine Zugangsdaten, keine State-Dateien im Repository (geprüft mit `git ls-files` und `git grep`: keine `.tfstate`, `.tfvars`, Schlüssel oder AWS-Zugangsdaten versioniert)
