# Working on Mooncloth Forever

WoW: Forever addon (client 1.60.1, interface 16001): a glowing icon on every character when
Mooncloth is ready on one of the account's tailors. Plain Lua 5.1, no libraries.
Files load in TOC order: Locale.lua (9 languages) -> Core.lua (cooldown, icon, commands).
Saved: `MoonclothForeverDB` (account-wide): `v`, `chars["Name Surname-Realm"]` = {readyAt, name, realm,
ignored, book, gone}, `pos` = {x, y}, `scale`, `locked`, `combat`, `sound`, `seen`.

**Meant to stay small:** no settings window, no new features without the owner.

## Rules

- **This repository is public and holds only what the addon needs.** Notes, decisions, tools and
  drafts live in the owner's private repository; **before any work, ask the owner for it and read
  its Mooncloth notes**. Write findings there, never here. Code comments say what the code does, briefly.
- **Texts for players say what a thing does and when, never how it is done**: tooltips,
  changelog, CurseForge and README carry no word about the game calls behind a feature, and no
  promise the addon does not keep (a test checks the common ones).
- **Public repository: nothing personal.** No session links, no `Co-Authored-By:` trailers, no
  e-mail addresses, no other players' names in commits, PR texts, code, docs or images. Commit messages
  describe the change only.
- Other addons: ideas only, never code.
- `icon.tga` is generated outside this repository; never edit it by hand. The reminder icon on
  screen stays the game's Mooncloth icon, so players know it at a glance.
- Every user-visible text in all 9 locale tables (esMX uses esES, ptPT uses ptBR); the icon, the
  only control, keeps its tooltip.
  There is no settings window; every command is covered by `tests/run.lua`.
- Run the tests after every change: `lua5.1 tests/run.lua` must end with `0 failed`.
- After every change, hand the owner a test zip built from the committed state:
  `git archive --format=zip --prefix=MoonclothForever/ -o MoonclothForever-<version>-<hash>.zip HEAD`
  (`.gitattributes` leaves out tests and repository files; Git writes the commit into `Core.lua`, `ns.BUILD`).
- Keep in sync on every user-visible change: `CHANGELOG.md` (headings `**Mooncloth Forever
  X.Y.Z**`), `README.md` and `CURSEFORGE.md` (features, commands; `CURSEFORGE.md` is pasted whole
  into the CurseForge description), the `## Notes` lines of the toc, the version in
  `MoonclothForever.toc` and `ns.VERSION` in `Core.lua` (a test checks both).
- New game version: `## Interface:` in the toc and the same number in `tests/run.lua`, the client
  version in this file (twice), in `README.md` and in `CURSEFORGE.md`, the addon version (toc, `Core.lua`), a changelog line, tests,
  zip. Before that, read the private notes: the game calls the addon relies on are listed there.
- Work on the session branch; `main` changes only through a PR the owner merges with **Squash
  and merge**; no PR unless the owner asks; after the merge reset the session branch to `main`.
  Commit author `Claude <noreply@anthropic.com>`; never rewrite the history of `main`.
- Releases: the owner uploads to CurseForge by hand (Release, game version 1.60.1) and creates
  the GitHub tag `vX.Y.Z` (not a pre-release); zip `MoonclothForever-X.Y.Z.zip` (no hash); title
  "Mooncloth Forever X.Y.Z – WoW Forever Mooncloth cooldown addon"; body = two-line pitch,
  install line, the changelog, bug-report link.
