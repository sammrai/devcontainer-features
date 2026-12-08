# T3 Code server

Runs a [T3 Code](https://github.com/pingdotgg/t3code) server in the dev container and lets the T3 Code on the host link it as an environment. No port is published: you open only the host's T3 Code, and its agents work in the container through the link.

```
other machines ──→ host's T3 Code (:3773) ──link──→ container's T3 Code (:3773)
```

## Usage

```json
{
  "features": {
    "ghcr.io/sammrai/devcontainer-features/t3-code:1": {}
  }
}
```

On the host, install the bridge once:

```bash
curl -fsSL https://raw.githubusercontent.com/sammrai/devcontainer-features/main/host/install.sh | sh
```

## What the feature does

- Installs the `t3` npm package. It uses the container's Node.js when it is 20.11 or newer, otherwise a private Node.js 22 under `/usr/local/share/t3-code/node` that stays off the `PATH`.
- On every container start, runs `t3 serve --host 0.0.0.0 --port 3773` in the workspace folder (log: `/tmp/t3-serve.log`).
- Keeps the server's data in `<workspace>/.t3`, with `~/.t3` pointing there, so a rebuild comes back as the same environment and the host's link keeps working. Add `.t3/` to the workspace's `.gitignore`. If `T3CODE_HOME` is set, it is used instead.
- Turns on `linkedEnvironmentsEnabled` in the server's settings, so the host can link to it.

## Options

| Option | Default | Description |
|--------|---------|-------------|
| `version` | `latest` | Version of the `t3` npm package |

## Host bridge

The host's T3 Code links to another environment over plain http only on loopback or Tailscale, so it cannot link to a container's Docker IP directly. [`t3-code-bridge`](../../host/t3-code-bridge) is a systemd user service on the host that, for each running container with this feature:

1. forwards `127.0.0.1:<port>` to the container's IP on port 3773 (ports start at 3780; each environment keeps its port, and a new container IP is followed),
2. links the environment to the host's T3 Code, getting the pairing code with `docker exec <container> t3 pair`.

Requirements on the host: Linux with Docker (the container IPs must be reachable from the host, which Docker Desktop on macOS/Windows does not allow), `python3`, `systemd --user`, the `t3` command, and `docker` usable without sudo.

Settings, as `Environment=` lines in `~/.config/systemd/user/t3-code-bridge.service`:

| Variable | Default | Description |
|----------|---------|-------------|
| `T3_CODE_BRIDGE_BASE_PORT` | `3780` | First local port to hand out |
| `T3_CODE_BRIDGE_ACCESS` | t3's default | `--access` for new links (`read-only`, `approval-required`, `auto-accept-edits`, `auto`, `full-access`) |
| `T3_CODE_BRIDGE_INTERVAL` | `10` | Seconds between scans |

Logs: `journalctl --user -u t3-code-bridge -f`. Linked environments: `t3 environment list`.
