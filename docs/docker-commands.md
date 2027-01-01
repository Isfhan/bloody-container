# Docker's commands, one by one

Type `bctl` where you would type `docker`, with `sudo` in front. This page says what happens.

- **works**: everyday use works. It may not have every option that Docker has.
- **differs**: it works, but not quite as in Docker.
- **missing**: not there yet.

If you use an option we do not have, you get an error. It is never quietly ignored.

## Containers

| Docker | Here | Notes |
|---|---|---|
| `run`, `create` | works | [Options](#options-for-run) |
| `start` | works | without `-a` and `-i`: use `bctl attach` |
| `stop`, `restart` | works | `-t SECONDS` |
| `kill` | works | `-s SIGNAL` |
| `rm` | works | `-f`, `-v` |
| `ps`, `container ls` | works | `-a`, `-q`; no `--filter` or `--format` |
| `logs` | works | `-f`, `-t`, `-n` or `--tail`; no `--since` |
| `exec` | works | `-i`, `-t`, `-u`, `-w`, `-e`; no `-d`, though the API has it |
| `attach` | works | for containers with `-t` or `-i`; no Ctrl-P Ctrl-Q to leave |
| `cp` | works | `-` stands for a tar on stdin or stdout; for a path in a volume the container must be running |
| `inspect` | works | containers and images; no `--format` |
| `pause`, `unpause`, `rename`, `wait`, `top`, `port`, `diff` | works | `top` takes no `ps` options |
| `commit` | works | `-m`; not `-c` |
| `stats` | differs | prints memory once; live numbers are in the app and the API |
| `container prune` | works | asks first; `-f` |
| `update` | missing | |
| `export` | missing | |

## Images

| Docker | Here | Notes |
|---|---|---|
| `pull` | works | Linux images, for the CPU it runs on (amd64 or arm64) |
| `images`, `image ls` | works | `-q`; no `--filter` or `--format` |
| `rmi`, `image rm` | works | not `-f`; an image a container uses is not deleted |
| `tag`, `history` | works | |
| `save` | works | needs `-o FILE` |
| `load` | works | `bctl load FILE` or `-i FILE`; not from stdin |
| `build` | works | `-t`, `-f`, `--build-arg`, `--target`, `--label`, `--no-cache`; from a folder, not a URL or stdin. [Dockerfiles](#dockerfiles) |
| `image prune` | works | `-a`; asks first; `-f` |
| `import`, `search` | missing | |

## Volumes and the system

| Docker | Here | Notes |
|---|---|---|
| `volume ls`, `create`, `inspect`, `rm` | works | local volumes only; `create` takes only a name |
| `volume prune` | differs | removes named volumes that no container uses; asks first; `-f` |
| `system df` | works | |
| `system prune` | differs | `-a`, `--volumes`, `-f`; there is no build cache clean-up |
| `events` | works | no `--since` or `--filter`; the API has both |
| `info`, `system info` | works | as JSON |
| `version` | works | prints one line |

## Networks and registries

| Docker | Here | Notes |
|---|---|---|
| `network ls`, `create`, `inspect`, `rm`, `connect`, `disconnect` | works | bridge networks only |
| `network prune` | works | asks first; `-f` |
| `login`, `logout` | works | `-u`, `--password-stdin`; `-p` is refused, because other users of the machine could read it |
| `push` | works | tried against a test registry, not yet against one on the internet |

Containers on a network you made find each other by name. The names are in each container's `/etc/hosts` file. There is no DNS server, so the few programs
that only ask a DNS server do not find them.

## Compose files

`bctl compose` has `up`, `down`, `ps`, `logs`, `start`, `stop`, `restart`, `exec`, `pull`, `build` and `config`. There is no `run`, `cp` or `top`.

If your file uses something we do not support, `bctl compose` stops and names it. These are not supported: `tmpfs`, `init: true`, `ulimits`, `sysctls`, `secrets`, `configs`, `extends`,
`include`, `links`, `driver_opts`, more than one replica, and ports without a number for this machine.

`logging` takes the drivers `json-file` and `local`, and the options `max-size` and `max-file`; other options give a warning. `expose`, `develop`, `annotations` and resource `reservations` are accepted but do nothing.

## No plans yet

`swarm`, `service`, `stack`, `node`, `secret`, `config`, `context`, `plugin`, `buildx`, `manifest`, `trust`, `scout`.

## Options for run

These work as in Docker:

`-d` `--rm` `-i` `-t` `--name` `-e` `-v` `--mount` `-p` `-w` `-u` `-m` `--cpus` `--pids-limit` `--network` `--hostname`
`--network-alias` `--ip` `--add-host` `--stop-signal` `--stop-timeout` `--log-opt` `--health-cmd` `--no-healthcheck`
`--entrypoint` `--read-only` `--privileged` `--cap-add` `--cap-drop` `--security-opt no-new-privileges` `-l` `--restart`

With small differences:

- `-p` wants both ports, as in `8080:80`; there are no ranges and no `-P`.
- `-v` wants a full path or a volume's name in front; not `./here`. With only a place, as in `-v /data`, the container gets a volume of its own.
- Logs have a limit from the start: each container keeps 5 files of 20 MB, and then the oldest goes. Docker recommends the same sizes, but by itself it has no limit. Change it with `--log-opt max-size=50m` and `--log-opt max-file=10`; `max-size=-1` is no limit.
- `--mount` takes `type=bind` and `type=volume`, not `tmpfs`.
- `--restart` is for containers in the background. After a reboot they come back when `bctl daemon` starts.
- An image's `VOLUME` lines make volumes, as in Docker. So a database keeps its data when its container is deleted: `bctl volume ls` shows the volume, and `-v THAT-NAME:/folder` gives it to a new container. `rm -v` and `run --rm` delete such volumes, but never one that you named. In a project, `compose up` finds the same volume again, also after `compose down`.

Any other option is an error. Often missed: `--env-file`, `--init`, `--device`, `--tmpfs`, `--ulimit`, `--pull`, `--platform`.

## Dockerfiles

`FROM` (with stages and `AS`), `ARG`, `RUN`, `COPY`, `ADD`, `ENV`, `LABEL`, `WORKDIR`, `USER`, `CMD`, `ENTRYPOINT`, `SHELL`, `STOPSIGNAL`,
`EXPOSE`, `HEALTHCHECK` and `VOLUME` work, and so do heredocs and `.dockerignore`.
`TARGETARCH`, `TARGETOS`, `TARGETPLATFORM` and their `BUILD` twins are filled in.

- `COPY` takes `--from`, `--chown`, `--chmod` and `--link`.
- `ADD` also unpacks local archives; it does not fetch URLs.
- `RUN --mount` takes `type=cache` and `type=bind`, not secrets or SSH keys.
- What a later `RUN` writes in a `VOLUME` folder stays in the image.
- `ONBUILD` is not supported. One in the image you start `FROM` is passed over without a word.

## The docker command itself

You can also keep the real `docker` command and point it at this engine:

```sh
sudo bctl daemon &
sudo docker -H unix:///run/bloody.sock ps
```

`sudo bctl daemon stop` stops your containers and then the engine. Containers that you set to start by themselves come back when it starts again.

Use a `docker` command in the same Linux: the Windows one cannot reach the engine inside WSL. Our tests cover `run`, `exec`, `ps`,
`rm`, `stats` and `events` this way. The engine also answers what `images`, `pull`, `load`, `save`,
`inspect`, `logs`, `stop`, `cp`, `commit`, `top`, `diff`, `volume` and `system df` ask for.

`docker build` that way has not been tried: use `bctl build`.
