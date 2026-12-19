---
name: suggest-rename
description: "Suggest a name for the current session that fits on one line in the Claude desktop app's session sidebar, ready to paste as /rename."
disable-model-invocation: true
---

# Session name

Pick a short name for this session and give it as a `/rename` command that the user can paste. `/rename` is a built-in command, so only the user can run it. Never try to run it yourself.

## Fit the sidebar

The desktop app's sidebar truncates a title with an ellipsis instead of wrapping it. A row also gives up width on the right for status icons, such as a pull request or cloud icon, and for the `...` menu on hover. Budget for the narrowest case:

- Aim for 25–40 characters. Never exceed 45.
- Capitals and wide letters such as `M` and `W` take more room than lowercase. Shorten a name that is mostly capitals or identifiers toward 35.
- Count the characters of the name before giving it. Do not estimate.

## Choose the words

The sidebar already shows the session's status (`Working`, `Idle`) and its repository or environment on the second line. A name repeats neither. It says what the session is for, so the user can find it among a dozen others.

- Lead with the distinctive noun: the system, feature, alert, or PR the work is about. Put the verb after it or drop it. `Worker readiness alert fix` scans faster than `Fixing the alert that fires when...`.
- Name the outcome the session exists to reach, not the step it is on now. Read the whole conversation, not only the last few turns. A session that started as a fix and is now watching a deploy is still about the fix.
- Keep one identifier when the user would search for it, such as `PR 374` or an issue number. Drop long resource names, run IDs, and branch prefixes such as `feature/`.
- Use sentence case with spaces. Avoid kebab-case and snake_case, which read as branch names and wrap badly in other views.
- Use only plain characters that the user can type. Skip arrows, emoji, and quotation marks.
- Skip filler such as `Session`, `Work on`, `Task`, `Claude`, and the repository name.

## Reply

Reply with exactly one line, the command, in a code block so the user can copy it:

```text
/rename Worker readiness alert fix (PR 374)
```

Output nothing else: no alternatives, character counts, explanation, or preamble.
