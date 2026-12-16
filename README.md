# Mooncloth Forever – Mooncloth cooldown tracker addon for WoW Forever

[![Release](https://img.shields.io/github/v/release/KesaObscura/MoonclothForever)](https://github.com/KesaObscura/MoonclothForever/releases/latest)
[![CurseForge](https://img.shields.io/curseforge/dt/1876830?label=CurseForge)](https://www.curseforge.com/wow/addons/mooncloth-forever)
[![License: MIT](https://img.shields.io/github/license/KesaObscura/MoonclothForever)](LICENSE)

**Download:** [CurseForge](https://www.curseforge.com/wow/addons/mooncloth-forever) (CurseForge app) · [latest release on GitHub](https://github.com/KesaObscura/MoonclothForever/releases/latest)

An addon for **World of Warcraft: Forever** (WoW Forever, "Classic+", client 1.60.1): a
**Mooncloth cooldown tracker** for all your tailors. When Mooncloth is ready on one of them, an
icon with the tailor's name shows on **whichever character you are playing**, alts included, and
it comes back at every login until that tailor has made the Mooncloth. Type `/mcf`, or hover
the icon while it shows, for the **Mooncloth timer** of every tailor. One small Tailoring addon: no other addons needed, no
settings window.

![Mooncloth is ready: the Tailoring window counts down the last seconds, and the icon with the tailor's name shows](docs/images/mooncloth-ready.gif)

*Also for WoW Forever, by the same author: [Full Mana Forever](https://www.curseforge.com/wow/addons/full-mana-forever) (never waste a mana potion) and [Last Breath Forever](https://www.curseforge.com/wow/addons/last-breath-forever) (time to die for your target and every enemy).*

| Make it and it goes out | Out of the way in a fight |
|---|---|
| ![The tailor makes Mooncloth and the icon goes out at once](docs/images/mooncloth-made.gif) | ![The icon hides in a fight and comes back after it](docs/gallery/04_hides_in_combat.png) |
| **A timer for every tailor** | **Put it where you want** |
| ![Hover the icon: Ready or the time each tailor still has to wait](docs/gallery/02_mooncloth_timer.png) | ![Ctrl+drag it, size it from 50 to 200 percent, lock it](docs/gallery/05_move_and_size.png) |

## Mooncloth cooldown on every character: what it does

- **All your tailors, on all your characters.** Log in once on each tailor; from then on every
  character on the same game account and computer shows when that tailor's Mooncloth is ready.
- **An icon with the tailor's name.** Several tailors ready: the first one's name and "+1", "+2".
- **Mooncloth timer.** Type `/mcf`, or hover or click the icon while it shows, for all tailors
  and the time each one still has to wait. Hovering Mooncloth Forever in the addon list at the
  minimap shows it too.
- **Out of the way in combat.** The icon hides when a fight starts and returns after it
  (can be switched off).
- **Hide for now.** Ctrl+right-click hides the icon until the next login or reload. A tailor that
  becomes ready later shows it again, and so does a click on Mooncloth Forever in the addon list
  at the minimap.
- **Sound** when a tailor becomes ready while you play (off by default).
- **Move, resize, lock.** Ctrl+drag it anywhere.
- English, Deutsch, Русский, Español, Français, Português, 한국어, 简体中文, 繁體中文
  (Mondstoff, Луноткань, Tela lunar, Étoffe lunaire, Tecido Lunar, 달빛 옷감, 月布).

## Install

With the [CurseForge app](https://www.curseforge.com/wow/addons/mooncloth-forever), or unzip the [release zip](https://github.com/KesaObscura/MoonclothForever/releases/latest) into
`World of Warcraft/_forever_/Interface/AddOns/` (folder `MoonclothForever`; take the release zip,
not GitHub's green Code > Download ZIP).

Then log in once on each tailor that can make Mooncloth and
type `/mcf`: each tailor is listed with "Ready" or the time left.

## Commands

`/mcf` or `/mooncloth`:

| Command | What it does |
|---|---|
| `/mcf` | List your tailors and their Mooncloth cooldowns |
| `/mcf test` | Show the icon to place it; again to end the test |
| `/mcf scale 50-200` | Icon size in percent |
| `/mcf lock` | Lock or unlock the position |
| `/mcf combat` | Hide in combat, on or off (default: on) |
| `/mcf sound` | Sound when a tailor becomes ready, on or off (default: off) |
| `/mcf hide` | Hide the icon until the next login or reload, or until another tailor is ready (same as Ctrl+right-click) |
| `/mcf show` | Bring back a hidden icon |
| `/mcf reset` | Default position and size |
| `/mcf forget Name Surname` | Take a character off the list. It comes back when it makes Mooncloth again |
| `/mcf add` | Put the character you are playing back on the list (it must know Mooncloth) |
| `/mcf help` | Show the commands |

`lock`, `combat` and `sound` also take `on` or `off`, for example `/mcf sound on`.

## FAQ: Mooncloth cooldown in WoW Forever

- **How do I track the Mooncloth cooldown on my alts in WoW Forever?** Install Mooncloth Forever,
  log in once on each tailor. From then on every character of that
  game account shows an icon when one of the tailors is ready.
- **Does it track transmutes, the Salt Shaker or other profession cooldowns?** No. It is not a
  general profession cooldown tracker: it knows Mooncloth and nothing else.
- **Does it work in Classic Era, Anniversary or retail?** No. It is made for the WoW Forever
  client (1.60.1) only.
- **Where did the icon go?** It hides during a fight (`/mcf combat`) and after a Ctrl+right-click
  (`/mcf show` brings it back). It goes out for good when the Mooncloth is made.
- **I installed it and see nothing.** That is right as long as no tailor is ready. `/mcf` shows
  what it knows, `/mcf test` shows the icon.
- **Two game accounts or two computers?** Each keeps its own list. A tailor that made its
  Mooncloth on the other computer still shows as ready here until you log in on that tailor here.
  With two game windows of the same account open, the list follows the one you close last.
- **A tailor I deleted, renamed or moved is still listed.** `/mcf forget Name Surname` takes it off the list.
- **I took a tailor off the list by mistake.** Log in on it and type `/mcf add`.
- **A tailor shows a wrong time.** Log in on it: the time is read again at every login.

## More Forever addons

- [Full Mana Forever](https://www.curseforge.com/wow/addons/full-mana-forever): never waste a mana potion in WoW Forever: the right potion, rune, mana gem or mana spell lights up when it fits your missing mana.
- [Last Breath Forever](https://www.curseforge.com/wow/addons/last-breath-forever): time to die (TTD) for WoW Forever: about how many seconds your target, your focus and every enemy have left, live in combat, also beside their nameplates.
- [VertiCrop](https://www.curseforge.com/wow/addons/verticrop): 9:16 crop frame with YouTube Shorts, TikTok and Instagram Reels safe zones in WoW, also on WoW Forever: lay out your UI for vertical video before you record.

## Bug reports and ideas

[Issues on GitHub](https://github.com/KesaObscura/MoonclothForever/issues). Please add what `/mcf`
lists and what you expected.

## License

[MIT](LICENSE)
