# Working on Mooncloth Forever

WoW: Forever addon (client 1.60.1, interface 16001): a glowing icon on every character when
Mooncloth is ready on one of the account's tailors. Plain Lua 5.1, no libraries. Part of the
Forever series (Full Mana Forever, Last Breath Forever; same owner, same rules).
Files load in TOC order: Locale.lua (9 languages) -> Core.lua (cooldown, icon, commands).
Saved: `MoonclothForeverDB` (account-wide): `chars["Name-Realm"]` = {readyAt, name, realm,
ignored}, `pos`, `scale`, `locked`, `combat`, `sound`, `spell`, `live`.

**Meant to stay small** (owner, 12 Dec): made once, then only the interface number and the
version change for a new game version. No settings window, no new features without the owner.

## Rules

- **No technical notes in this repository**: what was found out about the game, test results,
  the owner's decisions and store text drafts live in the owner's private repository (folder
  `MoonclothForever/`, file `MCF-CLAUDE.md`). **Before any work, attach that repository (ask the
  owner if it is not in the session) and read it**; write new findings there, never here. Code
  comments say what the code does, briefly.
- **Texts for players say what a thing does and when, never how it is done**: tooltips,
  changelog, CurseForge and README carry no word about the game calls behind a feature (a test
  checks the common ones).
- **Public repository: nothing personal.** No session links, no `Co-Authored-By:` trailers, no
  e-mail addresses, no player names in commits, PR texts, code or docs.
- Every user-visible text in all 9 locale tables (esMX uses esES); the icon keeps its tooltip.
- Run the tests after every change: `lua5.1 tests/run.lua` must end with `0 failed`.
- After every change, hand the owner a test zip built from the committed state:
  `git archive --format=zip --prefix=MoonclothForever/ -o MoonclothForever-<version>-<hash>.zip HEAD -- . ':!tests' ':!docs' ':!.gitignore' ':!.github' ':!.pkgmeta' ':!.gitattributes' ':!CURSEFORGE.md' ':!CLAUDE.md'`
  (Git writes the commit into `Core.lua`, `ns.BUILD`.)
- Keep in sync on every user-visible change: `CHANGELOG.md` (headings `**Mooncloth Forever
  X.Y.Z**`), `README.md` and `CURSEFORGE.md` (features, commands), the version in
  `MoonclothForever.toc` and `ns.VERSION` in `Core.lua` (a test checks both).
- New game version: `## Interface:` in the toc, version, changelog line, tests, zip. Nothing else.
- Work on the session branch; `main` changes only through a PR the owner merges with **Squash
  and merge**; no PR unless the owner asks. Commit author `Claude <noreply@anthropic.com>`;
  never rewrite the history of `main`.
- Releases: the owner uploads to CurseForge by hand (Release, game version 1.60.1) and creates
  the GitHub tag `vX.Y.Z`; zip `MoonclothForever-X.Y.Z.zip` (no hash).
