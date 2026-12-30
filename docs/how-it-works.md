# How it works

What happens inside, for people who are curious or want to change it. File names are those in `src/`.

## The big picture

A container is an ordinary Linux process that has been given its own view of the machine. There is no virtual machine in it.
Bloody Container is one program, `bctl`, that sets such processes up.

```text
desktop app ----> bctl dial-stdio --+
                                    +--> bctl daemon --+
docker command ---------------------+                  +--> shim --> your program
                                                       |
bctl run ----------------------------------------------+
```

Three things follow from how it is put together:

- **`bctl` does its work itself.** It does not need the daemon; that only serves the Docker API for other programs.
- **State is files** under `/var/lib/bloody`: `images`, `layers`, `containers`, `volumes`. Nothing important is only in memory.
- **The daemon can come and go.** Each running container belongs to a small process of its own, the shim, not to the daemon.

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
If the shim is killed, the kernel ends the container with it.

After a reboot, containers with `--restart always` or `unless-stopped` come back when `bctl daemon` starts.

## Keeping a container in

- **Capabilities:** the same 14 that Docker leaves by default. A program that is not root has none.
- **System calls:** a seccomp filter generated from moby's default profile (`sandbox.blood`).
- **Kernel files:** the sensitive parts of `/proc` and `/sys` are hidden or read-only.
- **Devices:** every mount is `nodev` except the few device files bound from the host, so a device node made inside does nothing.
- **Paths:** links in an image are followed inside the image's own root, never on the host. Archives are unpacked by a process that has made the
  target folder its root.
- **Descriptors:** everything inherited is closed before the program starts.

`--privileged` switches much of this off. There are no user namespaces, AppArmor or SELinux yet, and [nobody has audited any
of it](../SECURITY.md).

## Images and layers

An image is a small JSON config and a list of layers; each layer is a tar of files. A layer's name is the SHA-256 of its contents, so two
images that share a layer share the files (`store.blood`, `image.blood`).

Pulling (`registry.blood`) asks the registry for the manifest, then fetches up to four missing layers at a time. Each download is checked against the digest
in the manifest, and each unpacked layer against the image's config. One wrong byte and the pull fails.

A build (`build.blood`) runs each `RUN` step in a container like any other and keeps what it changed as a new layer. A `RUN` step that has
not changed comes from the cache.

## Networking

The default network is a bridge called `bloody0`, with addresses in `10.83.0.0/16`. Each container gets a virtual cable from it.
Links, addresses and routes are set by talking netlink to the kernel; `iptables` does address translation and published ports (`net.blood`).

`bctl network create` makes a further network: a bridge and a /24 of its own, with a record on disk (`networks.blood`). Networks cannot reach one another,
and none can reach this machine's loopback addresses. Containers on such a network find each other by name. **There is no DNS server for this**: the engine
writes the names and aliases into each member's `/etc/hosts` whenever a container starts, stops, connects or disconnects. So a program that asks a DNS
server directly, without looking at `/etc/hosts`, does not find them, and one that remembers an address does not notice a new one.

## Healthchecks

A process next to the container's shim runs the test inside the container, as `bctl exec` would, and notes the results (`health.blood`).

## Compose

`bctl compose` reads the file (`compose_file.blood`) and starts what it asks for with the engine's own functions (`compose.blood`). Containers carry Docker's
labels, with a hash of their part of the file, so that `up` only makes those anew that changed. A key it does not know is an error.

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
