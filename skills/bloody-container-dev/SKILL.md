---
name: bloody-container-dev
description: Change the source code of Bloody Container, a container engine written in the Blood language. Use when working inside its repository, on src/*.blood, desktop/, launcher/, tests/ or site/, or when writing Blood code for it.
license: AGPL-3.0-only
compatibility: Needs Blood 0.0.28, Clang 16 or newer, and a Linux where you are root for the end-to-end tests.
---

# Working on Bloody Container

Read `AGENTS.md` first: its rules come before anything here. `docs/how-it-works.md` says which file does what.

## Blood is new: look it up

Blood changes often, so do not write it from memory.

```sh
blood guide                 # the language and the command line
blood guide std             # the standard library, short
blood show --sig NAME       # one symbol
```

Before you add a package, look at what comes with Blood itself (`Dep { name: "...", source: .Blood }`). After a change to
`package.blood` run `blood pkg lock`, and commit `package.lock` with it: that pins each package by hash.

## The loop

1. `blood check` after each small change. It is quick, and its hints are good. Fix the first error first.
2. `blood test` runs the `test "..." { }` blocks at the end of each file. Put pure logic in small functions and test it there.
3. `blood build -o /tmp/my-bctl`, then the suites that your change touches. `AGENTS.md` lists them.
4. For a bug: write the test first and see it fail. For a check that keeps something safe: take the check out once and see the test fail.

The suites work in a folder of their own (`BLOODY_ROOT`), but share fixed ports and one bridge. Run one at a time:

```sh
sudo flock /run/bc-e2e.lock tests/features.sh /tmp/my-bctl
```

## How this code is written

- Effects are in the signature: `needs { Kernel, std.sys.Host }` says what a function may touch, `fails { Oops }` how it can fail.
- `Oops { msg }` is what a person reads. Short and plain, with the name of the thing and a way out.
- Raw system calls go through `Kernel` in `kernel.blood`. A new one also goes in `ffi` in `package.blood`.
- What must not disturb the process (`chroot`, namespaces, something that can hang) runs in a child: `begin_child` and `Child.end`.
- In text, `$$` is one dollar sign, and `$name` or `${...}` puts in a value.
- `defer` closes and cleans up. File descriptors are opened with `O_CLOEXEC`.
- An option we do not have is an error, never quietly ignored.
- Comments say why, in one or two short sentences.

## Never

- Open a TCP port to the engine, or loosen a protection to make a test pass.
- Trust a path from an image, an archive or a client: resolve it inside its root first (`resolve_inside`, `openat2`).
- Touch the machine's Docker, or containers that you did not start.
