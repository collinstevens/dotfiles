## Ori Code integrations

- Use `chrome-devtools` for the user's open Chrome tabs and `chrome-isolated` for a fresh headless browser. The isolated browser has its own profile. If the user's session is needed and attachment fails, ask them to enable remote debugging at `chrome://inspect/#remote-debugging` and accept Chrome's prompt.

## Ori Code PowerShell quoting

- On Windows, Ori Code's `run_command` shell is PowerShell 7 (`pwsh.exe`), not bash. In a PowerShell double-quoted string (`"..."`) or double-quoted here-string (`@"..."@`), `\` is literal, `` ` `` is the escape character, and `$` triggers variable expansion even after `\`. Bash-style escaping such as `` \`audit\` `` or `\${var}` corrupts Markdown with control characters, stray backslashes, and empty expansions.
- Never pass Markdown bodies inline with `--body "..."` or a double-quoted here-string (`@"..."@`) when running `gh` commands that write PR, issue, or comment text. Write the body to a file in the scratch directory with `write_file` and pass `--body-file <path>`, or assign a single-quoted PowerShell here-string (`@' ... '@`) and pass `--body $body`.
