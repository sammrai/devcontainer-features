# t3-code: client setup (instructions for an agent)

You are setting up the machine you run on, where the **T3 Code desktop app** is used, so the app can open a dev container that runs on a Docker host, as an SSH environment. Nothing is installed on the Docker host and no port is published: SSH reaches the host, and `docker exec` starts an SSH server inside the container only for the connection.

```
T3 Code desktop ──ssh──→ Docker host ──docker exec -i──→ container: sshd -i (per connection)
```

Work through the steps in order. Ask the user only for what you cannot find out yourself.

## 1. Find the Docker host and the dev container

- **Docker host**: the machine where the dev container runs. If the user did not name it, ask for the name they use with `ssh` (a `Host` in `~/.ssh/config`, or `user@hostname`). If the containers run on this same machine, there is no Docker host to go through (see step 3, "Same machine").
- Check that SSH to the host works without a prompt, and that docker works there without sudo:

  ```sh
  ssh -o BatchMode=yes <host> 'docker ps --format "{{.Names}}"'
  ```

  If SSH asks for a password or fails, stop and tell the user: they need key-based SSH to the host first. If docker fails with a permission error, the host user must be in the `docker` group.

- List the dev containers on the host and which have this feature. A container with the feature has `/usr/local/share/t3-code/sshd`:

  ```sh
  ssh <host> 'for c in $(docker ps -q); do printf "%s %s " "$c" "$(docker inspect -f "{{index .Config.Labels \"devcontainer.local_folder\"}}" "$c")"; docker exec "$c" test -x /usr/local/share/t3-code/sshd && echo t3-code || echo -; done'
  ```

  A container is named by the last component of its workspace folder (`devcontainer.local_folder`), for example `/home/me/myapp` → `myapp`. If the container you need shows `-`, the feature is not installed: the user must add `"ghcr.io/sammrai/devcontainer-features/t3-code:1": {}` to its `devcontainer.json` features and rebuild.

- Find the container's remote user (usually `vscode`):

  ```sh
  ssh <host> 'docker inspect -f "{{index .Config.Labels \"devcontainer.metadata\"}}" <container-id>' | grep -o '"remoteUser":"[^"]*"' | tail -1
  ```

## 2. Choose the alias

Each dev container is reached as `<folder>.dc`, for example `myapp.dc`. The folder name, not the container name, is used, because a rebuild gives the container a new name but keeps the folder. Matching is case-insensitive. If two running containers have folders with the same last component, the first one wins; tell the user.

## 3. Add the SSH configuration

Add this block to `~/.ssh/config` once; it covers every dev container on that host. Keep the markers so the block can be found and updated later. If the block is already there, update it instead of adding a second one. Replace `<host>` and `<user>`.

```
# >>> t3-code dev containers >>>
Host *.dc
  User <user>
  StrictHostKeyChecking accept-new
  UserKnownHostsFile ~/.ssh/known_hosts_t3-code
  ProxyCommand ssh <host> 'f=%h; f=${f%%.dc}; c=$(docker ps -q | xargs -r docker inspect -f "{{.Id}} {{index .Config.Labels \"devcontainer.local_folder\"}}" | awk -v f="/$f" "length(\$2)>=length(f) && tolower(substr(\$2,length(\$2)-length(f)+1))==tolower(f) {print \$1; exit}"); exec docker exec -i -u root "$c" /usr/local/share/t3-code/sshd -i'
# <<< t3-code dev containers <<<
```

Copy the `ProxyCommand` line exactly: the quoting is deliberate. `%%` is ssh's escape for a single `%`. A separate known-hosts file keeps the container host keys, which change on every rebuild, out of `~/.ssh/known_hosts`; `accept-new` records a new key, but a changed key for the same alias is still refused. After a rebuild, remove the alias from that file: `ssh-keygen -R <folder>.dc -f ~/.ssh/known_hosts_t3-code`.

**Same machine**: if the T3 Code desktop app runs on the Docker host itself, replace `ssh <host> '...'` with `sh -c '...'`, keeping the quoted command unchanged.

**Several Docker hosts**: use one block per host with a different suffix (for example `*.dc` and `*.dc2`), and change both `.dc` in that block's `ProxyCommand` to match.

## 4. Check the connection

```sh
ssh -o BatchMode=yes <folder>.dc 'id -un; command -v t3; readlink ~/.t3'
```

Expect the remote user, `/usr/local/bin/t3`, and the workspace's `.t3` folder. No password or key is asked for: reaching `sshd` already takes docker on the host, so the container's remote user signs in without one.

If it fails:
- `Connection closed by UNKNOWN port 65535` or an empty container id: the container is not running, or the alias does not match its folder (see step 1).
- `Host key verification failed`: the container was rebuilt; remove the old key as shown in step 3.

## 5. Add the environment in T3 Code

Tell the user to add an SSH environment in the T3 Code desktop app with the host `<folder>.dc`, then add a project in that environment with the folder `/workspaces/<folder>` (or the container's workspace folder if it was changed). The first connection starts the T3 Code server in the container over the SSH tunnel.

If the app answers that the address belongs to an environment it has already saved (`That address belongs to the saved <name>; add it as a route from that environment's settings instead`), the container's T3 Code was added before by another way, such as a published port. Its data is the same, so tell the user to open that saved environment's settings, add `<folder>.dc` as an SSH route there, and remove routes that no longer work.

Threads and projects are stored in the workspace's `.t3` folder, so they survive a rebuild. Suggest adding `.t3/` to the project's `.gitignore` if it is not there.
