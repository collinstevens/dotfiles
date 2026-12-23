## Overview

Personal cross-platform dotfiles for Windows (native + Windows Terminal), Linux (WSL2 + GNOME), and macOS (iTerm2 + zsh). There is no build, test, or lint step — the "product" is the set of config files plus platform installers that copy them into place.

## Machine-specific guidance

If `AGENTS.local.md` exists in the repo root, read it and follow it as machine-specific project guidance. It is excluded from Git through `.git/info/exclude` and is never committed.

`.claude/skills/sync-from-work` is a project skill, not an installed one. It brings personal changes from a private work fork of this repository into `master`. Its work-specific rules stay in `AGENTS.local.md` and in a `decisions.md` next to the skill, both excluded from Git the same way.

## Git Workflow

Commit and push changes directly to `master` for this dotfiles repository. Do not create a branch or pull request unless explicitly asked.

## Installing

Each installer also bootstraps a fresh machine, so the README documents one command per platform that downloads and runs it:

- Windows (elevated Windows PowerShell or PowerShell): `irm https://raw.githubusercontent.com/collinstevens/dotfiles/master/init-windows.ps1 | iex`
- Linux / WSL: `bash -c "$(curl -fsSL https://raw.githubusercontent.com/collinstevens/dotfiles/master/init-linux.sh)"`
- macOS: `bash -c "$(curl -fsSL https://raw.githubusercontent.com/collinstevens/dotfiles/master/init-macos.sh)"`

From an existing checkout, run `./init-windows.ps1`, `./init-linux.sh`, or `./init-macos.sh`.

Every installer must stay idempotent: a rerun on a configured machine must succeed and leave it in the same state. Guard installs with a presence check, deduplicate appended lines, and replace copied files rather than appending to them.

Each installer starts with a bootstrap section. It installs Git and the other prerequisites and creates `$HOME/.ssh/id_ed25519` without a passphrase if it does not exist. The key's comment is `user-hostname` in lowercase, matching the `ssh-keys/` naming. The bootstrap does not add the key to `ssh-keys/`; the main install registers it with GitHub, adds GitHub's SSH host keys from `gh api meta` to `known_hosts`, and switches an `https://github.com/` `origin` to SSH. If the SSH remote cannot be reached, it restores the HTTPS URL and warns. When the installer is not running from a file, as with `iex` or `bash -c`, the bootstrap clones this repository over HTTPS into `$HOME/projects/collinstevens/dotfiles` and runs the checkout's copy of the installer. On Windows, the bootstrap uses the checkout at `D:\projects\collinstevens\dotfiles` on the Dev Drive when one exists, and a fresh machine still clones under `$HOME` because the Dev Drive is created later. An existing checkout is fast-forwarded instead; if that fails, the installer warns and continues with the checkout as it is. `DOTFILES_DIR` overrides the checkout location, and `DOTFILES_REPOSITORY` overrides the clone URL. The Unix installers must be run through `bash -c "$(...)"` rather than piped into `bash`, so prompts read from the terminal instead of the script. They refuse to run as root, because `$HOME` would then be root's and the SSH key, GitHub login, and dotfiles would go to the wrong account. Run them as the target user; they call `sudo` for the steps that need root.

The bootstrap section of `init-windows.ps1` must stay compatible with Windows PowerShell 5.1 and with `Invoke-Expression`, which parses the whole file first. Keep it in script blocks that `throw` rather than `exit`, so a failure does not close the caller's window and no variables leak into the caller's session. It requires an elevated session, registers winget if needed, installs Git with winget, and installs the latest PowerShell LTS MSI from the PowerShell GitHub releases when the MSI's `pwsh.exe` is missing. Run from Windows PowerShell, it hands off to `pwsh`. Never install PowerShell with winget or the Microsoft Store. Those install the MSIX package, whose `$PSHOME` is read-only, so `init-windows.ps1` cannot install `$PROFILE.AllUsersAllHosts`. PowerShell 7.7 and later ship no MSI, so the MSI install stays on the 7.6 LTS line. The MSI opts into Microsoft Update for patch releases. `init-windows.ps1` adds a blocking winget pin on `Microsoft.PowerShell` so `winget upgrade --all` cannot replace the MSI with the MSIX. The installer hands off to the MSI's `pwsh.exe` and copies the all-users profile and performance helper into the MSI's `$env:ProgramFiles\PowerShell\7`, even when another PowerShell 7, such as a mise-installed one, comes first on `PATH` or runs the installer.

`init-linux.sh` installs Git, curl, and `ssh-keygen` with the system package manager. `init-macos.sh` installs Homebrew if it is missing, then Git.

The scripts **copy** (not symlink) files listed in `links` to their targets, removing existing targets first. System files, LaunchAgents, imported preferences, and merged configuration have separate installation steps. After editing a dotfile here, re-run the relevant installer to propagate the change. Add ordinary copied dotfiles to the applicable installer's `links` collection; Linux system files belong in `system_files`, and other resources need their corresponding installation step.

`yq` is one of the global mise tools. All installers invoke `.codex/configure.ps1` or `.codex/configure.sh` through `mise exec yq@latest` to merge `.codex/managed-config.toml` and `.codex/permissions.toml` into `$HOME/.codex/config.toml`. The merge preserves unrelated machine-specific settings, replaces managed values, removes the legacy `sandbox_workspace_write` table, and rebuilds `permissions.workspace_gitignore` with the target machine's Git ignore path. The full machine-specific config is not stored in this repository.

## Architecture

### Platform split via per-OS includes
`.gitconfig` is the shared base and is installed on every platform. It conditionally pulls in a platform-specific file using `includeIf`:
- `gitdir/i:C:/` and `gitdir/i:D:/`, the Dev Drive → `.gitconfig-windows` (points SSH/signing at the Windows OpenSSH binaries and configures GitHub credentials)
- `gitdir:/Users/` → `.gitconfig-macos` (uses `gh` for GitHub credentials)

The shared config sets `core.safecrlf=warn` to warn about irreversible line-ending conversions. It does not set `core.autocrlf` or `core.eol`, so those settings can come from other Git configuration scopes or Git defaults. When changing Git behavior, decide whether it is shared (`.gitconfig`) or platform-specific. Windows and macOS installers copy their platform variants; Linux only needs the shared file.

### Line endings are load-bearing
`.gitattributes` uses `* text=auto eol=lf` to normalize detected text files to LF in Git and check them out with LF on every platform. `*.bat` and `*.cmd` are normalized to LF in Git but checked out with CRLF. The iTerm2 preferences plist is marked `-text` to prevent conversion. These attributes control this repository's line endings independently of `core.autocrlf`.

### What each installer manages
- All installers: Git, GitHub CLI, the `github/gh-stack` CLI extension, the Azure CLI (a global mise tool) and its extensions, removal of an Azure CLI that a package manager installed (the MSI on Windows, the Homebrew formula on macOS, and the apt or pacman package on Linux) so only the mise tool remains, a `gh` login with the `admin:public_key` and `admin:ssh_signing_key` scopes, registration of `$HOME/.ssh/id_ed25519.pub` as a GitHub authentication and signing key when either is missing, and `mise` installation as needed, global mise tools, .NET diagnostic tools, shared Git config and global ignores, shared agent instructions, platform-specific Claude settings/status line, Claude keybindings, Claude Code through its native installer when `claude` is missing (it updates itself afterward), the Claude setting that disables agent progress summaries, the user-scope Excalidraw+ MCP server for Claude (`.claude/configure-mcp.ps1` or `.claude/configure-mcp.sh`, authenticated with the `EXCALIDRAW_API_KEY` environment variable and skipped when `claude` is not installed or the variable is unset), Codex rules and merged configuration, Grok and OpenCode configuration, Amp CLI through its native installer when `amp` is missing and its configuration (`.config/amp/settings.json`), Ori through its native installer when `ori` is missing and its configuration (`.ori/config.json`, `.ori/agent/config.toml`, the Chrome DevTools MCP servers, and `$HOME/.ori/AGENTS.md`), and SSH public key authorization.
- `init-windows.ps1`: PowerToys, a blocking winget pin on PowerShell, the `D:` Dev Drive, Windows Git config, WSL config, Hack Nerd Font installation, mise shims in the user PATH, the all-users PowerShell profile and performance helper, the Claude orphaned-shell reaper, the Blender MCP server when Blender is installed, the Unreal Engine plugin for Claude Code, Windows Terminal installation when it is missing and its settings, and `/etc/wsl.conf` inside the default WSL distribution when available.
- `init-linux.sh`: bash, tmux installation and configuration, mise shims and `$HOME/.local/bin` in login profile PATH setup, `/etc/wsl.conf` when running inside WSL (outside WSL, it removes a copy that earlier versions installed), and Ptyxis settings when `dconf` is available.
- `init-macos.sh`: zsh configuration and login profile, macOS Git config, tmux installation and configuration, LinearMouse, the keyboard LaunchAgent, and iTerm2 preferences.

The repo root `AGENTS.md` provides project guidance and is **not** installed. Maintain shared cross-project instructions in `shared/AGENTS.md`, and keep harness-specific instructions out of it. All platform installers copy the shared file to `$HOME/.codex/AGENTS.md`, `$HOME/.grok/AGENTS.md`, `$HOME/.config/amp/AGENTS.md`, and `$HOME/.claude/CLAUDE.md`. They rebuild `$HOME/.ori/AGENTS.md` from `shared/AGENTS.md` followed by `ori/AGENTS.md` on each run.

The installers merge the Chrome DevTools servers from `.ori/agent/mcp.json` into `$HOME/.ori/agent/mcp.json` with `.ori/configure-mcp.mjs`, run with the global mise `node`. Other local servers stay in place. The same script sets `transcript_style` to `compact` in `$HOME/.ori/agent/tui-settings.json` and keeps the file's other settings.

Ori Code has no setting for its auto-compaction threshold. It compacts a thread when its estimated context reaches 85% of the model's catalog `context_length`. The installers copy `.ori/agent/model-overlay.json` to `$HOME/.ori/agent/model-overlay.json` and point `ORI_MODEL_OVERLAY` at it: the User environment on Windows, `.bashrc` on Linux, and `.zshrc` on macOS. The overlay lowers `context_length` so threads compact earlier. GPT-6.3 Astra's input price doubles above 272k prompt tokens, and Ori's context estimate for Astra runs about twice the real count, so its 500k setting compacts at roughly 170–230k real tokens. Gemini 4 Neon's 350k setting compacts at about 300k. Ori's server reads the variable when it starts, so quit every `ori-code` process after a change.

### Shared skills
Each directory in `shared/skills/` is one skill, with a `SKILL.md`, an `agents/openai.yaml` for Codex, and any `references/` or `scripts/` it needs. All installers replace `$HOME/.claude/skills/<skill>` and `$HOME/.codex/skills/<skill>` with a copy of the whole directory, so adding a skill does not require changing the installers. Skills that exist only in the home directories are left alone, and removing a skill from the repository does not remove installed copies.

`merge-ready` is written for this repository. It adapts pstack's Opening a PR and Babysit playbooks and its Bugbot triage rubric, at upstream commit `37a77f7`, to the PR, Git, and GitHub Actions rules in `shared/AGENTS.md`. Its `scripts/pr-status.sh` replaces pstack's Bun-based `watch-pr` with one GraphQL query and a jq filter.

Every skill except `cloud-handoff`, `distill-issue`, `git-cleanup`, `merge-ready`, `narrative-rewrite`, `recap`, and `suggest-rename` comes from the MIT-licensed [pstack plugin](https://github.com/cursor/plugins/tree/main/pstack) at commit `8bfaf67`. `shared/skills/LICENSE-pstack` holds its license. The `principle-*` skills are unmodified. The others are edited only where upstream depended on Cursor or on pstack's `poteto-mode` skill, which is not adopted:

- Cursor model slugs, `~/.cursor/rules/pstack-models.mdc`, and `subagent_type` values became harness-neutral wording in `how`, `figure-it-out`, and `recall`.
- `.cursor/` skill and transcript paths became Claude Code and Codex paths in `no-prose`, `recall`, and `reflect`.
- pstack's `arena`, `interrogate`, and `show-me-your-work` skills are not adopted, so `architect`, `blast-radius`, `figure-it-out`, and `no-prose` no longer point at them.
- `no-comments` reads its reviewer brief from `references/comment-sicko.md`, a copy of pstack's `comment-sicko` agent. `no-prose` reads `references/eval.md`, a copy of the `poteto-mode` eval playbook.
- `statechart` omits upstream's `scripts/test` directory.

### Global mise tools
Each platform installer lists the global tools in `miseTools` or `mise_tools`, runs `mise use --global` with `@latest` for each, and sets `auto_update = false` on each entry with `mise config set --global`. Keep the three lists identical, and keep the global tools list in `shared/AGENTS.md` in sync with them. Automatic updates are disabled because the update check blocks the first shell of the day. The installers also unset `self_update.auto` for the same reason. Run `mise upgrade --global` to update the tools, and run `mise self-update` to update mise itself. Mise holds new releases for its default 24-hour `minimum_release_age`. Tools outside the list are left alone.

Install mise with its official script, never a package manager: `irm https://mise.run/powershell | iex` on Windows and `curl -fsSL https://mise.run | sh` on Linux and macOS. Both place it in `$HOME/.local/bin`.

### Azure CLI extensions
Each platform installer lists the Azure CLI extensions in `azureCliExtensions` or `azure_cli_extensions` and installs or upgrades each with `az extension add --upgrade --allow-preview true`, so an extension tracks its newest release, preview or not. Keep the three lists identical. The installers set `extension.use_dynamic_install=no`, so a command from an unlisted extension fails and names the extension instead of installing it silently. Add an extension to the lists and rerun the installer rather than running `az extension add` by hand. Extensions outside the list are left alone.

The Azure CLI is the `azure-cli` global mise tool, which mise installs from PyPI through its `pipx` backend. That backend needs `uv` or `pipx`, so `uv` is a global mise tool as well. The install goes into the home directory and needs no root. The `rdbms-connect` extension is the exception on Linux: it builds `psycopg2` from source, so `az` runs `sudo apt-get install -y gcc libpq-dev python3-dev` when any of those packages is missing.

On Windows, Azure CLI's bundled Python creates each extension's directories with an ACL that grants access only to SYSTEM, Administrators, and the directory's owner. An extension installed from an elevated process, such as Claude's Bash tool, is owned by `BUILTIN\Administrators`, so medium-integrity shells fail to load it with `Permission denied`. After installing the extensions, `init-windows.ps1` gives the current user ownership of `$HOME/.azure` and resets every ACL under it to the inherited one.

Ori refuses to open its credential store under `$HOME/.ori/auth` when a file in it has a different owner than the current user, and fails with `OwnerMismatch`. Files that an elevated process creates there, such as this installer or Ori run from Claude's Bash tool, are owned by `BUILTIN\Administrators`. After copying the dotfiles, `init-windows.ps1` gives the current user ownership of everything under `$HOME/.ori`. It leaves the ACLs alone because Ori sets private ones on the store.

### .NET installation
The .NET SDK is one of the global mise tools, and each platform installer installs the diagnostic tools inline through `mise exec dotnet@latest`. The SDK includes the .NET and ASP.NET Core runtimes. Rerunning an installer also updates the diagnostic tools to their newest releases.

Tools are installed with `dotnet tool install --global`; this also updates existing tools. Most tools use `--allow-roll-forward`. `dotnet-symbol` already enables major-version roll-forward with a legacy setting that conflicts with that flag. Shell PATH setup includes `$HOME/.dotnet/tools`, and mise activation supplies `DOTNET_ROOT`. macOS skips the unsupported `dotnet-debug` tool. Debugger registration through `dotnet-sos install` or `dotnet-debugger-extensions install` remains a separate step; these commands overwrite the same extension installation.

### Dev Drive
`init-windows.ps1` creates a 200 GB expanding VHDX at `$env:ProgramData\DevDrive\DevDrive.vhdx`, formats it as a ReFS Dev Drive, and assigns it `D:`. The file takes only the space that the drive uses. It never shrinks on its own after deletes. When `D:` is already a Dev Drive, such as one created in Windows Settings, the installer uses it and creates nothing. It recognizes a Dev Drive by a ReFS file system and by `fsutil devdrv query`, which reports a developer volume. The installer skips creation with a warning when `D:` holds any other volume, including a ReFS volume that is not a Dev Drive, or when Windows does not support Dev Drive.

Windows does not reattach a VHDX after a restart, so the installer registers the `Attach Dev Drive` scheduled task, which mounts the file as SYSTEM at startup. A rerun attaches the existing file if it is detached and never recreates or reformats it.

When `D:` is a Dev Drive, the installer points the package caches at `D:\packages` through User environment variables: `NUGET_PACKAGES`, `NUGET_HTTP_CACHE_PATH`, `NUGET_PLUGINS_CACHE_PATH`, `npm_config_cache`, `pnpm_config_store_dir`, `AUBE_STORE_DIR`, `AUBE_CACHE_DIR`, `BUN_INSTALL_CACHE_DIR`, `PIP_CACHE_DIR`, `UV_CACHE_DIR`, `GOMODCACHE`, `GOCACHE`, `PLAYWRIGHT_BROWSERS_PATH`, `HF_HUB_CACHE`, and `TRIVY_CACHE_DIR`. It does not move the existing caches or any repositories. It deliberately leaves out `TF_PLUGIN_CACHE_DIR`: Terraform's shared plugin cache isn't safe for concurrent runs ([hashicorp/terraform#31964](https://github.com/hashicorp/terraform/issues/31964)), so don't add it back. Cargo, Gradle, and mise stay on `C:` because `CARGO_HOME`, `GRADLE_USER_HOME`, and the mise data directory also hold installed tools or configuration.

### Claude orphaned-shell reaper
`.claude/reap-orphaned-shells.js` is a Windows-only `SessionStart` hook, registered in `.claude/settings-windows.json` and installed by `init-windows.ps1`. Background shells that the Bash and PowerShell tools start can survive their Claude session on Windows. Three such `gh` polling loops once used the whole GitHub REST quota for three days. The hook starts a detached copy of itself, so it does not delay the session, and kills the process tree of every orphaned tool shell:

- A Bash tool shell is orphaned when the shell snapshot under `$HOME/.claude/shell-snapshots` that its command line sources no longer exists and no living non-shell process is its ancestor. Claude Code deletes the snapshot when a session ends, so a live session's detached shells are left alone.
- A PowerShell tool shell, recognized by `CLAUDE_CODE_SHELL_LAUNCHER_SCRIPT` in its command line, is orphaned when no living non-shell process is its ancestor.

Each kill is appended to `$HOME/.claude/reaped-shells.log`. A background command that should outlive its session must not be started through a Claude tool shell.

### Unreal Engine plugin for Claude Code
`.claude/configure-plugins.ps1` installs Epic's `unreal-engine-skills-for-claude-code` plugin from the `claude-plugins-official` marketplace on Windows only. The plugin and its marketplace are also declared in `.claude/settings-windows.json`, because `init-windows.ps1` overwrites `$HOME/.claude/settings.json` and would otherwise disable the plugin. Keep both places in sync.

The Unreal MCP server is configured per project, not here. Unreal Engine 5.9 enables the server, its toolsets, and auto-start by default. Each project needs a `.mcp.json` next to its `.uproject`, which the editor writes with `ModelContextProtocol.GenerateClientConfig ClaudeCode`. Do not add the server at user scope, because it would fail to connect whenever the editor is closed.

### Blender MCP server
`.claude/configure-blender.ps1` connects Claude to Blender through the [official Blender Lab MCP server](https://www.blender.org/lab/mcp-server/). It runs only on Windows and never installs Blender. It uses the newest `Blender <version>` directory under `$env:ProgramFiles\Blender Foundation`, and skips the setup when Blender 5.1 or newer is missing or when Blender is running, because Blender can overwrite the saved preferences when it closes.

The script adds the Blender Lab extension repository, installs its MCP add-on when it is missing, and turns on the add-on's **Auto Start** and Blender's **Allow Online Access**, which the add-on requires even for its `localhost` socket. It then checks out the server in `$HOME/blender_mcp` at the tag that matches the add-on version and registers it as the user-scope `blender` MCP server. Update the add-on in Blender, then rerun the installer to move the server to the same version. Preferences and the `BLENDER_PATH` value belong to one Blender version, so rerun the installer after a Blender upgrade as well.

The server runs generated Python inside Blender without safeguards for local files or network access. Do not add an allow rule for its tools.

### Claude agent progress summaries
`CLAUDE_CODE_DISABLE_AGENT_PROGRESS_SUMMARIES` in the `env` block of `.claude/settings-unix.json` and `.claude/settings-windows.json` stops Claude Code from sending each background agent's full transcript to the model every 30 seconds to refresh its 3–5 word status line. Restart Claude Code, including `claude daemon stop --any`, after the setting changes.

To check, run a session with `--debug-file` and start a background subagent. The log has one `[AgentSummary] No progress summaries for <agent>: CLAUDE_CODE_DISABLE_AGENT_PROGRESS_SUMMARIES is set` line and no `[AgentSummary] Timer fired` lines.

Claude Code 2.1.339 ignores `--preload` in `BUN_OPTIONS`, so the Bun preload that used to suppress these summaries no longer loads. `init-windows.ps1` clears the User `BUN_OPTIONS` variable that earlier versions of the installer set.

### SSH public key naming
Name public keys in `ssh-keys/` using `user-hostname-keytype.pub`.

All platform installers dynamically authorize every `ssh-keys/*.pub` file, preserving existing authorized keys and skipping entries already present. Linux and macOS use `$HOME/.ssh/authorized_keys`. Windows uses `$HOME/.ssh/authorized_keys` for standard users and `$env:ProgramData/ssh/administrators_authorized_keys` for members of Administrators, following the default OpenSSH configuration. Windows administrator authorization requires an elevated PowerShell session. Adding public keys does not require changing the installers; removing a public key from the repository does not revoke previously installed access.

### WSL2 networking
`.wslconfig` (Windows-side, lives in `$HOME`) sets `networkingMode=mirrored`, caps the WSL VM at `memory=16GB`, and sets `autoMemoryReclaim=gradual` so the VM returns idle Linux page cache to Windows instead of holding it. `wsl.conf` (Linux-side, `/etc/wsl.conf`) enables systemd and sets `appendWindowsPath=false` so the Windows PATH isn't inherited. `.bashrc` additionally strips any leftover `/mnt/`-prefixed PATH entries and re-adds only the VS Code bin path, so that `code .` works from WSL without importing the whole Windows PATH. These three pieces work together — changing one (e.g. re-enabling Windows PATH interop) may require adjusting the others.

### .bashrc responsibilities beyond aliases
Manages an ssh-agent lifecycle (persists agent env to `~/.ssh/agent-environment`, auto-adds `~/.ssh/id_ed25519`), activates `mise`, `gh` completion, and prepends `opencode`/`amp` CLI paths. The `cy` and `cys` aliases start Claude with `--chrome`. Each has an `r`-suffixed variant, such as `cyr`, that adds `--remote-control`. The PowerShell profile defines the same `cy` family as functions, and `.zshrc` defines it as aliases.
