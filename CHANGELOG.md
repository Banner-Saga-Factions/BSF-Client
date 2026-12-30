# Changelog

What changed in this repository, newest first, written so a non-programmer can follow it. Each
entry links to the pull request that made the change.

The one earlier public build was the v2-beta pre-release of 2026-06-17; its download page has since
been removed. Get the current setup file from
[our download page](https://bsf-server.duckdns.org/download).

---

## [Unreleased]

### A small update file replaces only the program

One build now produces both the full setup file (~742 MiB) and a small update file (~8 MiB) that replaces only the program files while leaving art, sound, and saved games untouched.

The update file refuses to run if the game is missing, older than the supported base version, or already newer than the update, and tells the player where to get the full setup file instead. The build also stops if art or sound changed since the saved baseline, so players are not offered an incomplete update. Uninstalling after an update still removes the whole game, and Windows shows the full installed size.

*Technical:* `installer/assets-baseline.json`, `installer/bsf-factions.iss` (`UpdateOnly` mode and `[Code]` checks), `scripts/build-installer.ps1` (`Get-AssetTreeHash`, `-FullOnly`, `-BaselinePath`), `tests/update-installer.test.js`, `docs/build-workflow.md`. The matching download-page change lives in `BSF-Custom-Server`. #141.

## [1.14.0] - 2026-12-27

[Released](https://github.com/Banner-Saga-Factions/BSF-Client/releases/tag/client-v1.2) as a setup file for Windows.

### The game says when a newer version is out

When a newer version is out, a small box at the bottom right of the town says so. **Update** opens our download page
in the browser; close the game before you install. **Later** hides the box until the next start. A new **Updates** button
in the town's options menu (the hammer icon, or Esc) checks whenever you like.

To find out, the game asks the server which version is the newest. It sends nothing about you or your version, and when the
server doesn't answer, the game starts as before. Version 1.13.0 can't do this, so its players will not see the box.

*Technical:* new `SetupVersion.as`, `UpdateCheck.as` and `UpdateNotice.as`; `GameMainAir.as`, `PrivacyLine.as` and
`TownPage.as`. The version is kept in `SetupVersion.as` only: `build-installer.ps1` takes it from the build, and its `-Version`
option is gone. New test: `tests/update-notice.test.js`. `docs/wire-protocol.md` → "The newest version". #139.

### Our version has its own name and icon

The shortcuts, the installer, the line in "Apps & features" and the window title now say "Factions (The Banner Saga Community Version)",
so it is easier to tell apart from the Steam copy. The shortcuts, "Apps & features" and the setup file
show a new icon: two fighters from the game's own art. Updating removes the two shortcuts with the old name.

*Technical:* new `installer/bsf-community.ico`; `installer/bsf-factions.iss`, `scripts/build-installer.ps1`,
the window title in `META-INF/AIR/application.xml`. New test: `tests/installer-name.test.js`. #136.

### The game reaches the community server without its shortcut

Started from its own file instead of the Start-menu shortcut, the installed game went to an old address that no
longer works, and after Combat the loading screen never finished. Now a start with no options does what the shortcut
does: it signs in to the community server and goes straight into the game.

If you start the game with options of your own, add `--server` too. Without it the game looks for a server on your
own PC. The old studio's `--qa` option is gone.

*Technical:* new `CommunityServer.as`, used by `GameMainAir.as`, `GameConfig.as` and `PrivacyLine.as`. New test:
`tests/default-server.test.js`. `docs/architecture.md` → "Boot sequence", step 3. #135.

## [1.13.0] - 2026-12-27

The first setup file, [released](https://github.com/Banner-Saga-Factions/BSF-Client/releases/tag/client-v1.1) for Windows.

### A game build that does not crash when it closes

With sound on, the game crashes when it is closed. The original 2013 game did too, at all 4 closes we tried. The
game has already signed out by then, but Windows often shows an error window. The cause is in the 2013 sound
add-on: Windows removes the sound library while it is still playing. The build script can now package a copy of
the add-on that stays loaded until the game has ended. In 15 test closes with that copy the game did not crash;
with the shipped one it crashed in all 15. This is an option of the build, and it is off unless asked for.

*Technical:* new `scripts/patch-sound-addon.ps1`; `build.ps1 -Target bundle -KeepSoundLoaded`; `build-anes.ps1`
now also works when started from Git Bash, and `build.ps1` refuses a mistyped option. New test:
`tests/sound-addon.test.js`. `docs/architecture.md` → "Why the game crashes when it closes". #124.

### The game's log now mentions many errors that nothing caught

When something failed and no part of the game was ready for it, the log said nothing, so a player's log could
look clean after a fault. Now it gets one line with the kind of error, its number and how often it has
happened. It leaves out the error's own message, which could hold a name. An error that keeps coming back is
written only now and then, so it can't fill the log. The game itself plays as before.

That includes an error in the code that runs when a picture, a screen or a battle animation has just finished
loading, such as the one that hid the turn order bar. At least one kind is still missing: the same for a data
file or a list of sounds.

*Technical:* new `UncaughtErrorLine.as` and `UncaughtErrorWatcher.as`, started from `GameMainAir.as` and, for
each loaded file, `DisplayResourceLoader.as`. New `LoadListenerGuard.as` wraps the listeners for a finished load
in `DisplayResource.as`, `AnimClipResource.as` and `IsoAnimLibraryResource.as`. New tests in
`tests/log-privacy.test.js`. #125.

### The turn order bar shows in battles against another player

The row of unit portraits at the bottom of the battle screen was missing in our battles against another
player with installer 1.12.0, but not in battles against the computer. Now it shows in both.

*Technical:* `BattleHudPageLoadHelper.showInitiative` adds the bar when the battle screen inside `battle.swf`
refuses it. New overlay `BattleHudPage.as`; `InfoBarHelper.as` no longer asks the battle screen for the bar.
New test: `tests/turn-order-bar.test.js`. Part of #51.

### Notes on why the game can crash after a few battles

The game keeps the art of every battle until it closes. In our tests our rebuilt game, limited to
2 GB of memory like the original, crashed while loading its third or fifth battle. With its normal
4 GB it got through six, each left after 30 seconds. Nothing in the game changed here: the
measurements are written down in the architecture guide.

*Technical:* `docs/architecture.md` → "Memory: loaded art is never freed" (#87).
[#123](https://github.com/Banner-Saga-Factions/BSF-Client/pull/123).

### Save, load and delete parties on the Proving Grounds screen

The Proving Grounds now has five places to keep a party, left of your roster. Save puts your current party in
one under a name you choose. Load brings it back in one click. Delete empties the place. The game asks before
it replaces or deletes a saved party.

If you no longer have one of the units, Load brings back the others and tells you. It does not load a party
that breaks the limit on units of one kind. In a window that is close to square, press the "Saved parties"
button under "Limits" to open the list.

Your parties are kept on the server, so they are there on any computer you sign in from. The server you play on
must be new enough to keep them; on an older one the list says it could not be fetched.

*Technical:* new `SavedPartiesPanel.as`, `SavedPartyNameBox.as`, `SavedParties.as` and three requests; new
overlay `ProvingGroundsPage.as`. Load goes through the game's own party change, so the usual
`party/arrange` request stores it. New test: `tests/saved-parties.test.js`. #91.

### The game shows where to read the privacy policy, and stops calling the old studio

A line at the bottom right now reads "Privacy policy: https://bsf-server.duckdns.org/privacy".
Clicking it opens the page in your browser.
The small cross closes the line until the next launch.

The original game also asked the old studio's website for a news file on every launch, which showed that
website your internet address and game version. The file is long gone, so nothing is lost: the game no
longer asks. With no news to show, the empty news window no longer opens by itself after you sign in, and
the News button in the options panel does nothing.

*Technical:* new `src/game/gui/PrivacyLine.as`, added last in `GameMainAir.doSetup` and placed by
`resizeHandler`. New overlay `src/game/cfg/GameConfig.as` sets an empty `NewsDef` instead of loading
`news.json`, and its `showNews` returns when there are no entries. New test: `tests/privacy-line.test.js`. BSF-Custom-Server #377.

### A helper that plays one side of an online test battle

Checking a change in the real game used to need a person to play each online battle. A new helper plays this
PC's side of an online battle on a local or test server; the other side is a second device. It is for
testing only and never ships with the game.

*Technical:* new `scripts/mod-host/online-player.js`; the `run-bsf-client` skill says when to offer it.
[#115](https://github.com/Banner-Saga-Factions/BSF-Client/pull/115).

### The game's log no longer holds your sign-in, your chat or your Windows name

Players share the game's log when they report a bug, and it held things nobody should share: the key
that proves you are signed in, what you and others wrote in chat and who wrote it, your full Steam ID,
and your Windows user name inside folder paths. Those are now left out or replaced by a marker such as
`[session key]`. A Steam ID keeps its last four digits. Player numbers stay, because two players' logs
of the same broken battle are matched by them; for a Steam player that number can be turned back into
the Steam ID. Signing in, chat and battles work as before; only the
log's text changed. Logs made by earlier versions still hold all of this, so don't share an old one
without removing it.

*Technical:* every log line goes through the new `CleaningLogger.as`, which cleans it with the new
`LogPrivacy.as`. The first version put that step in `Logger.as`, where it never ran in the packaged game: the
sound add-on carries its own `Logger`, which replaces ours. `tests/addon-classes.test.js` now fails when a
patched file has the same class name as one in an add-on.
`LogPrivacy.as` reuses the mod bridge's list of secret fields and adds chat text and player names. The lines in
`Credentials.as`, `AuthTxn.as`, `LogoutTxn.as`, `Chat.as` and `AuthState.as` that printed a key, a name
or a player's message no longer do. The mod bridge also hides the Steam proof in the sign-out request
(`steam_ticket`) and the session key in web addresses. New test: `tests/log-privacy.test.js`. Issues #64
and #95.

### After "the server couldn't check your Steam account", the game offers to try Steam again

When the server couldn't check a Steam account just now, a fault that usually passes, the "Couldn't
sign in with Steam" question offered only **Sign in with Discord** or **Quit**. Trying Steam again
meant closing the game and starting it again. The question now offers **Try Steam again** and **Sign
in with Discord**, and closing the window still quits. Trying again asks Steam for a fresh proof
that you own the account, and if the server still can't check it, the question comes back. The game
never tries again by itself, and choosing Discord after this fault is still not remembered. The
log now keeps only each Steam proof's number and length, not the proof: players share their logs.

*Technical:* `PreAuthState.as` moves the sign-in choice out of `handleEnteredState` into
`chooseSignIn()`, which the retry runs again, because the state machine ignores a move to the state
it is already in. Before taking a new proof, it cancels the old one (`SteamUser_CancelAuthTicket`).
`AuthState.isUncheckedSteamSignIn` now catches every `409` on a Steam sign-in, not only the first in
a run. The stock `STEAM TICKET=` log line in `chooseSignIn()` prints the proof's length instead of
the proof. Issue #97, Wave 2.

### "Couldn't sign in with Steam" says what to do when Factions isn't in your Steam library

A Steam account that doesn't own Factions fails at the same point as a closed Steam, and the game
can't tell the two apart. The message used to say "Steam isn't running" and "start Steam
first", which is the wrong advice for someone who doesn't own the game on Steam. It now names both
causes, with one action for each: no Factions on Steam, sign in with Discord; have it on Steam, quit,
start Steam, then restart the game. The other reasons are reworded the same way, and a cancelled
Discord sign-in says that Retry signs in with Discord again, and that Disconnect-then-Steam is for
players who have Factions on Steam.

*Technical:* text only in `PreAuthState.showSteamFailedDialog` and the two cancel messages in
`DiscordSignIn.as`. The four reasons, and when Discord is remembered, are unchanged. Issue #97, Wave 1.

### A town button switches between signing in with Steam and with Discord

The options panel in town (the hammer icon, or Esc) has a new button, **Signin: Steam** or **Signin:
Discord**, showing how the game will sign in next time. Clicking it switches to the other one, and
the change applies from the next launch. Steam and Discord stay separate accounts. To make room, the
panel's five text buttons are drawn a little smaller.

*Technical:* overlays `TownPage.as`, which builds a new copy of the panel's own button design
(`gui.battle.option.button` in `strand_options.swf`) and flips `signin_route` through
`DiscordSignIn.saveRoute`. Not shown in kiosk mode or on `--steam_id` / `--steam false` launches. Issue #96, Wave 2.

### The game asks before signing in with Discord, and remembers the answer

When Steam couldn't be used, the game switched to Discord by itself, so a Steam owner who forgot to
start Steam landed in a new, empty account. Now it says why and offers **Sign in with Discord** or
**Quit**. Discord is remembered, except when the server only couldn't check Steam just now.
Cancelling a remembered Discord sign-in offers **Try Discord again** or **Use Steam next time**.
These messages are drawn larger than stock. A player whose Steam works sees nothing new.

*Technical:* overlays `PreAuthState.as`, `AuthState.as` (a `409` from the shortcut now shows at
launch), `StartState.as`; `DiscordSignIn.as` holds `signin_route`. `--steam false` and kiosk mode
skip the question; `--steam_id` asks only after a refused or unchecked number and never touches the
saved choice. Issue #96, Wave 1.

### The computer can now play both sides of a practice battle

For testing, the computer can now play the player's side of an offline practice battle too, so one
way of thinking can play another head to head. The old measuring stick, a simple scripted player,
was losing every battle, so it could no longer tell a better opponent from a worse one. The switch
works only offline, and normal play is unchanged. In the first runs the look-ahead opponent won all
8 battles on one test account and lost 6 of 8 on the other.

*Technical:* new `ModAiSides.as`, overlay `BattleStateNextTurn.as`; per-side `ModAiBrain.as`; bridge
`set_ai_sides`; runner `--spectate`. Issue #31, Wave 4a.
[#90](https://github.com/Banner-Saga-Factions/BSF-Client/pull/90).

### Players without a working Steam can sign in through Discord

The game used to need Steam to sign in: without it, it sat on "Authenticating…" for ever, or
showed "Steam Error" and closed. It still tries Steam first. When Steam will not start, gives no
proof, or the server refuses that proof, it can now sign in through Discord: it shows a short code and
opens the server's page in the browser; the player checks the code, presses Continue, then
Authorize, and the game carries on by itself. Retry opens the page again. Cancel, or a sign-in that
runs out of time or fails, shows the game's "Login Failed" box with the reason, and its Retry starts
afresh. The secret part of the sign-in stays out of the game's log and the channel helper programs
read.

*Technical:* new `DiscordSignIn.as`, `DiscordHandoffTxn.as`, `DiscordPollTxn.as`; overlays
`StartState.as`, `AuthState.as`, `PreAuthState.as`; `ModBridge.as` hides a quoted `key` field;
`run-adl.ps1 -SteamId none -WithSteam`. BSF-Client #2; server half BSF-Custom-Server #386.
[#89](https://github.com/Banner-Saga-Factions/BSF-Client/pull/89).

### The computer opponent now thinks one move ahead

In offline practice battles the computer opponent used to pick each move only for what it does now.
Before it commits, it now also asks what the enemy who acts next could do back to it, and marks a
move down by that much. So it is less likely to leave a unit where the next enemy can finish it. The
old way of thinking is still there behind a developer switch, which the match runner uses to compare
the two on the same build. In 4 test battles per brain on each of two test accounts, the new one kept
as many or more of its units alive (3.25 of 6 against 0.50 on one account, 3.75 against 3.25 on the other),
walked into none of the free kills the runner counts in those battles, and showed no errors. The first account's numbers swing widely from run to
run, so most of that gap is chance. The docs now also say how to start practice battles with a chosen
brain and speed, against the match runner's scripted player or by hand.

Units that stand still or box in their friends, seen while watching these runs, are written up as
the next step and not fixed here.

*Technical:* `AiModuleDredge.as` opens one seam (`pickPlan`); new `AiModuleSearch.as`, `ModAiBrain.as`
(default `search`); `BattleStateTurnAi.as` builds the chosen brain; bridge command `set_ai_brain`;
runner `--brain`; new `scripts/mod-host/script.play-vs-brain.example.json`. Docs: `offline-ai.md`,
`match-runner.md`, `mod-bridge.md`, `patch-inventory.md`, `misc/Plan-Improve-Battle-AI.md` (Wave 4,
Wave 4b). BSF-Client #31, Wave 4.

### The computer opponent now uses its units' special abilities

In offline practice battles the computer opponent only ever used its units' basic attacks. It now also
tries each special ability that hits a single enemy, such as the Warmaster's Sundering Impact and the
Thrasher's Bloody Flail, and uses one when that move scores best. It uses them at the same level a
player with that unit could, no higher. Other specials are not used yet. A possible fault that could
leave the board stuck in the opponent's "imagining a move" mode is also fixed (never seen; issue #78
tracks a second loose end there). In four test battles on a party of promoted units it chose a
special 11 times, without errors.

*Technical:* overlays `AiModuleBase.as` (the specials list, the level cap, a first-turn log of the
computer's units' abilities), new overlays `AiModuleDredge.as` (the special passes) and
`BattleAbility.as` (`getStatChange` undoes pretend mode when it fails). Docs: `offline-ai.md`,
`patch-inventory.md`, `driving-the-client.md` §1, `mod-bridge.md`, `misc/Plan-Improve-Battle-AI.md`.
BSF-Client #31, Wave 3b.

### The match runner's practice battles now play out differently each time

The match runner measures the computer opponent by playing practice battles against it. Some of its battles kept
replaying turn for turn, so four battles were really two or three. Its scripted player now sometimes takes
its second-best option instead of its best, and breaks ties at random. The random choices come from a
recorded number, but a repeat run can still differ. The old fixed play is still one switch away. The
runner can also sign in as another local test account, whose units have special abilities to test with.
In two runs of eight, every battle differed. Nothing about how the opponent decides has changed.

*Technical:* `scripts/mod-host/runner.js` gains `--seed`, `--variety` and `--steam-id`,
and records the account, seed and variety. Docs: `match-runner.md`, `misc/Plan-Improve-Battle-AI.md`.
BSF-Client #31, Wave 3a.

### The computer opponent now sees danger from units standing next to it

The computer opponent in offline practice battles kept walking its units into free kills. Its "can that
enemy reach me?" check left out both ends of an attack's reach, so it never saw danger from a sword
or axe. It also missed exact kills, counted the moving unit as its own friend, and added
one score twice. All four are fixed. Against the match runner's harder scripted player it went from
winning 2 of 4 battles to 4 of 4, though that second run was also sped up, so two things changed.

The match runner can now play battles about twice as fast through a developer-only switch, refused
in online battles. It also counts units the computer throws away.

*Technical:* `AiPlan.as` (inclusive range test, kill at `>=`, `computePositionalWeight` friends term,
`WEIGHT_FOCUS`), `AiModuleBase.buildEnemyArray` (caster out of `friends`); new `ModGameSpeed.as`,
`GameWrapper.as` and `BattleStateTurnAi.as` overlays, bridge command `set_game_speed`; runner `--speed`
and `computerSuicides`. Docs: `offline-ai.md`, `patch-inventory.md`, `mod-bridge.md`,
`match-runner.md`. BSF-Client #31, Wave 2.

### A helper that plays practice battles by itself, to measure how strong the computer opponent is

Making the computer opponent stronger (issue #31) needs a number to judge it by. A new helper, the
match runner, starts the real game, plays one side of offline practice battles with a fixed simple
strategy, and counts who wins. Its first runs showed that a second battle starts without restarting
the game, that every battle rolls new dice, and that the unchanged opponent beat the simple player in
all 8 baseline battles. So a second player, one that also uses the armor attack, was added to measure
against. The game's battle report now includes each unit's size so the runner aims correctly. Nothing
about how the opponent decides has changed.

*Technical:* new `scripts/mod-host/runner.js` and `docs/match-runner.md`;
`ModBattleControl.describeUnit` adds a read-only `size`; plan rewritten in
`misc/Plan-Improve-Battle-AI.md`. BSF-Client #31, Wave 1.
[#71](https://github.com/Banner-Saga-Factions/BSF-Client/pull/71).
### Our rebuilt game now has a Windows installer

The licence for the toolkit the game is built with does not allow handing out a game that runs
without being installed. So our rebuilt game now comes as one setup file. It installs for the
current user without asking for admin rights, and adds a Start-menu entry and an uninstaller.
Uninstalling leaves saved games and any Steam copy alone. Tested on 2026-10-16: install, play
with sound, reinstall over an installed copy, and uninstall. Nothing is published yet.

*Technical:* new `installer/bsf-factions.iss` (Inno Setup 6.3 or later) and `scripts/build-installer.ps1`;
see `docs/build-workflow.md` → "Windows installer". BSF-Custom-Server #47, Wave 3a.

### Our rebuilt game can now be packaged as a folder that starts on its own, with sound

Until now our rebuilt game could only run through a developer tool, and it was silent there. One
command now builds the game's folder: the game, its own copy of the runtime it needs, and the
sound and Steam add-ons. You copy the art and sound folders beside it from a Steam install.
Tested on 2026-10-16:
- Music and battle sounds play.
- The offline practice battle starts.
- With Steam running, a Steam account signs in.

Nothing is published yet: the download comes later, and first the developer kit's licence
terms on unpacked-and-run programs need a decision.

*Technical:* `scripts/build.ps1 -Target bundle` (captive runtime bundle, `-arch x86`, AIR SDK 51.3.2),
new `scripts/build-anes.ps1`, `scripts/run-adl.ps1 -Bundle`, `BSF_BUNDLE=1` in
`tests/lib/game-session.js`. BSF-Custom-Server #47, Wave 2.

### Every pull request now gets a report on broken links and script problems

This repository had no automatic checks. Each pull request now gets a summary page listing links
between documents that point at a missing file or heading, and problems found in the PowerShell
scripts. The checks only report and never block a merge. A check that failed to run says "TOOL DID
NOT RUN" instead of looking clean. The first run found 300 links that resolve and none broken, and
7 script findings. The game build is not part of it and stays on your own PC. None of this changes
what the game does.

*Technical:* `.github/workflows/quality-report.yml` (lychee, PSScriptAnalyzer),
`PSScriptAnalyzerSettings.psd1`.
[#62](https://github.com/Banner-Saga-Factions/BSF-Client/pull/62).

---

## Before this file existed

This file was started on 2026-10-11. Earlier changes are listed in one line each, taken from what their pull request said it did.

### September 2026

- Point readers at the page that now holds the reference tables ([#55](https://github.com/Banner-Saga-Factions/BSF-Client/pull/55))
- Correct what the docs say about running two copies of the game on one PC ([#52](https://github.com/Banner-Saga-Factions/BSF-Client/pull/52))
- Compile-check each commit once instead of twice, without letting a broken build through ([#48](https://github.com/Banner-Saga-Factions/BSF-Client/pull/48))
- Point the 32-bit account number rule at where it is actually written ([#46](https://github.com/Banner-Saga-Factions/BSF-Client/pull/46))
- Correct nine wrong statements about the game's launch switches ([#43](https://github.com/Banner-Saga-Factions/BSF-Client/pull/43))
- Document all of the roughly 40 launch switches, not just seven ([#41](https://github.com/Banner-Saga-Factions/BSF-Client/pull/41))

### August 2026

- Drive the game to any screen, photograph it, and write down what that taught us ([#38](https://github.com/Banner-Saga-Factions/BSF-Client/pull/38))
- Give the client its first test: it plays a practice battle by itself ([#37](https://github.com/Banner-Saga-Factions/BSF-Client/pull/37))
- Let a helper program play a whole battle without a mouse ([#35](https://github.com/Banner-Saga-Factions/BSF-Client/pull/35))
- Point reviewers at the real game when a claim is about what the game does ([#34](https://github.com/Banner-Saga-Factions/BSF-Client/pull/34))
- Write down why the offline opponent plays weakly, and track the plan to fix it ([#33](https://github.com/Banner-Saga-Factions/BSF-Client/pull/33))
- Keep the local Claude notes folder out of the repo's file list ([#32](https://github.com/Banner-Saga-Factions/BSF-Client/pull/32))
- Give this repo a review habit, including one reviewer briefed to disprove ([#30](https://github.com/Banner-Saga-Factions/BSF-Client/pull/30))
- Drive the client for testing over the mod bridge, and close the credential leak ([#28](https://github.com/Banner-Saga-Factions/BSF-Client/pull/28))
- Stop the launcher's log file being read as today's output, and fix the practice-key note ([#27](https://github.com/Banner-Saga-Factions/BSF-Client/pull/27))
- Correct what this repo says a unit fights with in battle ([#26](https://github.com/Banner-Saga-Factions/BSF-Client/pull/26))
- Write down how to run the game and check a change with your own eyes ([#24](https://github.com/Banner-Saga-Factions/BSF-Client/pull/24), [#25](https://github.com/Banner-Saga-Factions/BSF-Client/pull/25))
- Say what the server now answers when you join a room that is gone ([#23](https://github.com/Banner-Saga-Factions/BSF-Client/pull/23))
- Correct what these documents say about re-sending, the reconnecting banner, and offline battles ([#20](https://github.com/Banner-Saga-Factions/BSF-Client/pull/20))
- Correct who checks the turn checksums: the game does, not the server ([#19](https://github.com/Banner-Saga-Factions/BSF-Client/pull/19))

### July 2026

- Correct what these docs say about our server, and about the gap between the game's check-ins ([#18](https://github.com/Banner-Saga-Factions/BSF-Client/pull/18))
- Document the data model, the offline opponent, and the mod bridge ([#17](https://github.com/Banner-Saga-Factions/BSF-Client/pull/17))
- Document what a player sees: screens, artwork, and where the build differs from the source ([#16](https://github.com/Banner-Saga-Factions/BSF-Client/pull/16))
- Add a beginner's guide to how the client works and fix out-of-date facts ([#15](https://github.com/Banner-Saga-Factions/BSF-Client/pull/15))
- Point the client guide at the shared plain-language rule ([#14](https://github.com/Banner-Saga-Factions/BSF-Client/pull/14))

### May and June 2026

- Add a link rule for documents that point into the server repository ([#11](https://github.com/Banner-Saga-Factions/BSF-Client/pull/11))
- Fix dead links between the two repositories in the client documents ([#10](https://github.com/Banner-Saga-Factions/BSF-Client/pull/10))
- Add decoded spearman ability and class reference data for modding ([#9](https://github.com/Banner-Saga-Factions/BSF-Client/pull/9))
- Fix the build and decompile scripts for the decompiler's new location; document the signing certificate ([#8](https://github.com/Banner-Saga-Factions/BSF-Client/pull/8))
- Add a full set of documents for the patched client ([#5](https://github.com/Banner-Saga-Factions/BSF-Client/pull/5))
