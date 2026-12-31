#!/bin/bash
# Tests of images: archives made to do harm or cut short, two things at once, a full disk, and
# Dockerfiles read as Docker reads them. Needs root, python3 and a static busybox.
# Usage: tests/images.sh ./bctl [BUSYBOX]
V=$(realpath -e "${1:?which bctl binary?}") || exit 1; BB=$(realpath "${2:-/bin/busybox}"); HERE=$(dirname "$(realpath "$0")")
W=$(mktemp -d); export BLOODY_ROOT=$W/root; ok=0; bad=0
finish() { for c in $($V ps -a | tail -n +2 | awk '{print $1}'); do $V rm -f $c >/dev/null; done; umount "$W/small" 2>/dev/null; rm -rf "$W"; }
trap finish EXIT
is() { if [ "$2" == "$3" ]; then ok=$((ok+1)); else bad=$((bad+1)); echo "FAIL $1"; echo "  want: $3"; echo "  got:  $2"; fi; }
has() { if [[ "$2" == *"$3"* ]]; then ok=$((ok+1)); else bad=$((bad+1)); echo "FAIL $1"; echo "  want: ...$3..."; echo "  got:  $2"; fi; }
run() { $V run --rm --net none "$@" 2>&1; }
until_ok() { for _ in $(seq 100); do "$@" >/dev/null 2>&1 && return; sleep 0.05; done; }
# Builds the Dockerfile on stdin with the folder $W/ctx as image $1.
C=$W/ctx; mkdir "$C"; mk() { cat > "$W/df"; again "$@"; }
again() { local n=$1; $V build -t "$n" -f "$W/df" "$C" > "$W/out" 2>&1 || { tail -3 "$W/out"; return 1; }; }

mkdir "$W/base"; cp "$BB" "$W/base/busybox"; cat > "$W/base/Dockerfile" <<'D'
FROM scratch
COPY busybox /bin/busybox
RUN ["/bin/busybox", "--install", "-s", "/bin"]
RUN mkdir -p /etc /tmp /root && echo root:x:0:0:root:/root:/bin/sh > /etc/passwd && echo app:x:1000:1000::/home:/bin/sh >> /etc/passwd && echo app:x:1000: > /etc/group
CMD ["sh"]
D
$V build -t t "$W/base" >/dev/null 2>&1; is "build from scratch" $? 0

# Variables and quotes
mk v <<'D'
ARG ONE=1
ARG TWO=$ONE-2 THREE=3
FROM t
ARG ONE=own
ARG THREE
ARG TWO
ARG A=a B="b $A" C
ENV E1='$A' E2=\$A E3="$A \$A \n" E4=$A'q'
ENV OLD some   spaced  value
ENV F1=${A:+yes} F2=${NO:+yes} F3=${NO-x} F4=${C-x} F5=${NO:-${A}} F6=${NO:-$A} F7=${A+yes}
LABEL "a b"="c  d" one='$A'
RUN echo "$ONE|$TWO|$THREE|$B|$C" > /args
D
is "arguments" "$(run v cat /args)" "own|1-2|3|b a|"
is "quotes around variables" "$(run v sh -c 'echo "$E1|$E2|$E3|$E4"')" '$A|$A|a $A \n|aq'
is "the old form of ENV" "$(run v sh -c 'echo "$OLD"')" "some   spaced  value"
is "a value or another" "$(run v sh -c 'echo "$F1|$F2|$F3|$F4|$F5|$F6|$F7"')" "yes||x|x|a|a|yes"
O=$($V inspect v); has "a label with spaces" "$O" '"a b": "c  d"'; has "a label in single quotes" "$O" '"one": "$A"'

# How the lines are read
printf '# escape=`\nFROM\tt\nRUN\techo a `\n  b > /x\nENV P=c:\\d\n' | mk e; is "another escape character" "$(run e sh -c 'cat /x; echo $P' | tr '\n' ' ')" 'a b c:\d '
printf 'FROM t\nRUN echo "x\\\n    y" > /x \\  \n && echo z >> /x\n' | mk e; is "spaces that begin a continued line" "$(run e cat /x | tr '\n' ' ')" "x    y z "
mk e <<'D'
FROM t
WORKDIR "/a dir"
RUN pwd > /x
SHELL ["/bin/sh", "-ec"]
RUN [ -f /x ] && echo $- | grep -o e >> /x
CMD ["one"]
ENTRYPOINT ["echo", "say"]
D
is "a folder in quotes, and SHELL for a line with [" "$(run --entrypoint cat e /x | tr '\n' ' ')" "/a dir e "
is "CMD stays when ENTRYPOINT comes after it" "$(run e)" "say one"
printf 'FROM e\nENTRYPOINT ["echo", "new"]\n' | mk e2; is "but not one of the image below" "$(run e2)" "new"
has "an image for another CPU" "$(printf 'FROM --platform=linux/s390x t\nRUN true\n' | mk e)" "s390x"
printf 'FROM --platform=$BUILDPLATFORM t\nRUN true\n' | mk e; is "but one for this CPU is fine" $? 0

# Stages
mk s <<'D'
FROM t AS Build
RUN mkdir -p /d/sub /o /f && echo 1 > /d/sub/x && echo 1 > /o/old && echo 1 > /f/x && echo 1 > /g
RUN rm -r /d && rm -r /o && mkdir /o && echo 2 > /o/new && rm -r /f && echo file > /f && rm /g && mkdir /g && echo in > /g/in
FROM build AS two
FROM t
COPY --from=BUILD / /all/
RUN --mount=from=build,target=/m ls /m/o > /m2
D
is "what a stage deleted is not copied" "$(run s sh -c 'ls -d /all/d; ls /all/o; cat /all/f /all/g/in /m2' 2>&1 | grep -v 'No such' | tr '\n' ' ')" "new file in new "

# COPY
mkdir -p "$C/p/a" "$C/p/b"; echo A > "$C/p/a/a.json"; echo B > "$C/p/b/b.json"; echo 1 > "$C/1.txt"; echo 2 > "$C/2.txt"
printf 'FROM t\nARG U=1000:1000 M=640\nCOPY p/*/*.json /j/\nCOPY --chown=$U --chmod=$M 1.txt /own\n' | mk c
is "* in the middle of a path" "$(run c ls /j | tr '\n' ' ')" "a.json b.json "; is "a variable for the owner" "$(run c stat -c '%u:%g %a' /own)" "1000:1000 640"
has "several files need a folder" "$(printf 'FROM t\nCOPY *.txt /dst\n' | mk c)" "must be a folder"
printf 'FROM t\nCOPY <<X /x\nhi\nX\nRUN date +%%N > /y\n' | mk c; A=$(run c cat /y); sleep 1.1; again c; is "a step after a heredoc is kept" "$(run c cat /y)" "$A"
echo one > "$C/same"; touch -d @1000000000 "$C/same"; printf 'FROM t\nCOPY same /s\nRUN cat /s > /s2\n' | mk c; echo two > "$C/same"; touch -d @1000000000 "$C/same"; again c; is "a changed file with the old time and size" "$(run c cat /s2)" two
chmod 700 "$C/same"; printf 'FROM t\nCOPY same /s\nRUN stat -c %%a /s > /s2\n' | mk c; is "a changed mode" "$(run c cat /s2)" 700
mkdir "$C/odd"; echo q > "$C/odd/a b"; echo q > "$C/odd/\$x"; echo q > "$C/odd/-n"; echo q > "$C/odd/é"; printf 'FROM t\nCOPY odd /odd\nCOPY ["odd/a b", "/two words/"]\n' | mk c; is "names with odd characters" "$(run c sh -c 'ls /odd | wc -l; cat "/two words/a b"' | tr '\n' ' ')" "4 q "
printf 'FROM t\nRUN touch "/$(printf "x\\\\377y")" && echo fine > /z\n' | mk c; is "a name that is not UTF-8" "$(run c cat /z)" fine

# Names of images
ID=$($V images -q | head -1)
$V tag t docker.io/library/named:1; is "docker.io/library/ goes without saying" "$(run named:1 echo yes)" yes
is "and is not shown" "$($V images | grep -c '^docker.io')" 0
$V tag t "${ID:0:1}"; $V save -o "$W/s.tar" "${ID:0:1}" >/dev/null; is "a name that looks like an ID is saved" "$(tar -xOf "$W/s.tar" manifest.json | grep -c "\"${ID:0:1}:latest\"")" 1
echo mine > "$W/keep"; $V save -o "$W/keep" nosuch >/dev/null 2>&1; is "a save that fails leaves the old file" "$(cat "$W/keep")" mine
has "a tag with a question mark" "$($V tag t 'a:b?c' 2>&1)" "bad image name"

# Archives
python3 -I - "$W" "$BB" <<'P'
import sys, tarfile, io, json, hashlib, gzip
w, bb = sys.argv[1], open(sys.argv[2], "rb").read()
def info(n, **k):
    i = tarfile.TarInfo(n); i.mode = 0o755
    for a, b in k.items(): setattr(i, a, b)
    return i
def tar(items, fmt=tarfile.PAX_FORMAT):
    b = io.BytesIO(); t = tarfile.open(fileobj=b, mode="w", format=fmt)
    for i, d in items: i.size = len(d or b""); t.addfile(i, io.BytesIO(d or b""))
    t.close(); return b.getvalue()
def image(out, name, layers, links={}):
    cfg = json.dumps({"architecture": __import__("platform").machine().replace("x86_64", "amd64").replace("aarch64", "arm64"), "os": "linux", "config": {}, "rootfs": {"type": "layers", "diff_ids": ["sha256:" + hashlib.sha256(l).hexdigest() for l in layers]}}).encode()
    man = json.dumps([{"Config": "c.json", "RepoTags": [name + ":latest"], "Layers": [f"l{i}/layer.tar" for i in range(len(layers))]}]).encode()
    files = {"c.json": cfg, "manifest.json": man}; files.update({f"l{i}/layer.tar": l for i, l in enumerate(layers)})
    t = tarfile.open(out, "w")
    for n, to in links.items():
        files = {k: v for k, v in files.items() if not k.startswith(n)}
        t.addfile(info(n, type=tarfile.SYMTYPE, linkname=to))
    for n, d in files.items(): i = info(n); i.size = len(d); t.addfile(i, io.BytesIO(d))
    t.close(); return files
D = dict(type=tarfile.DIRTYPE)
sh = [(info("bin", **D), None), (info("bin/busybox"), bb)]
image(w + "/dup.tar", "dup", [tar(sh + [(info("d", **D), None), (info("d/in"), b"x"), (info("d"), b"now a file"), (info("e", **D), None), (info("e/in"), b"x"), (info(".wh.e"), b""), (info("f"), b"1"), (info("f"), b"2")])])
cut = tar(sh + [(info("f"), b"whole")]); cut = cut.rstrip(b"\0"); cut += b"\0" * (-len(cut) % 512)
image(w + "/noend.tar", "noend", [cut])
image(w + "/half.tar", "half", [cut[:-700]])
image(w + "/gnu.tar", "gnu", [tar(sh + [(info("x" * 90 + "/" + "y" * 120), b"long")], tarfile.GNU_FORMAT)])
image(w + "/lone.tar", "lone", [tar(sh)], {"manifest.json": "/etc/passwd"})
image(w + "/lcfg.tar", "lcfg", [tar(sh)], {"c.json": w + "/secret.json"})
image(w + "/ldir.tar", "ldir", [tar(sh + [(info("u"), b"ldir")])], {"l0": w + "/outside"})
P
load() { $V load -i "$W/$1.tar" 2>&1; }
load dup >/dev/null; is "one name twice in a layer" "$(run dup /bin/busybox sh -c 'cat /d /f; ls /' 2>&1 | grep -c -e '^now a file2' -e '^e$')" 1
load noend >/dev/null; is "a layer without an end mark" "$(run noend /bin/busybox cat /f)" whole
has "a layer that is cut short" "$(load half)" "bad archive"; load gnu >/dev/null; is "long names" "$(run gnu /bin/busybox sh -c 'cat /x*/y*')" long
cp "$W/base/busybox" "$W/secret.json"; mkdir "$W/outside"; echo secret > "$W/outside/layer.tar"
has "a list of images that is a link" "$(load lone)" "not a plain file"; has "a config that is a link" "$(load lcfg)" "not a plain file"; has "a folder that is a link" "$(load ldir)" "not a plain file"
$V rmi dup noend gnu >/dev/null 2>&1

# What was cut short does not stay, and does not get in the way
mkdir -p "$BLOODY_ROOT/images/$(printf '%064d' 7)" "$BLOODY_ROOT/tmp/4194303-abc"
is "half an image does not stop the rest" "$($V images >/dev/null 2>&1; echo $?) $($V tag t gone; $V rmi gone >/dev/null 2>&1; echo $?) $($V system prune -f >/dev/null 2>&1; echo $?)" "0 0 0"
printf 'FROM t\nRUN sleep 30\n' > "$W/df3"; cp "$W/df3" "$W/df2"; $V build -f "$W/df2" "$C" >/dev/null 2>&1 & B=$!; until_ok eval '$V ps | grep -q build'; kill -9 $B; wait $B 2>/dev/null
printf 'FROM t\nCOPY 1.txt /\n' | mk c; is "folders of what was killed go" "$(ls "$BLOODY_ROOT/tmp" | wc -l)" 0
is "and their containers" "$($V ps -aq | wc -l)" 0
$V build -f "$W/df3" "$C" >/dev/null 2>&1 & B=$!; until_ok eval '$V ps | grep -q build'; S=$SECONDS; kill -TERM $B; wait $B; is "a build that is told to stop does" "$? $((SECONDS-S < 20)) $($V ps -aq | wc -l)" "125 1 0"

# Two at once
printf 'FROM t\nRUN echo a > /first\nRUN sleep 1\nRUN true\nRUN true 1\nRUN true 2\nRUN true 3\nRUN cat /first > /last\n' > "$W/df2"; $V build -t slow -f "$W/df2" "$C" > "$W/slow" 2>&1 & B=$!; until_ok grep -q '^.3/8' "$W/slow"
$V tag t gone; $V rmi gone >/dev/null; while kill -0 $B 2>/dev/null; do $V system prune -f >/dev/null 2>&1; done; wait $B; is "a clean-up during a build" "$? $(run slow cat /last)" "0 a"
for i in 1 2 3 4; do $V rmi -f slow >/dev/null 2>&1; done; $V save -o "$W/t.tar" t v >/dev/null; $V rmi v >/dev/null 2>&1; for i in 1 2 3 4; do $V load -i "$W/t.tar" >/dev/null 2>"$W/e$i" & done; $V system prune -f >/dev/null 2>&1; wait
is "four loads and a clean-up" "$(cat "$W"/e[1-4]; run v cat /args)" "own|1-2|3|b a|"

# A full disk
mkdir "$W/small"; mount -t tmpfs -o size=6m none "$W/small"; dd if=/dev/urandom of="$C/big" bs=1M count=5 2>/dev/null; printf 'FROM scratch\nCOPY big /big\n' > "$W/df2"
O=$(BLOODY_ROOT=$W/small $V build -t big -f "$W/df2" "$C" 2>&1); is "a full disk" "$? $(ls "$W/small/tmp" "$W/small/layers" 2>/dev/null | grep -vc ':$\|^$')" "125 0"; has "is said" "$O" "space"
mount -o remount,size=40m "$W/small"; BLOODY_ROOT=$W/small $V build -t big -f "$W/df2" "$C" >/dev/null 2>&1; is "and with room it works" $? 0
umount "$W/small"; rm "$C/big"

# cp
$V run -d --name box --net none t sh -c 'mkdir -p /real /src/dev /src/etc && ln -s real /way && echo d > /src/dev/f && : > /src/etc/hosts && sleep 60' >/dev/null; until_ok $V exec box ls /src/etc/hosts
echo new > "$W/n"; $V cp "$W/n" box:/way; is "cp into a link to a folder" "$($V exec box cat /way/n) $($V exec box readlink /way)" "new real"
mkdir "$W/dst" "$W/there"; ln -s there "$W/l"; $V cp box:/way/n "$W/l"; is "and out into one" "$(cat "$W/there/n") $(readlink "$W/l")" "new there"
$V cp box:/src/. "$W/dst"; is "cp leaves nothing out" "$(cd "$W/dst"; find . | sort | tr '\n' ' ')" ". ./dev ./dev/f ./etc ./etc/hosts "
has "cp to a folder that is not there" "$($V cp "$W/n" box:/none/ 2>&1)" "no such"
$V exec box sh -c 'rm -r /way; ln -s /../../../../etc /way'; $V cp "$W/n" box:/way/esc; is "a link in the container does not lead out" "$(ls /etc/esc 2>/dev/null; $V exec box cat /etc/esc)" new
$V rm -f box >/dev/null
is "nothing is left in the store's workroom" "$(ls "$BLOODY_ROOT/tmp" | wc -l)" 0
echo "$ok passed, $bad failed"; [ $bad -eq 0 ]
