# T3 Code

Lets the [T3 Code](https://github.com/pingdotgg/t3code) desktop app open this dev container as an SSH environment, through the Docker host. No port is published and nothing is installed on the Docker host.

```
T3 Code desktop ──ssh──→ Docker host ──docker exec──→ dev container
```

## Usage

Add the feature to `devcontainer.json`:

```json
{
  "features": {
    "ghcr.io/sammrai/devcontainer-features/t3-code:1": {}
  }
}
```

Then ask an agent on the machine where you use the T3 Code desktop app (for example in a T3 Code thread there) to set it up:

```
Follow https://raw.githubusercontent.com/sammrai/devcontainer-features/main/src/t3-code/SETUP.md to let T3 Code on this machine open my dev container "<workspace folder name>" running on "<ssh name of the Docker host>".
```

## What the feature installs

- The `t3` command (Node.js 20.11 or newer from the container, otherwise a private Node.js 22 kept off the `PATH`).
- An SSH server that never listens on a port. It runs only for a connection, started by `docker exec`. It takes the login name `t3-code` for the remote user, whatever that is called (also `root`), and signs in without a password or key, because reaching it already takes docker on the host.
- The dev container's environment (`containerEnv`, `remoteEnv`) in SSH sessions, written to `~/.ssh/environment` at each container start. With proxy variables set, it adds `NODE_USE_ENV_PROXY=1` and puts `localhost,127.0.0.1,::1` in `no_proxy`, so T3 Code uses the proxy for downloads but not for its own local connection.
- `~/.t3` pointing at `<workspace>/.t3`, so T3 Code's threads and projects survive a rebuild. Add `.t3/` to `.gitignore`.

## Options

| Option | Default | Description |
|--------|---------|-------------|
| `version` | `latest` | Version of the `t3` npm package |

## Why SSH: a workaround

T3 Code has no dev container support of its own, and this feature works around that with the desktop app's SSH environments. The direct way would be for the host's T3 Code to link the container's server as a linked environment, but T3 Code links over plain http only to loopback or Tailscale addresses, so it refuses a container's Docker address (`http://172.17.0.x:3773 is plain http, which would send the link's credentials unencrypted`). Getting around that needs a published port, a process on the host, T3 Connect or Tailscale, all of which this feature avoids.

Related upstream issues:

- [pingdotgg/t3code#26840](https://github.com/pingdotgg/t3code/issues/26840) (open): linked environments refuse plain http on a local network.
- [pingdotgg/t3code#29709](https://github.com/pingdotgg/t3code/pull/29709) (open PR): allow linking over plain http on a private network. Once merged, the host's T3 Code could link a container directly, without SSH, though the container's address changes with each rebuild.
- [pingdotgg/t3code#26450](https://github.com/pingdotgg/t3code/issues/26450) (open): linked environments pick a Tailscale IP that the same check rejects.
- [pingdotgg/t3code#2310](https://github.com/pingdotgg/t3code/issues/2310): request for dev container integration, closed without a dev container feature in T3 Code.
- [pingdotgg/t3code#27270](https://github.com/pingdotgg/t3code/issues/27270): another user reaching a dev container the same way (`ProxyCommand` → `docker exec` → `sshd -i`).

Docker's own T3 Code integration for Docker Sandboxes also uses an SSH environment ([docs](https://docs.docker.com/ai/sandboxes/integrations/t3-code/)).

Revisit this feature when T3 Code gains dev container support or #29709 is merged.

## Requirements

- Key-based SSH from the T3 Code machine (macOS, Linux or Windows) to the Docker host, and `docker` usable there without sudo (rootless Docker works too).
- The T3 Code desktop app. Browser and mobile clients cannot open SSH environments.
