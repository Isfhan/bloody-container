# Ideas

Everything we have talked about building, in one place. A line moves to "Done" when it works and has a test. The [roadmap](ROADMAP.md) says what comes first.

Have an idea? Add a line here, or [open an issue](https://github.com/Isfhan/bloody-container/issues).

## Next, in this order

- [ ] **Sign the Windows files**, so that Windows no longer warns. [SignPath](https://signpath.org) does it for free for open source, after they accept the project
- [ ] **Install with `winget`**, the command that Windows has for it
- [ ] **MCP catalogue.** A short list of MCP servers that we have looked at. One click runs one in a container and gives your assistant the settings
- [ ] **Tray icon.** See whether the engine runs, and stop or start it, without the window
- [ ] **Networks page.** Which containers can reach each other, and make or delete a network

## Later: the app

- [ ] Projects: open a compose file and start it from the app, and delete a whole project
- [ ] Look inside an image: its layers, and what makes it big
- [ ] Browse, copy and edit the files in a container and in a volume
- [ ] Build an image from a folder, and keep a list of past builds
- [ ] Settings for how much memory and how many processors WSL may use
- [ ] Start the engine when the computer starts, if you want that
- [ ] Bring images and volumes over from Docker, with one button
- [ ] Save a volume to a file, and put it back
- [ ] Search for images on Docker Hub, and sign in to a registry
- [ ] One search box for containers, images, volumes and pages
- [ ] Updates that install themselves

## Later: the engine

- [ ] A DNS server, so that names work in every program
- [ ] `run` options: `--env-file`, `--tmpfs`, `--init`
- [ ] Running without administrator rights
- [ ] Known security holes in an image, listed
- [ ] Containers and published ports on a real Mac
- [ ] More to compare with Docker: building images, disk use, and Docker on plain Linux

## Before it is ready for important work

- [ ] A security check by an outside expert
- [ ] Signed downloads, so that Windows and macOS do not warn

## Done

- [x] Compose projects in the app: each project with its parts, one log, and start or stop all of it
- [x] An installer for Windows that you double-click, which also sets up WSL
- [x] Stop, start and restart the engine from the app
- [x] A page for AI assistants, with an MCP server and skills
- [x] A first comparison with Docker Desktop

## No plans

Kubernetes, Swarm, extensions, accounts and telemetry.
