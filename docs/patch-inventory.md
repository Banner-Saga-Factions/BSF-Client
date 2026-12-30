# Patch inventory — everything in `bsf-client/src/`

## Co-Authored-By: Claude <noreply@anthropic.com>

This is the **complete, durable map** of what our fork actually changes. `src/` holds the patch files
that get overlaid on the freshly-decompiled `_decompiled/` tree at build time (see
[`architecture.md`](./architecture.md) → "The patch-only repo model"). Every pillar doc links here for
its "where does our fork touch this?" answer, so this is the single source of truth — not a table
buried in a plan.

## The shape of `src/`

| What | Count | Notes |
|---|---|---|
| Patched/added `.as` overlays | **75** | The behavior + repair surface below. |
| Embedded font glyph data | 3 `.cff` | `src/_assets/*.cff` — the outlines the three font wrappers re-embed. |
| AIR descriptor | 1 | `META-INF/AIR/application.xml` — **outside `src/`**; declares the `extendedDesktop` profile (needed by the mod bridge's NativeProcess) and lists the platform ANEs (Adobe Native Extensions — bundled native-code plugins, e.g. Steamworks and FMOD). No `bsf://` link is needed: the Discord sign-in opens the browser and asks the server until the player is done. The window title is our version's own name, without a number (#136). |

**Two kinds of patch.** About a sixth of the 75 overlays change **no behavior at all** — they are
faithful repairs of code the JPEXS decompiler mangled (illegal class names, lost imports, raw
bytecode opcodes). The rest are real fork changes: signing in without Steam, offline AI, the mod
bridge, gui compatibility, a notice when a newer version is out, and a log that is safer to share. Each row below says which it is.

> **`DiscordSteamworks.as` was never built.** Older plans mention a `DiscordSteamworks` driver. It
> does not exist and is no longer planned: the Discord sign-in is six of the `src/` files in the next
> section, and no Steam stand-in feeds Discord through the Steam path.

---

## Sign-in & startup (9)

The game tries Steam first. When Steam gives nothing usable it says why and asks whether to sign in
through Discord or quit; it never moves to Discord by itself (BSF-Client issues #2 and #96). Choosing
Discord there is remembered for later launches, in the game's settings file under `signin_route`; a
button in the town options panel switches it either way. The
flow, and the routes it uses, are in [`wire-protocol.md`](./wire-protocol.md) → *Discord sign-in*.

| File | What changed | Why |
|---|---|---|
| `src/GameMainAir.as` | The AIR entry point and top of the boot spine (see [`client-overview.md`](./client-overview.md)). | Overlaid so the boot path can wire the fork's additions, `[Inference]` from its imports (`FmodSoundDriver`/`NullSoundDriver`, `SteamworksAne`, `GameWrapper`, `GameConfig`). Its commented patches add the privacy line above the pages and place it when the window changes size (BSF-Custom-Server #377), and start `UncaughtErrorWatcher` as soon as there is a log (#125). A start with no options at all gets the ones in `CommunityServer`, and `--qa` is gone (#135). Last of all it asks for the newest version, and adds `UpdateNotice` when there is one (#139). |
| `src/game/cfg/CommunityServer.as` | **New file.** The community server's address, this PC's address, and the options a start with none is given. | #135. Started from its own `.exe`, the game went to the old studio's server and its loading screen never finished. A new class name, so no add-on can replace it. |
| `src/game/session/states/StartState.as` | When Steam will not start, swaps in the do-nothing Steam stand-in (`NullSteamworks`, the one `--steam false` uses) and carries on, instead of the stock "Steam Error" dialog that closed the game. Notes whether the game was started with `--steam false`, which looks the same once the stand-in is in. | A player without Steam can still reach the Discord sign-in, and `--steam false` can skip the question. |
| `src/game/session/states/PreAuthState.as` | Goes straight to Discord when Discord is already this run's way in, with `--steam false` (unless `--steam_id` is also given), or when Discord is the saved choice. Otherwise Steam proof first, as stock. Where the stock game would show "Authenticating…" and wait forever — no Steam id, or no proof — and after a proof the server refused or could not check, it shows "Couldn't sign in with Steam" with the reason and [Sign in with Discord] [Quit]. When the server could not check Steam, the buttons are [Try Steam again] [Sign in with Discord] instead: trying again cancels the old Steam proof, asks Steam for a new one and sends it (#97). The log shows each Steam proof's number and length, not the proof itself (#97), and the proof is kept out of every other log line (#95). With no Steam id, the reason names both possible causes, Steam closed or a Steam account without Factions, since the game can't tell them apart (#97). Choosing Discord saves it, except when the server could not check Steam (a passing fault) or on the `--steam_id` test route, which never reads or writes the saved choice. Kiosk mode keeps its stock ending. The question is drawn 1.75 times the size of a stock dialog. | The stock game has no username/password screen, so that wait never ended. Asking first keeps a Steam owner whose Steam is closed out of a new, empty Discord account (BSF-Custom-Server #391). |
| `src/game/session/states/AuthState.as` | A Steam sign-in the server refuses (`401` or `400`), or could not check (`409`), goes back to PreAuthState's question at once, instead of being swallowed and sent again later — or, for a `409` in a game started from the shortcut, instead of reaching the main menu signed out with no message. Only the first refusal in a run counts. Every `409` counts (#97). Kiosk mode keeps the stock handling of a `409`. A Discord sign-in is never sent twice: when its connection fails, or on a `404` or a `5xx`, it goes to "Login Failed". Its log line no longer prints the account name (#95). | Covers "Steam is running but its proof is refused" and "the server cannot reach Steam right now". |
| `src/game/session/states/DiscordSignIn.as` | **New file.** One hand-off: asks the server for a code, opens the page in the browser, shows the code with Retry / Cancel, asks "done yet?" every two seconds, then signs in with `password = "discord:<key>"`. Every way it ends without signing in lands on the stock "Login Failed" dialog, except Cancel while Discord is the saved choice (and the game wasn't started with `--steam false` or `--steam_id`): that offers [Try Discord again] [Use Steam next time], and the second saves Steam and closes the game. Its dialogs are drawn 1.75 times stock size (`enlarge`). It opens only an `http` or `https` address. Also holds the saved choice (`signin_route`, read and written through the game's own settings store, written to disk at once) and the per-run flags the sign-in states share. The hand-off key is kept out of the log (#95). | The client half of the server's Discord hand-off, and the way back to Steam for a player who chose Discord. |
| `src/game/gui/page/TownPage.as` | Adds a **Signin: Steam / Discord** button (written without a space so it fits the button) to the town options panel (the hammer icon, or Esc), above Quit. It shows the saved choice; clicking it switches `signin_route` and says the change applies from the next launch. Also adds an **Updates** button, which asks the server for the newest version and says what it found (#139). The panel is one fixed drawing with room for four text buttons, so five are drawn at 85% size and six at 70%, spread over the same space. Each button is a new copy of the panel's own button design, made from app code (see [`architecture.md`](./architecture.md) → *Adding to a resource SWF's panel without editing it*). Signin is not shown in kiosk mode or on a `--steam_id` or `--steam false` launch, which ignore the saved choice. A panel that doesn't look as expected gets neither button, and the town carries on. | The panel's own code (`StrandOptions`) lives in `gui/strand_options.swf` and cannot be patched from `src/`, so the buttons are added by the page that loads the panel (BSF-Client #96, Wave 2). |
| `src/game/session/actions/DiscordHandoffTxn.as` | **New file.** The "start a hand-off" request. Marks its reply as handled so the key never reaches the game's log. | — |
| `src/game/session/actions/DiscordPollTxn.as` | **New file.** The "done yet?" request, with the key in a JSON body. | — |

## Mod bridge (6)

| File | What changed | Why |
|---|---|---|
| `src/engine/mod/ModBridge.as` | **New file.** A bidirectional bus to an external mod-host process launched via NativeProcess: one JSON object per newline-terminated line, a command registry, and a restart/shutdown lifecycle. If the host is missing it marks itself failed once and every emit becomes a cheap no-op. Starts either `mods/host.exe` or whatever `mods/host.json` names, so a host can be a script. Strips secret values (`password`, `steam_auth_ticket`, `steam_ticket`, `session_key`, `steamCredentials`, and the Discord hand-off `key`) from every line in both directions, and the session key from every web address. | The fork's non-Stoic scripting hook, and the control channel for testing. Full wire protocol is in the file's own doc block; narrative in [`mod-bridge.md`](./mod-bridge.md). |
| `src/engine/mod/ModBattleControl.as` | **New file.** Eight bridge commands: `battle_state` reads the live battle (units, sides, tiles, how many tiles each unit covers, current-versus-base stats), `battle_deploy_ready` gets past the deploy screen (which an offline battle never leaves on its own), `battle_end_turn` ends the turn in progress, `battle_move` walks the active unit to a named tile, `battle_attack` has it swing at another unit, `set_game_speed` fast-forwards the game (below; refused above normal speed except in an offline battle), `set_ai_brain` picks the computer opponent's brain (`ModAiBrain`, below), and `set_ai_sides` lets the computer play the player's side too (`ModAiSides`). Registered from `GameFsm`. Reaches the battle through one untyped hop so an engine-layer class need not depend on game-layer `SceneState`. Each of the four that change something makes the same calls the mouse would, so in an **offline** battle none of them reaches the server — used on a local turn in an online battle they send exactly what the mouse would. Since Wave 4a (issue #31) an eighth, `set_ai_sides`, has the computer play the player's side of an offline battle too (`ModAiSides`), and `set_ai_brain` takes a `side` and the near-best `margin` and `seed`. | Lets a test play and check a whole battle without synthesising mouse clicks — see [`driving-the-client.md`](./driving-the-client.md) → "Two channels". |
| `src/engine/core/http/HttpAction.as` | Taps every outbound request (`doSend`) and raw response (`onResponseReceived`) into `ModBridge`, lazy-starting the host on the first transaction (`:141–142`). Cleans a refused request's reply before cutting it to 500 characters for the log (`debugResponseString`, #95). | Lets a mod observe all server traffic without touching each individual action. |
| `src/engine/mod/ModGameSpeed.as` | **New file.** Holds one number, how many times faster than normal the game clock runs (1 to 8, normally 1). Read by `GameWrapper` and `BattleStateTurnAi`; set only by the bridge's `set_game_speed`. | BSF-Client #31 — a developer fast-forward so the match runner ([`match-runner.md`](./match-runner.md)) can play its battles faster. A separate class so the game's main loop does not depend on the bridge. |
| `src/engine/mod/ModAiBrain.as` | **New file.** One switch: which brain the offline computer opponent thinks with, `dredge` (the original planner) or `search` (the same planner plus a one-move look-ahead, the default). Read by `BattleStateTurnAi` as each computer turn starts; set by the bridge's `set_ai_brain`. Since Wave 4a, one setting per side (`computer`, `player`), and the near-best pick for measuring runs: a margin (0, off, by default) and a random-number generator of its own, seeded over the bridge, separate from the game's dice. | BSF-Client #31, Wave 4 — lets the match runner compare both brains on one build. A bridge setting rather than a setting in `BattleFsmConfig`, because a second, stale copy of that class ships inside `gui\battle_initiative.swf` ([`architecture.md`](./architecture.md) → "Resource SWFs and runtime class resolution"), and because a static setting needs a rebuild to flip. |
| `src/engine/mod/ModAiSides.as` | **New file.** One switch: whether the offline computer also plays the player's side (AI vs AI). Off by default; set by the bridge's `set_ai_sides`; read by `BattleStateNextTurn` as each turn starts and ignored in an online battle. | BSF-Client #31, Wave 4a — lets one brain play another head to head, the yardstick for later AI waves. |

## Log privacy (9)

Players share the game's log to report bugs, so it must not hold anything that lets someone sign in as
them or shows who they are (BSF-Client #64, #95).

| File | What changed | Why |
|---|---|---|
| `src/engine/core/logging/LogPrivacy.as` | **New file.** The rules. Removes registered secrets (session key, Steam proof, Discord hand-off key), the JSON fields `ModBridge` calls secret, chat text and player names in JSON, a session key in a web address, all but the last four digits of a Steam ID, and the Windows user name in a path. If a line can't be checked, a marker is logged in its place. | One place to read and test: `tests/log-privacy.test.js` runs this source without the game. |
| `src/engine/core/logging/CleaningLogger.as` | **New file.** A `Logger` whose `debug`, `info` and `error` pass their text through `LogPrivacy.scrub` first. `GameWrapper` makes it. | Every line goes through here, so error dumps and lines added later are covered too. A new class rather than a patched `Logger`, because the sound add-on's own `Logger` replaces ours in the packaged game ([`architecture.md`](./architecture.md) → "The add-ons replace same-named classes too"). |
| `src/engine/core/logging/UncaughtErrorLine.as` | **New file.** The words of the line for an error that nothing caught, and the limits on repeats. It is given only the kind of error and its number. | #125. `tests/log-privacy.test.js` runs this source without the game. |
| `src/engine/core/logging/UncaughtErrorWatcher.as` | **New file.** Listens for errors that nothing caught, in the main file (`GameMainAir`) and in every loaded file (`DisplayResourceLoader`), and writes that line. `LoadListenerGuard` hands it the errors it cannot hear. It never reads the error's message and never cancels the event. In the packaged game it misses errors in code that runs when a data file or a sound list has just finished loading. | #125. A player's log said nothing about any such error ([`architecture.md`](./architecture.md) → "Who hears an error that nothing caught"). |
| `src/engine/core/logging/LoadListenerGuard.as` | **New file.** Wraps each listener for a finished load, so that an error in it is noted and then thrown again. A load that had already finished calls its listener without the wrapper. Each picture, screen or animation has its own, which also finds the wrapper again when the listener is removed. | #125. In the packaged game nothing hears such an error ([`architecture.md`](./architecture.md) → "Who hears an error that nothing caught"). |
| `src/engine/session/Credentials.as` | Registers the session key as it is set. The log line keeps the user number and drops both names and the key. | The user number is how two logs of one broken battle are matched. |
| `src/engine/session/Chat.as` | The two "received" log lines give the room, and the length or enter/exit, instead of the text and the name. A chat line the server itself wrote is still printed. | A chat line is plain text, which no general rule can recognise. |
| `src/game/session/actions/AuthTxn.as` | Its three log lines drop the player's name and the session key. | — |
| `src/game/session/actions/LogoutTxn.as` | Its log line drops the session key. | — |

## Offline player-vs-AI (14)

The self-contained battle against the game's dormant AI. It reuses the same battle FSM + per-turn sync
hash as multiplayer ([`battle-engine.md`](./battle-engine.md)); design write-up in [`offline-ai.md`](./offline-ai.md).

| File | What changed | Why |
|---|---|---|
| `src/game/session/states/AiBattleLoadState.as` | **New file.** Loads an offline battle vs the dormant AI (`extends SceneLoadState`). Sets no opponent name → the battle computes `isOnline=false` → the battle **engine** makes zero server calls (the session poll and screen report carry on). Two modes: player-vs-AI and AI-vs-AI spectator. | The entry point for the whole offline feature. |
| `src/engine/battle/fsm/aimodule/AiModuleBase.as` | Guards a null `atkStr`/`atkArm` for a unit that lacks that stat, during AI target scoring (`:64`). Keeps scenery props out of the unit lists (`:181`). Leaves the unit taking its turn out of its own friends list (`:191`). Builds each unit's list of specials that hit one enemy (`buildSpecials`, `:75`). Caps a special's level by the player's rule, the unit's special stat and its willpower, instead of its rank (`findPlans`, `:268`). Writes the computer's units and their special abilities to the game log on its first turn of a battle (`logSideActives`, `:104`). | `[Inference]` BSF-Client #12 — an armor-only unit crashed the AI's scoring. `[Inference]` BSF-Client #31 — counted as its own friend, the unit was marked down for every step away from its own square; the specials list feeds the special passes in `AiModuleDredge`; with the rank cap the computer could use a special up to one level higher than a player with the same unit (the game sets the special stat to rank − 1). |
| `src/engine/battle/fsm/aimodule/AiPlan.as` | Guards a null ability returned by `getFirstAbilityByTag(ATTACK_STR)` during AI planning (`:279-280`). Four changes to how the opponent scores a move (BSF-Client #31): the "is that unit in reach?" test includes both ends of an attack's range (`:291`); a hit equal to the target's remaining strength counts as a kill (`:123`); the rest-or-advance check adds friends instead of counting enemies twice (`:247`); and a new focus-fire term rewards hitting an already-wounded enemy (`WEIGHT_FOCUS`, `:51`, `:199`), shown as `foc=` in the plan log line. | `[Inference]` BSF-Client #12 — same class of null-stat crash on the planning side. `[Inference]` BSF-Client #31 — with the old range test the opponent never saw danger from melee units, the likeliest reason it walked into free kills; details in [`offline-ai.md`](./offline-ai.md) §6. |
| `src/engine/battle/fsm/aimodule/AiModuleDredge.as` | Adds passes that try each single-enemy special against each enemy after the strength and armor passes (`tickAi`, `:104`). A special's plan is kept only if it takes away some strength or armor (`findSpecialPlans`, `:134`). Each pass logs how many plans it kept and how many of the battle's real dice were rolled while imagining. Opens one seam for the look-ahead: the plan list and the chosen plan are `protected`, and "play the top plan" is its own function, `pickPlan`. Wave 4a: `pickPlan` can pick at random among the different plans within `ModAiBrain.margin` of the best (`pickNearBest`; margin 0 = the top plan, as before); `distinctTopPlans` moved here from `AiModuleSearch`; the `CHOSE PLAN` log line names the brain (`brainName`). | `[Inference]` BSF-Client #31 — the original never used a special ability; details in [`offline-ai.md`](./offline-ai.md) §4 and §6. At margin 0 the seam changes nothing for this brain. |
| `src/engine/battle/fsm/aimodule/AiModuleSearch.as` | **New file**, `extends AiModuleDredge`. The look-ahead brain: for the 6 best different plans it imagines our move once, works out the best reply of the enemy who acts next with the game's attack rule, and takes that reply's points off the plan's score (`WEIGHT_REPLY`, 1). Logs one `BSF #31 look-ahead:` line per plan and one per turn; on any error it plays the top plan. Wave 4a: applies the near-best pick to its scores after the reply, and names itself `search` on `CHOSE PLAN` lines. | `[Inference]` BSF-Client #31, Wave 4 — details in [`offline-ai.md`](./offline-ai.md) §4, "The look-ahead brain". |
| `src/engine/battle/ability/model/BattleAbility.as` | When imagining a move fails, `getStatChange`'s error branch now switches pretend mode off, puts the unit back on its own tile and turns its move events back on, as the success path does (`:119-124`). | `[Inference]` BSF-Client #31 — before, one failed imagined move left the whole board in pretend mode. Never seen to happen; scoring specials imagines many more moves. The turn may still be held up ([#78](https://github.com/Banner-Saga-Factions/BSF-Client/issues/78)). |
| `src/engine/battle/fsm/state/BattleStateTurnAi.as` | Divides the opponent's two half-second pauses (before it moves, before it acts) by the game speed (`:41`). Builds the look-ahead brain, `AiModuleSearch`, instead of `AiModuleDredge` when `ModAiBrain.lookahead` is on (`:29`). Since Wave 4a it builds the brain set for the moving unit's side (`ModAiBrain.lookaheadFor`), so a player's unit sent here by AI vs AI gets the player's side's brain. | `[Inference]` BSF-Client #31 — those pauses run on a real-time timer the fast-forward in `GameWrapper` does not reach. At normal speed they are unchanged. The brain switch is Wave 4's. |
| `src/engine/battle/fsm/state/BattleStateNextTurn.as` | When `ModAiSides.playerSide` is on and the battle is offline, a player's unit's turn goes to `BattleStateTurnAi` instead of `BattleStateTurnLocal`, with one `BSF #31 AI vs AI` log line (`nextTurn`, the `LOCAL` case). Otherwise unchanged from the decompile. | `[Inference]` BSF-Client #31, Wave 4a — AI vs AI. The online check is made at every turn, so the switch can never play a person's online battle. |
| `src/engine/battle/board/model/BattleBoard.as` † | Adds a CPU-controlled party, fully deployed up front (`:492`). | So an offline battle has an opponent with no human deploy step. |
| `src/engine/scene/model/SceneLoader.as` | Injects a mirrored CPU roster into the opposite deployment area (`:53`, `:203–205`). | Builds the AI's side of the board from a mirror of the player's party. |
| `src/game/session/states/SceneLoadState.as` | Handles the `AI_OPPONENT_PARTY` when set by `AiBattleLoadState` (`:91`). | Threads the offline opponent through the shared scene-load path. |
| `src/game/session/GameFsm.as` | Registers the offline load's exits (same shape as `SceneLoadState`) (`:152–153`). | Wires the new offline states into the top-level machine. |
| `src/game/session/states/GameStateDataEnum.as` | Adds the offline vs-AI mode data keys (`:88`, `:91`). | The typed flag that marks a session as an offline/spectator battle. |
| `src/game/cfg/GameKeyBinder.as` | Adds a dev trigger — Ctrl+Shift+A launches an offline player-vs-AI battle (`:19–22`). | A developer shortcut into the feature. (Flagged as a public-release hardening item — the raw chord can fire in unintended contexts.) |

## Battle HUD & gui compatibility (8)

Shims and guards that keep the older UI code baked into the **resource gui SWFs** from crashing against
the modern app. Read [`architecture.md`](./architecture.md) → "Resource SWFs and runtime class
resolution" first — it explains *why* a shim reaches some crashes and not others.

| File | What changed | Why |
|---|---|---|
| `src/game/gui/GameGuiContext.as` | Re-adds context members Stoic moved onto `Legend`, delegating to `legend.*`: the `party`/`renown` getters (`:342`, `:347`) and the Mead-House hire members `rosterSlotAvailable`/`purchaseRosterUnit` (`:355`, `:360`). | `[Inference]` Fixes `#1069 (property not found)` when a stale gui SWF calls a member the modern context dropped. |
| `src/game/gui/IGuiContext.as` | The same re-adds on the context **interface** — `party`/`renown` (`:80`, `:82`) and `rosterSlotAvailable`/`purchaseRosterUnit` (`:86`, `:88`). | Keeps the interface and its implementations in agreement. |
| `src/game/gui/mock/MockGuiContext.as` | Mirrors the `party`/`renown` additions in the mock/test context (`implements IGuiContext`, imports `Legend`). | So the mock still satisfies the interface after the shim. `[Inference]` — inferred from its imports; no in-file comment. |
| `src/game/gui/InfoBarHelper.as` | Guards the `initiative.infobar` chain, and asks `BattleHudPageLoadHelper` for the bar instead of the battle screen. | `[Inference]` BSF-Client #12 — a null in that chain crashed the HUD. BSF-Client #51 — in a battle against another player the battle screen can have no bar, so the ability text, the battle error message and the "fled" message were skipped. |
| `src/game/gui/GuiUtil.as` | Guards a null child parameter (`:141`, `:159`). | `[Inference]` BSF-Client #12 — this is the **by-name reroute target**: routing `battle_initiative.swf` into the current domain makes the gui-SWF's `GuiInitiative` resolve *this* guarded `GuiUtil`, absorbing the null. |
| `src/game/gui/page/BattleHudPageLoadHelper.as` | Guards the initiative-SWF load-completion race (`checkInitiativeEntities`). Adds the turn order bar to the battle screen when the screen refuses it (`showInitiative`). | `[Inference]` BSF-Client #12 finding #2 — the initiative SWF can finish loading at an awkward moment. BSF-Client #51 — in battles against another player the bar was missing; cause in [`Plan-Issue-12`](../misc/Plan-Issue-12-Player-vs-AI-Public-Release.md) 3.5b. |
| `src/game/gui/page/BattleHudPage.as` | Keeps the turn order bar at the bottom edge when the window changes size, and gives the "?" help the bar only when the battle screen accepted it. | BSF-Client #51 — `GuiBattleHelp`, also inside `battle.swf`, leaves its text boxes in a heap when it is given a refused bar. |
| `src/game/gui/battle/initiative/GuiInitiative.as` | **Inert overlay.** The file's own doc block records that the gui-SWF's copy wins symbol linkage and runs instead of this one, so this app copy does **not** execute at runtime. | Retained for the speculative frame-left guards and as the reference for the reroute mechanism. A worked example of the gui-SWF blind spot ([`architecture.md`](./architecture.md)). |

## Resource & scene loading (5)

| File | What changed | Why |
|---|---|---|
| `src/engine/resource/loader/DisplayResourceLoader.as` | Routes `battle_initiative.swf` into `ApplicationDomain.currentDomain`. | `[Inference]` BSF-Client #12 "Crash A" — makes the gui-SWF's by-name `GuiUtil` resolve to our guarded copy. Fixed the reliable crash across long offline battles. Also has `UncaughtErrorWatcher` listen to each file as it is loaded (#125). |
| `src/engine/resource/DisplayResource.as` | Sends its `complete` listeners through `LoadListenerGuard`. Parent of `MovieClipResource`, `SwfResource` and `BitmapResource`. | #125. The change cannot go in `Resource`, which the sound add-on replaces. |
| `src/engine/resource/AnimClipResource.as` | The same, for animated pictures. | #125. It has another parent class. |
| `src/engine/battle/def/IsoAnimLibraryResource.as` | The same, for a battle character's set of animations. | #125. It has another parent class. |
| `src/engine/resource/ResourceTree.as` | Decompiler-artifact repair: file-internal classes (declared after the package block) don't inherit the file's imports (`:85–86`). | **No behavior change** — a faithful compile fix. |

## Board, landscape & battle-move rendering — decompiler repairs (4)

All four are **no-behavior-change** repairs of decompiler damage.

| File | What changed |
|---|---|
| `src/engine/battle/board/view/indicator/EntityFlyText.as` † | File-internal-classes import repair (`:137`). |
| `src/engine/battle/fsm/BattleMove.as` | File-internal-classes import repair (`:707`). |
| `src/engine/landscape/view/LandscapeView.as` | Repairs raw AVM2 iterator opcodes (`hasnext`/`hasnext2`) the decompiler left as-is (`:296`). |
| `src/engine/tile/Tiles.as` | File-internal-classes import repair (`:221–223`). |

## Fonts (4 overlays + 3 assets) — decompiler repairs

| File | What changed |
|---|---|
| `src/MinionProBoldFont.as`, `src/MinionProRegularFont.as`, `src/VinqueFont.as` | Faithful rename of the decompiler's illegal-named embedded-font wrapper classes (`:14`; `VinqueFont` `:17`). |
| `src/starling/text/BitmapFont.as` | File-internal-classes import repair (`:401`). |
| `src/_assets/*.cff` (3) | The embedded glyph outlines the three font wrappers re-embed (Vinque, Minion Pro Regular, Minion Pro Bold). |

## Audio (1)

| File | What changed | Why |
|---|---|---|
| `src/engine/sound/NullSoundDriver.as` | File-internal-classes import repair of the no-op sound driver (`:169`). | **No behavior change.** How the game chooses between real audio and this silent stand-in — and why a second game view in the same window always gets the stand-in — is documented in [`build-workflow.md`](./build-workflow.md) → "Audio & the FMOD ANE". |

## Privacy (2)

The add-on licence asks for a published privacy policy, with its address shown inside the game
(BSF-Custom-Server #377). `src/GameMainAir.as`, listed under *Sign-in & startup*, adds the line.

| File | What changed | Why |
|---|---|---|
| `src/game/gui/PrivacyLine.as` | **New file.** "Privacy policy: <address>" at the bottom right, above every page. Where it sits depends on the page, because the "?" help button moves, and in a battle it goes above the turn order bar when the window is too narrow for both. Clicking the text opens the browser; the cross removes the line until the next launch. `UpdateNotice` uses its rule for staying clear of the "?" buttons (#139). Its address is built from `CommunityServer.ADDRESS` (#135). | Built in code, not a dialog: a Steam player sees no sign-in screen, and the game shows one dialog at a time. |
| `src/game/cfg/GameConfig.as` | `startLoading` no longer asks `stoicstudio.com` for `news.json`; it sets an empty `NewsDef`, as the stock game did when the request failed. `showNews` does nothing when there is no news, so the empty news window no longer opens after sign-in or from the options panel. Options that name no server now mean this PC, and the old studio's two addresses are gone (#135). `dialogIsOpen` lets the town's "Updates" button leave an open dialog alone (#139). | The request showed the player's IP address and game version to a server that is not ours, on every launch. The empty window came back at each launch, because no date was saved for it (BSF-Custom-Server #28). |

## Updates (3)

The game says when a newer setup file is out (BSF-Client #139). `src/GameMainAir.as` asks at launch and adds the box;
`src/game/gui/page/TownPage.as` has the "Updates" button. The request is in [`wire-protocol.md`](./wire-protocol.md) →
*The newest version*.

| File | What changed | Why |
|---|---|---|
| `src/game/cfg/SetupVersion.as` | **New file.** The version of our setup file, `NUMBER`, and the rules for reading and comparing a version. `scripts/build.ps1` takes the setup file's version from it. | The game still calls itself 1.10.51 everywhere else, and that must stay. `tests/update-notice.test.js` runs this file. |
| `src/game/cfg/UpdateCheck.as` | **New file.** Asks the server for the newest version, for ten seconds at most, and opens the download page. That page's address is built from `CommunityServer.ADDRESS`, never from the answer. | It does not use the game's own network code, because a failure there can raise the network-problem banner. |
| `src/game/gui/UpdateNotice.as` | **New file.** The box at the bottom right, above the privacy line, with Update and Later. It shows only in the town, and not while the marketplace is open over it, because on other screens it would cover the roster or a button. | Built in code, not a dialog, for the reason given for `PrivacyLine`. |

## Saved parties (7)

Five named parties a player can save, load and delete on the Proving Grounds screen (BSF-Client #91). The
routes are in [`wire-protocol.md`](./wire-protocol.md) → *Roster*.

| File | What changed | Why |
|---|---|---|
| `src/game/gui/page/ProvingGroundsPage.as` | Makes the panel once the screen is loaded and closes it with the screen. Not in the tutorial, which switches the screen off, and only where a changed party is sent to the server. | The screen itself lives in `pages.swf` and cannot be patched from `src/`, so the page that loads it adds the panel. The offline saga's party screen (`AssembleHeroesPage`) uses the same art but has no server party, so it is left alone. |
| `src/game/gui/SavedPartiesPanel.as` | **New file.** The five slots, with Load, Save and Delete, in the empty space left of the roster. In a window squarer than about 16:10 that space is too small, so a "Saved parties" button under *Limits* opens the same panel over the roster's left edge. It lies just above the roster in the screen's own art, so the help pages and dialogs still cover it, and it shows only while the roster does. Its buttons are copies of the screen's own `common_button`. Load leaves out units the player no longer has and says so, and refuses a party over a class limit. | It reaches the roster without naming its class (`GuiRoster`), which would compile a second copy into the game. After a Load it tells the roster to redraw, because the roster does not notice a party it did not change itself. |
| `src/game/gui/SavedPartyNameBox.as` | **New file.** Asks for the name. While it is open no key press reaches the game: one listener on the window, ahead of the game's own, stops them, and it goes when the box does. Enter and Escape act when the key is let go. | On this screen Escape goes back to town. A held Escape would otherwise close the box and then leave the screen. |
| `src/game/session/SavedParties.as` | **New file.** The rules that need no game objects: reading the list, cleaning a name, choosing which units to load. | `tests/saved-parties.test.js` runs this file. |
| `src/game/session/actions/SavedPartiesFetchTxn.as` | **New file.** Asks for the list. | — |
| `src/game/session/actions/SavePartyTxn.as` | **New file.** Saves one slot. Not sent again by the game when it fails. | A late second try could overwrite a newer save. |
| `src/game/session/actions/DeletePartyTxn.as` | **New file.** Empties one slot. Not sent again when it fails. | — |

## Saga (1)

| File | What changed | Why |
|---|---|---|
| `src/game/saga/GameSaga.as` | Overlaid; `extends` the engine `Saga`, overrides scene-state save/restore, and imports the offline scene states. | `[Inference]` — part of the offline / single-player scene-state plumbing (see [`offline-ai.md`](./offline-ai.md)). The exact change is **not** called out in an in-file comment; treat as inferred. |

## View (2)

| File | What changed | Why |
|---|---|---|
| `src/game/view/GameWrapper.as` | Multiplies each frame's elapsed time by the game speed before handing it on (`:213`). Makes a `CleaningLogger` instead of asking `Log` for a plain one (#95). | `[Inference]` BSF-Client #31 — the one place the game learns how much time has passed, so scaling it fast-forwards everything that animates. Normally ×1, which changes nothing. |
| `src/game/view/TutorialTooltip.as` | Hand-repaired: the CLI decompile of this file was badly corrupted (unrecoverable) (`:16`, `:206`). | **No behavior change** — a rescue of a file JPEXS could not lift cleanly. |

---

## Count reconciliation

75 `.as` overlays = 9 (sign-in/startup) + 6 (mod bridge) + 9 (log privacy) + 2 (privacy) + 3 (updates) + 7 (saved parties) + 14 (offline AI) + 8 (gui) + 5 (resource) +
4 (board/landscape) + 4 (fonts) + 1 (audio) + 1 (saga) + 2 (view). Of these, **~11 are pure
decompiler-artifact repairs** with no behavior change (`ResourceTree`, the four
board/landscape repairs, the four font repairs, `NullSoundDriver`, and `TutorialTooltip`) — the honest "real
fork behavior" surface is closer to **~60 files**.

`†` marks files that are also on the **12-file exception list** (where `client-2013-as3\` is out of date
— see [`reference-codebases.md`](./reference-codebases.md)): `BattleBoard`, `EntityFlyText`. Read
`bsf-refs\client-decompiled-as3\` when working on them — never `client-2013-as3\`, and never
`_decompiled/` to look up original behaviour (a build copies our patches there).

## Related reading

- [`architecture.md`](./architecture.md) — the patch model + the resource-SWF crash/repair model.
- [`client-overview.md`](./client-overview.md) — the four fork extensions in context.
- [`reference-codebases.md`](./reference-codebases.md) — "did Stoic do it, or did we?" provenance recipe.
