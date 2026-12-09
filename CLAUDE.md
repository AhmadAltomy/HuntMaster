# HuntMaster: notes for Claude Code

HuntMaster is a public World of Warcraft: Forever addon (Lua 5.1, Interface 16001, Mainline API). The addon ships from `HuntMaster/`. Everything else is tooling, tests and docs.

## Skills: use them

- **huntmaster-dev**: before changing anything in `HuntMaster/` or `tests/`. It covers where code lives, conventions, product and UI rules, and how to test.
- **wow-lua**: when writing Lua or calling a game API. It covers Lua 5.1 limits, the Forever API, secret values, taint, and where to verify an API.
- **huntmaster-release**: after every change to `HuntMaster/`. It covers choosing the version bump, the CHANGELOG, and deploying to the local game.

## Commands

```sh
python3 scripts/hm.py test       # Lua simulations of the whole addon (creates .venv with lupa once)
python3 scripts/hm.py check      # TOC, guide and CHANGELOG versions agree; TOC lists every Lua file
python3 scripts/hm.py bump patch|minor|major
python3 scripts/hm.py deploy     # check + test + build dist/HuntMaster-X.Y.Z.zip + back up + install
```

## Rules

- Never commit, push, tag or create GitHub releases unless the user asks. The user commits.
- The repo is public. Never put personal data in it: emails, account or character names, realms, local home paths, `WTF/` save contents. Test fixtures use made-up names.
- Propose UI redesigns as options for the user to choose before building them. Small, clearly specified changes can be built directly.
- After a change to `HuntMaster/`, bump the version and deploy it to the game, as the huntmaster-release skill describes. Then tell the user whether `/reload` is enough or a client restart is needed, and what to check in game.
