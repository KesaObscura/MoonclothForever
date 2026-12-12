# Mooncloth Forever – Mooncloth cooldown reminder for WoW Forever

[![License: MIT](https://img.shields.io/github/license/KesaObscura/MoonclothForever)](LICENSE)

A glowing icon on **every character** as soon as Mooncloth is ready on one of your tailors.
It stays on screen until the Mooncloth is made. For **WoW Forever** (World of Warcraft: Forever,
"Classic+", client 1.60.1).

A chat line scrolls away and a popup gets closed before the raid. The icon stays: it shows the
tailor's name, and it goes out only when that tailor has made the Mooncloth.

## What it does

- **All your tailors, on all your characters.** Log in on a tailor once; from then on every
  character on the same game account and computer knows when that tailor's Mooncloth is ready.
- **A glowing icon with the tailor's name.** Several tailors ready: the first name and "+1", "+2".
- **Hover the icon** for the list of all tailors and the time each one still has to wait.
- **Out of the way in combat.** The icon hides when a fight starts and returns after it
  (can be switched off).
- **Hide for now.** Right-click hides the icon until the next login or reload. A tailor that
  becomes ready later shows it again.
- **Sound** when a tailor becomes ready while you play (off by default).
- **Move, resize, lock.** Drag it anywhere.
- English, Deutsch, Русский, Español, Français, Português, 한국어, 简体中文, 繁體中文.
- One small addon, no libraries, no settings window.

## Setup

1. Install with the CurseForge app, or unzip into `Interface/AddOns/` so that the folder is
   `Interface/AddOns/MoonclothForever`.
2. Log in once on each tailor that can make Mooncloth.
3. Type `/mcf`. Each tailor is listed with "Ready" or the time left. If a tailor is missing,
   open its Tailoring window once.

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
| `/mcf show` | Bring back an icon hidden by right-click |
| `/mcf reset` | Default position and size |
| `/mcf forget [name]` | Remove a character from the list. Without a name: this character, until it makes Mooncloth again |
| `/mcf help` | Show the commands |

## Good to know

- The list is shared by the characters of one game account on one computer. A second game
  account or a second computer keeps its own list.
- A tailor you deleted or that dropped Tailoring stays in the list until you remove it:
  `/mcf forget Name`.

## More addons for WoW Forever

- [Full Mana Forever](https://www.curseforge.com/wow/addons/full-mana-forever): the right mana potion at the right moment
- [Last Breath Forever](https://www.curseforge.com/wow/addons/last-breath-forever): how many seconds your target has left

Bugs and ideas: [issues](https://github.com/KesaObscura/MoonclothForever/issues). License: MIT.
