import { existsSync, readFileSync, renameSync, writeFileSync } from "node:fs"
import { homedir } from "node:os"
import { join } from "node:path"

const target = join(homedir(), ".ori", "agent", "mcp.json")
const managed = JSON.parse(readFileSync(new URL("./agent/mcp.json", import.meta.url), "utf8"))
const config = existsSync(target) ? JSON.parse(readFileSync(target, "utf8").replace(/^\uFEFF/, "")) : {}
config.mcpServers ??= {}
Object.assign(config.mcpServers, managed.mcpServers)

function replaceFile(path, contents) {
    const temporary = `${path}.${process.pid}.tmp`
    writeFileSync(temporary, contents, { mode: 0o600, flag: "wx" })
    renameSync(temporary, path)
}

const instructions = ["shared", "ori"].map(directory =>
    readFileSync(new URL(`../${directory}/AGENTS.md`, import.meta.url), "utf8").trimEnd()
)
replaceFile(target, JSON.stringify(config, null, 2) + "\n")
replaceFile(join(homedir(), ".ori", "AGENTS.md"), instructions.join("\n\n") + "\n")
