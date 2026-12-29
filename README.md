# Mooncloth Forever – Mooncloth cooldown tracker addon for WoW Forever

[![Release](https://img.shields.io/github/v/release/KesaObscura/MoonclothForever)](https://github.com/KesaObscura/MoonclothForever/releases/latest)
[![CurseForge](https://img.shields.io/curseforge/dt/1876830?label=CurseForge)](https://www.curseforge.com/wow/addons/mooncloth-forever)
[![License: MIT](https://img.shields.io/github/license/KesaObscura/MoonclothForever)](LICENSE)

**Download:** [CurseForge](https://www.curseforge.com/wow/addons/mooncloth-forever) (CurseForge app) · [latest release on GitHub](https://github.com/KesaObscura/MoonclothForever/releases/latest)

A **Mooncloth cooldown tracker and reminder** for **World of Warcraft: Forever** (WoW Forever,
"Classic+", client 1.60.1). Mooncloth has a cooldown of about 4 days, easy to lose track of on an
alt. When one of your tailors can make it again, an icon with the tailor's name shows on
**whichever character you are playing**, at every login, until the Mooncloth is made or you
hide it. Type `/mcf` for the **Mooncloth timer** of every tailor.

**Install, log in once on each tailor, done.** No other addons, no settings window, 9 languages.

![Mooncloth is ready: the Tailoring window counts down the last seconds, and the icon with the tailor's name shows](docs/images/mooncloth-ready.gif)

**Good to know**

- **Free and open source** (MIT).
- **WoW Forever only** (client 1.60.1, also the 1.60.2 test server): not for Classic Era, Anniversary or retail.
- **Mooncloth only:** no other cooldowns, no other addons needed.
- **It only tells you:** it never makes the Mooncloth or does anything else for you.
- **Your tailor list stays on your computer**, one list per game account.

| Make it and it goes out | Out of the way in a fight |
|---|---|
| ![The tailor makes Mooncloth and the icon goes out at once](docs/images/mooncloth-made.gif) | ![The icon hides in a fight and comes back after it](docs/gallery/04_hides_in_combat.png) |
| **A timer for every tailor** | **Put it where you want** |
| ![Hover the icon: Ready or the time each tailor still has to wait](docs/gallery/02_mooncloth_timer.png) | ![Ctrl+drag it, size it from 50 to 200 percent, lock it](docs/gallery/05_move_and_size.png) |

## Features: Mooncloth reminder, CD timer, tailor list

- **All your tailors, on all your characters.** Log in once on each tailor; from then on every
  character on the same game account and computer shows when that tailor's Mooncloth is ready.
- **An icon with the tailor's name.** Several tailors ready: the first one's name and "+1", "+2".
- **Mooncloth timer.** Type `/mcf`, or hover or click the icon while it shows, for all tailors
  and the time each one still has to wait. Hovering Mooncloth Forever in the addon list at the
  minimap shows it too.
- **Out of the way in combat.** The icon hides when a fight starts and returns after it
  (can be switched off).
- **Hide for now.** Ctrl+right-click hides the icon, also after a login, until another tailor
  becomes ready, or the same one again after its next Mooncloth. `/mcf show` or a click on
  Mooncloth Forever in the addon list at the minimap brings it back sooner. After a login on the
  hidden tailor itself, one line in chat reminds you.
- **A line in chat** when a tailor becomes ready while you play, and a sound if you like (off by
  default); during a fight both wait until it is over.
- **Move, resize, lock.** Ctrl+drag it anywhere.
- English, Deutsch, Русский, Español, Français, Português, 한국어, 简体中文, 繁體中文
  (Mondstoff, Луноткань, Tela lunar, Étoffe lunaire, Lunatrama, 달빛 옷감, 月布).

## Install

With the [CurseForge app](https://www.curseforge.com/wow/addons/mooncloth-forever), or unzip the [release zip](https://github.com/KesaObscura/MoonclothForever/releases/latest) into
`World of Warcraft/_forever_/Interface/AddOns/` (folder `MoonclothForever`; take the release zip,
not GitHub's green Code > Download ZIP).

Then log in once on each tailor that can make Mooncloth, stay on it for a quarter of a minute and
type `/mcf`: each tailor is listed with "Ready" or the time left.

**Tested in the live game** on WoW Forever 1.60.1: a tailor and alts on one account, across logins,
reloads and a computer restart; the icon comes within a second of the end of the game's own countdown.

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
| `/mcf hide` | Hide the icon until another tailor becomes ready, or the same one again after its next Mooncloth (same as Ctrl+right-click) |
| `/mcf show` | Bring back a hidden icon |
| `/mcf reset` | Default position and size |
| `/mcf forget Name Surname` | Take a character off the list. It comes back when it makes Mooncloth again |
| `/mcf add` | Put the character you are playing back on the list (it must know Mooncloth) |
| `/mcf help` | Show the commands |

`test`, `lock`, `combat` and `sound` also take `on` or `off`, for example `/mcf sound on`.

## FAQ: Mooncloth cooldown in WoW Forever

- **How do I track the Mooncloth cooldown (CD) on my alts in WoW Forever?** Install Mooncloth Forever,
  log in once on each tailor. From then on every character of that
  game account shows an icon when one of the tailors is ready.
- **Does it track transmutes, the Salt Shaker or other profession cooldowns?** No. It is not a
  general profession cooldown tracker: it knows Mooncloth and nothing else.
- **Does it work in Classic Era, Anniversary or retail?** No. It is made for the WoW Forever
  client only (1.60.1, also the 1.60.2 test server).
- **Where did the icon go?** It hides during a fight (`/mcf combat`), after a Ctrl+right-click and
  when another addon hides it (`/mcf` says so, `/mcf show` brings it back). Once
  the Mooncloth is made it goes out until the next one is ready, unless another tailor is ready too.
- **I installed it and see nothing.** That is right as long as no tailor is ready. A line in chat
  tells you when a tailor is on the list, `/mcf` shows the list, `/mcf test` shows the icon.
- **Two game accounts or two computers?** Each keeps its own list. A tailor that made its
  Mooncloth on the other computer still shows as ready here until you log in on that tailor here.
  With two game windows of the same account open, the list follows the one you close last.
- **A tailor I deleted, renamed or moved is still listed.** `/mcf forget Name Surname` takes it off the list.
- **I took a tailor off the list by mistake.** Log in on it and type `/mcf add`. If that does not
  work, open its Tailoring window and type it again.
- **Why is my tailor not in the list?** Log in on that tailor and stay on it for a
  quarter of a minute. If it is still missing, open its Tailoring window once.
- **Does it make the Mooncloth for me?** No. It only tells you which tailor is ready.
- **A tailor shows a wrong time.** Log in on it and wait a quarter of a minute: the time is
  read again at every login. Does it still show a wait although it can make Mooncloth? On that tailor type
  `/mcf forget Name Surname`, then `/mcf add`.

## Updates

The CurseForge app keeps the addon up to date for you. On GitHub, **Watch → Custom → Releases**
tells you about every new version. What changed: [Releases](https://github.com/KesaObscura/MoonclothForever/releases)
or [CHANGELOG.md](CHANGELOG.md).

## Bugs, ideas and translations

Something wrong or missing? Open an [issue on GitHub](https://github.com/KesaObscura/MoonclothForever/issues)
or comment on [CurseForge](https://www.curseforge.com/wow/addons/mooncloth-forever), whichever you
prefer. Please add:

- the version (hover the icon, or show it with `/mcf test`),
- what `/mcf` lists,
- the error line from the chat, if there was one,
- what you expected instead.

Playing in German, Russian, Spanish, French, Portuguese, Korean or Chinese and a text reads oddly?
Tell us the better words.

## More addons by the same author

Also for WoW Forever:

- [Full Mana Forever](https://www.curseforge.com/wow/addons/full-mana-forever): never waste a mana potion: the right potion, rune, mana gem or mana spell lights up when it fits your missing mana.
- [Last Breath Forever](https://www.curseforge.com/wow/addons/last-breath-forever): time to die (TTD): about how many seconds your target, your focus and every enemy have left, live in combat, also beside their nameplates.

For WoW video makers:

- [VertiCrop](https://www.curseforge.com/wow/addons/verticrop): a 9:16 crop frame with YouTube Shorts, TikTok and Instagram Reels safe zones, to lay out your UI before you record vertical video; also on WoW Forever.

## License

[MIT](LICENSE)
