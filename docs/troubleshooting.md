# If something goes wrong

Find the message you see. Nothing here? [Tell us](../CONTRIBUTING.md#report-a-problem).

## Commands

### `must run as root; rootless containers are not supported yet`

Put `sudo` in front of the command.

### `publish port 8080: address in use`

Another program already uses that port, maybe Docker. Pick another first number, such as `-p 8081:80`, and open <http://localhost:8081>.

### `bad port mapping: 80 (want HOST:CONTAINER)`

`-p` needs two numbers: the port on your computer, then the port in the container. For example `-p 8080:80`.

### `bad volume name: ./data`

`-v` needs the full path of a folder. Write `-v "$PWD/data:/data"` for a folder called `data` where you are now.

### `unknown option: --tmpfs`, or another one

We do not have that option yet. [The list of commands](docker-commands.md#options-for-run) says which ones work.

### `container web is running; stop it first or use -f`

Run `sudo bctl stop web` first.

### `the name web is taken by container ...`

There is already one with that name, maybe stopped. See it with `sudo bctl ps -a`, then remove it with `sudo bctl rm web` or pick another name.

### `container web uses image nginx; remove it first`

An image cannot go while a container uses it. Remove the container first, with `sudo bctl rm web`.

### `iptables refused: ...`

The engine uses the program `iptables` to connect containers to the network. On Ubuntu, install it with `sudo apt install iptables`.

### `an engine already serves /run/bloody.sock`

You typed `bctl daemon`, but it is running already. There is nothing to do.

## Containers

### The container stops at once

A container ends when its program ends. `sudo bctl logs NAME` shows what it said, and `sudo bctl ps -a` shows the number it ended with.
0 means that all went well.

### My data is gone

What a container writes is deleted with it, unless it is in a [volume](../README.md#your-first-five-minutes).

### One container cannot find another by name

Put both on a network you made. The default network does not do names:

```sh
sudo bctl network create shop
sudo bctl run -d --name db --network shop redis
sudo bctl run --rm --network shop redis redis-cli -h db ping
```

A few programs still will not find the name. Names are in the file `/etc/hosts` in each container, and those programs skip that file and ask a DNS server.

### After a restart of the computer, my containers are not running

Those with `--restart always` or `--restart unless-stopped` start again when `sudo bctl daemon` starts, or when you open the desktop app. Nothing
starts the engine for you when the computer starts.

## Setup on Windows

### "Windows cannot start a virtual machine"

WSL needs virtualization, and it is turned off in your PC. Turn on **Intel VT-x** or **AMD-V** (also called SVM) in the BIOS or UEFI settings, then run Setup again.
In Task Manager, **Performance > CPU** shows whether virtualization is on.

### Setup stopped

It has not installed half of anything, so you can simply run it again. Its log is in your temporary folder: press **Windows + R**, type `%TEMP%` and look for the newest `Setup Log` file.
Add it when you [tell us](https://github.com/Isfhan/bloody-container/issues), after a look at whether it holds anything private, such as your user name.

## The desktop app

### It cannot find the engine

On Windows, the app looks in a WSL system called `bloody-ubuntu`. The installer makes one with that name, but if you made your own, it has another name. See the names with `wsl --list`, then start the app like this, in PowerShell:

```powershell
$env:BLOODY_DISTRO = "Ubuntu-24.04"
& ".\Bloody Container.exe"
```

On Linux, start it with `sudo -E bloody-container`. Without `sudo` it may not talk to the engine.

It also expects the command at `/usr/local/bin/bctl`, which is where [the install steps](../README.md#on-linux) put it.

### My Mac refuses to open the app

Apple has not signed it. Allow it in System Settings, Privacy & Security, with **Open Anyway**.

### On a Mac, a page such as <http://localhost:8080> does not open

This is a known problem that we have not solved. See [the note about the Mac](desktop.md#on-a-mac-containers-are-untested).
