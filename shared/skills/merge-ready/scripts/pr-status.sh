#!/bin/bash
set -euo pipefail

usage() {
    cat >&2 <<'EOF'
usage: pr-status.sh <pr-url> [--wait <seconds>] [--interval <seconds>]
       pr-status.sh <number> --repo <owner>/<repo> [--wait <seconds>] [--interval <seconds>]

Prints one JSON snapshot of the PR: checks, review requests, reviews, unresolved
threads, PR comments since the head commit, blockers, and whether it is settled
(nothing pending) and ready (no blockers). With --wait, polls until the PR is
settled or the wait runs out, then prints the last snapshot.
EOF
    exit 2
}

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
target=""
repo=""
wait_seconds=0
interval=30

while [ $# -gt 0 ]; do
    case "$1" in
        --repo) repo="${2:-}"; shift 2 ;;
        --wait) wait_seconds="${2:-}"; shift 2 ;;
        --interval) interval="${2:-}"; shift 2 ;;
        -h|--help) usage ;;
        -*) echo "unknown option: $1" >&2; usage ;;
        *) [ -z "$target" ] || usage; target="$1"; shift ;;
    esac
done
[ -n "$target" ] || usage

if [[ "$target" =~ ^https://github\.com/([^/]+)/([^/]+)/pull/([0-9]+) ]]; then
    owner="${BASH_REMATCH[1]}"
    name="${BASH_REMATCH[2]}"
    number="${BASH_REMATCH[3]}"
elif [[ "$target" =~ ^[0-9]+$ ]] && [[ "$repo" =~ ^([^/]+)/([^/]+)$ ]]; then
    owner="${BASH_REMATCH[1]}"
    name="${BASH_REMATCH[2]}"
    number="$target"
else
    usage
fi

snapshot() {
    gh api graphql \
        -F owner="$owner" -F repo="$name" -F number="$number" \
        -F query=@"$script_dir/pr-status.graphql" \
        | jq -f "$script_dir/pr-status.jq" \
        | tr -d '\r'
}

deadline=$((SECONDS + wait_seconds))
result="$(snapshot)"
while [ "$wait_seconds" -gt 0 ] && [ "$(jq -r .settled <<<"$result" | tr -d '\r')" != "true" ] && [ $((SECONDS + interval)) -le "$deadline" ]; do
    sleep "$interval"
    result="$(snapshot)"
done
printf '%s\n' "$result"
