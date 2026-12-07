# Git Guidelines

- Don't push to main/master unless asked, branches are chill though.
- Unless the user says otherwise, when asked to push, usually assume that means a branch if you're currently on main/master, and create a PR if there's not already one for the branch.
- Commit signing is automatic. `commit.gpgsign` signs every commit made by `git commit`, `git commit --amend`, `git rebase`, `git cherry-pick`, and `git merge`. Never check signatures after these commands, and never check signatures on commits you didn't create.
- Some tools write commits without signing them: `git commit-tree` without `-S`, `git filter-branch`, `git filter-repo`, `git fast-import`, and custom history-rewrite scripts. Prefer the porcelain commands above. If you rewrote commits with one of these tools, list any unsigned commits in the rewritten range before pushing. The check reads the signature header and skips verification, so it needs no allowed-signers file:
  ```sh
  git rev-list <base>..HEAD | while read c; do git cat-file -p "$c" | grep -q '^gpgsig' || echo "$c"; done
  ```
  No output means every rewritten commit is signed. Re-sign any listed commit with `git rebase --exec 'git commit --amend --no-edit -S' <base>`, or add `--root` instead of `<base>` when the range includes the root commit. Don't use `git log --show-signature`, `git verify-commit`, or `%G?` for this check. Their output comes from verification and reports signed commits as unsigned when no allowed-signers file is configured.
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

# GitHub Stacked Pull Requests

- GitHub has native support for stacked pull requests. When working with stacked branches or stacked PRs on GitHub, prefer GitHub's official `gh stack` CLI extension. Install it if needed with `gh extension install github/gh-stack`.
- A stack is an ordered chain of dependent PRs: the bottom PR targets the trunk branch, and each higher PR targets the branch below it. GitHub links the PRs as a stack and shows the diff for each layer. All branches must be in the same repository; cross-fork stacks are unsupported.
- Use `gh stack init [branches...]` to create a stack or adopt existing branches, `gh stack add <branch>` to add a layer, and `gh stack checkout` / `view` / `up` / `down` to inspect and navigate stacks. `gh stack modify` interactively restructures layers.
- `gh stack submit` pushes branches and creates or updates PRs and their GitHub stack. `gh stack rebase` cascades changes through dependent branches. `gh stack sync` fetches, rebases, pushes, and synchronizes PR state; it does not open new PRs. `gh stack push` only pushes branches. Existing signing, history-rewrite, and push requirements still apply.
- `gh stack merge` merges stacked PRs from the bottom up. Merging a higher layer includes the unmerged layers below it.
- The feature is in public preview. Check `gh stack --help`, the [GitHub stacked PR documentation](https://docs.github.com/en/pull-requests/how-tos/stacked-pull-requests), and the [gh-stack repository](https://github.com/github/gh-stack) for current behavior and command flags.

# Git Worktrees

- When creating a worktree, use the directory specified below for the current agent unless the user explicitly requests another location or has configured an override.
- Claude Code: use `<repo-root>/.claude/worktrees/<name>`.
- Grok: use `<repo-root>/.grok/worktrees/<name>`.
- Codex: use `<repo-root>/.codex/worktrees/<name>`.
- Amp: use `<repo-root>/.claude/worktrees/<name>`.
- Resolve `<repo-root>` from the original repository checkout. Do not nest new worktrees inside an existing linked worktree.

# GitHub CLI Authentication

- On Windows, run `gh` commands outside the sandbox from the first attempt because the sandbox cannot access credentials stored in the Windows keyring.
- Treat a sandboxed `gh auth status` failure as inconclusive. Before reporting expired authentication or asking the user to log in, rerun it with escalated sandbox permissions.
- Only ask the user to run `gh auth login` when `gh auth status` also fails outside the sandbox.

# mise

- On Windows, use `mise.exe`, not `mise`.
- These tools are installed globally through mise at their latest versions, so they are available in every directory. Project `mise.toml` files can pin other versions.
  - Languages and runtimes: `bun`, `dotnet` (the .NET SDK), `java`, `node`, and `python`.
  - Package managers: `aube`, `npm`, and `pnpm`.
  - Temporal: `temporal` (from `aqua:temporalio/cli`) and its `temporal cloud` extension (from `github:temporalio/cloud-cli`).
  - Other CLIs: `aspire`, `git-lfs`, `jq`, `rg`, `wrangler` (from `npm:wrangler`), and `yq`.
- Global tools don't update automatically. Run `mise upgrade --global` to update them.

# .NET Guidance

Use the [.NET diagnostic tools](https://learn.microsoft.com/en-us/dotnet/core/diagnostics/tools-overview) to investigate application behavior:

- [dotnet-counters](https://learn.microsoft.com/en-us/dotnet/core/diagnostics/dotnet-counters): Monitor runtime metrics such as CPU usage and exception rates for an initial performance check.
- [dotnet-coverage](https://learn.microsoft.com/en-us/dotnet/core/additional-tools/dotnet-coverage): Collect code coverage from .NET processes and merge coverage reports to identify unexercised code.
- [dotnet-debug](https://learn.microsoft.com/en-us/dotnet/core/diagnostics/dotnet-debug): Interactively inspect live CoreCLR processes and memory dumps with SOS commands. Currently unsupported on macOS.
- [dotnet-dump](https://learn.microsoft.com/en-us/dotnet/core/diagnostics/dotnet-dump): Collect process dumps and analyze managed state offline without a native debugger.
- [dotnet-gcdump](https://learn.microsoft.com/en-us/dotnet/core/diagnostics/dotnet-gcdump): Capture the managed heap of a running process to investigate object counts, sizes, and references. Collection triggers a full GC.
- [dotnet-monitor](https://learn.microsoft.com/en-us/dotnet/core/diagnostics/dotnet-monitor): Expose diagnostic collection over HTTP and collect dumps, traces, logs, and metrics on demand or through automated rules.
- [dotnet-trace](https://learn.microsoft.com/en-us/dotnet/core/diagnostics/dotnet-trace): Capture runtime events and profiling traces to investigate slow execution and performance bottlenecks.
- [dotnet-stack](https://learn.microsoft.com/en-us/dotnet/core/diagnostics/dotnet-stack): Print managed thread stacks from a running process for a quick view of what threads are doing.
- [dotnet-symbol](https://learn.microsoft.com/en-us/dotnet/core/diagnostics/dotnet-symbol): Download symbols and runtime debugging files needed to analyze dumps, including dumps from another machine.
- [dotnet-debugger-extensions](https://learn.microsoft.com/en-us/dotnet/core/diagnostics/dotnet-debugger-extensions): Install .NET extensions for LLDB or WinDbg/cdb to inspect runtime state. Includes SOS functionality and additional commands.
- [dotnet-sos](https://learn.microsoft.com/en-us/dotnet/core/diagnostics/dotnet-sos): Install the SOS extension for inspecting managed state in native debuggers. Prefer dotnet-debugger-extensions for new setups; their extension installations overwrite each other.
- [dotnet-dsrouter](https://learn.microsoft.com/en-us/dotnet/core/diagnostics/dotnet-dsrouter): Connect local diagnostic tools to .NET apps on Android, iOS, and tvOS devices or simulators. Intended for development and testing.

# Code Comments

- Never write new code comments. If code seems to need a comment, rewrite the code to be self-explanatory instead.
- When modifying code, delete any existing comments the change invalidates.
- Leave existing comments alone when the code they relate to isn't being modified.

# Tests

- Never write or commit a new test unless the user explicitly asks for one.
- Avoid tautological tests and change-detector tests that mirror implementation details or derive expected results from the same logic being tested. Test observable behavior against independently defined expectations; refactoring that preserves behavior should not require mechanical test updates.
- If a code change breaks an existing test, check whether it caught a regression or merely detected an implementation change. Fix regressions; rewrite or remove change-detector tests instead of mechanically updating them.
- Temporary tests are allowed to confirm behavior or validate an assumption, but remove them before committing so they are never left in the tree.

# Writing Style
- Applies to everything written: replies, commit messages, PR descriptions, review comments, docs.
- Never tack a commentary clause onto a sentence. No `, and that ...`, `, and this ...`, or `, which ...` where the pronoun stands for the whole preceding clause. End the sentence, then state the consequence as its own sentence with a concrete subject.
- Never use dramatic temporal hinges: `the moment X`, `as sonn as X`, `the day X`, `the second X`. Write `if X` or `when X`.
- Always use the Oxford comma. Write `milk, eggs, and cheese`, not `milk, eggs and cheese`.
- Use `that` for restrictive clauses and `which` with a comma for nonrestrictive clauses. Write `the file that failed` and `the installer, which runs on Windows,`.
- Hyphenate compound modifiers before a noun, but not after it, and never after an `-ly` adverb. Write `a well-known tool`, `the tool is well known`, and `a highly rated tool`.
- Use lowercase after a colon unless a proper noun follows or the colon introduces two or more sentences. Write `The build failed: the token expired.`
- Form possessives of names ending in `s` with `'s`, and of plurals ending in `s` with only an apostrophe. Write `James's commit` and `the users' settings`.
- Follow `e.g.` and `i.e.` with a comma and keep them in parentheses or notes. In running text, write `for example` or `that is`.
- Use an unspaced em dash for a break in a sentence and an en dash for number ranges. Write `passed—mostly—on Windows` and `pages 10–15`.
- Omit periods in abbreviations. Write `US`, `PhD`, and `CEO`.
- Spell out zero through nine and use numerals for 10 and up. Use numerals for all related numbers in the same context: `5 of the 12 builds`. Always use numerals with units and for versions, identifiers, decimals, and literal values. Spell out or reword a number that starts a sentence.

# GitHub References
- Never write a bare `#1416` outside GitHub. It hides whether the number is an issue or a PR, and which repository it belongs to.
- In terminal replies, write every issue, PR, and Actions reference as its bare full URL so I can click it. Never write the shorthand `octo-repo#1416` or the path form `octo-repo/pull/1416` there. Repeat the full URL on every mention, including references to the current repository.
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
