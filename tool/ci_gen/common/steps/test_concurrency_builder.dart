import '../../types/step.dart';
import '../api/step_builder.dart';

/// Makes `dart test` and `flutter test` run as many test suites in parallel
/// as the runner has processors.
///
/// Without configuration, `package:test` uses half of the available
/// processors, which is a single suite on the 3 core macOS runners. Instead of
/// passing `-j`, which would override any `concurrency` configured by the
/// project, the value is written to a global test configuration file that is
/// activated via `DART_TEST_CONFIG`. The global configuration has the lowest
/// precedence, so a `concurrency` set in the projects `dart_test.yaml` - either
/// globally or in a preset - or on the command line still wins.
///
/// Note: `flutter test` always runs integration tests with a concurrency of 1,
/// regardless of this setting.
class const TestConcurrencyBuilder() implements StepBuilder {
  @override
  Iterable<Step> build() => [
    const Step.run(
      name: 'Configure test concurrency',
      run: r'''
set -euo pipefail
cpuCount=$(nproc 2>/dev/null || getconf _NPROCESSORS_ONLN 2>/dev/null || sysctl -n hw.ncpu)
configPath="$RUNNER_TEMP/dart_test_tools_global_test_config.yaml"
echo "concurrency: $cpuCount" > "$configPath"
echo "DART_TEST_CONFIG=$configPath" >> "$GITHUB_ENV"
echo "::debug::Default test concurrency set to $cpuCount"
''',
      shell: 'bash',
    ),
  ];
}
