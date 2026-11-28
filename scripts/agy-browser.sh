#!/usr/bin/env bash
# Run one headless agy browser task and wait for its report.
# usage: bash agy-browser.sh <brief-file> <out-file> <server> <site> [site ...]
#   brief-file  plain-text brief (the shell reads it and passes it INLINE to agy)
#   out-file    where agy's report goes; the last line is __DONE__ <exit code>
#   server      chrome_devtools (agy's own profile) or chrome_everyday (user's Chrome)
#   site        an origin agy may open, e.g. https://console.cloud.google.com
# env: MODEL (default gemini-4-hydrogen-high), TIMEOUT seconds (default 900),
#      VIA_TERMINAL=1 to start the run from Terminal.app (macOS, see SKILL.md).
set -eu
brief=$1; out=$2; server=$3; shift 3
[ $# -gt 0 ] || { echo "name at least one site" >&2; exit 2; }
agy=${AGY:-$HOME/.local/bin/agy}
model=${MODEL:-gemini-4-hydrogen-high}
allow="\"mcp($server/*)\""
for s in "$@"; do allow="$allow,\"execute_url(${s%/}/*)\""; done
settings="{\"permissions\":{\"allow\":[$allow]}}"
brief=$(cd "$(dirname "$brief")" && pwd)/$(basename "$brief")
out=$(cd "$(dirname "$out")" && pwd)/$(basename "$out")
rm -f "$out"

run=$(mktemp "${TMPDIR:-/tmp}/agy-browser.XXXXXX")
cat > "$run" <<EOF
#!/bin/zsh
P=\$(cat '$brief')
timeout ${TIMEOUT:-900} '$agy' -p "\$P" --model '$model' --mode accept-edits \\
  --print-timeout 0 --settings '$settings' 2>&1 | grep -v "logging before" > '$out'
echo "__DONE__ \${pipestatus[1]}" >> '$out'
EOF
chmod +x "$run"

if [ "${VIA_TERMINAL:-0}" = 1 ]; then
  mv "$run" "$run.command"
  open -a Terminal "$run.command"
else
  zsh "$run"
fi
until grep -q '^__DONE__' "$out" 2>/dev/null; do sleep 5; done
cat "$out"
