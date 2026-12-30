#!/usr/bin/env python3
"""Prints the ALLOWED_* tables of src/sandbox.blood.

  seccomp.py PROFILE X86_TABLE GENERIC_TABLE

PROFILE is seccomp/default.json of https://github.com/moby/profiles, commit 6fe7deb1b9fb.
X86_TABLE is arch/x86/entry/syscalls/syscall_64.tbl of Linux v6.8, GENERIC_TABLE scripts/syscall.tbl
of v6.12: the first version that has it. Both end at LAST here, so the two lists cover the same calls.
"""
import json
import sys

# The last system call of Linux 6.8.
LAST = 461
# The default capabilities, as in DEFAULT_CAPS.
CAPS = {"CAP_" + c for c in ("CHOWN DAC_OVERRIDE FSETID FOWNER MKNOD NET_RAW SETGID SETUID SETFCAP SETPCAP "
                             "NET_BIND_SERVICE SYS_CHROOT KILL AUDIT_WRITE").split()}
# Which lines of a table a 64-bit kernel uses; arm64's are in arch/arm64/kernel/Makefile.syscalls.
ABIS = {"amd64": {"common", "64"}, "arm64": {"common", "64", "renameat", "rlimit", "memfd_secret"}}


def numbers(path, arch):
    rows = (line.split() for line in open(path) if line[0].isdigit())
    return {r[2]: int(r[0]) for r in rows if r[1] in ABIS[arch] and int(r[0]) <= LAST}


def allowed(profile, arch):
    """Names allowed whatever their arguments. Rules with arguments are written out by hand in sandbox.blood."""
    names, by_argument = set(), set()
    for rule in profile["syscalls"]:
        want, unless = rule.get("includes", {}), rule.get("excludes", {})
        if arch not in want.get("arches", [arch]) or arch in unless.get("arches", []):
            continue
        if not CAPS.issuperset(want.get("caps", [])) or CAPS.intersection(unless.get("caps", [])):
            continue
        if rule["action"] == "SCMP_ACT_ALLOW":
            (by_argument if rule.get("args") else names).update(rule["names"])
    return names, by_argument - names


def ranges(have):
    out = []
    for n in sorted(have):
        if out and out[-1] == n - 1:
            out[-1] = n
        else:
            out += [n, n]
    return out


profile = json.load(open(sys.argv[1]))
for arch, table in (("amd64", sys.argv[2]), ("arm64", sys.argv[3])):
    nr = numbers(table, arch)
    names, by_argument = allowed(profile, arch)
    have = {nr[n] for n in names if n in nr}
    r = ranges(have)
    print(f"{arch}: {len(have)} calls, [u32; {len(r)}]; by argument: "
          + ", ".join(f"{n} {nr[n]}" for n in sorted(by_argument) if n in nr))
    print("    " + ", ".join(map(str, r)))
