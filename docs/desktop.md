# The desktop app

See and control your containers in a window, on Windows, Linux, and macOS 15 or newer. The app and the `bctl` command show the same containers, so you can use both.

It is a real program written in Blood, not a web page in a frame. Blood calls its support for windows on Windows experimental, so expect rough edges there.

## What is in it

**Containers.** Every container, and how much processor and memory it uses right now. Start, stop, restart or delete it, or click its port to open it in your
browser. Ctrl+F finds one by name, image or port.

![The Containers screen](images/containers.png)

**One container.** Click a container to see what it prints (its log), how much it uses, and how it is set up. New lines appear by themselves
until you scroll up. You can search the log and copy it.

![The log of one container](images/logs.png)

**Projects.** A project is a group of containers that work together, such as a website and its database, written down in one
[compose file](docker-commands.md#compose-files). See every project with its parts, and start, stop or restart all of it with one click. Parts that others need start
first and stop last, and the app waits until they are ready, if the compose file asks for that.

![The Projects screen](images/projects.png)

Click a project to read what all its parts print, as one log in the order of time. Type the name of a part in the search field to see only its lines, or click the part for its own page.
To put a new project here, type `bctl compose up -d` in the folder of its compose file. After you change that file, type it again: the app starts the containers that are there and does not read the file.

![One project and its log](images/project.png)

**Images.** An image is what a container is started from. See the ones you have, get new ones, and run one by filling in a form. The form shows
the `bctl` command that does the same, so you learn the commands as you go.

To keep what a container writes, fill in **Keep data in**. A name such as `mydata` makes a volume, which stays when the container is deleted. Or give a folder on your computer.
**Where the container sees it** is the folder that the program uses; the page of the image on Docker Hub says which one. For MySQL it is `/var/lib/mysql`.
On Windows a button lets you choose the folder. On Linux and a Mac, type it.

**A terminal.** Type commands inside a running container. Ctrl+Shift+C copies and Ctrl+Shift+V pastes.

![A terminal in a container](images/terminal.png)

**Volumes.** A volume is a folder that stays when its container is deleted. See how big each one is and who uses it, and make or delete them.

![The Volumes screen](images/volumes.png)

**Clean up.** See what takes up space, and what you can delete.

![The Clean up screen](images/cleanup.png)

**AI assistants.** Choose what an assistant may do, and copy the settings that connect it. [More about it](agents.md).

![The AI assistants screen](images/assistants.png)

**Settings and health.** Light or dark, facts about the engine, and buttons that stop, start and restart it. The same buttons are at the bottom left of every page.
Stopping the engine stops your containers first. Those that you set to start by themselves come back with the engine. Images, volumes and stopped containers are kept.

![The Settings and health screen](images/health.png)

The app asks before it deletes anything. If the engine refuses something, you see its reason.

Not there yet: a page for networks, and a tray icon.

## Start it

- **Windows:** open **Bloody Container** from the Start menu.
- **Linux:** type `sudo -E bloody-container`. It needs `sudo` because only root may talk to the engine.
- **Mac:** open **Bloody Container** in the Applications folder of your home folder. Read [the note about the Mac](#on-a-mac-containers-are-untested) first.

## How it reaches the engine

The engine always runs in Linux. On Windows that Linux is WSL. On a Mac it is a small virtual machine, made by a program called Lima.

The engine never opens a network port, because whoever reaches it controls that whole Linux. Instead, the app starts `bctl dial-stdio` next to the engine a
few times, and talks through it. If the engine is not running, the app starts it.

Closing the window does not stop the engine or your containers.

### On a Mac: containers are untested

What we know so far:

- The app opens on GitHub's Macs. Those cannot run the virtual machine that containers need, so **nobody has run a container on a real Mac with it yet**.
- We tried the same virtual machine on Linux. The installer, `bctl run` and terminals worked, but **a published port did not answer on localhost**. We do not know why yet.
- Apple has not signed the app, so your Mac may refuse to open it. You can allow it in System Settings, Privacy & Security.

If you have a Mac, [tell us what happens](../CONTRIBUTING.md#report-a-problem). That would help a lot.

## `bctl` in a Windows or Mac terminal

The downloads for Windows and macOS include a small `bctl`. It passes what you type to the real one in Linux, so you can use your normal terminal. Two things to know:

- **Paths:** use paths as Linux sees them, or relative ones. In WSL, `C:\Users\me` is `/mnt/c/Users/me`. On a Mac paths stay the same, but containers can only read
  your home folder, not write to it.
- **Empty values on Windows:** write `--entrypoint=`, not `--entrypoint ""`. WSL cannot pass on an empty word.

## Build it

[desktop/README.md](../desktop/README.md#build-it) says what each system needs, and which source file does what. Problems? See
[if something goes wrong](troubleshooting.md#the-desktop-app).
