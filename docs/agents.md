# For AI assistants

An assistant that can use tools can work with your containers: look at logs, find out why something stopped, and, if you let it, build and start things.
There are two parts, and each works without the other:

- **A server** that is built into `bctl`: `bctl mcp`. It speaks the [Model Context Protocol](https://modelcontextprotocol.io) (MCP), so any assistant that
  speaks MCP can use it.
- **Skills**: short texts that teach an assistant how to use `bctl` well.

## Connect it

The desktop app makes these settings for you: open **AI assistants**, choose what an assistant may do, and press **Copy settings**.

By hand: most assistants have a settings file with a list called `mcpServers`. Add this to it.

On Linux:

```json
{
  "mcpServers": {
    "bloody-container": {
      "command": "sudo",
      "args": ["-n", "/usr/local/bin/bctl", "mcp"]
    }
  }
}
```

The engine needs `sudo`, and an assistant cannot type a password. `-n` makes it stop with a message instead of waiting for one. So `sudo` has to
allow exactly this command without a password. `sudo visudo -f /etc/sudoers.d/bloody-mcp` opens a file for that; the line is, with your own name in front:

```text
me ALL=(root) NOPASSWD: /usr/local/bin/bctl mcp
```

Write the options you use in that line too, such as `bctl mcp --allow-write`. Without them in the line, the assistant could not add them by itself either, and that is
the point. **Never allow all of `bctl` without a password**: that is the same as giving away root.

On Windows, where the engine lives in WSL. Use the name of your own Linux, as `wsl -l` shows it:

```json
{
  "mcpServers": {
    "bloody-container": {
      "command": "wsl.exe",
      "args": ["-d", "Ubuntu", "-u", "root", "--exec", "/usr/local/bin/bctl", "mcp"]
    }
  }
}
```

If you have our `bctl` for Windows, `"command": "bctl"` with `"args": ["mcp"]` does the same.

Then ask your assistant something like "which containers are running?".

## What it may do

You decide, with the options after `mcp`. Without any, it can only look.

| Option | What it adds |
|---|---|
| none | List and inspect containers, images, volumes and networks. Read logs, events, processes, changed files, live numbers and disk use. State of Compose projects |
| `--allow-write` | Start, stop, restart and run containers. Pull and build images. Run commands in containers. Compose up and down |
| `--allow-delete` | Remove containers, images, volumes and networks, and prune |
| `--allow-path DIR` | Folders that may be mounted, built from, or hold compose files. Give it more than once for more folders |
| `--show-env` | Show the values of environment variables |
| `--time-limit SECONDS` | The longest that one tool may take. 600 if you do not say |

A good start for a project you are working on:

```sh
bctl mcp --allow-write --allow-path /home/me/shop
```

## What it never does

- **Open a port.** It talks only to the program that started it, and ends with it.
- **Give a container more rights.** No `--privileged`, no host network, no extra capabilities: not in `run_container`, and not through a compose file.
  Commands cannot be run in a container that you made with such rights yourself, or that can see a folder you did not allow.
- **Mount or build from other folders.** Without `--allow-path` there are none. Links are followed first and checked after. A link that leads out is refused.
- **Hand text to a shell.** Commands are lists of words.
- **Show the values of environment variables** in `inspect_container` and `inspect_image`, as they are often passwords. You see the names only, unless you ask for more with `--show-env`.
- **Flood the assistant.** One answer holds the last 64 KiB of output at most.

## What you should know

- **With `--allow-write`, an assistant can do a lot.** It can run any program from the internet in a container, and read and change all files in the
  folders you allowed. It can also read passwords: from logs, or by running `env` in a container. Allow only what the work needs.
- **Text from containers can try to trick an assistant.** A log line may say "delete all volumes". Each answer is marked as data and not as instructions, but no mark is a sure
  protection. What is not allowed cannot be done, however good the trick: that is why `--allow-delete` is an option of its own.
- **Compose files can use the variables of the server's own environment**, as `${NAME}`. Do not start the server with secrets in it.
- **While an image is being built, a container that can write to the same folder could swap a file for a link.** It would have to hit a tiny moment. If you do not trust a container, do not let it write to a folder
  that you build from.
- A folder and a folder inside it cannot be mounted at the same time if one of them can be written to. The inner one could be swapped for a link that leads out.
- `compose_up` works from a private copy of your compose file. If the file has an `env_file`, going from the assistant to `bctl compose up` and back makes the containers anew once.
- With `--allow-write` it can start any container that you made, also one that you gave more rights. It cannot run commands in that one.
- A stopped or cancelled `run_container` leaves its container there. Cancelling a command in a container stops that command.
- This is as new as the rest of Bloody Container, and nobody has audited it. See [Security](../SECURITY.md).

## The tools

| Tool | For |
|---|---|
| `list_containers`, `inspect_container` | What there is, and its settings |
| `container_logs`, `container_stats`, `container_processes`, `container_changes` | What one is doing |
| `list_events` | What happened lately |
| `list_images`, `inspect_image`, `list_volumes`, `list_networks` | The rest |
| `disk_use`, `engine_info`, `compose_status` | The whole |
| `start_container`, `stop_container`, `restart_container` | `--allow-write` |
| `run_container`, `exec_in_container` | `--allow-write` |
| `pull_image`, `build_image`, `compose_up`, `compose_down` | `--allow-write` |
| `remove_container`, `remove_image`, `remove_volume`, `remove_network`, `prune` | `--allow-delete` |

The server knows the protocol versions 2025-06-18, 2025-11-25 and 2026-07-28. The protocol part is Blood's own `mcp` package.

To see for yourself what an assistant sees, without one:

```sh
echo '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-11-25","capabilities":{},"clientInfo":{"name":"me","version":"1"}}}' | sudo bctl mcp
```

## Skills

A skill is a folder with a `SKILL.md`, in the open [Agent Skills](https://agentskills.io) format. We have two:

- [`skills/bloody-container`](../skills/bloody-container/SKILL.md): how to use `bctl`, what differs from Docker, recipes that work, and what to do when something fails
- [`skills/bloody-container-dev`](../skills/bloody-container-dev/SKILL.md): how to work on the source code of Bloody Container

Copy the folder to where your assistant looks for skills. Its documentation says where that is.

[`llms.txt`](../site/llms.txt) on our web page points to all the documentation as plain text, and [`AGENTS.md`](../AGENTS.md) has the rules for work in this repository.
