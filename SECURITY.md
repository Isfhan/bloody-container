# Security

**Bloody Container is young, and no security expert has checked it.** Nobody has checked the code it uses for secure downloads (TLS) either. Do not
use it to run images you do not trust, and do not put it on a computer that matters.

## Report a security hole

Please do not open a public issue: that would tell everyone before it is fixed. On this repository's page, go to **Security**, then **Report a vulnerability**. Only the
maintainers see it. Say what you did, what happened, and on which version (`bctl version`, or the commit you built).

This is a small project, so we cannot promise how fast we answer, and we do not pay rewards. We will tell you what we find, and thank you by
name in the fix if you like.

Only the newest code on `main` gets fixes. There are no releases yet.

## What counts

We very much want to hear about:

- a container that reads, writes or signals anything outside itself
- an image or archive that changes something outside its container when it is pulled, loaded, built from or run
- a damaged or changed download that is accepted anyway
- a user without administrator rights who gets to the engine
- container names, labels or logs that make the desktop app do something

These are known, or are how it is meant to be:

- **Whoever can open the engine's socket is root** on that Linux. It is made for root alone, and there is no TCP option.
- `--privileged`, `--cap-add` and mounting host folders give a container what they say.
- To Linux, root in a container is the same user as root outside it: there are no user namespaces yet.
- There is no AppArmor or SELinux profile.

[How it works](docs/how-it-works.md#keeping-a-container-in) lists what does hold a container in.
