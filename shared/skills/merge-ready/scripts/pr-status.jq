def clip: if length > 400 then .[0:400] + "..." else . end;

def check_bucket:
  if .__typename == "CheckRun" then
    if .status != "COMPLETED" then "pending"
    elif (.conclusion | IN("SUCCESS", "NEUTRAL", "SKIPPED")) then "pass"
    else "fail" end
  else
    if .state == "SUCCESS" then "pass"
    elif (.state | IN("PENDING", "EXPECTED")) then "pending"
    else "fail" end
  end;

.data.repository.pullRequest as $pr
| ($pr.commits.nodes[0].commit) as $head
| [($head.statusCheckRollup.contexts.nodes // [])[]
    | {
        name: (if .__typename == "CheckRun" then ((.checkSuite.workflowRun.workflow.name // "") as $w | if $w == "" then .name else "\($w) / \(.name)" end) else .context end),
        bucket: check_bucket,
        result: (if .__typename == "CheckRun" then (.conclusion // .status) else .state end),
        link: (if .__typename == "CheckRun" then .detailsUrl else .targetUrl end)
      }] as $checks
| [$pr.reviewThreads.nodes[] | select(.isResolved | not)
    | {
        id,
        path,
        line,
        outdated: .isOutdated,
        comments: [.comments.nodes[] | {id: .databaseId, author: (.author.login // "ghost"), createdAt, url, body: (.body | clip)}]
      }] as $threads
| [$pr.reviewRequests.nodes[].requestedReviewer
    | {type: .__typename, name: (.login // .slug)}] as $requested
| [$pr.latestOpinionatedReviews.nodes[] | {author: (.author.login // "ghost"), state, submittedAt}] as $reviews
| [$pr.comments.nodes[] | select(.createdAt >= $head.committedDate)
    | {author: (.author.login // "ghost"), createdAt, url, body: (.body | clip)}] as $comments
| ([$checks[] | select(.bucket == "fail")]) as $failing
| ([$checks[] | select(.bucket == "pending")]) as $pending
| ([$requested[] | select(.type == "Bot")]) as $pendingBots
| {
    url: $pr.url,
    state: $pr.state,
    draft: $pr.isDraft,
    head: {branch: $pr.headRefName, sha: $pr.headRefOid, committedAt: $head.committedDate},
    base: $pr.baseRefName,
    mergeable: $pr.mergeable,
    mergeStateStatus: $pr.mergeStateStatus,
    reviewDecision: $pr.reviewDecision,
    checks: {
      total: ($checks | length),
      passed: ([$checks[] | select(.bucket == "pass")] | length),
      failing: $failing,
      pending: [$pending[] | .name]
    },
    reviewRequests: $requested,
    reviews: $reviews,
    unresolvedThreads: $threads,
    commentsSinceHeadCommit: $comments,
    blockers: (
      [
        (if $pr.state != "OPEN" then "pr-\($pr.state | ascii_downcase)" else empty end),
        (if $pr.isDraft then "draft" else empty end),
        (if $pr.mergeable == "CONFLICTING" or $pr.mergeStateStatus == "DIRTY" then "merge-conflict" else empty end),
        (if $pr.mergeStateStatus == "BEHIND" then "behind-base" else empty end),
        (if ($failing | length) > 0 then "failing-checks" else empty end),
        (if ($pending | length) > 0 then "pending-checks" else empty end),
        (if ($threads | length) > 0 then "unresolved-threads" else empty end),
        (if $pr.reviewDecision == "CHANGES_REQUESTED" then "changes-requested" else empty end),
        (if ($pendingBots | length) > 0 then "bot-review-pending" else empty end),
        (if $pr.mergeable == "UNKNOWN" or $pr.mergeStateStatus == "UNKNOWN" then "mergeability-unknown" else empty end),
        (if $pr.mergeStateStatus == "BLOCKED" and $pr.reviewDecision != "REVIEW_REQUIRED"
            and ($failing | length) == 0 and ($pending | length) == 0 and ($threads | length) == 0
          then "blocked-by-unreported-rule" else empty end)
      ]
    )
  }
| .settled = (.state != "OPEN" or (.blockers | map(select(IN("pending-checks", "bot-review-pending", "mergeability-unknown"))) | length) == 0)
| .ready = ((.blockers | length) == 0)
