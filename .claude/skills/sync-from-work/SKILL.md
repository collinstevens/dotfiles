---
name: sync-from-work
description: Sync commits from the `work` remote into the public dotfiles repository by separating personal changes from work-specific ones, then re-authoring the picked ones on `master`. Use when asked to sync, upstream, or pull commits from the work remote or the work fork.
---

Most dotfile changes are made on the work machines, in the work fork. This skill brings the personal ones from `work/master` into this repository's `master`. Afterward, the user runs `/sync-from-upstream` on the work machine. That skill rebases the fork onto `master` and drops the commits that were upstreamed here, so this skill ends by writing its handoff.

Read two files first. Both are local to the machine and never committed, because this repository is public and they describe the work fork.

- `AGENTS.local.md` in the repository root holds the rules for the work fork and the identity check. Its rules win over anything here. If it is missing, stop. Nothing may be pushed without its identity check.
- `decisions.md`, next to this file, records what earlier syncs took, skipped, and why. Its rulings are settled. Never ask about them again. If it is missing, create it with `Rulings`, `Standing carry`, `Undecided`, and `History` sections, and exclude it through `.git/info/exclude`.

Arguments name commits or topics to take or skip. With arguments that already pick the commits, skip the wait in step 3.

## 1. Confirm the fetch

Never run `git fetch work`. The remote needs a password.

```sh
git status --short
git rev-parse master origin/master
git log -1 --format='%h %cr %s' work/master
git merge-base master work/master
```

- Stop if the working tree is dirty or `master` is not at `origin/master`.
- Ignore `work/backup/*`.
- If the user hasn't said that they fetched, state the age of `work/master`'s tip. Continue when the merge base is `master`'s tip. Otherwise ask the user to fetch and wait.
- If the merge base is not `master`'s tip, the work fork has not been rebased onto the current `master`. Say so. The patches may not apply cleanly, and step 4 then needs hand porting.

## 2. Classify every candidate

```sh
git cherry -v master work/master
git log --reverse --stat --date=short --format='=== %h %ad %s%n%b' master..work/master
```

Drop the commits that `git cherry` marks with `-`.

The fork carries a standing set of work commits that every rebase replays. Their hashes change with each rebase, so match them to `decisions.md` by subject. A carried commit whose diff still fits its recorded ruling keeps that ruling without a fresh review. Read the full diff of every other commit, not only its subject. Sort each one into a group:

- **Take.** Nothing in the diff or message is work-specific.
- **Entangled.** A personal change shares a commit, a file, or a hunk with work content. Say which part is personal, and recommend taking or skipping it.
- **Skip.** Work-specific as `AGENTS.local.md` and `decisions.md` define it.

A generic change that exists only because of work software is work. Skip it, however portable the code looks.

Commits that rework each other belong together. Judge and port their net result as one change, not each step.

Check three things that a subject line hides:

- A commit that looks personal can sit on top of a work commit and carry its lines as context. Search the diff with the pattern from the identity check in `AGENTS.local.md`: `git show <commit> | grep -i -E '<pattern>'`.
- A change can depend on something upstream doesn't have. Search `master` for the tool or setting it assumes before calling it personal.
- A commit can undo something that `master` added on purpose. Find the `master` commit it reverses and name it.

## 3. Report and wait

Lead with the recommendation, not the inventory. Write the report so the user can answer with a list of numbers.

- **Recommended.** Number each proposed commit on `master`. Give its conventional commit subject, the work commits it comes from, each file it adds or changes and what that does, and what is left out as work content.
- **Your call.** Changes that are a matter of taste or that need a fact only the user has, each with one question. Keep this list short. Recommend a default for each.
- **Skip.** One line per commit with its reason. Group the standing carry into a single line.

Change nothing until the user picks. An answer that only reclassifies something, such as "that tool is work", is not a pick. Record it in `decisions.md`, update the lists, and keep waiting.

## 4. Re-author the picked commits

Never `git cherry-pick`, `git rebase`, or `git am` from work history. They carry the work author identity.

For a picked commit whose whole diff is wanted, apply its patch and commit it under the personal identity, oldest first:

```sh
git diff --binary <commit>~1 <commit> | git apply --index -3
git commit -F <message-file>
```

- Reuse the original subject and body where they still fit. Rewrite a subject that is not a conventional commit. Replace the work session's `Claude-Session` trailer with this session's.
- If the commit is entangled, or the patch doesn't apply, make the change by hand on `master`'s current files and port only the personal part. Take a file that is wanted whole with `git checkout work/master -- <path>`.
- Fold the documentation that a picked commit needs into the same commit. The work fork's docs can lag its own changes, so search `AGENTS.md`, `README.md`, and the installers for what the commit adds, removes, or renames.
- Run any script a picked commit adds against a temporary home directory, never the real one. Syntax-check edited installers with `bash -n`. Don't run the installers.

Then search the whole range for work content that came along:

```sh
git diff origin/master master | grep -i -E '<pattern>|<work terms from decisions.md>'
```

## 5. Check and push

Confirm that `.git/hooks/pre-push` exists. Recreate it from the check in `AGENTS.local.md` if it is missing. Run that check exactly as `AGENTS.local.md` writes it, with its pattern, and push only when it prints nothing:

```sh
git log --format='%h %an <%ae> %cn <%ce>%n%B' origin/master..master | grep -i -E '<pattern>'
git push origin master
```

Never pass `--no-verify`.

## 6. Record the decisions

Update `decisions.md`:

- Add each new ruling on what counts as work or personal to its list.
- Add a dated entry for this sync: every new `master` commit with the work subjects it came from, every commit skipped for the first time, and anything still undecided.

## 7. Report and hand off

Report each new commit's hash and subject with the work commits it came from, every commit skipped, and anything fixed beyond the work commits.

End with a handoff for `/sync-from-upstream`, in one fenced block that the user can paste on the work machine. The work fork can't see this session, so the block must stand alone. Identify work commits by hash and subject. List every commit in `master..work/master` under one heading:

- **Drop.** The whole commit is on `master` now. Name the `master` commit. Say whether `git cherry` will mark it. It won't when the port changed even one line.
- **Reduce.** Part of the commit is on `master`. State exactly what must remain as a work-only commit, and suggest its subject.
- **Keep.** Work-only. Name the files where the rebase will conflict with the new `master` commits, and say how to resolve each conflict.
