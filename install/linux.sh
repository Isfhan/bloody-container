#!/bin/sh
# Installs Bloody Container on this Linux. Run it in the unpacked download: sudo sh install.sh
# To undo: delete the files it names. Images, containers and volumes are in /var/lib/bloody.
set -eu
cd "$(dirname "$0")"
[ "$(id -u)" = 0 ] || { echo "Run it as root: sudo sh install.sh"; exit 1; }
command -v iptables >/dev/null || echo "Note: containers need iptables for their network. Install it with your package manager."
install -D -m 755 bctl /usr/local/bin/bctl
install -D -m 755 bloody-container /usr/local/bin/bloody-container
install -D -m 644 icon.png /usr/local/share/icons/hicolor/1024x1024/apps/bloody-container.png
install -D -m 644 bloody-container.desktop /usr/local/share/applications/bloody-container.desktop
echo "Installed /usr/local/bin/bctl and /usr/local/bin/bloody-container, with an icon and a menu entry."
echo "Try: sudo bctl run --rm alpine echo hello"
echo "The app needs root as well, because whoever can reach the engine is root: sudo -E bloody-container"
