#!/bin/sh
# Fills a test engine with what an app has trouble with: hundreds of containers, long and odd names, a long log.
# Usage: BLOODY_ROOT=... sh crowd.sh /path/to/bctl [how many], then BLOODY_ROOT=... bctl daemon -H /run/some-other.sock
# It refuses to run without a store of its own, so that yours stays as it is.
set -eu
B=$1
N=${2:-300}
[ -n "${BLOODY_ROOT:-}" ] || { echo "set BLOODY_ROOT to a folder made for this" >&2; exit 1; }
L=$(printf 'a-very-long-name-%.0s' 1 2 3 4 5 6 7)end
"$B" run -d --name "$L" -p 8101:80 -p 8102:81 -p 8103:82 -p 8104:83/udp alpine sleep 100000
"$B" run -d --name odd-log -e "LONG=$L$L$L" -e 'QUOTE="a b" $HOME' alpine sh -c 'printf "\033[31mred\033[0m tab\there \342\200\256right to left\n"; printf "zero\000byte \377\376 \360\237\220\263 \344\270\255\346\226\207\n"; printf "10%%\r50%%\r100%%\n"; seq 1 400 | tr "\n" " "; echo; echo "to stderr" >&2; sleep 100000'
"$B" run -d --name long-log alpine sh -c 'seq 1 100000 | sed "s/^/line number /"; sleep 100000'
"$B" run -d --name flood alpine sh -c 'while true; do seq 1 200; sleep 0.1; done'
i=0
while [ $i -lt "$N" ]; do i=$((i + 1)); "$B" run -d --name "many-$i" alpine true >/dev/null; done
"$B" ps -a | wc -l
