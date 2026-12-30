#!/bin/bash
# End-to-end tests of networks with names, healthchecks and compose. Needs root, curl, python3 and a
# static busybox. Usage: tests/compose.sh ./bctl [BUSYBOX]
V=$(realpath "${1:?which bctl binary?}"); BB=$(realpath "${2:-/bin/busybox}")
W=$(mktemp -d); export BLOODY_ROOT=$W/root; ok=0; bad=0
finish() { [ -n "$D" ] && kill $D 2>/dev/null; for c in $($V ps -aq); do $V rm -f $c >/dev/null; done; $V network prune >/dev/null; rm -rf "$W"; }
trap finish EXIT
is() { if [ "$2" == "$3" ]; then ok=$((ok+1)); else bad=$((bad+1)); echo "FAIL $1"; echo "  want: $3"; echo "  got:  $2"; fi; }
has() { if [[ "$2" == *"$3"* ]]; then ok=$((ok+1)); else bad=$((bad+1)); echo "FAIL $1"; echo "  want: ...$3..."; echo "  got:  $2"; fi; }
until_ok() { for _ in $(seq 100); do "$@" >/dev/null 2>&1 && return; sleep 0.1; done; }
field() { python3 -c "import json,sys;d=json.load(sys.stdin);print(d$1)"; }

mkdir "$W/base"; cp "$BB" "$W/base/busybox"; cat > "$W/base/Dockerfile" <<'D'
FROM scratch
COPY busybox /bin/busybox
RUN ["/bin/busybox", "--install", "-s", "/bin"]
RUN mkdir -p /etc /tmp /root && echo root:x:0:0:root:/root:/bin/sh > /etc/passwd
CMD ["sh"]
D
$V build -t t "$W/base" >/dev/null 2>&1; is "build from scratch" $? 0

# Networks with names
$V network create one >/dev/null; $V network create two --subnet 10.99.7.0/24 >/dev/null
has "networks are listed" "$($V network ls)" "10.99.7.0/24"
has "a taken name is refused" "$($V network create one 2>&1)" "taken"
has "a taken range is refused" "$($V network create --subnet 10.99.0.0/16 three 2>&1)" "already used"
has "the default network's range is refused" "$($V network create --subnet 10.83.4.0/24 three 2>&1)" "already used"
has "an unknown network is refused" "$($V run --rm --network nope t true 2>&1)" "no such network"
$V run -d --name a --network one --network-alias front --hostname boat t sh -c 'mkdir /w; echo from-a > /w/index.html; httpd -f -p 80 -h /w' >/dev/null
$V run -d --name b --network one t sleep 90 >/dev/null; $V run -d --name c --network two --ip 10.99.7.50 t sleep 90 >/dev/null
IPA=$($V inspect a | field "[0]" 2>/dev/null || $V inspect a | field "['NetworkSettings']['Networks']['one']['IPAddress']")
until_ok $V exec b wget -qO- http://a/
is "by name" "$($V exec b wget -qO- http://a/)" from-a
is "by alias" "$($V exec b wget -qO- http://front/)" from-a
is "one that came earlier finds one that came later" "$($V exec a sh -c 'ping -c1 -W1 b >/dev/null && echo yes')" yes
is "its own name" "$($V exec a sh -c 'ping -c1 -W1 boat >/dev/null && echo yes')" yes
is "a given address" "$($V exec c ip -4 -o addr show eth0 | awk '{print $4}')" 10.99.7.50/24
is "other networks do not know the name" "$($V exec c cat /etc/hosts | grep -c front)" 0
is "networks are cut off from one another" "$($V exec c wget -T 2 -qO- http://$IPA/ 2>&1 | grep -c from-a)" 0
is "the default network is cut off from them too" "$($V run --rm t wget -T 2 -qO- http://$IPA/ 2>&1 | grep -c from-a)" 0
python3 -m http.server 18090 --bind 127.0.0.1 --directory "$W/base" >/dev/null 2>&1 & S=$!; sleep 0.5
# What a container with NET_ADMIN could do: send 127.0.0.1 out of its own cable.
is "this machine's loopback is out of reach" "$(nsenter -t $($V inspect b | field "['State']['Pid']") -n sh -c 'ip addr flush dev lo; echo 1 > /proc/sys/net/ipv4/conf/all/route_localnet; ip route add 127.0.0.1/32 via '$($V network inspect one | field "['IPAM']['Config'][0]['Gateway']")'; curl -s -m 2 http://127.0.0.1:18090/; ip route del 127.0.0.1/32; ip addr add 127.0.0.1/8 dev lo' | grep -c Dockerfile)" 0
for n in one two; do BR=bloody-$($V network inspect $n | field "['Id'][:8]"); is "loopback guard for $n" "$(iptables -S INPUT | grep -- "-i $BR " | grep -c -- '-d 127.0.0.0/8.*DROP')" 1; done; kill $S
$V network connect --alias visitor one c; is "connected while running" "$($V exec c wget -qO- http://a/; $V exec a sh -c 'ping -c1 -W1 visitor >/dev/null && echo yes')" $'from-a\nyes'
$V network disconnect one c; is "disconnected while running" "$($V exec c wget -T 2 -qO- http://$IPA/ 2>&1 | grep -c from-a; $V exec a grep -c visitor /etc/hosts)" $'0\n0'
$V exec b sh -c 'echo "10.1.1.1 mine" >> /etc/hosts'; $V stop -t 0 a >/dev/null; is "one that stops is forgotten, what a program wrote is not" "$($V exec b grep -c front /etc/hosts; $V exec b grep -c mine /etc/hosts)" $'0\n1'
$V start a >/dev/null; until_ok $V exec b wget -qO- http://a/; is "and found again" "$($V exec b wget -qO- http://a/)" from-a
is "the way out" "$($V exec b ip route | grep -c '^default via')" 1
$V run -d --name p --network one -p 18091:80 t sh -c 'mkdir /w; echo published > /w/index.html; httpd -f -p 80 -h /w' >/dev/null; until_ok curl -sf --noproxy '*' http://127.0.0.1:18091/
is "a published port on a network with a name" "$(curl -s --noproxy '*' http://127.0.0.1:18091/)" published
$V network create --internal shut >/dev/null; $V run -d --name i --network shut t sleep 60 >/dev/null
is "an internal network has no way out" "$($V exec i ip route | grep -c default)" 0
has "nor published ports" "$($V run --rm --network shut -p 18092:80 t true 2>&1)" "internal"
is "in two networks at once" "$($V run --rm --network one --network two t sh -c 'ls /sys/class/net | tr "\n" " "; ping -c1 -W1 a >/dev/null && ping -c1 -W1 c >/dev/null && echo both')" "eth0 eth1 lo both"
is "--add-host" "$($V run --rm --add-host far:10.9.8.7 t grep far /etc/hosts | tr '\t' ' ')" "10.9.8.7 far"
has "a used network stays" "$($V network rm one 2>&1)" "in use by"
for i in 1 2 3 4 5 6 7 8; do $V run -d --name n$i --network one t sleep 60 >/dev/null & done; wait
is "8 at once, 8 addresses, all known" "$(for i in 1 2 3 4 5 6 7 8; do $V exec b sh -c "grep -w n$i /etc/hosts"; done | awk '{print $1}' | sort -u | wc -l)" 8
IDS=$($V network ls -q | wc -l); for c in $($V ps -aq); do $V rm -f $c >/dev/null; done; $V network prune >/dev/null
is "networks go, and leave nothing behind" "$($V network ls -q | wc -l) $(iptables-save | grep -c '10.99.7') $(ip -o link | grep -c "$BR")" "3 0 0"

# Healthchecks
$V run -d --name h --health-cmd 'test -f /ok' --health-interval 1s --health-retries 2 t sleep 60 >/dev/null
has "starting" "$($V ps)" "health: starting"
until_ok eval "$V ps | grep -q unhealthy"; has "unhealthy after its retries" "$($V ps)" "(unhealthy)"
$V exec h touch /ok; until_ok eval "$V ps | grep -q '(healthy)'"; has "healthy again" "$($V ps)" "(healthy)"
is "health in inspect" "$($V inspect h | field "['State']['Health']['Status']")" healthy
$V run -d --name slow --health-cmd 'sleep 30' --health-interval 1s --health-timeout 1s --health-retries 1 t sleep 60 >/dev/null
until_ok eval "$V ps | grep slow | grep -q unhealthy"; has "a test that takes too long fails" "$($V inspect slow)" "took longer"
printf 'FROM t\nHEALTHCHECK --interval=1s CMD ["true"]\nCMD ["sleep","60"]\n' > "$W/base/H"; $V build -t withhealth -f "$W/base/H" "$W/base" >/dev/null 2>&1
$V run -d --name fromimage withhealth >/dev/null; until_ok eval "$V ps | grep fromimage | grep -q '(healthy)'"; has "a healthcheck from the image" "$($V ps | grep fromimage)" "(healthy)"
$V run -d --name none --no-healthcheck withhealth >/dev/null; is "--no-healthcheck" "$($V ps | grep -w none | grep -c health:)" 0
P=$(pgrep -fc "$V run -d --name h "); $V rm -f h slow fromimage none >/dev/null; sleep 0.3; is "no healthcheck outlives its container" "$(pgrep -fc -- '--name (h|slow|fromimage) ')" 0

# The API
$V daemon -H "$W/s" 2>/dev/null & D=$!; until_ok curl -sf --unix-socket "$W/s" http://x/_ping
api() { curl -s --noproxy '*' --unix-socket "$W/s" "$@"; }
NID=$(api -X POST -H 'Content-Type: application/json' -d '{"Name":"viaapi","Labels":{"k":"v"}}' http://x/networks/create | field "['Id']")
is "network over the API" "$(api "http://x/networks/$NID" | field "['Labels']['k']")" v
is "networks that are always there" "$(api 'http://x/networks?filters=%7B%22type%22%3A%5B%22builtin%22%5D%7D' | python3 -c 'import json,sys;print(*sorted(n["Name"] for n in json.load(sys.stdin)))')" "bridge host none"
C=$(api -X POST -d '{"Image":"t","Cmd":["sleep","60"],"HostConfig":{"NetworkMode":"viaapi"},"NetworkingConfig":{"EndpointsConfig":{"viaapi":{"Aliases":["db"]}}},"Healthcheck":{"Test":["CMD","true"],"Interval":1000000000}}' 'http://x/containers/create?name=k' | field "['Id']")
api -X POST http://x/containers/k/start; is "aliases over the API" "$($V exec k grep -cw db /etc/hosts)" 1
is "a container on the network's page" "$(api http://x/networks/viaapi | field "['Containers']['$C']['Name']")" k
until_ok eval "api http://x/containers/k/json | grep -q '\"Status\":\"healthy\"'"; is "health over the API" "$(api http://x/containers/k/json | field "['State']['Health']['Status']")" healthy
is "a used network stays, over the API" "$(api -o /dev/null -w '%{http_code}' -X DELETE http://x/networks/viaapi)" 409
$V rm -f k >/dev/null; is "removed over the API" "$(api -o /dev/null -w '%{http_code}' -X DELETE http://x/networks/viaapi)" 204
#COMPOSE
echo "$ok passed, $bad failed"; [ $bad -eq 0 ]
