# The desktop app

A window on your containers, for Windows, macOS 15 or newer, and Linux. Like the engine it is written in Blood, with Blood's own `ui` package: there is no
web view inside. Blood calls that package's Windows support experimental.

It is an ordinary client of the engine. What you do in the app shows up in `bctl`, and the other way round.

## What is in it

**Containers.** Every container, live, with what each one uses. Start, stop, restart or delete it, or open its port in your browser.
Ctrl+F filters by name, image or port.

![The Containers screen](images/containers.png)

**One container.** Click a container for its log, its numbers and its details. The log follows along until you scroll up, and
can be searched and copied.

![The log of one container](images/logs.png)

**Images.** What you have, how to get more, and a form to run one. The form shows the `bctl` command that does the same, so the
app also teaches you the command line.

It follows the system's light or dark setting, or you can choose. Deleting asks first. When the engine refuses something, you see its own words.

**A terminal.** Type inside a running container. Ctrl+Shift+C copies and Ctrl+Shift+V pastes.

![A terminal in a container](images/terminal.png)

**Volumes.** Which containers use each one, how big it is, and making or deleting them.

![The Volumes screen](images/volumes.png)

**Clean up.** What takes room, and what could go.

![The Clean up screen](images/cleanup.png)

**Settings and health.** Colours, and what the engine says about itself.

Not there yet: networks and compose projects, and a tray icon.

## How it reaches the engine

The engine listens on a Unix socket in Linux and never on a TCP port. The app starts a few programs that each run
`bctl dial-stdio`, which joins its input and output to that socket: through `wsl.exe` on Windows, through Lima on a Mac,
and directly on Linux. If no engine answers, the app starts `bctl daemon`.

On Linux only root can use the socket, so start the app with `sudo -E bloody-container`.

Closing the window leaves the engine and your containers running.

### On a Mac: containers are untested

The app opens on GitHub's Macs, but nobody has run a container on a real Mac with it: those Macs cannot run the virtual
machine that containers need. The same virtual machine was tried on Linux. There the installer, `bctl run`, exit codes and
terminals worked, but **a published port did not answer on localhost**, and the reason is not known yet.

The app is not signed by Apple, so macOS may refuse to open it until you allow it in System Settings, Privacy & Security.

## `bctl` in a Windows or Mac terminal

The downloads for Windows and macOS have a small `bctl` of their own. It passes what you type to the real one in Linux:
terminals, piped input and exit codes work as usual, and relative paths too. Two things to know:

- Give paths the way Linux sees them, or relative ones: `C:\Users\me` is `/mnt/c/Users/me` in WSL. On a Mac the paths are
  the same, but the virtual machine can only read your home folder, not write to it.
- WSL cannot pass on an empty argument. Write `--entrypoint=` instead of `--entrypoint ""`.

## Build it

[desktop/README.md](../desktop/README.md#build-it) says what each system needs, and which source file does what.
