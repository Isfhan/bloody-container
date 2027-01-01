#!/bin/bash
# End-to-end tests. Needs root, curl, python3 and a static busybox. Usage: tests/e2e.sh ./bctl [BUSYBOX]
V=$(realpath -e "${1:?which bctl binary?}") || exit 1; BB=$(realpath "${2:-/bin/busybox}"); HERE=$(dirname "$(realpath "$0")")
W=$(mktemp -d); export BLOODY_ROOT=$W/root; ok=0; bad=0
finish() { for c in $($V ps -a | tail -n +2 | awk '{print $1}'); do $V rm -f $c >/dev/null; done; [ -n "$D" ] && kill $D 2>/dev/null; rm -rf "$W"; }
trap finish EXIT
is() { if [ "$2" == "$3" ]; then ok=$((ok+1)); else bad=$((bad+1)); echo "FAIL $1"; echo "  want: $3"; echo "  got:  $2"; fi; }
has() { if [[ "$2" == *"$3"* ]]; then ok=$((ok+1)); else bad=$((bad+1)); echo "FAIL $1"; echo "  want: ...$3..."; echo "  got:  $2"; fi; }
run() { $V run --rm "$@" 2>&1; }
# Waits up to 20 s for a command to succeed, as a slow disk can delay a start.
until_ok() { for _ in $(seq 200); do "$@" >/dev/null 2>&1 && return; sleep 0.1; done; }

mkdir "$W/base"; cp "$BB" "$W/base/busybox"; cat > "$W/base/Dockerfile" <<'D'
FROM scratch
COPY busybox /bin/busybox
RUN ["/bin/busybox", "--install", "-s", "/bin"]
RUN mkdir -p /etc /tmp /root && echo root:x:0:0:root:/root:/bin/sh > /etc/passwd && echo app:x:1000:1000::/home:/bin/sh >> /etc/passwd && echo app:x:1000: > /etc/group
CMD ["sh"]
D
$V build -t t "$W/base" >/dev/null 2>&1; is "build from scratch" $? 0

# Processes and exit codes
is "output" "$(run t echo hi)" hi
run t sh -c 'exit 42'; is "exit code" $? 42
run t nosuch >/dev/null; is "missing command" $? 127
is "is PID 1" "$(run t sh -c 'echo $$')" 1
is "sees only itself" "$(run t sh -c 'set -- /proc/[0-9]*; echo $#')" 1
is "user by name" "$(run -u app t id -u)" 1000
is "environment" "$(run -e A=1 -e 'B=x y' t sh -c 'echo $A $B')" "1 x y"
is "working directory" "$(run -w /made/here t pwd)" /made/here
is "host name" "$(run --hostname boat t hostname)" boat
is "stdin" "$(echo piped | run -i t cat)" piped

# Confinement
is "capabilities" "$(run t awk '/CapEff/{print $2}' /proc/self/status)" 00000000a80425fb
is "no capabilities for a user" "$(run -u app t awk '/CapEff/{print $2}' /proc/self/status)" 0000000000000000
is "dropped capabilities" "$(run --cap-drop ALL t awk '/CapBnd/{print $2}' /proc/self/status)" 0000000000000000
is "system-call filter" "$(run t awk '/^Seccomp:/{print $2}' /proc/self/status)" 2
has "no mounting" "$(run --cap-add SYS_ADMIN t mount -t tmpfs x /tmp)" "denied"
has "no new namespaces" "$(run t unshare -U true)" "not permitted"
has "kernel settings are read-only" "$(run t sh -c 'echo 1 > /proc/sys/kernel/panic')" "Read-only"
is "keys are hidden" "$(run t sh -c 'cat /proc/keys /proc/timer_list | wc -c')" 0
has "a device node is inert" "$(run t sh -c 'mknod /tmp/d c 1 5 && head -c1 /tmp/d')" "denied"
is "no inherited descriptors" "$(exec 7</etc/passwd; run t ls /proc/self/fd | tr '\n' ' ')" "0 1 2 3 "
has "read-only root" "$(run --read-only t touch /x)" "Read-only"
is "changes stay in the container" "$(run t touch /x; run t ls /x)" "ls: /x: No such file or directory"

# Limits
run -m 24m t dd if=/dev/zero of=/dev/null bs=64M count=1 >/dev/null; is "memory limit kills" $? 137
has "process limit" "$(run --pids-limit 6 t sh -c 'for i in 1 2 3 4 5 6 7 8; do sleep 1 & done; wait')" "can't fork"

# Volumes
echo secret > "$W/f"; mkdir "$W/d"
is "file volume" "$(run -v "$W/f:/in/f:ro" t cat /in/f)" secret
has "read-only volume" "$(run -v "$W/f:/in/f:ro" t sh -c 'echo x > /in/f')" "Read-only"
run -v "$W/d:/d" t sh -c 'echo out > /d/o'; is "writable volume" "$(cat "$W/d/o")" out
run -v keep:/k t touch /k/a; is "named volume" "$(run -v keep:/k t ls /k)" a

# Network
python3 -m http.server 18081 --bind 127.0.0.1 >/dev/null 2>&1 & BUSY=$!; for _ in $(seq 100); do (: < /dev/tcp/127.0.0.1/18081) 2>/dev/null && break; sleep 0.1; done
has "a port in use is refused" "$(run -p 18081:80 t true)" "address in use"; kill $BUSY
$V run -d --name web -p 18080:80 t sh -c 'mkdir /w; echo page > /w/index.html; httpd -f -p 80 -h /w' >/dev/null; until_ok curl -sf --noproxy '*' http://127.0.0.1:18080/
is "published port on loopback" "$(curl -s --noproxy '*' http://127.0.0.1:18080/)" page
is "a published port is seen listening" "$(awk '$4=="0A" && $2 ~ /:46A0$/' /proc/net/tcp | wc -l)" 1
A=$(hostname -I | awk '{print $1}'); is "published port on the host's address" "$(curl -s --noproxy '*' http://$A:18080/)" page
IP=$($V inspect web | sed -n 's/.*"IPAddress": "\(.*\)".*/\1/p')
is "container to container" "$(run t wget -qO- http://$IP/)" page
BLOODY_ROOT=$W/other $V build -t t "$W/base" >/dev/null 2>&1; BLOODY_ROOT=$W/other $V run -d --name web2 t sleep 30 >/dev/null
IP2=$(BLOODY_ROOT=$W/other $V inspect web2 | sed -n 's/.*"IPAddress": "\(.*\)".*/\1/p')
is "another data folder gets another address" "$([ -n "$IP2" ] && [ "$IP2" != "$IP" ] && echo differs || echo "$IP and $IP2")" differs
BLOODY_ROOT=$W/other $V rm -f web2 >/dev/null
is "--net none has only loopback" "$(run --net none t ls /sys/class/net)" lo
is "own loopback works" "$(run --net none t ping -c1 -W1 127.0.0.1 | grep -c '1 packets received')" 1

# Lifecycle
has "ps" "$($V ps)" web
$V exec web sh -c 'exit 3'; is "exec exit code" $? 3
is "exec joins the container" "$($V exec web hostname)" "$($V exec web cat /etc/hostname)"
has "a taken name is refused" "$($V run -d --name web t true 2>&1)" "taken"
has "rm refuses a running container" "$($V rm web 2>&1)" "running"
$V stop -t 1 web >/dev/null; has "stopped" "$($V ps -a)" "Exited (137)"
$V start web >/dev/null; until_ok curl -sf --noproxy '*' http://127.0.0.1:18080/; is "restarted, port and all" "$(curl -s --noproxy '*' http://127.0.0.1:18080/)" page
M=$($V exec web cat /sys/class/net/eth0/address); $V stop -t 0 web >/dev/null; $V start web >/dev/null
is "one address keeps one hardware address" "$($V exec web cat /sys/class/net/eth0/address)" "$M"
is "restarted at once, ten times" "$(for i in $(seq 10); do $V stop -t 0 web; $V start web; done 2>&1 | grep -c -e exists -e bctl:)" 0
$V stop -t 0 web >/dev/null; is "a stopped container's cable is gone" "$(ip -o link | grep -c "ve$($V inspect web | grep -oE '"Id": "[0-9a-f]{10}' | cut -c8-)")" 0
$V rm -f web >/dev/null; is "port rules are gone" "$(iptables-save | grep -c 18080)" 0
C=$($V run -d t sh -c 'echo one; echo two >&2; sleep 0.3; echo three'); is "logs follow to the end" "$($V logs -f $C 2>&1)" $'one\ntwo\nthree'
is "only the last logs" "$($V logs -n 2 $C 2>&1; $V logs --tail 0 $C 2>&1; $V logs --tail=all $C 2>&1 | wc -l)" $'two\nthree\n3'
is "wait" "$($V wait $C)" 0
is "logs with their times" "$($V logs -t -n 1 $C | grep -cE '^20[0-9-]{8}T[0-9:.]+Z three$')" 1
C=$($V run -d --stop-timeout 1 t sh -c 'trap "" TERM; echo up; while :; do sleep 0.1; done'); until $V logs $C | grep -q up; do sleep 0.1; done
T=$(date +%s); $V stop $C >/dev/null; is "a container's own time to stop" "$([ $(($(date +%s) - T)) -lt 6 ] && echo soon)" soon
C=$($V run -d t sleep 60); S=$(sed 's/.*"shim":\([0-9]*\).*/\1/' "$BLOODY_ROOT/containers/$C/state.json"); P=$(sed 's/.*"pid":\([0-9]*\).*/\1/' "$BLOODY_ROOT/containers/$C/state.json")
kill -9 $S; sleep 0.3; has "a killed shim takes its container along" "$($V ps -a)" "Exited (137)"; is "nothing left behind" "$(ps -o stat= -p $P | grep -vc Z)" 0
for i in $(seq 12); do $V run -d --name p$i t sleep 5 >/dev/null & done; wait
is "12 at once, 12 addresses" "$(for i in $(seq 12); do $V inspect p$i; done | grep '"IPAddress"' | sort -u | wc -l)" 12
for i in $(seq 12); do $V rm -f p$i >/dev/null & done; wait

# Terminal and signals
# `script` types a stray character when its own input ends, so that is held open.
mkfifo "$W/open"
is "a terminal of its own" "$(script -qec "$V run --rm -it t sh -c 'test -t 0 && test -t 1 && stty size && echo tty'" /dev/null 0<>"$W/open" | tr -d '\r' | tail -1)" tty
( $V run --name sig t sh -c 'trap "echo caught; exit 5" TERM; echo up; while :; do sleep 0.1; done' > "$W/sig"; echo $? >> "$W/sig" ) & S=$!; until_ok grep up "$W/sig"; pkill -TERM -f "run --name sig"; wait $S
is "TERM is passed on" "$(tr '\n' ' ' < "$W/sig")" "up caught 5 "
# Holding the network lock stops a container halfway through its start.
exec 8>/run/bloody/net.lock; flock 8
( exec 8>&-; $V run --name early t sh -c 'sleep 0.3; echo survived' > "$W/early" 2>/dev/null ) & S=$!
until_ok grep -e '-> FLOCK' /proc/locks; pkill -TERM -f "run --name early"; sleep 0.2; exec 8>&-; wait $S
is "a signal during the start does not kill the engine" "$(cat "$W/early")" survived

# Hostile images
rm -rf /tmp/victim /tmp/pwned-*; mkdir /tmp/victim; mkdir "$W/h"; python3 "$HERE/hostile.py" "$W/h" "$BB"
for h in dotdot absolute vialink vialink2 hardlink etclink proclink devlink oldlink liar; do
  $V load "$W/h/$h.tar" >/dev/null 2>&1 && $V run --rm $h >/dev/null 2>&1
  is "hostile image $h touches nothing here" "$(ls /tmp/victim /tmp | grep -c pwned; ls /tmp/victim | wc -l)" $'0\n0'
done
has "a lying image is refused" "$($V load "$W/h/liar.tar" 2>&1)" "but the image says"
rmdir /tmp/victim
$V load "$W/h/big.tar" >/dev/null 2>&1; is "a zipped layer over 64 MiB" "$(run --net none big ls -l /big | awk '{print $5}')" 83886080
$V load "$W/h/devices.tar" >/dev/null 2>&1; is "device nodes in an image are left out" "$(run --net none devices sh -c 'cat /after; ls / | busybox grep -cE "mem|pipe|nnn"' 2>&1 | tr '\n' ' ')" "after0 "

# The API without any client but curl
$V daemon -H "$W/s" 2>/dev/null & D=$!; until_ok curl -sf --unix-socket "$W/s" http://x/_ping
is "socket is root's alone" "$(stat -c %a "$W/s")" 600
has "one engine to a socket" "$($V daemon -H "$W/s" 2>&1)" "already serves"
api() { curl -s --noproxy '*' --unix-socket "$W/s" "$@"; }
two() { printf "GET /_ping HTTP/1.1\r\n$1\r\nGET /version HTTP/1.1\r\nConnection: close\r\n\r\n" | timeout 10 $V dial-stdio -H "$W/s" | grep -o 'HTTP/1.1 200' | wc -l; }
is "two requests on one connection" "$(two)" 2
is "a client can end the connection" "$(two 'Connection: close\r\n')" 1
# The body must be taken in whole, or the next request would start in the middle of it.
B='{"Image":"t","Cmd":["sleep","9"]}'
is "a request after one with a body" "$(printf "POST /containers/create?name=kept HTTP/1.1\r\nContent-Length: ${#B}\r\n\r\n${B}GET /_ping HTTP/1.1\r\nConnection: close\r\n\r\n" | timeout 10 $V dial-stdio -H "$W/s" | grep -oE 'HTTP/1.1 20[01]' | wc -l)" 2
is "a request after an error" "$(printf 'GET /containers/none/json HTTP/1.1\r\n\r\nGET /_ping HTTP/1.1\r\nConnection: close\r\n\r\n' | timeout 10 $V dial-stdio -H "$W/s" | grep -oE 'HTTP/1.1 [0-9]+' | tr '\n' ' ')" "HTTP/1.1 404 HTTP/1.1 200 "
has "dial-stdio without an engine" "$($V dial-stdio -H "$W/none" 2>&1 </dev/null)" "no engine answers"
$V rm kept >/dev/null
curl -sN --noproxy '*' --unix-socket "$W/s" http://x/events > "$W/ev" & E=$!; curl -sN --noproxy '*' --unix-socket "$W/s" http://x/bloody/stats > "$W/st" & T=$!; until_ok test -s "$W/st"
N=$(pgrep -fc "daemon -H $W/s")
$V run -d --name seen -m 64m t sh -c 'while :; do :; done' >/dev/null; until_ok grep -q '"pids":1' "$W/st"; until_ok eval '[ "$(grep -c "\"cpu_ns\"" "$W/st")" -ge 3 ]'
is "stats name the container's limit" "$(grep -o '"limit":[0-9]*' "$W/st" | tail -1)" '"limit":67108864'
is "a busy container uses CPU" "$(python3 - "$W/st" <<'P'
import json,sys
r=[(j["time_ns"],j["containers"][0]["cpu_ns"]) for j in map(json.loads,open(sys.argv[1]).read().split("\n")[:-1]) if j["containers"]]
p=100*(r[-1][1]-r[0][1])/(r[-1][0]-r[0][0]); print("busy" if 30<p<130 else p)
P
)" busy
has "stats of one container, as Docker has them" "$(api 'http://x/containers/seen/stats?stream=0')" '"precpu_stats":{"cpu_usage":{"total_usage":'
$V rm -f seen >/dev/null; until_ok grep -q destroy "$W/ev"
is "events in order" "$(grep -o '"Action":"[a-z]*"' "$W/ev" | cut -d'"' -f4 | tr '\n' ' ')" "create start die destroy "
has "events name the container" "$(tail -1 "$W/ev")" '"name":"seen"'
is "past events" "$(api "http://x/events?since=1&until=$(($(date +%s)+1))" | grep -c '"name":"seen"')" 4
kill $E $T; until_ok eval '[ "$(pgrep -fc "daemon -H $W/s")" -le $((N-2)) ]'
is "streams end when their client goes" "$(pgrep -fc "daemon -H $W/s")" $((N-2))

# The docker command, if there is one
# In WSL, a `docker` under /mnt is Docker Desktop's Windows program, which cannot reach a socket in here.
if [[ $(command -v docker) == /mnt/* ]]; then echo "SKIPPED the docker command: only the Windows one is here (install docker-ce-cli)"
elif command -v docker >/dev/null; then
  K="docker -H unix://$W/s"
  is "docker run" "$($K run --rm t sh -c 'echo a; exit 0')" a
  $K run --rm t sh -c 'exit 9'; is "docker run exit code" $? 9
  $K run --rm t nosuch >/dev/null 2>&1; is "docker run, missing command" $? 127
  $K run -d --name k t sleep 30 >/dev/null; is "docker exec" "$($K exec k echo in)" in
  has "docker ps" "$($K ps)" " k"; $K rm -f k >/dev/null
  has "docker stats" "$($K run -d --name k t sleep 30 >/dev/null; $K stats --no-stream k)" " k "; $K rm -f k >/dev/null
  $K run --rm t true; has "docker events" "$($K events --since 1m --until 0s)" "container die"
fi
for c in $($V ps -a | tail -n +2 | awk '{print $1}'); do $V rm -f $c >/dev/null; done
is "no container directories left" "$(ls "$BLOODY_ROOT/containers" | wc -l)" 0
is "layers go with the last image" "$($V rmi $($V images | tail -n +2 | awk '{print $1}') >/dev/null 2>&1; ls "$BLOODY_ROOT/layers" | wc -l)" 0
echo "$ok passed, $bad failed"; [ $bad -eq 0 ]
