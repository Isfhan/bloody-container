# Changelog

What changed for people who use Bloody Container. Nothing has been released yet, so all of it is under one heading.

## Unreleased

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
- The command is now called `bctl`; it was `bloody`

### Desktop app

- First version: containers, one container with its logs, numbers and details, images, and a form to run them
- A terminal in each container, download progress with a way to cancel, volumes, cleaning up, and settings
- Also opens on Linux, and on a Mac with macOS 15 or newer; nobody has run containers on a real Mac with it yet
- `bctl` works in a normal Windows or Mac terminal
- Install scripts for Windows, Linux and macOS
- "Clean up" also clears what a cancelled download left behind

### Project

- The licence is now the GNU AGPL, version 3; it was Apache 2.0
