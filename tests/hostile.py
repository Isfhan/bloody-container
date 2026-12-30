"""Writes docker-save archives that try to break out of the engine. Usage: hostile.py OUTDIR BUSYBOX"""
import gzip, hashlib, io, json, sys, tarfile, os
out, busybox = sys.argv[1], open(sys.argv[2], 'rb').read()

def layer(*entries, busy=True):
    b = io.BytesIO(); t = tarfile.open(fileobj=b, mode='w', format=tarfile.GNU_FORMAT)
    def add(name, data=b'', kind=tarfile.REGTYPE, link='', mode=0o755):
        i = tarfile.TarInfo(name); i.type, i.linkname, i.mode, i.size = kind, link, mode, len(data); t.addfile(i, io.BytesIO(data))
    if busy: add('bin/busybox', busybox); [add('bin/' + n, kind=tarfile.SYMTYPE, link='/bin/busybox') for n in ('sh', 'cat', 'ls', 'mkdir', 'id', 'touch')]
    for e in entries: add(*e[:1], **e[1])
    t.close(); return b.getvalue()

def image(name, *layers, lie=False, zipped=False):
    ids = [hashlib.sha256(l).hexdigest() for l in layers]
    if lie: ids[0] = 'ab' * 32
    cfg = json.dumps({'architecture': 'amd64', 'os': 'linux', 'config': {'Cmd': ['sh', '-c', 'echo ran']}, 'rootfs': {'type': 'layers', 'diff_ids': ['sha256:' + i for i in ids]}}).encode()
    with tarfile.open(f'{out}/{name}.tar', 'w') as t:
        def add(n, d): i = tarfile.TarInfo(n); i.size = len(d); t.addfile(i, io.BytesIO(d))
        add('c.json', cfg); [add(f'{k}.tar', gzip.compress(l, 1) if zipped else l) for k, l in enumerate(layers)]
        add('manifest.json', json.dumps([{'Config': 'c.json', 'RepoTags': [f'{name}:latest'], 'Layers': [f'{k}.tar' for k in range(len(layers))]}]).encode())

S, L = tarfile.SYMTYPE, tarfile.LNKTYPE
image('dotdot', layer(('../../../../../../tmp/pwned-dotdot', {'data': b'x'})))
image('absolute', layer(('/tmp/pwned-absolute', {'data': b'x'})))
image('vialink', layer(('esc', {'kind': S, 'link': '/tmp'}), ('esc/pwned-vialink', {'data': b'x'})))
image('vialink2', layer(('esc', {'kind': S, 'link': '../../../../../../../tmp'})), layer(('esc/pwned-vialink2', {'data': b'x'}), busy=False))
image('hardlink', layer(('steal', {'kind': L, 'link': '/etc/shadow'})))
# Mount points that are links to where the host's files are while a container starts.
image('etclink', layer(('etc', {'kind': S, 'link': '/.old/tmp/victim'})))
image('proclink', layer(('proc', {'kind': S, 'link': '/.old/tmp/victim'})))
image('devlink', layer(('dev', {'kind': S, 'link': '../../.old/tmp/victim'})))
image('oldlink', layer(('.old', {'kind': S, 'link': '/tmp/victim'})))
image('liar', layer(), lie=True)
# Not hostile, only large: more than the 64 MiB at which the gzip decoder stops by default.
image('big', layer(('big', {'data': bytes(80 << 20)})), zipped=True)
# Device nodes and a FIFO between ordinary files, one with a name too long for a plain header.
image('devices', layer(('mem', {'kind': tarfile.CHRTYPE}), ('n' * 150, {'kind': tarfile.BLKTYPE}), ('pipe', {'kind': tarfile.FIFOTYPE}), ('after', {'data': b'after'})))
