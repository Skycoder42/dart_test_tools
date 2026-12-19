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
  static final _checkReasonsOutput = _checkStepId.output('reasons');
  static const _statusStepId = StepId('status');
  static final _readyOutput = _statusStepId.output('ready');
  static final _statusReasonsOutput = _statusStepId.output('reasons');
  static const _mergeStepId = StepId('merge');
  static const _branchStepId = StepId('branch');
  static final _branchDeletedOutput = _branchStepId.output('deleted');
  static final _branchReasonOutput = _branchStepId.output('reason');

  static const _pullRequest = Expression('github.event.pull_request');
  static final _mergeOutcome = Expression('steps.$_mergeStepId.outcome');

  // All values reach the scripts via env, never interpolated into them.
  static final _ghEnv = {
    'GH_TOKEN': Github.token.toString(),
    'PR': _pullRequest.property('number').toString(),
  };
  static final _headShaEnv = {
    'HEAD_SHA': _pullRequest.property('head').property('sha').toString(),
  };
  static final _branchEnv = {
    'BRANCH': _pullRequest.property('head').property('ref').toString(),
  };

  @override
  Iterable<Step> build() sync* {
    final succeeded = _succeededOutput.expression.eq(const .literal('true'));
    final ready = _readyOutput.expression.eq(const .literal('true'));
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
          r'''
set -euo pipefail
reasons=$(jq -r '
  if length == 0 then
    "No CI jobs were passed via needs"
  else
    to_entries[]
    | select(.value.result != "success" and .value.result != "skipped")
    | "Job \(.key) did not succeed: \(.value.result)"
  end' <<< "$NEEDS")
if [ -z "$reasons" ]; then
  succeeded=true
else
  succeeded=false
  sed 's/^/::error::/' <<< "$reasons"
fi
'''
          '${_succeededOutput.bashSetter(r'$succeeded')}\n'
          '${_checkReasonsOutput.bashSetterMultiLine(r'$reasons')}',
    );

    final setStatusReasons = _statusReasonsOutput.bashSetterMultiLine(
      r'''printf '%s\n' "${failed[@]}"''',
      isCommand: true,
    );

    // The needs context only covers the jobs of the calling workflow. Other
    // checks of the head commit (commit statuses like renovate/stability-days,
    // checks of other workflows or apps) and the merge state of the pull
    // request are checked here. Anything not yet finished blocks the merge.
    //
    // mergeStateStatus is only used for BEHIND: BLOCKED and UNSTABLE are also
    // caused by the still running checks of this very workflow run, and
    // BLOCKED by a requested review. Reviews are requested only to notify the
    // reviewer, so a pending review is ignored - only requested changes block
    // the merge.
    yield Step.run(
      id: _statusStepId,
      name: 'Check merge status',
      ifExpression: succeeded,
      env: Env({..._ghEnv, ..._headShaEnv}),
      run:
          r'''
set -euo pipefail
failed=()

pr=$(gh pr view "$PR" --repo "$GITHUB_REPOSITORY" \
  --json headRefOid,isDraft,mergeable,mergeStateStatus,reviewDecision)
head=$(jq -r .headRefOid <<< "$pr")
if [ "$head" != "$HEAD_SHA" ]; then
  failed+=("The head of the pull request moved to $head")
fi
if [ "$(jq -r .isDraft <<< "$pr")" = true ]; then
  failed+=("The pull request is a draft")
fi
case "$(jq -r .mergeable <<< "$pr")" in
  MERGEABLE) ;;
  CONFLICTING) failed+=("The pull request has merge conflicts") ;;
  *) failed+=("GitHub has not yet determined whether the pull request has merge conflicts") ;;
esac
if [ "$(jq -r .mergeStateStatus <<< "$pr")" = BEHIND ]; then
  failed+=("The branch is out of date with its base branch")
fi
if [ "$(jq -r .reviewDecision <<< "$pr")" = CHANGES_REQUESTED ]; then
  failed+=("Changes were requested in a review")
fi

checks=$(gh pr checks "$PR" --repo "$GITHUB_REPOSITORY" --json name,bucket,link)
while IFS=$'\t' read -r bucket name; do
  case "$bucket" in
    pass|skipping) ;;
    *) failed+=("Check $name did not succeed: $bucket") ;;
  esac
done < <(jq -r --arg own_run "/actions/runs/$GITHUB_RUN_ID/" \
  '[.[] | select(.link | contains($own_run) | not) | [.bucket, .name]] | unique[] | @tsv' \
  <<< "$checks")

if [ "${#failed[@]}" -gt 0 ]; then
  printf '::error::%s\n' "${failed[@]}"
  ready=false
else
  ready=true
fi
'''
          '${_readyOutput.bashSetter(r'$ready')}\n'
          '$setStatusReasons',
    );

    // Pinning the head SHA merges only the commit whose CI run was approved.
    // If Renovate or Dependabot pushed in between, GitHub refuses the merge.
    yield Step.run(
      id: _mergeStepId,
      name: 'Merge pull request',
      ifExpression: succeeded & ready,
      env: Env({
        ..._ghEnv,
        ..._headShaEnv,
        'MERGE_METHOD': config.mergeMethod.toString(),
      }),
      run:
          r'gh pr merge "$PR" --repo "$GITHUB_REPOSITORY" --"$MERGE_METHOD" '
          r'--delete-branch --match-head-commit "$HEAD_SHA"',
    );

    // gh pr merge treats every 422 of the branch deletion as "already
    // deleted" and prints nothing without a terminal, so a deletion forbidden
    // by e.g. a branch ruleset goes unnoticed. A surviving branch is reused by
    // Renovate for its next pull request, so it is verified here. This never
    // fails the job - the reviewer is notified instead.
    yield Step.run(
      id: _branchStepId,
      name: 'Check branch deletion',
      ifExpression: succeeded & _mergeOutcome.eq(const .literal('success')),
      env: Env({'GH_TOKEN': Github.token.toString(), ..._branchEnv}),
      run:
          r'''
set -uo pipefail
reason=
gh_error=$(mktemp)
# git/ref (singular) only matches the exact ref, never a prefix of it
if sha=$(gh api "repos/$GITHUB_REPOSITORY/git/ref/heads/$BRANCH" --jq .object.sha 2> "$gh_error"); then
  deleted=false
  reason="The branch $BRANCH still exists (at $sha) after the merge"
elif grep -q 'HTTP 404' "$gh_error"; then
  deleted=true
else
  deleted=false
  reason="Could not verify that the branch $BRANCH was deleted: $(tr '\n' ' ' < "$gh_error")"
fi
rm -f "$gh_error"
if [ "$deleted" = false ]; then
  echo "::warning::$reason"
fi
'''
          '${_branchDeletedOutput.bashSetter(r'$deleted')}\n'
          '${_branchReasonOutput.bashSetter(r'$reason')}',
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
          (_succeededOutput.expression.ne(const .literal('true')) |
                  _readyOutput.expression.ne(const .literal('true')) |
                  mergeFailed |
                  _branchDeletedOutput.expression.eq(const .literal('false')))
              .parenthesized,
      env: Env({
        ..._ghEnv,
        'CHECK_REASONS': _checkReasonsOutput.expression.toString(),
        'STATUS_REASONS': _statusReasonsOutput.expression.toString(),
        'MERGE_OUTCOME': _mergeOutcome.toString(),
        'BRANCH_REASON': _branchReasonOutput.expression.toString(),
        'REVIEWER': Github.repositoryOwner.toString(),
      }),
      run: r'''
set -euo pipefail
reasons=()
while IFS= read -r reason; do
  if [ -n "$reason" ]; then
    reasons+=("$reason")
  fi
done <<< "$CHECK_REASONS"$'\n'"$STATUS_REASONS"$'\n'"$BRANCH_REASON"
if [ "$MERGE_OUTCOME" = failure ]; then
  reasons+=("Merging the pull request failed")
fi
if [ "${#reasons[@]}" -eq 0 ]; then
  reasons+=("A step of the finish job failed unexpectedly")
fi
body="@$REVIEWER The automatic merge failed. Reasons:
$(printf -- '- %s\n' "${reasons[@]}")

Check out $GITHUB_SERVER_URL/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID for more details."
gh pr comment "$PR" --repo "$GITHUB_REPOSITORY" --body "$body"
''',
    );
  }
}
