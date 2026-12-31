# What each Docker command does here

Taken from `docs/docker-commands.md` in the source, which has the full list.

## Works as you know it

`run` `create` `start` `stop` `restart` `kill` `rm` `ps` `logs` `exec` `attach` `cp` `inspect` `pause` `unpause` `rename` `wait` `top` `port` `diff` `commit`
`pull` `push` `images` `rmi` `tag` `history` `save` `load` `build` `login` `logout` `volume` `network` `compose` `events` `info` `version`

With these limits:

| Command | Limit |
|---|---|
| `start` | no `-a`, no `-i`; use `bctl attach` |
| `ps`, `images` | `-q` works, `--filter` and `--format` do not |
| `logs` | `-f`, `-n`; no `--since`, no `-t` |
| `exec` | no `-d` |
| `rmi` | no `-f`; an image that a container uses stays |
| `save` | needs `-o FILE`; `load` needs a file, not stdin |
| `build` | `-t` `-f` `--build-arg` `--target` `--label` `--no-cache`; the source is a folder, not a URL or stdin |
| `cp` | `-` stands for a tar on stdin or stdout, as in Docker |
| `stats` | memory, once |
| `volume prune` | removes named volumes that no container uses |
| `login` | `--password-stdin`; `-p` is refused |

`prune` commands ask first. Without a terminal they stop; `-f` goes on without asking.

## Missing

`update` `export` `import` `search` `swarm` `service` `stack` `node` `secret` `config` `context` `plugin` `buildx` `manifest` `trust` `scout`

## Dockerfiles

Works: `FROM` with stages, `ARG` `RUN` `COPY` `ADD` `ENV` `LABEL` `WORKDIR` `USER` `CMD` `ENTRYPOINT` `SHELL` `STOPSIGNAL` `EXPOSE` `HEALTHCHECK`, heredocs, `.dockerignore`,
`COPY --from --chown --chmod --link`, `RUN --mount=type=cache` and `type=bind`.

Does not: `ADD` of a URL, `ONBUILD`, `RUN --mount=type=secret` or `ssh`. `VOLUME` is kept in the image but makes no volume.

## Compose

`bctl compose` has `up` `down` `ps` `logs` `start` `stop` `restart` `exec` `pull` `build` `config`. No `run`, `cp` or `top`.

A file with one of these is refused, and the message names it: `tmpfs` `init: true` `ulimits` `sysctls` `secrets` `configs` `extends` `include` `links` `driver_opts`,
more than one replica, a port without a number for this machine.

`bctl compose config` checks a file without starting anything.

## Networks

Containers on a network you made find each other by name through `/etc/hosts`. On the default `bridge` network they do not. There is no DNS server and no IPv6.
