**Mooncloth cooldown tracker and reminder for World of Warcraft: Forever (WoW Forever, Classic+): when one of your tailors can make Mooncloth again, you see it on whatever character you are playing.**

Mooncloth has a cooldown of about 4 days, easy to lose track of on an alt you rarely log in. Mooncloth Forever shows an icon with the tailor's name on any character of your account, alts included, until the Mooncloth is made or you hide it. Type `/mcf` for every tailor with "Ready" or the time left.

**Install, log in once on each tailor, done.** No setup, no settings window, 9 languages.

![Mooncloth is ready: the Tailoring window counts down the last seconds, and the icon with the tailor's name shows](https://raw.githubusercontent.com/KesaObscura/MoonclothForever/main/docs/images/mooncloth-ready.gif)

**Good to know**

- **Free and open source** (MIT): the whole addon is on [GitHub](https://github.com/KesaObscura/MoonclothForever).
- **WoW Forever only** (client 1.60.1, also the 1.60.2 test server): not for Classic Era, Anniversary or retail.
- **Mooncloth only:** no other cooldowns, no other addons needed.
- **It only tells you:** it never makes the Mooncloth or does anything else for you.
- **Your tailor list stays on your computer**, one list per game account.

## Quick start: Mooncloth cooldown on every character

1. Log in once on each tailor that can make Mooncloth and stay on it for a quarter of a minute.
2. Play any character of the same game account on the same computer.
3. When a tailor is ready, the icon appears with its name. Make the Mooncloth and it goes out.
4. Type `/mcf`, or hover the icon while it shows, for all your tailors and the time each one still has to wait.

## Features: Mooncloth reminder, CD timer, tailor list

- **All your tailors, on all your characters** of the same game account and computer
- **An icon with the tailor's name**; "+1", "+2" when several tailors are ready
- **Mooncloth timer per tailor:** type `/mcf`, or hover or click the icon while it shows, for "Ready" or the time left; hovering Mooncloth Forever in the addon list at the minimap shows it too
- **Hides in combat** and returns after the fight (can be switched off)
- **Ctrl+right-click** hides it, also after a login, until another tailor becomes ready, or the same one again after its next Mooncloth; `/mcf show` or a click on Mooncloth Forever in the addon list at the minimap brings it back sooner. After a login on the hidden tailor itself, one line in chat reminds you
- **A line in chat** when a tailor becomes ready while you play, and a sound if you like; during a fight both wait until it is over
- **Ctrl+drag, resize, lock**
- **9 languages:** English, Deutsch, Русский, Español, Français, Português, 한국어, 简体中文, 繁體中文
- **In your language:** Mondstoff, Луноткань, Tela lunar, Étoffe lunaire, Lunatrama, 달빛 옷감, 月布
- One small addon: no other addons needed, no settings window

| Make it and it goes out | Out of the way in a fight |
|---|---|
| ![The tailor makes Mooncloth and the icon goes out at once](https://raw.githubusercontent.com/KesaObscura/MoonclothForever/main/docs/images/mooncloth-made.gif) | ![The icon hides in a fight and comes back after it](https://raw.githubusercontent.com/KesaObscura/MoonclothForever/main/docs/gallery/04_hides_in_combat.png) |
| **A timer for every tailor** | **Put it where you want** |
| ![Hover the icon: Ready or the time each tailor still has to wait](https://raw.githubusercontent.com/KesaObscura/MoonclothForever/main/docs/gallery/02_mooncloth_timer.png) | ![Ctrl+drag it, size it from 50 to 200 percent, lock it](https://raw.githubusercontent.com/KesaObscura/MoonclothForever/main/docs/gallery/05_move_and_size.png) |

## Commands (`/mcf` or `/mooncloth`)

- `/mcf` - list your tailors and their Mooncloth cooldowns
- `/mcf test` - show the icon to place it; again to end the test
- `/mcf scale 50-200` - icon size in percent
- `/mcf lock` - lock or unlock the position
- `/mcf combat` - hide in combat, on or off (default: on)
- `/mcf sound` - sound when ready, on or off (default: off)
- `/mcf hide` - hide the icon until another tailor becomes ready, or the same one again after its next Mooncloth (same as Ctrl+right-click)
- `/mcf show` - bring back a hidden icon
- `/mcf reset` - default position and size
- `/mcf forget Name Surname` - take a character off the list; it comes back when it makes Mooncloth again
- `/mcf add` - put the character you are playing back on the list (it must know Mooncloth)
- `/mcf help` - show the commands

`test`, `lock`, `combat` and `sound` also take `on` or `off`, for example `/mcf sound on`.

## FAQ: Mooncloth cooldown in WoW Forever

- **How do I track the Mooncloth cooldown (CD) on my alts in WoW Forever?** Install Mooncloth Forever, log in once on each tailor. From then on the Mooncloth cooldown is account-wide: every character of that game account shows an icon when one of the tailors is ready.
- **Is there a Mooncloth timer?** Yes: type `/mcf`, or hover the icon while it shows. Each tailor is listed with "Ready" or the time left.
- **Does it track transmutes, the Salt Shaker or other profession cooldowns?** No. Mooncloth Forever is not a general profession cooldown tracker: it knows Mooncloth and nothing else. That is why it needs no setup and no window.
- **Does it work in Classic Era, Anniversary or retail?** No. It is made for the WoW Forever client only (1.60.1, also the 1.60.2 test server).
- **Why is my tailor not in the list?** Log in on that tailor and stay on it for a quarter of a minute. If it is still missing, open its Tailoring window once.
- **I installed it and see nothing.** That is right as long as no tailor is ready. A line in chat tells you when a tailor is on the list, `/mcf` shows the list, `/mcf test` shows the icon.
- **Where did the icon go?** It hides during a fight (switch that off with `/mcf combat`), after a Ctrl+right-click and when another addon hides it (`/mcf` says so, `/mcf show` brings it back). Once the Mooncloth is made it goes out until the next one is ready, unless another tailor is ready too.
- **Does it work across two game accounts or two computers?** No. Each game account on each computer keeps its own list. A tailor that made its Mooncloth on the other computer still shows as ready here until you log in on that tailor here. With two game windows of the same account open, the list follows the one you close last.
- **A tailor I deleted, renamed or moved is still listed.** `/mcf forget Name Surname` takes it off the list.
- **I took a tailor off the list by mistake.** Log in on it and type `/mcf add`. If that does not work, open its Tailoring window and type it again.
- **A tailor shows a wrong time.** Log in on it and wait a quarter of a minute: the time is read again at every login. Does it still show a wait although it can make Mooncloth? On that tailor type `/mcf forget Name Surname`, then `/mcf add`.
- **Does it make the Mooncloth for me?** No. It only tells you which tailor is ready.

## Tested so far

- **In the live game** on WoW Forever 1.60.1: a tailor and alts on one account, across logins, reloads and a computer restart.
- **On the 1.60.2 test server (PTR):** loads without being marked out of date; the list and the icon work as on 1.60.1.
- **The ready moment, live:** the icon comes within a second of the end of the game's own countdown, with its flash, sound and chat line; it hides in a fight and comes back after it, and goes out the moment the Mooncloth is made.
- The icon, its tooltip, test mode, dragging, sizing and locking, with the Russian and the English game client.
- An icon hidden by another addon stays hidden, also after a fight, until `/mcf show`; a tailor once saved without its surname shows only once.
- A tailor with a wrong wait set right with `/mcf forget Name Surname` and `/mcf add`; the tailor's name stays readable at the edges of the screen; the icon comes back after a fight once another addon has hidden and shown it.

## Updates

The CurseForge app keeps the addon up to date for you. What changed in each version: the Files tab here, or [Releases on GitHub](https://github.com/KesaObscura/MoonclothForever/releases).

## Bugs, ideas and translations

Something wrong or missing? Comment here or open an [issue on GitHub](https://github.com/KesaObscura/MoonclothForever/issues), whichever you prefer. Please add:

- the version (hover the icon, or show it with `/mcf test`),
- what `/mcf` lists,
- the error line from the chat, if there was one,
- what you expected instead.

Playing in German, Russian, Spanish, French, Portuguese, Korean or Chinese and a text reads oddly? Tell us the better words.

## More addons by the same author

Also for WoW Forever:

- [Full Mana Forever](https://www.curseforge.com/wow/addons/full-mana-forever): never waste a mana potion: the right potion, rune, mana gem or mana spell lights up when it fits your missing mana.
- [Last Breath Forever](https://www.curseforge.com/wow/addons/last-breath-forever): time to die (TTD): about how many seconds your target, your focus and every enemy have left, live in combat, also beside their nameplates.

For WoW video makers:

- [VertiCrop](https://www.curseforge.com/wow/addons/verticrop): a 9:16 crop frame with YouTube Shorts, TikTok and Instagram Reels safe zones, to lay out your UI before you record vertical video; also on WoW Forever.

Vollständig auf Deutsch · Totalmente en español · Entièrement en français · Полностью на русском · 한국어 완전 지원 · Totalmente em português · 完整简体中文 · 完整繁體中文 — the addon follows your game language.

- **Deutsch:** Zeigt auf jedem Charakter ein Symbol mit dem Namen des Schneiders, sobald einer deiner Schneider wieder Mondstoff herstellen kann; es kommt bei jedem Login wieder, bis der Mondstoff hergestellt ist oder du es ausblendest. /mcf listet alle Schneider mit der verbleibenden Zeit.
- **Español:** Muestra en cualquier personaje un icono con el nombre del sastre cuando uno de tus sastres puede volver a fabricar tela lunar; el icono vuelve a aparecer en cada inicio de sesión hasta que la fabriques o lo ocultes. /mcf muestra todos tus sastres con el tiempo que falta.
- **Français :** Affiche sur n'importe quel personnage une icône avec le nom du tailleur dès que l'un de tes tailleurs peut de nouveau fabriquer de l'étoffe lunaire ; elle revient à chaque connexion jusqu'à ce que l'étoffe lunaire soit fabriquée ou que tu la masques. /mcf liste tous tes tailleurs avec le temps restant.
- **Русский:** Показывает на любом персонаже значок с именем портного, когда один из ваших портных снова может сделать луноткань; значок появляется при каждом входе, пока луноткань не будет сделана или вы его не скроете. /mcf показывает всех портных и оставшееся время.
- **한국어:** 재봉사 중 한 명이 달빛 옷감을 다시 만들 수 있으면 어느 캐릭터에서든 그 재봉사 이름과 함께 아이콘을 보여 줍니다. 달빛 옷감을 만들거나 아이콘을 숨길 때까지 접속할 때마다 다시 나타납니다. '/mcf'는 모든 재봉사와 남은 시간을 보여 줍니다.
- **Português:** Mostra em qualquer personagem um ícone com o nome do alfaiate quando um dos seus alfaiates pode fazer Lunatrama de novo; o ícone volta a cada login até a Lunatrama ser feita ou você o ocultar. /mcf lista todos os alfaiates com o tempo restante.
- **简体中文：** 当你的某个裁缝可以再次制作月布时，在任何角色上显示带有该裁缝名字的图标；在月布做好或你隐藏图标之前，每次登录都会再次出现。/mcf 列出所有裁缝及剩余时间。
- **繁體中文：** 當你的某個裁縫可以再次製作月布時，在任何角色上顯示帶有該裁縫名字的圖示；在月布做好或你隱藏圖示之前，每次登入都會再次出現。/mcf 列出所有裁縫及剩餘時間。
