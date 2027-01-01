# Changelog

What changed for people who use Bloody Container.

## 0.1.4 - 1 January 2027

- **Databases keep their data by themselves.** Images such as MySQL and Postgres ask for a volume, and now get one, as in Docker. Before, the data went with the container if you had not given a volume yourself
- **Choose where data is kept, in the app.** The form that runs an image takes the name of a volume, or a folder on your computer
- **Logs cannot fill the disk.** Each container keeps its newest 100 MB, in 5 files of 20 MB, and then the oldest goes. This is what Docker recommends. Change it with `--log-opt max-size=` and `max-file=`, or `logging` in a compose file. Containers that you already have get this limit too, when they start the next time
- The last lines of a long log are there at once
- Stopping or removing a container at the very moment its program ends no longer fails with "no such process"
- The app no longer jumps to the page Containers when a new container is ready and you have gone to another page meanwhile
- `-v /folder` without a name makes a volume, and `bctl rm -v` deletes such volumes with their container

## 0.1.3 - 1 January 2027

- **A page for compose projects in the app.** See each project with its parts, start, stop or restart all of it with one click, and read what its parts print as one log
- A container keeps its own time to stop: `stop_grace_period` in a compose file counts for every way to stop it, and `bctl run` has `--stop-timeout`
- `bctl logs -t` shows when each line was printed

## 0.1.2 - 31 December 2026

- **An installer for Windows that you double-click.** It sets up everything, also WSL if the PC has none, and goes on by itself if Windows must restart. It is in the list of installed apps, where you can take it off again and keep your containers
- Fixed: with new versions of WSL, the engine that the app starts had a black window of its own, and closing it stopped the engine

## 0.1.1 - 31 December 2026

- The desktop app has a page for AI assistants: choose what one may do, and copy the settings that connect it
- Stop, start and restart the engine from the app. `bctl daemon stop` does it from a terminal: the containers stop first, and those that start by themselves come back with the engine
- Fixed: the first button that you pressed in the app could fail if the app had just started the engine itself
- The web page has a new order, and never mixes a new page with old files that a browser kept
- `bctl rmi` takes one of several names from an image that a container uses
- Compared with Docker Desktop for the first time, with the scripts to do it yourself

## 0.1.0 - 31 December 2026

The first version, for trying out.

### Engine

- Runs, builds, pulls, loads and saves images; publishes ports; limits memory, CPU and processes
- Terminals and stdin over the API, and `bctl attach`
- Named volumes with `bctl volume`; a new one starts with what the image has in its place
- `--restart` policies and `--mount`
- `bctl pause`, `unpause`, `rename`, `top`, `port`, `diff`, `cp`, `commit`, `tag`, `history`, `info` and `events`
- `bctl system df`, and `prune` for containers, images, volumes or all of it
- Pulls fetch several layers side by side and report progress over the API
- `bctl logs --tail`
- Networks with names of your own, and containers finding each other by name
- `bctl compose`
- `bctl mcp`: lets an AI assistant look at your containers, and do more if you allow it. With skills that teach an assistant how to use `bctl`
- Runs on arm64 Linux as well as x86-64
- The system-call filter allows only the socket families in Docker's profile; it blocked too few
- Health checks, from a Dockerfile, `bctl run` or a compose file
- `bctl login`, `logout` and `push`
- `.dockerignore`, heredocs, `RUN --mount`, `HEALTHCHECK`, `--target` and `--label` in builds
- Layers compressed with zstd
- Closing a terminal ends the program in it
- Pulls try again when the connection breaks or the registry is busy
- Dockerfiles are read as Docker reads them in more places: quotes, `${NAME:+x}`, several names in one `ARG`, `*` anywhere in a path, `FROM --platform`
- `docker.io/library/nginx` and `nginx` are one name, and `NAME:TAG@sha256:...` works
- `bctl cp` goes into a folder behind a link, and `-` stands for a tar on stdin or stdout
- Stopping a build with Ctrl-C ends it at once, and what an interrupted build or pull left is cleaned up
- Short programs with `--rm` run about ten times faster than before: Linux no longer writes files to the disk that are about to be deleted, and setting up the network takes less time
- Starting, stopping and removing the same container close together no longer starts it twice, loses a start or leaves a port taken
- Exit codes 125, 126 and 127 mean what they mean in Docker
- Help in groups, columns that stay in line, colours in a terminal, and "did you mean" for mistyped words
- An image archive can no longer make `bctl load` read files of your machine through a link
- The command is now called `bctl`; it was `bloody`

### Desktop app

- First version: containers, one container with its logs, numbers and details, images, and a form to run them
- A terminal in each container, download progress with a way to cancel, volumes, cleaning up, and settings
- Also opens on Linux, and on a Mac with macOS 15 or newer; nobody has run containers on a real Mac with it yet
- `bctl` works in a normal Windows or Mac terminal
- Install scripts for Windows, Linux and macOS
- "Clean up" also clears what a cancelled download left behind
- New colours in dark and light, with text that is easy to read in both
- A container that cannot start gives you the form back, with what you typed
- Cancelling a download that is waiting its turn works
- Buttons say so when the engine is away, and pages fill again when it is back

### Project

- The licence is now the GNU AGPL, version 3; it was Apache 2.0
