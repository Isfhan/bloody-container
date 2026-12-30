![Bloody Container: a container engine and desktop app, written from scratch in Blood](docs/images/hero.png)

# Bloody Container

**Run containers with the commands you already know, on an engine and a desktop app written entirely in
[Blood](https://github.com/anomalyco/blood).**

Type `bctl` where you would type `docker`. It runs the images you already have, builds your Dockerfiles, starts your
compose files, and shows it all in a native window. It is free and open source, and stays that way: see [the licence](#licence).

```sh
sudo bctl run -d --name web -p 8080:80 nginx
```

[Install](#install) · [First five minutes](#your-first-five-minutes) · [Coming from Docker](#coming-from-docker) ·
[Size and memory](#size-and-memory) · [What works](#what-works) · [Help out](#help-out)

> **Young, and an experiment.** Nobody has audited its security. Blood itself is pre-alpha: its ownership checker
> has known gaps and its TLS is unaudited. Do not use it for anything important, and do not run images you
> distrust with it.

## See it

| | |
|---|---|
| ![A terminal inside a container](docs/images/terminal.png) **A terminal in every container.** Click one, start typing. | ![The log of a container](docs/images/logs.png) **Logs that keep up.** Follow, search and copy. |
| ![The form that runs an image](docs/images/run.png) **Run an image from a form.** It shows the `bctl` command that does the same. | ![The Clean up screen](docs/images/cleanup.png) **See what takes room.** Nothing goes without a question. |

## What it is, and is not

It is three things that work together:

- **The engine** runs, builds and looks after containers on Linux.
- **`bctl`** is its command. `bctl run`, `bctl ps` and `bctl logs` do what you would guess.
- **The desktop app** shows the same containers in a window on Windows. See [the desktop app](docs/desktop.md).

It is **not** a finished replacement for Docker, a Kubernetes, or a way to run code you do not trust. It keeps its
own images and containers, so it can sit beside Docker without touching it.

## Install

There is no ready-made download yet: you build it from source, which is one command once the tools are there.

### On Linux

You need Linux on x86-64 or arm64 with glibc 2.34 or newer (such as Ubuntu 22.04 or later), root, `iptables`, Clang 16 or
newer, and Blood 0.0.28. On Ubuntu 24.04:

```sh
sudo apt update && sudo apt install -y git curl clang iptables

# Blood 0.0.28, checked against its published checksums
base=https://github.com/anomalyco/blood/releases/download/v0.0.28
blood=blood-0.0.28-linux-$(uname -m | sed s/aarch64/arm64/).tar.gz
curl -fLO $base/$blood && curl -fLO $base/SHA256SUMS.txt
grep "  $blood\$" SHA256SUMS.txt | sha256sum -c
mkdir -p ~/blood && tar xzf $blood -C ~/blood
export PATH="$HOME/blood:$PATH"

git clone https://github.com/Isfhan/bloody-container && cd bloody-container
blood build -o bctl
sudo install bctl /usr/local/bin/bctl
```

To remove it, delete `/usr/local/bin/bctl` and `/var/lib/bloody`, where it keeps images, containers and volumes.
Stop and remove your containers first. Set `BLOODY_ROOT` to keep them somewhere else.

### On Windows

Containers need a Linux kernel, so on Windows the engine lives inside WSL 2. In PowerShell:

```powershell
wsl --install -d Ubuntu-24.04
```

Open the new **Ubuntu 24.04** app and follow the Linux steps in it. It can run beside Docker Desktop: files and
images are separate. WSL distributions share one Linux network, where Bloody Container adds its own bridge and
firewall rules.

The desktop app is built separately, on Windows: see [the desktop app](docs/desktop.md).

## Your first five minutes

```sh
sudo bctl run --rm alpine echo hello              # fetch a small image, run one command, tidy up
sudo bctl run -d --name web -p 8080:80 nginx      # a web server in the background
sudo bctl ps                                      # there it is
```

Open <http://localhost:8080>. Then look around inside, and clean up:

```sh
sudo bctl logs web                                # what it printed
sudo bctl exec -it web sh                         # a shell in the container; type exit to leave
sudo bctl stop web && sudo bctl rm web
```

Data that should outlive a container goes in a volume, and `--restart` keeps a service going:

```sh
sudo bctl run -d --name db --restart unless-stopped \
    -e POSTGRES_PASSWORD=change-me -v pgdata:/var/lib/postgresql/data postgres:17
sudo bctl volume ls
```

Your own image, from a folder with a Dockerfile, and a whole project from its compose file:

```sh
sudo bctl build -t mine .
sudo bctl compose up -d
```

`bctl help` lists everything.

## Coming from Docker

Mostly, type `bctl` where you typed `docker`.

| You want to | Docker | Here |
|---|---|---|
| Run something | `docker run -d -p 8080:80 nginx` | `bctl run -d -p 8080:80 nginx` |
| See what runs | `docker ps -a` | the same |
| Get a shell | `docker exec -it web sh` | the same |
| Follow a log | `docker logs -f --tail 100 web` | the same |
| Build | `docker build -t mine .` | the same, for [most Dockerfiles](docs/docker-commands.md#dockerfiles) |
| Start a project | `docker compose up -d` | `bctl compose up -d` |
| Join containers | `docker network create shop` | the same |
| Send an image to a registry | `docker login`, `docker push` | the same |
| Keep data | `docker volume create data` | the same |
| Copy files | `docker cp web:/etc/hosts .` | the same |
| Move an image over from Docker | `docker save -o nginx.tar nginx` | `bctl load nginx.tar` |
| Clean up | `docker system prune` | `bctl system prune` |

[Every Docker command, one by one](docs/docker-commands.md) says what works, what differs and what is missing.

You can also keep the `docker` command and point it at this engine:

```sh
sudo bctl daemon &
sudo docker -H unix:///run/bloody.sock ps
```

`docker build` has not been tried that way: use `bctl build`. The Windows `docker` command cannot reach a socket
inside WSL, so use one installed in the same Linux.

## Size and memory

| What | Measured |
|---|---|
| The engine and `bctl`, one file | 4.5 MB |
| The desktop app, one file | 4.1 MB |
| The engine's daemon, idle | 2.8 MB of memory |
| What each running container adds, besides your program | about 0.65 MB |
| `bctl run --rm --net none alpine true`, start to finish | 6.3 ms |
| The same with a network of its own | 189 ms |

Times are the middle one of 21 runs, with the image already there. All of it was measured on 30 December 2026 on one laptop
(Core i7-1165G7, WSL 2, kernel 5.15), and will differ on yours. On Windows, WSL needs memory of its own on top.

**We have not compared it with Docker yet**, so we do not say it is faster. That needs both doing the same work on the same
machine, and it is on [the roadmap](ROADMAP.md).

## What works

- **Containers:** run, stop, restart, pause, rename, inspect; logs, live numbers, `exec`, terminals, copying files; restart policies
  and health checks
- **Images:** pull and push, registry logins, every download checked against its digest, `docker save` archives both ways
- **Builds:** Dockerfiles with stages, a cache, heredocs, `RUN --mount` and `.dockerignore`
- **Networks:** published ports, networks of your own, containers finding each other by name
- **Compose:** `up`, `down`, `ps`, `logs`, `exec`, `build` and more, for [most compose files](docs/docker-commands.md#compose-files)
- **Storage and limits:** named volumes, bind mounts, limits on memory, CPU and processes
- **Confinement:** Docker's default capabilities and system-call list, hidden kernel files and `nodev` mounts
- **The desktop app on Windows:** containers, terminals, logs, numbers, images, volumes and cleaning up

### Missing

- **Safety:** rootless mode, user namespaces, AppArmor and SELinux
- **Machines:** the desktop app on Linux and macOS
- **Images:** registry proxies; file capabilities and other extended attributes in layers; device nodes in layers are left out
- **Running:** IPv6, a DNS server for container names (they are in `/etc/hosts`), Swarm
- **App:** a tray icon, installers

Not tried so far: logging in or pushing to a registry on the internet (only to a test one), and the real `docker compose` command against
this engine.

What comes next is in [the roadmap](ROADMAP.md), and what changed in [the changelog](CHANGELOG.md).

## Build and test

```sh
blood check                       # types and ownership
blood test                        # unit tests
blood build -o bctl
sudo apt install -y busybox-static curl python3
sudo tests/e2e.sh ./bctl "$(command -v busybox)"    # end-to-end tests
sudo tests/features.sh ./bctl                       # volumes, copying, clean-up, restarts, terminals
sudo tests/registry.sh ./bctl "$(command -v busybox)"   # logins, pushing, builds
sudo tests/compose.sh ./bctl "$(command -v busybox)"    # networks, health checks, compose files
```

`sudo bash try.sh` does the last part and more after a build: it checks the machine, pulls from Docker Hub, starts a
web server at <http://localhost:8088>, runs the test suite and writes it all to `try-log.txt`.

## Where things are

The engine is in `src/`, the app in `desktop/`. [How it works](docs/how-it-works.md) explains the engine piece by piece.

| File | What it does | Docker's counterpart |
|---|---|---|
| `kernel.blood` | libc and system-call bindings | Go's `x/sys/unix` |
| `run.blood` | namespaces, root file system, exec, the shim, restarts | runc, containerd-shim |
| `cpu.blood` | what differs between x86-64 and arm64 | |
| `sandbox.blood` | capabilities, seccomp filter, hidden kernel files | runc, moby/profiles |
| `cgroup.blood` | memory, CPU and process limits, pausing, v1 and v2 | containerd/cgroups |
| `console.blood` | terminals and signals | containerd/console |
| `door.blood` | attaching to a background container | containerd-shim |
| `store.blood` | layers: unpack, pack, whiteouts, hashes | containerd snapshotters |
| `image.blood` | image configs, names, `load`, `save` | containerd, moby |
| `registry.blood`, `push.blood`, `login.blood` | pulling, pushing, registry logins | containerd's resolver |
| `net.blood` | bridge, veth and routes over netlink, NAT, ports | libnetwork |
| `networks.blood`, `networks_api.blood` | networks with names | libnetwork |
| `compose.blood`, `compose_file.blood` | compose files | docker/compose |
| `health.blood` | health checks | moby `daemon/health` |
| `volumes.blood` | named volumes, disk use, clean-up | moby `volume/` |
| `container.blood` | container records, logs, stop, remove | moby `daemon/` |
| `files.blood` | copying in and out, `diff`, `commit` | moby `daemon/` |
| `build.blood`, `ignore.blood` | Dockerfiles, `.dockerignore` | BuildKit |
| `events.blood` | what happened, as a journal clients can follow | moby `daemon/events` |
| `stats.blood` | live CPU, memory and process counts; `dial-stdio` | moby `daemon/stats` |
| `api.blood` | the Docker API on a Unix socket | moby `daemon/server` |
| `main.blood` | the command line | docker/cli |

## Help out

Trying it and telling us what broke is the most useful thing you can do. [Contributing](CONTRIBUTING.md) says how, and
[the code of conduct](CODE_OF_CONDUCT.md) what we expect of each other. Found a security hole? Please read
[the security policy](SECURITY.md) first, and do not open a public issue.

## Licence

[GNU AGPL, version 3](LICENSE). In plain words, and the licence itself is what counts:

- Anyone may use it, for anything, at work too, without paying. Running your own programs in it does not touch their licence.
- Anyone may change it and share it.
- Whoever passes on a changed version, or lets others use one over a network, must give those people its source under the
  same licence. So nobody can take it, close it and sell it as their own secret.

The name and the logo are not part of that: a changed version needs its own. The system-call allowlist in
`sandbox.blood` is generated from moby/profiles, which is Apache 2.0: see [NOTICE](NOTICE).

Docker is a trademark of Docker, Inc. This project is not affiliated with it or endorsed by it.
