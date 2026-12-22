#!/bin/sh
# Starts the host, after a keyring when the container has a password for one. The host keeps connector credentials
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

exec "$@"
