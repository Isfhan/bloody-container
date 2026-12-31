# The same calls to either engine: create, start, wait, remove. One container at a time.
import http.client, json, socket, sys, time, statistics as st
class C(http.client.HTTPConnection):
    def connect(s): s.sock = socket.socket(socket.AF_UNIX); s.sock.connect(sys.argv[1])
def call(m, p, b=None):
    c = C('x'); c.request(m, p, json.dumps(b) if b is not None else None, {'Content-Type': 'application/json'}); r = c.getresponse(); d = r.read(); c.close()
    assert r.status < 400, (r.status, d); return d
def run(net):
    t = time.perf_counter(); i = json.loads(call('POST', '/containers/create', {'Image': 'bloody-bench:1', 'Cmd': ['true'], 'HostConfig': {'NetworkMode': net}}))['Id']
    call('POST', f'/containers/{i}/start'); call('POST', f'/containers/{i}/wait'); call('DELETE', f'/containers/{i}'); return (time.perf_counter() - t) * 1000
for net in ('none', 'bridge'):
    run(net); r = []
    for _ in range(21): r.append(run(net)); time.sleep(.3)
    print(f'{net}: median {st.median(r):.1f} ms ({min(r):.1f} to {max(r):.1f})')
