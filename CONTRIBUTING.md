# Contributing

Thank you for looking! You do not need to know Blood or containers to help. Try Bloody Container and tell us clearly
what went wrong: that is worth a lot.

## Report a problem

First see if it is in [if something goes wrong](docs/troubleshooting.md). If not, open an issue with the bug form and tell us:

- the exact command you typed
- what you expected, and what happened
- what `sudo bctl info` prints. Read it before you post it: it includes your computer's name.

Security problems are different: see [the security policy](SECURITY.md).

## Suggest something

Please open an issue before you write a lot of code, so that no work is wasted. [The roadmap](ROADMAP.md) shows what is
already planned.

## Change the code

1. Get it to build: see [Install](README.md#install), and [the desktop app](docs/desktop.md#build-it) for the app.
2. Read [How it works](docs/how-it-works.md) to see how it fits together and which file does what.
3. Make your change, with a test. A bug fix needs one that fails without it.
4. Run what the change touches:

   ```sh
   blood check
   blood test
   blood build -o bctl
   sudo tests/e2e.sh ./bctl "$(command -v busybox)"
   sudo tests/features.sh ./bctl
   sudo tests/registry.sh ./bctl "$(command -v busybox)"
   sudo tests/compose.sh ./bctl "$(command -v busybox)"
   sudo tests/mcp.sh ./bctl "$(command -v busybox)"
   sudo tests/images.sh ./bctl "$(command -v busybox)"
   ```

5. Open a pull request and say what you ran and what it printed. "Not tested" is a fine answer; a guess is not.

The end-to-end tests need root and a static busybox, use fixed ports and share one bridge, so run one copy at a time.
They work in a folder of their own and do not touch your images.

`sudo bash try.sh` does all of that after a build, and more: it checks your computer, gets images from Docker Hub, starts a web server at
<http://localhost:8088>, and writes everything to `try-log.txt`. The tests need `busybox-static`, `curl` and `python3`.

The documentation on the web page is made from the Markdown files. After changing one, run `node tools/site-docs.mjs`.

Working with an AI assistant? [AGENTS.md](AGENTS.md) has its rules, and [skills/bloody-container-dev](skills/bloody-container-dev/SKILL.md) teaches it this code. You answer for what it writes.

## House rules

- **It is all Blood.** No C, no scripts at run time, no web view in the app.
- **Never open a TCP port to the engine**, not even on localhost. Whoever reaches the API is root on that Linux.
- **Do not loosen security to make something work**: not the system-call filter, capabilities, `nodev` mounts, digest
  checks or path handling. If a test fails, fix the cause.
- **Leave other people's Docker alone.** Nothing here may change Docker's images, containers, volumes or settings.
- **Say "not supported" out loud.** An option we do not have must be an error, never quietly ignored.
- **Look Blood up.** It is new and changes often. `blood guide` has the documentation that fits your version.
- **Our own look and name.** Do not copy Docker's logo, colours or screens. "Docker-compatible" is fine as a description.

Write comments and messages in short, plain sentences, and keep commits small.

By sending a change you agree that it is published under this project's [licence](LICENSE), the GNU AGPL,
version 3. You keep the copyright on what you wrote.
