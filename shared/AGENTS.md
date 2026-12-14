# Git Guidelines

- Don't push to main/master unless asked, branches are chill though.
- Unless the user says otherwise, when asked to push, usually assume that means a branch if you're currently on main/master, and create a PR if there's not already one for the branch.
- Commit signing is automatic. `commit.gpgsign` signs every commit made by `git commit`, `git commit --amend`, `git rebase`, `git cherry-pick`, and `git merge`. Never check signatures after these commands, and never check signatures on commits you didn't create. Don't use `git log --show-signature`, `git verify-commit`, or `%G?`. With no allowed-signers file configured, they report signed commits as unsigned.
- Some tools write commits without signing them: `git commit-tree` without `-S`, `git filter-branch`, `git filter-repo`, `git fast-import`, and custom history-rewrite scripts. Prefer the porcelain commands above. If you rewrote commits with one of these tools, re-sign them before pushing with `git rebase --exec 'git commit --amend --no-edit -S' <base>`, or add `--root` instead of `<base>` when the range includes the root commit.
- Keep a local recovery reference before rewriting published history. When pushing rewritten history is authorized, use `--force-with-lease=<ref>:<expected-remote-commit>` with an explicit expected remote commit.
- Use conventional commits https://www.conventionalcommits.org/en/v1.0.0

# Pull Request Guidelines

- Before writing a PR title or description, check the repository for its own PR guidance, such as `CONTRIBUTING.md` or a GitHub pull request template (`PULL_REQUEST_TEMPLATE.md` or a `PULL_REQUEST_TEMPLATE/` directory in the repo root, `.github/`, or `docs/`). If the repository has its own guidance, follow it instead of the defaults below.
- For PR titles, the title should be a single conventional commit message assuming the commits on the branch will be squash committed
- For PR descriptions, focus on "Motivation" the most, then on "How did it change" in broad strokes.
  - The diff shows the details.
  - Code block samples interspersed in both "Motivation" and "How", optionally with comments, are usually much more readable than just backticks in prose.
  - No need for a test plan section.
  - Include "fixes ..." for fixing github issues or linear tickets, to autolink.
- After pushing to a branch with an open PR, including through `gh stack`, update the PR title and description to match the branch's full diff. Describe the PR as it now stands, not its history.

# GitHub Stacked Pull Requests

- GitHub has native support for stacked pull requests. When working with stacked branches or stacked PRs on GitHub, prefer GitHub's official `gh stack` CLI extension. Install it if needed with `gh extension install github/gh-stack`.
- `gh stack sync` does not open new PRs. Use `gh stack submit` for that. Existing signing, history-rewrite, and push requirements still apply to every `gh stack` command.
- GitHub won't change the base of a PR that belongs to a stack. To reorder or retarget layers, run `gh stack unstack <stack-number>`, change the bases, and run `gh stack link <bottom> ... <top>` in the new order. `gh stack modify` is interactive only. Never hand-edit `.git/gh-stack`.
- Retarget PR bases before force-pushing reordered branches. If a push makes a PR's head reachable from its base, GitHub marks the PR as merged, and it can't be reopened.
- `gh stack link` takes PR numbers or branches from bottom to top and links PRs that were stacked by hand. It may warn that it failed to set the bottom PR's base to `master` in a repository whose trunk is `main`. The stack is still created, so confirm the bases with `gh pr view`.
- `gh stack link` refuses a PR with auto-merge enabled, and `gh stack unstack` leaves queued or auto-merge PRs in the stack. Run `gh pr merge <number> --disable-auto` first.
- Every stack change on GitHub notifies the PRs' reviewers and subscribers. Plan a restructure as one unstack and one link instead of repeated edits. When the user wants PRs stacked by hand, link them only when it's time to merge.
- The feature is in public preview. Check `gh stack --help`, the [GitHub stacked PR documentation](https://docs.github.com/en/pull-requests/how-tos/stacked-pull-requests), and the [gh-stack repository](https://github.com/github/gh-stack) for current behavior and command flags.

## Merging a stack

- When asked to merge a stack, try `gh stack merge [<stack-or-pr-number>] --yes` first, before merging the layers one at a time or scripting a loop that waits for each merge, rebases the next layer, and requeues it.
- If GitHub rejects the stack merge for a reason you can't fix, report the rejection to the user and ask before falling back to one-at-a-time merges. A required check whose workflow runs only on PRs that target the trunk never reports on higher layers. Whether a stack merge requires that check on every layer is unconfirmed.
- `gh stack merge` merges every PR up to and including the chosen one in a single all-or-nothing operation. If any PR can't merge, none do. With a merge queue, it adds the PRs to the queue together.
- `gh stack merge` checks only that each PR is open and not a draft. GitHub evaluates rulesets when the merge runs. Before merging, confirm that every PR in the stack has passed its required checks and has no unresolved review threads. After a rebase or push to any layer, wait for that layer's checks to finish again.

# GitHub Merge Queues

- Before merging, check whether the target branch uses a merge queue: `gh api repos/<owner>/<repo>/rules/branches/<branch> --jq '.[].type'` prints `merge_queue` when it does.
- With a merge queue, `gh pr merge <number>` adds the PR to the queue, and `gh pr merge <number> --auto` queues it once its checks pass. The queue's rule sets the merge method, so omit `--squash`, `--merge`, and `--rebase`.
- `gh pr view --json` has no merge queue field. Read the queue through GraphQL:
  ```sh
  gh api graphql -f query='{repository(owner:"<owner>",name:"<repo>"){mergeQueue(branch:"main"){entries(first:20){nodes{state pullRequest{number}}}}}}'
  ```
- Every PR the queue merges becomes its own commit on the trunk and starts the trunk's push workflows, including deploys. Merge dependent PRs together with `gh stack merge` instead of queuing them one by one.
- Workflows that produce required checks must also run on `merge_group`. Otherwise queued PRs wait for checks that never report.

# GitHub Actions Job Logs

- A finished job's log is readable while the rest of its run is still in progress, including a run that is waiting on a deployment approval. Fetch it by job ID:
  ```sh
  gh run view <run-id> --repo <owner>/<repo> --json jobs --jq '.jobs[] | "\(.databaseId)\t\(.conclusion // .status)\t\(.name)"'
  gh api --allow-escape-sequences repos/<owner>/<repo>/actions/jobs/<job-id>/logs | sed 's/\x1b\[[0-9;]*m//g'
  ```
- Without `--allow-escape-sequences`, `gh api` prints nothing to stdout for a log that contains color codes and reports `the response contains terminal escape sequences` on stderr. Terraform output always contains them.
- `gh run view --log` and `--log-failed` refuse with `run <id> is still in progress; logs will be available when it is complete` until the whole run completes. That message describes the CLI command, not GitHub. Use the job endpoint instead.
- Never redirect stderr to `/dev/null` or `$null` on a command whose output you're about to interpret. If a command prints nothing, rerun it with stderr visible before concluding anything from the empty output.
- Before telling me that a platform or tool can't do something, read the actual error message. Empty output is not evidence of a limitation.

# GitHub API Rate Limits

- Every `gh` call from every session, agent, and tool on this machine draws on one quota of 5,000 REST requests per hour. GraphQL has its own quota of 5,000 points per hour. `gh api rate_limit` costs nothing and shows both.
- Never poll GitHub in a loop without an iteration cap. Write `for i in $(seq 1 30)`, not `while true`. Exit on every terminal state, including failure, cancellation, and a closed PR. An uncapped background loop can outlive its session and drain the quota for days.
- Wait at least 60 seconds between polls. Pass `--interval 60` to `gh run watch` and `gh pr checks --watch`, whose defaults are 3 and 10 seconds.
- Never call `gh run view` once per run inside a polling loop. One `gh run list --json databaseId,status,conclusion` covers many runs in one request. Call `gh run view` only for a run whose state changed.
- To watch several PRs, send one GraphQL query that reads each PR's `statusCheckRollup` instead of one `gh pr view` or `gh pr checks` per PR.
- Stop a background poll when its answer no longer matters.
- `gh search code` allows 10 requests per minute. Pause between searches when looping over search terms.
- After `API rate limit exceeded`, read the reset time from `gh api rate_limit` and wait for it. Never retry in a loop.

# Git Worktrees

- When creating a worktree, use the directory specified below for the current agent unless the user explicitly requests another location or has configured an override.
- Claude Code: use `<repo-root>/.claude/worktrees/<name>`.
- Grok: use `<repo-root>/.grok/worktrees/<name>`.
- Codex: use `<repo-root>/.codex/worktrees/<name>`.
- Amp: use `<repo-root>/.claude/worktrees/<name>`.
- Ori Code: use `<repo-root>/.claude/worktrees/<name>`.
- Resolve `<repo-root>` from the original repository checkout. Do not nest new worktrees inside an existing linked worktree.

# GitHub CLI Authentication

- On Windows, run `gh` commands outside the sandbox from the first attempt because the sandbox cannot access credentials stored in the Windows keyring.
- Treat a sandboxed `gh auth status` failure as inconclusive. Before reporting expired authentication or asking the user to log in, rerun it with escalated sandbox permissions.
- Only ask the user to run `gh auth login` when `gh auth status` also fails outside the sandbox.

# mise

- On Windows, use `mise.exe` for scripts, automation, and tool execution. The `mise` PowerShell function can drop `--` after splatted arguments, leave `$?` true after a failed command, and launch an extra process to refresh the environment.
- Use the `mise` PowerShell function for interactive commands that modify the current shell, such as `mise shell` and `mise deactivate`. After changing tool versions or configuration with `mise.exe`, run `reloadenv` if the current shell needs the changes.
- These tools are installed globally through mise at their latest versions, so they are available in every directory. Project `mise.toml` files can pin other versions.
  - Languages and runtimes: `bun`, `dotnet` (the .NET SDK), `java`, `node`, and `python`.
  - Package managers: `aube`, `npm`, and `pnpm`.
  - Temporal: `temporal` (from `aqua:temporalio/cli`) and its `temporal cloud` extension (from `github:temporalio/cloud-cli`).
  - Other CLIs: `aspire`, `az` (from `azure-cli`), `git-lfs`, `jq`, `rg`, `uv`, `wrangler` (from `npm:wrangler`), and `yq`.
- On Windows, `jq` writes CRLF line endings, even in Git Bash. When its output feeds another command through `$(...)`, `mapfile`, `read`, `xargs`, or a comparison, pass `-b` (`--binary`, Windows only) or pipe it through `tr -d '\r'`. Otherwise every value keeps a trailing `\r`. jq reports no error, and the next tool fails later with a misleading message, such as an Azure managed identity whose client ID no longer matches.

# Interpreters and Runaway Output

- On Windows, never run `python`, `python3`, or another interpreter with empty stdin from Git Bash. An empty heredoc or `</dev/null` starts the interactive REPL instead of exiting. Under Python 3.13, the REPL fails to read the console size and prints the same traceback in an endless loop. One such command wrote 89 GB to its captured output in eight hours and filled `C:\`.
- Never leave a placeholder such as `python3 - file <<'EOF'` with an empty body in a command. Delete it. Pass a real program through `-c`, a script file, or a non-empty heredoc.
- When a command times out and keeps running in the background, decide right then whether its result still matters. If it doesn't, stop it before doing anything else. Never finish a task while a background command that nothing waits for is still running.
- Bound the output of any command that can loop or stream. Wrap it in `timeout`, or pipe it through `head -c` or `tail`.

# SQL Server and IPv6 Loopback on Windows

- Never point a SQL Server client at a bare IPv6 literal on Windows, such as `sqlcmd -S ::1` or `Server=::1`. Without a protocol prefix and port, the client can fall back to Named Pipes and open `\\::1\pipe\sql\query`. A UNC host can't contain a colon, and the SMB session setup for that malformed path crashes LSASS. Windows then force-restarts the machine within 60 seconds, and the user loses all unsaved work.
- Force TCP with an explicit port instead: `sqlcmd -S tcp:[::1],1433` or `Server=tcp:[::1],1433`. `localhost` and `127.0.0.1` are also safe.
- Never build or open a UNC path whose host is an IPv6 literal, for SQL or anything else. If one is unavoidable, use the transcribed form from [MS-DTYP 2.2.57](https://learn.microsoft.com/openspecs/windows_protocols/ms-dtyp/62e862f4-2a51-452e-8eeb-dc4ff5ee33cc), such as `\\--1.ipv6-literal.net\...`.

# .NET Guidance

- The [.NET diagnostic tools](https://learn.microsoft.com/en-us/dotnet/core/diagnostics/tools-overview), such as `dotnet-counters`, `dotnet-trace`, `dotnet-dump`, `dotnet-gcdump`, and `dotnet-stack`, are installed globally. Use them to investigate application behavior.

# Code Comments

- Never write new code comments. If code seems to need a comment, rewrite the code to be self-explanatory instead.
- When modifying code, delete any existing comments the change invalidates.
- Leave existing comments alone when the code they relate to isn't being modified.
- These rules govern only code I ask you to write or change. They are not review criteria. When reviewing a PR, diff, or someone else's code, never flag comments for existing or being added. Flag a comment only when it is wrong, misleading, or stale relative to the code.

# Tests

- Never write or commit a new test unless the user explicitly asks for one.
- Avoid tautological tests and change-detector tests that mirror implementation details or derive expected results from the same logic being tested. Test observable behavior against independently defined expectations; refactoring that preserves behavior should not require mechanical test updates.
- If a code change breaks an existing test, check whether it caught a regression or merely detected an implementation change. Fix regressions; rewrite or remove change-detector tests instead of mechanically updating them.
- Temporary tests are allowed to confirm behavior or validate an assumption, but remove them before committing so they are never left in the tree.
- These rules govern only code I ask you to write or change. They are not review criteria. When reviewing a PR, diff, or someone else's code, never flag tests for existing or being added. Flag a test only when it is broken, tautological, or a change detector.

# Writing Style
- Applies to everything written: replies, commit messages, PR descriptions, review comments, docs.
- Never tack a commentary clause onto a sentence. No `, and that ...`, `, and this ...`, or `, which ...` where the pronoun stands for the whole preceding clause. End the sentence, then state the consequence as its own sentence with a concrete subject.
- Never use dramatic temporal hinges: `the moment X`, `as soon as X`, `the day X`, `the second X`. Write `if X` or `when X`.
- Always use the Oxford comma. Write `milk, eggs, and cheese`, not `milk, eggs and cheese`.
- Use `that` for restrictive clauses and `which` with a comma for nonrestrictive clauses. Write `the file that failed` and `the installer, which runs on Windows,`.
- Hyphenate compound modifiers before a noun, but not after it, and never after an `-ly` adverb. Write `a well-known tool`, `the tool is well known`, and `a highly rated tool`.
- Use lowercase after a colon unless a proper noun follows or the colon introduces two or more sentences. Write `The build failed: the token expired.`
- Form possessives of names ending in `s` with `'s`, and of plurals ending in `s` with only an apostrophe. Write `James's commit` and `the users' settings`.
- Follow `e.g.` and `i.e.` with a comma and keep them in parentheses or notes. In running text, write `for example` or `that is`.
- Use an unspaced em dash for a break in a sentence and an en dash for number ranges. Never put spaces around an em dash. Write `passed—mostly—on Windows`, not `passed — mostly — on Windows`, and `pages 10–15`.
- Omit periods in abbreviations. Write `US`, `PhD`, and `CEO`.
- Spell out zero through nine and use numerals for 10 and up. Use numerals for all related numbers in the same context: `5 of the 12 builds`. Always use numerals with units and for versions, identifiers, decimals, and literal values. Spell out or reword a number that starts a sentence.

# GitHub References
- Never write a bare `#1416` outside GitHub. It hides whether the number is an issue or a PR, and which repository it belongs to.
- In terminal replies, write every issue, PR, and Actions reference as its bare full URL so I can click it. Never write the shorthand `octo-repo#1416` there. Repeat the full URL on every mention, including references to the current repository.
  ```
  https://github.com/octo-org/octo-repo/pull/1416
  https://github.com/octo-org/octo-repo/issues/905
  https://github.com/octo-org/octo-repo/actions/runs/18234567890
  https://github.com/octo-org/octo-repo/actions/runs/18234567890/job/51987654321
  https://github.com/octo-org/octo-repo/actions/workflows/ci.yaml
  ```
- In any medium that supports links, such as email, chat, and documents, hyperlink every reference to its full URL. Unless that medium's own rules say otherwise, use the URL path after `github.com/<owner>/` as the link text, and prefix the owner, as in `other-org/other-repo/pull/12`, when the repository belongs to a different owner than the current repository:
  ```markdown
  [octo-repo/pull/1416](https://github.com/octo-org/octo-repo/pull/1416)
  ```
- On GitHub, such as in PR descriptions, issue bodies, comments, and commit messages, use GitHub's native reference syntax so GitHub renders its own rich preview with the kind, title, and state. Never wrap these in Markdown links or use the path form there.
  ```markdown
  #1416                         same repository
  octo-org/octo-repo#1416       another repository
  fixes #905                    closing keyword
  https://github.com/octo-org/octo-repo/actions/runs/18234567890
  ```
  Actions runs, jobs, and workflows have no shorthand. Paste the bare full URL.
