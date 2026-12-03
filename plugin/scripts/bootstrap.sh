#!/bin/sh
# trove plugin bootstrap: SessionStart (startup, resume). Protocol: docs/install.md § Protocol.
# POSIX sh, curl and sha256sum only. Returns at once, always exit 0, prints hook JSON with systemMessage:
#   no ~/.trove/token.json    -> device login: shows URL and code, a detached worker polls and then installs
#   token, binary missing or  -> a detached worker downloads the hook build, checks sha256, renames it in
#   differing from release.json
# `bootstrap.sh worker` is the detached part (started by this script, never by a hook).
# TROVE_SITE_URL overrides the site. Token refresh is the binary's job, not this script's.

MIN_CLAUDE=2.1.292

T="$HOME/.trove"
LOG="$T/logs/bootstrap.log"
LOCK="$T/bootstrap.lock"
SITE="${TROVE_SITE_URL:-https://trove.sizz.com}"
ROOT="${CLAUDE_PLUGIN_ROOT:-$(dirname "$0")/..}"
PINNED="$ROOT/release.json"
MSG=""

log() { mkdir -p "$T/logs"; printf '%s %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*" >>"$LOG"; }

# One flat JSON value by key, from the single-line or pretty form of the contract's objects.
jstr() { printf '%s' "$2" | tr -d '\n' | sed -n 's/.*"'"$1"'"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p'; }
jnum() { printf '%s' "$2" | tr -d '\n' | sed -n 's/.*"'"$1"'"[[:space:]]*:[[:space:]]*\([0-9]*\).*/\1/p'; }
clean() { printf '%s' "$1" | tr -cd 'A-Za-z0-9._@+-'; }

sha_of() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | cut -d' ' -f1
  else shasum -a 256 "$1" | cut -d' ' -f1; fi
}

target() {
  case "$(uname -s)-$(uname -m)" in
    Linux-x86_64) echo x86_64-unknown-linux-gnu ;;
    Linux-aarch64|Linux-arm64) echo aarch64-unknown-linux-gnu ;;
    Darwin-arm64) echo aarch64-apple-darwin ;;
    Darwin-x86_64) echo x86_64-apple-darwin ;;
  esac
}

# The pinned sha256 of a variant (hook or full) for this target, empty when none is pinned.
pinned_sha() {
  tr -d '\n' <"$PINNED" | sed -n 's|.*"'"$1"'/'"$2"'"[^}]*"sha256"[[:space:]]*:[[:space:]]*"\([0-9a-f]*\)".*|\1|p'
}

# The installed binary is current when it is the pinned hook build or the pinned full build (a self-hosted install
# keeps its full build). The full build is hashed only when its size matches, so an idle start never reads 300 MB.
is_current() { # target
  [ -f "$T/bin/trove" ] || return 1
  h=$(pinned_sha hook "$1"); f=$(pinned_sha full "$1")
  size=$(wc -c <"$T/bin/trove" | tr -d ' ')
  fsize=$(tr -d '\n' <"$PINNED" | sed -n 's|.*"full/'"$1"'"[^}]*"size"[[:space:]]*:[[:space:]]*\([0-9]*\).*|\1|p')
  if [ -n "$f" ] && [ "$size" = "$fsize" ]; then [ "$(sha_of "$T/bin/trove")" = "$f" ] && return 0; fi
  [ -n "$h" ] && [ "$(sha_of "$T/bin/trove")" = "$h" ]
}

emit() {
  [ -n "$MSG" ] || exit 0
  esc=$(printf '%s' "$MSG" | sed 's/\\/\\\\/g; s/"/\\"/g')
  printf '{"systemMessage":"%s"}\n' "$esc"
  exit 0
}

# A string setting, written only when the key is absent.
set_setting() {
  f="$T/settings.json"
  if [ -s "$f" ] && grep -q "\"$1\"" "$f"; then return 0; fi
  if [ ! -s "$f" ] || [ "$(tr -d ' \n\t' <"$f")" = "{}" ]; then
    printf '{\n  "%s": "%s"\n}\n' "$1" "$2" >"$f.tmp"
  else
    K="$1" V="$2" awk '!d && /\{/ { sub(/\{/, "{\"" ENVIRON["K"] "\": \"" ENVIRON["V"] "\","); d=1 } { print }' "$f" >"$f.tmp"
  fi
  mv -f "$f.tmp" "$f"
}

post() { # path, body on stdin -> "<body>\n<http code>"
  curl -sS --connect-timeout 3 -m "${2:-10}" -X POST -H 'Content-Type: application/json' \
    -w '\n%{http_code}' --data-binary @- "$SITE/api/trove/$1"
}

mkdir -p "$T" 2>/dev/null

# ---- worker: detached, holds the lock ------------------------------------------------------------
install_binary() {
  tgt=$(target)
  sha=$(pinned_sha hook "$tgt")
  # The top-level version only: a carried-forward full/ entry names its own (#608), and jstr's greedy match takes the last.
  ver=$(sed -n 's/^  "version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$PINNED" | head -n1)
  [ -n "$sha" ] || { log "no hook build pinned for $tgt in release.json ($ver)"; return 1; }
  is_current "$tgt" && return 0
  tok=$(jstr token "$(cat "$T/token.json" 2>/dev/null)")
  [ -n "$tok" ] || { log "install: no token"; return 1; }
  mkdir -p "$T/bin"
  tmp=$(mktemp "$T/bin/.trove.XXXXXX") || return 1
  # A download now and then gets no response at all (1 in 8 on 2026-11-15, #118): drop one that moves under
  # 1 KB/s for 15 s and try again, three times, instead of waiting out the 10-minute cap.
  for try in 1 2 3; do
    code=$(printf 'header = "Authorization: Bearer %s"\n' "$tok" |
      curl -sS --connect-timeout 5 -m 600 --speed-limit 1024 --speed-time 15 -K - -o "$tmp" -w '%{http_code}' \
        "$SITE/api/trove/download/$ver/hook/$tgt")
    case "$code" in 2??|4??) break ;; esac
    log "install: download attempt $try returned HTTP ${code:-none}"
  done
  if [ "$code" != 200 ]; then
    log "install: download returned HTTP $code"
    rm -f "$tmp"
    # A rejected token cannot be refreshed without the binary: start over with a login.
    [ "$code" = 401 ] && mv -f "$T/token.json" "$T/token.json.rejected" 2>/dev/null
    return 1
  fi
  got=$(sha_of "$tmp")
  if [ "$got" != "$sha" ]; then
    log "install: sha256 mismatch (got $got, pinned $sha); not installed"
    rm -f "$tmp"
    return 1
  fi
  chmod 755 "$tmp" && mv -f "$tmp" "$T/bin/trove" || { rm -f "$tmp"; return 1; }
  cp "$PINNED" "$T/release.json.tmp" && mv -f "$T/release.json.tmp" "$T/release.json"
  log "installed trove $ver ($tgt) sha256 $sha"
}

login_worker() {
  dc=$(sed -n 's/^device_code=//p' "$T/login.pending")
  iv=$(sed -n 's/^interval=//p' "$T/login.pending")
  deadline=$(sed -n 's/^deadline=//p' "$T/login.pending")
  while :; do
    [ -s "$T/token.json" ] && return 0
    [ "$(date +%s)" -lt "$deadline" ] || { log "login: code expired"; return 1; }
    sleep "$iv"
    out=$(printf '{"device_code":"%s"}' "$dc" | post device/token) || { log "login: poll failed"; continue; }
    code=${out##*
}
    body=${out%
*}
    if [ "$code" = 200 ]; then
      tok=$(jstr token "$body")
      exp=$(jnum expires_at "$body")
      [ -n "$tok" ] && [ -n "$exp" ] || { log "login: 200 without a token or an integer expires_at"; return 1; }
      (
        umask 077
        printf '{"token":"%s","refresh":"%s","account_email":"%s","host_id":"%s","expires_at":%s,"refreshed_at":%s,"last_refresh_error":null}\n' \
          "$tok" "$(jstr refresh "$body")" "$(jstr account_email "$body")" "$(jstr host_id "$body")" \
          "$exp" "$(date +%s)" >"$T/token.json.tmp"
      ) && mv -f "$T/token.json.tmp" "$T/token.json"
      acct=$(clean "$(jstr account_email "$body")")
      [ -n "$acct" ] && set_setting account_email "$acct"
      port=37877
      for p in 37877 37878; do
        if curl -sf --connect-timeout 1 -m 2 -o /dev/null "http://127.0.0.1:$p/v1/about"; then port=$p; break; fi
      done
      set_setting TROVE_URL "http://127.0.0.1:$port"
      rm -f "$T/login.pending"
      log "login: ok for $acct"
      return 0
    fi
    case "$(jstr error "$body")" in
      authorization_pending) ;;
      slow_down) iv=$((iv + 5)) ;;
      *) log "login: HTTP $code $(jstr error "$body")"; return 1 ;;
    esac
  done
}

if [ "${1:-}" = worker ]; then
  echo $$ >"$LOCK"
  trap 'rm -f "$T/login.pending"; rm -rf "$LOCK"' EXIT
  [ -s "$T/token.json" ] || login_worker || exit 0
  install_binary
  exit 0
fi

# ---- foreground ----------------------------------------------------------------------------------

tgt=$(target)
[ -r "$PINNED" ] || exit 0
cmp -s "$PINNED" "$T/release.json" 2>/dev/null || {
  cp "$PINNED" "$T/release.json.tmp" 2>/dev/null && mv -f "$T/release.json.tmp" "$T/release.json"
}

if [ -s "$T/token.json" ]; then
  if [ -z "$(pinned_sha hook "$tgt")" ]; then
    log "no hook build pinned for ${tgt:-this platform}"
    exit 0
  fi
  is_current "$tgt" && exit 0
  need=install
else
  need=login
fi

# Claude Code version, when `claude` is on PATH (a hook's PATH may lack it); only when there is work to do.
cv=$(claude --version 2>/dev/null | sed -n 's/^\([0-9][0-9.]*\).*/\1/p')
if [ -n "$cv" ]; then
  low=$(printf '%s\n%s\n' "$MIN_CLAUDE" "$cv" | sort -t. -k1,1n -k2,2n -k3,3n | head -n1)
  if [ "$low" != "$MIN_CLAUDE" ]; then
    MSG="trove needs Claude Code $MIN_CLAUDE or newer (this is $cv). Update Claude Code, then start a new session."
    emit
  fi
fi

# The lock is a file made with O_EXCL by the shell itself (`set -C`): uutils coreutils 0.10.0 `mkdir` lets two racing
# calls both succeed (2 to 21 in 400, 2026-11-15; uutils/coreutils#16344), so a directory lock let two sessions log in.
if ! (set -C; echo $$ >"$LOCK") 2>/dev/null; then
  # Another session's bootstrap is running. A dead owner's lock is cleared for the next start.
  pid=$(cat "$LOCK" 2>/dev/null)
  # (a lock younger than a minute is never cleared, whatever the pid says)
  if [ -n "$pid" ] && ! kill -0 "$pid" 2>/dev/null && [ -n "$(find "$LOCK" -maxdepth 0 -mmin +1 2>/dev/null)" ]; then rm -rf "$LOCK"
  elif [ -z "$pid" ] && [ -n "$(find "$LOCK" -maxdepth 0 -mmin +2 2>/dev/null)" ]; then rm -rf "$LOCK"; fi
  if [ "$need" = login ] && [ -s "$T/login.pending" ]; then
    MSG="trove: sign in at $(sed -n 's/^url=//p' "$T/login.pending") with code $(sed -n 's/^user_code=//p' "$T/login.pending"). The login is already running; no second one was started."
  fi
  emit
fi

# `need` was judged before the lock: another session may have logged in and installed in between, then let it go.
if [ "$need" = login ] && [ -s "$T/token.json" ]; then
  if is_current "$tgt"; then rm -f "$LOCK"; exit 0; fi
  need=install
fi

if [ "$need" = login ]; then
  host=$(clean "$(hostname 2>/dev/null || uname -n)")
  email=$(clean "$(jstr account_email "$(cat "$T/settings.json" 2>/dev/null)")")
  [ -n "$email" ] || email=$(clean "$(jstr email "$(claude auth status --json 2>/dev/null)")")
  if [ -n "$email" ]; then body="{\"host\":\"$host\",\"claude_email\":\"$email\"}"; else body="{\"host\":\"$host\"}"; fi
  out=$(printf '%s' "$body" | post device/code 5)
  code=${out##*
}
  resp=${out%
*}
  if [ "$code" != 200 ] || [ -z "$(jstr device_code "$resp")" ]; then
    log "device/code failed: HTTP $code"
    rm -f "$LOCK"
    MSG="trove: could not reach $SITE to start the login (HTTP $code). It will retry at the next session."
    emit
  fi
  uri=$(jstr verification_uri_complete "$resp")
  ucode=$(jstr user_code "$resp")
  iv=$(jnum interval "$resp"); [ -n "$iv" ] || iv=5
  ttl=$(jnum expires_in "$resp"); [ -n "$ttl" ] || ttl=600
  (
    umask 077
    printf 'device_code=%s\ninterval=%s\ndeadline=%s\nurl=%s\nuser_code=%s\n' \
      "$(jstr device_code "$resp")" "$iv" "$(($(date +%s) + ttl))" "$uri" "$ucode" >"$T/login.pending"
  )
  MSG="trove: sign in to enable memory. Open $uri and confirm code $ucode (valid $((ttl / 60)) min). Hooks start working once you approve."
  if [ -z "${TROVE_NO_BROWSER:-}" ]; then
    if command -v xdg-open >/dev/null 2>&1 && [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
      xdg-open "$uri" >/dev/null 2>&1 </dev/null &
    elif command -v open >/dev/null 2>&1; then
      open "$uri" >/dev/null 2>&1 </dev/null &
    fi
  fi
else
  MSG="trove: installing the trove binary in the background."
fi

mkdir -p "$T/logs"
if command -v setsid >/dev/null 2>&1; then
  setsid nohup sh "$0" worker >>"$LOG" 2>&1 </dev/null &
else
  nohup sh "$0" worker >>"$LOG" 2>&1 </dev/null &
fi
{ [ -f "$LOCK" ] && echo $! >"$LOCK"; } 2>/dev/null
emit
