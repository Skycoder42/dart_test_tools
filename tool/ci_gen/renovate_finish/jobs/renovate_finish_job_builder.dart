import '../../common/api/job_builder.dart';
import '../../common/api/job_config.dart';
import '../../common/contexts.dart';
import '../../types/id.dart';
import '../../types/job.dart';
import '../../types/runs_on.dart';
import '../steps/renovate_finish_builder.dart';

final class RenovateFinishJobConfig(super.inputContext, super.secretContext)
    extends JobConfig
    with RenovateFinishConfig;

class const RenovateFinishJobBuilder({
  required final RenovateFinishJobConfig config,
}) implements JobBuilder {
  @override
  JobId get id => const JobId('finish');

  @override
  Job build() {
    final pullRequest = Github.event.property('pull_request');
    final author = pullRequest.property('user').property('login');
    // Renovate's own PRs: opened with GITHUB_TOKEN from a renovate/ branch.
    final isRenovate =
        author.eq(const .literal('github-actions[bot]')) &
        Functions.startsWith(Github.headRef, const .literal('renovate/'));
    // Dependabot's GitHub Actions updates.
    final isDependabot =
        author.eq(const .literal('dependabot[bot]')) &
        Functions.startsWith(
          Github.headRef,
          const .literal('dependabot/github_actions/'),
        );
    return Job(
      // Name kept for required status checks of existing consumers.
      name: 'Finish Renovate PR',
      // Only PRs from a branch of this repository.
      ifExpression:
          Github.eventName.eq(const .literal('pull_request')) &
          pullRequest
              .property('head')
              .property('repo')
              .property('full_name')
              .eq(Github.repository) &
          (isRenovate.parenthesized | isDependabot.parenthesized).parenthesized,
      runsOn: RunsOn.ubuntuLatest.id,
      permissions: const {
        'contents': 'write',
        'pull-requests': 'write',
        'actions': 'write',
        'checks': 'read',
        'statuses': 'read',
      },
      steps: [...RenovateFinishBuilder(config: config).build()],
    );
  }
}
