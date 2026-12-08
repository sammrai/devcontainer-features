#!/usr/bin/env bash
# Runs on every container start (postStartCommand), as the remote user, in the workspace folder.
set -eu

PORT="${T3CODE_FEATURE_PORT:-3773}"

# Keep the server's data in the workspace, so a rebuild comes back as the same
# environment and the host's link keeps working. ~/.t3 points there, so `t3 pair`
# and other t3 commands find the same server without setting T3CODE_HOME.
if [ -z "${T3CODE_HOME:-}" ] && [ "$PWD" != "/" ] && [ "$PWD" != "$HOME" ]; then
    data="$PWD/.t3"
    mkdir -p "$data"
    if [ -L "$HOME/.t3" ]; then
        [ "$(readlink "$HOME/.t3")" = "$data" ] || ln -sfn "$data" "$HOME/.t3"
    else
        [ -e "$HOME/.t3" ] && mv "$HOME/.t3" "$HOME/.t3.bak.$(date +%s)"
        ln -s "$data" "$HOME/.t3"
    fi
fi

# Let the host's T3 Code link to this server.
settings="${T3CODE_HOME:-$HOME/.t3}/userdata/settings.json"
mkdir -p "$(dirname "$settings")"
"$(cat /usr/local/share/t3-code/node-bin)/node" -e '
const fs = require("fs"), f = process.argv[1];
let s = {};
try { s = JSON.parse(fs.readFileSync(f, "utf8")); } catch { if (fs.existsSync(f)) process.exit(0); }
if (s.linkedEnvironmentsEnabled !== true) {
  s.linkedEnvironmentsEnabled = true;
  fs.writeFileSync(f, JSON.stringify(s, null, 2));
}' "$settings"

if (exec 3<>"/dev/tcp/127.0.0.1/$PORT") 2>/dev/null; then
    echo "T3 Code server already running on port $PORT"
    exit 0
fi

setsid -f t3 serve --host 0.0.0.0 --port "$PORT" "$PWD" > /tmp/t3-serve.log 2>&1 < /dev/null
echo "T3 Code server starting on port $PORT (log: /tmp/t3-serve.log)"
