# GitHub Actions über Dependabot (gepinnt, gruppiert, Automerge) – Implementierungsplan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

> Ersetzt `2026-11-18-renovate-github-actions.md`. Renovate kann mit `GITHUB_TOKEN` keine Workflow-Dateien pushen, deshalb bleiben GitHub Actions bei Dependabot.

**Goal:** GitHub Actions werden – in diesem Repo und als Empfehlung für alle Konsumenten – von Dependabot aktualisiert:
- Jede Action ist per Commit-SHA gepinnt, mit Versionskommentar `# vX.Y.Z`.
- Minor- und Patch-Updates kommen in einem gemeinsamen PR.
- Majors kommen als eigener PR pro Action.
- Beide PR-Arten werden bei grüner CI vom Finish-Job automatisch gemerged. Wichtig ist nur, dass Majors getrennt bleiben.
- Neue Releases warten 3 Tage (`cooldown`).

Der eigene `update-actions`-Mechanismus fällt weg. Ein neuer Skill richtet Renovate und Dependabot in Konsumenten-Repos ein.

**Architecture:**
- **Pin-Quelle:** `ci_gen` löst die Pins heute zur Generierungszeit live per `git ls-remote` aus `tool/ci_gen/common/tools.dart` auf (`actions/checkout@v7` → SHA des Floating-Tags). Ohne `update-actions` würde Dependabot die generierten Dateien direkt ändern. Der nächste `ci_gen`-Lauf würde das wieder überschreiben, einen Major-Sprung von Dependabot also zurückdrehen. Deshalb kommt eine neue, handgeschriebene Pin-Datei `.github/workflows/action-pins.yml` (ein Workflow, der nie läuft). Sie ist die einzige Quelle für die Pins. Dependabot pflegt sie im **selben PR** wie alle generierten Workflows, denn alles liegt unter `directory: /`. `ci_gen` liest sie offline, ohne Netzwerk. Damit ist die Generierung deterministisch.
- **Kommentare:** `YamlWriter` kann keine Kommentare schreiben, die Ausgabe läuft aber ohnehin als Text durch `yq -P`. `ci_gen` hängt danach an jede `uses: …@<sha>`-Zeile ` # <version>` aus der Pin-Datei an. Das ist eine kleine Textnachbearbeitung, kein Umbau der Typen.
- **Konsistenz:** Ein neuer CI-Job generiert alles neu und bricht bei einem Diff ab. Ein Dependabot-PR ist nur dann grün und damit automatisch mergebar, wenn Pin-Datei und generierte Workflows exakt übereinstimmen.
- **Automerge:** `renovate-finish.yml` akzeptiert zusätzlich PRs von `dependabot[bot]` aus `dependabot/github_actions/…` und merged sie bei grüner CI genauso wie Renovate-PRs, egal ob gruppiert (minor/patch) oder einzelner Major. Eine Unterscheidung nach Update-Typ braucht es nicht.

**Tech Stack:** Dart (`tool/ci_gen`), `yq`, GitHub Actions, Dependabot, `gh` CLI, Agent Skills (`skills/`).

## Global Constraints

- `.github/workflows/*.yml` der generierten Workflows nie von Hand ändern. Änderungen in `tool/ci_gen/**`, dann `dart run tool/ci_gen.dart`. **Ausnahme:** `action-pins.yml` und die handgeschriebenen `dart_test_tools_*.yml`, `sbx-kits*.yml`, `flatpak-flutter-extension.yaml`.
- `ci_gen` braucht vorher `dart run build_runner build` (die `*.freezed.dart` unter `tool/ci_gen/types` sind nicht eingecheckt) und `yq` im `PATH`.
- Changelog und Version nur über `dart run bin/cider.dart`.
- Analyse über den Dart-MCP-Server (`mcp__dart__analyze_files`), nicht über `dart analyze`.
- Versionskommentare immer exakt `vX.Y.Z` bzw. so, wie der Tag des Upstream-Repos heißt (z. B. `v0.6.0`). Keine Floating-Tags (`# v7`) im Kommentar.

## Review Focus

1. **Arbeitsannahme für den ersten Wurf (ungeprüft, bewusst ohne Spike):** Dependabot-PRs starten die normale CI sofort, ohne „Approve workflows to run“. Am Ende darf der Finish-Job den PR mit `GITHUB_TOKEN` mergen, obwohl er `.github/workflows/` ändert. Es gibt kein Freigabe-Gate und kein zusätzliches Token. Was davon in der Praxis nicht hält, wird nach dem ersten echten Dependabot-Lauf in einer Folge-Iteration angegangen (siehe *Nach der Umsetzung*).
2. **Rechte in Dependabot-Läufen:** `pull_request`-Läufe, die Dependabot auslöst, haben standardmäßig ein read-only `GITHUB_TOKEN` und nur Dependabot-Secrets. Laut GitHub-Doku hebt der `permissions:`-Key das an. Der Finish-Job braucht `contents`/`pull-requests`/`actions: write` und keine Secrets.
3. **Ein Dependabot-PR für alles:** Nur Dateien unter **einem** `directory`-Eintrag landen im selben PR. `directories` mit mehreren Einträgen erzeugt einen PR pro Verzeichnis, `group-by: dependency-name` einen PR pro Dependency. Nach Task 2 enthält keine Composite Action dieses Repos mehr eine Fremd-Action, also reicht `directory: /`. Kommt später eine dazu, gehört ihr Pin trotzdem in `action-pins.yml`, und der Konsistenz-Check meldet die Abweichung.
4. **Kommentarformat:** Dependabot schreibt `@<sha> # v7.1.0`. `ci_gen` muss exakt dieselbe Zeile erzeugen (ein Leerzeichen vor `#`, eines danach), sonst wird jeder Dependabot-PR vom Konsistenz-Check rot.
5. **Majors getrennt:** Majors dürfen nie in den gruppierten minor/patch-PR rutschen. Das stellt die Gruppe mit `update-types: [minor, patch]` sicher. Majors passen in keine Gruppe und bekommen deshalb je Action einen eigenen PR.

---

### Task 1: Pin-Datei und Versionskommentare in `ci_gen` (Punkt 2)

**Files:**
- Create: `.github/workflows/action-pins.yml`
- Modify: `tool/ci_gen/common/tools.dart`, `tool/ci_gen.dart`, `CLAUDE.md`

- [x] **Pin-Datei anlegen.** Für jede Action aus `Tools.toolSpecs` (ohne die drei aus Task 2: `peter-evans/create-pull-request`, `benc-uk/workflow-dispatch`, `thollander/actions-comment-pull-request`) die exakte Version zur heute generierten SHA ermitteln:

  ```sh
  git ls-remote --tags https://github.com/actions/checkout.git | grep 3d3c42e5aac5ba805825da76410c181273ba90b1
  ```

  Der `vX.Y.Z`-Tag (bei annotierten Tags die `^{}`-Zeile) ist der Kommentar. Zeigt kein exakter Tag auf die SHA (der Floating-Tag ist weiter als jedes Release), nimm den höchsten `vX.Y.Z` desselben Majors und dessen SHA. Das in der Abschlussmeldung erwähnen.

  ```yaml
  # Single source of the action pins used by tool/ci_gen.dart.
  # Dependabot updates this file together with the generated workflows in one pull
  # request. To use a new action in ci_gen, add it here (pinned SHA + "# vX.Y.Z")
  # and register it in Tools.toolSpecs. This workflow never runs.
  name: Action pins

  on:
    workflow_call:

  jobs:
    pins:
      name: Action pins
      if: false
      runs-on: ubuntu-latest
      steps:
        - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
        - uses: actions/cache@55cc8345863c7cc4c66a329aec7e433d2d1c52a9 # v6.x.y
        - uses: actions/cache/restore@55cc8345863c7cc4c66a329aec7e433d2d1c52a9 # v6.x.y
        - uses: actions/cache/save@55cc8345863c7cc4c66a329aec7e433d2d1c52a9 # v6.x.y
        # … alle weiteren Einträge aus Tools.toolSpecs
  ```

- [x] **`Tools` umbauen.**
  - `toolSpecs`-Schlüssel werden Action-Pfade ohne Ref (`'actions/checkout': (t) => actionsCheckout = t`).
  - `setup()` liest `.github/workflows/action-pins.yml` zeilenweise mit `^\s*-?\s*uses:\s*(?<path>[^@\s]+)@(?<sha>[0-9a-f]{40}) # (?<version>\S+)\s*$` (Kommentare sieht `package:yaml` nicht). Jeder Setter bekommt `'<path>@<sha>'`.
  - Fehlt ein Schlüssel aus `toolSpecs` in der Datei, oder steht dort ein Pfad, den `toolSpecs` nicht kennt: `StateError` mit Hinweis auf die Pin-Datei.
  - Neu: `static String annotate(String yaml)` ersetzt jede Zeile `^(\s*(?:- )?uses: )(<path>@<sha>)$` durch `$1$2 # <version>`, wenn `<path>@<sha>` ein bekannter Pin ist. Andere Zeilen (`@main`, `./…`) bleiben unverändert.
  - `_resolve` und der `Github.execLines`-Import entfallen: `ci_gen` braucht kein Netzwerk mehr.
- [x] **`tool/ci_gen.dart` / `_writeToFile`:** `yq`-stdout nicht mehr direkt in die Datei pipen. Erst als String sammeln (`utf8.decodeStream`), dann `Tools.annotate(...)`, dann schreiben. Exit-Code-Behandlung bleibt.
- [x] `dart run build_runner build`, dann `dart run tool/ci_gen.dart`. Erwarteter Diff: nur angehängte `# vX.Y.Z`-Kommentare, plus SHA-Änderungen dort, wo laut Bootstrap kein exakter Tag existierte. Alles andere ist ein Fehler.
- [x] `mcp__dart__analyze_files` für `tool/`.
- [x] `CLAUDE.md`, Abschnitt *Generated files*: Pins stehen in `.github/workflows/action-pins.yml` (handgeschrieben, wird von Dependabot gepflegt). Neue Actions dort und in `Tools.toolSpecs` eintragen.
- [x] Commit.

---

### Task 2: `update-actions` entfernen (Punkt 3)

**Files:**
- Delete: `.github/workflows/dart_test_tools_update_actions.yml` (Caller), `.github/workflows/update-actions.yml` (generiert), `tool/ci_gen/update_actions/` (ganzer Ordner), `tool/ci_update_actions.dart`, `.github/actions/create-validated-pr/`, `tool/ci_gen/common/actions/create_validated_pr_action_builder.dart`
- Modify: `tool/ci_gen.dart` (Einträge `UpdateActionsWorkflow`, `CreateValidatedPrActionBuilder` raus), `tool/ci_gen/common/tools.dart` und `action-pins.yml` (die drei nur dort genutzten Actions raus)

`create-validated-pr` und die drei Actions werden nur von `update-actions` genutzt (geprüft per `grep`). Weder README noch CHANGELOG erwähnen den Workflow oder die Action. Entscheidung: alles entfernen, nicht nur den Caller.

- [x] Dateien löschen, Registrierungen entfernen, Analyse, regenerieren. Es dürfen keine weiteren Dateien unter `.github/` verschwinden.
- [x] Repo-Secret `ACTIONS_UPDATE_PAT` wird nicht mehr gebraucht. In der Abschlussmeldung dem User sagen, dass er es löschen kann. **Nicht selbst löschen.**
- [x] Commit.

> **Abweichung:** `benc-uk/workflow-dispatch` bleibt in `Tools` und `action-pins.yml`, weil `release/steps/trigger_deploy_builder.dart` die Action im `release`-Workflow nutzt. Entfernt wurden nur `peter-evans/create-pull-request` und `thollander/actions-comment-pull-request`.

---

### Task 3: Handgeschriebene Workflows pinnen (Punkt 4)

**Files:** `.github/workflows/dart_test_tools_ci.yml`, `sbx-kits.yml`, `sbx-kits-validate.yml`, `flatpak-flutter-extension.yaml`

Ist-Stand:

| Datei | Zustand |
|---|---|
| `dart_test_tools_ci.yml` | `actions/checkout`, `actions/setup-node`: SHA **ohne** Kommentar |
| `sbx-kits.yml`, `sbx-kits-validate.yml` | SHA + `# vX.Y.Z` vorhanden. Prüfen, ob die SHA zum Tag passt |
| `flatpak-flutter-extension.yaml` | **ungepinnt:** `actions/checkout@v7.0.1`, `flatpak/flatpak-github-actions/flatpak-builder@v6`, `actions/upload-artifact@v7`, `actions/download-artifact@v8`, `softprops/action-gh-release@v3` |
| `dart_test_tools_cd.yml`, `dart_test_tools_renovate.yml` | nur `Skycoder42/dart_test_tools/…@main` und lokale Refs → bleiben so |

- [x] Für jede Fremd-Action: aktuelle Version beibehalten (kein Update in diesem Task). Floating-Tags auf den höchsten exakten `vX.Y.Z` innerhalb desselben Majors auflösen und als `@<sha> # vX.Y.Z` schreiben. Bei gleicher Action dieselbe Version wie in `action-pins.yml` verwenden, damit Dependabot alles gemeinsam hebt.
- [x] Prüfen, dass jede SHA zum Kommentar passt (`git ls-remote --tags <repo> | grep <sha>`).
- [x] Prüfen, dass keine Fremd-Action ohne SHA oder ohne Kommentar übrig ist: `grep -rnE 'uses: [^.][^ ]*@' .github | grep -vE '@[0-9a-f]{40} # v?[0-9]+\.[0-9]+\.[0-9]+$' | grep -v 'Skycoder42/dart_test_tools/'` → leere Ausgabe.

  > **Abweichung:** `flatpak-builder` (`# v6.8`) und `setup-msstore-cli` (`# v1.4`) haben upstream nur zweistellige Tags. Das Prüf-Regex erlaubt daher `vX.Y(.Z)?`: `'@[0-9a-f]{40} # v?[0-9]+\.[0-9]+(\.[0-9]+)?$'`.
- [ ] Commit.

---

### Task 4: Dependabot-Config und Konsistenz-Check in diesem Repo (Punkt 1)

**Files:** `.github/dependabot.yml`, `.github/workflows/dart_test_tools_ci.yml`

- [x] `.github/dependabot.yml` ersetzen:

  ```yaml
  version: 2
  updates:
    - package-ecosystem: github-actions
      directory: /
      schedule:
        interval: weekly
      cooldown:
        default-days: 3
      groups:
        github-actions:
          update-types:
            - minor
            - patch
  ```

  Majors passen in keine Gruppe und bekommen deshalb je Action einen eigenen PR. `directory: /` umfasst `.github/workflows/*` (inkl. `action-pins.yml`). Composite Actions dieses Repos enthalten nach Task 2 keine Fremd-Actions.

- [x] Neuer Job `generated` in `dart_test_tools_ci.yml` (handgeschrieben): Checkout, `dart-lang/setup-dart`, `dart pub get`, `dart run build_runner build`, `dart run tool/ci_gen.dart`, `git diff --exit-code`. `yq` ist auf `ubuntu-latest` vorinstalliert. Bei einem Diff die Datei-Liste als `::error::` ausgeben. Den Job unter `needs` des `renovate`-Finish-Jobs eintragen.
- [x] Prüfen, dass `paths-ignore` des CI-Workflows `action-pins.yml` und die übrigen Workflow-Dateien nicht ausschließt. Sonst läuft für Dependabot-PRs keine CI.

  > Ignoriert werden nur `flatpak/flutter-extension` und `flatpak-flutter-extension.yaml`. Jede Action in dieser Datei steht auch in `action-pins.yml`. Ein Dependabot-PR fasst also immer auch die Pin-Datei an und löst CI aus.
- [x] Commit.

---

### Task 5: Finish-Job für Dependabot-Automerge (Punkt 5)

**Files:** `tool/ci_gen/renovate_finish/**`, regeneriert `.github/workflows/renovate-finish.yml`

Erster Wurf nach der Arbeitsannahme (Review Focus 1): kein Freigabe-Gate, kein zusätzliches Token, Merge mit `GITHUB_TOKEN`. Gruppierte Minor/Patch-PRs und einzelne Major-PRs werden gleich behandelt: Bei grüner CI wird gemerged. Ein Update-Typ-Check (`dependabot/fetch-metadata`) ist nicht nötig.

- [x] Job-Bedingung erweitern (der Same-Repo-Check bleibt für beide Fälle):

  ```
  github.event_name == 'pull_request'
  && github.event.pull_request.head.repo.full_name == github.repository
  && (
    (github.event.pull_request.user.login == 'github-actions[bot]' && startsWith(github.head_ref, 'renovate/'))
    || (github.event.pull_request.user.login == 'dependabot[bot]' && startsWith(github.head_ref, 'dependabot/github_actions/'))
  )
  ```

- [x] Merge-Bedingung unverändert (`steps.check.outputs.succeeded == 'true'`), gilt für Renovate- und Dependabot-PRs.
- [x] Rote CI oder fehlgeschlagener Merge: unverändert Kommentar mit Mention, auch für Dependabot-PRs.
- [x] Dispatch nach dem Merge: unverändert. Ein Merge per `GITHUB_TOKEN` löst keinen `push`-Lauf aus. Der Dispatch prüft den Default-Branch mit den neuen Actions, und ein Release entsteht nicht, weil sich die Version nicht ändert.
- [x] Im CI-Workflow dieses Repos prüfen, dass der `renovate`-Job (Aufruf von `renovate-finish.yml`) für Dependabot-PRs nicht durch eine eigene Bedingung ausgeschlossen wird und die nötigen `permissions` explizit setzt (Review Focus 2).
- [x] Input-Beschreibungen im Builder anpassen (der Workflow heißt weiter `renovate-finish.yml`, eine Umbenennung würde Konsumenten brechen). Regenerieren, Analyse.

  > Der Job-Name `Finish Renovate PR` bleibt, weil Konsumenten ihn als Required Status Check eingetragen haben können. Im CI dieses Repos: Der `renovate`-Job hat nur `!cancelled()` als Bedingung und setzt `contents`, `pull-requests` und `actions` explizit auf `write`. Das braucht ein Dependabot-Lauf, weil sein `GITHUB_TOKEN` sonst nur lesen darf. Secrets braucht keiner der Jobs, die laufen.
- [x] Commit.

---

### Task 6: Dokumentation (Punkt 6)

**Files:** `README.md`, `security_review.md`

- [x] README, Abschnitt *Dependency updates with Renovate*: Absatz zu GitHub Actions ergänzen. Sie werden von Dependabot aktualisiert, nicht von Renovate, weil `GITHUB_TOKEN` keine Workflow-Dateien pushen darf.
- [x] README *Setting up a repository*, Schritt 5 ersetzen. `dependabot.yml` ohne `pub`, mit dem `github-actions`-Block aus Task 4. Für Repos mit eigenen Composite Actions zusätzlich `directories: ["/", "/.github/actions/*"]`, mit dem Hinweis, dass jedes Verzeichnis eigene PRs bekommt. Alle Fremd-Actions als `@<sha> # vX.Y.Z` pinnen (Dependabot erkennt die Version am Kommentar). `Skycoder42/dart_test_tools/…@main` bleibt `@main`. Verweis auf den neuen Skill.
- [x] README *Day-to-day*: Dependabot-PRs (minor/patch gruppiert, Majors je Action einzeln) werden bei grüner CI vom Finish-Job gemerged. Cooldown 3 Tage. Hinweis, dass Dependabot-PRs (anders als Renovate-PRs) kein „Approve workflows to run“ brauchen und ohne Freigabe gemerged werden.
- [x] README *Customising*: Den Manager `github-actions` nicht in Renovates `enabledManagers` aufnehmen (Push wird abgelehnt).
- [x] README *AI agent skills*: Zeile für `dart-test-tools-renovate-setup`.
- [x] `security_review.md`: neuer Abschnitt zum Dependabot-Automerge.
  - Zweiter akzeptierter Autor `dependabot[bot]`. Ein Fork kann keinen PR mit diesem Autor im Upstream erzeugen, und der Head-Repo-Check bleibt.
  - Restrisiko: Ein kompromittiertes Release einer Action (auch ein Major) wird nach 3 Tagen bei grüner CI gemerged. Das geschieht ohne jede Freigabe durch den Owner, bewusst akzeptiert für den ersten Wurf.
  - Der Wegfall von `ACTIONS_UPDATE_PAT` reduziert die Angriffsfläche.
  > Zusätzlich angepasst: README Schritt 4 (Finish-Job greift auch für Dependabot-PRs), `security_review.md` Finding 4 (handgeschriebene Workflows jetzt gepinnt), Work-Log-Eintrag und Quellenlink.
- [x] Commit.

---

### Task 7: Skill `dart-test-tools-renovate-setup` (Punkt 7)

**Files:** `skills/dart-test-tools-renovate-setup/SKILL.md`, `skills/dart-test-tools-renovate-setup/scripts/pin-action.sh`, `skills/dart-test-tools-renovate-setup/assets/*` (Vorlagen)

- [x] Mit `dart run skills@ create` anlegen (Präfix `dart-test-tools-` ist Pflicht). Frontmatter analog zu `dart-test-tools-renovate-fix` (`user-invocable: true`, eng gefasste `allowed-tools`).
- [x] `scripts/pin-action.sh <owner/repo[/path]>@<ref>` gibt `<owner/repo[/path]>@<sha> # vX.Y.Z` aus. Ein Floating-Ref (`v7`) wird auf den höchsten exakten Tag desselben Majors aufgelöst, ein exakter Tag auf seine (peeled) SHA. Ein SHA mit Kommentar wird nur geprüft. Basis ist nur `git ls-remote`, damit es ohne `gh`-Login funktioniert. `Skycoder42/dart_test_tools/…` und `./…` werden übersprungen. Diese Logik ist dieselbe wie im Bootstrap von Task 1 und in Task 3.
- [x] `assets/` enthält die Vorlagen aus der README: Renovate-Caller-Workflow, `renovate.json` (library/application), Finish-Job-Snippet, `dependabot.yml`. Der Skill wird ohne README installiert, braucht sie also lokal. In der README und in der SKILL.md vermerken, dass beide synchron zu halten sind.
- [x] `SKILL.md`, Ablauf:
  1. Voraussetzungen prüfen (Repo-Root, `pubspec.yaml`, `gh auth status`).
  2. Preset vorschlagen: eingecheckte `pubspec.lock` → `application`, sonst `library`. Den User bestätigen lassen.
  3. Repo-Einstellung *Allow GitHub Actions to create and approve pull requests* per `gh api repos/{owner}/{repo}/actions/permissions/workflow` lesen. Ändern nur nach ausdrücklicher Zustimmung.
  4. `renovate.json` anlegen oder ergänzen (bestehende `extends`/`packageRules` erhalten).
  5. Renovate-Caller-Workflow anlegen, alten `auto-update.yml`-Caller entfernen.
  6. Finish-Job in den CI-Workflow einbauen (`needs` = alle Jobs, `workflow_dispatch`-Trigger sicherstellen).
  7. `dependabot.yml`: `pub` entfernen, `github-actions`-Block setzen, andere Ökosysteme behalten. `.github/actions/*` nur, wenn dort Fremd-Actions stehen.
  8. Alle Fremd-Actions in `.github/workflows/**` und `.github/actions/**` mit `pin-action.sh` pinnen.
  9. Ruleset-Empfehlung (README Schritt 6) nur erklären, nicht anlegen.
  10. Zusammenfassung: geänderte Dateien, offene manuelle Schritte. Kein Commit und kein Push ohne Auftrag.
- [x] Skill einmal gegen ein Test-Repo (z. B. `Skycoder42/renovate-test`) durchspielen.
  > **Abweichungen:** `skills/` ist für Bash in der Sandbox schreibgeschützt. Deshalb wurde der Skill nicht per `dart run skills@ create` angelegt, sondern von Hand nach dessen Vorlage (in `$TMPDIR` erzeugt), wie `dart-test-tools-renovate-fix`. `Skycoder42/renovate-test` existiert nicht. Durchgespielt wurde gegen eine lokale Kopie von `riverpod_injected` (dort war Renovate schon eingerichtet; nur `dependabot.yaml` hätte sich geändert). Dabei gefunden und im Skill behoben: Workflow- und Dependabot-Dateien können auf `.yaml` enden, und ein bestehender Renovate-Caller unter anderem Namen darf nicht dupliziert werden.
  > **Nachträglich auf Wunsch des Users geändert:** kein `gh` im Skill (die Repo-Einstellung prüft der User und meldet sie zurück). Das Preset wird aus der Art des Repos abgeleitet (veröffentlicht → `library`, `publish_to: none`-App/CLI → `application`), mit Begründung vorgeschlagen und vom User entschieden. Danach wird der Umgang mit der Lockfile geprüft und passend korrigiert. Mehrere CI-Workflows werden nach Bestätigung zu einem zusammengeführt. Neuer letzter Schritt: ein Subagent schlägt weitere Renovate-Manager vor, inklusive Migration der übrigen Dependabot-Ökosysteme.
- [x] Commit.

---

### Task 8: Changelog, Version, Abschluss

- [ ] `dart run bin/cider.dart log added '…'` (Dependabot-Automerge im Finish-Job, Skill `dart-test-tools-renovate-setup`).
- [ ] `dart run bin/cider.dart log changed '…'` (Action-Pins mit Versionskommentar).
- [ ] `dart run bin/cider.dart log removed '…'` (`update-actions.yml`, `create-validated-pr`).
- [ ] `dart run bin/cider.dart bump minor`.
- [ ] Final: `build_runner`, `ci_gen` ohne Diff, Analyse über `lib/`, `bin/`, `tool/`, `test/` sauber, die `grep`-Prüfung aus Task 3 leer.
- [ ] Commit.

---

## Entscheidungen

- **Pin-Quelle:** neue, handgeschriebene Datei `.github/workflows/action-pins.yml` (Task 1).
- **Umfang der Entfernung:** alles, also Caller, wiederverwendbarer `update-actions.yml`, `tool/ci_update_actions.dart`, `tool/ci_gen/update_actions/` und `create-validated-pr` (Task 2).
- **Versionssprung:** `minor` (Task 8).
- **Kein Spike vorab, iteratives Vorgehen:** Der erste Wurf baut auf der Arbeitsannahme aus Review Focus 1. Dependabot-PRs starten die normale CI ohne Freigabe und werden am Ende vom Finish-Job mit `GITHUB_TOKEN` gemerged. Kein Freigabe-Gate, kein zusätzliches Token.

## Nach der Umsetzung (nächste Iteration, nicht Teil dieses Plans)

Nach dem ersten echten Dependabot-Lauf im Repo beobachten und auf dieser Basis entscheiden:

- Startet die CI der Dependabot-PRs ohne „Approve workflows to run“? Läuft der Finish-Job mit Schreibrechten?
- Geht `gh pr merge` mit `GITHUB_TOKEN` durch, oder kommt `refusing to allow a GitHub App to create or update workflow …`? Wenn es abgelehnt wird, wären mögliche Wege ein optionales Merge-Token (als Dependabot-Secret, nur im Merge-Schritt) oder kein Automerge für Dependabot-PRs.
- Kommen Majors als eigene PRs, und enthält der gruppierte PR nur Minor/Patch?
- Ersetzt Dependabot SHA und Kommentar gemeinsam, und bleibt der Konsistenz-Check (`generated`-Job) grün?
- Soll es eine Freigabe für Dependabot-PRs geben, z. B. ein Environment mit Required Reviewer am Finish-Job?
