#!/usr/bin/env bash
# Runs on every container start (postStartCommand), as the remote user, in the workspace folder.
#
# Keep T3 Code's data in the workspace, so a rebuild comes back as the same
# environment with its threads. The desktop app starts `t3 serve` over SSH with
# the default home (~/.t3), so ~/.t3 points there.
set -eu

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
