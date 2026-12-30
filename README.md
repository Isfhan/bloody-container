<p align="center"><img src="desktop/logo.svg" width="96" alt="A steel container with a red drop"></p>

# Bloody Container

A container engine and a desktop app, written entirely in [Blood](https://github.com/anomalyco/blood), that
Docker users can pick up with the commands they already know.

![The Containers screen of the desktop app](docs/images/containers.png)

It runs images built by Docker, builds its own from Dockerfiles, and serves enough of the Docker API for the
`docker` command to drive it. There is no C source in it: the engine, the command line and the window are all Blood.

> **Young, and an experiment.** Nobody has audited its security. Blood itself is pre-alpha: its ownership checker
> has known gaps and its TLS is unaudited. Do not use it for anything important, and do not run images you
> distrust with it.

**On this page:** [What it is](#what-it-is-and-is-not) · [Install](#install) · [First five minutes](#your-first-five-minutes) ·
[Coming from Docker](#coming-from-docker) · [Status](#status) · [Build and test](#build-and-test) · [Help out](#help-out)

## What it is, and is not

It is three things that work together:

- **The engine** runs, builds and looks after containers on Linux.
- **`bctl`** is its command. `bctl run`, `bctl ps` and `bctl logs` do what you would guess.
- **The desktop app** shows the same containers in a window on Windows. See [the desktop app](docs/desktop.md).

It is **not** a finished replacement for Docker, a Kubernetes, or a way to run code you do not trust. It keeps its
own images and containers, so it can sit beside Docker without touching it. How fast it is compared with Docker
has not been measured, so nothing is claimed here.

## Install

There is no ready-made download yet: you build it from source, which is one command once the tools are there.

### On Linux

You need x86-64 Linux with glibc 2.34 or newer (such as Ubuntu 22.04 or later), root, `iptables`, Clang 16 or
newer, and Blood 0.0.28. On Ubuntu 24.04:

```sh
sudo apt update && sudo apt install -y git curl clang iptables

# Blood 0.0.28, checked against its published checksums
base=https://github.com/anomalyco/blood/releases/download/v0.0.28
curl -fLO $base/blood-0.0.28-linux-x86_64.tar.gz && curl -fLO $base/SHA256SUMS.txt
grep "  blood-0.0.28-linux-x86_64.tar.gz$" SHA256SUMS.txt | sha256sum -c
mkdir -p ~/blood && tar xzf blood-0.0.28-linux-x86_64.tar.gz -C ~/blood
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

And your own image, from a folder with a Dockerfile:

```sh
sudo bctl build -t mine .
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

`docker build` does not work that way: use `bctl build`. The Windows `docker` command cannot reach a socket
inside WSL, so use one installed in the same Linux.

## Status

Works today:

- Run, stop, restart, pause, rename, remove, inspect; logs, live numbers, `exec`, terminals, copying files in and out
- Pull from public registries, with every download checked against its digest; `docker save` archives both ways
- Build from Dockerfiles, with stages and a cache
- Published ports, bind mounts, named volumes, restart policies, limits on memory, CPU and processes
- Confinement with Docker's default capabilities and system-call list, hidden kernel files and `nodev` mounts
- The desktop app on Windows: containers, logs, numbers, details, images and a form to run them

### In progress

Being written now, and not to be relied on until they move up:

- Networks with names of your own, and containers finding each other by name
- Compose files
- Registry logins and `push`
- `.dockerignore`

### Missing

- **Safety:** rootless mode, user namespaces, AppArmor and SELinux
- **Images:** zstd layers, registry proxies, arm64; file capabilities and other extended attributes in layers; device
  nodes in layers are left out
- **Dockerfiles:** heredocs, `RUN --mount`, `HEALTHCHECK`, `VOLUME`
- **Running:** health checks, IPv6, Swarm
- **App:** Linux and macOS versions, a tray icon, installers

Not exercised so far: memory, CPU and process limits under cgroup v2. The GitHub workflow here covers them.

What comes next is in [the roadmap](ROADMAP.md), and what changed in [the changelog](CHANGELOG.md).

## Build and test

```sh
blood check                       # types and ownership
blood test                        # unit tests
blood build -o bctl
sudo apt install -y busybox-static curl python3
sudo tests/e2e.sh ./bctl "$(command -v busybox)"    # end-to-end tests
sudo tests/features.sh ./bctl                   # volumes, copying, clean-up, restarts, terminals
```

`sudo bash try.sh` does the last part and more after a build: it checks the machine, pulls from Docker Hub, starts a
web server at <http://localhost:8088>, runs the test suite and writes it all to `try-log.txt`.

## Where things are

The engine is in `src/`, the app in `desktop/`. [How it works](docs/how-it-works.md) explains the engine piece by piece.

| File | What it does | Docker's counterpart |
|---|---|---|
| `kernel.blood` | libc and system-call bindings | Go's `x/sys/unix` |
| `run.blood` | namespaces, root file system, exec, the shim, restarts | runc, containerd-shim |
| `sandbox.blood` | capabilities, seccomp filter, hidden kernel files | runc, moby/profiles |
| `cgroup.blood` | memory, CPU and process limits, pausing, v1 and v2 | containerd/cgroups |
| `console.blood` | terminals and signals | containerd/console |
| `door.blood` | attaching to a background container | containerd-shim |
| `store.blood` | layers: unpack, pack, whiteouts, hashes | containerd snapshotters |
| `image.blood` | image configs, names, `load`, `save` | containerd, moby |
| `registry.blood` | pulling | containerd's resolver |
| `net.blood` | bridge, veth and routes over netlink, NAT, ports | libnetwork |
| `volumes.blood` | named volumes, disk use, clean-up | moby `volume/` |
| `container.blood` | container records, logs, stop, remove | moby `daemon/` |
| `files.blood` | copying in and out, `diff`, `commit` | moby `daemon/` |
| `build.blood` | Dockerfiles | BuildKit |
| `events.blood` | what happened, as a journal clients can follow | moby `daemon/events` |
| `stats.blood` | live CPU, memory and process counts; `dial-stdio` | moby `daemon/stats` |
| `api.blood` | the Docker API on a Unix socket | moby `daemon/server` |
| `main.blood` | the command line | docker/cli |

## Help out

Trying it and telling us what broke is the most useful thing you can do. [Contributing](CONTRIBUTING.md) says how, and
[the code of conduct](CODE_OF_CONDUCT.md) what we expect of each other. Found a security hole? Please read
[the security policy](SECURITY.md) first, and do not open a public issue.

## Licence

Apache 2.0, see [LICENSE](LICENSE). The system-call allowlist in `sandbox.blood` is generated from moby/profiles, also
Apache 2.0, see [NOTICE](NOTICE).

Docker is a trademark of Docker, Inc. This project is not affiliated with it or endorsed by it.
