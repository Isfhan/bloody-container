# The desktop app

A window on your containers, for Windows. Like the engine it is written in Blood, with Blood's own `ui` package: there is no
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

It follows Windows' light or dark setting, or you can choose. Deleting asks first. When the engine refuses something, you see its own words.

**A terminal.** Type inside a running container. Ctrl+Shift+C copies and Ctrl+Shift+V pastes.

![A terminal in a container](images/terminal.png)

**Volumes.** Which containers use each one, how big it is, and making or deleting them.

![The Volumes screen](images/volumes.png)

**Clean up.** What takes room, and what could go.

![The Clean up screen](images/cleanup.png)

**Settings and health.** Colours, and what the engine says about itself.

Not there yet: networks and compose projects, a tray icon, setting up WSL for you, an installer, and versions for Linux and macOS.

## How it reaches the engine

The engine listens on a Unix socket inside WSL and never on a TCP port. The app starts a few `wsl.exe` processes that each run
`bctl dial-stdio`, which joins its input and output to that socket. If no engine answers, the app starts `bctl daemon`.

Closing the window leaves the engine and your containers running.

## Build it

On Windows, with the engine already [installed in WSL](../README.md#on-windows) at `/usr/local/bin/bctl`. You need:

- Blood 0.0.28 for Windows
- LLVM: Clang and `lld-link`
- Microsoft's C++ libraries and Windows SDK, with `LIB` and `INCLUDE` pointing at them, as in a Visual Studio developer prompt

In the `desktop` folder:

```sh
blood test
blood build -o "Bloody Container.exe"
```

The app looks for the engine in a WSL distribution called `bloody-ubuntu`. Set `BLOODY_DISTRO` for another, in PowerShell:

```powershell
$env:BLOODY_DISTRO = "Ubuntu-24.04"
& ".\Bloody Container.exe"
```

[desktop/README.md](../desktop/README.md) says which source file does what.
