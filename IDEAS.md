# Ideas

Everything we have talked about building, in one place. A line moves to "Done" when it works and has a test. The [roadmap](ROADMAP.md) says what comes first.

Have an idea? Add a line here, or [open an issue](https://github.com/Isfhan/bloody-container/issues).

## Next, in this order

From our comparison with Docker and Docker Desktop on 1 January 2027. The first group comes first because it can stop a project from working.

**1. More projects work without changes**

- [ ] `host.docker.internal`, the name for your own computer. On Windows it has to mean Windows, not the Linux in between
- [ ] `run` options: `--env-file`, `--init`, `--tmpfs`, `--ulimit`, `--shm-size`, `--device`, `--dns`, `--pull`, `-P`, port ranges, and `-v ./here:/there`
- [ ] Compose: `run`, `rm`, `kill`, more than one of a service, `init`, `tmpfs`, `ulimits`, `secrets`, `configs`, `devices`, `dns` and `include`
- [ ] `RUN --mount=type=secret` in a Dockerfile

**2. Faster**

- [ ] A `RUN` step does not wait until the whole disk is written. A 300 MB `COPY` with a `RUN` after it took 7 to 9 seconds, and about 2 without the `RUN`. Layers still have to be safe if the power goes
- [ ] `COPY` is skipped when the files are the same, also if only their dates changed
- [ ] Downloads use one connection again and again. Alpine is 4 MB and took 6 seconds over 8 connections
- [ ] Layers are not kept twice. Of 346 MB for two images, 168 MB were second copies
- [ ] Measure the memory of each container again: we say 0.7 MB, and a new test found 0.9 to 1.2 MB
- [ ] Measure Docker at the same things: downloads, builds, logs, disk use, and speed inside a container

**3. Easier than Docker Desktop**

- [ ] Open a compose file and start it from the app, and delete a whole project
- [ ] Bring images and volumes over from Docker, with one button
- [ ] Browse, copy and edit the files in a container and in a volume
- [ ] A notice when there is a new version
- [ ] Save a volume to a file, and put it back
- [ ] Networks page: which containers can reach each other, and make or delete a network

**Beside these**

- [ ] **Sign the Windows files**, so that Windows no longer says "Unknown publisher". [SignPath](https://signpath.org) does it for free for open source, but wants a project to be better known first (asked in January 2027). Ask again when it is; until then, look at the Microsoft Store and at a paid certificate
- [ ] **Install with `winget`**, the command that Windows has for it

## Later: the app

- [ ] MCP catalogue: a short list of MCP servers that we have looked at. One click runs one in a container and gives your assistant the settings
- [ ] Tray icon. Blood's `ui` has none yet, so it needs code of our own for each system
- [ ] Look inside an image: its layers, and what makes it big
- [ ] A button to choose a folder on a Mac and on Linux, as on Windows
- [ ] Build an image from a folder, and keep a list of past builds
- [ ] See and change how much memory, disk and how many processors WSL uses, and give unused disk back
- [ ] Start the engine when the computer starts, if you want that
- [ ] "Copy details for a bug report", without passwords in it
- [ ] Search for images on Docker Hub, and sign in to a registry
- [ ] One search box for containers, images, volumes and pages
- [ ] Updates that install themselves

## Later: the engine

- [ ] A DNS server, so that names work in every program
- [ ] Downloads through a company's proxy
- [ ] `docker update`, `search` and `import`; `--gpus`; images for another kind of processor
- [ ] Running without administrator rights
- [ ] Known security holes in an image, listed
- [ ] Containers and published ports on a real Mac

## Before it is ready for important work

- [ ] A security check by an outside expert
- [ ] Signed downloads, so that Windows and macOS do not warn

## Done

- [x] Limits for logs, so that they cannot fill the disk
- [x] The app's form for a new container can give it a volume or a folder
- [x] A volume by itself for images that want one, such as databases
- [x] Compose projects in the app: each project with its parts, one log, and start or stop all of it
- [x] An installer for Windows that you double-click, which also sets up WSL
- [x] Stop, start and restart the engine from the app
- [x] A page for AI assistants, with an MCP server and skills
- [x] A first comparison with Docker Desktop

## No plans

Kubernetes, Swarm, extensions, accounts and telemetry.
