#!/usr/bin/env python3
"""Upload a HuntMaster build to CurseForge (used by .github/workflows/release.yml).

    python3 scripts/curseforge.py version            the CurseForge game version for the TOC
    python3 scripts/curseforge.py upload ZIP         upload ZIP as a Release file
    python3 scripts/curseforge.py upload ZIP --dry-run   print what would be sent
    python3 scripts/curseforge.py upload ZIP --since 3.3.2   the changelog of every version after 3.3.2

The API token comes from $CF_API_KEY and the project from $CF_PROJECT_ID. The game version
is looked up each time: the TOC's "## Interface: 16001" is client 1.60.1, which must be a
version of CurseForge's WoW Forever type. Nothing is uploaded when it is not listed.
The changelog is that version's CHANGELOG.md section. Only the standard library is used.
"""
import json
import os
import re
import sys
import urllib.error
import urllib.request
import uuid

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hm  # noqa: E402

API = "https://wow.curseforge.com/api"
AGENT = "HuntMaster-release/1.0"
GAME_TYPE = re.compile(r"forever", re.I)


def die(msg):
    print("curseforge: " + msg, file=sys.stderr)
    sys.exit(1)


def token():
    t = os.environ.get("CF_API_KEY", "").strip()
    if not t:
        die("CF_API_KEY is not set")
    return t


def request(path, data=None, headers=None):
    h = {"X-Api-Token": token(), "User-Agent": AGENT}
    h.update(headers or {})
    req = urllib.request.Request(API + path, data=data, headers=h, method="POST" if data else "GET")
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            return json.loads(r.read().decode("utf-8") or "null")
    except urllib.error.HTTPError as e:
        # CurseForge echoes a bad token back: never print it.
        text = e.read().decode("utf-8", "replace")[:500].replace(token(), "***")
        die("%s %s: HTTP %d %s" % ("POST" if data else "GET", path, e.code, text))
    except urllib.error.URLError as e:
        die("%s: %s" % (path, e.reason))


def clients():
    """Client versions from the TOC: Interface 16001 -> "1.60.1"."""
    m = re.search(r"^## Interface:\s*([\d, ]+)$", hm.read(hm.TOC), re.M)
    if not m:
        die("no ## Interface line in the TOC")
    out = []
    for i in (int(x) for x in m.group(1).replace(" ", "").split(",") if x):
        out.append("%d.%d.%d" % (i // 10000, i // 100 % 100, i % 100))
    return out


def pick(types, versions, wanted):
    """The game version ids of the Forever type whose names are the wanted clients."""
    forever = [t for t in types if GAME_TYPE.search(t.get("name", "")) or GAME_TYPE.search(t.get("slug", ""))]
    if not forever:
        die("CurseForge lists no WoW Forever game version type. Types: " + ", ".join(sorted(t.get("name", "?") for t in types)))
    ids = {t["id"] for t in forever}
    listed = [v for v in versions if v.get("gameVersionTypeID") in ids]
    found = [v["id"] for v in listed if v.get("name") in wanted]
    if len(found) != len(wanted):
        die("CurseForge has no WoW Forever version %s yet. Listed: %s"
            % (", ".join(wanted), ", ".join(sorted(v.get("name", "?") for v in listed)) or "none"))
    return found


def game_versions():
    wanted = clients()
    ids = pick(request("/game/version-types"), request("/game/versions"), wanted)
    print("curseforge: WoW Forever %s is game version %s" % (", ".join(wanted), ", ".join(map(str, ids))))
    return ids


def key(v):
    return tuple(int(x) for x in v.split("."))


def changelog(ver, since=None):
    """This version's notes, or every version after `since` up to it, newest first."""
    if not since:
        return hm.notes(ver)
    if not re.match(r"^\d+\.\d+\.\d+$", since):
        die("--since needs a version such as 3.3.2")
    listed = re.findall(r"^## \[(\d+\.\d+\.\d+)\]", hm.read(hm.CHANGELOG), re.M)
    picked = [v for v in listed if key(since) < key(v) <= key(ver)]
    if not picked:
        die("no CHANGELOG.md versions after " + since)
    return "Changes since %s.\n\n" % since + "\n\n".join("## %s\n\n%s" % (v, hm.notes(v)) for v in picked)


def metadata(ver, ids, since=None):
    return {"displayName": "HuntMaster " + ver, "releaseType": "release", "gameVersions": ids,
            "changelog": changelog(ver, since), "changelogType": "markdown"}


def multipart(meta, path):
    boundary = uuid.uuid4().hex
    with open(path, "rb") as f:
        blob = f.read()
    parts = [
        b"--" + boundary.encode() + b"\r\nContent-Disposition: form-data; name=\"metadata\"\r\n"
        b"Content-Type: application/json\r\n\r\n" + json.dumps(meta).encode("utf-8") + b"\r\n",
        b"--" + boundary.encode() + b"\r\nContent-Disposition: form-data; name=\"file\"; filename=\""
        + os.path.basename(path).encode() + b"\"\r\nContent-Type: application/zip\r\n\r\n" + blob + b"\r\n",
        b"--" + boundary.encode() + b"--\r\n",
    ]
    return b"".join(parts), "multipart/form-data; boundary=" + boundary


def upload(path, dry, since=None):
    ver = hm.version()
    if not os.path.basename(path) == "HuntMaster-%s.zip" % ver:
        die("%s is not the build of the TOC version %s" % (path, ver))
    if not os.path.isfile(path):
        die("no file " + path)
    project = os.environ.get("CF_PROJECT_ID", "").strip()
    if not project.isdigit():
        die("CF_PROJECT_ID is not set")
    ids = [0] if dry else game_versions()
    meta = metadata(ver, ids, since)
    if dry:
        print(json.dumps(meta, indent=2))
        print("curseforge: dry run, would upload %s to project %s" % (path, project))
        return
    body, kind = multipart(meta, path)
    r = request("/projects/%s/upload-file" % project, body, {"Content-Type": kind})
    print("curseforge: uploaded %s as file %s" % (os.path.basename(path), (r or {}).get("id", "?")))


def main(argv):
    if argv[:1] == ["version"]:
        game_versions()
    elif argv[:1] == ["upload"] and len(argv) >= 2:
        rest = argv[2:]
        since = rest[rest.index("--since") + 1] if "--since" in rest and rest.index("--since") + 1 < len(rest) else None
        if "--since" in rest and not since:
            die("--since needs a version")
        upload(argv[1], "--dry-run" in rest, since)
    else:
        print(__doc__)
        sys.exit(2)


if __name__ == "__main__":
    main(sys.argv[1:])
