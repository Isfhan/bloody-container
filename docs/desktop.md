# The desktop app

See and control your containers in a window, on Windows. The app and the `bctl` command show the same containers, so you can use both.

It is a real Windows program written in Blood, not a web page in a frame. Blood calls its support for Windows experimental, so expect rough edges.

## What is in it

**Containers.** Every container, and how much processor and memory it uses right now. Start, stop, restart or delete it, or click its port to open it in your
browser. Ctrl+F finds one by name, image or port.

![The Containers screen](images/containers.png)

**One container.** Click a container to see what it prints (its log), how much it uses, and how it is set up. New lines appear by themselves
until you scroll up. You can search the log and copy it.

![The log of one container](images/logs.png)

**Images.** An image is what a container is started from. See the ones you have, get new ones, and run one by filling in a form. The form shows
the `bctl` command that does the same, so you learn the commands as you go.

**A terminal.** Type commands inside a running container. Ctrl+Shift+C copies and Ctrl+Shift+V pastes.

![A terminal in a container](images/terminal.png)

**Volumes.** A volume is a folder that stays when its container is deleted. See how big each one is and who uses it, and make or delete them.

![The Volumes screen](images/volumes.png)

**Clean up.** See what takes up space, and what you can delete.

![The Clean up screen](images/cleanup.png)

**Settings and health.** Light or dark, and facts about the engine.

The app asks before it deletes anything. If the engine refuses something, you see its reason.

Not there yet: networks and compose projects, a tray icon, setting up WSL for you, an installer, and versions for Linux and macOS.

## How it reaches the engine

The engine runs inside WSL, the Linux that Windows can run. It never opens a network port, because whoever reaches the engine controls that
whole Linux. Instead, the app starts `bctl dial-stdio` inside WSL a few times and talks to the engine through it. If the engine is not running, the app starts it.

Closing the window does not stop the engine or your containers.

## Build it

First [install the engine in WSL](../README.md#on-windows). The app expects it at `/usr/local/bin/bctl`. Then, on Windows, you need:

- Blood 0.0.28 for Windows
- LLVM: Clang and `lld-link`
- Microsoft's C++ libraries and Windows SDK, with `LIB` and `INCLUDE` pointing at them, as in a Visual Studio developer prompt

In the `desktop` folder:

```sh
blood test
blood build -o "Bloody Container.exe"
```

The app looks for the engine in a WSL system called `bloody-ubuntu`. If yours has another name, say so when you start the app, in PowerShell:

```powershell
$env:BLOODY_DISTRO = "Ubuntu-24.04"
& ".\Bloody Container.exe"
```

It does not work? See [if something goes wrong](troubleshooting.md#the-desktop-app). Want to change the app? [desktop/README.md](../desktop/README.md)
says which source file does what.
