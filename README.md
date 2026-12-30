# BSF-Client

## Co-Authored-By: Claude <noreply@anthropic.com>

Patched ActionScript 3 source for The Banner Saga Factions game client, built on top of the
original AIR/Flash client decompiled with JPEXS. Among other things it lets players without a
working Steam sign in: the game tries Steam first, and when Steam will not start or its proof is
refused, it offers to sign in through Discord in the player's web browser instead, and remembers
that choice.

See [`docs/`](./docs/) for architecture, build workflow, wire-protocol reference,
and the client-side bsf-refs guide. The original analysis at
`bsf-server/misc/Findings-Client-ActionScript-Crossplay.md` ([local](../bsf-server/misc/Findings-Client-ActionScript-Crossplay.md) | [GitHub](https://github.com/Banner-Saga-Factions/BSF-Custom-Server/blob/main/bsf-server/misc/Findings-Client-ActionScript-Crossplay.md))
is the canonical historical artifact and is cited throughout the new docs.

**Just want to play it?** See [How to launch the rebuilt game](#how-to-launch-the-rebuilt-game).

## Documentation

| Doc | Purpose |
| --- | --- |
| [`docs/README.md`](./docs/README.md) | Doc index — start here. |
| [`docs/client-overview.md`](./docs/client-overview.md) | The whole client in one read: what it is, how it boots, and the four pillars. |
| [`docs/game-flow.md`](./docs/game-flow.md) | The `GameFsm` spine — its states, the server actions, and the generic FSM base. |
| [`docs/architecture.md`](./docs/architecture.md) | Patch-only repo model, runtime stack, `GameMainAir` boot sequence, and the resource-SWF crash model. |
| [`docs/build-workflow.md`](./docs/build-workflow.md) | Decompile → patch → build flow, prerequisites, per-target packaging, FMOD audio + the AIR SDK wall, JPEXS fixes. |
| [`docs/driving-the-client.md`](./docs/driving-the-client.md) | Running the real game by hand: launching, reading the screen, logs, and the traps. |
| [`docs/wire-protocol.md`](./docs/wire-protocol.md) | Client side of every `/services/*` route, login flow, long-poll mechanics. |
| [`docs/battle-engine.md`](./docs/battle-engine.md) | Battle FSM, entity ID format, DJB hash mechanics, common desync patterns. |
| [`docs/ui-system.md`](./docs/ui-system.md) | The visible client: the two widget roots, the page/screen framework, and the battle HUD. |
| [`docs/asset-loading.md`](./docs/asset-loading.md) | The resource-loading pipeline beneath UI **and** battle/anim/sound. |
| [`docs/subsystem-index.md`](./docs/subsystem-index.md) | "Where do I look for X?" package-by-package class map with decompile and 2013-source paths. |
| [`docs/reference-codebases.md`](./docs/reference-codebases.md) | Guide to the three client mirrors under `bsf-refs/` and the 12-stale-file exception list. |
| [`docs/patch-inventory.md`](./docs/patch-inventory.md) | Everything in `src/` — the fork's overlays grouped by concern, each with what/why. |
| [`docs/doc-gaps.md`](./docs/doc-gaps.md) | The tracked, closeable list of remaining client-doc gaps. |

## Prerequisites

| Tool                        | Notes                                                                                                                                                                                                                   |
| --------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Java 11+                    | Required by JPEXS. Install Temurin 21 from https://adoptium.net/                                                                                                                                                        |
| JPEXS Free Flash Decompiler | Install to `C:\Program Files (x86)\FFDec\` — https://github.com/jindrapetrik/jpexs-decompiler/releases                                                                                                                  |
| HARMAN AIR SDK 33.1+        | Set `AIR_HOME` env var to SDK root — https://airsdk.harman.com/                                                                                                                                                         |
| Original SWF (v1.10.51)     | Not included. Default path: `C:\Program Files (x86)\Steam\steamapps\common\The Banner Saga Factions\win32\app.game.air.swf`. Fallback: unzip `BSF-Client-Stock.zip` from the [client releases page](https://github.com/Banner-Saga-Factions/BSF-Client/releases/tag/client-v1.0.1); the file is `BSF-Factions-2013\win32\app.game.air.swf`. |

## Build workflow

```powershell
# 1. Export all ~1,272 AS3 files from the original SWF to _decompiled/
.\scripts\decompile.ps1

# 2. Overlay the patch files from src/ onto the decompile output
.\scripts\apply-patches.ps1

# 3. Compile and package
.\scripts\build.ps1 -Target windows    # or: android, ios
```

## How to launch the rebuilt game

"The rebuilt game" is our patched version, made from this repository. The copy from Steam is the original, without
our changes. There are two ways to start ours.

### If you installed it with our setup file

Pick the setup file for most players: it does not need Steam (you can sign in with Discord) and includes our fixes.
Get it only from [our download page](https://bsf-server.duckdns.org/download), which also shows how to check that
your copy is the one we made. What the server keeps about you is in the
[privacy policy](https://bsf-server.duckdns.org/privacy).

If you own the game on Steam and want the original unpatched game instead, get the stock zip from the
[BSF-Client releases page](https://github.com/Banner-Saga-Factions/BSF-Client/releases/tag/client-v1.0.1); Steam must
be running and signed in to an account that owns the game.

With the setup file, use the shortcut **Factions (The Banner Saga Community Version)** in the Start menu. It connects
to the live community server. Up to version 1.13.0 the shortcut was called "The Banner Saga Factions (Community Server)".

### If you build it yourself

This plays against a server on your own PC, so nothing you do touches the live server. It has no sound; for a copy
with sound, see [`docs/driving-the-client.md`](./docs/driving-the-client.md) → "The launch, in order". Do the
[build workflow](#build-workflow) once first, with AIR SDK 51 or newer, and keep `AIR_HOME` set. Run every command
in PowerShell, from this folder unless it says otherwise.

**1. Make a separate game folder** (first time only, about 800 MB). Your Steam copy is only read:

```powershell
Copy-Item "${env:ProgramFiles(x86)}\Steam\steamapps\common\The Banner Saga Factions" "$env:USERPROFILE\BSF-game-test" -Recurse
```

**2. Build the game and put it in that folder** (after every code change):

```powershell
.\scripts\apply-patches.ps1
.\scripts\build.ps1
Copy-Item .\_build\app.game.air.swf "$env:USERPROFILE\BSF-game-test\win32\app.game.air.swf" -Force
```

**3. Start the server** in a second PowerShell window and leave it open. Set it up once with the Quick Start in
`bsf-server/README.md` ([local](../bsf-server/README.md#-quick-start) | [GitHub](https://github.com/Banner-Saga-Factions/BSF-Custom-Server/blob/main/bsf-server/README.md#-quick-start)),
then run this in the `bsf-server` folder:

```powershell
yarn build
node build\index.js
```

**4. Start the game** in the town:

```powershell
.\scripts\run-adl.ps1 -GamePath "$env:USERPROFILE\BSF-game-test\win32" -Landing camp
```

It signs in with a made-up test account, so Steam is not needed. In the town, press `Ctrl+Shift+A` for a practice
battle against the computer.

| If… | Then |
| --- | --- |
| it says the game file "is NOT the one we built" | repeat the last command of step 2 |
| it warns that nothing is listening on `localhost:8082` | the server from step 3 is not running |
| the server says port 8082 is already in use | another copy of the server is still running; close that one |

More on launching, logs and testing by hand: [`docs/driving-the-client.md`](./docs/driving-the-client.md).

## What lives in this repo

| Path                           | Purpose                                                                                   |
| ------------------------------ | ----------------------------------------------------------------------------------------- |
| `src/`                         | Only the files being patched or added — applied over the decompile by `apply-patches.ps1` |
| `META-INF/AIR/application.xml` | AIR app descriptor                                                                        |
| `scripts/decompile.ps1`        | Runs JPEXS to export the full AS3 source into `_decompiled/`                              |
| `scripts/apply-patches.ps1`    | Copies `src/` onto the decompile output before compilation                                |
| `scripts/build.ps1`            | Compiles with `amxmlc`, packages with `adt`                                               |
| `scripts/patch-sound-addon.ps1` | Makes a copy of the sound add-on that does not crash the game when it closes (`build.ps1 -Target bundle -KeepSoundLoaded` uses it) |
| `scripts/build-installer.ps1`  | Wraps the `-Target bundle` game folder in a Windows setup file and a small update file (`installer/bsf-factions.iss`) |

`_decompiled/` and `_build/` are gitignored and regenerated by the scripts above.

## Signing in without Steam

| File                                         | Change                                                                                       |
| -------------------------------------------- | -------------------------------------------------------------------------------------------- |
| `src/game/session/states/PreAuthState.as`    | Steam first; when Steam gives nothing usable, asks whether to sign in through Discord |
| `src/game/session/states/DiscordSignIn.as`   | The Discord sign-in: a code on screen, the browser opened, then the ordinary sign-in          |
| `src/game/session/states/StartState.as`, `AuthState.as` | Send a Steam that will not start, or a Steam proof the server refuses or cannot check, to that question |

The full list is in [`docs/patch-inventory.md`](./docs/patch-inventory.md) → "Sign-in & startup"; the flow and its
routes are in [`docs/wire-protocol.md`](./docs/wire-protocol.md) → "Discord sign-in".

## Build notes

- `build.ps1` is a starting template. First compile will likely surface a handful of JPEXS
  decompiler artifacts (missing `override`, minor type mismatches). Fix them one at a time —
  the output is ~95% compilable as-is.
- For mobile builds, remove the `air.steamworks.ane.SteamworksAneContext` `<extensionID>`
  from `application.xml` before running `adt`.
- Replace `SIGNING_KEY.p12` in `build.ps1` with your actual certificate path. Never commit
  the `.p12` file — it is gitignored.
- Server URL does not require a SWF recompile. Pass `--server https://your-domain/` as a
  launch argument to the AIR executable instead.
