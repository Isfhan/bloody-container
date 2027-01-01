<p align="center"><a href="https://isfhan.github.io/bloody-container/"><img src="docs/images/hero.png" alt="Bloody Container. Your containers. Our blood. Run your apps in containers, with the commands you know from Docker. The desktop app shows what runs."></a></p>

<h1 align="center">Bloody Container</h1>

<p align="center"><b>Your containers. Our blood.</b></p>

<p align="center">
  <a href="https://github.com/Isfhan/bloody-container/actions/workflows/test.yml"><img src="https://github.com/Isfhan/bloody-container/actions/workflows/test.yml/badge.svg?branch=main" alt="Tests"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/licence-AGPL--3.0-c51029" alt="Licence: AGPL 3.0"></a>
</p>

<p align="center">
  <a href="https://isfhan.github.io/bloody-container/"><b>Website</b></a> &nbsp;|&nbsp;
  <a href="https://isfhan.github.io/bloody-container/docs/"><b>Documentation</b></a> &nbsp;|&nbsp;
  <a href="#install"><b>Install</b></a> &nbsp;|&nbsp;
  <a href="#coming-from-docker"><b>Coming from Docker</b></a> &nbsp;|&nbsp;
  <a href="#help-out"><b>Help out</b></a>
</p>

Bloody Container runs programs such as websites and databases without you having to install each one on your computer. You can type
commands, or click in a desktop app. It is free, open source, and written in a new language called
[Blood](https://github.com/anomalyco/blood).

**What is a container?** A box for one program: it brings the files the program needs, and keeps it apart from the rest of your computer.

One command gets a web server and starts it:

```sh
sudo bctl run -d --name web -p 8080:80 nginx
```

If you know Docker, you know this already: type `bctl` where you would type `docker`.

> [!WARNING]
> **This is young, and an experiment.** No security expert has checked it. The Blood language is at an early stage too, and its
> code for secure connections has not been checked either. Do not use it for anything important, and do not run images you do not trust.

## See it

| | |
|:---|:---|
| ![A terminal inside a container](docs/images/terminal.png)<br>**A terminal in every container.** Click one and start typing. | ![The log of a container](docs/images/logs.png)<br>**Logs that keep up.** Follow, search and copy them. |
| ![The form that runs an image](docs/images/run.png)<br>**Run an image from a form.** It shows you the command that does the same. | ![The Clean up screen](docs/images/cleanup.png)<br>**See what takes up space.** It asks before it deletes anything. |
| ![The Projects screen](docs/images/projects.png)<br>**Whole projects at once.** Start or stop everything in a compose file with one click. | ![One project and its log](docs/images/project.png)<br>**One log for all its parts.** See who said what, in order. |

## How the parts fit

![You use the desktop app or the bctl command. Both drive the engine, which runs in Linux and starts your containers.](docs/images/how-it-fits.svg)

- **The engine** does the work: it gets images, starts containers and looks after them. It needs Linux.
- **`bctl`** is the command you type.
- **The desktop app** shows the same containers in a window, on Windows, Linux and macOS.

**You do not need Docker or Docker Desktop.** Bloody Container has its own engine. On Windows it needs WSL 2, a part of Windows, and the installer sets up a Linux in it for you.
If you do have Docker, you can keep it: Bloody Container has its own images and containers, and leaves Docker alone.

## Install

There are two ways: download it, or build it yourself. **It is a first version, for trying out.**

### Download

**On Windows**, get `bloody-container-setup.exe` from [Releases](https://github.com/Isfhan/bloody-container/releases), double-click it and press **Install**.
It sets up everything, also WSL if your PC has none. Then Windows may have to restart once, and Setup goes on by itself.
Windows may warn you about an unknown publisher, because the file is not signed yet: choose **More info**, then **Run anyway**.

**On Linux and Mac**, take the file for your computer and unpack it. Open a terminal in the unpacked folder and type the command. On a Mac, it asks before each thing it does.

| Your computer | File | Command |
|---|---|---|
| Windows 10 or 11 | `bloody-container-setup.exe` | none, double-click it |
| Linux, normal PC | `bloody-container-linux-x86_64.tar.gz` | `sudo sh install.sh` |
| Linux, ARM | `bloody-container-linux-arm64.tar.gz` | `sudo sh install.sh` |
| Mac with an Apple chip (M1 or newer) | `bloody-container-macos-arm64.tar.gz` | `sh install.sh` |
| Mac with an Intel chip | `bloody-container-macos-x86_64.tar.gz` | `sh install.sh` |

Each has the app and the `bctl` command. The file `SHA256SUMS` beside them lets you check that a download is the real one.

To take it off Windows again, open **Settings > Apps > Installed apps**. It asks whether your containers should go too, and keeps them unless you say so.
Would you rather have the plain files on Windows? They are in `bloody-container-windows-x86_64.zip`.

> **On a Mac this is very new.** You need macOS 15 or newer. The app opens, but nobody has run containers on a real Mac with it yet, and in our one test of the
> same setup on Linux, a published port did not answer. [More about the Mac](docs/desktop.md#on-a-mac-containers-are-untested).

### Build it yourself

#### On Linux

You need Ubuntu 22.04 or newer, or another Linux with glibc 2.34 or newer, on a normal PC (x86-64) or an ARM machine (arm64). You also need
administrator rights (`sudo`).

These commands are for Ubuntu 24.04. Elsewhere, make sure you get Clang 16 or newer.

**1. Get the tools**

```sh
sudo apt update && sudo apt install -y git curl clang iptables
```

**2. Get Blood 0.0.28**, the language it is written in. The `grep` line checks that the download is the real one, and should end in `OK`.

```sh
base=https://github.com/anomalyco/blood/releases/download/v0.0.28
blood=blood-0.0.28-linux-$(uname -m | sed s/aarch64/arm64/).tar.gz
curl -fLO $base/$blood && curl -fLO $base/SHA256SUMS.txt
grep "  $blood\$" SHA256SUMS.txt | sha256sum -c
mkdir -p ~/blood && tar xzf $blood -C ~/blood
export PATH="$HOME/blood:$PATH"
```

**3. Build Bloody Container**

```sh
git clone https://github.com/Isfhan/bloody-container && cd bloody-container
blood build -o bctl
sudo install bctl /usr/local/bin/bctl
```

**4. Try it.** This should print `hello`:

```sh
sudo bctl run --rm alpine echo hello
```

**To remove it,** first stop and remove your containers. Then delete `/usr/local/bin/bctl` and `/var/lib/bloody`. The second one
holds all your images, containers and volumes.

#### On Windows

Containers need Linux. Windows can run one for you: it is called WSL 2. In PowerShell:

```powershell
wsl --install -d Ubuntu-24.04
```

Then open the new **Ubuntu 24.04** app and follow the Linux steps above in it.

You can keep Docker Desktop. Its files and images stay separate, but all Linux systems in WSL share one network, and Bloody Container adds its
own rules to that.

The desktop app is built on Windows itself: see [how to build the app](desktop/README.md#build-it).

**Stuck?** Look at [if something goes wrong](docs/troubleshooting.md).

## Your first five minutes

**Start a web server** in the background, and see that it runs:

```sh
sudo bctl run -d --name web -p 8080:80 nginx
sudo bctl ps
```

Now open <http://localhost:8080> in your browser. `-p 8080:80` is what made that work: port 8080 on your computer leads to port 80 in the container.

**Look inside.** The second command opens a command line in the container. Type `exit` to leave.

```sh
sudo bctl logs web
sudo bctl exec -it web sh
```

**Stop it and remove it:**

```sh
sudo bctl stop web
sudo bctl rm web
```

**Keep your data.** What a container writes is deleted with it. A *volume* is a folder that stays. This database keeps its data in one
called `pgdata`, and starts again by itself if it crashes:

```sh
sudo bctl run -d --name db --restart unless-stopped \
    -e POSTGRES_PASSWORD=change-me -v pgdata:/var/lib/postgresql/data postgres:17
```

**Make your own image** in a folder with a `Dockerfile`, or start a whole project from its compose file:

```sh
sudo bctl build -t mine .
sudo bctl compose up -d
```

`bctl help` lists every command.

## Coming from Docker

Almost always, you only change the first word.

| You want to | With Docker | Here |
|---|---|---|
| Run something | `docker run -d -p 8080:80 nginx` | `bctl run -d -p 8080:80 nginx` |
| See what runs | `docker ps -a` | `bctl ps -a` |
| Open a command line inside | `docker exec -it web sh` | `bctl exec -it web sh` |
| Follow a log | `docker logs -f --tail 100 web` | `bctl logs -f --tail 100 web` |
| Build an image | `docker build -t mine .` | `bctl build -t mine .` |
| Start a project | `docker compose up -d` | `bctl compose up -d` |
| Let containers talk | `docker network create shop` | `bctl network create shop` |
| Keep data | `docker volume create data` | `bctl volume create data` |
| Copy a file out | `docker cp web:/etc/hosts .` | `bctl cp web:/etc/hosts .` |
| Free up space | `docker system prune` | `bctl system prune` |

**To bring an image over from Docker,** save it there and load it here:

```sh
docker save -o nginx.tar nginx
sudo bctl load nginx.tar
```

Not everything Docker has is here. If an option is missing, you get an error; it is never quietly ignored.
[Every Docker command, one by one](docs/docker-commands.md) says what works.

## Let an assistant help

In the app, open **AI assistants**, choose what an assistant may do, and copy the settings into it.

![The AI assistants screen, with the settings to copy](docs/images/assistants.png)

Behind it is a command: `bctl mcp` lets an AI assistant look at your containers: any assistant that speaks the Model Context Protocol (MCP). It can only look, unless you allow more.
It opens no port, and hides the values of environment variables.

```json
{ "mcpServers": { "bloody-container": { "command": "sudo", "args": ["-n", "/usr/local/bin/bctl", "mcp"] } } }
```

[For AI assistants](docs/agents.md) says how to set it up on Linux and Windows, what it can do, and what it never does. The folder [`skills`](skills) teaches an assistant how to
use `bctl`.

## Size and memory

| What | Measured |
|---|---|
| The engine and `bctl`, together in one file | 5.1 MB |
| The desktop app, one file | 4.3 MB |
| Memory the engine's background service uses when idle | 3.0 MB |
| Memory each running container adds, besides your program | about 0.7 MB |
| Time to start, run and clean up a tiny container, without a network | 6.3 ms |
| The same, with a network | 23 ms |
| The same, when 21 start one right after the other | 76 ms |

<details>
<summary>How we measured</summary>
<br>

On 31 December 2026, on one laptop, from its disk: Core i7-1165G7, WSL 2, kernel 5.15. Yours will differ. The times are for `bctl run --rm alpine true`, with
`--net none` for the one without a network. Each is the middle one of 21 runs, half a second apart where there is a network, with the image already there.
A container without `--rm` takes about 55 ms longer to end here, because Linux then writes its files to the disk. On Windows, WSL uses memory of its own on top.

</details>

### Next to Docker Desktop

| On the same laptop | Bloody Container | Docker Desktop |
|---|---|---|
| Run a tiny container, from typing the command to the end | 124 ms | 879 ms |
| The same, without a network | 121 ms | 395 ms |
| Only the engines: create, start, wait, delete | 133 ms | 672 ms |
| The same, without a network | 93 ms | 360 ms |
| Memory of the engine at rest | 3 MB | 174 MB |
| Memory of the app and its helpers on Windows | 142 MB | 752 MB |

So here, small containers start and end faster than with Docker Desktop. That is all it says. Docker can do much more, and it has been tested for years. We did not measure how fast
a program runs inside, how fast images build, or Docker on plain Linux.

<details>
<summary>How we compared</summary>
<br>

On 31 December 2026, on the laptop above, with Docker Desktop (engine 29.10.1) and nothing else running in it. Both used the same image, a small Alpine, already there.
The first two rows are `docker run --rm` and `bctl run --rm` typed in Windows, in turns: the middle one of 7. The next two are the same four calls to each engine's API, without `--rm`:
the middle one of 21. Docker's calls went through its Windows pipe, which adds about 8 ms to each run. Memory is what the system reports for `dockerd` and `containerd`, and for the Windows programs of Docker Desktop.
The Linux that each needs on Windows is not counted. The scripts are in [`tools/compare`](tools/compare). To try them, make the image with `bctl tag alpine bloody-bench:1`, and bring it to Docker with `bctl save` and `docker load`.

</details>

## What works

| | |
|---|---|
| **Containers** | Start, stop, restart, pause and rename them; logs, terminals, copying files; automatic restarts and health checks |
| **Images** | Get them, send them, log in to a registry, and swap them with Docker as files |
| **Building** | Dockerfiles, with stages, a cache and `.dockerignore` |
| **Networks** | Open ports to your computer; containers find each other by name |
| **Compose** | `up`, `down`, `ps`, `logs`, `exec`, `build` and more, for [most compose files](docs/docker-commands.md#compose-files) |
| **Storage and limits** | Volumes, shared folders, and limits on memory, processor and number of processes |
| **Protection** | Containers get the same limited rights and system calls as in Docker by default |
| **The app** | Containers, compose projects, terminals, logs, live numbers, images, volumes and cleaning up |

### Missing

- **Running without administrator rights.** It always needs `sudo`.
- **Extra protection** from user namespaces, AppArmor and SELinux.
- **Containers on a Mac** have not been tried on a real one yet.
- **A tray icon**, and a page for networks in the app.
- **IPv6, Swarm**, and a DNS server for container names. Names are in each container's `/etc/hosts` file instead.
- **Registry proxies**, and some rare file details in images: device files, file capabilities and other extended attributes.

**Not tried yet:** sending images to a registry on the internet or logging in to one (only to a test registry), and the real `docker compose` command with this engine.

See [the roadmap](ROADMAP.md) for what comes next, and [the changelog](CHANGELOG.md) for what is new.

## Help out

You do not need to be an expert. **Try it, and tell us what broke:** that helps most.

- [How to help](CONTRIBUTING.md), and how to build and test it
- [How it works inside](docs/how-it-works.md), with a map of the source code
- [How we treat each other](CODE_OF_CONDUCT.md)
- Found a security hole? Please do not open a public issue. [Do this instead](SECURITY.md).

## Code signing policy

The Windows files are not signed yet. We are asking SignPath Foundation to sign them. If they accept the project, this holds:

Free code signing provided by [SignPath.io](https://about.signpath.io), certificate by [SignPath Foundation](https://signpath.org).

- **Who writes, reviews and approves:** [Isfhan Ahmed](https://github.com/Isfhan). Changes from others are reviewed before they go in, and each release is approved by hand.
- **What is signed:** only files that GitHub builds from the source code in this repository.
- **Privacy:** this program will not transfer any information to other networked systems unless specifically requested by the user or the person installing or operating it. Setup downloads
  Linux from Ubuntu and, if it is missing, WSL from Microsoft. The engine contacts an image registry, such as Docker Hub, when you ask for an image.
- **Taking it off:** Windows settings, **Installed apps**, **Bloody Container**.

## Licence

[GNU AGPL, version 3](LICENSE). In short, though the licence itself is what counts:

- **Use it** for anything, also at work, for free. Your own programs keep their own licence.
- **Change it and share it** as you like.
- **Keep it open.** If you give others a changed version, or let them use one over a network, you must give them its source code under the same licence.

The name and the logo are not included: a changed version needs its own. One part, the list of allowed system calls, is made from Docker's
open source project moby, under Apache 2.0: see [NOTICE](NOTICE).

Docker is a trademark of Docker, Inc. This project is not affiliated with it or endorsed by it.
