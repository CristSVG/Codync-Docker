# Running the host in Docker

`compose.yaml` builds `codync-host` from this checkout and runs it in a Linux container with Claude Code and Codex installed. Bots run inside the container: they see its files and the folders you mount, not the rest of the computer. The image is in `packaging/docker/`; nothing publishes it to a registry.

## Start it

Needs Docker with Compose. The first build compiles the host.

```sh
docker compose up -d --build
docker compose exec codync claude                     # sign in, then leave with /exit
docker compose exec codync codex login --device-auth
docker compose exec codync codync-host pair           # QR code; answer its question here
```

Sign in to the agents you use; one is enough. In the Codync app, signed in to an account, scan the QR code and check that both sides show the same 6 digits. Answer `y` to add the container to your account: the phone then reaches it from anywhere through the relay, with no open port.

Every `codync-host` command works the same way, such as `docker compose exec codync codync-host tui`. The host's API answers only callers inside the container, so a terminal UI or desktop app outside it can't connect, not even through the published port.

## Settings

Set these in the shell or in a `.env` file beside `compose.yaml` (git ignores it), then run `docker compose up -d --build` again.

| Variable | Default | What it does |
| --- | --- | --- |
| `CODYNC_NAME` | `codync-docker` | The computer's name in the apps |
| `CODYNC_UID`, `CODYNC_GID` | `1000` | The container user's ids. Set them to the owner of a project folder you mount (`id -u`, `id -g`) before the first start |
| `CODYNC_KEYRING_PASSWORD_FILE` | none | Turns on saved secrets, see below |
| `CODYNC_LISTEN`, `CODYNC_EXTERNAL_URL` | `127.0.0.1`, none | A direct connection, see below |

To work on a folder of the computer, mount it under `volumes` in `compose.yaml` (there is a commented line for it) and give the bot that path.

## Saved secrets

The host keeps connector credentials and API keys encrypted with a key from a keyring, never in plain text ([connector credentials](../features/connector-credentials.md)). A container has no keyring until you give it a password for one. Without it bots still chat, and saving such a secret fails with an error.

```sh
(umask 077; openssl rand -base64 32 > ~/.codync-keyring-password)
echo "CODYNC_KEYRING_PASSWORD_FILE=$HOME/.codync-keyring-password" >> .env
docker compose up -d
```

The container's user must be able to read the file, so its owner has to match `CODYNC_UID`. Keep the file: the keyring in the volume opens only with that password. Anything running as the container's user, its bots included, can read the password and the keyring, as on a desktop.

## Codex's sandbox

Codex runs commands in a sandbox of its own, which needs user namespaces. Docker's default seccomp profile refuses them, so at every permission level that uses the sandbox its commands fail with `bwrap: No permissions to create a new namespace`. Claude Code isn't affected.

Uncommenting `security_opt: [seccomp=unconfined]` in `compose.yaml` makes the sandbox work. It also takes Docker's system call filter off everything in the container, which leaves more of the computer's kernel open to a bot that runs hostile code. On a computer with AppArmor, such as Ubuntu, Docker's profile also refuses the mounts the sandbox makes, so it likely needs `apparmor=unconfined` as well (not tested). The other way is a permission level without the sandbox, where the container is the only boundary.

## Direct connections

A phone that isn't signed in, or a container you keep out of any account, needs an address it can dial. The container's own address is private to Docker, so name the computer's:

```sh
CODYNC_LISTEN=0.0.0.0
CODYNC_EXTERNAL_URL=http://192.168.1.20:19222
```

Port 19222 then answers the network with the end-to-end encrypted channel, a health check and local routine webhooks only ([Linux servers](linux-servers.md#reaching-it-from-the-phone)). Docker's published ports bypass `ufw`. With a reverse proxy on the same computer, keep `CODYNC_LISTEN` as it is, forward `/channel` to `127.0.0.1:19222` and set the proxy's URL.

## Data and updates

The `home` volume holds the container user's whole home folder: bots, chats, the computer's keys, agent sign-ins, and agents installed later with npm. `docker compose down` keeps it. `docker compose down -v` deletes it, and the phones have to pair again.

The host doesn't update itself here. Update with `git pull && docker compose up -d --build`. A restart ends the bots' running turns, unlike on a normal install. `CLAUDE_CODE_VERSION` and `CODEX_VERSION` in the Dockerfile pin the agents; `docker compose exec codync npm install -g @openai/codex@latest` puts a newer one in the volume, which wins over the image's from then on.

## Limits

- No remote screen or computer use: the image has no display or screen helper.
- The bots have no root. For more system packages, add them to the Dockerfile's `apt-get install`.
- Don't mount `/var/run/docker.sock`: it gives every bot root on the computer.
