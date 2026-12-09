#!/usr/bin/env bash
# Runs on every container start (postStartCommand), as the remote user, in the workspace folder,
# with the dev container's environment (containerEnv, remoteEnv) applied.
set -eu

# Keep T3 Code's data in the workspace, so a rebuild comes back as the same
# environment with its threads. The desktop app starts `t3 serve` over SSH with
# the default home (~/.t3), so ~/.t3 points there.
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

# SSH sessions start with a clean environment. Give them this one (proxies, HOME,
# PATH, ...) through ~/.ssh/environment, which sshd reads from the passwd home.
if [ -n "${http_proxy:-}${https_proxy:-}${HTTP_PROXY:-}${HTTPS_PROXY:-}" ]; then
    # Node's fetch reads the proxy variables only with NODE_USE_ENV_PROXY, and then
    # also sends loopback through the proxy unless no_proxy lists it; the desktop
    # app talks to t3 over 127.0.0.1.
    np=""
    for h in $(printf '%s,%s,localhost,127.0.0.1,::1' "${no_proxy:-}" "${NO_PROXY:-}" | tr ',' ' '); do
        case ",$np," in *",$h,"*) ;; *) np="${np:+$np,}$h" ;; esac
    done
    export no_proxy="$np" NO_PROXY="$np" NODE_USE_ENV_PROXY="${NODE_USE_ENV_PROXY:-1}"
fi
pw_home="$(getent passwd "$(id -un)" | cut -d: -f6)"
if [ -n "$pw_home" ] && [ -w "$pw_home" ]; then
    mkdir -p "$pw_home/.ssh"
    chmod 700 "$pw_home/.ssh"
    tmp="$pw_home/.ssh/environment.t3-code.$$"
    {
        echo "# Written by the t3-code dev container feature at container start."
        # The SSH login name is t3-code; keep the session's names those of this user.
        echo "USER=$(id -un)"
        echo "LOGNAME=$(id -un)"
        while IFS= read -r -d '' kv; do
            case "${kv%%=*}" in
                PWD|OLDPWD|SHLVL|_|TERM|COLORTERM|TERM_PROGRAM*|HOSTNAME|MAIL|USER|LOGNAME) continue ;;
                SSH_*|VSCODE_*|REMOTE_CONTAINERS*|BROWSER|GIT_ASKPASS|DISPLAY|WAYLAND_DISPLAY|XDG_RUNTIME_DIR) continue ;;
            esac
            case "$kv" in *$'\n'*) continue ;; esac
            printf '%s\n' "$kv"
        done < <(env -0)
    } > "$tmp"
    chmod 600 "$tmp"
    mv "$tmp" "$pw_home/.ssh/environment"
fi
