# Bloody Container

A container engine written in [Blood](https://github.com/anomalyco/blood) 0.0.28, with no C source. It runs
images built by Docker, builds its own from Dockerfiles, and serves enough of the Docker API for the `docker`
command to drive it.

> **An experiment, not a product.** Blood is pre-alpha: its ownership checker has known gaps and its TLS is
> unaudited. Nobody has reviewed Bloody Container's security either. Do not run images you distrust with it.

## Try it on Linux

Needs x86-64 Linux with glibc 2.34 or newer (Ubuntu 22.04 and later), root and `iptables`.

```sh
sudo ./bloody run --rm alpine echo hello
sudo ./bloody run -d --name web -p 8080:80 nginx
sudo ./bloody build -t mine .
sudo ./bloody ps
```

State lives in `/var/lib/bloody`; set `BLOODY_ROOT` to move it.

## Try it on Windows

Containers need a Linux kernel, so on Windows this runs inside WSL 2, as Docker Desktop does. In PowerShell:

```powershell
wsl --install -d Ubuntu-24.04
```

Open the new **Ubuntu 24.04** app, go to this folder (`C:\code` is `/mnt/c/code`), and run:

```sh
sudo apt update && sudo apt install -y iptables busybox-static curl python3
sudo bash try.sh
```

`try.sh` checks the machine, pulls from Docker Hub, starts a web server at <http://localhost:8088> and runs the
test suite. It writes everything to `try-log.txt`. It can run beside Docker Desktop: files and images are
separate. WSL distributions share one Linux network, where Bloody Container adds its own bridge and firewall rules.

## Drive it with the `docker` command

```sh
sudo ./bloody daemon &
sudo docker -H unix:///run/bloody.sock ps
```

`run`, `ps`, `logs`, `exec`, `stop`, `rm`, `images`, `pull`, `load`, `save` and `inspect` work. `docker build` and
`docker compose` do not: use `bloody build`.

## Build it

Needs Clang 16+ and Blood 0.0.28.

```sh
blood test                       # unit tests
blood build -o bloody
sudo tests/e2e.sh ./bloody       # end-to-end tests
```

## Where things are

| File | What it does | Docker's counterpart |
|---|---|---|
| `kernel.blood` | libc and system-call bindings | Go's `x/sys/unix` |
| `run.blood` | namespaces, root file system, exec, the shim | runc, containerd-shim |
| `sandbox.blood` | capabilities, seccomp filter, hidden kernel files | runc, moby/profiles |
| `cgroup.blood` | memory, CPU and process limits, v1 and v2 | containerd/cgroups |
| `console.blood` | terminals and signals | containerd/console |
| `store.blood` | layers: unpack, pack, whiteouts, hashes | containerd snapshotters |
| `image.blood` | image configs, names, `load`, `save` | containerd, moby |
| `registry.blood` | pulling | containerd's resolver |
| `net.blood` | bridge, veth and routes over netlink, NAT, ports | libnetwork |
| `container.blood` | container records, logs, stop, remove | moby `daemon/` |
| `build.blood` | Dockerfiles | BuildKit |
| `events.blood` | what happened, as a journal clients can follow | moby `daemon/events` |
| `stats.blood` | live CPU, memory and process counts; `dial-stdio` | moby `daemon/stats` |
| `api.blood` | the Docker API on a Unix socket | moby `daemon/server` |
| `main.blood` | the command line | docker/cli |

## Not there yet

Rootless mode, user namespaces, AppArmor and SELinux, `push`, registry logins and proxies, zstd layers,
arm64, user-defined networks and DNS between containers, IPv6, restart policies, health checks, Compose,
Swarm, volume and image pruning, file capabilities and other extended attributes in layers, device nodes in layers (left out), `.dockerignore`,
Dockerfile heredocs, `RUN --mount`, `HEALTHCHECK` and `VOLUME`, and terminals over the API.

Not exercised so far: memory, CPU and process limits under cgroup v2. The GitHub workflow here covers them.

Docker is a trademark of Docker, Inc. This project is not affiliated with it.

## Licence

Apache 2.0, see `LICENSE`. The system-call allowlist in `sandbox.blood` is generated from moby/profiles, also
Apache 2.0, see `NOTICE`. What comes next is in `ROADMAP.md`.
