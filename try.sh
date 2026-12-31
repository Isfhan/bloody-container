#!/bin/bash
# Checks whether Bloody Container works on this machine. Run as root; the result is also in try-log.txt.
cd "$(dirname "$0")" || exit 1
[ "$(id -u)" = 0 ] || { echo "run it as: sudo bash try.sh"; exit 1; }
exec > >(tee try-log.txt) 2>&1
# Windows folders do not keep the executable bit, so work from a copy.
B=$(mktemp -d)/bctl; cp bctl "$B"; chmod +x "$B"
step() { echo; echo "== $*"; }
result() { if [ "$1" = 0 ]; then echo "   OK"; else echo "   FAILED ($1)"; fi; }
step "This machine"; uname -srm; grep PRETTY /etc/os-release; echo "cgroup: $(stat -fc %T /sys/fs/cgroup)"
for c in iptables curl python3 busybox; do command -v $c >/dev/null || echo "missing: $c"; done
[ "$(uname -m)" != x86_64 ] || grep -q avx2 /proc/cpuinfo || echo "this CPU has no AVX2, which the ready-made program needs"
step "Pull alpine from Docker Hub and run it"; "$B" run --rm alpine cat /etc/alpine-release; result $?
step "Limit memory to 64 MB"; "$B" run --rm -m 64m alpine true; result $?
step "Web server"; "$B" rm -f bloody-try >/dev/null 2>&1; "$B" run -d --name bloody-try -p 8088:80 nginx; sleep 2
curl -s --noproxy '*' http://127.0.0.1:8088 | grep -i '<title>'; result $?
step "Test suite"; BB=$(command -v busybox)
bash tests/e2e.sh "$B" "$BB" && bash tests/features.sh "$B" && bash tests/registry.sh "$B" "$BB" && bash tests/compose.sh "$B" "$BB" && bash tests/mcp.sh "$B" "$BB" && bash tests/images.sh "$B" "$BB"; result $?
echo; echo "Now open http://localhost:8088 in your Windows browser: does the nginx page show?"
echo "Afterwards stop it with: sudo $B rm -f bloody-try"
sleep 0.2
