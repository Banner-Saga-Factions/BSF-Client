# Running and driving the client by hand

## Co-Authored-By: Claude <noreply@anthropic.com>

Some client defects only show up on screen. A unit stands in the wrong place, a panel renders empty, a
turn never passes — none of that fails a test, and none of it appears in a diff. This doc is about the
other kind of checking: **start the real game, look at it, click it, and see.**

It covers how to launch it, how to read what you are looking at, how to drive it — including from an
automated agent that can only take still screenshots — and the traps that waste an afternoon if nobody
wrote them down. **Clicking is no longer the only way to drive it: §8 explains which half of the job
belongs to the mod bridge instead, and that is the section to read first if you are automating
anything.** For _why_ the launcher works the way it does (the runtime mismatch, the missing audio
extension), see [`build-workflow.md`](./build-workflow.md) → "The AIR SDK 33-vs-51 wall". For how the
offline computer opponent actually thinks, see [`offline-ai.md`](./offline-ai.md).

Everything below was **measured** on real runs — 2026-08-19, 2026-08-21, 2026-08-23, 2026-08-29,
2026-09-16 and 2026-09-18 — not inferred from source.
Where a claim is an inference or rests on a small sample, it says so.

**Two different builds appear below, and the difference matters.** The 2026-08-19 run used **our
recompiled SWF** under `adl` (`scripts/run-adl.ps1`) — the build carrying the offline
player-versus-computer work. The 2026-08-21 run used the **shipped Steam client**, launched by
`bsf-server\launch-game-2p.ps1`, which has none of our patches: no `Ctrl+Shift+A` practice battle and
no mod bridge. The 2026-09-16 and 2026-09-18 runs used that shipped client too. Each section says
which build it describes. What the game does on screen — the banners,
the initiative bar, the way clicking behaves — is the same in both.

---

## 1. The launch, in order

1. **Build the game.** From `bsf-client`, first run `scripts\apply-patches.ps1`, which copies the patch
   files in `src\` over the decompiled source, then `scripts\build.ps1`, which compiles it into
   `_build\app.game.air.swf`. `build.ps1` does not copy the patch files itself, so running it alone
   compiles whatever was copied last time. Ignore the flood of `_locN_` warnings.
2. **Put the new game file in the game folder.** The launcher runs the copy in the game's `win32\`
   folder, not the one in `_build\`, and refuses to start when the two differ (see
   [the trap this replaces](#the-trap-this-replaces-which-build-am-i-actually-running)). Before your
   first install only, back up the installed copy (the first command; run again, it overwrites the
   backup with your own build). Then copy the new one in:

   ```powershell
   Copy-Item "${env:ProgramFiles(x86)}\Steam\steamapps\common\The Banner Saga Factions\win32\app.game.air.swf" .\_build\installed-before.swf
   ```

   ```powershell
   Copy-Item .\_build\app.game.air.swf "${env:ProgramFiles(x86)}\Steam\steamapps\common\The Banner Saga Factions\win32\app.game.air.swf" -Force
   ```

3. **Start the server.** The client boots through login, so with nothing listening on port 8082 you only
   get to see the pre-login path. In a separate window, run `node build\index.js` from `bsf-server`
   (after `yarn build` there if the server code changed). `bsf-server\start-server.bat` also works and
   rebuilds the server first, but it **stops every running `node` process** on the machine,
   deliberately, so a stale build can't answer your requests. That includes other Claude sessions and
   their test runs, so use it only when nothing else is running on Node.
4. **Launch the client** with `bsf-client\scripts\run-adl.ps1`. It builds a temporary descriptor and
   runs the game folder's copy from step 2 under the modern debug runtime. It changes nothing else in
   the Steam install.
5. **Expect no sound under `adl`.** The audio extension is stripped for this launcher, so the game falls back to a
   silent driver and logs three `Error #1508` lines. That is normal here, not a fault.

**To test with sound, or the way a player would start the game, launch the packaged bundle instead.**
`build.ps1 -Target bundle` makes a self-contained game folder: [`build-workflow.md`](./build-workflow.md)
→ "Windows self-contained bundle". Then pass `-Bundle` to the same launcher:

```powershell
.\scripts\run-adl.ps1 -Bundle -GamePath "$env:USERPROFILE\BSF-bundle-test\win32"
```

It uses the same arguments and the same "is this our build?" check, and starts the bundle's own `.exe`
from its own folder. The bundle writes nothing to the console, so the game's own log (§5) is the only
log. The test driver and `tests/first-battle.test.js` reach it with `BSF_BUNDLE=1` and `BSF_GAME_PATH`
set to that `win32` folder. Measured 2026-10-16: the battle test passes 7 of 7 against the bundle.
**If the sound seems missing, check Windows' own volume settings first.** In the first listening test
the game logged a healthy sound engine while the PC's sound was off.

The launcher's default arguments include `--versus_start`, which **puts you straight into matchmaking**
rather than at camp. On a single-player test machine that search never finds anyone, which is harmless
— but don't read the "Searching for a match" screen as a hang.

### Landing at camp instead — and why removing one argument is not enough

Matchmaking is a dead end for anything that is not a battle. The town is where the great hall (the
roster), the mead house and the proving grounds hang off, and the only way into any of them is to click
a building. `run-adl.ps1 -Landing camp` goes there instead.

**The obvious way to write that option is wrong, and it fails in a way that looks like a hang.** Simply
dropping `--versus_start` does not leave you at camp: the game stops at the **main menu** and never
reports arriving anywhere, so anything waiting for a landing message waits forever. Measured
2026-08-29, then traced:

- Several arguments set the **same single run-mode value**, so whichever comes last wins. `--factions`
  sets it to FACTIONS; `--versus_start` sets it to FACTIONS *and* asks for the match search, so that one
  argument was quietly doing two jobs; `--developer` sets it to something else.
- The mode decides `startInFactions` (set in `GameMainAir.as`), and `ReadyState` only enters the state
  that leads to the town when that is true. Otherwise it stops at the main menu.
- **The rule is not about `--developer` in particular.** `startInFactions` is true only for FACTIONS, so
  *anything* else stops at the main menu — including the default, which is BETA when there are arguments
  but none of them sets the mode (`DEFAULT_RUNMODE` in `GameMainAir.as`). Passing no mode argument fails
  exactly like passing the wrong one. **A start with no arguments at all is different:** since BSF-Client #135
  it goes into the game on the live community server ([`architecture.md`](./architecture.md) → "Boot
  sequence", step 3), so never use it for a test.

So the camp landing passes `--factions` and leaves `--versus_start` out. That is the whole fix.

**A trap we made ourselves, and then removed — worth a paragraph because the reasoning generalises.** The
launcher used to pass `--developer` as well. In both landings a later argument overwrote it.
(The flag is not a no-op in general — it unlocks the debug console and lets you hire or promote
into any unit class; see [`architecture.md`](./architecture.md) → "What each run mode actually
changes". It was cancelled *here*, by what came after it.) What it did have was a
position: while it sat in the list, the **order** of the arguments decided where you landed. The first
version of the camp option was therefore written as "put `--factions` after `--developer`", together with
three separate notes warning that the order was load-bearing and that nothing on screen would say so. All
of that was careful documentation of a hazard that existed only because a no-op argument was being
passed. Deleting the argument deleted the hazard. When a fix comes out as "be careful about the order",
check first whether everything in the list needs to be there at all.

**Camp also needs an account that has finished the tutorial.** `FactionsState` sends an account whose
`completed_tutorial` is 0 to the tutorial instead, which reads as the wrong screen rather than as a
refusal. Check the `accounts` table before blaming the launcher.

**Where each building goes**, from `TownState.handleLandscapeClick` — worth having written down,
because the buildings carry no labels until you hover them:

| Hotspot | Goes to |
| ------- | ------- |
| `click_greathall` | the great hall — roster, promotions, and the match banners |
| `click_meadhouse` | the mead house, where units are hired |
| `click_provinggrounds` | the proving grounds |
| `click_hall_of_valor` | the hall of valor |
| `click_marketplace` | opens the marketplace panel over the town |
| `click_firetower` | **avoid** — a quit dialog. (`TownState.as:65` offers the main menu instead only when `runMode.mainMenu` is true, which today only DEVELOPER sets — see [`architecture.md`](./architecture.md) → "What each run mode actually changes". Both landings run as FACTIONS, so in practice it is always the dialog.) |
| `click_trophytower`, `click_weavershut` | accepted, and do nothing |

The two burning braziers are the fire tower. A scripted run that clicks one gets a modal dialog it was
not expecting, which is a slow way to lose a session.

### Two players at once — one window, not two (both builds)

`bsf-server\launch-game-2p.ps1` starts the Steam build with two usernames, and the result is not what
the name suggests. Passing `--username a,b` makes the game build **one game view per name and lay them
side by side inside a single window** — left is the first name, right is the second. Each half is a
fully separate game: its own login, its own connection, its own battle state. They simply share a
window.

**This is game code, not launcher code, so our build does it too.** The splitting happens in
`GameMainAir.parseArguments` → `initWrappers`, with `--steam_id` and `--child` applied per view — all of
it inside the SWF we compile. `run-adl.ps1` simply used to hardcode one name. It now takes the same
comma-separated form:

```powershell
.\scripts\run-adl.ps1 -Username "test,Pieloaf" -SteamId "123456,293850"
```

Pass one id per name; the launcher stops you if the counts differ, because otherwise the later views
quietly share the first id and log in as each other.

> ⚠ **Measured 2026-08-23, and no longer true (see 2026-12-26 below): this launches, matches and deploys,
> but the battle does not start.** Both
> halves logged in, found each other, and agreed on one battle (a single `battleId` across both). Both
> reported themselves ready. Neither ever saw the other as ready — `remotesReady=false` throughout — so
> the battle sat at its opening state. A separate fault appeared alongside it: a `#1034` type-coercion
> error killed the initiative bar, in the known resource-SWF class-resolution blind spot (§8). Tracked
> as [BSF-Client#51](https://github.com/Banner-Saga-Factions/BSF-Client/issues/51).
>
> **Before believing you have hit this, check how long the run was given — a window closed early
> fakes the same signature.** It happened while verifying the **shipped** build on 2026-09-18. In
> one launch both halves reported themselves locally ready at 50.788 s and the game began shutting
> down 40 milliseconds later, because the harness had closed it. In the five launches that followed
> and were allowed to finish, the server's answer came back 1.04–3.97 s after that point — and all
> five started a battle. "My ready message has not come back" is therefore true of every healthy run
> too, if you look soon enough. What marks the real fault is the other side never being seen as
> ready *throughout*.
>
> **Measured again 2026-12-26, on a packaged build with the turn order bar fix: the battle starts.**
> In three launches out of three, both halves were matched, set up their units and reached the first
> turn, with the bar showing on both sides. No battle was played to its end this way. In these runs
> each side's **Ready** needed one or two clicks: look for "Hold", which means the click was taken.
>
> **A clean log does not prove that nothing failed.** The `#1034` above was thrown inside a listener for a
> finished load, and in a packaged build no log line mentioned it. Our build now writes a line for that
> kind when what loaded is a picture, a screen or a battle animation, but **still not for a data file or a
> sound list** (§5). The line does not say where: to find the place, wrap the suspect call in a `try`/`catch`
> that logs, in a test copy only. Then look at the screen too: release 1.12.0 logged `GuiInitiative.init` in
> battles where the bar was missing.

That is the single most useful fact here for two-player testing: **one screenshot captures both
players at once**, so there is no window to hunt for, nothing to alt-tab between, and no chance of the
two captures being a second apart. With `--versus_start` the two halves also queue on their own and
match each other, so a battle needs no clicks at all to start.

**On the shipped build, use `launch-game-2p.ps1` (or `launch-game-2p-quickbattle.ps1`) rather than a
hand-typed command.** Two faults in the game stop the battle starting, and the scripts are what work
around both: they silence every view with `--sound false`, and they ask the server to wait ten seconds
before pairing anyone. That wait exists *because* of `--versus_start` — queueing both halves the
instant the game opens is what lets a match arrive before the screen meant to announce it has finished
drawing, so the flag that saves you the clicks is also the one that needs the wait. Without the two
workarounds, five launches in a row on 2026-09-16 started no battle; with them, five in a row started
one on 2026-09-18. The measured explanation is `bsf-server/docs/Development.md` → *Two-Player Local
Test* ([local](../../bsf-server/docs/Development.md#two-player-local-test-same-machine) |
[GitHub](https://github.com/Banner-Saga-Factions/BSF-Custom-Server/blob/main/bsf-server/docs/Development.md#two-player-local-test-same-machine)).

The Steam executable hands off to the real game process and exits, so for a while
`launch-game-2p.ps1` announced "Game has closed" while the game was still running. It no longer
does that on its own: it notes which game processes were already running, polls for up to 30
seconds until a new one appears, and waits on that before clearing the pairing wait. Interrupt the
script yourself with Ctrl+C while it is waiting and you will still see the line, because the
tidy-up runs on every way out. If no process ever appears it says so and deliberately leaves the
wait set, on the chance the game is merely slow to start. And the two halves *do* share some engine-wide state, so treat
"both screens agree" as evidence about the game, not proof that two independent programs agree.

### Typing the command by hand — the same trap, no launcher to hide it

`run-adl.ps1` builds its argument list for you, and the trap above is explained right in the script's
own comments. Typing the `.exe` command directly has no such guardrail. This command looks like it
asks for Factions and skips the trap — it doesn't:

```powershell
& '.\The Banner Saga Factions.exe' --server http://localhost:8082/ --debug --factions --developer `
    fullscreen=false --quickload --steam false --steam_id 123456 --username test
```

`--developer` comes *after* `--factions` here, so it wins: the run mode ends up DEVELOPER, not
FACTIONS, and the game stops at the main menu with nothing on screen to explain why — the same
last-one-wins rule as the camp-landing story above, just triggered by hand instead of by a script. Two
smaller mistakes ride along in the same command, both silent: `fullscreen=false` (no leading dashes)
isn't a recognized token at all — only `--fullscreen false` is read — and `--quickload` doesn't exist
anywhere in the client. Neither is rejected; both are just ignored, so the command still runs, just
not as intended.

The corrected form, matching what `run-adl.ps1` actually builds:

```powershell
& '.\The Banner Saga Factions.exe' --server http://localhost:8082/ --debug --factions `
    --fullscreen false --steam false --steam_id 123456 --username test
```

For the complete recognized-flag list, and which ones share the run-mode field, see
[`architecture.md`](./architecture.md) → "Boot sequence — `GameMainAir.as`".

---

## 2. Reading the screen

Three things tell you what is going on. Learning them turns "I think that unit is the enemy's" into a
fact.

**Press `Tab` to show every unit's banner.** Each banner is a stat readout, and it is easy to misread
as a team colour because it is half blue and half red:

| Part of the banner | What it is |
| ------------------ | ---------- |
| Gold star on top   | Willpower  |
| Blue (left) half   | Armor      |
| Red (right) half   | Strength   |

**The banner does not tell you which side a unit is on.** In an offline practice battle both parties
are identical mirrors of your own roster, so the stats match too, and you cannot tell them apart that
way at all.

**The initiative bar along the bottom is the side indicator.** Each portrait sits on a coloured
background — **blue is yours, red is the computer's** — and in a full battle they strictly alternate,
yours first. That bar is also the turn order; it rotates as units act.

**The stat panel on the left describes the active unit only.** It repeats the banner numbers and adds
movement, exertion (how much willpower may be spent in one turn), and break. It also names the unit,
and it shows each stat as **current / base** — the second number being the value the unit was built
with. That second number is the one to read when you want to know what the game was *told* a unit is,
as opposed to what it currently has after buffs and damage.

**The blue ring around the active unit's portrait is a countdown.** It empties as that unit's time to
act runs out; when it empties the turn passes on its own. So a battle left alone keeps cycling turns
by itself.

---

## 3. What the numbers mean

Enough of the rules to interpret what you see. Taken from Stoic's own tutorial videos for this game and
confirmed against observed behaviour:

- **Strength is both damage and health.** A wounded unit hits softer.
- **Armor subtracts from strength damage.** Damage dealt to strength = attacker's strength − target's
  armor. Attacking a fresh 9-armor target with an 8-strength archer does _nothing_.
- **If your strength is below their armor you can miss outright** — 10% miss chance per point of
  deficit.
- **Break is the damage you do when you attack armor instead**, and it does not shrink as you get hurt.
  So the standard opening is _break armor first, then kill_.
- **Willpower buys extra movement, extra damage, or an ability, and does not come back on its own** —
  only resting restores it. Exertion caps how much can be spent in a single turn.
- **Passives matter and are easy to miss.** An Axeman standing beside an ally forms a shield wall that
  raises both units' armor. We watched an archer's armor drop from 11 to 9 the moment she stepped away
  from hers — worth knowing before you file a bug about armor changing on its own.

---

## 4. Driving it

**Keyboard input works plainly.** Synthetic key events reach the game with no special handling:

| Key            | Effect                                                                   |
| -------------- | ------------------------------------------------------------------------ |
| `Ctrl+Shift+A` | Start an offline practice battle — **our recompiled build only**, not the Steam one ([`offline-ai.md`](./offline-ai.md) §2) |
| `Tab`          | Toggle all banners                                                       |
| Right-click    | Cancel the armed attack mode                                             |

`Esc` does **not** cancel attack mode, and the arrow keys do **not** pan the camera. Use right-click.

**Mouse input needs two clicks, and this is the one rule that matters.** The first click on a target
_arms_ the action — a green check mark and a tooltip appear, and a movement path is drawn — and a
second click _commits_ it. That much is ordinary game UI.

The part that catches automation out: **the two clicks must be far enough apart in real time.** Two
clicks fired back-to-back inside a single scripted burst arm the action and then do nothing, apparently
because both land inside the same rendering frame. Sending the second click a second or more later, as
a separate step, commits reliably every time. If your automation "clicks twice and nothing happens",
this is why — it is not a missed coordinate.

**Outside the battle board the rule is different, and it is not "click twice".** The paragraphs above
describe arming an attack, which is a genuine feature of the battle board. In the town nothing is being
armed, and something else is going on: **the first click of a run is lost, and every click after it
works on its own.**

Measured 2026-08-30 over five runs, after an earlier session wrote this down as "one click does nothing,
it takes two" and shipped a driver that clicked everything twice. The three runs that settle it:

| Run | What was clicked | What happened |
| --- | --- | --- |
| 1 | one click on the great hall, after waiting fifteen seconds | nothing — so it is not a matter of waiting |
| 2 | one click on a popup close button, then one on the great hall | the close button did nothing; **the hall opened on a single click** |
| 3 | one click on empty ground, then the close button, then the hall | the first was lost; **the popup closed and the hall opened, one click each** |

Run 3 is what settles it, because it contains two single clicks that each visibly did something. Under
"every control needs two clicks" neither of them could have happened.

**Why the wrong rule survived: it works.** Clicking twice does reach the great hall — the first press is
the one being eaten. And it keeps working for as long as every click is a scene change, where a redundant
second press lands on a screen that is already changing and does nothing visible. The place it would
break is a checkbox, a tab, anything with two states, and none of those were on the path anyone had
driven yet. **A fix that works is not evidence for the story you told about why it works.**

**What ate it on 2026-12-23 was the red SERVER bar** (BSF-Custom-Server #377). The August runs were not re-checked. Every `--server` launch
shows that bar, and a click on it removes it. When the window changes size, `GameMainAir.resizeHandler`
stretches it over the whole window from x = 100 rightwards, so it takes the next click wherever that lands. The
log shows it: a click near the bottom of the town wrote `Removing OVERRIDE BAR`. A click left of x = 100, or on the
privacy line, which is above the bar, is not lost. The bar itself has not been fixed.

Two other answers had been ruled out before that — worth keeping, because each
cost a run. It is *not* the pointer failing to register as having entered the target: adding intermediate
movement events before the press changed nothing. And it is *not* Windows swallowing the press that
raises a background window: giving that press to the title bar instead, which is Windows' own furniture
rather than the game's, does not help — so the press has to land on the game itself to be spent. The last
step is visible from the client's side: `SceneViewController.mouseUpHandler` acts on a release only when
it saw the matching press, and returns silently when it did not, so a press that goes missing takes the
whole click with it.

**So spend the first press deliberately.** Click something harmless once at the start of a run, or let the
driver do it — it presses twice on the first click of a run and once on every click after. Do not click
everything twice: on any control that changes the screen, the second press lands on whatever the first one
opened.

**Screen scaling will silently break your coordinates.** On a 125% display the game reports the screen
as 1536×864 while Windows reports 1920×1080. Capture and clicking must both use the **Windows** numbers,
and the capturing process must declare itself scaling-aware or the image comes back at the smaller size
and every click lands about a quarter short. Verify a capture really is full-size before trusting any
coordinate derived from it. A full-size picture can still be off: when it has black bands on the right and
at the bottom, the game was drawn at the smaller size inside it, so multiply its positions by the scaling.

**Resizing the window between the picture and the click breaks them just as quietly**, and one Windows
call does it by accident. Asking to "restore" a window — the usual way to un-minimise one — *shrinks* a
window that is maximised. A driver that called it before every click turned a 1938×1038 window into
1042×767 between one step and the next, after which every position read off the previous picture was
meaningless. Un-minimise only a window that is actually minimised, and have whatever does the clicking
refuse a position that falls outside the window as it is now, rather than clicking somewhere arbitrary.

**Under the debug launcher the window opens at about 518×422.** That is *not* the application
descriptor's doing — its `<width>` and `<height>` are commented out, and neither the build script nor the
launcher fills them in, so the size comes from the compiled file's own stage or from a default inside
`adl`. Nobody has chased it further, which is fine; what matters is that the file you would first think
to edit has nothing in it to change. It is big enough for the mod bridge, which never looks at the screen, and far too small to
read an initiative bar, a stat panel or a banner. Nothing on screen suggests the window is smaller than
it should be. Make it bigger before photographing anything.

**Still screenshots are enough, but only just.** One frame per step, a second or two apart, is fine for
reading a menu, a board state, or a crash dialog. It will not catch an animation or a one-frame flash.
Cropping to the game window keeps each frame cheap, and magnifying a small region — the initiative bar,
a cluster of banners — is what actually answers questions.

### Watching without touching

You do not have to bring the game to the front to see it. Windows can be asked to paint a copy of
themselves — `PrintWindow` with the "render full content" flag — which returns a picture of a window
that is buried behind others, with no click and no change of focus. It worked on the game, on Windows
Terminal and on Visual Studio Code. This is what makes it possible to watch a live battle and a server
console at the same time without disturbing either.

**It does not work on the packaged bundle** (`_build\bundle\win32`). Measured 2026-11-08: the picture came
back white, a copy of the screen with the game in front came back black, and clicks from `input.ps1`
did not reach it. For a bundle run, the game's own log is the witness: read it after the game exits
(section 5).

### Taking control, when you do need to

Windows refuses to let a background program steal the foreground, so simply asking for it fails
silently. Two things work: **clicking the window's taskbar button**, or tapping the ALT key first and
then asking (the tap releases the lock). Whichever you use, **check which window is actually focused
before sending a keystroke.** A `Tab` meant for the game once went to a terminal instead, and nothing
about the game's appearance said so.

Related: a single click only *arms* an action, so a stray click on the board is recoverable — right-
click cancels it. There is no equivalent safety net for keystrokes.

### Let the battle play itself

Nobody has to play. Each unit's turn passes on its own when its ring empties, and every passed turn
also resets the server's own patience (a 90-second limit before it declares the silent side beaten).
The result is a battle that cycles turns unattended for as long as you like — useful, because you can
watch a specific unit come round again without touching anything. The catch is that nothing ever dies,
so such a battle never ends by itself.

When you do want to move things along, click a unit and choose **rest** to end its turn early.

### Let the server tell you when to look

The most reliable way to photograph a *particular* unit is not to watch the screen for it. The server
logs the acting unit at every turn boundary, by identifier, in the form
`{account}+{index}+{unit id}`. Trigger the screenshot on that line and the frame is tied to that unit
by its id — not by a name read off a banner. That distinction is not academic: in one run two units in
the same battle carried identical numbers, and only the identifier separated them. The matching
server-side note is in `bsf-server/docs/client-contract.md` → "Measured evidence" ([local](../../bsf-server/docs/client-contract.md) | [GitHub](https://github.com/Banner-Saga-Factions/BSF-Custom-Server/blob/main/bsf-server/docs/client-contract.md)).

---

## 5. Where the logs are — and five traps

There are three log files, and only one of them is useful while the game is running.

| File                                                           | Use it for                                       |
| -------------------------------------------------------------- | ------------------------------------------------ |
| `%APPDATA%\TheBannerSagaFactions\Local Store\logs\A-0.log.txt` | The client's own log — but read the numbering note below. |
| `bsf-client\_build\adl-run.log`                                | The `adl` launcher's copy — see the trap below. Does not exist for the Steam build. |
| The launcher's console output                                  | Only the launcher's own status lines.            |

**The number in the filename is not a session number, and does not name a player.** The client rotates
this family of files on every start — today's becomes `-1`, and so on. It rotates **once per game
view**, so a two-player launch leaves *two* fresh files rather than one, and which file belongs to
which player cannot be read off the number. Identify a file by looking inside it, not by its name.

**What the client's log leaves out on purpose** (#64, #95). The session key, the Steam proof, players' chat
and who wrote it, player names in server messages, the Windows user name and most of the Steam ID are replaced
by markers such as `[session key]`, `[redacted]`, `[user folder]` and `[Steam ID ending 1234]`. A marker is not a fault. Account
numbers stay, because two players' logs of one battle are matched by them. A new log line must not print a
player's chat line or name inside an ordinary sentence: the cleaning knows field names and shapes, not
meaning. The rules are in `src/engine/core/logging/LogPrivacy.as`; test them without the game with
`node --test tests/log-privacy.test.js`.

**Many errors that nothing caught get one line** (#125), at error level:
`Nothing caught this error: TypeError #1034 (time 1)`. It gives the kind of error, its number and how often
that pair has been seen; the frame number and the lines just before it help to place it.

- **It never holds the error's own message**, which can name a unit or a file. For an error the game throws
  itself the line often says only the kind, for example `IllegalOperationError, no number`.
- **Repeats are held back:** the first five are written, then the 10th, 100th, 1,000th and so on, and at most
  200 lines in one run. Two faults with the same kind and number share one count.
- **It does not say where.** To find the place, wrap the suspect call in a `try`/`catch` that logs, in a test
  copy only. Put it inside the listener: a `try` around `dispatchEvent` does not catch what a listener throws.
- **Not covered in the packaged game:** an error in code that runs because a data file or a sound list has just
  finished loading. Pictures, screens and battle animations are covered, except in some cases
  where they had already loaded. An error before the log exists, at the
  very start, is not covered either.
- In a two-player window the line is always in player one's log, whoever's error it was.

The rules are in `src/engine/core/logging/UncaughtErrorLine.as`. How the error reaches it:
[`architecture.md`](./architecture.md) → "Who hears an error that nothing caught".

**A clean log under the debug launcher proves nothing about the packaged game's log.** The packaged game
loads the sound add-on, whose old `Logger` replaces ours; the debug launcher has no
add-ons. The first version of the cleaning was clean here and leaked in the packaged game (#95). Check a
change to logging on a bundle: start it, quit, and look for `[user folder]` in the log and for no Windows
user name. Why: [`architecture.md`](./architecture.md) → "The add-ons replace same-named classes too".

**Trap 1 — the launcher's copy is buffered and can be lost entirely.** `run-adl.ps1` pipes the game's
output through `Tee-Object`, which holds it until the pipeline finishes. While the game runs, that file
still contains **the previous session**, and if you force-kill the process the current session's copy is
never written at all. Reading it mid-run and believing it is today's output is an easy and convincing
mistake — the stale content looks perfectly plausible.

**Trap 2 — the real log is exclusively locked while the game runs.** `A-0.log.txt` cannot be read at all
until the client exits, not even with a shared handle. So in practice: **screenshots are your evidence
during the run, and `A-0.log.txt` is your evidence afterwards.** Plan around that rather than fighting
it.

**The way out of those first two: use the server's log instead.** When you are testing anything the client
and server both touch, the server is the better witness — it is readable *while* the run is happening,
it is plain text, and it timestamps the same events. Start it yourself with its output sent to a file
rather than to a console window, and then searching it beats photographing a terminal. Two hours were
lost to the alternative: reading a server console by screenshot, then losing the earlier lines
entirely when the editor panel holding it was resized. If the lines you need have already scrolled
away, the terminal's own find function will still reach them — but a file you can search is better
than both.

**Trap 3 — close the game by asking the window to close, rather than killing the process.** A killed
client may not get its log flushed to disk, leaving you a file that stops partway through — and a gap
where the evidence should be reads exactly like a hang. (Treat that as a precaution rather than a
measurement: it is inferred from truncated files, not from watching the flush fail.) Under `adl` it is
the same force-kill that loses the launcher's copy in Trap 1, so there you lose both files at once; the
Steam build has no launcher copy to lose. A run you cut short also fakes a fault in its own right — see
the warning in §1 about a window closed 40 milliseconds after the line you were about to draw
conclusions from.

**Trap 4 — never search the logs for a bare error number.** Take `3503`, the native-extension error
thrown by the failing sound load behind
[BSF-Client#49](https://github.com/Banner-Saga-Factions/BSF-Client/issues/49). Every line carries a
millisecond stamp, so that search also matches anything logged at 3.503 s, and any longer stamp that
happens to contain those digits. Both turned up in the preserved 2026-09-16 runs — the first in a half
whose audio was perfectly healthy, the second in a half that had no sound engine at all:

```
[DEBUG] (TBS-0) 0 3503 Resource.onLoadComplete common/ability/abl_runthrough.json.z
[DEBUG] (TBS-1) 157 35035 SWF file://.../gui/match_resolution.swf compression: Z version: 17
```

Search instead for something that appears only when the fault is real — here, `loadFSB` or
`failed to allocate memory`. Those are two different lines, and neither is the other: `3503` is what
the extension call threw, and `failed to allocate memory` is what the sound engine itself reported.

**Trap 5 — a crash can leave no trace when a tool started the game.** Git Bash and Node both tell Windows
not to report crashes, and a program they start directly inherits that. PowerShell 7 (`pwsh`) passes the
setting on. The game then crashes with no entry in the Windows Application log and no error window, so both
look clean (measured for #124: 15 crashes with the game started from Git Bash, none recorded).
- Start the game with the normal setting: from Python, `subprocess.Popen(..., creationflags=0x04000000)`
  (`CREATE_DEFAULT_ERROR_MODE`). This changes only that one start, not Windows.
- Then judge by the Windows log, matching the process id. **Do not use the exit code there:** a game that
  crashed and was reported can still end with 0. Without the reporting, the exit code of this crash was `0xc0000005`.
- Close any "Application Error" window before the next run: it keeps the game's files in use.
- Prove the check first: a build known to crash must show up in the log.

**Reading it afterwards, count state entries, not message text.** The turn state appears under two
spellings: `State.enterState [BattleFsm/BattleStateTurnAi]` marks an actual AI turn, while
`BattleStateTurnAI.moveExecutedHandler` is a line printed _inside_ that turn — the capital `AI` is a
typo in the log string, and there is only one class, `BattleStateTurnAi.as`. Counting both inflates the
AI's turn count. Grep for `State.enterState` and nothing else.

---

## 6. What one measured run looked like (recompiled build, under `adl`)

A complete offline practice battle, read from `A-0.log.txt`:

```
GameFsm.startAiBattle spectate=false scene=<default>
Init → Deploy → Start
NextTurn → TurnLocal → NextTurn → TurnAi → NextTurn → TurnLocal
NextTurn → TurnAi → NextTurn → TurnLocal → NextTurn → TurnAi → NextTurn → TurnLocal
```

**4 player turns, 3 computer turns, strictly alternating, player first.** That is measured confirmation
that the offline AI takes its turns — worth having, because [`offline-ai.md`](./offline-ai.md)
necessarily labels much of its behaviour `[Inference]` from reading the decompiled code.

In 1,957 log lines the only errors were **three `#1508`** (the absent audio extension, expected) and
**one `#2032`** — a news fetch reaching for `stoicstudio.com`, the original studio's website.
Our build no longer makes that request (BSF-Custom-Server #377), so a new run should not show it.

**No `#1009` and no `#1069`.** The known crash in the damage-preview overlay
(`DamageFlagOverlay.onRender:74`, see `misc/Plan-Issue-12-Player-vs-AI-Public-Release.md` §3.1) did not
fire — consistent with the account we used fielding no Shieldbanger. Which leads to a testing note
worth keeping:

> **The database row picks your crash exposure.** The offline battle mirrors your active party onto both
> sides, so a single armor-only unit in `party_ids_json` puts one on _both_ teams and makes that crash
> near-certain. Check the party before you run, and choose the account deliberately depending on whether
> you are trying to reproduce the crash or avoid it.

**One open question this run did not settle:** across its 3 turns the computer only moved — we never saw
it spend willpower or use an ability. Three turns is far too small a sample to conclude anything, and
the log does not clearly record ability use. Worth answering properly, because "does the offline AI ever
use its abilities" bears directly on whether it is worth improving.

---

## 7. A correction that run produced (recompiled build, under `adl`)

[`offline-ai.md`](./offline-ai.md) §7 says to press `Ctrl+Shift+A` "during a battle screen". That reads
as though you must already be in a battle. You do not — it worked from the **matchmaking screen**, and
the trigger does no checking of where you are at all: `GameFsm.startAiBattle` transitions
unconditionally (see `misc/Plan-Issue-12-Player-vs-AI-Public-Release.md` §3.3). The practical rule is
the opposite of a requirement: press it only **after** your party has loaded, because firing it earlier
crashes on a null reference.

---

## 8. Two channels — what to drive with clicks, and what to drive with the bridge

Everything above describes driving the game by synthesising input. That works, and it settled a real
question. But it is slow, it breaks when a layout moves, and it needs a real desktop with a real screen.
The client also carries a purpose-built remote-control channel — the **mod bridge**, one small JSON
message per line between the game and a helper program ([`mod-bridge.md`](./mod-bridge.md)). This section
records which of the two owns which job, so the choice is made deliberately rather than by habit.

### The rule

| Channel | Owns | Why |
| ------- | ---- | --- |
| **Mod bridge** | Our fork's own behaviour, reproducing and hunting crashes, measuring what the computer opponent does, and **setting up** any state worth looking at | Deterministic, scriptable, needs no screen |
| **Screen** | Layout, rendering, animation, and final confirmation of anything a player sees | No JSON protocol will ever answer these |

**They are not rivals.** The expensive part of screen testing is not the looking — it is the twenty
clicks needed to reach the state worth looking at. Drive the setup over the bridge, then take the
screenshot. That is the whole reason to have both.

### Why both aim at our own build

The bridge exists only in our rebuilt copy of the game, so choosing it means testing something the
shipped Steam copy is not. That sounds like a serious objection and mostly is not, for two reasons.

**Our build is now what we ship to players.** The Windows setup file came out on 2026-12-27 (from
https://bsf-server.duckdns.org/download); Stoic has given permission to redistribute, and the game is
delisted from Steam. The original game is still offered as a zip (`client-v1.0.1`) and many players
still use it, but our build is the target. Work spent making our build testable is work spent on the
build we ship.

**The capability gap is narrower than it looks — but it is not closed.** Two-player side-by-side is game
code we compile, and our launcher now drives it (§1). Beyond that, our build differs in runtime (modern AIR
rather than the shipped 2013 one) and, under `adl`, in the missing extensions: no sound, no Steam. The
packaged bundle (§1) has both.

So: **run the bridge and screen work against our build.** The long-run direction is unchanged — our
build is what we ship now.

### What the bridge can do today

`ping`, `start_ai_battle`, `battle_state`, `battle_deploy_ready`, `battle_end_turn`, `battle_move` and
`battle_attack`. That is enough to **play a whole battle without a mouse**: start it, get past the deploy
screen, read the board — every unit's side, place, and current-versus-base numbers — walk a unit to a
named tile, have it swing at another unit, and step the turns along deterministically instead of waiting
on the countdown ring. A tile the player could not have clicked, or an attack the game would not have
allowed, comes back refused with a reason rather than half-happening.

Four more commands control offline runs: `set_spectator` flips the spectator flag (built in alongside
`ping`), `set_game_speed` fast-forwards an offline battle clock from 1× to 8×, `set_ai_brain` picks the
offline computer's brain (`dredge` or `search`, per side, plus near-best margin and seed), and
`set_ai_sides` lets the computer play the player's side too (AI vs AI). See
[`mod-bridge.md`](./mod-bridge.md) §5 for every command and its replies.

**The first four were measured working 2026-08-23**, in the real game rather than a test harness. The
game log for that run shows the whole path: the helper starting
(`ModBridge started host: …node.exe host.js`, so the descriptor works), its own lines coming back tagged
`[modhost]`, `ping` answered `"pong"`, and `battle_state` answering `{"inBattle":false}` from outside a
battle. A separate practice battle ran to nine turns.

**Playing a battle was measured working 2026-08-26**, in one offline practice battle driven entirely from
a helper program with nobody touching the keyboard:

```
battle_deploy_ready          -> ok, state BattleStateTurnLocal
turn 0  warhawk   (0,8) -> (6,8)   6 steps, landed exactly there
turn 2  raider    (0,7) -> (5,8)   6 steps, landed exactly there
turn 4  axeman    (0,6) -> (4,8)   6 steps, landed exactly there
turn 6  archer    (0,10)-> (3,8)   5 steps, then attacked from the new tile
        abl_bow_str level 1 on the computer's warhawk: strength 16 -> 15
        turn 6 -> 7, state BattleStateTurnAi   (the attack ended the turn)
```

Two things in there are worth pulling out. **The attack picked `abl_bow_str` by itself** — the archer's
own strength attack — from a request that named only a target, which is the point of the plain-word
default. And **moving and attacking in the same turn works**, with the walk sequenced ahead of the swing
by the engine rather than by the host waiting and guessing.

**All eleven deliberately-illegal requests were refused with a sentence**, not an error: off the board, no
coordinates, null coordinates, onto its own tile, a friendly target, an unknown unit, an unknown ability,
a tile-aimed ability, an ability hitting several units at once (`abl_tempest`, `targetCount: 2`), a level
the ability does not have, and readying a deployment that had already started.

**One thing two runs disagreed about, which is the finding.** Ending the *computer's* turn was refused in
the first run (`"this turn is already committed"`) and succeeded in the second
(`{"ok":true,"turn":1,"next":2}`), with the battle carrying on normally afterwards. There is a real
window — the computer commits its turn only half a second after its walk finishes — and which side of it
you land on is not something a host controls. Handle both replies; do not build a test on either.

> **The gate that made all of this impossible until now.** An offline battle **never leaves the deploy
> phase on its own**: the engine zeroes the deploy countdown when a battle is not online
> (`BattleFsm.as:113-115`) and a zero countdown means no timer is ever created (`BaseBattleState.as:84`),
> so the phase's own force-deploy can never fire. Measured before the fix: four readings spanning
> thirty-five seconds, all `BattleStateDeploy`, `turn: null`. That is thirty-five seconds of evidence, not
> a proof about eternity — but every exit traced in the code runs through a flag only the Ready button
> sets offline, so the reading and the watching agree. The nine-turn run in §6 had a human present, which
> is the likeliest explanation for how it got past deploy, though nothing recorded says so.
> `battle_deploy_ready` calls the same public method that button calls, and is what makes a scripted
> battle possible at all.

One thing that run also showed: **`Error #3218` while writing to the helper's input** appears
occasionally — once mid-session and once at shutdown. It is caught and logged, traffic continues after
it, and the shutdown one is expected (the helper has already quit on end-of-input by then). Treat a
single one as noise; a burst of them means the helper has stopped reading.

**What it still cannot aim is an ability at a tile** (Rain of Arrows and its kin) **or one that hits
several units at once** (Tempest and its kin). Both are refused with a reason. Anything aimed at exactly
one unit works.

> **A note worth keeping, because the plan document reads more strictly than it means.**
> `Plan-Issue-12` §3.6 says the bridge "cannot host the AI". That is true and refers to a decision-maker,
> which needs the live in-battle objects afresh every turn. It does **not** rule out driving a scripted
> test, which replays known steps and checks the result. Different requirement, different answer.

### Setting it up

```powershell
.\scripts\install-mod-host.ps1              # put the helper in the game's mods\ folder
.\scripts\install-mod-host.ps1 -Remove      # take it out again
```

The helper writes everything the game sent to `mods\transcript.jsonl`, and if a `mods\script.json` is
present it sends those commands in order (`scripts\mod-host\script.example.json` shows the shape). Its
own logging comes back tagged `[modhost]` in the game log.

> **The automated test in §9 borrows this same slot.** It writes its own `mods\host.json`, naming its
> go-between rather than this helper, and puts yours back when it finishes. So do not expect a hand
> setup to survive a test run that was killed halfway — and if the bridge ever seems to have stopped
> working, look at `mods\host.json` first.

### A driver that already does both

`.claude/skills/run-bsf-client/` is a ready-made handle on all of this, so neither channel has to be
rebuilt from scratch each time. `driver.js` launches the game, talks to the bridge, clicks the window
and photographs it, taking one command per line — `ready`, `battle`, `board`, `move`, `click`, `shot`,
`zoom`. It reuses `tests/lib/game-session.js` for the conversation itself, so there is one
implementation of the launch-and-shutdown machinery rather than two. `SKILL.md` beside it is the
operating manual; this document remains the reasoning behind it.

**Ask the game where it is rather than photographing it to find out.** Many of the places a player can
reach announce themselves to the server — `loc_strand` for the town, `loc_great_hall`, `loc_mead_house`,
`loc_versus` and so on — so a helper watching that traffic can say which screen the game is on, and
therefore whether a click did anything, without taking a picture at all. That is much cheaper than a
screenshot and far more precise than looking at one, and it turns "did that click work?" into a fact.

**But only twelve places announce anything, so silence is not an answer.** The main menu does not
announce. Neither does a panel that opens over the screen you are already on rather than replacing it —
the marketplace is exactly that, and it is on the town's own list of things to click. So this technique
tells you a click *worked* when the place changes, and tells you nothing at all when it does not: it
cannot separate "the click missed" from "the click opened something that does not announce". For those,
take the picture.
Two cautions carried over from the readiness rule in section 9: match on the **place**, not merely on
the request, because the login queue sends one too; and remember the announcement is a fact about the
game's state machine, which runs ahead of what has finished drawing.

### The trap this replaces: which build am I actually running?

`run-adl.ps1` used to check only that *a* game file was installed, not that it was ours. Launching the
shipped file under the modern runtime works and looks completely normal — but there is no bridge and no
`Ctrl+Shift+A`, and nothing on screen says so. That was a genuine afternoon-sized trap; the install
directory holds the shipped file by default.

Two things now close it. The launcher compares the installed file against the one we last built and
refuses to start on a mismatch (pass `-AllowUnpatched` to override deliberately). And one line in the
game log — `[modhost] bridge ready` — answers the question outright, because the shipped build cannot
produce it.

---

## 9. The first automated test — and the two things it found

Everything above is a person driving the game. `tests/first-battle.test.js` is that same journey with
nobody at the keyboard: it starts the game, watches it log in, starts a practice battle, checks the
board, steps three of the player's turns, and closes the game again. It is the client's first automated
test of any kind. Half a minute on a quiet machine, twice that on a busy one — most of it spent waiting
for the game to load a battle, which is why every wait here is generous.

```powershell
node --test                                # every client test
node --test tests\first-battle.test.js     # only this one
$env:BSF_TEST_VERBOSE=1; node --test       # and watch it work
```

Name the file, or name nothing at all — but **do not name the folder**. `node --test tests\` looks
right and is not: Node runs the folder as though it were a single file and reports a baffling "cannot
find module".

It needs three things in place: the local server up (§1), `AIR_HOME` set and our own build installed
(both checked by `run-adl.ps1`, which refuses to launch a build that is not ours). If the game, the
server or the login live somewhere else on your machine, say so rather than editing anything —
`BSF_GAME_PATH`, `BSF_SERVER_URL`, `BSF_USERNAME`, `BSF_STEAM_ID`.

**One run at a time.** There is one installed game, with one setting naming its helper program, and
every run rewrites that setting. Two runs at once would hand each other the wrong port and then put
each other's settings back — which does not look like a clash, it looks like a flaky game. `node --test`
runs test **files** side by side, so this stops being hypothetical the day a second test file exists.
The driver takes a lock and makes the second run wait its turn; `--test-concurrency=1` avoids the wait.

**It is a test of our build by definition**, since the channel it drives and the practice battle it
starts exist only in the copy we compile. That is the deliberate trade §8 sets out, not an oversight —
but it does mean a failure here can never be blamed on the original game.

### Getting a conversation with a game you started

The game starts its helper program, so a test cannot simply start the game and then talk to it: the
helper is downstream of the game, not upstream of it. Three small files turn that round.

| File | Job |
| ---- | --- |
| `tests/relay.js` | Installed as the game's helper. Calls back to the test already waiting on a numbered door, then copies bytes between the two, changing nothing. |
| `tests/lib/game-session.js` | Starts the game, holds the conversation, closes it down. Everything a test should own — timeouts, failures, shutdown — lives here rather than in the game's helper. |
| `tests/first-battle.test.js` | The checks themselves. |

The test picks a free port, writes `mods/host.json` naming the relay and that port, starts the game and
waits; whatever `host.json` held before is put back at the end. The descriptor names the file **in this
repository** rather than copying it into the game folder, so there is only ever one copy to edit — the
installed `host.js` had already drifted behind the repository's by the time this was written, which is
exactly the drift that arrangement prevents.

Two details worth keeping. The relay **holds on to anything the game says before the test is on the
line**: the message announcing the channel is open arrives the instant the helper starts, a fraction
before the connection completes, and losing it would cost the test its clearest evidence that the right
build is running. And it copies **raw bytes, never text** — unit names contain characters like ð and ö
that take more than one byte, and a chunk can split one down the middle.

**The helper starts with the game's first request to the server, so nothing before that request can be
driven this way.** The "Couldn't sign in with Steam" question (#96) is on screen before the game has
sent anything, so the test session waits out its ninety seconds and closes the game. For a screen like
that, start the game with `scripts/run-adl.ps1` and use the skill's `window.ps1`, `screenshot.ps1` and
`input.ps1` directly. Measured 2026-11-08.

**While the PC is locked, clicks are refused and pictures come out white.** The game itself still runs, and so does the bridge (seen on 2026-12-27, #139).

**A dialog keeps the size it had when it opened, so one that appears at launch is photographed small.**
The debug launcher opens the game at about 518×422, and enlarging the window afterwards with
`window.ps1` does not resize a dialog already on screen. Compare sizes only between dialogs opened
after the resize: on 2026-11-08 one dialog at the same setting measured about 380 pixels wide when
opened before the resize and about 730 after (#96).

**A dialog's text has a fixed box, and only a picture shows whether a text fits.** The stock dialog
centres its text in a box of fixed height, so a text too tall for the box moves up over the title and
loses its last line (`GuiDialog.setOpenDialog` in the decompile). The box's size is kept in a resource
file, not in code. Measured 2026-11-10 (#97): four short lines that wrap to six on screen just fit.

**Two of the four "Couldn't sign in with Steam" reasons can be reached under `run-adl.ps1`.** *Steam
didn't start*: `-WithSteam -SteamId none`, with no server needed. *The server refused*: `-SteamId
99999999999999999999`, a number above every Steam number, which the server answers with `400`; on a
`--steam_id` launch the choice is never remembered. *Steam didn't confirm* and *couldn't check*
(`409`) need the packaged bundle with Steam running. For `409`, start a server that includes
BSF-Custom-Server PR #398, with a made-up `STEAM_WEB_API_KEY` set in its window: Steam turns the key
away, and the server answers `409` at once (measured 2026-11-10, #97). The server takes 5 sign-ins
a minute from one address, so pressing **Try Steam again** quickly gets a `429` within a few presses.
On the launch measured (`--steam true --server …`, no `--factions`), that `429` drops the game to the
main menu signed out, with no message; "Login Failed" appears only once Combat is pressed
(2026-11-10, #97).

### Wait for the game to say it is ready; do not count seconds

A fixed wait before `start_ai_battle` is what the example script does, and it is a guess. The game says
when it is ready, in three messages the tap already carries: the login being answered, the account and
roster arriving, and then a `services/game/location` request — the player landing somewhere.

**The last one is the one that matters, and waiting only for the roster is not enough.** A draft of this
test started the battle as soon as the roster arrived and **the battle silently never started** —
`battle_state` answered `{"inBattle":false}` for two solid minutes with no error raised anywhere.
Waiting for the landing message instead turned that into a battle on the board in nine seconds.

The reason is not that the roster was missing; it had arrived. It is that **the battle was started and
then thrown away.** `FactionsState.handleEnteredState` asks to be told when the faction load finishes
and **never cancels that request** — the class has no `handleCleanup` and never removes the listener. So
whenever the load completes, `factionsHandler` runs *wherever the game has since got to* and calls
`transitionTo(VersusFindMatchState)`, discarding a battle started in between. `Fsm.transitionTo` guards
only on the machine already stopping, so nothing refuses it. Waiting for the landing message means that
jump has already happened and there is nothing left to throw the battle away.

> **The fingerprint, if this ever comes back:** a `/vs/start` with **no** `/vs/cancel` after it. A
> healthy run shows the cancel, because starting the practice battle is what cancels the search.
> Measured across four runs — the three good ones each had one `/vs/start` and a cancel; the failed one
> had two `/vs/start` and no cancel at all, and never reported a battle.

Two things this also settles about `start_ai_battle`: it answers `"ok"` **unconditionally**
(`GameFsm.as`), reporting only that the request was passed on, never that a battle exists — which is the
whole of "no error anywhere". And a battle is confirmed only by `battle_state` saying so.

With the launch arguments `run-adl.ps1` passes, the place the player lands is `loc_versus` — the match
search rather than camp (`--versus_start` → `FactionsState`'s ranked branch, which also returns before
the tutorial check, so an account that has not finished the tutorial still gets here). Note `loc_versus`
itself does not distinguish ranked from a quick match; both send the same word. Two smaller traps in the
same area: the login queue sends a `services/game/location` request too, with a different place, so a
test matching on the request alone can match far too early — check the place, not just the request. And
an offline session never sends one at all, because the game only reports a location when it has a
session key and is not offline.

### Writing the second one — what it will cost, and what to move first

The driver gives a test **transport**: start the game, send a command, wait for a message, poll until
something is true, shut down. What it does not yet give is **steps**. Everything between "the game
launched" and "it is my turn" currently lives inside `first-battle.test.js` as test body — the three
login waits, `start_ai_battle` and the poll for the deploy screen, saying ready, and waiting for a turn
the player controls and has not yet committed.

That is around sixty lines, and the second test starts by copying them. **Including the one wait that
carries a "do not drop this" warning** — the one guarding against the discarded battle above. A warning
that only survives if whoever copies it copies carefully is not much of a warning, which is the argument
for moving those steps onto the driver (`waitUntilReady`, `startPracticeBattle`, `waitForOurTurn`) before
there are two copies of them rather than after. It is a move, not new code.

Three more gaps, named here so the next author meets them on paper rather than at the keyboard. None are
worth building before a second test actually needs them:

- **Nothing reads the board.** "The unit whose turn it is" and "an enemy standing next to this tile" will
  be written by every battle test. They belong next to the driver, not in it.
- **`send` has no "this must have worked" form.** Each acting command needs two checks — that the reply
  came, and that it says `ok` — so a `session.act(...)` that throws with the game's own refusal attached
  would halve the noise. Refusals arrive as ordinary replies with `{ok: false, reason}`, not as errors,
  so the thirty-odd documented refusals in [`mod-bridge.md`](./mod-bridge.md) §5 can all be
  tested with no new machinery at all.
- **The driver cannot tell whether the board is moving.** `waitForOurTurn` is also the "safe to close"
  signal, for the reason in the next section — and a test that moves and attacks is far likelier to be
  mid-walk at shutdown than this one is, because an attack ends the turn and hands it to the computer.

> **All four now exist in some form — beside the driver rather than in it.** The run skill's `driver.js`
> (section 8) has the login steps, a readable board, a "this must have worked" wrapper that stops with
> the game's own refusal, and an "is the board still?" that waits for three readings half a second apart
> to agree. Three matching readings rather than two, because a move is answered when it is *accepted*:
> two readings can agree simply because the walk has not started yet, which would report stillness right
> before a unit sets off. It still catches only movement between tiles, not an animation that moves
> nobody.
>
> **This does not make the second test nearly free, and an earlier draft of this paragraph said it did.**
> These are affordances for an agent reading a terminal: they return sentences — "on the deploy screen
> with 12 units", a formatted board — where a test needs the values themselves, the unit list, the tile.
> Moving them means rewriting every return value from prose into data, and re-adding at least one check
> the driver dropped (the test asserts the account request succeeded; the driver does not). Call it a
> rewrite with the hard thinking already done, which is still worth a great deal — the expensive part was
> never the code, it was learning which waits are load-bearing. The argument above also still stands: the
> wait carrying the "do not drop this" warning is copied rather than shared.
>
> One measurement worth taking across with them: **a move is reported when it is accepted, not when it
> is finished.** A six-step walk answered instantly, still showed the unit on its starting tile a tenth
> of a second later, was two tiles along at one second, and had arrived by three — roughly two tiles a
> second. A test asserting where something stands, or a screenshot meant to show it there, has to wait
> that out.

### Closing the game while a unit is walking hangs it

**This is a real fault in the game, found by the test on its first run** — tracked as
[issue #36](https://github.com/Banner-Saga-Factions/BSF-Client/issues/36). Closing the window mid-battle
starts the game's own exit path, which tears the board down; tearing down a unit that is *still walking*
interrupts the walk, and the interruption sets off a chain that asks the sprite pool for a target
indicator after that pool has been emptied and set to nothing:

```
GameMainAir/exitingHandler -> GameConfig/cleanup -> Fsm/stopFsm -> SceneState/handleCleanup
  -> Scene/cleanup -> BattleBoard/cleanup -> BattleEntity/cleanup
  -> BattleEntityMobility/cleanup -> WalkTilesBehavior/interrupt -> ... -> BattleMove/setExecuted
  -> BattleFsm/turnInRangeHandler -> TargetIndicatorSprite/set url
  -> AnimClipSpritePool/pop -> addPool   ->  TypeError #1009
```

**Name the fault carefully, because the obvious name is the wrong one.** It is tempting to call this
"`AnimClipSpritePool.addPool` reads `pools` after `cleanup` set it to nothing" — true, but that is a
symptom, and fixing that line would not fix the hang. The fault is one level up: **the sprite stores are
torn down while every target marker is still listening to the battle.** `BattleBoardView.cleanup` clears
all three stores and never cleans up its entity views, and the only call to `EntityView.cleanup` — which
is what would unhook a marker — comes from the handler for an entity being *removed*. So each marker
keeps all its listeners through teardown, and the next battle event reaches a store that is now nothing.
Three consequences worth knowing:

- **`BitmapPool.addPool` already has the guard `AnimClipSpritePool.addPool` lacks** (`if(!pools) return
  null;`). Whoever hit this before fixed one sibling and not the other, which is a good sign of the
  shape of the bug and a bad sign for guarding just one more line.
- **Add that guard and the crash moves rather than goes away** — `pop` then returns nothing and the
  reclaim path reads `popped[...]` off the same emptied store.
- **Which class appears in the stack is an accident** of whether that marker was showing a clip or a
  still image; the bitmap store's guard means the same close can land in `BitmapPool.reclaim` instead.

**Why it hangs rather than crashes and exits.** `GameMainAir.exitingHandler` marks the exit as handled
*before* the cleanup loop that throws, and both the `preventDefault()` and the timer that actually calls
`exit()` come *after* it. So the throw strands the shutdown with no route left to finish it, and the
"already handled" mark makes a second attempt return immediately.

Measured both ways: closing while the computer's unit was walking did not complete within twenty
seconds — the game had to be forced — while closing with the board still completed in **1.7 seconds**,
three times over. The walk really is the trigger: a unit is only interruptible between starting a move
and finishing it, and every clean run closed mid-battle with a full board of markers and exited fine.

The test therefore waits for control to come back to the player before closing — a fair thing to check
anyway, since a turn has to come *back* from the computer rather than merely leave the player. Anyone
driving the game by hand can avoid it the same way: **do not close mid-move.** One honest limit: the
bridge does not report whether anything is moving, so "it is the player's turn" is a stand-in for "the
board is still" rather than a direct reading of it.

---

## Related reading

- [`mod-bridge.md`](./mod-bridge.md) — the message contract, the commands, and what a helper program can
  and cannot see.
- [`build-workflow.md`](./build-workflow.md) — building the SWF, why the client runs under the
  modern debug runtime with no audio extension, and the packaged bundle, which has sound.
- [`offline-ai.md`](./offline-ai.md) — what the computer opponent does on its turn, and what it can't do.
- [`battle-engine.md`](./battle-engine.md) — the turn state machine whose names appear in the trace above.
- `misc/Plan-Issue-12-Player-vs-AI-Public-Release.md` — the open blockers, including the damage-overlay
  crash.
