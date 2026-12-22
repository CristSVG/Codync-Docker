# codync-host in a container, built from this checkout: docs/guides/docker.md
#   docker compose up -d --build        (compose.yaml at the repository root)

# Bookworm's glibc is older than the runtime image's, so what it links runs there.
FROM rust:1-bookworm AS build
WORKDIR /src
# Installs the toolchain host/ pins, whatever the base image has, in a layer of its own.
COPY host/rust-toolchain.toml host/
RUN cd host && rustup toolchain install
COPY host host
# What the host embeds from outside its folder: the apps' translations and announcements, the update key.
COPY apps/ios/Kit/Sources/CodyncKit/Resources/Languages apps/ios/Kit/Sources/CodyncKit/Resources/Languages
COPY apps/ios/Kit/Sources/CodyncUI/Resources/Announcements/announcements.json apps/ios/Kit/Sources/CodyncUI/Resources/Announcements/
COPY packaging/updates/host-public-key.txt packaging/updates/
# The published apps talk to a `main` host: a `dev` one has another port, data folder, cloud and link scheme.
ENV CODYNC_ENV=main
RUN --mount=type=cache,target=/usr/local/cargo/registry \
    --mount=type=cache,target=/src/host/target \
    cd host && cargo build --release --locked --bin codync-host && cp target/release/codync-host /usr/local/bin/

FROM node:24-bookworm-slim AS node

FROM ubuntu:24.04
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates curl dbus-daemon git gnome-keyring less openssh-client openssh-server procps python3 ripgrep tini \
    && rm -rf /var/lib/apt/lists/* /etc/ssh/ssh_host_*

COPY --from=node /usr/local/bin/node /usr/local/bin/
COPY --from=node /usr/local/lib/node_modules /usr/local/lib/node_modules
RUN ln -s ../lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm \
    && ln -s ../lib/node_modules/npm/bin/npx-cli.js /usr/local/bin/npx

ARG CLAUDE_CODE_VERSION=2.1.355
ARG CODEX_VERSION=0.179.0
RUN npm install -g --no-audit --no-fund \
        "@anthropic-ai/claude-code@${CLAUDE_CODE_VERSION}" "@openai/codex@${CODEX_VERSION}" \
    && npm cache clean --force

# The ids that own a project folder mounted from the computer.
ARG UID=1000
ARG GID=1000
RUN userdel --remove ubuntu \
    && groupadd --non-unique --gid "$GID" codync \
    && useradd --non-unique --uid "$UID" --gid "$GID" --create-home --shell /bin/bash codync

COPY --from=build /usr/local/bin/codync-host /usr/local/bin/
COPY --chmod=755 packaging/docker/entrypoint.sh /usr/local/bin/codync-entrypoint
COPY packaging/docker/sshd_config /etc/ssh/codync_sshd_config

USER codync
WORKDIR /home/codync
# What an agent's setup installs with npm goes in the home folder, so it is writable and outlives the container.
# The host reads the login shell's PATH and opens setup terminals in it; Docker sets no SHELL.
ENV SHELL=/bin/bash \
    NPM_CONFIG_PREFIX=/home/codync/.local \
    PATH=/home/codync/.local/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
VOLUME /home/codync
EXPOSE 19222 2222
HEALTHCHECK --interval=30s --timeout=5s --start-period=30s CMD curl -fsS http://127.0.0.1:19222/health > /dev/null
ENTRYPOINT ["tini", "--", "codync-entrypoint"]
CMD ["codync-host", "serve"]
