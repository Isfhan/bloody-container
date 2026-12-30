# Security

**Bloody Container is young and has had no security audit.** Neither has the TLS library it downloads images with. Do not
run images you distrust with it, and do not put it on a machine that matters.

## Report a hole

Please do not open a public issue. On this repository's page, go to **Security**, then **Report a vulnerability**. Only the
maintainers see it. Say what you did, what happened, and on which version (`bctl version`, or the commit you built).

This is a small project, so there is no promised response time and no bounty. We will tell you what we find, and name you
in the fix if you like.

Only the newest code on `main` gets fixes. There are no releases yet.

## What counts

We very much want to hear about:

- a container that reads, writes or signals anything outside itself
- an image or archive that touches the host when it is pulled, loaded, built from or run
- a download that is accepted although its digest is wrong
- an ordinary user on the host who gets to the engine
- container names, labels or logs that make the desktop app do something

These are known, or are how it is meant to be:

- **Whoever can open the engine's socket is root** on that Linux. It is made for root alone, and there is no TCP option.
- `--privileged`, `--cap-add` and mounting host folders give a container what they say.
- Root in a container is root's number on the host too: there are no user namespaces yet.
- There is no AppArmor or SELinux profile.

[How it works](docs/how-it-works.md#keeping-a-container-in) lists what does hold a container in.
