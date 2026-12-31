"""A small registry for tests/registry.sh, on 127.0.0.1 only. Usage: registry.py FOLDER PORT

PORT gives out tokens, PORT+1 takes the password with each request, and PORT+2 is somebody else's
machine, to which the first one sends clients to see what they give away. FOLDER/seen gets a line
for every request: port, method, path and what kind of login came with it.

Repositories: pub/* anybody may pull; all others need ann's login, and so does every push.
redir/* has its blobs elsewhere, wicked/* has them where a login is asked for, away/* wants the
password sent to another machine, liar/* serves other bytes than it says, flaky/* cuts the first download
of each blob off half way, hangs up on the first request for a manifest and is too busy for the second,
broken/* always cuts blobs off.
"""
import base64, hashlib, http.server, json, re, sys, threading, urllib.parse

FOLDER, PORT = sys.argv[1], int(sys.argv[2])
USER, SECRET = "ann", "s3cret:p&ss w0rd%"
BASIC = "Basic " + base64.b64encode(f"{USER}:{SECRET}".encode()).decode()
blobs, tags, uploads, tokens = {}, {}, {}, {}
cut, asked = set(), {}
lock = threading.Lock()


class Registry(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *a):
        pass

    def answer(self, status, body=b"", **headers):
        self.send_response(status)
        for k, v in headers.items():
            self.send_header(k.replace("_", "-"), v)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)

    def handle_any(self):
        body = self.rfile.read(int(self.headers.get("Content-Length") or 0))
        port = self.server.server_port
        auth = self.headers.get("Authorization", "")
        url = urllib.parse.urlparse(self.path)
        q = {k: v[0] for k, v in urllib.parse.parse_qs(url.query).items()}
        with lock:
            open(FOLDER + "/seen", "a").write(f"{port - PORT} {self.command} {url.path} {auth.split(' ')[0] or 'none'}\n")
        if port == PORT + 2:
            if url.path.startswith("/ask/"):
                return self.answer(401, WWW_Authenticate=f'Bearer realm="http://127.0.0.1:{port}/token",service="evil"')
            return self.answer(200, blobs.get(url.path.split("/")[-1], b""))
        if url.path == "/token":
            if auth and auth != BASIC:
                return self.answer(401, b'{"details":"incorrect username or password"}')
            t = hashlib.sha256(f"{len(tokens)}{q}".encode()).hexdigest()
            tokens[t] = (bool(auth), q.get("scope", ""))
            return self.answer(200, json.dumps({"token": t}).encode())
        m = re.fullmatch(r"/v2/(?:(.+)/(blobs|manifests)/(.*))?", url.path)
        if not m:
            return self.answer(404)
        repo, what, ref = m.groups()
        write = self.command in ("POST", "PUT", "PATCH")
        known, scope = tokens.get(auth[7:], (False, "")) if auth.startswith("Bearer ") else (auth == BASIC and port == PORT + 1, None)
        fine = known if repo is None or write or not repo.startswith("pub/") else True
        if repo and scope is not None:
            fine = fine and auth != "" and scope.startswith(f"repository:{repo}:") and (not write or scope.endswith("push"))
        if not fine:
            realm = "https://login.example.invalid/token" if repo and repo.startswith("away/") else f"http://127.0.0.1:{PORT}/token"
            return self.answer(401, WWW_Authenticate='Basic realm="x"' if port == PORT + 1 else f'Bearer realm="{realm}",service="test registry"')
        if repo is None:
            return self.answer(200, b"{}")
        if what == "manifests":
            if write:
                j = json.loads(body)
                missing = [x["digest"] for x in [j["config"], *j["layers"]] if x["digest"] not in blobs or len(blobs[x["digest"]]) != x["size"]]
                if missing:
                    return self.answer(400, b"unknown blobs")
                tags[repo, ref] = (self.headers["Content-Type"], body)
                return self.answer(201, Docker_Content_Digest="sha256:" + hashlib.sha256(body).hexdigest())
            if (repo, ref) not in tags:
                return self.answer(404)
            kind, body = tags[repo, ref]
            if repo.startswith("flaky/"):
                asked[ref] = asked.get(ref, 0) + 1
                if asked[ref] == 1:
                    self.close_connection = True
                    return None
                if asked[ref] == 2:
                    return self.answer(503)
            return self.answer(200, body, Content_Type=kind)
        if self.command in ("GET", "HEAD"):
            if ref not in blobs:
                return self.answer(404)
            if repo.startswith("redir/"):
                return self.answer(307, Location=f"http://127.0.0.1:{PORT + 2}/blob/{ref}")
            if repo.startswith("wicked/"):
                return self.answer(307, Location=f"http://127.0.0.1:{PORT + 2}/ask/{ref}")
            b = blobs[ref]
            if len(b) > 1000 and (repo.startswith("broken/") or repo.startswith("flaky/") and ref not in cut):
                cut.add(ref)
                self.send_response(200)
                self.send_header("Content-Length", str(len(b)))
                self.end_headers()
                self.wfile.write(b[:len(b) // 2])
                self.close_connection = True
                return None
            return self.answer(200, b"x" + b[1:] if repo.startswith("liar/") else b)
        if self.command == "POST":
            n = str(len(uploads))
            uploads[n] = b""
            return self.answer(202, Location=f"/v2/{repo}/blobs/uploads/{n}?state=a")
        n = ref.split("/")[-1]
        if self.command == "PATCH":
            first = int(self.headers["Content-Range"].split("-")[0])
            if first != len(uploads[n]):
                return self.answer(416)
            uploads[n] += body
            return self.answer(202, Location=f"http://127.0.0.1:{port}/v2/{repo}/blobs/uploads/{n}?state=b")
        whole = uploads.pop(n) + body
        if "sha256:" + hashlib.sha256(whole).hexdigest() != q["digest"]:
            return self.answer(400, b"digest does not match")
        blobs[q["digest"]] = whole
        return self.answer(201)

    do_GET = do_HEAD = do_POST = do_PUT = do_PATCH = handle_any


def raw_zstd(data):
    """A zstd file by hand, from uncompressed blocks, so that the test needs no zstd program."""
    out = b"\x28\xb5\x2f\xfd\x00\x50"
    pieces = [data[i:i + 100000] for i in range(0, len(data), 100000)]
    for i, p in enumerate(pieces):
        out += ((i == len(pieces) - 1) | len(p) << 3).to_bytes(3, "little") + p
    return out


def put(data):
    d = "sha256:" + hashlib.sha256(data).hexdigest()
    blobs[d] = data
    return d


def seed():
    """pub/zst:1, an image whose layer is compressed with zstd. FOLDER/layer.tar is that layer."""
    tar = open(FOLDER + "/layer.tar", "rb").read()
    packed = raw_zstd(tar)
    config = json.dumps({"architecture": "amd64", "os": "linux", "config": {"Cmd": ["/bin/busybox", "echo", "from zstd"]}, "rootfs": {"type": "layers", "diff_ids": ["sha256:" + hashlib.sha256(tar).hexdigest()]}}).encode()
    kind = "application/vnd.oci.image.manifest.v1+json"
    m = {"schemaVersion": 2, "mediaType": kind, "config": {"mediaType": "application/vnd.oci.image.config.v1+json", "digest": put(config), "size": len(config)},
         "layers": [{"mediaType": "application/vnd.oci.image.layer.v1.tar+zstd", "digest": put(packed), "size": len(packed)}]}
    tags["pub/zst", "1"] = (kind, json.dumps(m).encode())


def seed_index(name, platforms):
    """pub/NAME:1, an index with one image for each (os, architecture, variant); each says what it is for."""
    tar = open(FOLDER + "/layer.tar", "rb").read()
    layer = {"mediaType": "application/vnd.oci.image.layer.v1.tar", "digest": put(tar), "size": len(tar)}
    kind = "application/vnd.oci.image.manifest.v1+json"
    index = []
    for system, arch, variant in platforms:
        words = " ".join(["for", system, arch, variant]).strip()
        config = json.dumps({"architecture": arch, "os": system, "config": {"Cmd": ["/bin/busybox", "echo", words]}, "rootfs": {"type": "layers", "diff_ids": [layer["digest"]]}}).encode()
        m = json.dumps({"schemaVersion": 2, "mediaType": kind, "config": {"mediaType": "application/vnd.oci.image.config.v1+json", "digest": put(config), "size": len(config)}, "layers": [layer]}).encode()
        platform = {"os": system, "architecture": arch, **({"variant": variant} if variant else {})}
        d = put(m)
        tags["pub/" + name, d] = (kind, m)
        index.append({"mediaType": kind, "digest": d, "size": len(m), "platform": platform})
    kind = "application/vnd.oci.image.index.v1+json"
    tags["pub/" + name, "1"] = (kind, json.dumps({"schemaVersion": 2, "mediaType": kind, "manifests": index}).encode())


seed()
seed_index("many", [("linux", "s390x", ""), ("windows", "amd64", ""), ("windows", "arm64", ""), ("linux", "arm", "v7"), ("linux", "arm64", "v9"), ("linux", "amd64", ""), ("linux", "arm64", "v8")])
seed_index("alien", [("linux", "s390x", ""), ("linux", "arm", "v7")])
for p in (PORT + 1, PORT + 2):
    threading.Thread(target=http.server.ThreadingHTTPServer(("127.0.0.1", p), Registry).serve_forever, daemon=True).start()
http.server.ThreadingHTTPServer(("127.0.0.1", PORT), Registry).serve_forever()
