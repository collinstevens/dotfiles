import { existsSync, readFileSync, renameSync, writeFileSync } from "node:fs"
import { homedir } from "node:os"
import { join } from "node:path"

function readSettings(path) {
    return existsSync(path) ? JSON.parse(readFileSync(path, "utf8").replace(/^\uFEFF/, "")) : {}
}

const agentDir = join(homedir(), ".ori", "agent")
const target = join(agentDir, "mcp.json")
const managed = JSON.parse(readFileSync(new URL("./agent/mcp.json", import.meta.url), "utf8"))
const config = readSettings(target)
config.mcpServers ??= {}
Object.assign(config.mcpServers, managed.mcpServers)

const tuiPath = join(agentDir, "tui-settings.json")
const tui = readSettings(tuiPath)
tui.transcript_style = "compact"

function replaceFile(path, contents) {
    const temporary = `${path}.${process.pid}.tmp`
    writeFileSync(temporary, contents, { mode: 0o600, flag: "wx" })
    renameSync(temporary, path)
}

const instructions = ["shared", "ori"].map(directory =>
    readFileSync(new URL(`../${directory}/AGENTS.md`, import.meta.url), "utf8").trimEnd()
)
replaceFile(target, JSON.stringify(config, null, 2) + "\n")
replaceFile(tuiPath, JSON.stringify(tui, null, 2) + "\n")
replaceFile(join(homedir(), ".ori", "AGENTS.md"), instructions.join("\n\n") + "\n")
