---
name: dart-test-tools-renovate-setup
description: >-
  Use when the user wants to set up (or migrate to) the dependency updates of
  dart_test_tools in a dart or flutter repository: Renovate for pub dependencies,
  Dependabot for GitHub Actions. Picks the Renovate preset from what the repository is,
  fixes the lockfile handling to match, adds the Renovate caller workflow and
  renovate.json, merges the CI workflows and wires the finish job into them, rewrites
  dependabot.yml, pins every third-party action to a commit SHA with its version as a
  comment, and suggests further Renovate managers. Also migrates repositories that used
  the former auto-update.yml.
license: BSD-3-Clause
user-invocable: true
argument-hint: "[library | application]"
allowed-tools:
  - Bash(bash ${CLAUDE_SKILL_DIR}/scripts/pin-action.sh:*)
  - Bash(git rev-parse --show-toplevel)
  - Bash(git ls-files:*)
  - Bash(git check-ignore:*)
  - Bash(git status:*)
  - Bash(git diff:*)
---

# Setting up dependency updates with dart_test_tools

`dart_test_tools` updates the dependencies of a repository in two ways:

- **Renovate** (self-hosted, run weekly by the reusable
  `Skycoder42/dart_test_tools/.github/workflows/renovate.yml`) updates pub dependencies
  and SDK constraints. Its pull request also contains the post-upgrade step: lockfile,
  build_runner output, formatting, changelog entry and release.
- **Dependabot** updates GitHub Actions. Renovate runs with `GITHUB_TOKEN`, and a push
  made with that token may not change files under `.github/workflows/`.

A finish job at the end of the repository's CI workflow merges both kinds of pull
requests when CI is green, and comments with a mention when it is red.

This skill brings a repository into that state. It only changes files in the working
tree. **It never commits, never pushes, and does not use `gh` or the GitHub API:**
repository settings are checked by the user, who reports back.

The templates live in `${CLAUDE_SKILL_DIR}/assets/`. They are copies of the snippets in
the README of dart_test_tools, section *Dependency updates with Renovate*; both have to
be kept in sync.

| Asset | Used in step |
| --- | --- |
| `renovate-library.json`, `renovate-application.json` | 5 |
| `renovate.yml` | 6 |
| `finish-job.yml` | 7 |
| `dependabot.yml` | 8 |

---

## 1. Check the prerequisites

- Work from the repository root (`git rev-parse --show-toplevel`). If the current
  directory is somewhere else, say so and use the root.
- The root must contain exactly one `pubspec.yaml`: a single package or a pub
  workspace. Without one, stop: the post-upgrade step fails for such repositories.
- `git status` should be clean, so that the user can review the changes of this skill
  on their own. On a dirty tree, tell the user and ask whether to continue.

## 2. Choose the preset

If the user passed `library` or `application`, use it and skip to step 3. Otherwise
work out what the repository **is** — not whether it happens to commit a lockfile —
and propose a preset.

Look at the root pubspec and, for a workspace, every member listed under `workspace:`:

- **Published** — no `publish_to: none`. Packages on pub.dev (or another pub server)
  are consumed by others; their constraints must stay wide. → **`library`**
- **Application** — `publish_to: none` and one of:
  - a flutter app: depends on the `flutter` SDK and has platform folders (`android/`,
    `ios/`, `linux/`, `macos/`, `web/`, `windows/`) or a `lib/main.dart`;
  - a command line tool or server: an `executables:` section, or a `bin/` with an entry
    point;
  - nothing else depends on it.
  → **`application`**
- A workspace counts as `library` as soon as one member is published; the unpublished
  members (examples, tools, test apps) do not change that. Only if no member is
  published, it is an `application`.
- Anything else (`publish_to: none` without an entry point, a package only used inside
  a private monorepo, contradicting signals): no clear answer. Say so.

Then **ask the user to decide.** Name your proposal and the evidence for it (which
pubspec, which field, which folder), and what each preset does:

- `library` — all updates in one pull request, raising lower bounds. Majors only up to
  the newest version that resolves. A release (changelog entry and patch bump) only if
  an SDK constraint or the upper bound of a `dependencies` entry changed. Expects
  **no** committed `pubspec.lock`.
- `application` — all minor and patch updates in one pull request plus a full
  `pub upgrade`; majors get one pull request per dependency. Every update is released,
  except one of only `dev_dependencies`.
  Expects a **committed** `pubspec.lock`.

Do not continue before the user picked one.

## 3. Make the lockfile match the preset

Only the root has a `pubspec.lock` (workspace members share it). Check reality:

```sh
git ls-files pubspec.lock     # prints the file if it is committed
git check-ignore -v pubspec.lock   # prints the rule if it is ignored
```

- **`library` with a committed lockfile:** tell the user that the library preset
  expects none, and why (consumers resolve their own versions; a committed lockfile
  would only be updated by accident). Correct it: add `pubspec.lock` to `.gitignore`
  and run `git rm --cached pubspec.lock` (the file stays on disk). Also remove any
  committed `pubspec.lock` of workspace members, if there are some.
- **`application` without a committed lockfile:** tell the user that the application
  preset expects one, and why (the post-upgrade step upgrades and commits it; without
  it builds are not reproducible). Correct it: remove the rule that ignores
  `pubspec.lock` from `.gitignore` (the one `git check-ignore -v` names; if it is a
  wildcard, add `!pubspec.lock` instead), then run `dart pub get` (`flutter pub get`
  for flutter) at the root so the file exists. It shows up as a new file for the user
  to commit.
- Matching already: say so in one line.

## 4. Repository setting (the user checks it)

Renovate opens its pull requests with `GITHUB_TOKEN`, which needs one setting. Ask the
user to open *Settings → Actions → General* of the repository on GitHub and to report
back whether **Allow GitHub Actions to create and approve pull requests** (under
*Workflow permissions*) is ticked.

- Ticked: fine.
- Not ticked: ask them to tick it and save. If the box is greyed out, an organisation
  policy forbids it; it has to be allowed in the organisation's settings first.

Continue with the next steps while waiting for the answer, but list the setting as open
in the summary until the user confirmed it.

## 5. `renovate.json`

Renovate reads the first of these that exists: `renovate.json`, `renovate.json5`,
`.github/renovate.json`, `.github/renovate.json5`, `.renovaterc`, `.renovaterc.json`,
`.renovaterc.json5`.

- **None exists:** copy the asset of the chosen preset to `renovate.json`.
- **One exists:** edit it in place. Add
  `github>Skycoder42/dart_test_tools//renovate/<preset>` to `extends`, and remove any
  other preset of dart_test_tools from it. Keep everything else, in particular other
  `extends` entries and `packageRules`.

Then point out (do not silently delete) settings that conflict with the preset:
`automerge` (the finish job merges), `schedule` (the caller's cron decides), `reviewers`
(the workflow sets them), `postUpgradeTasks` (refused by the workflow), and
`github-actions` in `enabledManagers` (Renovate's push would be refused; Dependabot
does this). Suggest removing them and let the user decide.

## 6. Renovate caller workflow

- Look for an existing caller first, under any file name (`.yml` or `.yaml`):
  `grep -rln 'dart_test_tools/.github/workflows/renovate.yml' .github/workflows`. If
  there is one, compare it with `assets/renovate.yml` and only fix what differs. Never
  add a second caller.
- Otherwise copy `assets/renovate.yml` to `.github/workflows/renovate.yml`. If that file
  already exists and calls something else, ask before replacing it.
- Look for callers of the former workflow:
  `grep -rln 'dart_test_tools/.github/workflows/auto-update.yml' .github/workflows`.
  Remove the job that calls it; delete the file if that job was its only job.
- The `issues: edited` trigger runs Renovate when a checkbox in the Dependency Dashboard
  is ticked. Keep it.

## 7. One CI workflow with the finish job

The finish job only sees the results of the jobs in **its own** workflow (`needs`). If
the checks of a pull request are spread over several workflows, it would merge as soon
as its own workflow is green, ignoring the others. So all CI has to live in one
workflow.

### Find the CI workflows

A CI workflow is one that runs checks for pull requests: it has an `on.pull_request`
(or `push`) trigger and jobs that build, analyse or test — typically a job calling
`Skycoder42/dart_test_tools/.github/workflows/dart.yml@…` or `flutter.yml@…`. **Not**
CI, and never merged:

- the Renovate caller (step 6);
- publishing and deployment workflows started by `workflow_dispatch` or `release` /
  tags only — e.g. the workflows named in a `publishWorkflow` input of `release.yml`;
- workflows only on `schedule`, `issues` or other non-PR events.

If the repository generates its workflows (for example a `tool/ci_gen` directory, or a
header comment saying the file is generated), do not edit the generated files. Tell the
user which source to change instead, and skip the rest of this step.

### Several CI workflows: merge them

List the CI workflows with their jobs and tell the user that they have to be merged
into one for the finish job to work, and what that changes:

- the status check names change from `<old workflow> / <job>` to
  `<new workflow> / <job>`, so required checks in rulesets or branch protection have to
  be updated;
- badges and links pointing at the old workflow files break.

Propose which file to keep (the one with most jobs, or the one named `ci`) and ask the
user to confirm. Only after a yes, merge them automatically:

- **Triggers:** the union of all `on:` entries. Where two workflows filter the same
  event differently (`branches`, `paths`, `paths-ignore`, `types`), take the widest
  filter and tell the user; ask if that would make a heavy job run much more often.
- **Jobs:** move every job over. On a clash of job IDs, prefix the moved ones with the
  old workflow's name (`lint` → `docs_lint`) and update every `needs:` and every
  `needs.<id>.outputs` expression that refers to them.
- **Workflow-level `env`, `permissions`, `defaults`, `concurrency`:** identical values
  stay at the top. Differing values move into the jobs that came from that workflow.
  A workflow-level `permissions` that would grant more to other jobs than they had
  before must move into the jobs as well.
- **`name:`** keep the one of the kept file.
- Delete the merged files. Search the repository for references to their file names
  (`workflow_run` triggers, `dispatchWorkflow` / `publishWorkflow` inputs, `gh workflow
  run`, README badges) and update them.

If the user declines, do **not** add the finish job. Explain that it would merge pull
requests while the other workflows are still red, and list the merge as open in the
summary.

### Add the finish job

In the (now single) CI workflow:

- Add the job from `assets/finish-job.yml` as the last job. `needs` lists **every other
  job** of the workflow, so that the pull request is only merged when all of them
  succeeded or were skipped.
- Make sure `on:` has a `workflow_dispatch:` trigger. A merge made with `GITHUB_TOKEN`
  triggers no `push` run, so the finish job dispatches the workflow on the default
  branch instead; without the trigger nothing would be released.
- If a job that calls `renovate-finish.yml` exists already, only check `needs`, `if`,
  `permissions` and `with` against the asset and fix what differs.
- Check `on.pull_request.paths-ignore` (and `paths`): Dependabot pull requests only
  change files under `.github/`. If those are ignored, CI never runs for them and they
  are never merged. Tell the user.

## 8. `dependabot.yml`

Edit `.github/dependabot.yml`, or `.github/dependabot.yaml` if the repository uses that
name. Only if neither exists, create `.github/dependabot.yml` from
`assets/dependabot.yml`.

- Remove every `package-ecosystem: pub` entry. Renovate does that now; security alerts
  stay with Dependabot in the repository settings.
- Replace an existing `github-actions` entry with the one from the asset, or add it.
- Keep entries of all other ecosystems (`npm`, `docker`, …) for now. Step 11 looks at
  moving them to Renovate.
- `directory: /` covers `.github/workflows/`. Check the repository's own composite
  actions: `grep -rn 'uses:' .github/actions`. Only if one of them uses a third-party
  action, replace `directory: /` with `directories: ["/", "/.github/actions/*"]`, and
  tell the user that Dependabot then opens separate pull requests for every directory.

## 9. Pin every third-party action

Dependabot reads the version of a pinned action from its comment and updates SHA and
comment together. So every third-party action must be written as
`<action>@<40-char sha> # <exact version>`.

List all `uses:` lines:

```sh
grep -rnE '^\s*-?\s*uses:' .github/workflows .github/actions 2>/dev/null
```

Pass every distinct reference to the script in **one** call; quote references that
already carry a comment as a single argument:

```sh
bash ${CLAUDE_SKILL_DIR}/scripts/pin-action.sh \
  actions/checkout@v7 \
  'actions/setup-node@949feb2413d6458794dcd2491c4babbbce0c15c1 # v7.1.0' \
  ...
```

It only uses `git ls-remote` against github.com. It prints one
`<action>@<sha> # <version>` line per resolved reference on stdout:

- floating tags (`v7`) become the highest exact tag of that major (`v7.0.1`);
- exact tags are resolved to their commit;
- a SHA with a comment is verified, a bare SHA gets the most specific tag pointing to it;
- `Skycoder42/dart_test_tools/…@main`, local `./…` actions and `docker://` images are
  printed unchanged. **Leave `@main` on dart_test_tools' own workflows and actions.**

Replace each `uses:` value with the script's line. Then handle what it reports on
stderr:

- **A failed reference** (a branch like `@main` of a third-party action, a SHA no tag
  points to, a comment that does not match its SHA) prints nothing on stdout. Ask the
  user which version to use; do not guess.
- **A warning that the floating tag points to another commit than the pinned version**
  means the action's maintainers moved the floating tag past their last release. Pinning
  changes the code that runs. Tell the user which actions are affected.

Finally, verify nothing is left over; this must print nothing:

```sh
grep -rnE 'uses: [^.][^ ]*@' .github \
  | grep -vE '@[0-9a-f]{40} # v?[0-9]+\.[0-9]+(\.[0-9]+)?$' \
  | grep -v 'Skycoder42/dart_test_tools/'
```

## 10. Recommend a ruleset (explain only)

Explain, but do not create: a ruleset on the default branch that requires pull requests
and the CI status checks, but **no approving reviews**. A required review blocks the
finish job's merge unless the user approves every update pull request themselves.
Release tags are best protected with a tag ruleset, publishing workflows with an
environment approval.

## 11. Suggest further Renovate managers (subagent)

Start **one** subagent (Agent tool, a general-purpose or exploring agent) that looks
for dependencies the setup does not cover yet. It only reads and reports; it changes
nothing. Give it the repository root and this brief, filled in with the chosen preset
and the `renovate.json` you wrote:

> Analyse the repository at `<root>` for dependencies that are pinned or declared
> somewhere but not updated automatically. It uses self-hosted Renovate with the
> `<preset>` preset of dart_test_tools, whose config only enables the `pub` manager
> (`enabledManagers: ["pub"]`), plus Dependabot for GitHub Actions only. Current
> `renovate.json`: `<content>`.
>
> Look for:
> 1. Every entry of `.github/dependabot.yml` / `.github/dependabot.yaml` **except**
>    `github-actions` and `pub` (e.g. `npm`, `docker`, `gradle`, `bundler`, `pip`,
>    `gitsubmodule`). Each of them should move to Renovate.
> 2. Files that a built-in Renovate manager understands but that are not enabled:
>    e.g. `package.json` (npm), `Dockerfile` / compose files (dockerfile,
>    docker-compose), Gradle files of flutter apps (`android/**/*.gradle(.kts)`,
>    `gradle-wrapper.properties`), `Podfile` (cocoapods), `.tool-versions`, `.nvmrc`,
>    `.python-version`, `requirements*.txt`, `Gemfile`, git submodules, Flatpak or
>    snap manifests.
> 3. Versions that no manager understands but a custom regex manager could track:
>    tool versions in scripts, `ARG`/`ENV` versions, download URLs with a version,
>    SDK versions in config files.
>
> Ignore `pub` dependencies, Dart and Flutter SDK constraints and GitHub Actions; they
> are covered. Ignore generated files and anything under `build/`, `.dart_tool/`,
> `node_modules/`.
>
> For every candidate report: the file(s), the Renovate manager (built-in name, or
> `custom.regex` with a draft `customManagers` entry including `managerFilePatterns`,
> `matchStrings`, `datasourceTemplate` and `depNameTemplate`), whether it replaces a
> Dependabot entry, and how important it is (security relevance, how stale it is now).
> Facts to respect in the suggestions:
> - Other managers must be added to `enabledManagers` **together with `pub`**, e.g.
>   `["pub", "npm"]`. Never suggest `github-actions` there: Renovate's push would be
>   refused.
> - Their updates land in the same `renovate/all` pull request. The post-upgrade step
>   ignores them by default: no changelog entry, no release, no `build_runner`.
> - If a release should follow such an update, suggest a `renovate.bump_rules` entry in
>   the root `pubspec.yaml` (`manager` = the name Renovate reports, i.e. `regex` not
>   `custom.regex`; `name` = the exact `depName`; `bump`; a one-line Mustache `message`
>   such as `"Updated foo to {{newVersion}}"`).
> - If files must be regenerated after such an update, suggest listing the manager in
>   `renovate.pre_build_extra_managers` together with a `renovate.pre_build_command`.
>
> Return a list of candidates, most important first, and say explicitly if there are
> none.

Present the subagent's candidates to the user as a short list with a recommendation for
each. Apply only the ones the user picks:

- add the managers to `enabledManagers` (with `pub`) and the `customManagers` entries
  to the Renovate config file from step 5;
- add `bump_rules` / `pre_build_extra_managers` to the root `pubspec.yaml` where agreed;
- remove the Dependabot entries of migrated ecosystems from the file of step 8.

## 12. Summary

Tell the user:

- Every file created, changed or deleted, with a short reason.
- The preset and why, and what was corrected about the lockfile.
- Whether CI workflows were merged, and which status check names changed.
- Everything that needs their decision or a manual step: the repository setting of
  step 4 until confirmed, required status checks to update, conflicting Renovate
  settings, actions that could not be pinned or whose behaviour changes, suggestions
  from step 11 they did not decide on yet, a stale Dependency Dashboard issue from an
  earlier Renovate setup (Renovate opens a new one; the old one has to be closed by
  hand), secrets of the former `auto-update.yml` that are no longer needed.
- How it goes from here: Renovate runs on Monday (or by hand via *Run workflow*) and its
  pull requests need *Approve workflows to run*. Dependabot pull requests start CI
  right away and are merged when it is green.

Do not commit or push. The user reviews the diff (`git diff`) and commits.
