#!/bin/bash
# End-to-end tests of networks with names, healthchecks and compose. Needs root, curl, python3 and a
# static busybox. Usage: tests/compose.sh ./bctl [BUSYBOX]
V=$(realpath -e "${1:?which bctl binary?}") || exit 1; BB=$(realpath "${2:-/bin/busybox}")
W=$(mktemp -d); export BLOODY_ROOT=$W/root; ok=0; bad=0
finish() { [ -n "$D" ] && kill $D 2>/dev/null; for c in $($V ps -aq); do $V rm -f $c >/dev/null; done; $V network prune -f >/dev/null; rm -rf "$W"; }
trap finish EXIT
is() { if [ "$2" == "$3" ]; then ok=$((ok+1)); else bad=$((bad+1)); echo "FAIL $1"; echo "  want: $3"; echo "  got:  $2"; fi; }
has() { if [[ "$2" == *"$3"* ]]; then ok=$((ok+1)); else bad=$((bad+1)); echo "FAIL $1"; echo "  want: ...$3..."; echo "  got:  $2"; fi; }
until_ok() { for _ in $(seq 100); do "$@" >/dev/null 2>&1 && return; sleep 0.1; done; }
field() { python3 -c "import json,sys;d=json.load(sys.stdin);print(d$1)"; }

mkdir "$W/base"; cp "$BB" "$W/base/busybox"; cat > "$W/base/Dockerfile" <<'D'
FROM scratch
COPY busybox /bin/busybox
RUN ["/bin/busybox", "--install", "-s", "/bin"]
RUN mkdir -p /etc /tmp /root && echo root:x:0:0:root:/root:/bin/sh > /etc/passwd && echo well:x:1000:1000::/tmp:/bin/sh >> /etc/passwd && chmod 1777 /tmp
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
has "network prune asks first" "$($V network prune </dev/null 2>&1)" "nothing deleted"; for c in $($V ps -aq); do $V rm -f $c >/dev/null; done; $V network prune -f >/dev/null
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
# HEALTHCHECK in a Dockerfile is run, with its times, in the image's shell form and as the image's user.
printf 'FROM t\nUSER well\nENV MARK=/tmp/ok\nHEALTHCHECK --interval=300ms --retries=2 --start-period=0s CMD test -f $MARK && id -un > /tmp/who\nCMD ["sleep","60"]\n' > "$W/base/H2"; $V build -t shellhealth -f "$W/base/H2" "$W/base" >/dev/null 2>&1; is "build with HEALTHCHECK" $? 0
$V run -d --name sick shellhealth >/dev/null; until_ok eval "$V ps | grep sick | grep -q unhealthy"; has "HEALTHCHECK fails when its test does" "$($V ps | grep sick)" "(unhealthy)"
$V exec sick touch /tmp/ok; until_ok eval "$V ps | grep sick | grep -q '(healthy)'"; has "and gets well" "$($V ps | grep sick) $($V exec sick cat /tmp/who)" "(healthy)"; is "as the image's user" "$($V exec sick cat /tmp/who)" well
is "HEALTHCHECK's times" "$($V inspect sick | field "['Config']['Healthcheck']['Interval']") $($V inspect sick | field "['Config']['Healthcheck']['Retries']")" "300000000 2"; $V rm -f sick >/dev/null
$V rm -f h slow fromimage none >/dev/null; sleep 0.3; is "no healthcheck outlives its container" "$(pgrep -fc -- '--name (h|slow|fromimage) ')" 0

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
is "logs with their times, over the API" "$($V run --name say t echo hi >/dev/null; api --output - 'http://x/containers/say/logs?stdout=1&timestamps=1' | tr -d '\0' | grep -acE '20[0-9-]{8}T[0-9:.]+Z hi$'; $V rm say >/dev/null)" 1
$V rm -f k >/dev/null; is "removed over the API" "$(api -o /dev/null -w '%{http_code}' -X DELETE http://x/networks/viaapi)" 204

# Compose
mkdir -p "$W/shop/web/site" "$W/shop/sub"; cd "$W/shop"
printf 'FROM t\nARG GREET=none\nENV GREET=$GREET\nCOPY site /site\nCMD ["httpd","-f","-p","80","-h","/site"]\n' > web/Dockerfile; echo hello > web/site/index.html
printf 'PORT=18093\nWORD="from the env file"\n' > .env; printf 'A=file\nB=file\n' > web.env
cat > compose.yaml <<'Y'
x-common: &common {restart: unless-stopped, stop_grace_period: 1s, labels: {team: shop}}
services:
  web:
    <<: *common
    build: {context: ./web, args: {GREET: "${GREETING:-hi}"}}
    ports: ["127.0.0.1:${PORT}:80"]
    env_file: web.env
    environment: {B: over, WORD: "${WORD}", DOLLAR: "a$$b"}
    depends_on: {db: {condition: service_healthy}, seed: {condition: service_completed_successfully}}
    volumes: ["./web/site:/site:ro", "/scratch"]
    networks: [front, back]
  db:
    <<: *common
    image: t
    command: sh -c "sleep 1; echo ready; touch /data/ok; exec sleep 300"
    volumes: [data:/data]
    healthcheck: {test: "test -f /data/ok", interval: 20s}
    networks: {back: {aliases: [store]}}
    mem_limit: 64mb
    cap_drop: [ALL]
    extra_hosts: ["far:10.1.2.3"]
  seed: {image: t, command: [sh, -c, "echo seeded; exit 0"], networks: [back], container_name: the-seed}
  tools: {image: t, command: sleep 300, profiles: [debug]}
networks: {front: , back: {internal: true}}
volumes: {data: }
Y
C="$V compose"
mkdir "$W/stages"; printf 'FROM t AS small\nARG WHAT\nRUN echo $WHAT > /what\nCMD ["cat","/what"]\nFROM t\nRUN false\n' > "$W/stages/Dockerfile"
printf 'services: {one: {build: {context: ., target: small, args: [WHAT=stage], tags: ["also:this"], labels: {l: m}}}}\n' > "$W/stages/compose.yaml"
(cd "$W/stages"; $C build >/dev/null 2>&1); is "build with a target, arguments and more tags" "$($V run --rm also:this) $($V run --rm stages-one) $($V inspect stages-one | grep -c '"l": "m"')" "stage stage 1"
$C up -d > "$W/up" 2>&1; is "compose up" $? 0; [ -s "$W/up" ] && has "waits for a healthy service" "$(cat "$W/up")" "shop-db-1  Healthy"
has "ps" "$($C ps)" "shop-web-1"; has "ps shows health" "$($C ps)" "(healthy)"
until_ok curl -sf --noproxy '*' http://127.0.0.1:18093/; is "built, bound and published" "$(curl -s --noproxy '*' http://127.0.0.1:18093/)" hello
is "environment" "$($C exec -T web sh -c 'echo $GREET $A $B $WORD $DOLLAR')" 'hi file over from the env file a$b'
is "services by name and alias" "$($C exec -T web sh -c 'ping -c1 -W1 db >/dev/null && ping -c1 -W1 store >/dev/null && echo yes')" yes
is "started in order" "$(python3 - "$BLOODY_ROOT" <<'P'
import glob,json,sys
s={}
for f in glob.glob(sys.argv[1]+"/containers/*/spec.json"): s[json.load(open(f))["labels"].get("com.docker.compose.service")]=json.load(open(f.replace("spec","state")))
print(s["db"]["started"]<s["web"]["started"], s["seed"]["finished"]<s["web"]["started"], s["seed"]["exit_code"])
P
)" "True True 0"
is "limits, capabilities and hosts" "$($V inspect shop-db-1 | field "['HostConfig']['Memory']") $($C exec -T db awk '/CapBnd/{print $2}' /proc/self/status) $($C exec -T db grep -c far /etc/hosts)" "67108864 0000000000000000 1"
is "Docker's labels" "$($V inspect shop-web-1 | field "['Config']['Labels']['com.docker.compose.service']") $($V inspect shop-web-1 | field "['Config']['Labels']['team']")" "web shop"
is "a service in a profile stays out" "$($C ps -aq | wc -l)" 3
is "the time to stop is kept with the container" "$($V inspect shop-web-1 | field "['Config']['StopTimeout']")" 1
has "logs carry names" "$($C logs)" "shop-db-1  | ready"; has "logs of one" "$($C logs --no-log-prefix seed)" seeded
WEB=$($V inspect shop-web-1 | field "['Id']"); DB=$($V inspect shop-db-1 | field "['Id']")
$C up -d >/dev/null 2>&1; is "nothing changed, nothing recreated" "$($V inspect shop-web-1 | field "['Id']") $($V inspect shop-db-1 | field "['Id']")" "$WEB $DB"
GREETING=ho $C up -d --build >/dev/null 2>&1; is "only what changed is recreated" "$([ "$($V inspect shop-web-1 | field "['Id']")" != "$WEB" ] && echo new) $([ "$($V inspect shop-db-1 | field "['Id']")" == "$DB" ] && echo same) $($C exec -T web sh -c 'echo $GREET')" "new same ho"
$C stop -t 1 web >/dev/null 2>&1; is "stop one" "$($C ps -q | wc -l)" 1; $C start web >/dev/null 2>&1; is "start it" "$($C ps -q | wc -l)" 2
$C restart -t 0 >/dev/null 2>&1; until_ok curl -sf --noproxy '*' http://127.0.0.1:18093/; is "restart" "$(curl -s --noproxy '*' http://127.0.0.1:18093/)" hello
is "from a folder below" "$(cd sub && $C config --services | tr '\n' ' ')" "db seed web "
is "config fills in" "$($C config | grep -c '127.0.0.1:18093:80')" 1
printf 'services: {web: {environment: {B: third}}, extra: {image: t, command: sleep 300}}\n' > compose.override.yaml
$C up -d >/dev/null 2>&1; is "an override file" "$($C exec -T web sh -c 'echo $B $A') $($C ps -q | wc -l)" "third file 3"; rm compose.override.yaml
has "strays are named" "$($C up -d 2>&1)" "shop-extra-1"; $C up -d --remove-orphans >/dev/null 2>&1; is "strays go when asked" "$($C ps | grep -c extra)" 0
$C down >/dev/null 2>&1; is "down leaves the volume" "$($V ps -aq | wc -l) $($V network ls -q | wc -l) $($V volume ls -q | grep -c shop_data)" "0 3 1"
$C up -d >/dev/null 2>&1; $C down -v >/dev/null 2>&1; is "down -v" "$($V volume ls -q | grep -c shop)" 0
mkdir "$W/log"; printf 'services: {a: {image: t, command: "true", logging: {driver: json-file, options: {max-size: 3m, max-file: "2"}}}}\n' > "$W/log/compose.yaml"; $V compose -f "$W/log/compose.yaml" up -d >/dev/null 2>&1
has "limits for logs in the file" "$($V inspect log-a-1 | tr -d ' \n')" '"max-size":"3145728","max-file":"2"'; $V compose -f "$W/log/compose.yaml" down >/dev/null 2>&1
# A database whose file names no volume keeps its data, also through down and up.
mkdir "$W/keep"; printf 'FROM t\nVOLUME /data\n' > "$W/keep/Dockerfile"; printf 'services: {db: {build: ., command: sleep 300}}\n' > "$W/keep/compose.yaml"; K="$V compose -f $W/keep/compose.yaml"
$K up -d >/dev/null 2>&1; $K exec -T db sh -c 'echo kept > /data/f'; $K up -d --force-recreate >/dev/null 2>&1; is "data outlives a new container" "$($K exec -T db cat /data/f)" kept
$K down >/dev/null 2>&1; $K up -d >/dev/null 2>&1; is "and down and up" "$($K exec -T db cat /data/f) $($V volume ls -q | grep -c keep_db_)" "kept 1"; $K down -v >/dev/null 2>&1; is "down -v takes it" "$($V volume ls -q | grep -c keep_)" 0
( $C -p fore up seed db > "$W/fore" 2>&1; echo "code $?" >> "$W/fore" ) & S=$!; until_ok grep -q ready "$W/fore"; pkill -INT -f "compose -p fore up"; wait $S
has "in the foreground, with logs" "$(cat "$W/fore")" "fore-db-1 | ready"; has "Ctrl-C stops all" "$(tail -3 "$W/fore")" "code 130"; is "and nothing runs on" "$($V ps -q | wc -l)" 0; $C -p fore down -v >/dev/null 2>&1
mkdir -p "$W/two/app"; printf 'FROM t\nARG X=no\nRUN echo $X > /x\n' > "$W/two/app/Dockerfile"; echo M=1 > "$W/two/a.env"; echo N=2 > "$W/two/b.env"
printf 'services: {a: {build: ./app, env_file: a.env, command: '"'"'sh -c "printf \\"x\\ty\\n\\"; cat /x; echo $$M$$N"'"'"'}}\n' > "$W/two/compose.yaml"; printf 'services: {a: {build: {args: {X: merged}}, env_file: b.env}}\n' > "$W/two/compose.override.yaml"
(cd "$W/two"; $C up >/dev/null 2>&1; $C logs --no-log-prefix > "$W/two/out" 2>&1; $C down >/dev/null 2>&1); is "short forms merge with long ones" "$(tr '\n' ' ' < "$W/two/out")" $'x\ty merged 12 '
no() { printf "$2" > "$W/bad.yaml"; has "refused: $1" "$($C -f "$W/bad.yaml" up -d 2>&1)" "$3"; }
no "an unknown key" 'services: {a: {image: t, tmpfs: /x}}' "service a: tmpfs is not supported yet"
no "an unknown key at the top" 'services: {a: {image: t}}\nsecrets: {x: {file: ./x}}' "secrets in a compose file"
no "a circle" 'services: {a: {image: t, depends_on: [b]}, b: {image: t, depends_on: [a]}}' "circle"
no "a missing variable" 'services: {a: {image: "${NOPE:?say which}"}}' "say which"
no "an unknown volume" 'services: {a: {image: t, volumes: ["v:/v"]}}' "does not have under volumes"
no "a service that never gets healthy" 'services: {a: {image: t, command: sleep 60, healthcheck: {test: "false", interval: 200ms, retries: 1}}, b: {image: t, depends_on: {a: {condition: service_healthy}}}}' "unhealthy"
is "the rest leaves nothing" "$($C -f "$W/bad.yaml" down 2>/dev/null; $V ps -aq | wc -l)" 0
cd /
echo "$ok passed, $bad failed"; [ $bad -eq 0 ]
