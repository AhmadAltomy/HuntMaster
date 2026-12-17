#!/usr/bin/env python3
"""HuntMaster developer tool: test, check, bump, build, install and deploy.

    python3 scripts/hm.py test                 run the Lua simulations (sets up .venv once)
    python3 scripts/hm.py check                versions, TOC file list and stray files agree
    python3 scripts/hm.py version              print the current version
    python3 scripts/hm.py bump patch|minor|major|X.Y.Z
                                               new version in the TOC, the guide and CHANGELOG.md
    python3 scripts/hm.py build                dist/HuntMaster-X.Y.Z.zip, verified and tested as unzipped
    python3 scripts/hm.py install              back up the installed copy, install the build
    python3 scripts/hm.py deploy               check + test + build + install (after every change)
    python3 scripts/hm.py notes [X.Y.Z]        the CHANGELOG section of a version (release notes)

The game's AddOns folder comes from $HUNTMASTER_ADDONS, else the default WoW Forever
folder for this OS. Backups of the installed copy go to dist/backups (last 10 kept).
Only the standard library is used here; the tests need lupa, installed into .venv.
"""
import datetime
import filecmp
import os
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ADDON = "HuntMaster"
SRC = os.path.join(ROOT, ADDON)
TOC = os.path.join(SRC, ADDON + ".toc")
GUIDE = os.path.join(SRC, "README.md")
CHANGELOG = os.path.join(ROOT, "CHANGELOG.md")
DIST = os.path.join(ROOT, "dist")
BACKUPS = os.path.join(DIST, "backups")
VENV = os.path.join(ROOT, ".venv")
KEEP_BACKUPS = 10
JUNK = {".DS_Store", "Thumbs.db", "desktop.ini"}
VERSION_RE = re.compile(r"^## Version: (\d+\.\d+\.\d+)\s*$", re.M)
DEFAULT_ADDONS = {
    "darwin": "/Applications/World of Warcraft/_forever_/Interface/AddOns",
    "win32": r"C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns",
}


def die(msg):
    print("error: " + msg, file=sys.stderr)
    sys.exit(1)


def say(msg):
    print("hm: " + msg)


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def write(path, text):
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


# ---------------------------------------------------------------- version

def version():
    m = VERSION_RE.search(read(TOC))
    if not m:
        die("no '## Version: X.Y.Z' line in " + TOC)
    return m.group(1)


def next_version(current, how):
    if re.fullmatch(r"\d+\.\d+\.\d+", how):
        return how
    major, minor, patch = (int(x) for x in current.split("."))
    if how == "major":
        return "%d.0.0" % (major + 1)
    if how == "minor":
        return "%d.%d.0" % (major, minor + 1)
    if how == "patch":
        return "%d.%d.%d" % (major, minor, patch + 1)
    die("bump takes patch, minor, major or X.Y.Z")


def changelog_versions():
    return re.findall(r"^## \[(\d+\.\d+\.\d+)\]", read(CHANGELOG), re.M)


def unreleased_body():
    m = re.search(r"^## \[Unreleased\]\s*\n(.*?)(?=^## \[|\Z)", read(CHANGELOG), re.M | re.S)
    if not m:
        die("CHANGELOG.md has no '## [Unreleased]' section")
    return m.group(1).strip()


def cmd_bump(how, force=False):
    old = version()
    new = next_version(old, how)
    key = lambda v: tuple(int(x) for x in v.split("."))
    if key(new) <= key(old):
        die("%s is not newer than %s" % (new, old))
    body = unreleased_body()
    if not body and not force:
        die("CHANGELOG.md [Unreleased] is empty: describe the change there first (or pass --force)")
    write(TOC, VERSION_RE.sub("## Version: " + new, read(TOC), count=1))
    guide = read(GUIDE).split("\n", 1)
    write(GUIDE, "# HuntMaster %s\n%s" % (new, guide[1] if len(guide) > 1 else ""))
    today = datetime.date.today().isoformat()
    log = re.sub(r"^## \[Unreleased\]\s*\n", "## [Unreleased]\n\n## [%s] - %s\n\n" % (new, today),
                 read(CHANGELOG), count=1, flags=re.M)
    write(CHANGELOG, log)
    say("%s -> %s (TOC, HuntMaster/README.md, CHANGELOG.md)" % (old, new))
    return new


def notes(ver):
    """The CHANGELOG.md section of a version, without its heading."""
    m = re.search(r"^## \[%s\][^\n]*\n(.*?)(?=^## \[|\Z)" % re.escape(ver), read(CHANGELOG), re.M | re.S)
    if not m:
        die("no CHANGELOG.md section for " + ver)
    return m.group(1).strip()


def cmd_notes(ver=None):
    print(notes(ver or version()))


# ---------------------------------------------------------------- check

def toc_files():
    out = []
    for line in read(TOC).splitlines():
        line = line.strip()
        if line and not line.startswith("#"):
            out.append(line.replace("\\", "/"))
    return out


def cmd_check():
    problems = []
    ver = version()
    first = read(GUIDE).split("\n", 1)[0]
    if first != "# HuntMaster " + ver:
        problems.append("HuntMaster/README.md starts with %r, expected '# HuntMaster %s'" % (first, ver))
    released = changelog_versions()
    if not released or released[0] != ver:
        problems.append("CHANGELOG.md's newest release is %s, the TOC says %s" % (released[:1] or "none", ver))
    listed = toc_files()
    for f in listed:
        if not os.path.isfile(os.path.join(SRC, f)):
            problems.append("TOC lists %s, which does not exist" % f)
    for dirpath, _, files in os.walk(SRC):
        for f in files:
            rel = os.path.relpath(os.path.join(dirpath, f), SRC).replace(os.sep, "/")
            if f in JUNK:
                problems.append("stray file " + rel)
            elif rel.endswith(".lua") and rel not in listed:
                problems.append("%s is not in the TOC, so the game never loads it" % rel)
    if problems:
        die("check failed:\n  - " + "\n  - ".join(problems))
    say("check ok: version %s, %d files in the TOC" % (ver, len(listed)))


# ---------------------------------------------------------------- test

def python_with_lupa():
    exe = os.path.join(VENV, "Scripts" if os.name == "nt" else "bin", "python")
    try:  # CI installs lupa into the running interpreter
        import lupa  # noqa: F401
        return sys.executable
    except ImportError:
        pass
    if not os.path.exists(exe):
        say("creating .venv with lupa (one time)")
        subprocess.check_call([sys.executable, "-m", "venv", VENV])
        subprocess.check_call([exe, "-m", "pip", "install", "-q", "--disable-pip-version-check", "-r",
                               os.path.join(ROOT, "tests", "requirements.txt")])
    return exe


def run_tests(root):
    r = subprocess.run([python_with_lupa(), os.path.join(root, "tests", "run.py")],
                       cwd=root, capture_output=True, text=True)
    # Suites print colored chat lines; keep the summary readable.
    for line in r.stdout.splitlines():
        if not line.startswith("|c"):
            print("  " + line)
    if r.stderr.strip():
        print(r.stderr)
    return r.returncode == 0


def cmd_test():
    if not run_tests(ROOT):
        die("tests failed")
    say("tests passed")


# ---------------------------------------------------------------- build

def addon_files(base):
    out = []
    for dirpath, dirs, files in os.walk(base):
        dirs[:] = sorted(d for d in dirs if not d.startswith("."))
        for f in sorted(files):
            if f not in JUNK:
                out.append(os.path.relpath(os.path.join(dirpath, f), base).replace(os.sep, "/"))
    return out


def same_tree(a, b):
    fa, fb = addon_files(a), addon_files(b)
    if fa != fb:
        return False
    return all(filecmp.cmp(os.path.join(a, f), os.path.join(b, f), shallow=False) for f in fa)


def zip_path(ver=None):
    return os.path.join(DIST, "%s-%s.zip" % (ADDON, ver or version()))


def cmd_build():
    ver = version()
    os.makedirs(DIST, exist_ok=True)
    out = zip_path(ver)
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        for f in addon_files(SRC):
            z.write(os.path.join(SRC, f), ADDON + "/" + f)
    # The zip is what players get: unzip it, compare with the source, test the unzipped copy.
    with tempfile.TemporaryDirectory() as tmp:
        with zipfile.ZipFile(out) as z:
            z.extractall(tmp)
        if not same_tree(SRC, os.path.join(tmp, ADDON)):
            die("the zip does not match HuntMaster/")
        shutil.copytree(os.path.join(ROOT, "tests"), os.path.join(tmp, "tests"),
                        ignore=shutil.ignore_patterns("__pycache__"))
        if not run_tests(tmp):
            die("tests failed on the unzipped build")
    say("built %s (%d files, verified)" % (os.path.relpath(out, ROOT), len(addon_files(SRC))))
    return out


# ---------------------------------------------------------------- install

def addons_dir():
    path = os.environ.get("HUNTMASTER_ADDONS") or DEFAULT_ADDONS.get(sys.platform)
    if not path or not os.path.isdir(path):
        die("AddOns folder not found (%s). Set HUNTMASTER_ADDONS to your "
            "World of Warcraft/_forever_/Interface/AddOns folder." % path)
    return path


def toc_without_version(path):
    return VERSION_RE.sub("", read(path)) if os.path.isfile(path) else None


def cmd_install():
    ver = version()
    src_zip = zip_path(ver)
    if not os.path.isfile(src_zip):
        die("no build for %s: run 'hm.py build' first" % ver)
    target = os.path.join(addons_dir(), ADDON)
    restart = True
    if os.path.isdir(target):
        old_toc = os.path.join(target, ADDON + ".toc")
        old = VERSION_RE.search(read(old_toc)).group(1) if os.path.isfile(old_toc) else "unknown"
        stamp = datetime.datetime.now().strftime("%Y%m%d-%H%M%S")
        os.makedirs(BACKUPS, exist_ok=True)
        backup = os.path.join(BACKUPS, "%s-%s-%s" % (ADDON, old, stamp))
        shutil.copytree(target, backup)
        # New, removed or reordered files and TOC changes only load on a full restart.
        restart = (addon_files(target) != addon_files(SRC)
                   or toc_without_version(old_toc) != toc_without_version(TOC))
        shutil.rmtree(target)
        say("backed up installed %s to %s" % (old, os.path.relpath(backup, ROOT)))
        olds = sorted(d for d in os.listdir(BACKUPS) if d.startswith(ADDON + "-"))
        for d in olds[:-KEEP_BACKUPS]:
            shutil.rmtree(os.path.join(BACKUPS, d))
    with zipfile.ZipFile(src_zip) as z:
        z.extractall(os.path.dirname(target))
    if not same_tree(SRC, target):
        die("installed copy differs from HuntMaster/")
    say("installed %s to %s" % (ver, target))
    say("in game: " + ("RESTART the client (files or TOC changed; /reload is not enough)"
                       if restart else "/reload is enough"))


def cmd_deploy():
    cmd_check()
    cmd_test()
    cmd_build()
    cmd_install()


def main(argv):
    if not argv or argv[0] in ("-h", "--help", "help"):
        print(__doc__)
        return
    cmd, args = argv[0], argv[1:]
    if cmd == "version":
        print(version())
    elif cmd == "bump":
        if not args:
            die("bump takes patch, minor, major or X.Y.Z")
        cmd_bump(args[0], "--force" in args)
    elif cmd == "notes":
        cmd_notes(args[0] if args else None)
    elif cmd in ("check", "test", "build", "install", "deploy"):
        globals()["cmd_" + cmd]()
    else:
        die("unknown command %r (see hm.py --help)" % cmd)


if __name__ == "__main__":
    main(sys.argv[1:])
