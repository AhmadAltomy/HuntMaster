"""Run HuntMaster's Lua 5.1 simulations, each in a fresh interpreter.

The suites load the addon's files in TOC order against stubbed game APIs, so the
whole addon runs without the game. Needs lupa (pip install -r tests/requirements.txt).
Run from anywhere: python tests/run.py
"""
import os
import sys

from lupa.lua51 import LuaRuntime

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SUITES = ("tests/hunt.lua", "tests/features.lua")


def main():
    os.chdir(ROOT)
    failed = 0
    for path in SUITES:
        lua = LuaRuntime()
        try:
            lua.execute('dofile("%s")' % path)
        except Exception as e:  # a failed assert surfaces as a LuaError
            failed += 1
            lua.execute("io.stdout:flush()")
            print("FAIL: %s\n%s" % (path, e), flush=True)
        lua.execute("io.stdout:flush()")
    print("%d of %d suites passed" % (len(SUITES) - failed, len(SUITES)), flush=True)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
