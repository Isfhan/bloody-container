#!/bin/sh
# Installs Bloody Container on this Mac. Run it in the unpacked download: sh install.sh
# It asks before each thing it does, and touches no virtual machine but its own, "bloody".
# To undo: limactl delete --force bloody (this deletes your images, containers and volumes),
# then delete /usr/local/bin/bctl and "Bloody Container" from Applications.
set -eu
cd "$(dirname "$0")"
ask() { printf '%s [y/N] ' "$1"; read -r yes || yes=; case "$yes" in y|Y|yes) ;; *) return 1 ;; esac; }
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin:/opt/local/bin"

if ! command -v limactl >/dev/null; then
    echo "Containers need Linux. Lima runs a small Linux virtual machine on a Mac, and it is not installed."
    command -v brew >/dev/null || { echo "Install it as https://lima-vm.io/docs/installation says, then run this again."; exit 1; }
    ask "Install Lima with Homebrew (brew install lima)?" || { echo "Nothing changed."; exit 1; }
    brew install lima
fi

if limactl list --quiet | grep -qx bloody; then
    echo "The virtual machine \"bloody\" is there already and stays as it is."
    ask "Start it if it is stopped, and put this version of the engine in it?" || { echo "Nothing changed."; exit 1; }
    limactl start --tty=false bloody < /dev/null
else
    echo "A Linux virtual machine called \"bloody\" is needed: Ubuntu 24.04, 2 CPUs, 2 GB of memory while it runs,"
    echo "and up to 40 GB of disk as it fills. The first start downloads about 600 MB. It can read your home folder."
    ask "Create it?" || { echo "No virtual machine was made."; exit 1; }
    limactl start --tty=false --name=bloody lima.yaml < /dev/null
fi
limactl copy bctl-linux bloody:/tmp/bctl < /dev/null
limactl shell --workdir / bloody sudo install -m 755 /tmp/bctl /usr/local/bin/bctl < /dev/null
limactl shell --workdir / bloody sudo systemctl restart bloody < /dev/null
echo "The engine runs."

if [ -f bctl ] && ask "Put the bctl command in /usr/local/bin? This may ask for your password."; then
    sudo mkdir -p /usr/local/bin
    sudo install -m 755 bctl /usr/local/bin/bctl
    echo "Try: bctl run --rm alpine echo hello"
fi
if [ -d "Bloody Container.app" ] && ask "Put the app in your Applications folder?"; then
    mkdir -p "$HOME/Applications"
    # Only an older copy of this same app is replaced.
    rm -rf "$HOME/Applications/Bloody Container.app"
    cp -R "Bloody Container.app" "$HOME/Applications/"
    echo "It is in $HOME/Applications. It is not signed by Apple's scheme: if macOS refuses to open it, allow it under"
    echo "System Settings, Privacy & Security, Open Anyway."
fi
