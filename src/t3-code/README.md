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
- An SSH server that never listens on a port. It runs only for a connection, started by `docker exec`. The remote user signs in without a password or key, because reaching it already takes docker on the host.
- `~/.t3` pointing at `<workspace>/.t3`, so T3 Code's threads and projects survive a rebuild. Add `.t3/` to `.gitignore`.

## Options

| Option | Default | Description |
|--------|---------|-------------|
| `version` | `latest` | Version of the `t3` npm package |

## Requirements

- Key-based SSH from the T3 Code machine to the Docker host, and `docker` usable there without sudo.
- The T3 Code desktop app. Browser and mobile clients cannot open SSH environments.
