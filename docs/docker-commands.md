# Docker's commands, one by one

What happens if you type `bctl` where you would type `docker`. **Works** means the everyday use is there, not every option Docker has:
an option we lack is an error, never ignored. All of them need root.

## Containers

| Docker | Here | Notes |
|---|---|---|
| `run`, `create` | works | [Options](#options-for-run) |
| `start` | works | without `-a` and `-i`: use `bctl attach` |
| `stop`, `restart` | works | `-t SECONDS` |
| `kill` | works | `-s SIGNAL` |
| `rm` | works | `-f` |
| `ps`, `container ls` | works | `-a`, `-q`; no `--filter` or `--format` |
| `logs` | works | `-f`, `-n` or `--tail`; no `--since` or `-t` |
| `exec` | works | `-t`, `-u`, `-w`, `-e`; stdin is always open; no `-d` |
| `attach` | works | for containers with `-t` or `-i`; no Ctrl-P Ctrl-Q to leave |
| `cp` | works | no `-` for a tar on stdin or stdout; for a path in a volume the container must be running |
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
| `pull` | works | public images; linux/amd64 only |
| `images`, `image ls` | works | `-q`; no `--filter` or `--format` |
| `rmi`, `image rm` | works | not `-f`; an image a container uses is not deleted |
| `tag`, `history` | works | |
| `save` | works | needs `-o FILE` |
| `load` | works | `bctl load FILE` or `-i FILE`; not from stdin |
| `build` | works | `-t`, `-f`, `--build-arg`, `--no-cache`; from a folder, not a URL or stdin. [Dockerfiles](#dockerfiles) |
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

## In progress

Being written now:

| Docker | Notes |
|---|---|
| `network` and `--network NAME` | today `--network` takes `bridge`, `none` or `host` |
| `compose` | |
| `login`, `logout`, `push` | |
| `.dockerignore` | today everything in the folder can be copied, and the file is ignored |

## No plans yet

`swarm`, `service`, `stack`, `node`, `secret`, `config`, `context`, `plugin`, `buildx`, `manifest`, `trust`, `scout`.

## Options for run

These work as in Docker:

`-d` `--rm` `-i` `-t` `--name` `-e` `-v` `--mount` `-p` `-w` `-u` `-m` `--cpus` `--pids-limit` `--network` `--hostname`
`--entrypoint` `--read-only` `--privileged` `--cap-add` `--cap-drop` `--security-opt no-new-privileges` `-l` `--restart`

With small differences:

- `-p` wants both ports, as in `8080:80`; there are no ranges and no `-P`.
- `-v` wants a full path or a volume's name in front; not `./here`, and no volume without a name.
- `--mount` takes `type=bind` and `type=volume`, not `tmpfs`.
- `--restart` is for containers in the background. After a reboot they come back when `bctl daemon` starts.
- An image's `VOLUME` lines do not make volumes.

Any other option is an error. Often missed: `--env-file`, `--init`, `--add-host`, `--device`, `--tmpfs`, `--ulimit`, `--health-cmd`, `--pull`, `--platform`.

## Dockerfiles

`FROM` (with stages and `AS`), `ARG`, `RUN`, `COPY`, `ADD`, `ENV`, `LABEL`, `WORKDIR`, `USER`, `CMD`, `ENTRYPOINT`, `SHELL`, `STOPSIGNAL`
and `EXPOSE` work.

- `COPY` takes `--from`, `--chown`, `--chmod` and `--link`.
- `ADD` copies files like `COPY`; it does not fetch URLs or unpack archives.
- Not supported: heredocs, `RUN --mount`, `HEALTHCHECK`, `VOLUME`, `ONBUILD`.

## The docker command itself

`sudo bctl daemon` lets the real `docker` command use this engine: `sudo docker -H unix:///run/bloody.sock ps`. The test suite covers `run`, `exec`, `ps`,
`rm`, `stats` and `events` that way, on machines that have a Linux `docker` command. The API also answers what `images`, `pull`, `load`, `save`,
`inspect`, `logs`, `stop`, `cp`, `commit`, `top`, `diff`, `volume` and `system df` ask for.

`docker build` does not work: use `bctl build`.
