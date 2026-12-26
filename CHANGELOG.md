# Changelog
All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [8.4.4] - 2026-12-26
### Added
- renovate-finish workflow: checks after the merge whether the branch of the pull request was really deleted (gh pr merge silently ignores a deletion forbidden e.g. by a branch ruleset) and notifies the reviewer on the pull request if it still exists

### Changed
- Updated dependencies

## [8.4.3] - 2026-12-18
### Added
- renovate-post-upgrade collapses version ranges that became equal to a caret constraint (e.g. after the lower bound of a widened range was raised) back to the caret syntax

### Fixed
- Renovate post-upgrade: library mode now also releases a package if a dependency drops the support of a major version by raising its lower bound (e.g. from 4.0.11 to 5.0.0 with an unchanged upper bound)

## [8.4.2] - 2026-12-06
### Changed
- The renovate finish job now also checks the merge status of the pull request before merging
  - Callers must additionally grant `checks: read` and `statuses: read`.

### Fixed
- Run the minisign docker container as the current user, as the image now defaults to `nobody` and can no longer access the mounted files

## [8.4.1] - 2026-12-02
### Changed
- Renovate post-upgrade: updates of only `dev_dependencies` no longer cause the built-in patch release in application mode either; bump rules still apply

## [8.4.0+1] - 2026-11-29
### Fixed
- Fix upper build constraint

## [8.4.0] - 2026-11-29
### Added
- renovate-finish workflow: also merges Dependabot pull requests that update GitHub Actions (author `dependabot[bot]`, branch `dependabot/github_actions/…`) when CI is green
- Agent skill `dart-test-tools-renovate-setup`: sets up Renovate and Dependabot in a repository (preset, lockfile, callers, finish job, `dependabot.yml`, SHA-pinned actions)

### Changed
- Generated workflows: actions are pinned in `.github/workflows/action-pins.yml`, which Dependabot keeps up to date, and carry their exact version as a comment (`@SHA # vX.Y.Z`)
- install-tools action: installs the latest `dart_test_tools` without a version constraint, so the generated action no longer changes with every release

### Fixed
- pre-push hook: the checks no longer inherit `GIT_DIR` and the other repository variables git exports to hooks, which made flutter-compat fail with flutter version `0.0.0-unknown` when pushing from a worktree

### Removed
- `update-actions` workflow and `create-validated-pr` action: GitHub Actions are updated by Dependabot instead

## [8.3.0] - 2026-11-28
### Added
- renovate-post-upgrade: `renovate.bump_rules` in the pubspec.yaml create changelog entries and version bumps for updates of other Renovate managers

## [8.2.4] - 2026-11-18
### Changed
- Library Renovate preset: majors (and 0.x minors) are only offered up to the newest resolvable version and go into the grouped pull request without dashboard approval (the application preset still offers them even if they do not resolve, in a separate pull request each)
- renovate-post-upgrade (library mode): packages are only released (changelog entry and patch bump) if an SDK constraint was raised or the upper bound of a dependency changed; application mode still releases every update

## [8.2.3] - 2026-11-18
### Changed
- Updated min sdk version to ^3.14.0
- Updated dependencies

## [8.2.2] - 2026-11-17
### Changed
- renovate-finish workflow: `dispatchWorkflow` accepts several workflows, one per line, that are all dispatched after the merge (an empty value still dispatches the calling workflow)
- Updated dependencies

## [8.2.1] - 2026-11-14
### Added
- `renovate.pre_build_extra_managers` in the root pubspec: updates of the listed (non-pub) Renovate managers run dependency resolution and the `renovate.pre_build_command`

## [8.2.0] - 2026-11-08
### Added
- Renovate dependency dashboard lists the updates held back because they do not resolve with the other dependencies

### Changed
- Renovate global config only caps minor/patch updates at the newest resolvable version; breaking updates are no longer filtered and show up in the dependency dashboard
- Renovate workflow derives Flutter SDK compatibility from the preset: always enforced for the library preset, never for the application preset
- Application Renovate preset opens a separate pull request per major update (and 0.x minor update) instead of putting them into the grouped pull request
- Library preset: the `analyzer` constraint is widened instead of bumped, the post-upgrade step merges the widened range into one pub range

### Removed
- `flutterCompat` input of the renovate workflow and `--flutter-compat` option of `renovate-config`

## [8.1.3] - 2026-11-07
### Changed
- Updated dependencies

## [8.1.2] - 2026-11-05
### Added
- renovate-post-upgrade runs an optional `renovate.pre_build_command` from the root pubspec before build\_runner, either for all platforms or per platform

## [8.1.1] - 2026-11-04
### Fixed
- `renovate-post-upgrade` now writes all logs, including the output of the commands it runs, to stderr, so the reason of a failure is shown in the Renovate log and the artifact update problem comment

## [8.1.0] - 2026-11-03
### Added
- New `setup_hooks` executable that installs configuration-free pre-commit (format) and pre-push (analyze, flutter compatibility) git hooks, replacing dart\_pre\_commit
- New `flutter_compat` executable that checks whether the publishable pure Dart packages of a workspace resolve inside a Flutter app
- `dart.yml`: new `flutterCompat` input (default `true`) that runs the flutter compatibility check in a separate, parallel job

## [8.0.1] - 2026-10-31
### Changed
- Updated dependencies

## [8.0.0] - 2026-10-31
### Changed
- Replace custom automatic updates with renovate

### Removed
- `auto-update` workflow, `auto-update` CLI and `dart-test-tools-auto-update` skill, replaced by Renovate

## [7.3.8] - 2026-10-23
### Fixed
- `generate-nfpm` points the `/usr/bin` symlinks at the binary named after the executable instead of the dart script, matching how the compile workflow names the binaries in the bundle

## [7.3.7] - 2026-10-18
### Fixed
- `generate-nfpm` replaces underscores in the pubspec name by dashes for the default package name, the `/opt` install directory, `%{name}` and the license directory, as underscores are not allowed in debian package names

## [7.3.6] - 2026-10-18
### Fixed
- `generate-cask` reads `MACOSX_DEPLOYMENT_TARGET` directly from the Xcode project file instead of using `xcodebuild`, which fails without a fully set up flutter project

## [7.3.5] - 2026-10-18
### Changed
- `generate-cask` now derives `depends_on macos:` from the `MACOSX_DEPLOYMENT_TARGET` of the macOS project (via `xcodebuild`, resolved to the symbol by `brew ruby`) instead of defaulting to the no longer supported `:catalina`. `cask.minMacosVersion` still overrides it.

## [7.3.4] - 2026-10-18
### Added
- `dart-test-tools-native-update` skill to update the native platform projects of a flutter app to the current Flutter templates

### Changed
- `dart-test-tools-auto-update` skill offers a native project update when Flutter moved to a new minor version
- Updated min sdk version to ^3.13.0
- Updated dependencies

## [7.3.3] - 2026-09-12
### Added
- AI agent skills bundled under `skills/`, installable with `dart run skills@ get`
- `dart-test-tools-auto-update` skill to run or resume an automatic dependency update locally

### Changed
- Updated min sdk version to ^3.13.0
- Updated dependencies

## [7.3.2] - 2026-08-28
### Fixed
- `auto-update`: Run build\_runner before applying formatting and auto-fixes when updating

## [7.3.1] - 2026-08-25
### Fixed
- code\_gen: `ConstantReader.toExpression` can now convert collection, `Type` and `Symbol` constants

## [7.3.0] - 2026-08-14
### Changed
- `auto-update`: Automatically try to apply formatting and auto-fixes when updating

## [7.2.10] - 2026-08-14
### Changed
- Updated min sdk version to ^3.13.0
- Updated dependencies
- Updated linter rules

## [7.2.9] - 2026-07-24
### Fixed
- `generate-cask`: Fix deprecated depends\_on format

## [7.2.8] - 2026-07-22
### Fixed
- `auto-update`: Ensure dependencies do not remain downgraded

## [7.2.7] - 2026-07-22
### Fixed
- `auto-update`: Honor `--flutter-compat` flag when checking for updates

## [7.2.6] - 2026-07-01
### Added
- Added analyzer plugin updates to automatic updates

## [7.2.5] - 2026-06-30
### Fixed
- Fix version constraint on automatic dependency updates
- Correctly handle packages without version or changelog

## [7.2.4] - 2026-06-14
### Fixed
- Fix lockup of analysis server plugin

## [7.2.3] - 2026-05-23
### Changed
- Updated min sdk version to ^3.12.0
- Updated dependencies
- Updated linter rules

## [7.2.2] - 2026-05-16
### Fixed
- Fixed missing workspace for cider invocations in auto update

## [7.2.1] - 2026-05-09
### Fixed
- Fixed missing handling for record and function types in reference conversion

## [7.2.0] - 2026-05-03
### Added
- Added new `code_gen` library with common helpers for dart code generation

## [7.1.2] - 2026-04-27
### Changed
- Updated min sdk version to ^3.11.0
- Updated dependencies

## [7.1.1] - 2026-04-22
### Fixed
- Install powershell for AUR build
- Invoke global tools directly

## [7.1.0] - 2026-04-15
### Changed
- Updated dependencies
- Refactor dart binary handling for workflows and tools

## [7.0.3] - 2026-04-04
### Changed
- Updated dependencies

## [7.0.2+1] - 2026-03-22
### Changed
- Updated dependencies
- Refactor pub.dev deployment workflows

## [7.0.2] - 2026-02-16
### Changed
- Updated min sdk version to ^3.11.0
- Updated dependencies

## [7.0.1] - 2025-11-22
### Fixed
- Promoted `lints` and `flutter_lints` to normal dependencies to, as they are
now referenced directly by the analysis options.

## [7.0.0] - 2025-11-21
### Added
- Added new `auto-export` tool to generate exports for library packages

### Changed
- Updated min sdk version to ^3.10.0
- Updated dependencies
- Updated linter rules
- Updated custom linter rules
  - Are now based on the new analyzer plugin system instead of custom lint

### Removed
- Dropped support for custom\_lint
- Removed some custom linter rules
  - freezed\_classes\_must\_be\_sealed: Not needed anymore, part of freezed now
  - src\_library\_not\_exported: Replace with `auto-export` tool

## [6.2.3+1] - 2025-09-28
### Changed
- Allow build 4.0.0

## [6.2.3] - 2025-09-26
### Changed
- Updated min sdk version to ^3.9.0
- Updated dependencies

## [6.2.2] - 2025-08-15
### Changed
- Updated min sdk version to ^3.9.0
- Updated dependencies

## [6.2.1] - 2025-07-30
### Changed
- Allow configuration if flutter compat is needed or not

## [6.2.0] - 2025-07-30
### Added
- Automatic dependency updates

## [6.1.2] - 2025-07-23
### Changed
- Updated dependencies

## [6.1.1] - 2025-03-13
### Changed
- Updated dependencies
  - refactored models to be compatible with freezed 3.0
- Updated linter rules with newer lint base package

## [6.1.0] - 2025-02-17
### Added
- Added code generator for pubspec metadata
  - is disabled by default but can be enabled per project

### Changed
- Updated dependencies

## [6.0.3] - 2025-02-16
### Changed
- Updated min required dart sdk to 3.7.0
- Updated dependencies
- Updated linter rules with new rules for dart 3.7

## [6.0.2+2] - 2025-02-01
### Fixed
- Revert workaround for minisign on windows

## [6.0.2+1] - 2025-01-26
### Fixed
- Applied workaround for minisign on windows (See https://github.com/ScoopInstaller/Main/pull/6461)

## [6.0.2] - 2025-01-10
### Changed
- Updated dependencies
- Updated linter rules with new rules for dart 3.6

### Fixed
- Fixed deprecated methods to ensure compatibility with analyzer 7.0

## [6.0.1] - 2024-12-24
### Changed
- Updated dependencies
- Updated min required dart sdk to 3.6.0

## [6.0.0] - 2024-09-12
### Changed
- Enable strict language checks

## [5.11.7] - 2024-08-21
### Changed
- Remove `document_ignores` lint

## [5.11.6] - 2024-08-19
### Changed
- Added support for shared source for ios/macos with version sync
- Updated dependencies
- Updated linter rules

## [5.11.5] - 2024-08-11
### Changed
- Updated dependencies
- Updated min required dart sdk to 3.5.0

### Fixed
- Fixed import reference

## [5.11.4] - 2024-07-11
### Changed
- Revert minisign workaround

### Fixed
- Remove leading zeros from build number

## [5.11.3] - 2024-06-16
### Changed
- Updated dependencies

### Fixed
- Applied workaround for minisign on windows

## [5.11.2] - 2024-06-10
### Fixed
- Fixed install files ignored in makedeb mode
- Fix missing await in cider plugin

## [5.11.1] - 2024-06-08
### Fixed
- fix pkgbuild generator

## [5.11.0] - 2024-05-24
### Added
- Improved generate-pkgbuild:
  - Added support for custom sources
  - Added support for installing directories

## [5.10.2+1] - 2024-05-17
### Fixed
- revert removed deprecations to stay compatible with analyzer 6.4

## [5.10.2] - 2024-05-17
### Changed
- Update min required dart sdk to 3.4.0
- Update dependencies

## [5.10.1] - 2024-04-22
### Fixed
- Fixed cask name generation

## [5.10.0] - 2024-04-22
### Added
- Added generate-cask tool

## [5.9.0] - 2024-04-15
### Added
- Added `flatpak-repo-init` tool to create or update a flatpak repository with metadata
- Added `export-xml-changelog` tool to convert the CHANGELOG.md into Release Information XML
- Added new custom\_lint rule `freezed_classes_must_be_sealed` that ensures freezed classes are always marked as `sealed`

### Changed
- Renamed binary tools to use `-` instead of `_`
  - `generate-build-number`
  - `generate-pkgbuild`
- Added `--env` parameter to `generate-build-number` to allow setting an environment variable instead of a an output
variable

## [5.8.1] - 2024-04-02
### Fixed
- Fix subdir handling

## [5.8.0] - 2024-03-29
### Changed
- add more makepkg options

## [5.7.0] - 2024-03-20
### Changed
- Refactored AUR packages to not build from source anymore

## [5.6.2] - 2024-02-24
### Changed
- Update min required dart sdk to 3.3.0
- Update dependencies

## [5.6.1] - 2024-02-04
### Changed
- Update dependencies

### Fixed
- Fix breaking change with `cider>=0.2.6`

## [5.6.0] - 2023-12-15
### Added
- Added `MockCallableX` generic mocks
  - Can be used as callbacks to test for correct callback invocation

### Changed
- Updated dependencies
- Update min required dart sdk to 3.2.0

## [5.5.0] - 2023-11-04
### Added
- added new linter rules to `strict.yaml`
  - [no\_self\_assignments](https://dart.dev/tools/linter-rules/no_self_assignments)
  - [no\_wildcard\_variable\_uses](https://dart.dev/tools/linter-rules/no_wildcard_variable_uses)

### Changed
- Updated dependencies

## [5.4.0] - 2023-09-20
### Added
- Added `Github.env.setOutput` to set output variables
- Added `HttpClient.getHeader` to get a HTTP header value

### Changed
- Updated dependencies
- Update min required dart sdk to 3.1.0

## [5.3.0] - 2023-08-08
### Added
- Added isRecord test matcher

### Changed
- Update dependencies

## [5.2.0] - 2023-07-20
### Added
- Add additional devtools for CI

## [5.1.3] - 2023-06-30
### Changed
- Update dependencies
- disable strip extension for makedeb

## [5.1.2+1] - 2023-06-22
### Changed
- Update dependencies

## [5.1.2] - 2023-06-12
### Changed
- Updated breaking dependencies
- SEMI-BREAKING: Refactor cider API extension to match the new cider APIs

## [5.1.1] - 2023-05-16
### Changed
- update dependencies

## [5.1.0] - 2023-05-11
### Changed
- Update minimal dart SDK to 3.0.0

## [5.0.2] - 2023-05-10
### Fixed
- Ensure src\_library\_not\_exported only runs for published packages

## [5.0.1] - 2023-05-08
### Fixed
- Remove experimental analyzer rules

## [5.0.0] - 2023-05-04
### Added
- Support for `custom_lint`. The `dart_test_tools:lint` has been refactored into
a custom\_lint plugin
- Added support for new experimental linter rules
- Added support for macos integration tests

### Changed
- Renamed `analysis_options.yaml` to `strict.yaml`
- Renamed `analysis_options_package.yaml` to `package.yaml`
- Updated dependencies

### Removed
- The `dart_test_tools:lint` as well corresponding library files have been removed
  - Instead, `custom_lint` should be used
- Removed Bitrise integration

## [4.9.0] - 2023-04-07
### Added
- Add makedeb support to pkgbuild generator

## [4.8.0] - 2023-01-19
### Added
- create docker workflow
- add [cider](https://pub.dev/packages/cider) version-sync plugin to sync version to secondary files
- add `cider` command that executes [cider](https://pub.dev/packages/cider), but with the version sync plugin enabled

### Changed
- use new service authentication for publishing to pub.dev (dart only for now)

## [4.7.0] - 2023-01-03
### Changed
- require the use of cider for release changelog generation

## [4.6.0] - 2022-12-04
### Changed
- Update dependencies
- Update minimum required dart version to 2.18.4
- Enable additional linter rules

## [4.5.3+1] - 2022-10-11
### Changed
- Update dependencies
- Update minimum required dart version to 2.18.2

## [4.5.3] - 2022-08-29
### Fixed
- Fix linting: Disabled following rules
  - `always_use_package_imports`
  - `avoid_classes_with_only_static_members`
  - `avoid_private_typedef_functions`

## [4.5.2] - 2022-08-27
### Fixed
- Fix linting: Ensure newly added base rules are not disable accidentally

## [4.5.1] - 2022-08-26
### Changed
- Improve linting, use lint package as base again

## [4.5.0] - 2022-08-18
### Changed
- let `generate_pkgbuild` print the names of the files that have been created
- Improve git handling in AUR build

## [4.4.1] - 2022-08-17
### Fixed
- Fix wrong path being copied to PKGBUILD

## [4.4.0] - 2022-08-17
### Changed
- rename `install` to `files` in AUR options
- Add `install` to AUR options to allow specifying an install script
- Remove comment lines from generated PKGBUILD
- Update to analyzer 4.6.0

## [4.3.0] - 2022-08-03
### Added
- Add `backup` and `testArgs` aur config options

## [4.2.3] - 2022-07-28
### Fixed
- Add `options=('!strip')` to generated PKGBUILD, as stripping dart executables will break them

## [4.2.2] - 2022-07-28
### Fixed
- Fix wrong generation of PKGBUILD license field

## [4.2.1] - 2022-07-26
### Fixed
- Fix command name

## [4.2.0] - 2022-07-26
### Changed
- Improved the `generate-pkgbuild` command, fixed some bugs

## [4.1.0] - 2022-07-26
### Changed
- Add the `generate-pkgbuild` command to the package
  - Generates a PKGBUILD for publishing an Arch Linux package from the pubspec.yaml
  - Added a new callable workflow, `aur.yml` that automatically publishes a dart
  package to the AUR

## [4.0.0] - 2022-06-18
### Changed
- Use the official `lints` package as base for linting
- Add even stricter linter rules

## [3.3.3] - 2022-06-18
### Changed
- Update all dependencies
- Allow custom arguments for extended linters build step via `extendedAnalyzerArgs`

## [3.3.2] - 2022-05-20
### Changed
- Update SDK requirement to 2.17.0 and update all dependencies

## [3.3.1] - 2022-03-26
### Fixed
- files that export other files are no longer reported as unexported, if they
do not re-export anything publicly visible

## [3.3.0] - 2022-03-21
### Added
- New test helper: `TestEnv.load()`, which loads an environment config from a
`'.env'` file, works in VM and JS contexts.
- Added `integrationTestEnvVars` secret to dart tests which writes the value
of the variable to a `.env` file for the integration tests.

### Changed
- updated dependencies

## [3.2.1] - 2022-03-02
### Changed
- Updated mocktail to 0.3.0 (major update)

## [3.2.0] - 2022-02-25
### Added
- Added github actions printer to lint command for better integration with GH actions

## [3.1.0] - 2022-02-23
### Added
- exported library `lint` to only import linters
- added testing helpers, exported as `test``
  - `testData` method to add tests with data
  - Extensions on `When` from `mocktail` for simpler stream and future return mocking
- `dart_test_tools` export exports all modules
- enable `public_member_api_docs` in `analysis_options_package.yaml` by default

### Changed
- Use newer location for credentials.json

### Fixed
- Allow older versions of analyzer to gain compatibility with flutter

## [3.0.0] - 2022-02-01
### Changed
- This a a complete rewrite of the public API of this package. Differences are
not listed, instead, only the new APIs are promoted here. The following things
have been added:
- Added new library with `Linter`s
  - `TestImportLinter`: Ensures test-files only import src files of the tested library
  - `LibExportLinter`: Ensures all sources with package-public members are exported somewhere
- Revised and modernized `lint` binary which can be used to run these analyzers on a dart package
- analysis\_options.yaml and analysis\_options\_package.yaml from 2.0.0 have been kept
- Generated CI/CD for dart and flutter has been kept
  - Now uses the `lint` binary for extended analysis

## [2.0.2] - 2022-01-21
### Changed
- Lower path required to be compatible with flutter

## [2.0.1] - 2022-01-21
### Changed
- Removed `public_member_api_docs` from package analysis options

## [2.0.0] - 2022-01-21
### Added
- analysis\_options.yaml and analysis\_options\_package.yaml for stricter defaults based on [lint](https://pub.dev/packages/lint)
- import analyser for library imports in tests

### Changed
- use `// ignore: test_library_import` for ignoring import scans

### Removed
- package library import analyzer
- old tools and other legacy stuff of the 1.0.0 release have been removed

## [1.0.0] - 2022-01-01
### Added
- Initial release

[8.4.4]: https://github.com/Skycoder42/dart_test_tools/compare/v8.4.3...v8.4.4
[8.4.3]: https://github.com/Skycoder42/dart_test_tools/compare/v8.4.2...v8.4.3
[8.4.2]: https://github.com/Skycoder42/dart_test_tools/compare/v8.4.1...v8.4.2
[8.4.1]: https://github.com/Skycoder42/dart_test_tools/compare/v8.4.0+1...v8.4.1
[8.4.0+1]: https://github.com/Skycoder42/dart_test_tools/compare/v8.4.0...v8.4.0+1
[8.4.0]: https://github.com/Skycoder42/dart_test_tools/compare/v8.3.0...v8.4.0
[8.3.0]: https://github.com/Skycoder42/dart_test_tools/compare/v8.2.4...v8.3.0
[8.2.4]: https://github.com/Skycoder42/dart_test_tools/compare/v8.2.3...v8.2.4
[8.2.3]: https://github.com/Skycoder42/dart_test_tools/compare/v8.2.2...v8.2.3
[8.2.2]: https://github.com/Skycoder42/dart_test_tools/compare/v8.2.1...v8.2.2
[8.2.1]: https://github.com/Skycoder42/dart_test_tools/compare/v8.2.0...v8.2.1
[8.2.0]: https://github.com/Skycoder42/dart_test_tools/compare/v8.1.3...v8.2.0
[8.1.3]: https://github.com/Skycoder42/dart_test_tools/compare/v8.1.2...v8.1.3
[8.1.2]: https://github.com/Skycoder42/dart_test_tools/compare/v8.1.1...v8.1.2
[8.1.1]: https://github.com/Skycoder42/dart_test_tools/compare/v8.1.0...v8.1.1
[8.1.0]: https://github.com/Skycoder42/dart_test_tools/compare/v8.0.1...v8.1.0
[8.0.1]: https://github.com/Skycoder42/dart_test_tools/compare/v8.0.0...v8.0.1
[8.0.0]: https://github.com/Skycoder42/dart_test_tools/compare/v7.3.8...v8.0.0
[7.3.8]: https://github.com/Skycoder42/dart_test_tools/compare/v7.3.7...v7.3.8
[7.3.7]: https://github.com/Skycoder42/dart_test_tools/compare/v7.3.6...v7.3.7
[7.3.6]: https://github.com/Skycoder42/dart_test_tools/compare/v7.3.5...v7.3.6
[7.3.5]: https://github.com/Skycoder42/dart_test_tools/compare/v7.3.4...v7.3.5
[7.3.4]: https://github.com/Skycoder42/dart_test_tools/compare/v7.3.3...v7.3.4
[7.3.3]: https://github.com/Skycoder42/dart_test_tools/compare/v7.3.2...v7.3.3
[7.3.2]: https://github.com/Skycoder42/dart_test_tools/compare/v7.3.1...v7.3.2
[7.3.1]: https://github.com/Skycoder42/dart_test_tools/compare/v7.3.0...v7.3.1
[7.3.0]: https://github.com/Skycoder42/dart_test_tools/compare/v7.2.10...v7.3.0
[7.2.10]: https://github.com/Skycoder42/dart_test_tools/compare/v7.2.9...v7.2.10
[7.2.9]: https://github.com/Skycoder42/dart_test_tools/compare/v7.2.8...v7.2.9
[7.2.8]: https://github.com/Skycoder42/dart_test_tools/compare/v7.2.7...v7.2.8
[7.2.7]: https://github.com/Skycoder42/dart_test_tools/compare/v7.2.6...v7.2.7
[7.2.6]: https://github.com/Skycoder42/dart_test_tools/compare/v7.2.5...v7.2.6
[7.2.5]: https://github.com/Skycoder42/dart_test_tools/compare/v7.2.4...v7.2.5
[7.2.4]: https://github.com/Skycoder42/dart_test_tools/compare/v7.2.3...v7.2.4
[7.2.3]: https://github.com/Skycoder42/dart_test_tools/compare/v7.2.2...v7.2.3
[7.2.2]: https://github.com/Skycoder42/dart_test_tools/compare/v7.2.1...v7.2.2
[7.2.1]: https://github.com/Skycoder42/dart_test_tools/compare/v7.2.0...v7.2.1
[7.2.0]: https://github.com/Skycoder42/dart_test_tools/compare/v7.1.2...v7.2.0
[7.1.2]: https://github.com/Skycoder42/dart_test_tools/compare/v7.1.1...v7.1.2
[7.1.1]: https://github.com/Skycoder42/dart_test_tools/compare/v7.1.0...v7.1.1
[7.1.0]: https://github.com/Skycoder42/dart_test_tools/compare/v7.0.3...v7.1.0
[7.0.3]: https://github.com/Skycoder42/dart_test_tools/compare/v7.0.2+1...v7.0.3
[7.0.2+1]: https://github.com/Skycoder42/dart_test_tools/compare/v7.0.2...v7.0.2+1
[7.0.2]: https://github.com/Skycoder42/dart_test_tools/compare/v7.0.1...v7.0.2
[7.0.1]: https://github.com/Skycoder42/dart_test_tools/compare/v7.0.0...v7.0.1
[7.0.0]: https://github.com/Skycoder42/dart_test_tools/compare/v6.2.3+1...v7.0.0
[6.2.3+1]: https://github.com/Skycoder42/dart_test_tools/compare/v6.2.3...v6.2.3+1
[6.2.3]: https://github.com/Skycoder42/dart_test_tools/compare/v6.2.2...v6.2.3
[6.2.2]: https://github.com/Skycoder42/dart_test_tools/compare/v6.2.1...v6.2.2
[6.2.1]: https://github.com/Skycoder42/dart_test_tools/compare/v6.2.0...v6.2.1
[6.2.0]: https://github.com/Skycoder42/dart_test_tools/compare/v6.1.2...v6.2.0
[6.1.2]: https://github.com/Skycoder42/dart_test_tools/compare/v6.1.1...v6.1.2
[6.1.1]: https://github.com/Skycoder42/dart_test_tools/compare/v6.1.0...v6.1.1
[6.1.0]: https://github.com/Skycoder42/dart_test_tools/compare/v6.0.3...v6.1.0
[6.0.3]: https://github.com/Skycoder42/dart_test_tools/compare/v6.0.2+2...v6.0.3
[6.0.2+2]: https://github.com/Skycoder42/dart_test_tools/compare/v6.0.2+1...v6.0.2+2
[6.0.2+1]: https://github.com/Skycoder42/dart_test_tools/compare/v6.0.2...v6.0.2+1
[6.0.2]: https://github.com/Skycoder42/dart_test_tools/compare/v6.0.1...v6.0.2
[6.0.1]: https://github.com/Skycoder42/dart_test_tools/compare/v6.0.0...v6.0.1
[6.0.0]: https://github.com/Skycoder42/dart_test_tools/compare/v5.11.7...v6.0.0
[5.11.7]: https://github.com/Skycoder42/dart_test_tools/compare/v5.11.6...v5.11.7
[5.11.6]: https://github.com/Skycoder42/dart_test_tools/compare/v5.11.5...v5.11.6
[5.11.5]: https://github.com/Skycoder42/dart_test_tools/compare/v5.11.4...v5.11.5
[5.11.4]: https://github.com/Skycoder42/dart_test_tools/compare/v5.11.3...v5.11.4
[5.11.3]: https://github.com/Skycoder42/dart_test_tools/compare/v5.11.2...v5.11.3
[5.11.2]: https://github.com/Skycoder42/dart_test_tools/compare/v5.11.1...v5.11.2
[5.11.1]: https://github.com/Skycoder42/dart_test_tools/compare/v5.11.0...v5.11.1
[5.11.0]: https://github.com/Skycoder42/dart_test_tools/compare/v5.10.2+1...v5.11.0
[5.10.2+1]: https://github.com/Skycoder42/dart_test_tools/compare/v5.10.2...v5.10.2+1
[5.10.2]: https://github.com/Skycoder42/dart_test_tools/compare/v5.10.1...v5.10.2
[5.10.1]: https://github.com/Skycoder42/dart_test_tools/compare/v5.10.0...v5.10.1
[5.10.0]: https://github.com/Skycoder42/dart_test_tools/compare/v5.9.0...v5.10.0
[5.9.0]: https://github.com/Skycoder42/dart_test_tools/compare/v5.8.1...v5.9.0
[5.8.1]: https://github.com/Skycoder42/dart_test_tools/compare/v5.8.0...v5.8.1
[5.8.0]: https://github.com/Skycoder42/dart_test_tools/compare/v5.7.0...v5.8.0
[5.7.0]: https://github.com/Skycoder42/dart_test_tools/compare/v5.6.2...v5.7.0
[5.6.2]: https://github.com/Skycoder42/dart_test_tools/compare/v5.6.1...v5.6.2
[5.6.1]: https://github.com/Skycoder42/dart_test_tools/compare/v5.6.0...v5.6.1
[5.6.0]: https://github.com/Skycoder42/dart_test_tools/compare/v5.5.0...v5.6.0
[5.5.0]: https://github.com/Skycoder42/dart_test_tools/compare/v5.4.0...v5.5.0
[5.4.0]: https://github.com/Skycoder42/dart_test_tools/compare/v5.3.0...v5.4.0
[5.3.0]: https://github.com/Skycoder42/dart_test_tools/compare/v5.2.0...v5.3.0
[5.2.0]: https://github.com/Skycoder42/dart_test_tools/compare/v5.1.3...v5.2.0
[5.1.3]: https://github.com/Skycoder42/dart_test_tools/compare/v5.1.2+1...v5.1.3
[5.1.2+1]: https://github.com/Skycoder42/dart_test_tools/compare/v5.1.2...v5.1.2+1
[5.1.2]: https://github.com/Skycoder42/dart_test_tools/compare/v5.1.1...v5.1.2
[5.1.1]: https://github.com/Skycoder42/dart_test_tools/compare/v5.1.0...v5.1.1
[5.1.0]: https://github.com/Skycoder42/dart_test_tools/compare/v5.0.2...v5.1.0
[5.0.2]: https://github.com/Skycoder42/dart_test_tools/compare/v5.0.1...v5.0.2
[5.0.1]: https://github.com/Skycoder42/dart_test_tools/compare/v5.0.0...v5.0.1
[5.0.0]: https://github.com/Skycoder42/dart_test_tools/compare/v4.9.0...v5.0.0
[4.9.0]: https://github.com/Skycoder42/dart_test_tools/compare/v4.8.0...v4.9.0
[4.8.0]: https://github.com/Skycoder42/dart_test_tools/compare/v4.7.0...v4.8.0
[4.7.0]: https://github.com/Skycoder42/dart_test_tools/compare/v4.6.0...v4.7.0
[4.6.0]: https://github.com/Skycoder42/dart_test_tools/compare/v4.5.3+1...v4.6.0
[4.5.3+1]: https://github.com/Skycoder42/dart_test_tools/compare/v4.5.3...v4.5.3+1
[4.5.3]: https://github.com/Skycoder42/dart_test_tools/compare/v4.5.2...v4.5.3
[4.5.2]: https://github.com/Skycoder42/dart_test_tools/compare/v4.5.1...v4.5.2
[4.5.1]: https://github.com/Skycoder42/dart_test_tools/compare/v4.5.0...v4.5.1
[4.5.0]: https://github.com/Skycoder42/dart_test_tools/compare/v4.4.1...v4.5.0
[4.4.1]: https://github.com/Skycoder42/dart_test_tools/compare/v4.4.0...v4.4.1
[4.4.0]: https://github.com/Skycoder42/dart_test_tools/compare/v4.3.0...v4.4.0
[4.3.0]: https://github.com/Skycoder42/dart_test_tools/compare/v4.2.3...v4.3.0
[4.2.3]: https://github.com/Skycoder42/dart_test_tools/compare/v4.2.2...v4.2.3
[4.2.2]: https://github.com/Skycoder42/dart_test_tools/compare/v4.2.1...v4.2.2
[4.2.1]: https://github.com/Skycoder42/dart_test_tools/compare/v4.2.0...v4.2.1
[4.2.0]: https://github.com/Skycoder42/dart_test_tools/compare/v4.1.0...v4.2.0
[4.1.0]: https://github.com/Skycoder42/dart_test_tools/compare/v4.0.0...v4.1.0
[4.0.0]: https://github.com/Skycoder42/dart_test_tools/compare/v3.3.3...v4.0.0
[3.3.3]: https://github.com/Skycoder42/dart_test_tools/compare/v3.3.2...v3.3.3
[3.3.2]: https://github.com/Skycoder42/dart_test_tools/compare/v3.3.1...v3.3.2
[3.3.1]: https://github.com/Skycoder42/dart_test_tools/compare/v3.3.0...v3.3.1
[3.3.0]: https://github.com/Skycoder42/dart_test_tools/compare/v3.2.1...v3.3.0
[3.2.1]: https://github.com/Skycoder42/dart_test_tools/compare/v3.2.0...v3.2.1
[3.2.0]: https://github.com/Skycoder42/dart_test_tools/compare/v3.1.0...v3.2.0
[3.1.0]: https://github.com/Skycoder42/dart_test_tools/compare/v3.0.0...v3.1.0
[3.0.0]: https://github.com/Skycoder42/dart_test_tools/compare/v2.0.2...v3.0.0
[2.0.2]: https://github.com/Skycoder42/dart_test_tools/compare/v2.0.1...v2.0.2
[2.0.1]: https://github.com/Skycoder42/dart_test_tools/compare/v2.0.0...v2.0.1
[2.0.0]: https://github.com/Skycoder42/dart_test_tools/compare/v1.0.0...v2.0.0
[1.0.0]: https://github.com/Skycoder42/dart_test_tools/releases/tag/v1.0.0
