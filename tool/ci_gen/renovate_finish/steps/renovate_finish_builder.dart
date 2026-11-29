import '../../common/api/job_config.dart';
import '../../common/api/step_builder.dart';
import '../../common/contexts.dart';
import '../../common/inputs.dart';
import '../../types/env.dart';
import '../../types/expression.dart';
import '../../types/id.dart';
import '../../types/step.dart';

base mixin RenovateFinishConfig on JobConfig {
  late final needs = inputContext(WorkflowInputs.needs);
  late final mergeMethod = inputContext(WorkflowInputs.mergeMethod);
  late final dispatchWorkflow = inputContext(WorkflowInputs.dispatchWorkflow);
}

class const RenovateFinishBuilder({required final RenovateFinishConfig config})
    implements StepBuilder {
  static const _checkStepId = StepId('check');
  static final _succeededOutput = _checkStepId.output('succeeded');
  static const _mergeStepId = StepId('merge');

  static const _pullRequest = Expression('github.event.pull_request');
  static final _mergeOutcome = Expression('steps.$_mergeStepId.outcome');

  // All values reach the scripts via env, never interpolated into them.
  static final _ghEnv = {
    'GH_TOKEN': Github.token.toString(),
    'PR': _pullRequest.property('number').toString(),
  };

  @override
  Iterable<Step> build() sync* {
    final succeeded = _succeededOutput.expression.eq(const .literal('true'));
    final mergeFailed = _mergeOutcome.eq(const .literal('failure'));

    // Allowlist instead of denylist: a needed job may also end up as e.g.
    // "abandoned" (a reusable workflow whose job was cancelled because no
    // runner picked it up), which must block the merge just like a failure.
    // An empty needs context is treated as failed, too.
    yield Step.run(
      id: _checkStepId,
      name: 'Check CI results',
      env: Env({'NEEDS': config.needs.toString()}),
      run:
          '''
set -euo pipefail
if jq -e 'length > 0 and all(.[]; .result == "success" or .result == "skipped")' <<< "\$NEEDS" > /dev/null; then
  succeeded=true
else
  succeeded=false
  jq -r 'to_entries[] | select(.value.result != "success" and .value.result != "skipped") | "::error::Job \\(.key) did not succeed: \\(.value.result)"' <<< "\$NEEDS"
fi
${_succeededOutput.bashSetter(r'$succeeded')}
''',
    );

    // Pinning the head SHA merges only the commit whose CI run was approved.
    // If Renovate or Dependabot pushed in between, GitHub refuses the merge.
    yield Step.run(
      id: _mergeStepId,
      name: 'Merge pull request',
      ifExpression: succeeded,
      env: Env({
        ..._ghEnv,
        'HEAD_SHA': _pullRequest.property('head').property('sha').toString(),
        'MERGE_METHOD': config.mergeMethod.toString(),
      }),
      run:
          r'gh pr merge "$PR" --repo "$GITHUB_REPOSITORY" --"$MERGE_METHOD" '
          r'--delete-branch --match-head-commit "$HEAD_SHA"',
    );

    // A merge done with GITHUB_TOKEN triggers no push workflow, but
    // workflow_dispatch is allowed - this starts the release chain.
    // Every listed workflow is dispatched, even if an earlier one failed.
    yield Step.run(
      name: 'Dispatch workflows on the default branch',
      ifExpression: succeeded & _mergeOutcome.eq(const .literal('success')),
      env: Env({
        'GH_TOKEN': Github.token.toString(),
        'WORKFLOW': config.dispatchWorkflow.toString(),
        // inside a reusable workflow, this is the ref of the caller
        'WORKFLOW_REF': Github.workflowRef.toString(),
        'DEFAULT_BRANCH': Github.event
            .property('repository')
            .property('default_branch')
            .toString(),
      }),
      run: r'''
set -euo pipefail
# one workflow per line, surrounding whitespace and empty lines dropped
workflows=()
while read -r workflow; do
  if [ -n "$workflow" ]; then
    workflows+=("$workflow")
  fi
done <<< "$WORKFLOW"
if [ "${#workflows[@]}" -eq 0 ]; then
  # owner/repo/.github/workflows/<file>@<ref> -> <file>
  workflow="${WORKFLOW_REF%@*}"
  workflows=("${workflow##*/}")
fi
failed=false
for workflow in "${workflows[@]}"; do
  echo "Dispatching $workflow"
  if ! gh workflow run "$workflow" --repo "$GITHUB_REPOSITORY" --ref "$DEFAULT_BRANCH"; then
    echo "::error::Failed to dispatch $workflow"
    failed=true
  fi
done
[ "$failed" = false ]
''',
    );

    yield Step.run(
      name: 'Notify reviewer',
      ifExpression:
          Functions.always &
          (_succeededOutput.expression.ne(const .literal('true')) | mergeFailed)
              .parenthesized,
      env: Env({
        ..._ghEnv,
        'SUCCEEDED': _succeededOutput.expression.toString(),
        'REVIEWER': Github.repositoryOwner.toString(),
      }),
      run: r'''
set -euo pipefail
if [ "$SUCCEEDED" = true ]; then
  what="The automatic merge failed"
else
  what="CI failed"
fi
gh pr comment "$PR" --repo "$GITHUB_REPOSITORY" \
  --body "@$REVIEWER $what: $GITHUB_SERVER_URL/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID"
''',
    );
  }
}
