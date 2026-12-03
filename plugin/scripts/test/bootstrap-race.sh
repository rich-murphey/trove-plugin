#!/bin/sh
# Two bootstraps started together must run one login (#118).
# usage: sh plugin/scripts/test/bootstrap-race.sh <dir under /tmp/claude-1000> [rounds]
# Uses the stub site (scripts/release/stub-site.ts). Removes only h* subdirectories of <dir>. Exit 0 when every round
# shows one device/code request.

D="${1:-}"
case "$D" in /tmp/claude-1000/?*) ;; *) echo "usage: $0 <dir under /tmp/claude-1000> [rounds]" >&2; exit 2 ;; esac
case "$D" in *..*) echo "no .. in the path" >&2; exit 2 ;; esac
ROUNDS="${2:-8}"
REPO=$(CDPATH= cd "$(dirname "$0")/../../.." && pwd)
mkdir -p "$D/bin" "$D/plugin" || exit 2
for old in "$D"/h*; do [ -d "$old" ] && rm -rf "$old"; done

case "$(uname -s)-$(uname -m)" in Linux-x86_64) TGT=x86_64-unknown-linux-gnu ;; Linux-aarch64) TGT=aarch64-unknown-linux-gnu ;; *) echo "unsupported host" >&2; exit 2 ;; esac
printf '#!/bin/sh\necho stub\n' >"$D/trove-stub"; chmod +x "$D/trove-stub"
SHA=$(sha256sum "$D/trove-stub" | cut -d' ' -f1)
printf '#!/bin/sh\ncase "$1" in --version) echo "2.1.325 (Claude Code)";; esac\n' >"$D/bin/claude"; chmod +x "$D/bin/claude"
cp -r "$REPO/plugin/." "$D/plugin/"
printf '{\n  "version": "9.9.9",\n  "binaries": {\n    "hook/%s": {"sha256": "%s", "size": 1}\n  }\n}\n' "$TGT" "$SHA" >"$D/plugin/release.json"

rm -f "$D/port" "$D/requests.log"; : >"$D/requests.log"
node "$REPO/scripts/release/stub-site.ts" --binary "$D/trove-stub" --log "$D/requests.log" --port-file "$D/port" --pending 0 >"$D/site.out" 2>&1 &
SITE=$!
trap 'kill $SITE 2>/dev/null' EXIT
i=0; while [ ! -s "$D/port" ] && [ $i -lt 50 ]; do sleep 0.1; i=$((i+1)); done

fail=0; n=1
while [ $n -le "$ROUNDS" ]; do
  H="$D/h$n"; mkdir -p "$H"
  before=$(grep -c 'device/code' "$D/requests.log")
  pids=""
  for k in 1 2; do
    HOME="$H" PATH="$D/bin:$PATH" TROVE_SITE_URL="http://127.0.0.1:$(cat "$D/port")" TROVE_NO_BROWSER=1 \
      CLAUDE_PLUGIN_ROOT="$D/plugin" sh "$D/plugin/scripts/bootstrap.sh" >"$H/out$k" 2>"$H/err$k" &
    pids="$pids $!"
  done
  wait $pids
  i=0; while [ -e "$H/.trove/bootstrap.lock" ] && [ $i -lt 100 ]; do sleep 0.1; i=$((i+1)); done
  logins=$(( $(grep -c 'device/code' "$D/requests.log") - before ))
  if [ "$logins" -eq 1 ]; then echo "round $n: 1 login"; else echo "round $n: $logins logins"; fail=1; fi
  n=$((n+1))
done
[ $fail -eq 0 ] && echo "PASSED" || echo "FAILED"
exit $fail
