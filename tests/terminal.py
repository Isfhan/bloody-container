# Terminals and stdin over the API, as a client sees them. Needs an engine with an image `t`. Usage: terminal.py SOCKET
import threading,socket,sys,json,time,http.client
S=sys.argv[1]; bad=0
def req(m,p,b=None):
    s=socket.socket(socket.AF_UNIX); s.settimeout(8); s.connect(S)
    b=json.dumps(b) if b is not None else ''
    s.sendall(f"{m} {p} HTTP/1.1\r\nHost: x\r\nConnection: close\r\nContent-Type: application/json\r\nContent-Length: {len(b)}\r\n\r\n{b}".encode())
    d=b''
    while True:
        x=s.recv(65536)
        if not x: break
        d+=x
    h,_,t=d.partition(b'\r\n\r\n'); return int(h.split()[1]),t
def hij(p,b=''):
    s=socket.socket(socket.AF_UNIX); s.settimeout(8); s.connect(S)
    s.sendall(f"POST {p} HTTP/1.1\r\nHost: x\r\nConnection: Upgrade\r\nUpgrade: tcp\r\nContent-Length: {len(b)}\r\n\r\n{b}".encode())
    d=b''
    while b'\r\n\r\n' not in d: d+=s.recv(1)
    return s
def till(s,w):
    d=b''; t=time.time()
    while w not in d and time.time()-t<8:
        try: x=s.recv(65536)
        except socket.timeout: break
        if not x: break
        d+=x
    return d
def ck(n,c,x=''):
    global bad
    bad+=not c
    if not c: print('FAIL',n,x)
cid=json.loads(req('POST','/containers/create?name=tt',{"Image":"t","Cmd":["sh"],"Tty":True,"OpenStdin":True})[1])['Id']
s=hij(f'/containers/{cid}/attach?stream=1&stdin=1&stdout=1&stderr=1')
req('POST',f'/containers/{cid}/start'); req('POST',f'/containers/{cid}/resize?h=33&w=99')
s.sendall(b'stty size; tty; exit 7\n'); d=till(s,b'\0none'); ck('attach tty',b'33 99' in d,d)
req('POST',f'/containers/{cid}/wait'); ck('exit code',json.loads(req('GET',f'/containers/{cid}/json')[1])['State']['ExitCode']==7)
c2=json.loads(req('POST','/containers/create',{"Image":"t","Cmd":["echo","quick"],"Tty":True})[1])['Id']
s=hij(f'/containers/{c2}/attach?stream=1&stdout=1'); req('POST',f'/containers/{c2}/start'); d=till(s,b'\0'); ck('a quick one is not missed',d.count(b'quick')==1,d)
c3=json.loads(req('POST','/containers/create',{"Image":"t","Cmd":["wc","-c"],"OpenStdin":True,"StdinOnce":True})[1])['Id']
s=hij(f'/containers/{c3}/attach?stream=1&stdin=1&stdout=1&stderr=1'); req('POST',f'/containers/{c3}/start'); s.sendall(b'x'*300000); s.shutdown(1); d=till(s,b'\0none'); ck('stdin by attach',b'300000' in d,d)
req('POST',f'/containers/{cid}/start')
def ex(b): return json.loads(req('POST',f'/containers/{cid}/exec',b)[1])['Id']
e=ex({"Cmd":["cat"],"AttachStdin":True,"AttachStdout":True}); s=hij(f'/exec/{e}/start','{}'); threading.Thread(target=lambda:(s.sendall(b'y'*400000),s.shutdown(1))).start(); d=till(s,b'\0none'); ck('exec stdin both ways',d.count(b'y')==400000,len(d))
time.sleep(.2)
e=ex({"Cmd":["sh"],"AttachStdin":True,"Tty":True,"ConsoleSize":[20,50]}); s=hij(f'/exec/{e}/start','{"Tty":true}'); s.sendall(b'stty size\n'); d=till(s,b'20 50'); ck('exec size',b'20 50' in d,d)
req('POST',f'/exec/{e}/resize?h=41&w=77'); s.sendall(b'stty size\n'); ck('exec resize',b'41 77' in till(s,b'41 77'))
s.sendall(b'sleep 77\n'); time.sleep(.4); s.sendall(b'\x03echo al""ive\n'); d=till(s,b'alive'); ck('ctrl-c',b'alive' in d,d)
s.sendall(b'/bin/sleep 78\n'); time.sleep(.4); ck('it runs',b'sleep 78' in req('GET',f'/containers/{cid}/top')[1]); s.close(); time.sleep(1.5); t=req('GET',f'/containers/{cid}/top')[1]; ck('leaving ends it',b'sleep 78' not in t,t)
e=ex({"Cmd":["sleep","777"],"AttachStdin":True,"Tty":True}); s=hij(f'/exec/{e}/start','{"Tty":true}'); time.sleep(.4); ck('no shell runs',b'sleep 777' in req('GET',f'/containers/{cid}/top')[1]); s.close(); time.sleep(1.5)
t=req('GET',f'/containers/{cid}/top')[1]; ck('leaving ends one without a shell',b'sleep 777' not in t,t); ck('and it is noted',b'"Running":false' in req('GET',f'/exec/{e}/json')[1])
e=ex({"Cmd":["sh","-c","exit 9"],"Tty":True}); s=hij(f'/exec/{e}/start','{}'); till(s,b'\0'); time.sleep(.2); ck('exec code',json.loads(req('GET',f'/exec/{e}/json')[1])['ExitCode']==9)
e=ex({"Cmd":["sh","-c","echo bg > /bg"]}); a=req('POST',f'/exec/{e}/start',{"Detach":True})[0]; time.sleep(.5); e=ex({"Cmd":["cat","/bg"]}); s=hij(f'/exec/{e}/start','{}'); ck('detached',a==200 and b'bg' in till(s,b'bg\n'))
ck('filter by name',b'/tt' in req('GET','/containers/json?filters=%7B%22name%22%3A%5B%22tt%22%5D%7D')[1])
print('terminals:','all well' if not bad else f'{bad} failed')
