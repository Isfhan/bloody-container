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
is "unknown filter refused" "$(api -o /dev/null -w '%{http_code}' -X POST 'http://x/containers/prune?filters=%7B%22until%22%3A%5B%221h%22%5D%7D')" 501
has "terminals over the API" "$(python3 "$HERE/terminal.py" "$W/s" 2>&1)" "all well"
echo "$ok passed, $bad failed"; [ $bad -eq 0 ]
