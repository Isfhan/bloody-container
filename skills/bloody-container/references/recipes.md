# Recipes that run here

Each of these was built and started with `bctl` before it was written down.

## A small web program

`app.py`:

```python
import http.server
class Hello(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_response(200); self.end_headers(); self.wfile.write(b"hello\n")
http.server.HTTPServer(("0.0.0.0", 8000), Hello).serve_forever()
```

`Dockerfile`:

```dockerfile
FROM python:3.13-alpine
RUN adduser -D app
WORKDIR /app
COPY --chown=app app.py .
USER app
EXPOSE 8000
HEALTHCHECK --interval=5s CMD wget -qO- http://127.0.0.1:8000 || exit 1
CMD ["python", "-u", "app.py"]
```

```sh
sudo bctl build -t hello .
sudo bctl run -d --name hello -p 8000:8000 hello
curl http://localhost:8000
```

Listen on `0.0.0.0` in the container, not on `127.0.0.1`, or the published port leads nowhere.

## Build in one stage, ship another

```dockerfile
FROM alpine:3.22 AS make
WORKDIR /out
RUN --mount=type=cache,target=/var/cache/apk apk add markdown
RUN echo '# It works' | markdown > index.html

FROM nginx:alpine
COPY --from=make /out /usr/share/nginx/html
```

## A program with its database

`compose.yaml`:

```yaml
services:
  web:
    image: nginx:alpine
    ports: ["8081:80"]
    volumes: ["./html:/usr/share/nginx/html:ro"]
    depends_on:
      store: { condition: service_healthy }
  store:
    image: redis:alpine
    command: ["redis-server", "--appendonly", "yes"]
    volumes: ["data:/data"]
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 2s
volumes:
  data: {}
```

```sh
sudo bctl compose config -q          # is the file all right?
sudo bctl compose up -d
sudo bctl compose exec -T store redis-cli set k v
sudo bctl compose down               # keeps the volume; down -v deletes it
```

`web` reaches the other one by its name, `store`.

## One command, then gone

```sh
sudo bctl run --rm -v "$PWD:/work" -w /work alpine:3.22 ls
```
