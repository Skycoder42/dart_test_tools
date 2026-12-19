# CLAUDE.md

## Tooling

- Use the `dart` MCP server for Dart tasks instead of shelling out to the `dart` CLI.
  In particular, use `mcp__dart__analyze_files` for analysis rather than `dart analyze`.

## Git

- Commit on the currently checked out branch (usually `main`). Never create or
  switch branches on your own, only when explicitly requested.

## Changelog and versioning

- Changelog entries and version bumps MUST always be done via `bin/cider.dart`
  (which wraps the `cider` dart package), e.g.
  `dart run bin/cider.dart log fixed '<entry>'`, `dart run bin/cider.dart bump patch`
  and `dart run bin/cider.dart release`. Never edit `CHANGELOG.md` or the
  `pubspec.yaml` version by hand, and do not use a globally installed `cider`.

## Generated files

- The GitHub Actions workflows in `.github/workflows/*.yml` are **generated** from
  the Dart sources under `tool/ci_gen/`. Never edit the `.yml` files directly — they
  will be overwritten. Make changes in the corresponding `tool/ci_gen/**` source, then
  regenerate with `dart run tool/ci_gen.dart`.
- The action pins used by `ci_gen` live in `.github/workflows/action-pins.yml`
  (hand-written, maintained by Dependabot, as `<action>@<sha> # vX.Y.Z`). `ci_gen`
  reads them offline and appends the version comment to every generated `uses:`
  line. To use a new action, add its pin there **and** register it in
  `Tools.toolSpecs` (`tool/ci_gen/common/tools.dart`); both must match exactly.
- Similarly, linter configs are generated via `tool/linter_gen.dart`.
