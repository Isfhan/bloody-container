#!/bin/bash
# Tests of `bctl mcp`: the protocol, each tool, and that it refuses what it was not allowed. Needs root, python3 and a static busybox. Usage: tests/mcp.sh ./bctl [BUSYBOX]
V=$(realpath -e "${1:?which bctl binary?}") || exit 1; BB=$(realpath "${2:-/bin/busybox}"); HERE=$(dirname "$(realpath "$0")"); W=$(mktemp -d); export BLOODY_ROOT=$W/root
finish() { for c in $($V ps -aq); do $V rm -f $c >/dev/null; done; for n in $($V network ls 2>/dev/null | awk '/shop/ {print $2}'); do $V network rm $n >/dev/null 2>&1; done; rm -rf "$W"; }; trap finish EXIT
mkdir -p "$W/base" "$W/ok/site" "$W/ok/shop" "$W/secret"; cp "$BB" "$W/base/busybox"; cat > "$W/base/Dockerfile" <<'D'
FROM scratch
COPY busybox /bin/busybox
RUN ["/bin/busybox", "--install", "-s", "/bin"]
RUN mkdir -p /etc /tmp /root && echo root:x:0:0:root:/root:/bin/sh > /etc/passwd
ENV IMAGE_KEY=imagesecret
CMD ["sh"]
D
$V build -t t "$W/base" >/dev/null 2>&1 || { echo "FAIL the test image cannot be built"; exit 1; }
python3 "$HERE/mcp.py" "$V" "$W"
