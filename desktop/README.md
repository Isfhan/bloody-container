# The desktop app

A native window for Bloody Container on Windows, macOS 15 or newer, and Linux, written in Blood with its own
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

The engine listens on a Unix socket in Linux and never on a TCP port. The app keeps a few programs running
that each join their input and output to that socket: one for events, one for live numbers, one for lists,
one for the log you are reading and a few for what you click. A terminal takes two while it is open. What
such a program is depends on the system:

| System | Each connection is |
|---|---|
| Windows | `wsl.exe -d bloody-ubuntu -u root --exec /usr/local/bin/bctl dial-stdio` |
| macOS | `limactl shell --workdir / bloody sudo /usr/local/bin/bctl dial-stdio` |
| Linux | `/usr/local/bin/bctl dial-stdio` |

It is started from a list of words, never from a command line. If no engine answers, the app starts
`bctl daemon` the same way, and on a Mac it starts the virtual machine `bloody` first if that is stopped.

On Linux the socket belongs to root, and whoever can use it is root. So the app has to run as root
(`sudo -E bloody-container`); as anyone else it says so and shows nothing.

On Windows the connection for live numbers closes while the window is minimised. Elsewhere the app cannot
tell, so there it stays open.

Closing the window leaves the engine and your containers running.

| File | What it does |
|---|---|
| `system.blood` | all that differs between Windows, macOS and Linux |
| `wire.blood` | HTTP over the program that reaches the engine |
| `watch.blood` | the threads that wait on the engine |
| `model.blood` | what the app knows and how it changes; no drawing, no input or output |
| `look.blood`, `view.blood`, `one.blood`, `images.blood`, `room.blood` | colours, and the screens |
| `projects.blood` | the Projects pages, the order in which a project starts and stops, and its one log |
| `term.blood` | the terminal tab, and the thread that holds its connection |
| `mark.blood` | the logo as pixels, made from `logo.svg` |

## Build it

This needs Blood 0.0.28 and what its `ui` package needs:

- **Windows:** LLVM (Clang and `lld-link`), and Microsoft's C++ libraries and Windows SDK. `LIB` and `INCLUDE`
  must point at the last two, as in a Visual Studio developer prompt.
- **macOS:** Xcode Command Line Tools 16.3 or newer. `sh install/mac-app.sh PROGRAM VERSION` makes the app bundle. Blood runs only on Apple chips, but `--target x86_64-apple-darwin` builds for Intel Macs.
- **Linux:** Clang 19 or newer, `wgpu-native` 29, and the development packages for Wayland, XCB, xkbcommon,
  FreeType, HarfBuzz and Fontconfig. Without them it still builds, but cannot open a window.

[release.yml](../.github/workflows/release.yml) has the exact steps for each.

```sh
blood build --release -o "Bloody Container.exe"
```

On Windows the app looks for the engine in the distribution `bloody-ubuntu`; set `BLOODY_DISTRO` for another.
On macOS, `BLOODY_LIMACTL` says where `limactl` is if it is in no usual place. To try the app on a second
engine, set `BLOODY_SOCKET` to its socket and `BLOODY_BCTL` to its program; the app never starts that one itself.

## Test it

`blood test` runs every test without a window or an engine. One of them measures the contrast of every pair of
colours in use: 4.5 to 1 for words and 3 to 1 for signs and the edges of fields. Another checks that running, waiting
and red stay apart for people who do not see red or green. To change a colour, change `tones` in `look.blood`
and run it.

[tests](tests) holds what needs the real window, on Windows. These scripts press buttons through UI Automation
and never use your mouse or keyboard. They want an engine and a store of their own, so yours stay as they are:

| File | What it does |
|---|---|
| `crowd.sh` | fills a store with 300 containers, long and odd names, and a log of 100,000 lines |
| `hard.ps1` | works that crowd: small and huge windows, quick clicks, a port in use, an engine that dies and returns |
| `measure.ps1` | start time, and the cost of doing nothing |
| `projects.ps1` | stops, starts and reads a real project through the window |
| `storage.ps1` | starts containers through the window with a volume and with a folder of this computer |
| `tour.ps1` | a picture of every page, dark and light |
