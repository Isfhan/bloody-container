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
- The command is now called `bctl`; it was `bloody`

### Desktop app

- First version, for Windows: containers, one container with its logs, numbers and details, images, and a form to run them
