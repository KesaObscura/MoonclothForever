**Mooncloth Forever 1.0.8**

- A hidden icon stays hidden, also after a login or reload: until another tailor becomes ready, or the same one again after its next Mooncloth. `/mcf show` brings it back at any time
- When you log in on a tailor whose icon is hidden, one line in chat reminds you of it
- `/mcf` and the addon menu at the minimap say when the icon is hidden, and how to bring it back
- `/mcf show` says why there is no icon: no tailor is ready yet, or a fight is on. `/mcf hide` says so too when there is nothing to hide
- A line in chat tells you when a tailor is on the list for the first time, with the time it still has to wait
- An icon you have moved keeps its place on the screen when the interface scale or the resolution changes
- In test mode the icon's tooltip says how to end the test
- `/mcf forget` accepts more than one space between the names

**Mooncloth Forever 1.0.7**

- An icon that another addon hides and shows again also comes back after the next fight
- A tailor that shows a wait although it can make Mooncloth can be set right: on that tailor type `/mcf forget Name Surname`, then `/mcf add`
- A tailor on cooldown can no longer show as ready at its very first login; a ready one appears about a quarter of a minute after it
- A tailor stays on the list, and `/mcf add` takes it, while its own Tailoring window shows Mooncloth as learned
- The tailor's name under the icon stays on the screen at its edges
- The white flash plays when the icon appears, not just before
- `/mcf test on` and `/mcf test off` do what they say
- Portuguese texts now call Mooncloth Lunatrama
- The icon's tooltip no longer refreshes needlessly while you hover it
- An error message in chat also names where in the addon it started, so a bug report says more
- Text fixes in German, French, Spanish, Portuguese, Korean, Chinese and Russian

**Mooncloth Forever 1.0.6**

- The title *Mooncloth Forever* in the icon's tooltip and in the addon menu at the minimap is gold too, like the name in the addon list and in the chat
- An icon hidden by another addon stays hidden, also after a fight; it comes back when another tailor becomes ready, with `/mcf show` or with a click on Mooncloth Forever in the addon menu at the minimap
- A tailor saved twice by an earlier version (once without the surname) is merged into one entry, so the old entry can no longer show as ready on its own (left alone while another of your tailors has the same first name)
- Text fixes in German, French, Spanish, Korean and Chinese

**Mooncloth Forever 1.0.5**

- Also loads on the WoW Forever 1.60.2 test server (PTR) without being marked out of date; tested there
- The name *Mooncloth Forever* in the addon list and the addon menu is now gold, like the Mooncloth Forever in the chat

**Mooncloth Forever 1.0.4**

- `/mcf show` during a fight now says that the icon appears once the fight is over (when hiding in combat is on).
- `/mcf help` shows whether hiding in combat and the sound are on or off by default.
- The icon's tooltip now says that a click lists your tailors in chat.

**Mooncloth Forever 1.0.3**

- Fixed: right after logging in on a tailor, Mooncloth could be announced as ready although its
  cooldown was still running.

**Mooncloth Forever 1.0.2**

- The icon is hidden with Ctrl+right-click and moved with Ctrl+drag, so a stray click while
  turning the camera neither hides nor moves it. A plain right-click says how to hide it.
- `/mcf add` puts the character you are playing back on the list, if it knows Mooncloth.
- A click on Mooncloth Forever in the addon list at the minimap also brings back a hidden icon.
- A locked icon says so in its tooltip, and `/mcf test` on it says how to move it. `/mcf sound on` plays the sound once, so you
  can hear how loud it is; with the sound on, `/mcf test` plays it too.
- With several tailors ready, the icon names the first one by first name, so "+1" stays in view.
- An empty list after `/mcf forget` no longer says that no tailor was seen.
- A tailor saved by an older version is taken over only by the character that really knows
  Mooncloth, not by another character with the same first name.
- The icon no longer comes up a moment before the game lets you make the Mooncloth.
- `/mcf scale` with a wrong number no longer reads like a change; `/mcf show` says the icon is
  back only when it was hidden; size and reset say how to see a hidden icon.
- Help and hints say that a hidden icon also comes back when another tailor is ready.
- Text fixes in French, Spanish, Portuguese, Russian, Korean and Chinese.

**Mooncloth Forever 1.0.1**

- A wrong time from the game at login no longer cuts the waits short and no longer shows every
  tailor as ready.
- Reopening the Tailoring window no longer ends a running Mooncloth cooldown too early.
- `/mcf forget` on an alt now keeps the tailor off the list also after the tailor's next login.
  Any forgotten character comes back when it makes Mooncloth again.
- `/mcf forget` with a name that fits several characters asks for the full name.
- If the icon cannot be drawn, the chat line and the sound still come; each problem is named once
  in chat for a bug report.
- `/mcf` on an empty list says when forgotten characters come back.
- Help names the words `on` and `off` for `/mcf combat` and `/mcf sound` in every language.
- Clearer texts when a character no longer knows Mooncloth; French and Portuguese wording.

**Mooncloth Forever 1.0.0**

First release.

- Mooncloth cooldown tracker for WoW Forever: an icon on every character of your account when
  Mooncloth is ready on one of your tailors, with the tailor's name. It comes back at every login
  until the Mooncloth is made.
- Hover the icon: all tailors and the time each one still has to wait. Click: the list in chat.
- Hides in combat (`/mcf combat`); right-click or `/mcf hide` hides it until the next login or
  reload, `/mcf show` brings it back.
- Optional sound when a tailor becomes ready (`/mcf sound`).
- Move, resize (`/mcf scale`), lock (`/mcf lock`), test (`/mcf test`).
- `/mcf forget Name Surname` removes a character from the list.
- 9 languages.
