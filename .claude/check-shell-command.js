const discardedStderr = /(?:^|[|;&(\n])\s*(?:gh|az)(?:\.exe)?\s[^|;&\n]*?2>\s*(?:\/dev\/null|\$null)/;
const githubCommand = /(?:^|[\s|;&(`'"])gh(?:\.exe)?\s/;
const endlessLoop = /(?:\bwhile\s*(?:true|:|\[\s*1\s*\]|\(\s*(?:\$true|1)\s*\))|\buntil\s+false|\bfor\s*\(\(?\s*;\s*;\s*\)\)?)\s*(?:;|\n)?\s*(?:do\b|\{)/i;
const loop = /\b(?:while|until|for|foreach|do)\b/i;
const sleeps = /\b(?:sleep|Start-Sleep)(?:\s+-(?:Seconds|s))?\s+(\d+(?:\.\d+)?)/gi;
const watches = /\bgh(?:\.exe)?\s+(?:run\s+watch|pr\s+checks)\b[^|;&\n]*/gi;
const minimumIntervalSeconds = 30;

const discardedStderrAdvice =
  "This gh or az command discarded stderr and printed nothing, so the empty output may hide an error. Rerun it with stderr visible before concluding anything from the result.";
const endlessLoopAdvice =
  "This command polls GitHub in a loop that has no iteration cap. A loop like this outlives its session and drains the 5,000-requests-per-hour quota that every session shares. If it is still running, stop it and start it again with a fixed number of iterations and an exit on every terminal state.";
const fastPollAdvice =
  "This command polls GitHub more often than every 30 seconds. Every session shares one 5,000-requests-per-hour quota, so wait at least 60 seconds between polls, pass `--interval 60` to `gh run watch` and `gh pr checks --watch`, and cover many runs with one `gh run list` or many PRs with one GraphQL query instead of one call each.";

function printedNothing(event) {
  if (event.hook_event_name === "PostToolUseFailure") {
    return String(event.error ?? "").replace(/^Exit code \d+/, "").trim() === "";
  }
  return String(event.tool_response?.stdout ?? "").trim() === "";
}

function pollsTooFast(command) {
  if (loop.test(command) && [...command.matchAll(sleeps)].some((match) => Number(match[1]) < minimumIntervalSeconds)) {
    return true;
  }
  return [...command.matchAll(watches)].some(([watch]) => {
    if (!/\brun\s+watch\b|--watch\b/.test(watch)) return false;
    const interval = /(?:--interval|-i)[=\s]+(\d+)/.exec(watch);
    return !interval || Number(interval[1]) < minimumIntervalSeconds;
  });
}

function adviceFor(event) {
  const command = event.tool_input?.command ?? "";
  const advice = [];
  if (discardedStderr.test(command) && printedNothing(event)) advice.push(discardedStderrAdvice);
  if (githubCommand.test(command)) {
    if (endlessLoop.test(command)) advice.push(endlessLoopAdvice);
    if (pollsTooFast(command)) advice.push(fastPollAdvice);
  }
  return advice;
}

let input = "";
process.stdin.setEncoding("utf8");
process.stdin.on("data", (chunk) => {
  input += chunk;
});
process.stdin.on("end", () => {
  let event;
  try {
    event = JSON.parse(input);
  } catch {
    process.exit(0);
  }
  const advice = adviceFor(event);
  if (advice.length === 0) process.exit(0);
  process.stdout.write(
    JSON.stringify({
      hookSpecificOutput: { hookEventName: event.hook_event_name, additionalContext: advice.join("\n\n") },
    }),
  );
});
