# The desktop app

A native Windows window for Bloody Container, written in Blood with its own
[`ui`](https://github.com/anomalyco/blood/tree/v0.0.28/pkg/ui) package. Blood calls that package's Windows
support experimental. Its screens:

- **Containers**: what runs and what it uses. Start, stop, restart, resume and delete from the row.
- **One container**: its log, a terminal inside it, its use of the machine, and how it is set up. Pause and
  rename are here too. The terminal is Blood's own `ui.terminal`; what the container prints there cannot
  reach the clipboard or open links.
- **Images**: get one, with progress and a way to cancel; run it; delete it.
- **Volumes**: which containers have each, its size, create and delete.
- **Clean up**: the room everything takes, and what could go. Nothing is deleted without a question.
- **Settings and health**: colours, and what the engine says of itself.

## How it reaches the engine

The engine listens on a Unix socket inside WSL and never on a TCP port. The app keeps a few `wsl.exe`
processes open, each running `bctl dial-stdio`, which joins its input and output to that socket: one for
events, one for live numbers, one for lists, one for the log you are reading and a few for what you click. A
terminal takes two while it is open. The one for live numbers closes while the window is minimised. If no engine answers, the app
starts `bctl daemon` in a `wsl.exe` of its own.

Closing the window leaves the engine and your containers running.

| File | What it does |
|---|---|
| `wire.blood` | HTTP over `wsl.exe`; arguments are passed one by one, never through a shell |
| `watch.blood` | the threads that wait on the engine, and the few Windows calls |
| `model.blood` | what the app knows and how it changes; no drawing, no input or output |
| `look.blood`, `view.blood`, `one.blood`, `images.blood`, `room.blood` | colours, and the screens |
| `term.blood` | the terminal tab, and the thread that holds its connection |
| `mark.blood` | the logo as pixels, made from `logo.svg` |

## Build it

This needs Blood 0.0.28 for Windows, LLVM (Clang and `lld-link`), and Microsoft's C++ libraries and
Windows SDK. `LIB` and `INCLUDE` must point at the last two, as in a Visual Studio developer prompt.

```sh
blood test
blood build -o "Bloody Container.exe"
```

The engine must be in the WSL distribution at `/usr/local/bin/bctl`. The app looks in `bloody-ubuntu`;
set `BLOODY_DISTRO` for another. To try the app on a second engine, set `BLOODY_SOCKET` to its socket and
`BLOODY_BCTL` to its program; the app never starts that one itself.
