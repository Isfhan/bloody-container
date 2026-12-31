#!/bin/bash
# Tests of login, push, private pulls and the newer parts of build, against a registry of our own on
# this machine. Needs root, curl, python3 and a static busybox. Usage: tests/registry.sh ./bctl [BUSYBOX]
V=$(realpath -e "${1:?which bctl binary?}") || exit 1; BB=$(realpath "${2:-/bin/busybox}"); HERE=$(dirname "$(realpath "$0")")
W=$(mktemp -d); export BLOODY_ROOT=$W/root; ok=0; bad=0; P=18190; R=127.0.0.1:$P; PASS='s3cret:p&ss w0rd%'
finish() { for c in $($V ps -a | tail -n +2 | awk '{print $1}'); do $V rm -f $c >/dev/null; done; for p in $D $G; do kill $p 2>/dev/null; done; rm -rf "$W"; }
trap finish EXIT
is() { if [ "$2" == "$3" ]; then ok=$((ok+1)); else bad=$((bad+1)); echo "FAIL $1"; echo "  want: $3"; echo "  got:  $2"; fi; }
has() { if [[ "$2" == *"$3"* ]]; then ok=$((ok+1)); else bad=$((bad+1)); echo "FAIL $1"; echo "  want: ...$3..."; echo "  got:  $2"; fi; }
run() { $V run --rm --net none "$@" 2>&1; }
until_ok() { for _ in $(seq 200); do "$@" >/dev/null 2>&1 && return; sleep 0.1; done; }
# What the registry has seen since the last time.
seen() { cat "$W/reg/seen" 2>/dev/null; : > "$W/reg/seen"; }
login() { printf '%s\n' "${2-$PASS}" | $V login -u ann --password-stdin "$1" 2>&1; }

mkdir "$W/base" "$W/reg"; cp "$BB" "$W/base/busybox"; cat > "$W/base/Dockerfile" <<'D'
FROM scratch
COPY busybox /bin/busybox
RUN ["/bin/busybox", "--install", "-s", "/bin"]
RUN mkdir -p /etc /tmp /root && echo root:x:0:0:root:/root:/bin/sh > /etc/passwd && echo app:x:1000:1000::/home:/bin/sh >> /etc/passwd && echo app:x:1000: > /etc/group
CMD ["sh"]
D
$V build -t t "$W/base" >/dev/null 2>&1; is "build from scratch" $? 0
mkdir -p "$W/l/bin"; cp "$BB" "$W/l/bin/busybox"; tar -C "$W/l" -cf "$W/reg/layer.tar" bin
python3 "$HERE/registry.py" "$W/reg" $P & G=$!; until_ok curl -s --noproxy '*' http://$R/v2/; until_ok curl -s --noproxy '*' http://127.0.0.1:$((P+2))/; seen >/dev/null

# Login
has "a wrong password is refused" "$(login $R wrong)" "does not accept this name and password"
is "and is not kept" "$(ls "$BLOODY_ROOT/auth.json" 2>&1 | grep -c 'No such')" 1
O=$(login $R); has "login" "$O" "Logged in to $R"
is "the password is not printed" "$(echo "$O" | grep -c s3cret)" 0
is "the login is root's alone" "$(stat -c '%a %U' "$BLOODY_ROOT/auth.json")" "600 root"
O=$($V login -p "$PASS" -u ann $R 2>&1); has "no password on the command line" "$O" "can be seen by others"; is "nor repeated" "$(echo "$O" | grep -c s3cret)" 0
has "a login where there is no terminal" "$($V login -u ann $R 2>&1 </dev/null)" "--password-stdin"
has "clear text is for this machine only" "$(login localhost.example.invalid:80)" "cannot reach"

# Asked for at a terminal, the password is not shown there
O=$(python3 - "$V" $R "$PASS" <<'Y'
import os, pty, sys, time
v, host, secret = sys.argv[1:]
pid, fd = pty.fork()
if pid == 0: os.execv(v, [v, "login", host])
out = b""
def until(what):
    global out
    while what not in out: out += os.read(fd, 4096)
until(b"User name"); os.write(fd, b"ann\n"); until(b"token: "); time.sleep(0.3)
print("argv has it" if secret.encode() in open(f"/proc/{pid}/cmdline", "rb").read() else "argv is clean")
os.write(fd, secret.encode() + b"\n")
try:
    while True:
        b = os.read(fd, 4096)
        if not b: break
        out += b
except OSError: pass
print(out.decode())
Y
); has "login at a terminal" "$O" "Logged in to $R"; is "shows no password" "$(echo "$O" | grep -c s3cret)" 0; has "nor does ps" "$O" "argv is clean"

# Push, with a layer that takes several requests
mkdir "$W/big"; cat > "$W/big/Dockerfile" <<'D'
FROM t
RUN dd if=/dev/urandom of=/big bs=1M count=40 2>/dev/null && sha256sum /big > /sum
CMD ["sh", "-c", "sha256sum -c /sum"]
D
$V build -t $R/team/app:1 "$W/big" >/dev/null 2>&1; is "build something big" $? 0; seen >/dev/null
O=$($V push $R/team/app:1 2>&1); has "push" "$O" "sha256:"; S=$(seen)
is "the manifest goes last" "$(echo "$S" | tail -1 | cut -d' ' -f2,3)" "PUT /v2/team/app/manifests/1"
is "a big layer goes in pieces" "$(echo "$S" | grep -c PATCH)" 3
ID=$($V images -q | sort)
O=$($V push $R/team/app:1 2>&1); is "the second push sends no layer" "$(seen | grep -cE 'POST|PATCH')" 0; has "and says so" "$O" "layer already exists"
$V tag t $R/team/app:2; $V push $R/team/app:2 >/dev/null 2>&1; is "shared layers go once" "$(seen | grep -c POST)" 1
has "push of what is not here" "$($V push $R/team/none:1 2>&1)" "no such image"

# Private pulls
$V rmi $R/team/app:1 >/dev/null; $V pull $R/team/app:1 >/dev/null 2>&1; is "a private pull" "$(run $R/team/app:1)" "/big: OK"
is "the image is the same after the journey" "$($V images -q | sort)" "$ID"
$V rmi $R/team/app:1 >/dev/null; seen >/dev/null
has "logout" "$($V logout $R)" "Logged out of $R"; is "nothing is left of it" "$(cat "$BLOODY_ROOT/auth.json")" "{}"
has "no pull without the login" "$($V pull $R/team/app:1 2>&1)" "bctl login"
has "no push without the login" "$($V push $R/team/app:2 2>&1)" "bctl login"
has "a zstd layer, without a login" "$($V pull $R/pub/zst:1 >/dev/null 2>&1; run $R/pub/zst:1)" "from zstd"
case $(uname -m) in x86_64) A=amd64; MINE="for linux amd64";; aarch64) A=arm64; MINE="for linux arm64 v8";; esac
is "the image for this CPU is taken" "$($V pull $R/pub/many:1 >/dev/null 2>&1; run $R/pub/many:1)" "$MINE"
has "no image for this CPU" "$($V pull $R/pub/alien:1 2>&1)" "has no linux/$A image"
mkdir "$W/cpu"; printf 'FROM t\nARG TARGETARCH\nARG TARGETPLATFORM\nARG BUILDOS\nRUN echo $TARGETARCH $TARGETPLATFORM $BUILDOS > /cpu\n' > "$W/cpu/Dockerfile"
$V build -t cpu "$W/cpu" >/dev/null 2>&1; is "a build knows its CPU" "$(run cpu cat /cpu)" "$A linux/$A linux"
is "a build can be told another" "$($V build -t cpu2 --build-arg TARGETARCH=other "$W/cpu" >/dev/null 2>&1; run cpu2 cat /cpu)" "other linux/$A linux"
is "a built image names its CPU" "$($V inspect cpu 2>/dev/null | grep -o '"Architecture": "[a-z0-9]*"')" "\"Architecture\": \"$A\""
is "info names the CPU" "$($V info | grep -o '"Architecture": "[a-z0-9_]*"')" "\"Architecture\": \"$(uname -m)\""

# Where the login must not go
login $R >/dev/null; for r in redir wicked liar away; do $V tag t $R/$r/x:1; $V push $R/$r/x:1 >/dev/null 2>&1; done
cat > "$W/one" <<'D'
FROM scratch
COPY f /f
D
is "nothing goes where the password would leave" "$(seen | grep -c 'PUT /v2/away')" 0
has "a password for another machine" "$($V push $R/away/x:1 2>&1)" "not its own"
mkdir "$W/c1"; mv "$W/one" "$W/c1/Dockerfile"
for r in redir wicked liar; do date +%N$r > "$W/c1/f"; $V build -t $R/$r/y:1 "$W/c1" >/dev/null 2>&1; $V push $R/$r/y:1 >/dev/null 2>&1; $V rmi $R/$r/y:1 >/dev/null; done; seen >/dev/null
$V pull $R/redir/y:1 >/dev/null 2>&1; is "a pull with its blobs elsewhere" $? 0
S=$(seen); is "elsewhere has seen the pull" "$(echo "$S" | grep -c '^2 GET')" 2; is "but no login" "$(echo "$S" | grep '^2' | grep -vc 'none$')" 0
O=$($V pull $R/wicked/y:1 2>&1); has "a login asked for elsewhere" "$O" "HTTP 401"; is "is not given" "$(seen | grep '^2' | grep -vc 'none$')" 0
has "wrong bytes are refused" "$($V pull $R/liar/y:1 2>&1)" "wrong bytes"

head -c 300000 /dev/urandom > "$W/c1/f"; $V build -t $R/flaky/y:1 "$W/c1" >/dev/null 2>&1; $V push $R/flaky/y:1 >/dev/null 2>&1; $V rmi $R/flaky/y:1 >/dev/null
$V pull $R/flaky/y:1 >/dev/null 2>&1; is "a download that is cut off is tried again" $? 0
$V rmi $R/flaky/y:1 >/dev/null; for i in 1 2 3; do $V pull $R/flaky/y:1 >/dev/null 2>"$W/e$i"; echo $? > "$W/r$i" & done; for _ in 1 2 3; do $V system prune -f >/dev/null 2>&1; done; wait $(jobs -p | grep -vx "$G"); $V save -o "$W/y.tar" $R/flaky/y:1 >/dev/null
is "three pulls and a clean-up at once" "$(cat "$W"/r[1-3] | tr '\n' ' ')$(tar -tf "$W/y.tar" | wc -l)" "0 0 0 3"

$V tag $R/flaky/y:1 $R/broken/y:1; $V push $R/broken/y:1 >/dev/null 2>&1; $V rmi $R/flaky/y:1 $R/broken/y:1 >/dev/null; $V rmi $R/broken/y:1 >/dev/null 2>&1; $V system prune -f >/dev/null 2>&1; seen >/dev/null
has "one that is always cut off" "$($V pull $R/broken/y:1 2>&1 | tail -1)" "(tried 4 times)"; is "is not tried for ever" "$(seen | grep -c 'GET /v2/broken/y/blobs/' )" 5
$V pull $R/liar/y:1 >/dev/null 2>&1; is "wrong bytes and refusals are not tried again" "$(seen | grep -c 'GET /v2/liar/y/blobs/') $($V pull $R/pub/nosuch:1 >/dev/null 2>&1; seen | grep -c 'nosuch/manifests')" "1 1"

# A registry that takes the password itself
Q=127.0.0.1:$((P+1)); $V tag t $Q/team/b:1; has "one registry's login is not for another" "$($V push $Q/team/b:1 2>&1)" "use bctl login"
has "basic login" "$(login $Q)" "Logged in"; $V push $Q/team/b:1 >/dev/null 2>&1; is "basic push" $? 0

# The API
$V daemon -H "$W/s" 2>"$W/engine" & D=$!; until_ok curl -sf --unix-socket "$W/s" http://x/_ping
api() { curl -s --noproxy '*' --unix-socket "$W/s" "$@"; }
$V logout $R >/dev/null; $V logout $Q >/dev/null; seen >/dev/null
auth() { python3 -c 'import base64,json,sys; print(base64.urlsafe_b64encode(json.dumps({"username":"ann","password":sys.argv[2],"serveraddress":sys.argv[1]}).encode()).decode())' "$1" "${2-$PASS}"; }
body() { python3 -c 'import json,sys; print(json.dumps({"username":"ann","password":sys.argv[2],"serveraddress":sys.argv[1]}))' "$1" "${2-$PASS}"; }
has "POST /auth" "$(body $R | api -d @- http://x/auth)" "Login Succeeded"
is "POST /auth, wrong" "$(body $R nope | api -o /dev/null -w '%{http_code}' -d @- http://x/auth)" 401
is "it keeps nothing by itself" "$(cat "$BLOODY_ROOT/auth.json")" "{}"
O=$(api -X POST -H "X-Registry-Auth: $(auth $R)" "http://x/images/$R/team/app/push?tag=2"); has "push over the API" "$O" '"aux":{"Tag":"2","Digest":"sha256:'; has "in Docker's words" "$O" '"status":"The push refers to repository ['
has "its layers are there" "$O" '"status":"Layer already exists","id":"'
has "a login for elsewhere is not used" "$(api -X POST -H "X-Registry-Auth: $(auth evil.example)" "http://x/images/$R/team/app/push?tag=2")" "is for evil.example, not for $R"
has "pull over the API" "$(api -X POST -H "X-Registry-Auth: $(auth $R)" "http://x/images/create?fromImage=$R/team/app&tag=1")" "Pull complete"
is "no password in events, logs or files" "$(cat "$W/engine" "$BLOODY_ROOT/events.json" "$BLOODY_ROOT/tags.json" | grep -c -e s3cret -e "$(printf %s "ann:$PASS" | base64)")" 0
is "nor in what stays on disk" "$(grep -rlF s3cret "$BLOODY_ROOT" --exclude-dir=layers | wc -l)" 0

# .dockerignore
mkdir -p "$W/ig/src" "$W/ig/node_modules/m" "$W/ig/docs"; cd "$W/ig"; echo top > secret.env; echo a > src/a.c; echo o > src/a.o; echo m > node_modules/m/x; echo d > docs/d; echo k > docs/keep.md; ln -s secret.env link; ln -s node_modules way
printf '%s\n' '# rules' '*.env' '**/*.o' node_modules 'docs' '!docs/keep.md' Dockerfile .dockerignore '../../etc' > .dockerignore
printf 'FROM t\nCOPY . /all/\n' > Dockerfile; $V build -t ig . >/dev/null 2>&1
is "files left out of the build" "$(run ig sh -c 'cd /all; find . ! -type d | sort | tr "\n" " "')" "./docs/keep.md ./link ./src/a.c ./way "
printf 'FROM t\nCOPY secret.env /\n' > Dockerfile; has "they cannot be named either" "$($V build . 2>&1)" ".dockerignore leaves it out"
printf 'FROM t\nCOPY way/m/x /\n' > Dockerfile; has "nor reached through a link" "$($V build . 2>&1)" ".dockerignore leaves it out"
mkdir -p deep/in; echo s > deep/in/hush; echo p > deep/in/open; ln -s deep to-deep; echo deep/in/hush >> .dockerignore
printf 'FROM t\nCOPY to-deep/in /in/\n' > Dockerfile; $V build -t ig . >/dev/null 2>&1; is "nor further in behind a link" "$(run ig ls /in)" open; rm -r deep to-deep
printf 'FROM t\nRUN --mount=target=/c ls /c /c/docs > /l\n' > Dockerfile; $V build -t ig . >/dev/null 2>&1; is "nor seen through a mount" "$(run ig cat /l | tr '\n' ' ')" "/c: docs link src way  /c/docs: keep.md "
rm .dockerignore; ln -s /etc/shadow .dockerignore; has "rules must be a plain file" "$($V build . 2>&1)" "not a plain file"
cd /

# Heredocs, and the rest of a Dockerfile
mkdir "$W/hd"; cat > "$W/hd/Dockerfile" <<'D'
FROM t AS base
ARG WHO=world
RUN <<EOF
echo "hello $WHO" > /a
# a comment of the script
echo two >> /a
EOF
RUN cat <<ONE > /b && echo done >> /b
line of $WHO
ONE
RUN <<'EOF'
#!/bin/awk -f
BEGIN { print "from awk" > "/c" }
EOF
COPY <<x <<"y" /files/
x says $WHO
x
y says $WHO
y
COPY --chmod=700 <<-S /script
	tabbed
	S
VOLUME /data /more
VOLUME ["/x"]
HEALTHCHECK --interval=5s --retries=3 CMD test -f /a
FROM base AS last
RUN echo never > /never
D
$V build -t hd --target base --label made=here "$W/hd" > "$W/out" 2>&1; is "build with heredocs" $? 0
is "a script" "$(run hd cat /a /b /c | tr '\n' ' ')" "hello world two line of world done from awk "
is "files from the Dockerfile" "$(run hd cat /files/x /files/y /script | tr '\n' ' ')" 'x says world y says $WHO tabbed '
is "their mode" "$(run hd stat -c %a /files/x /script | tr '\n' ' ')" "644 700 "
is "nothing of the script stays" "$(run hd ls -A /dev | grep -c heredoc)" 0
is "--target stops there" "$(run hd ls /never | grep -c 'No such')" 1
I=$($V inspect hd); has "volumes in the image" "$I" '"/data": {}'; has "health check in the image" "$I" '"CMD-SHELL"'; has "its times" "$I" '"Interval": 5000000000'; has "labels from the command" "$I" '"made": "here"'
has "an open heredoc" "$(printf 'FROM t\nRUN <<EOF\necho\n' > "$W/hd/Dockerfile"; $V build "$W/hd" 2>&1)" "never closed"
has "ADD of a URL" "$(printf 'FROM t\nADD https://x.invalid/a /\n' > "$W/hd/Dockerfile"; $V build "$W/hd" 2>&1)" "ADD of a URL is not supported"
has "an unknown RUN flag" "$(printf 'FROM t\nRUN --security=insecure true\n' > "$W/hd/Dockerfile"; $V build "$W/hd" 2>&1)" "not supported"
mkdir "$W/tar"; echo in > "$W/tar/f"; tar -C "$W" -czf "$W/hd/a.tgz" tar; printf 'FROM t\nADD a.tgz /u/\nCOPY a.tgz /v/\n' > "$W/hd/Dockerfile"; $V build -t ad "$W/hd" >/dev/null 2>&1
is "ADD unpacks, COPY does not" "$(run ad sh -c 'cat /u/tar/f; ls /v' | tr '\n' ' ')" "in a.tgz "

# Mounts of a RUN
mkdir "$W/mt"; echo one > "$W/mt/in"; cat > "$W/mt/Dockerfile" <<'D'
FROM t AS a
RUN mkdir /o && echo stage > /o/f && ln -s /etc/shadow /o/out
FROM t
ARG N
RUN --mount=type=cache,target=/cache,sharing=locked echo $N >> /cache/n && cat /cache/n > /n
RUN --mount=type=bind,source=in,target=/m/in cat /m/in > /i; echo x > /m/in || echo refused >> /i
RUN --mount=type=bind,from=a,source=/o,target=/s,rw cat /s/f > /s2 && echo changed > /s/f
D
$V build -t mt --build-arg N=1 "$W/mt" >/dev/null 2>&1; $V build -t mt --build-arg N=2 "$W/mt" >/dev/null 2>&1
is "a cache lives from build to build" "$(run mt cat /n | tr '\n' ' ')" "1 2 "
is "but not in the image" "$(run mt ls -A /cache /m | grep -cE '^n$')" 0
is "files of the build are read-only" "$(run mt cat /i | tr '\n' ' ' | grep -c 'one refused')" 1
is "files of a stage" "$(run mt cat /s2)" stage; is "the folder here is as it was" "$(cat "$W/mt/in")" one
echo two > "$W/mt/in"; $V build -t mt --build-arg N=2 "$W/mt" >/dev/null 2>&1; is "a changed file runs the step again" "$(run mt head -1 /i)" two
printf 'FROM t\nRUN --mount=type=bind,source=../reg,target=/m cat /m/seen\n' > "$W/mt/Dockerfile"; has "a mount from outside" "$($V build "$W/mt" 2>&1)" "is not"
ln -s /etc "$W/mt/etc"; printf 'FROM t\nRUN --mount=type=bind,source=etc/passwd,target=/m cat /m\n' > "$W/mt/Dockerfile"; has "a mount through a link" "$($V build "$W/mt" 2>&1)" "leads out of the build context"
printf 'FROM t\nRUN --mount=type=bind,source=etc,target=/m ls /m\n' > "$W/mt/Dockerfile"; has "a mount of a link" "$($V build "$W/mt" 2>&1)" "is a symbolic link"
printf 'FROM t\nRUN --mount=type=secret,id=x cat /run/secrets/x\n' > "$W/mt/Dockerfile"; has "secrets are not there yet" "$($V build "$W/mt" 2>&1)" "secret mounts are not supported"

# Building over the API
mkdir "$W/ap"; printf 'FROM t\nARG A\nRUN echo "$A" | tee /a; echo loud >&2\n' > "$W/ap/Dockerfile"
O=$(tar -C "$W/ap" -cz . | api -X POST -H 'Content-Type: application/x-tar' --data-binary @- "http://x/build?t=ap:1&t=ap:2&buildargs=%7B%22A%22%3A%22b%20c%22%7D")
has "build over the API" "$O" '"aux":{"ID":"sha256:'; has "what it prints" "$O" 'loud'; has "both names" "$O" 'tagged ap:2'; is "its argument" "$(run ap:1 cat /a)" "b c"
printf 'FROM t\nRUN exit 3\n' > "$W/ap/Dockerfile"; has "a build that fails" "$(tar -C "$W/ap" -c . | api -X POST --data-binary @- http://x/build)" '"error":"Dockerfile line 2: the command failed with exit code 3"'
rm "$W/ap/Dockerfile"; ln -s /etc/passwd "$W/ap/Dockerfile"; O=$(tar -C "$W/ap" -c . | api -X POST --data-binary @- http://x/build); has "a Dockerfile that is a link out" "$O" "is not a plain file in the build context"; is "shows nothing of it" "$(echo "$O" | grep -c root)" 0
printf 'FROM t\nRUN sleep 60\n' > "$W/df"; mkdir "$W/sl"; cp "$W/df" "$W/sl/Dockerfile"; tar -C "$W/sl" -c . > "$W/sl.tar"
api -m 3 -X POST --data-binary @"$W/sl.tar" http://x/build >/dev/null; until_ok eval '[ "$(ls "$BLOODY_ROOT/containers" | wc -l)" = 0 ]'; is "a build ends when its client goes" "$(ls "$BLOODY_ROOT/containers" | wc -l)" 0
is "forget what builds kept" "$(api -X POST http://x/build/prune | grep -c SpaceReclaimed) $(ls -d "$BLOODY_ROOT"/build* 2>/dev/null | wc -l)" "1 0"
is "nothing is left in the store's workroom" "$(ls "$BLOODY_ROOT/tmp" | wc -l)" 0
echo "$ok passed, $bad failed"; [ $bad -eq 0 ]
