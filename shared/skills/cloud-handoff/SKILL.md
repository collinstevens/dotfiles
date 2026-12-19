---
name: cloud-handoff
description: "Hand a task that can run on its own to a new Claude Code cloud session, started with `claude --cloud` in a new terminal window. Use when the user runs /cloud-handoff <task>, or asks to hand off, offload, or send a task to the cloud. Not for subagents or scheduled tasks."
argument-hint: "[--model <model>] [--effort <level>] <task>"
---

# Cloud handoff

Start a new Claude Code session in the cloud for a task that doesn't need this session. `claude --cloud "<prompt>"` creates the session immediately, with no scheduled task involved. It refuses to run without an interactive terminal, so a tool shell can't run it directly. Open a new terminal window that runs it instead.

The cloud session doesn't report back here. Its result stays in the cloud session, so ask it for an outcome the user can see there or on GitHub, such as a PR, a comment, or a final report.

## 1. Pin down the task

- The session runs on Opus 5.5 (`claude-opus-5-5`) at `medium` effort. If the argument includes `--model` or `--effort`, or the user names a model or effort level in words, use those instead and remove them from the task.
- The task is the rest of the skill's argument. If it is empty, use the task the user just pointed at in the conversation. If there is none, ask for one.
- Pick the repository the session works in. Default to the current repository's root. If the task belongs to another repository, use that repository's local clone. If there is no clone, ask.

## 2. Check what the cloud can reach

The cloud session clones the repository from GitHub. It has none of this machine's state.

- Run `git status -sb` and `git log --oneline @{u}..` in the repository. If the task depends on uncommitted or unpushed work, stop and ask whether to push a branch first. Never push without approval.
- The session has `gh`, signed in to GitHub. It has no Azure, AWS, or Temporal Cloud login, no local secrets, and no local MCP servers. If the task needs one of these, say so and ask before handing off.

## 3. Write the prompt

The cloud session starts with no context, so the prompt is its whole brief. Write it so the session never has to guess:

- The goal and what done looks like.
- The repository, the base branch, and the branch to work on, if any.
- Full URLs for every related issue, PR, run, and doc.
- What you already know or have ruled out, so the session doesn't repeat that work.
- The deliverable: open a PR, comment on an issue, or only report. If the deliverable is a PR, include the branch prefix and commit conventions from the user's instructions.
- What the session must not do, such as merging, pushing to the default branch, or applying infrastructure.

Write the prompt to a file in the scratchpad directory. Passing it through a file keeps quotes and newlines intact.

Choose a short display name of up to 60 characters that says what the session does, such as `PR 921 status` or `fix(proxy): retry on 503`. `--name` names the cloud session.

## 4. Start the session

On Windows, from the PowerShell tool:

```powershell
Start-Process wt -ArgumentList '-d', '"<repo-root>"', 'pwsh', '-File', '"<skill-dir>\scripts\launch.ps1"', '-PromptFile', '"<prompt-file>"', '-Name', '"<name>"'
```

`<skill-dir>` is this skill's directory. The launcher passes `--model claude-opus-5-5 --effort medium`. To override them, add `'-Model', '<model>'` or `'-Effort', '<level>'` to the argument list. Any other arguments after those pass straight to `claude`. The window closes when `claude` exits. If it fails, the launcher waits for Enter so the error stays readable.

On macOS or Linux, inside tmux:

```sh
tmux new-window -c "<repo-root>" "claude --cloud \"\$(cat '<prompt-file>')\" --name '<name>' --model claude-opus-5-5 --effort medium || { echo 'Press Enter to close'; read _; }"
```

Outside tmux on macOS, run the same command in a new window through `osascript -e 'tell application "Terminal" to do script "..."'`.

## 5. Report

Tell the user, in a few lines:

- The window opened, with the session name, the repository, the model, and the effort level.
- A one-line summary of what you asked the session to do and deliver.
- That the session is at https://claude.ai/code under that name.

You can't see the window, so never say the session started. If the user reports an error from the window, read it and fix the launch.
