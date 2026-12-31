# Messages, and what to do

| Message | What to do |
|---|---|
| `must run as root` | Put `sudo` in front. |
| `unknown option: ...` | It is not there yet. See [differences.md](differences.md) for another way. |
| `bad port mapping: 80 (want HOST:CONTAINER)` | Give both: `-p 8080:80`. |
| `bad volume name: ./data` | Give the full path: `-v "$PWD/data:/data"`. |
| `publish port 8080: address in use` | Something else has that port, perhaps Docker. Take another; do not stop what is not yours. |
| `the name web is taken by container ...` | Use another name, or ask before you remove the old one. |
| `container web is running; stop it first or use -f` | `bctl stop web`, then `bctl rm web`. |
| `container web uses image nginx; remove it first` | The image stays as long as a container uses it. |
| `... is not supported yet` from compose | Take that key out of the file, or do it another way. |
| `an engine already serves /run/bloody.sock` | `bctl daemon` runs already. Leave it. |
| `iptables refused: ...` | The Linux has no working `iptables`. Without `-p` and with `--net none` containers still run. |

## The container stops at once

`bctl logs NAME`, then the code in `bctl ps -a`:

- **0**: the program was done. A shell without `-it` ends at once.
- **126 or 127**: the command cannot be run, or is not in the image.
- **137**: it was killed. If `inspect` says `"OOMKilled": true`, it wanted more memory than `-m` gives.

## A page does not open

1. `bctl ps`: is it running, and is the port there?
2. `bctl exec NAME wget -qO- http://127.0.0.1:PORT`: does it answer inside?
3. If it answers inside only, the program listens on `127.0.0.1`. Make it listen on `0.0.0.0`.

## One container cannot find another

Names work only on a network that you made:

```sh
sudo bctl network create shop
sudo bctl run -d --name db --network shop redis:alpine
```

## On Windows

The engine lives in WSL. `C:\Users\me` is `/mnt/c/Users/me` there. Never run `wsl --shutdown` or `wsl --unregister` to fix
something: the first stops everything in WSL, Docker Desktop too, and the second deletes a Linux with all in it.
