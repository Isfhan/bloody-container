#!/bin/bash
# End-to-end tests of volumes, copying, clean-up, restarts and terminals. Needs what e2e.sh needs. Usage: tests/features.sh ./bctl
V=$(realpath -e "${1:?which bctl binary?}") || exit 1; HERE=$(dirname "$(realpath "$0")"); W=$(mktemp -d); export BLOODY_ROOT=$W/root; ok=0; bad=0
finish() { for c in $($V ps -aq); do $V rm -f $c >/dev/null; done; [ -n "$D" ] && kill $D; rm -rf "$W"; }; trap finish EXIT
is() { if [ "$2" == "$3" ]; then ok=$((ok+1)); else bad=$((bad+1)); echo "FAIL $1"; echo "  want: $3"; echo "  got:  $2"; fi; }
has() { if [[ "$2" == *"$3"* ]]; then ok=$((ok+1)); else bad=$((bad+1)); echo "FAIL $1"; echo "  want: ...$3..."; echo "  got:  $2"; fi; }
until_ok() { for _ in $(seq 100); do "$@" >/dev/null 2>&1 && return; sleep 0.1; done; }
run() { $V run --rm "$@" 2>&1; }
mkdir $W/base; cp $(command -v busybox) $W/base/busybox; cat > $W/base/Dockerfile <<'D'
FROM scratch
COPY busybox /bin/busybox
RUN ["/bin/busybox", "--install", "-s", "/bin"]
RUN mkdir -p /etc /tmp /root /seed && echo root:x:0:0:root:/root:/bin/sh > /etc/passwd && echo hi > /seed/f && chown -R 1000 /seed
CMD ["sh"]
D
$V build -t t $W/base >/dev/null 2>&1; is build $? 0
$V daemon -H $W/s 2>$W/derr & D=$!; until_ok curl -sf --unix-socket $W/s http://x/_ping
api() { curl -s --max-time 10 --unix-socket $W/s "$@"; }
$V run -d --name c1 --restart always t sh -c 'sleep 0.2; exit 3' >/dev/null
until_ok eval '[ "$($V inspect c1 | grep -o "\"RestartCount\": [0-9]*" | cut -d" " -f2)" -ge 2 ]'
is "restarts by itself" "$([ "$($V inspect c1 | grep -o '"RestartCount": [0-9]*' | cut -d' ' -f2)" -ge 2 ] && echo yes)" yes
$V stop -t 1 c1 >/dev/null; sleep 1; has "stays stopped" "$($V ps -a)" "Exited"; $V rm c1 >/dev/null
$V run -d --name c2 --restart on-failure:2 t false >/dev/null; sleep 1.5; is "gives up" "$($V inspect c2 | grep -oE '"(RestartCount|Status)": [^,]*' | tr '\n' ' ')" '"Status": "exited" "RestartCount": 2 '; $V rm c2 >/dev/null
$V run -d --name p t sh -c 'while :; do echo x; sleep 0.05; done' >/dev/null; $V pause p >/dev/null; A=$($V logs p | wc -l); sleep 0.5
is "paused stands still" "$($V logs p | wc -l)" "$A"; has "ps paused" "$($V ps)" "(Paused)"; $V unpause p >/dev/null; sleep 0.3
is "goes on" "$([ $($V logs p | wc -l) -gt $A ] && echo yes)" yes
$V pause p >/dev/null; $V stop -t 1 p >/dev/null; has "a paused one can be stopped" "$($V ps -a)" "Exited"
$V rename p q; has rename "$($V ps -a)" " q"; $V rm q >/dev/null
is "seeded volume" "$(run -v v1:/seed t sh -c 'cat /seed/f; stat -c %u /seed')" $'hi\n1000'
is "a volume with something in it is left alone" "$(run -v v1:/seed t mv /seed/f /seed/mine; run -v v1:/seed t ls /seed)" mine
$V run -d --name u -v v1:/x t sleep 60 >/dev/null
has "volume in use" "$($V volume rm v1 2>&1)" "in use by u"; is "409" "$(api -o /dev/null -w '%{http_code}' -X DELETE http://x/volumes/v1)" 409
has "volume ls" "$($V volume ls)" "v1"; has "api volumes" "$(api http://x/volumes)" '"Name":"v1"'
echo data > $W/f; $V cp $W/f u:/tmp/g; is "cp in" "$($V exec u cat /tmp/g)" data
$V exec u sh -c 'mkdir -p /d/e; echo 1 > /d/e/f; ln -s /etc/shadow /d/l'; $V cp u:/d $W/out; is "cp out" "$(cat $W/out/e/f; readlink $W/out/l)" $'1\n/etc/shadow'
$V exec u ln -s /../../../../etc /lnk; $V cp $W/f u:/lnk/evil-bc; is "cp stays inside" "$(ls /etc/evil-bc 2>&1 | grep -c 'No such'; $V exec u cat /etc/evil-bc)" $'1\ndata'
has diff "$($V diff u)" "A /tmp/g"; has top "$($V top u)" "sleep 60"
$V stop -t 0 u >/dev/null; $V cp u:/tmp/g $W/g2; is "cp from a stopped one" "$(cat $W/g2)" data; has "cp to a volume of a stopped one" "$($V cp $W/f u:/x/y 2>&1)" "start u first"
$V commit u kept >/dev/null; is commit "$(run kept cat /tmp/g)" data; $V tag kept kept:two; has tag "$($V images)" "kept:two"; has history "$($V history kept)" "commit of u"
has "df" "$($V system df)" "Volumes"; has "api df" "$(api http://x/system/df)" '"UsageData":{"Size":'
$V rm u >/dev/null; has "prune asks first" "$($V volume prune </dev/null 2>&1; $V volume ls -q)" $'without asking)\nv1'; has "prune volumes" "$($V volume prune -f)" v1
L=$(printf 'a%.0s' $(seq 64)); K=$(ls $BLOODY_ROOT/layers | sort | tr '\n' ' '); mkdir $BLOODY_ROOT/layers/$L; echo left > $BLOODY_ROOT/layers/$L/layer.tar
$V image prune -f >/dev/null; is "layers of no image are cleared, the others stay" "$(ls $BLOODY_ROOT/layers | sort | tr '\n' ' ')" "$K"
is "signals start at their default" "$(trap '' INT PIPE; run t grep -E 'Sig(Ign|Blk)' /proc/self/status | tr -d '\t\n')" SigBlk:0000000000000000SigIgn:0000000000000000
is "gone" "$($V volume ls -q)" ""
# An image that wants a volume gets one, and it outlives the container unless somebody says otherwise.
mkdir $W/db; printf 'FROM t\nRUN mkdir /data && echo first > /data/a && chown 1000 /data\nVOLUME /data\nRUN echo second > /data/b\n' > $W/db/Dockerfile; $V build -t db $W/db >/dev/null 2>&1; is "build with VOLUME leaves no volume" "$? $($V volume ls -q | wc -l)" "0 0"
$V run -d --name d1 db sh -c 'echo mine >> /data/a; sleep 60' >/dev/null; N=$($V volume ls -q); until_ok $V exec d1 grep mine /data/a
is "an image's volume is made and filled" "$(echo "$N" | grep -cE '^[0-9a-f]{64}$') $($V exec d1 cat /data/a /data/b | tr '\n' ' ')$($V exec d1 stat -c %u /data)" "1 first mine second 1000"
$V stop -t 0 d1 >/dev/null; $V start d1 >/dev/null; is "it is the same after a restart" "$($V volume ls -q) $($V exec d1 grep -c mine /data/a)" "$N 2"
$V rm -f d1 >/dev/null; is "the data outlives the container" "$(run -v $N:/data t grep -c mine /data/a) $($V volume ls -q)" "2 $N"
run db true; is "--rm takes its own volume along" "$($V volume ls -q)" "$N"
run -v $N:/data db true; is "but not one that was named" "$($V volume ls -q)" "$N"
$V create --name d2 db true >/dev/null; $V rm -v d2 >/dev/null; $V create --name d2 -v $N:/data db true >/dev/null; $V rm -v d2 >/dev/null; is "rm -v takes its own, not a named one" "$($V volume ls -q)" "$N"
$V create --name d3 t true >/dev/null; $V create --name d3 db true >/dev/null 2>&1; is "one that is refused leaves none" "$($V volume ls -q)" "$N"; $V rm d3 >/dev/null
mkdir $W/under; echo host > $W/under/h; is "a folder inside an image's volume" "$(run -v $W/under:/data/sub db cat /data/a /data/sub/h | tr '\n' ' ')" "first host "
is "-v with only a place" "$(run -v /seed t sh -c 'cat /seed/f; grep -c " /seed " /proc/mounts' | tr '\n' ' ')$($V volume ls -q)" "hi 1 $N"
I=$(api -X POST -H 'Content-Type: application/json' -d '{"Image":"t","Cmd":["true"],"Volumes":{"/v":{}}}' http://x/containers/create | grep -oE '[0-9a-f]{64}'); is "the API makes one too" "$($V volume ls -q | wc -l)" 2
api -X DELETE "http://x/containers/$I?v=1"; is "and removes it when asked" "$($V volume ls -q)" "$N"; $V volume rm $N >/dev/null; $V rmi db >/dev/null
is "unknown filter refused" "$(api -o /dev/null -w '%{http_code}' -X POST 'http://x/containers/prune?filters=%7B%22until%22%3A%5B%221h%22%5D%7D')" 501
has "terminals over the API" "$(python3 "$HERE/terminal.py" "$W/s" 2>&1)" "all well"
# Starting, stopping and removing close together
for c in $($V ps -aq); do $V rm -f $c >/dev/null; done
lines() { $V logs "$1" 2>/dev/null | wc -l; }; state() { $V inspect "$1" 2>&1 | grep -o '"Status": "[a-z]*"' | cut -d'"' -f4; }
$V create --name s1 t sh -c 'echo up; exec sleep 60' >/dev/null; for _ in 1 2 3 4 5; do $V start s1 >/dev/null 2>&1 & W1="$W1 $!"; done; wait $W1
sleep 0.3; is "five starts at once start it once" "$(lines s1)" 1; is "starting what runs already is no error" "$($V start s1 2>&1) $? $(lines s1)" "s1 0 1"; $V rm -f s1 >/dev/null
$V run -d --name s2 --restart always t sh -c 'echo up; exec sleep 60' >/dev/null; until_ok eval '[ "$(lines s2)" = 1 ]'
for i in $(seq 10); do $V stop -t 0 s2; $V start s2; done >/dev/null 2>&1; until_ok eval '[ "$(lines s2)" -ge 11 ]'; sleep 0.5; is "its old shim does not start it too" "$(lines s2)" 11
$V stop -t 0 s2 >/dev/null; sleep 0.5; is "and it stays stopped" "$(state s2)" exited; $V rm -f s2 >/dev/null
# Holding the network lock stops a container halfway through its start.
halfway() { exec 8>/run/bloody/net.lock; flock 8; ( exec 8>&-; $V start $1 >/dev/null 2>&1 ) & S=$!; until_ok grep -e '-> FLOCK' /proc/locks; ( exec 8>&-; shift; $V "$@" >/dev/null 2>&1 ) & R=$!; sleep 0.3; exec 8>&-; wait $S $R; }
$V create --name s3 t sleep 60 >/dev/null; halfway s3 stop -t 0 s3; is "stopped while it starts" "$(state s3)" exited
halfway s3 rm -f s3; is "removed while it starts" "$($V ps -a | grep -c ' s3$'; pgrep -fc "start s3")" $'0\n0'
$V run -d --name s4 --restart on-failure:2 t sh -c 'echo x; exit 1' >/dev/null; until_ok eval '[ "$(lines s4)" = 3 ]'; until_ok eval '[ "$(state s4)" = exited ]'
$V start s4 >/dev/null; until_ok eval '[ "$(lines s4)" = 6 ]'; is "started by hand, it may restart as often once more" "$(lines s4)" 6; until_ok $V rm s4
for i in $(seq 20); do $V run -d --name n$i t sleep 60 >/dev/null & W2="$W2 $!"; done; wait $W2
is "20 at once all run, each with its own address" "$($V ps | grep -c ' Up .* n[0-9]*$'; for i in $(seq 20); do $V inspect n$i; done | grep '"IPAddress": "1' | sort -u | wc -l)" $'20\n20'
for i in $(seq 20); do $V rm -f n$i >/dev/null & W3="$W3 $!"; done; wait $W3

# What runs leave behind
left() { ls -A $BLOODY_ROOT/containers $BLOODY_ROOT/tmp 2>/dev/null | grep -vc -e : -e '^$'; grep -c $W /proc/mounts; ls -d /sys/fs/cgroup/{,*/}bloody/*/ 2>/dev/null | grep -E '/[0-9a-f]{64}/' | grep -c -f $W/ids; ip -o link | grep -c -f $W/ends; iptables-save | grep -c 18093; for p in $(pgrep -f "^$V run"); do grep -qsz "^BLOODY_ROOT=$BLOODY_ROOT\$" /proc/$p/environ && echo $p; done | wc -l; ls /proc/$D/fd | wc -l; }
F=$(ls /proc/$D/fd | wc -l); for i in $(seq 30); do C=$($V run -d --rm -p 18093:80 t sleep 60); echo $C; $V rm -f $C >/dev/null; $V run --rm t true; api http://x/containers/json >/dev/null; done > $W/ids; cut -c1-10 $W/ids | sed 's/^/ve/' > $W/ends
until_ok eval '[ "$(left | tr "\n" " ")" = "0 0 0 0 0 0 $F " ]'; is "nothing is left after 60 runs" "$(left | tr '\n' ' ')" "0 0 0 0 0 0 $F "
quick() { $V run "$@" t grep -c ' / overlay .*volatile' /proc/mounts; }
is "only files that go at the end are not written out" "$(quick --rm; quick --name kept)" $'1\n0'; $V rm kept >/dev/null
C=$($V run -d --rm --name gone t sleep 60); kill -9 $(sed 's/.*"shim":\([0-9]*\).*/\1/' $BLOODY_ROOT/containers/$C/state.json); until_ok eval '[ "$(state gone)" = exited ]'
has "and such a container does not start twice" "$($V start gone 2>&1)" "delete it with: bctl rm gone"; $V rm -f gone >/dev/null
C=$($V run -d --name k1 -p 18094:80 t sleep 60); kill -9 $(sed 's/.*"shim":\([0-9]*\).*/\1/' $BLOODY_ROOT/containers/$C/state.json); until_ok eval '[ "$(state k1)" = exited ]'
$V run -d --name k2 -p 18094:80 t sh -c 'mkdir /w; echo second > /w/index.html; exec httpd -f -h /w' >/dev/null; until_ok curl -sf -m1 --noproxy '*' http://127.0.0.1:18094/
is "a killed shim's port rules give way" "$(curl -s -m2 --noproxy '*' http://127.0.0.1:18094/; iptables-save | grep -c 'dport 18094')" $'second\n2'
kill -9 $(sed 's/.*"shim":\([0-9]*\).*/\1/' $BLOODY_ROOT/containers/$($V inspect k2 | grep -oE '"Id": "[0-9a-f]{64}' | cut -c8-)/state.json); until_ok eval '[ "$(state k2)" = exited ]'
$V rm k1 k2 >/dev/null; is "and go with the container" "$(iptables-save | grep -c 'dport 18094')" 0

# Exit codes as Docker documents them, and mistakes on the command line
code() { "$@" >/dev/null 2>&1; echo $?; }
is "125 for the engine, 126 for what cannot run, 127 for what is not there" "$(code $V run --rm --nosuch t; code $V run --rm --net nosuch t; code $V run --rm t /etc/passwd; code $V run -d --name e1 t /etc/passwd; code $V run --rm t nosuch; code $V run -d --name e2 t /no/such | tr '\n' ' ')" $'125\n125\n126\n126\n127\n127 '
$V rm e1 e2 >/dev/null; $V run -d --name e3 t sleep 60 >/dev/null; is "the same for exec" "$(code $V exec e3 nosuch; code $V exec e3 /etc/passwd)" $'127\n126'
$V create --name e4 t >/dev/null; is "one bad name does not stop the others" "$($V rm -f e3 nosuch e4 2>&1; echo $?; $V ps -aq)" $'e3\nbctl: no such container: nosuch\ne4\n1'
has "a mistyped option" "$($V run --nmae x t 2>&1)" "unknown option: --nmae (did you mean --name?)"; has "a mistyped command" "$($V stpo x 2>&1)" "did you mean stop?"
is "--rm=true is --rm" "$($V run --rm=true t echo hi 2>&1; $V ps -aq)" hi; has "--rm=no" "$($V run --rm=no t echo hi 2>&1)" "--rm takes no value: --rm=no"
has "a bad time to stop" "$($V stop -t soon x 2>&1)" "-t needs a number of seconds, not soon"; has "a bad port" "$($V run --rm -p 80:99999 t 2>&1)" "ports go from 1 to 65535"

# Tables and colours
L=a-name-much-longer-than-the-column/for-it:latest; $V tag t $L; $V create --name long $L >/dev/null; $V create --name short t >/dev/null
is "columns stay in line" "$($V ps -a | awk 'NR==1{at=index($0,"STATUS")} NR>1{print substr($0,at,7)}' | sort | uniq -c | tr -s ' ')" " 2 Created"
onscreen() { script -qec "$1" /dev/null </dev/null | grep -c $'\x1b\\['; }
is "colours only on a terminal, and not with NO_COLOR" "$($V ps -a | grep -c $'\x1b'; $V help | grep -c $'\x1b'; NO_COLOR=1 onscreen "$V ps -a"; TERM=xterm onscreen "$V ps -a")" $'0\n0\n0\n1'
$V rm long short >/dev/null; $V rmi $L >/dev/null
$V tag t spare; $V create --name user t true >/dev/null; is "one of two names goes though a container uses the image" "$($V rmi spare 2>&1; $V rmi t 2>&1 | grep -c 'uses image'; $V images | grep -c '^spare')" $'Untagged: spare:latest\n1\n0'; $V rm user >/dev/null
# Logs go on in a new file when one is full, and the oldest goes. Readers notice nothing of it.
logs_of() { ls $BLOODY_ROOT/containers/$($V inspect $1 | grep -oE '"Id": "[0-9a-f]{64}' | cut -c8-) | grep -c '^log.json'; }
count() { echo "i=0; while [ \$i -lt $1 ]; do i=\$((i+1)); echo line \$i; $2 done"; }
$V run --name lg --log-opt max-size=2k --log-opt max-file=3 t sh -c "$(count 500)" >/dev/null; A=$($V logs lg)
is "a log stays as small as it was told" "$(logs_of lg) $(echo "$A" | tail -1) $([ $(echo "$A" | wc -l) -lt 100 ] && echo short)" "3 line 500 short"
is "what is left has no gap" "$(echo "$A" | cut -d' ' -f2 | tr '\n' ' ')" "$(seq $((501 - $(echo "$A" | wc -l))) 500 | tr '\n' ' ')"
is "the last lines, over more files than one" "$($V logs -n 40 lg | cut -d' ' -f2 | tr '\n' ' ')/$($V logs -n 0 lg | wc -l)/$($V logs -n 9999 lg | wc -l)" "$(seq 461 500 | tr '\n' ' ')/0/$(echo "$A" | wc -l)"
$V start lg >/dev/null; until_ok eval '[ "$($V inspect lg | grep -c "\"Status\": \"exited\"")" = 1 ]'; is "it goes on after a restart" "$(logs_of lg) $($V logs -n 1 lg)" "3 line 500"; $V rm lg >/dev/null
$V run -d --name lf --log-opt max-size=3k --log-opt max-file=40 t sh -c "sleep 0.5; $(count 600 'case $i in *0) sleep 0.02;; esac;')" >/dev/null; timeout 20 $V logs -f lf >$W/lf & LF=$!; api -N "http://x/containers/lf/logs?follow=1&stdout=1" >$W/lf2; wait $LF
is "reading along misses nothing and repeats nothing" "$(cut -d' ' -f2 $W/lf | tr '\n' ' ')" "$(seq 600 | tr '\n' ' ')"; is "over the API too" "$(grep -aoE 'line [0-9]+' $W/lf2 | cut -d' ' -f2 | tr '\n' ' ')" "$(seq 600 | tr '\n' ' ')"; is "and there were many files" "$([ $(logs_of lf) -gt 5 ] && echo yes)" yes; $V rm lf >/dev/null
$V run --name l1 --log-opt max-size=2k --log-opt max-file=1 t sh -c "$(count 100)" >/dev/null; is "one file alone" "$(logs_of l1) $($V logs -n 1 l1)" "1 line 100"; $V rm l1 >/dev/null
$V create --name ld t true >/dev/null; has "5 files of 20 MB if nobody says" "$($V inspect ld | tr -d ' \n')" '"LogConfig":{"Type":"json-file","Config":{"max-size":"20971520","max-file":"5"}}'; $V rm ld >/dev/null
has "an option that is not there" "$($V run --log-opt tag=x t true 2>&1)" "not supported"
I=$(api -X POST -H 'Content-Type: application/json' -d '{"Image":"t","HostConfig":{"LogConfig":{"Type":"","Config":{"max-size":"1m","max-file":"2"}}}}' http://x/containers/create | grep -oE '[0-9a-f]{64}'); has "limits over the API" "$($V inspect $I | tr -d ' \n')" '"max-size":"1048576","max-file":"2"'; $V rm $I >/dev/null
# A container that ends by itself at the very moment it is stopped has stopped, and that is no error.
# Its shim is held still in that moment, after the program has gone and before it has written so.
HELD=; for i in $(seq 20); do I=$($V run -d --name quick t sleep 0.3); P=$($V inspect quick | grep -oE '"Pid": [0-9]+' | grep -oE '[0-9]+'); SH=$(awk '/^PPid/ {print $2}' /proc/$P/status); while [ -d /proc/$P ]; do :; done; kill -STOP $SH
  if grep -q '"running"' $BLOODY_ROOT/containers/$I/state.json; then HELD=yes; break; fi; kill -CONT $SH; $V rm -f quick >/dev/null; done
$V stop quick >$W/quick 2>&1 & Q=$!; sleep 0.3; kill -CONT $SH; wait $Q; is "stopping what has just ended" "$HELD $? $(cat $W/quick)" "yes 0 quick"; $V rm -f quick >/dev/null
# Stopping the engine: the containers end, and those that start by themselves are back with it.
E=$W/e.sock; $V daemon -H $E 2>/dev/null & P=$!; until_ok curl -sf --unix-socket $E http://x/_ping
$V run -d --stop-signal KILL --name plain t sleep 99 >/dev/null; $V run -d --stop-signal KILL --name again --restart unless-stopped t sleep 99 >/dev/null; $V run -d --stop-signal KILL --name byhand --restart unless-stopped t sleep 99 >/dev/null; $V stop -t 0 byhand >/dev/null
curl -sN --unix-socket $E http://x/events >$W/evs & C=$!; until_ok pgrep -f "x/events"
is "only POST stops the engine" "$(curl -s -o /dev/null -w '%{http_code}' --unix-socket $E http://x/bloody/stop)" 405
is "the engine stops when asked" "$($V daemon stop -H $E 2>&1; echo $?; ls $E 2>&1 | grep -c 'No such'; $V ps -q | wc -l)" $'0\n1\n0'
until_ok eval '! kill -0 $P'; until_ok eval '! kill -0 $C'; is "nothing of it is left" "$(kill -0 $P 2>/dev/null || echo gone; kill -0 $C 2>/dev/null || echo gone; pgrep -fc "daemon -H $E")" $'gone\ngone\n0'
has "and then there is none to stop" "$($V daemon stop -H $E 2>&1)" "no engine answers"
$V daemon -H $E 2>/dev/null & P=$!; until_ok curl -sf --unix-socket $E http://x/_ping; until_ok eval '$V ps | grep -q again'; sleep 0.5
is "what starts by itself is back, the rest is not" "$($V ps | awk 'NR>1{print $NF}')" again
$V run -d --name slow --stop-timeout 1 t sh -c "trap : TERM; echo up; while :; do sleep 0.1; done" >/dev/null; until_ok eval "$V logs slow | grep -q up"; T=$(date +%s); $V daemon stop -H $E
is "the engine gives each container its own time to stop" "$([ $(($(date +%s) - T)) -lt 6 ] && echo soon)" soon; $V rm slow >/dev/null
script -qec "$V daemon -H $E" /dev/null </dev/null >/dev/null 2>&1 & until_ok curl -sf --unix-socket $E http://x/_ping; until_ok eval '$V ps | grep -q again'
is "an engine on a terminal answers before it ends" "$($V daemon stop -H $E 2>&1; echo $?)" 0
$V rm plain again byhand >/dev/null
echo "$ok passed, $bad failed"; [ $bad -eq 0 ]
