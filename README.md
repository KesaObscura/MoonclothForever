# Mooncloth Forever – Mooncloth cooldown reminder for WoW Forever

[![License: MIT](https://img.shields.io/github/license/KesaObscura/MoonclothForever)](LICENSE)

**Mooncloth cooldown tracker for all your tailors and alts.** A glowing icon appears on **every
character** as soon as Mooncloth is ready on one of your tailors, with the tailor's name under it.
For **WoW Forever** (World of Warcraft: Forever, "Classic+").

A chat line scrolls away and a popup gets closed before the raid. The icon comes back after
every fight and every login until that tailor has made the Mooncloth.

## What it does

- **All your tailors, on all your characters.** Every character on the same game account and
  computer knows when a tailor's Mooncloth cooldown is over.
- **A glowing icon with the tailor's name.** Several tailors ready: the first name and "+1", "+2".
- **Hover the icon** for the list of all tailors and the time each one still has to wait.
  Click it for the same list in chat.
- **Out of the way in combat.** The icon hides when a fight starts and returns after it
  (can be switched off).
- **Hide for now.** Right-click hides the icon until the next login or reload. A tailor that
  becomes ready later shows it again.
- **Sound** when a tailor becomes ready while you play (off by default).
- **Move, resize, lock.** Drag it anywhere.
- English, Deutsch, Русский, Español, Français, Português, 한국어, 简体中文, 繁體中文.
- One small addon, no libraries, no settings window.

## Setup

1. Install with the CurseForge app, or download the zip of the
   [latest release](https://github.com/KesaObscura/MoonclothForever/releases/latest) and unzip it
   into `Interface/AddOns/` so that the folder is `Interface/AddOns/MoonclothForever`.
   (GitHub's green "Code > Download ZIP" button gives a folder the game does not load.)
2. Log in once on each tailor that can make Mooncloth and open its Tailoring window once.
3. Type `/mcf`. Each tailor is listed with "Ready" or the time left.
4. `/mcf test` shows the icon so you can drag it where you want it.

## Commands

`/mcf` or `/mooncloth`:

| Command | What it does |
|---|---|
| `/mcf` | List your tailors and their cooldowns |
| `/mcf test` | Show the icon to place it; again to end the test |
| `/mcf scale 50-200` | Icon size in percent |
| `/mcf lock` | Lock or unlock the position |
| `/mcf combat` | Hide in combat, on or off (default: on) |
| `/mcf sound` | Sound when a tailor becomes ready, on or off (default: off) |
| `/mcf hide` | Hide the icon until the next login or reload (same as right-click) |
| `/mcf show` | Bring back a hidden icon |
| `/mcf reset` | Default position and size |
| `/mcf forget Name` | Remove a character from the list. Your current character stays away until it makes Mooncloth again |
| `/mcf help` | Show the commands |

`lock`, `combat` and `sound` also take `on` or `off`, for example `/mcf sound on`.

## Good to know

- The list is shared by the characters of one game account on one computer. A second game
  account or a second computer keeps its own list.
- A tailor you deleted, renamed or moved stays in the list until you remove it:
  `/mcf forget Name`. A character that gives up Tailoring is removed the next time you log in on it.
- With two game windows of the same account open, the list follows the one you close last.
  If a tailor then shows a wrong time, log in on it once.
- A tailor's time is updated when you log in on that tailor. If it looks wrong, open its
  Tailoring window.

## FAQ

**How do I track the Mooncloth cooldown on my alts?** Log in on each tailor once. From then on
the icon appears on whatever character you play.

**Does it track transmutes or other profession cooldowns?** No. It does one thing: Mooncloth.

**I installed it and see nothing.** That is right as long as no tailor is ready. `/mcf` shows
what it knows, `/mcf test` shows the icon.

## More addons for WoW Forever

- [Full Mana Forever](https://www.curseforge.com/wow/addons/full-mana-forever): the right mana potion at the right moment
- [Last Breath Forever](https://www.curseforge.com/wow/addons/last-breath-forever): how many seconds your target has left

Bugs and ideas: [issues](https://github.com/KesaObscura/MoonclothForever/issues). License: MIT.
