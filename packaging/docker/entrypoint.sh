#!/bin/sh
# Starts the host, after a keyring when the container has a password for one and an SSH server when it has a key. The host keeps connector credentials
# and API keys encrypted with a key from the Secret Service and has no other place for it (docs/guides/docker.md).
set -eu

password=/run/secrets/keyring_password
# Without a password compose mounts /dev/null here, which isn't a regular file.
if [ -f "$password" ]; then
  if [ ! -r "$password" ]; then
    echo "codync: user $(id -u) can't read the keyring password file; give that user read access to it" >&2
    exit 1
  fi
  if [ -z "$(cat "$password")" ]; then
    echo "codync: the keyring password file is empty" >&2
    exit 1
  fi
  DBUS_SESSION_BUS_ADDRESS=$(dbus-daemon --session --fork --print-address)
  export DBUS_SESSION_BUS_ADDRESS
  # Without the newline an editor adds, so the password stays the same however the file was written.
  printf %s "$(cat "$password")" | gnome-keyring-daemon --unlock --components=secrets > /dev/null
fi

# The keys that were set last time go when the variable does.
ssh=$HOME/.codync-ssh
rm -f "$ssh/authorized_keys"
if [ -n "${CODYNC_SSH_KEY:-}" ]; then
  (umask 077 && mkdir -p "$ssh" && printf '%s\n' "$CODYNC_SSH_KEY" > "$ssh/authorized_keys")
  # Only public keys: a private one pasted by mistake stops here.
  if ! ssh-keygen -l -f "$ssh/authorized_keys" > /dev/null 2>&1 || grep -q 'PRIVATE KEY' "$ssh/authorized_keys"; then
    rm -f "$ssh/authorized_keys"
    echo "codync: CODYNC_SSH_KEY isn't an SSH public key (the one line in a .pub file)" >&2
    exit 1
  fi
  # Kept in the volume, so the container stays the same computer to the ones that trust it.
  [ -f "$ssh/host_key" ] || ssh-keygen -q -t ed25519 -N '' -C codync -f "$ssh/host_key"
  /usr/sbin/sshd -f /etc/ssh/codync_sshd_config
fi

exec "$@"
