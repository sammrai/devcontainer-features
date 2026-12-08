#!/bin/sh
# Installs t3-code-bridge as a systemd user service on the host.
#   curl -fsSL https://raw.githubusercontent.com/sammrai/devcontainer-features/main/host/install.sh | sh
set -eu

SRC="https://raw.githubusercontent.com/sammrai/devcontainer-features/main/host/t3-code-bridge"
BIN="$HOME/.local/bin/t3-code-bridge"
UNIT="$HOME/.config/systemd/user/t3-code-bridge.service"

for cmd in python3 docker systemctl; do
    command -v "$cmd" >/dev/null || { echo "t3-code-bridge needs $cmd" >&2; exit 1; }
done
T3_BIN="$(command -v t3 || true)"
[ -n "$T3_BIN" ] || { echo "t3 is not on PATH; install T3 Code on this host first" >&2; exit 1; }
docker ps >/dev/null || { echo "docker is not usable by $(id -un) (add it to the docker group)" >&2; exit 1; }

mkdir -p "$(dirname "$BIN")" "$(dirname "$UNIT")"
here="$(cd "$(dirname "$0")" 2>/dev/null && pwd || true)"
if [ -n "$here" ] && [ -f "$here/t3-code-bridge" ]; then
    install -m 755 "$here/t3-code-bridge" "$BIN"
else
    curl -fsSL "$SRC" -o "$BIN"
    chmod 755 "$BIN"
fi

cat > "$UNIT" <<UNIT
[Unit]
Description=Link T3 Code in dev containers to the host's T3 Code
After=t3code.service

[Service]
Environment=T3_BIN=$T3_BIN
Environment=PATH=$(dirname "$T3_BIN"):/usr/local/bin:/usr/bin:/bin
ExecStart=/usr/bin/env python3 $BIN
Restart=always
RestartSec=5

[Install]
WantedBy=default.target
UNIT

systemctl --user daemon-reload
systemctl --user enable --now t3-code-bridge.service
systemctl --user restart t3-code-bridge.service
echo "t3-code-bridge is running. Logs: journalctl --user -u t3-code-bridge -f"
if [ "$(loginctl show-user "$(id -un)" -p Linger --value 2>/dev/null)" != "yes" ]; then
    echo "To keep it running while logged out: sudo loginctl enable-linger $(id -un)"
fi
