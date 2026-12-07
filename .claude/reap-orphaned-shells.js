const { execFileSync, spawn } = require("node:child_process");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");

const shellNames = new Set(["bash.exe", "sh.exe", "cmd.exe", "pwsh.exe", "powershell.exe"]);
const snapshotReference = /\/([a-z])\/((?:[^\s'"]+\/)?\.claude\/shell-snapshots\/[^\s'"]+\.sh)/i;
const powerShellLauncher = "CLAUDE_CODE_SHELL_LAUNCHER_SCRIPT";
const logFile = path.join(os.homedir(), ".claude", "reaped-shells.log");

function listProcesses() {
  const script =
    "Get-CimInstance Win32_Process | ForEach-Object { [pscustomobject]@{ id = $_.ProcessId; parent = $_.ParentProcessId; name = $_.Name; started = $_.CreationDate.ToFileTimeUtc(); command = $_.CommandLine } } | ConvertTo-Json -Compress";
  const json = execFileSync("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", script], {
    encoding: "utf8",
    maxBuffer: 256 * 1024 * 1024,
    windowsHide: true,
  });
  return new Map(JSON.parse(json).map((entry) => [entry.id, entry]));
}

function livingParent(entry, processes) {
  const parent = processes.get(entry.parent);
  return parent && parent.started <= entry.started ? parent : undefined;
}

function sessionEnded(entry) {
  const command = entry.command ?? "";
  const snapshot = snapshotReference.exec(command);
  if (snapshot) return !fs.existsSync(`${snapshot[1]}:/${snapshot[2]}`);
  return command.includes(powerShellLauncher);
}

function orphanedRoot(entry, processes) {
  let root = entry;
  for (;;) {
    const parent = livingParent(root, processes);
    if (!parent) return root;
    if (!shellNames.has(parent.name.toLowerCase())) return undefined;
    root = parent;
  }
}

function reap() {
  const processes = listProcesses();
  const roots = new Map();
  for (const entry of processes.values()) {
    if (!shellNames.has(String(entry.name).toLowerCase()) || !sessionEnded(entry)) continue;
    const root = orphanedRoot(entry, processes);
    if (root) roots.set(root.id, entry);
  }
  for (const [rootId, entry] of roots) {
    try {
      execFileSync("taskkill.exe", ["/T", "/F", "/PID", String(rootId)], { stdio: "ignore", windowsHide: true });
    } catch {
      continue;
    }
    const command = entry.command.replace(/\s+/g, " ");
    const body = command.slice(Math.max(command.lastIndexOf("eval "), 0)).slice(0, 600);
    fs.appendFileSync(logFile, `${new Date().toISOString()} killed ${rootId}: ${body}\n`);
  }
}

if (process.platform === "win32") {
  if (process.argv.includes("--reap")) {
    try {
      reap();
    } catch (error) {
      fs.appendFileSync(logFile, `${new Date().toISOString()} failed: ${error.message}\n`);
    }
  } else {
    spawn(process.execPath, [__filename, "--reap"], { detached: true, stdio: "ignore", windowsHide: true }).unref();
  }
}
