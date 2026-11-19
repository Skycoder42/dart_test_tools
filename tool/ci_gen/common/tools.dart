import 'dart:io';

abstract class Tools._() {
  /// https://github.com/actions/checkout/releases
  static late final String actionsCheckout;

  /// https://github.com/actions/upload-artifact/releases
  static late final String actionsUploadArtifact;

  /// https://github.com/actions/download-artifact/releases
  static late final String actionsDownloadArtifact;

  /// https://github.com/actions/cache/releases
  static late final String actionsCache;

  /// https://github.com/actions/cache/releases
  static late final String actionsCacheRestore;

  /// https://github.com/actions/cache/releases
  static late final String actionsCacheSave;

  /// https://github.com/actions/setup-java/releases
  static late final String actionsSetupJava;

  /// https://github.com/dart-lang/setup-dart/releases
  static late final String dartLangSetupDart;

  /// https://github.com/docker/setup-qemu-action/releases
  static late final String dockerSetupQemuAction;

  /// https://github.com/docker/setup-buildx-action/releases
  static late final String dockerSetupBuildxAction;

  /// https://github.com/docker/login-action/releases
  static late final String dockerLoginAction;

  /// https://github.com/docker/build-push-action/releases
  static late final String dockerBuildAndPushAction;

  /// https://github.com/subosito/flutter-action/releases
  static late final String subositoFlutterAction;

  /// https://github.com/softprops/action-gh-release/releases
  static late final String softpropsActionGhRelease;

  /// https://github.com/VeryGoodOpenSource/very_good_coverage/releases
  static late final String veryGoodOpenSourceVeryGoodCoverage;

  /// https://github.com/lpenz/ghaction-packagecloud/releases
  static late final String lpenzGhactionPackagecloud;

  /// https://github.com/flatpak/flatpak-github-actions/releases
  static late final String flatpakFlatpakGithubActionsFlatpakBuilder;

  /// https://github.com/stefanzweifel/git-auto-commit-action/releases
  static late final String stefanzweifelGitAutoCommitAction;

  /// https://github.com/actions/setup-node/releases
  static late final String actionsSetupNode;

  /// https://github.com/microsoft/setup-msstore-cli/releases
  static late final String microsoftSetupMsstoreCli;

  /// https://github.com/apple-actions/import-codesign-certs/releases
  static late final String appleActionsImportCodesignCerts;

  /// https://github.com/google-github-actions/auth/releases
  static late final String googleGithubActionsAuth;

  /// https://github.com/google-github-actions/setup-gcloud/releases
  static late final String googleGithubActionsSetupGcloud;

  /// https://github.com/peter-evans/create-pull-request/releases
  static late final String peterEvansCreatePullRequest;

  /// https://github.com/thollander/actions-comment-pull-request/releases
  static late final String thollanderActionsCommentPullRequest;

  /// https://github.com/benc-uk/workflow-dispatch/releases
  static late final String bencUkWorkflowDispatch;

  /// Keys are action paths without a ref. Their pins are read from [pinsFile].
  static final toolSpecs = <String, void Function(String)>{
    'actions/checkout': (t) => actionsCheckout = t,
    'actions/upload-artifact': (t) => actionsUploadArtifact = t,
    'actions/download-artifact': (t) => actionsDownloadArtifact = t,
    'actions/cache': (t) => actionsCache = t,
    'actions/cache/restore': (t) => actionsCacheRestore = t,
    'actions/cache/save': (t) => actionsCacheSave = t,
    'actions/setup-java': (t) => actionsSetupJava = t,
    'dart-lang/setup-dart': (t) => dartLangSetupDart = t,
    'docker/setup-qemu-action': (t) => dockerSetupQemuAction = t,
    'docker/setup-buildx-action': (t) => dockerSetupBuildxAction = t,
    'docker/login-action': (t) => dockerLoginAction = t,
    'docker/build-push-action': (t) => dockerBuildAndPushAction = t,
    'subosito/flutter-action': (t) => subositoFlutterAction = t,
    'softprops/action-gh-release': (t) => softpropsActionGhRelease = t,
    'VeryGoodOpenSource/very_good_coverage': (t) =>
        veryGoodOpenSourceVeryGoodCoverage = t,
    'lpenz/ghaction-packagecloud': (t) => lpenzGhactionPackagecloud = t,
    'flatpak/flatpak-github-actions/flatpak-builder': (t) =>
        flatpakFlatpakGithubActionsFlatpakBuilder = t,
    'stefanzweifel/git-auto-commit-action': (t) =>
        stefanzweifelGitAutoCommitAction = t,
    'actions/setup-node': (t) => actionsSetupNode = t,
    'microsoft/setup-msstore-cli': (t) => microsoftSetupMsstoreCli = t,
    'apple-actions/import-codesign-certs': (t) =>
        appleActionsImportCodesignCerts = t,
    'google-github-actions/auth': (t) => googleGithubActionsAuth = t,
    'google-github-actions/setup-gcloud': (t) =>
        googleGithubActionsSetupGcloud = t,
    'peter-evans/create-pull-request': (t) => peterEvansCreatePullRequest = t,
    'thollander/actions-comment-pull-request': (t) =>
        thollanderActionsCommentPullRequest = t,
    'benc-uk/workflow-dispatch': (t) => bencUkWorkflowDispatch = t,
  };

  /// The hand-written workflow holding the pins (`<path>@<sha> # <version>`).
  /// It is maintained by dependabot.
  static const pinsFile = '.github/workflows/action-pins.yml';

  static final _pinLine = RegExp(
    r'^\s*-?\s*uses:\s*(?<path>[^@\s]+)@(?<sha>[0-9a-f]{40}) # (?<version>\S+)\s*$',
  );

  static final _usesLine = RegExp(
    r'^(\s*(?:- )?uses: )([^@\s]+@[0-9a-f]{40})$',
    multiLine: true,
  );

  static final _versions = <String, String>{};

  static Future<void> setup() async {
    final lines = await File(pinsFile).readAsLines();
    final pins = <String, ({String sha, String version})>{};
    for (final line in lines) {
      final match = _pinLine.firstMatch(line);
      if (match == null) {
        continue;
      }
      pins[match.namedGroup('path')!] = (
        sha: match.namedGroup('sha')!,
        version: match.namedGroup('version')!,
      );
    }

    final missing = toolSpecs.keys.where((k) => !pins.containsKey(k));
    final unknown = pins.keys.where((k) => !toolSpecs.containsKey(k));
    if (missing.isNotEmpty || unknown.isNotEmpty) {
      throw StateError(
        'Action pins in $pinsFile do not match Tools.toolSpecs. '
        'Missing pins: ${missing.join(', ')}. '
        'Unknown pins: ${unknown.join(', ')}.',
      );
    }

    for (final MapEntry(key: path, value: setter) in toolSpecs.entries) {
      final pin = pins[path]!;
      final ref = '$path@${pin.sha}';
      _versions[ref] = pin.version;
      setter(ref);
    }
  }

  /// Appends ` # <version>` to every `uses: <path>@<sha>` line of a known pin.
  static String annotate(String yaml) => yaml.replaceAllMapped(_usesLine, (m) {
    final [prefix, ref] = (m as RegExpMatch).groups([1, 2]);
    final version = _versions[ref];
    return version == null ? m[0]! : '$prefix$ref # $version';
  });
}
