# How it works

What happens inside, for people who are curious or want to change it. You do not need any of this to use it.

File names are those in `src/`. The [list at the end](#where-things-are) says what each file does.

## The big picture

A container is an ordinary Linux program that has been given its own view of the machine: its own files, its own network, and its own list of
running programs. It is not a virtual machine. Bloody Container is one program, `bctl`, that sets this up.

![You use the desktop app or the bctl command. Both drive the engine, which runs in Linux and starts your containers.](images/how-it-fits.svg)

### A few words you will meet

| Word | What it means |
|---|---|
| Image | The files a program needs, packed up and ready to start |
| Layer | One part of an image; images can share them |
| Registry | A website that stores images, such as Docker Hub |
| Volume | A folder that stays when its container is deleted |
| Namespace | The Linux feature that gives a program its own view of the machine |
| Control group | The Linux feature that limits memory, processor time and the number of processes |
| Daemon | A program that runs in the background; here `bctl daemon`, which answers other programs |
| Shim | A small helper that stays with each running container |
| API | The way programs ask the engine for something |

And in more detail:

```text
desktop app ----> bctl dial-stdio --+
                                    +--> bctl daemon --+
docker command ---------------------+                  +--> shim --> your program
                                                       |
bctl run ----------------------------------------------+
```

Three things follow from how it is put together:

- **`bctl` does its work itself.** It does not need the daemon; that only serves the Docker API for other programs.
- **Everything it knows is in files** under `/var/lib/bloody`: `images`, `layers`, `containers`, `volumes`. Nothing important is only in memory.
- **The daemon can stop and start.** Your containers keep running, because each one belongs to its own shim.

## Starting a container

`run.blood` does this, in order:

1. **The shim** starts. In the background it is forked twice, so that it outlives the command that started it.
2. It makes a **control group** for the limits (`cgroup.blood`) and forks a child into new **namespaces**: its own mounts,
   processes, host name, shared memory and network.
3. The shim gives the child an address and a network cable, and publishes ports. The child waits until that is done.
4. The child **builds the file tree**. The image's layers are stacked read-only with overlayfs, and a private folder on top takes all
   changes. Then come `/proc`, `/dev`, `/sys`, your volumes, and `pivot_root`, which puts the host's files out of reach.
5. It **gives up power**: capabilities, system calls and user, as described [below](#keeping-a-container-in).
6. It **becomes your program**, which is process 1 in there.

The shim then copies output to the log, records how the program ended, takes the network rules away, and starts it again if the restart policy says so.
If the shim is killed, Linux ends the container with it.

After a reboot, containers with `--restart always` or `unless-stopped` come back when `bctl daemon` starts.

## Keeping a container in

Several locks, one behind the other:

- **Capabilities**, the separate powers of root: only the 14 that Docker leaves by default. A program that is not root has none.
- **System calls**, the requests a program makes to Linux: a filter (seccomp) lets through only those in Docker's default list (`sandbox.blood`).
- **Kernel files:** the sensitive parts of `/proc` and `/sys` are hidden or read-only.
- **Devices:** every mount is `nodev` except the few device files bound from the host, so a device node made inside does nothing.
- **Paths:** links in an image are followed inside the image's own root, never on the host. Archives are unpacked by a process that has made the
  target folder its root.
- **Descriptors:** everything inherited is closed before the program starts.

`--privileged` switches much of this off. There are no user namespaces, AppArmor or SELinux yet, and [nobody has audited any
of it](../SECURITY.md).

## Images and layers

An image is a small settings file and a list of layers; each layer is an archive of files. A layer's name is a fingerprint of its contents (SHA-256), so two
images that share a layer share the files (`store.blood`, `image.blood`).

Pulling means downloading an image (`registry.blood`). It asks the registry for the list of layers, then fetches up to four missing ones at a time. Each download
is checked against its fingerprint in that list, and again once it is unpacked. One wrong byte and the pull fails.

A build (`build.blood`) runs each `RUN` step in a container like any other and keeps what it changed as a new layer. A `RUN` step that has
not changed comes from the cache.

## Networking

The default network is a bridge, a network switch made of software, called `bloody0`. Its addresses are in `10.83.0.0/16`, and each container gets a virtual cable to it.
Links, addresses and routes are set by talking netlink to the kernel; `iptables` does address translation and published ports (`net.blood`).

`bctl network create` makes a further network: a bridge and a /24 of its own, with a record on disk (`networks.blood`). Networks cannot reach one another,
and none can reach this machine's loopback addresses. Containers on such a network find each other by name. **There is no DNS server for this**: the engine
writes the names and aliases into each member's `/etc/hosts` whenever a container starts, stops, connects or disconnects. So a program that asks a DNS
server directly, without looking at `/etc/hosts`, does not find them, and one that remembers an address does not notice a new one.

## Healthchecks

A healthcheck is a small test that shows whether your program still works. A process next to the container's shim runs it inside the container, as `bctl exec` would, and notes the results (`health.blood`).

## Compose

`bctl compose` reads the file (`compose_file.blood`) and starts what it asks for with the engine's own functions (`compose.blood`). Containers carry Docker's
labels, with a hash of their part of the file, so that `up` only makes those anew that changed. A key it does not know is an error.

The Projects page of the app needs only those labels. It groups the containers by them, reads from them who needs whom, and starts and stops them through the API in that order.

## Volumes

A named volume is a folder under `/var/lib/bloody/volumes`. A new, empty one is first filled with what the image has in that place, with the same owner,
so that programs that do not run as root can write there (`volumes.blood`).

## Terminals

With `-t` the shim opens a pseudo-terminal and keeps the outer end. Whoever attaches goes in through a socket that only root can reach, sees the last of what
was printed, and types (`console.blood`, `door.blood`).

## The API

`bctl daemon` serves part of the Docker Engine API on `/run/bloody.sock`, which only root can open. There is no TCP option, on purpose: whoever
reaches the API is root on that Linux.

Every connection gets a process of its own (`api.blood`). What is not supported is answered with an error, not ignored.

Two paths are our own additions around it. `/bloody/stats` sends the numbers of all running containers in one stream, and `bctl dial-stdio` joins its input and
output to the socket, for a Windows program behind `wsl.exe`.

Whatever changes something adds a line to a journal file. Clients that follow `/events` are woken by the kernel when it grows, so nobody has to keep asking
(`events.blood`).

## Where things are

The engine is in `src/`, the desktop app in `desktop/`. If you know Docker's source code, the last column shows where the same work is done there.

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
| `container.blood` | container records, stop, remove | moby `daemon/` |
| `logs.blood` | what containers print, in files that take turns | moby `daemon/logger` |
| `files.blood` | copying in and out, `diff`, `commit` | moby `daemon/` |
| `build.blood`, `ignore.blood` | Dockerfiles, `.dockerignore` | BuildKit |
| `events.blood` | what happened, as a journal clients can follow | moby `daemon/events` |
| `stats.blood` | live CPU, memory and process counts; `dial-stdio` | moby `daemon/stats` |
| `api.blood` | the Docker API on a Unix socket | moby `daemon/server` |
| `mcp.blood`, `mcp_tools.blood` | the server for assistants, its tools, and what it refuses | |
| `main.blood` | the command line | docker/cli |
