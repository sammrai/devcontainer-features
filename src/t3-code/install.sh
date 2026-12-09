#!/usr/bin/env bash
set -euo pipefail

T3_VERSION="${VERSION:-latest}"
LIB=/usr/local/share/t3-code
NODE_MAJOR=22

echo "Installing T3 Code (t3@${T3_VERSION})..."
mkdir -p "$LIB"

# t3 needs Node >= 20.11. Use the container's node when it is new enough,
# otherwise a private copy that stays out of the container's PATH.
node_ok() {
    "$1" -e 'const [a,b]=process.versions.node.split(".").map(Number);process.exit(a>20||(a===20&&b>=11)?0:1)' 2>/dev/null
}

NODE_BIN=""
for candidate in "$(command -v node 2>/dev/null || true)" /usr/local/share/nvm/current/bin/node; do
    if [ -n "$candidate" ] && [ -x "$candidate" ] && node_ok "$candidate"; then
        NODE_BIN="$(dirname "$(readlink -f "$candidate")")"
        break
    fi
done

# openssh-server: the desktop app reaches the container over SSH (sshd runs only per connection).
# libatomic1: the t3 runtime fails to start without it on slim images.
need_pkgs=(openssh-server libatomic1)
command -v curl >/dev/null || need_pkgs+=(curl ca-certificates)
[ -n "$NODE_BIN" ] || command -v xz >/dev/null || need_pkgs+=(xz-utils)
export DEBIAN_FRONTEND=noninteractive
apt-get update
# Base images built long before the current apt index can have an older or
# half-installed openssh-client, so openssh-server's exact-version dependency
# fails. Repair, then let apt move the client along with the server, and only
# if that is not enough, upgrade the image's packages.
if ! apt-get install -y --no-install-recommends "${need_pkgs[@]}"; then
    echo "Retrying: repairing packages and installing openssh-client with openssh-server..."
    apt-get install -y --fix-broken
    if ! apt-get install -y --no-install-recommends "${need_pkgs[@]}" openssh-client; then
        echo "Retrying: upgrading the image's packages to match the apt index..."
        apt-get upgrade -y
        apt-get install -y --no-install-recommends "${need_pkgs[@]}" openssh-client
    fi
fi
rm -rf /var/lib/apt/lists/*

if [ -z "$NODE_BIN" ]; then
    case "$(uname -m)" in
        x86_64) arch=x64 ;;
        aarch64|arm64) arch=arm64 ;;
        *) echo "Unsupported architecture: $(uname -m)" >&2; exit 1 ;;
    esac
    base="https://nodejs.org/dist/latest-v${NODE_MAJOR}.x"
    line="$(curl -fsSL "$base/SHASUMS256.txt" | grep " node-v[0-9.]*-linux-${arch}.tar.xz$")"
    sum="${line%% *}"
    file="${line##* }"
    echo "Installing private Node.js ($file)..."
    curl -fsSL -o "/tmp/$file" "$base/$file"
    echo "$sum  /tmp/$file" | sha256sum -c -
    mkdir -p "$LIB/node"
    tar -xJf "/tmp/$file" -C "$LIB/node" --strip-components=1
    rm -f "/tmp/$file"
    NODE_BIN="$LIB/node/bin"
fi
echo "Using Node.js $("$NODE_BIN/node" --version) from $NODE_BIN"

PATH="$NODE_BIN:$PATH" "$NODE_BIN/npm" install -g --prefix "$LIB/t3" "t3@${T3_VERSION}"

cat > /usr/local/bin/t3 <<WRAPPER
#!/bin/sh
PATH="$NODE_BIN:\$PATH" exec "$LIB/t3/bin/t3" "\$@"
WRAPPER
chmod 755 /usr/local/bin/t3

install -m 755 "$(dirname "$0")/start.sh" "$LIB/start.sh"

# SSH server for `docker exec -i <container> /usr/local/share/t3-code/sshd -i`.
# It never listens on a port. Reaching it already takes docker on the host, so the
# remote user signs in without a password or key.
# The session's environment comes from ~/.ssh/environment, which start.sh writes from
# the dev container's own environment (containerEnv, remoteEnv).
ssh_user="${_REMOTE_USER:-}"
id "$ssh_user" >/dev/null 2>&1 || ssh_user=""
permit_root=no
[ "$ssh_user" = root ] && permit_root=yes
ssh-keygen -A
cat > "$LIB/sshd_config" <<SSHD
HostKey /etc/ssh/ssh_host_ed25519_key
HostKey /etc/ssh/ssh_host_rsa_key
HostKey /etc/ssh/ssh_host_ecdsa_key
UsePAM no
PermitRootLogin $permit_root
PermitUserEnvironment yes
PasswordAuthentication yes
PermitEmptyPasswords yes
KbdInteractiveAuthentication no
AllowTcpForwarding yes
PrintMotd no
Subsystem sftp internal-sftp
SSHD
# Started as root by `docker exec`. Before sshd, it keeps the login name `t3-code`
# pointing at the remote user (same uid, gid, home and shell), so one SSH
# configuration works for every container whatever its remote user is called. The
# remote user's uid can change after this script (updateRemoteUserUID), so the
# entry is checked on each connection.
cat > "$LIB/sshd" <<'WRAPPER'
#!/bin/sh
LIB=/usr/local/share/t3-code
u="$(cat "$LIB/remote-user" 2>/dev/null)"
if [ -n "$u" ] && ent="$(getent passwd "$u")"; then
    want="t3-code:x:$(echo "$ent" | cut -d: -f3-4):T3 Code:$(echo "$ent" | cut -d: -f6-7)"
    if [ "$(grep '^t3-code:' /etc/passwd)" != "$want" ]; then
        sed -i '/^t3-code:/d' /etc/passwd
        echo "$want" >> /etc/passwd
        if [ -f /etc/shadow ]; then
            sed -i '/^t3-code:/d' /etc/shadow
            echo "t3-code::::::::" >> /etc/shadow
        fi
    fi
fi
mkdir -p /run/sshd
exec /usr/sbin/sshd -f "$LIB/sshd_config" "$@"
WRAPPER
chmod 755 "$LIB/sshd"
if [ -n "$ssh_user" ]; then
    echo "$ssh_user" > "$LIB/remote-user"
    passwd -d "$ssh_user" >/dev/null
    [ "$ssh_user" = root ] || chown -R "$ssh_user:" "$LIB/t3"
fi

test -x "$LIB/t3/bin/t3"
echo "T3 Code installed at $LIB/t3"
