# t3-code: client setup (instructions for an agent)

You are setting up the machine you run on, where the **T3 Code desktop app** is used, so the app can open a dev container that runs on a Docker host, as an SSH environment. Nothing is installed on the Docker host and no port is published: SSH reaches the host, and `docker exec` starts an SSH server inside the container only for the connection.

```
T3 Code desktop ──ssh──→ Docker host ──docker exec -i──→ container: sshd -i (per connection)
```

Work through the steps in order. Ask the user only for what you cannot find out yourself.

## 1. Find the Docker host and the dev container

- **Docker host**: the machine where the dev container runs. If the user did not name it, ask for the name they use with `ssh` (a `Host` in `~/.ssh/config`, or `user@hostname`). If the containers run on this same machine, there is no Docker host to go through (see step 3, "Same machine").
- Check that SSH to the host works without a prompt, and that docker works there without sudo. The first part of the command picks rootless Docker when the host user has it (a non-interactive SSH command skips `~/.bashrc`, so a `DOCKER_HOST` set there is not seen); the SSH configuration in step 3 does the same:

  ```sh
  ssh -o BatchMode=yes <host> 's=/run/user/$(id -u)/docker.sock; [ -S $s ] && export DOCKER_HOST=${DOCKER_HOST:-unix://$s}; docker ps --format {{.Names}}'
  ```

  If SSH asks for a password or fails, stop and tell the user: they need key-based SSH to the host first. If docker fails with a permission error, the host user must be in the `docker` group.

- List the dev containers on the host and which have this feature. A container with the feature has `/usr/local/share/t3-code/sshd`:

  ```sh
  ssh <host> 's=/run/user/$(id -u)/docker.sock; [ -S $s ] && export DOCKER_HOST=${DOCKER_HOST:-unix://$s}; echo "home: $HOME"; for c in $(docker ps -q); do printf "%s %s %s " "$c" "$(docker inspect -f "{{index .Config.Labels \"devcontainer.local_folder\"}}" "$c")" "$(docker inspect -f "{{index .Config.Labels \"devcontainer.metadata\"}}" "$c" | grep -o "\"remoteUser\":\"[^\"]*\"" | tail -1)"; docker exec "$c" test -x /usr/local/share/t3-code/sshd && echo t3-code || echo -; done'
  ```

  Each line shows the container, its workspace folder on the host (for example `/home/me/myapp`), its remote user (usually `vscode`; `root` also works), and whether it has the feature. The last component of the folder (`myapp`) is `<folder>`. If the container you need shows `-`, the feature is not installed: the user must add `"ghcr.io/sammrai/devcontainer-features/t3-code:1": {}` to its `devcontainer.json` features and rebuild.

## 2. Choose the alias

Each dev container is reached as `<folder>.dc`, for example `myapp.dc`. The folder name, not the container name, is used, because a rebuild gives the container a new name but keeps the folder. The name must match the folder exactly, including case.

## 3. Add the SSH configuration

Add this block to `~/.ssh/config` once; it covers every dev container whose workspace folder is directly in the host user's home folder. Keep the markers so the block can be found and updated later. If the block is already there, update it instead of adding a second one. Replace `<host>` and `<user>` (the remote user from step 1) and nothing else: `$HOME` and `$(id -u)` are worked out on the host at each connection, so the block keeps working when the host user or its id changes.

Put the block **before any `Host *` block**: ssh uses the first value it finds for each option, so a `Host *` above it would override `User` and the other settings.

On macOS and Linux:

```
# >>> t3-code dev containers >>>
Host *.dc
  User <user>
  StrictHostKeyChecking accept-new
  UserKnownHostsFile ~/.ssh/known_hosts_t3-code
  ProxyCommand ssh -o ClearAllForwardings=yes <host> 'h=%n; s=/run/user/$(id -u)/docker.sock; [ -S $s ] && export DOCKER_HOST=${DOCKER_HOST:-unix://$s}; exec docker exec -i -u root $(docker ps -q -f label=devcontainer.local_folder=$HOME/${h%%.dc}) /usr/local/share/t3-code/sshd -i'
# <<< t3-code dev containers <<<
```

On Windows, write the `ProxyCommand` line **without the single quotes**; everything else is the same:

```
  ProxyCommand ssh -o ClearAllForwardings=yes <host> h=%n; s=/run/user/$(id -u)/docker.sock; [ -S $s ] && export DOCKER_HOST=${DOCKER_HOST:-unix://$s}; exec docker exec -i -u root $(docker ps -q -f label=devcontainer.local_folder=$HOME/${h%%.dc}) /usr/local/share/t3-code/sshd -i
```

macOS and Linux run `ProxyCommand` through a local shell, so the quotes keep `$...` and `;` for the host's shell. Windows OpenSSH starts it without a shell and does not treat single quotes as quotes, so the line reaches the host as written. Do not add double quotes or backslashes to either line.

Notes on the line:
- `%n` is the alias as typed (`%h` would be lowercased), and `%%` is ssh's escape for a single `%`.
- Rootless Docker is used when the host user has it (`/run/user/<uid>/docker.sock`), unless `DOCKER_HOST` is already set for non-interactive commands.
- `-o ClearAllForwardings=yes` keeps `LocalForward` and similar settings of the host's own `Host` block from being set up on every connection, where they would clash.
- A separate known-hosts file keeps the container host keys, which change on every rebuild, out of `~/.ssh/known_hosts`; `accept-new` records a new key, but a changed key for the same alias is still refused. After a rebuild, remove the alias from that file: `ssh-keygen -R <folder>.dc -f ~/.ssh/known_hosts_t3-code`.

**Workspace folder elsewhere**: if the workspace folder is not directly in the host user's home folder, replace `$HOME` with its parent folder, for example `$HOME/src` or `/srv/projects`.

**Same machine**: if the T3 Code desktop app runs on the Docker host itself (macOS or Linux), replace `ssh -o ClearAllForwardings=yes <host> '...'` with `sh -c '...'`, keeping the quoted command unchanged.

**Several parent folders, remote users or Docker hosts**: use one block for each, with a different suffix (for example `*.dc` and `*.dc2`), and change both `.dc` in that block to match.

## 4. Check the connection

```sh
ssh -o BatchMode=yes <folder>.dc 'id -un; command -v t3; readlink ~/.t3'
```

Expect the remote user, `/usr/local/bin/t3`, and the workspace's `.t3` folder. No password or key is asked for: reaching `sshd` already takes docker on the host, so the container's remote user signs in without one.

If it fails:
- `No such container: usr/local/share/t3-code/sshd` or `Connection closed`: no running container has the workspace folder `$HOME/<folder>` on the host. Check that the container is running, and the alias's spelling and case (see step 1).
- `Host key verification failed`: the container was rebuilt; remove the old key as shown in step 3.
- `Permission denied`: the container was built with an older version of the feature; rebuild it.

The SSH session gets the dev container's environment (`containerEnv`, `remoteEnv` such as `HOME` and proxy settings) as of the container's last start. When proxy variables are set, the feature also sets `NODE_USE_ENV_PROXY=1` and adds `localhost,127.0.0.1,::1` to `no_proxy`, so T3 Code's downloads use the proxy and its own local connection does not. After changing `remoteEnv`, restart the container.

## 5. Add the environment in T3 Code

Tell the user to add an SSH environment in the T3 Code desktop app with the host `<folder>.dc`, then add a project in that environment with the folder `/workspaces/<folder>` (or the container's workspace folder if it was changed). The first connection starts the T3 Code server in the container over the SSH tunnel.

If the app answers that the address belongs to an environment it has already saved (in Japanese: `そのアドレスは保存済みの <name> を名乗っています。代わりにその環境の設定からルートとして追加してください。`), the container's T3 Code was added before by another way, such as a published port. Its data is the same, so tell the user to open that saved environment's settings, add `<folder>.dc` as an SSH route there, and remove routes that no longer work.

Threads and projects are stored in the workspace's `.t3` folder, so they survive a rebuild. Suggest adding `.t3/` to the project's `.gitignore` if it is not there.
