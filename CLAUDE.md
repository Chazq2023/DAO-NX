# DAO-NX

Static recompilation of *Dragon Age: Origins* (Xbox 360, title `454108C0`) for the Nintendo Switch. The plan and the
facts about the game are in [docs/plan.md](docs/plan.md).

## Rules

- **Nothing from the game is ever committed**: no game files, no generated C++, no converted shaders, no NRO.
  `.gitignore` covers them; never force-add. The disc image lives outside the repo at
  `/Users/charlie/Documents/Dragon Age - Origins /Dragon Age - Origins.iso` (note the trailing space in the folder).
- The extracted game goes to `assets/game_root/` (ignored).
- The reference port is Lazarus (Mass Effect 2) at `/Users/charlie/Documents/recomp/dao/reference/Lazarus`. Read it
  for how things are done; when code is taken from it, keep its GPL-3.0 and third-party notices.
- The build host is macOS (Intel, x86_64), not Windows + WSL as in Lazarus.
- **Every new piece of work starts on a new branch** off `main` (`git switch -c <topic>`); never commit straight to
  `main`. `main` only moves by merging a branch that builds.
- Only this repository is ever written to. Lazarus and any other reference repos are read-only: read and copy from
  them, never change them or run tools inside them.
- Everything is built on the player's own computer; the Switch only runs the result. Shader compilation may happen
  before the game starts (on the computer, or once on the console before play), never during play.

## Tools

- `python3 tools/xex_libs.py assets/game_root/default.xex`: XDK and import library versions from the XEX header.
- Lazarus's `tools/extract_iso.py` extracts the disc (`--xex-only` for just the program).
