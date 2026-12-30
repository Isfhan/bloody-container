# The desktop app

A native Windows window for Bloody Container, written in Blood with its own
[`ui`](https://github.com/anomalyco/blood/tree/v0.0.28/pkg/ui) package. Blood calls that package's Windows
support experimental. So far there is one screen, Containers.

## How it reaches the engine

The engine listens on a Unix socket inside WSL and never on a TCP port. The app keeps a few `wsl.exe`
processes open, each running `bloody dial-stdio`, which joins its input and output to that socket: one for
events, one for live numbers, one for lists and two for what you click. If no engine answers, the app
starts `bloody daemon` in a `wsl.exe` of its own.

Closing the window leaves the engine and your containers running.

| File | What it does |
|---|---|
| `wire.blood` | HTTP over `wsl.exe`; arguments are passed one by one, never through a shell |
| `watch.blood` | the threads that wait on the engine, and the few Windows calls |
| `model.blood` | what the app knows and how it changes; no drawing, no input or output |
| `look.blood`, `view.blood` | colours, and the screen |

## Build it

This needs Blood 0.0.28 for Windows, LLVM (Clang and `lld-link`), and Microsoft's C++ libraries and
Windows SDK. `LIB` and `INCLUDE` must point at the last two, as in a Visual Studio developer prompt.

```sh
blood test
blood build -o "Bloody Container.exe"
```

The engine must be in the WSL distribution at `/usr/local/bin/bloody`. The app looks in `bloody-ubuntu`;
set `BLOODY_DISTRO` for another.
