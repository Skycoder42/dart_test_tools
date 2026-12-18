A sample command-line application with an entrypoint in `bin/`, library code
in `lib/`, and example unit test in `test/`.

## AI agent skills

This package bundles [agent skills](https://dart.dev/blog/skills-cli-1-0-bundle-and-distribute-ai-agent-skills-for-your-packages)
under `skills/`. Projects that depend on `dart_test_tools` can install them into
their agent with:

```sh
dart run skills@ get dart_test_tools
```

| Skill | Purpose |
| --- | --- |
| `dart-test-tools-renovate-setup` | Set up Renovate and Dependabot in a repository: picks the preset, fixes the lockfile handling, adds the callers and `renovate.json`, merges the CI workflows and adds the finish job, rewrites `dependabot.yml`, pins the actions and suggests further Renovate managers. |
| `dart-test-tools-renovate-fix` | Check out a red Renovate pull request, re-run its post-upgrade step locally, validate the package the way CI does and help fix it. |
| `dart-test-tools-native-update` | Regenerate the native platform projects of a flutter app from the current Flutter templates, keep the template updates and restore the project's own identifiers and customisations. |
| `dart-test-tools-cli-help` | Answer questions about the command line tools in `bin/` by running them with `--help`. |

To add a new skill, scaffold it with `dart run skills@ create` — the directory
name must be prefixed with `dart-test-tools-`.

## Dependency updates with Renovate

Dependencies and SDK constraints are updated by self-hosted Renovate, run weekly by the
reusable `renovate.yml` workflow with the job's own `GITHUB_TOKEN`. All updates of a
week land in one pull request by `github-actions[bot]`. Its single commit also contains
the resolved lockfile, analyzer plugin pins, build_runner output, formatting,
`dart fix` and a changelog entry with a patch release. Your CI checks the pull request,
and a finish job at its end merges it when CI is green.

GitHub Actions are not updated by Renovate but by Dependabot. A push made with
`GITHUB_TOKEN` may not change files under `.github/workflows/`, so Renovate cannot
commit action updates. Dependabot opens its own pull requests for them, and the same
finish job merges those when CI is green.

### Setting up a repository

<!-- The snippets of this section are also shipped as templates in
skills/dart-test-tools-renovate-setup/assets/. Keep both in sync. -->

The repository must have exactly one `pubspec.yaml` at its root: a single package, or a
pub workspace. Everything the post-upgrade step does happens in this root. Packages that
are not part of it (e.g. a standalone package in `tool/`) are ignored, and the step
fails for repositories without a root pubspec.

These steps also migrate a repository that used the former `auto-update.yml` workflow.

1. In the repository settings, enable *Actions → General → Allow GitHub Actions to
   create and approve pull requests*.
2. Replace the caller of `auto-update.yml` (if any) with
   `.github/workflows/renovate.yml`:

   ```yaml
   name: Automatic dependency updates

   on:
     workflow_dispatch:
     schedule:
       - cron: "15 3 * * 1"
     issues:
       types:
         - edited

   jobs:
     renovate:
       name: Renovate
       uses: Skycoder42/dart_test_tools/.github/workflows/renovate.yml@main
       permissions:
         contents: write
         pull-requests: write
         issues: write
         statuses: write
   ```

   The `issues` trigger runs Renovate as soon as you tick a checkbox in the Dependency
   Dashboard issue. Input: `flutterSdkChannel` (default `stable`). Non-breaking updates
   are held back at the newest version that resolves together with all other
   dependencies; with the library preset also together with the dependencies the Flutter
   SDK pins (see [Flutter compatibility](#flutter-compatibility)). With the library
   preset this applies to breaking updates as well; with the application preset they
   are never held back. The held back updates are listed at the bottom of the
   Dependency Dashboard.
3. Add a `renovate.json` with one of the two presets:

   ```json
   {
     "$schema": "https://docs.renovatebot.com/renovate-schema.json",
     "extends": ["github>Skycoder42/dart_test_tools//renovate/library"]
   }
   ```

   - `library` — for packages without a committed `pubspec.lock`. All updates in one
     pull request, raising the lower bounds. Majors (and minors of `0.x` dependencies)
     are only offered up to the newest version that resolves, so they need no approval
     and go into the same pull request. `analyzer` is the exception: its constraint is
     widened instead of bumped (`^13.3.0` becomes `>=13.3.0 <15.0.0`), so older
     analyzer versions stay allowed. Once a raised lower bound makes such a range
     equal to a caret constraint again (`>=14.0.0 <15.0.0`), it is collapsed back
     to `^14.0.0`. A package is only released (changelog entry and
     patch bump) if an SDK constraint was raised or an entry under `dependencies`
     changed its upper bound or dropped a major version with its lower bound
     (`>=4.0.0 <6.0.0` becomes `>=5.0.0 <6.0.0`); otherwise its version and changelog
     stay untouched.
   - `application` — for repositories with a committed `pubspec.lock`. All minor and
     patch updates in one pull request, plus a full `pub upgrade`. Majors (and minors of
     `0.x` dependencies) get one pull request per dependency, without approval. Every
     update is released, unless it only updates `dev_dependencies`.

   Pub workspaces are supported; Renovate finds every member on its own.
4. Add the finish job as the last job of your CI workflow, and make sure the workflow
   has a `workflow_dispatch` trigger:

   ```yaml
   on:
     workflow_dispatch:
     # ...

   jobs:
     # ...
     renovate:
       name: Renovate
       needs:
         - ci # every job of the workflow
       if: ${{ !cancelled() }}
       uses: Skycoder42/dart_test_tools/.github/workflows/renovate-finish.yml@main
       permissions:
         contents: write
         pull-requests: write
         actions: write
         checks: read
         statuses: read
       with:
         needs: ${{ toJSON(needs) }}
   ```

   The job only acts on pull requests opened by Renovate, and on GitHub Actions updates
   opened by Dependabot. On green CI it also checks the merge status of the pull
   request: all other checks of the head commit (commit statuses like
   `renovate/stability-days`, other workflows or apps) must succeed, and the pull
   request must not be a draft, have conflicts, be behind its base or have requested
   changes. Checks that are still pending block the merge, a pending review request is
   ignored. Only then it merges the pull request (`mergeMethod`, default `squash`), but
   only the commit whose CI run was approved. Then it dispatches the CI workflow on the
   default branch: a merge made with `GITHUB_TOKEN` triggers no `push` run, so without
   the dispatch nothing would be released. Set `dispatchWorkflow` to dispatch a
   different workflow. On red CI, when the pull request is not ready to be merged, or
   when the merge fails, it comments on the pull request, mentions the repository owner
   and lists the reasons.
5. Replace `.github/dependabot.yml`, so that Dependabot only updates GitHub Actions
   (`pub` is Renovate's job; security alerts stay with Dependabot in the repository
   settings):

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

   `directory: /` covers `.github/workflows/`. If the repository has composite actions
   of its own that use other actions, use `directories: ["/", "/.github/actions/*"]`
   instead; Dependabot then opens separate pull requests for every directory.

   Pin every third-party action to a commit SHA with its exact version as a comment,
   e.g. `actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1`. Dependabot
   reads the version from the comment and updates SHA and comment together. The
   reusable workflows of this repository stay at `Skycoder42/dart_test_tools/…@main`.
   The `dart-test-tools-renovate-setup` skill does all of these steps for you.
6. Recommended: a ruleset on the default branch that requires pull requests and your
   status checks, but **no approving reviews**. A required review blocks the finish job's
   merge unless you also approve the pull request itself. Protect release tags with a
   tag ruleset and publishing workflows with an environment approval.

A Dependency Dashboard issue left over from an earlier Renovate setup under another
identity (an app, a token) is not reused — Renovate opens a new one. Close the old one by
hand.

### Day-to-day

1. Renovate opens the pull request and requests your review, so you get a notification.
2. Look at the diff, then *Approve workflows to run* — every push to a Renovate branch
   needs this approval before CI runs, also from the GitHub mobile app.
3. Green CI: the pull request is merged and released automatically. Red CI: you get a
   comment with a mention. The `dart-test-tools-renovate-fix` skill reproduces and
   repairs it locally.

Renovate does not rebase its pull request when the default branch moves, only on
conflicts. After a fix landed on the default branch, tick the rebase checkbox in the
pull request and run the Renovate workflow by hand (or wait for the schedule), then
approve the new runs. If you push a fix onto the Renovate branch instead, CI runs without
approval and the pull request is merged when green. Renovate stops updating an edited
branch; ticking the rebase checkbox rebuilds it and drops your commit.

### Customising

Your own `packageRules` in `renovate.json` are applied after the preset's. Use them to
ignore, pin or delay pub packages, or to move some of them into their own group. Keep in
mind:

- Other managers you enable (`enabledManagers`) put their updates into the same
  `renovate/all` branch. By default the post-upgrade step ignores them, so a pull request
  with only such updates gets no changelog entry and no version bump. Use
  [bump rules](#bump-rules) to release them.
- Do not add the `github-actions` manager to `enabledManagers`. Renovate's push would
  be refused, because `GITHUB_TOKEN` may not change workflow files; Dependabot updates
  the actions instead.
- Your own `postUpgradeTasks` are refused: the workflow only allows Renovate to run the
  post-upgrade step of dart_test_tools.
- Do not set `automerge` (the finish job merges), `schedule` (the caller's cron decides —
  both together can turn runs into no-ops) or `reviewers` (the workflow sets them).
- Do not add rules for the `dart-version` or `flutter-version` datasources that change
  `versioning`, `allowedVersions` or `overrideDatasource`. They would bring back Dart
  patch versions that never shipped with Flutter, or bare-version SDK constraints.
- Every pub group gets its own pull request with its own patch release. Once one is
  merged, the others conflict on `CHANGELOG.md` and the version, Renovate rebuilds them,
  and they need a new approval.

#### Pre-build command

Some repositories may need to run custom code to cleanup the repository. Set a
pre-build command in the `pubspec.yaml` at the root of the repository:

```yaml
renovate:
  pre_build_command: echo "my command"
```

The post-upgrade step runs it in the repository root, after dependency
resolution and before `build_runner`. A non-zero exit code fails the
post-upgrade step.

By default, the command only runs for pub updates. If files that the command
works on are updated by other Renovate managers (e.g. a custom regex manager),
list those managers as well. Use the manager name Renovate reports in the
upgrade, i.e. `regex` or `jsonata` for custom managers, not `custom.regex`:

```yaml
renovate:
  pre_build_extra_managers: regex # or a list: [regex, npm]
  pre_build_command: dart run tool/regenerate.dart
```

For an update of only these managers, the post-upgrade step runs `pub get` and
the command, and nothing else: no `pub upgrade`, no `build_runner`, no formatting
or fixes, no changelog entry or release. Updates of managers that are not listed
are ignored.

The command is a single string for all platforms, run with `/bin/sh -c` (or
`cmd.exe /c` on Windows). Platform specific commands are not supported.

#### Bump rules

Bump rules create changelog entries and version bumps for updates the post-upgrade
step would otherwise ignore, e.g. a native library tracked by a custom regex manager.
Declare them in the `renovate` section of the `pubspec.yaml` at the root of the
repository, next to the pre-build command. Rules in the pubspecs of workspace members
are ignored.

```yaml
renovate:
  bump_rules:
    - manager: regex
      name: some-native-lib
      update_types: [major, minor, patch]
      bump: patch
      message: "Updated embedded native binaries to {{newVersion}}"
    - manager: regex
      name: some-native-lib
      update_types: digest
      bump: build
      message: "Rebuilt embedded native binaries ({{newDigestShort}})"
```

| Key | Required | Description |
|---|---|---|
| `manager` | yes | The manager name Renovate reports in the upgrade, i.e. `regex` or `jsonata` for custom managers, not `custom.regex`. A single value or a list. |
| `name` | yes | The exact `depName` of the dependency. A single value or a list. |
| `update_types` | no | Only match these Renovate update types (`major`, `minor`, `patch`, `pin`, `digest`, `pinDigest`, `lockFileMaintenance`, `rollback`, `bump`, `replacement`). A single value or a list. Matches all update types if omitted. |
| `bump` | no | The version bump: `build`, `patch` (default), `minor`, `breaking` or `major`. |
| `message` | yes | The changelog entry: a single line [Mustache](https://mustache.github.io/mustache.5.html) template. |

Every update is matched against the rules in their order. The first matching rule wins
and adds one changelog entry (`changed`) to the package the updated file belongs to:
the nearest workspace package above the file, or the root package if there is none.
Pubspecs that are not part of the workspace are skipped. Identical entries are only
added once. Then the package is released with the biggest bump of all matching rules
and of the regular pub updates of the package, e.g. `minor` if a rule asks for `minor`
and pub updates ask for `patch`. Rules also match pub updates (`manager: pub`), adding
their entry and bump to the regular ones. This also releases updates of
`dev_dependencies`, which never cause the regular patch bump. Packages without `CHANGELOG.md` drop the entry silently, and workspace roots and
packages with neither `version` nor `CHANGELOG.md` are never released.

The bumps follow `cider bump`. `build` adds or increments the build number
(`1.2.3` → `1.2.3+1`). `breaking` is a `minor` bump for `0.x` versions and a `major`
bump otherwise, while `major` always increments the major version (`0.4.1` → `1.0.0`).

`message` is rendered with the values Renovate reports for the update, nothing is parsed
or reformatted. Like in any Mustache template, `{{name}}` escapes the value as HTML, use
`{{{name}}}` or `{{&name}}` to insert it unchanged (e.g. for URLs). The placeholders
are: `{{manager}}`, `{{depName}}`, `{{packageFile}}`, `{{depType}}`, `{{currentValue}}`,
`{{newValue}}`, `{{updateType}}`, `{{currentVersion}}`, `{{newVersion}}`,
`{{currentDigest}}`, `{{newDigest}}`, `{{newDigestShort}}`, `{{packageName}}`,
`{{datasource}}` and `{{releaseTimestamp}}`.
Other names are a config error. Quote messages that start with `{{` in YAML. If a
matching update has no value for a name the message uses (e.g. `{{newDigestShort}}` of a
version update), the post-upgrade step fails instead of releasing a broken changelog
entry, also inside sections: split the rule by `update_types` as shown above.

Rules do not change the pre-build command: it still only runs for pub updates and the
managers in `pre_build_extra_managers`. An update matching a rule gets dependency
resolution (`pub get`) and the release, but no `build_runner`, formatting or fixes.
Non-pub updates that match no rule print a warning in the post-upgrade log.

## Git hooks

`setup_hooks` installs two git hooks that check your changes before they leave your
machine. They need no configuration. Add `dart_test_tools` as dev dependency, then run
once per checkout:

```sh
dart run dart_test_tools:setup_hooks
```

- **pre-commit** formats the staged Dart files with `dart format`. If that changed
  anything, the commit is aborted: review the changes, stage them and commit again.
- **pre-push** runs `dart analyze --fatal-infos` and the flutter compatibility check
  (`dart run dart_test_tools:flutter_compat`, see below) in parallel and fails if one of
  them fails. While they run, a progress indicator counts the completed checks. Each
  check prints one result line as soon as it finished, and its output only if it
  failed.

Options:

- `--no-flutter-compat` leaves the compatibility check out of the pre-push hook. Use it
  for packages that are deliberately not usable from Flutter apps, and for repositories
  without a `pubspec.yaml` at the root.
- `--force` replaces existing hooks that `setup_hooks` did not generate, for example the
  ones of `dart_pre_commit`. Without it, `setup_hooks` refuses to overwrite them.

Rerun `setup_hooks` after updating `dart_test_tools` to get the current version of the
hooks. To skip them once, use `git commit --no-verify` or `git push --no-verify`; CI still
runs the same checks.

### Flutter compatibility

`flutter-compat` (or `dart run dart_test_tools:flutter_compat`) checks that a Dart package
can be used from a Flutter app: its SDK constraints must allow the Dart and Flutter
versions of the installed Flutter SDK, and its dependencies must resolve together with
the packages the Flutter SDK pins.
