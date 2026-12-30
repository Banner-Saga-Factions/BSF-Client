# Build workflow

## Co-Authored-By: Claude <noreply@anthropic.com>

End-to-end build and packaging for `bsf-client`. For why the repo uses a patch-only model in the first place, see [`architecture.md`](./architecture.md) → "The patch-only repo model".

## The three-step flow

```powershell
.\scripts\decompile.ps1        # 1. JPEXS → _decompiled/  (~1,272 .as files)
.\scripts\apply-patches.ps1    # 2. src/   → _decompiled/  (overlay patches)
.\scripts\build.ps1            # 3. amxmlc → _build\app.game.air.swf  (add -Package for .air, .apk or .ipa)
```

All three scripts are PowerShell — the project is Windows-first. Mac users with HARMAN AIR SDK can run the same scripts under PowerShell Core.

## Prerequisites

| Tool                            | Why it's needed                                 | How to get it                                                                                                                                                                                        |
| ------------------------------- | ----------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Java 11+**                    | JPEXS is a JVM tool.                            | Temurin 21 from https://adoptium.net/ — set `JAVA_HOME` if `java -version` doesn't already work in PowerShell.                                                                                       |
| **JPEXS Free Flash Decompiler** | Extracts AS3 from the SWF.                      | Install to `C:\Program Files (x86)\FFDec\` (the default). Releases: https://github.com/jindrapetrik/jpexs-decompiler/releases                                                                        |
| **HARMAN AIR SDK 33.1+**        | `amxmlc` (compiler) + `adt` (packager).         | https://airsdk.harman.com/ — set `AIR_HOME` env var to the SDK root.                                                                                                                                 |
| **Original SWF v1.10.51**       | Input to `decompile.ps1`. Not committed.        | Default: `C:\Program Files (x86)\Steam\steamapps\common\The Banner Saga Factions\win32\app.game.air.swf`. Fallback: unzip `BSF-Client-Stock.zip` from the [client releases page](https://github.com/Banner-Saga-Factions/BSF-Client/releases/tag/client-v1.0.1); the file is `BSF-Factions-2013\win32\app.game.air.swf`. |
| **Signing certificate**         | `adt` packaging requires a code-signing `.p12`. | See [Signing certificate](#signing-certificate) below for what it is, why AIR requires it, and how to generate one.                                                                                  |

Verify each prerequisite is on the path before running `decompile.ps1`:

```powershell
java -version                              # any 11+
ls "C:\Program Files (x86)\FFDec\ffdec.bat"
$env:AIR_HOME                              # must be set
& "$env:AIR_HOME\bin\amxmlc.bat" -version
```

## Signing certificate

`adt` will not produce an unsigned package — there is no `--no-sign` flag. Every `.air`, `.apk`, and `.ipa` carries a digital signature that serves two purposes:

- **Identity** — cryptographically ties the build to whoever holds the private key, so updates can be verified as coming from the same source as prior releases.
- **Tamper-evidence** — if a packaged file is modified after signing, the signature breaks and the OS refuses to install it.

A `.p12` (PKCS#12) file is a password-protected container holding the **private key** (the secret — never commit or share) and a **certificate** (the public half — embedded in your build so the OS can verify the signature).

For local development, a **self-signed** cert is fine. Generate one in seconds:

```powershell
& "$env:AIR_HOME\bin\adt.bat" -certificate -cn BSF 2048-RSA SIGNING_KEY.p12 yourpassword
```

Drop the resulting `SIGNING_KEY.p12` in the repo root (or pass `-KeystorePath C:\path\to\your.p12` to `build.ps1`). `.p12` files are gitignored. Real Play Store / App Store distribution needs a CA-issued cert — that's covered in the per-target notes below.

## Distribution & certificate identity

You almost certainly **do not have the certificate Stoic originally signed Factions with** — it shipped with the game, not with the source. This section explains exactly what that does (and does not) break when you ship a rebuilt client to players. Short version: it's mostly fine, because this project distributes full repackaged installers rather than AIR auto-updates, and the original shipped through Steam.

**The one rule that governs everything below:** an AIR app's update identity = **app ID + signing certificate**. Two packages can update each other only if they share the app ID _and_ are signed by the same cert (or are bridged by a migration signature). Because you lack Stoic's `.p12`, every build you make is — to AIR — a _different publisher_ than the shipped client. There is no workaround for that fact; only its consequences matter, and they're manageable.

### What players experience

| Audience                                                | What happens                                                                                                                                                                                  | Why                                                                                                                                                                                                                                                                              |
| ------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Existing players** (already have the Steam Factions install) | Your rebuilt client installs as a **separate** app and coexists with the Steam copy — no certificate clash. Their local save data (`global_0.sol`, cached account / roster / news) **carries over**. | Steam dropped the original on disk itself; it was never registered through the AIR installer, so there is no AIR-managed "original" for your build's cert to collide with. Save data survives because AIR keys local storage to the **app ID** — unchanged at `TheBannerSagaFactions` — not the cert. _(See assumptions.)_ |
| **New players** (first-ever install)                    | Clean install. Only wart: a self-signed cert shows an **"unknown publisher"** prompt, and on Windows, SmartScreen may flag the `.exe`. Functionally fine.                                       | No prior app exists, so nothing to conflict with. Self-signed certs aren't vouched for by a certificate authority, hence the warnings.                                                                                                                                            |

### Your cert is the new permanent baseline

Whatever cert you sign your **first public build** with, reuse it for **every** future update — forever:

- **Same cert across your builds** → they update each other cleanly.
- **Different cert between two of _your own_ builds** → the AIR installer refuses to install one over the other ("already installed by a different publisher"); players must uninstall first. This is the main _self-inflicted_ trap — avoid it by never rotating the cert.
- You can **never** make a build that updates Stoic's original in place. `adt`'s `-migrate` flag (sign with a new cert _plus_ a signature from the old one) is the official bridge for a cert change, but it requires the **old** cert — which you don't have. So migrating from the original is impossible; establish your own cert as the baseline and move on.

**Practical guidance:** generate **one** signing cert with a long validity, back up the `.p12` as a permanent project asset, and store its password where you won't lose it. Losing it re-creates this entire problem against your _own_ prior releases. A CA-issued code-signing cert (instead of self-signed) is **not** required for the game to run.

### Mobile

Factions originally shipped on **Windows and macOS only** — there was never a mobile release. So there is no "existing mobile install" to update: any Android / iOS build (see the per-target notes below) is a brand-new app signed with **your own** key from day one, free of the cross-cert concerns above. Mobile signing has its own rules — Android update keys must match across versions; iOS requires your own Apple Distribution cert — but those only ever involve _your_ keys, never Stoic's.

### Assumptions

These claims rest on a few things worth verifying before you rely on them with real players:

- **[Assumption — medium confidence]** The original Factions was distributed via **Steam as plain on-disk files**, not installed through the Adobe AIR Application Installer. This is why a rebuilt client with a different cert coexists with the Steam copy instead of being rejected at install time. _Verify on one real machine before publishing install instructions_ — captive-runtime vs. shared-runtime packaging can change install-over behavior.
- **[Assumption — high confidence]** Local save data survives a cert change because the descriptor has **no `<publisherID>`** (commented out in `META-INF/AIR/application.xml`) and targets AIR namespace ≥ 1.5.3 (it uses `3.7`), so AIR derives the storage path from the **app ID alone**. This continuity breaks the moment you change `<id>` — keep it as `TheBannerSagaFactions`.
- **[Fact — per project history]** Factions released on Windows / macOS only; the Android / iOS targets in this repo are new crossplay work, not updates to any prior mobile app.

## Step 1 — `decompile.ps1`

JPEXS exports the SWF's AS3 bytecode to source. Output lands in `_decompiled/` (gitignored). Typical runtime: 60–120 seconds; first run can be slower as JPEXS caches font/asset tables.

Common output:

```
JPEXS scanning frames... 1/47 ... 47/47
Exporting actionscript... 1272 / 1272 files written.
```

After this, `_decompiled/` mirrors the package layout described in [`subsystem-index.md`](./subsystem-index.md): `engine/`, `game/`, `tbs/`, `lib/` plus root-level `GameMainAir.as` and `AneFixer.as`.

**Troubleshooting:**

- _"JPEXS not found"_ — set the install path explicitly: `$env:JPEXS_HOME = "C:\Program Files (x86)\FFDec"` and re-run.
- _"Cannot open SWF"_ — the script defaults to the Steam install path. If your SWF lives elsewhere, edit the path at the top of `decompile.ps1` or pass it as an argument.
- **The default is whatever is installed in the Steam folder** — not the original if you have installed one of our own builds there for testing. Then pass `-SwfPath` with the stock copy (the fallback in the table above), or `_decompiled/` starts out already patched.
- _"Out of heap space"_ — JPEXS by default uses 512 MB. Edit `ffdec.bat` to bump `-Xmx` to `2g`.

## Step 2 — `apply-patches.ps1`

Copies every file under `src/` onto its mirror path in `_decompiled/`, overwriting the decompiled version. Idempotent — running it twice in a row is harmless. It never removes anything: when a patch file is deleted from `src/`, its last version stays in `_decompiled/` and may still be compiled.

Today's `src/` is intentionally small:

| File                                      | Replaces                                                                            |
| ----------------------------------------- | ----------------------------------------------------------------------------------- |
| `src/game/session/states/PreAuthState.as` | `_decompiled/game/session/states/PreAuthState.as` (Discord sign-in when Steam gives nothing usable) |
| `META-INF/AIR/application.xml`            | (does not overlay — used directly by `adt` in step 3)                               |

To add a new patch: drop a file at `src/<same-package-path>/<ClassName>.as` and re-run.

## Step 3 — `build.ps1`

Two phases. Packaging is optional: a plain `.\scripts\build.ps1` stops after Phase A (the compile) and leaves `_build\app.game.air.swf` ready for `run-adl.ps1`. Pass `-Package` to run Phase B too (for example `.\scripts\build.ps1 -Package`, `.\scripts\build.ps1 -Target android -Package`, or `.\scripts\build.ps1 -Target ios -Package`), or pass `-Target bundle`, which turns packaging on automatically.

### Phase A — `amxmlc` compile

```
amxmlc -swf-version=20 -source-path _decompiled\scripts -output _build\app.game.air.swf _decompiled\scripts\GameMainAir.as
```

The compiler walks every `.as` file referenced from `GameMainAir.as`, transitively. Compile time: 20–40 seconds.

### Phase B — `adt` package (optional)

```
adt -package [-target <flag>] -storetype pkcs12 -keystore SIGNING_KEY.p12 `
    _build\<output> META-INF\AIR\application.xml _build\app.game.air.swf
```

Per target:

| Target  | Output                   | adt `-target` flag                                                                                 |
| ------- | ------------------------ | -------------------------------------------------------------------------------------------------- |
| Windows | `_build\BSFFactions.air` | *(omitted — default `.air` package; no sound — see "Windows self-contained bundle" below)*         |
| Bundle  | `_build\bundle\win32`    | `bundle` (`-arch x86`; self-contained Windows folder with sound — see "Windows self-contained bundle" below) |
| Android | `_build\BSFFactions.apk` | `apk-debug`                                                                                        |
| iOS     | `_build\BSFFactions.ipa` | `ipa-debug` (also needs `-provisioning-profile` added to the script)                               |

## Audio & the FMOD ANE

Sound is the one subsystem that routinely runs in a **degraded** (reduced-capability) mode during development, and knowing why saves a lot of head-scratching. All audio goes through a small driver interface — `ISoundDriver` (`engine/sound/ISoundDriver.as:8`) — with two implementations:

| Driver | Where | What it does |
|---|---|---|
| `FmodSoundDriver` | `air/fmod/ane/FmodSoundDriver.as:20` | The real thing. It reaches the native FMOD audio engine through an **ANE** (AIR Native Extension — a bundle of native OS code an AIR app can call into), opening the extension by id (`CONTEXT_ID = "air.fmod.ane.FmodContext"`, `:23`) via `ExtensionContext.createExtensionContext` (`:284`). |
| `NullSoundDriver` | `engine/sound/NullSoundDriver.as:9` | A silent stand-in. Every method is a no-op — `init()` just returns `true` (`:74`) and events play nothing. The game runs normally, minus sound. |

**Which driver you get is decided at startup, and it can downgrade silently.** `GameMainAir.as` hardcodes `FmodSoundDriver` as the intended driver (`new GameWrapper(0, appInfo, FmodSoundDriver, false)`); that class is threaded through `GameWrapper` (`:89`) into `GameConfig.soundDriverClazz` and handed to `FmodSoundSystem.init` (`engine/sound/config/FmodSoundSystem.as:74`). `init` **tries** to build the FMOD driver and, if anything goes wrong, quietly falls back — the `if (!driver)` branch (`:96–99`) constructs a `NullSoundDriver` instead and carries on. Three things trigger the fallback:

- **Sound is disabled** — `init` skips the FMOD attempt entirely.
- **The ANE is absent or won't load** — constructing `FmodSoundDriver` throws, and the `catch` nulls the driver.
- **`driver.init()` returns `false`** — the native side reported failure.

The downgrade is invisible to the rest of the game because everything downstream only talks to the `ISoundDriver` interface. Startup even gates on the sound system being "ready" (`GameConfig.checkReady` waits for `fevPreloader.complete`), but `NullSoundDriver`'s preloader reports complete immediately (`NullFevPreloader.complete` is hardcoded `true`, `NullSoundDriver.as:188`), so a silent client still boots.

Both ANEs are **declared** in the descriptor (`META-INF/AIR/application.xml:145–148` — `air.fmod.ane.FmodContext` and `air.steamworks.ane.SteamworksAneContext`), but the `.ane` binaries themselves are not committed to this patch repo. That is why the dev launcher strips them (see "The AIR SDK 33-vs-51 wall" below) and the client runs on `NullSoundDriver` day to day. The packaged bundle is the exception: `scripts/build-anes.ps1` rebuilds both add-ons from the Steam install, and the bundle plays sound (see "Windows self-contained bundle" below).

### Two copies on one PC — why the second is silent, and what breaks

**The second view is silent by design; it did not lose a race to the first.** The server repo's
`launch-game-2p.ps1` opens two game views in one window, and what quietens the second one is not the
fallback described above. The game asks for real audio only for the first view and builds every view
after it with the silent stand-in outright. No FMOD attempt is made for those, so there is nothing to
fail over from.

**Two separate faults stop a same-PC two-player battle, and only one of them is about sound** — a
sound bank that fails to load in a way the game does not expect, and a match that arrives before the
"found an opponent" screen has finished drawing. Both two-player launch scripts work around both
faults. They turn the sound off for every view, which is the **first of the three fallback triggers
listed above**: with sound disabled the game never tries FMOD at all and goes straight to the silent
driver. And they ask the server to wait ten seconds before pairing anyone — because `--versus_start`
is what makes the second fault likely in the first place. It puts both halves in the queue the instant
the game opens, so the match often arrives before the screen meant to announce it has finished
drawing. With both workarounds, five launches in a row started a battle on 2026-09-18; without them,
five in a row started none on 2026-09-16. Keep `--versus_start --versus_countdown 0` — they skip the
town and the countdown — but they are not what fixes anything.

The measured write-up of both faults, and what to check when a launch still fails, is
`bsf-server/docs/Development.md` → *Two-Player Local Test* ([local](../../bsf-server/docs/Development.md#two-player-local-test-same-machine) |
[GitHub](https://github.com/Banner-Saga-Factions/BSF-Custom-Server/blob/main/bsf-server/docs/Development.md#two-player-local-test-same-machine)). The client-side bugs behind them are [BSF-Client#49](https://github.com/Banner-Saga-Factions/BSF-Client/issues/49) (the
sound bank) and [BSF-Client#50](https://github.com/Banner-Saga-Factions/BSF-Client/issues/50) (the versus screen); both need the game rebuilt to fix
properly, which is why they are worked around from outside it.

*Technical.* View 0 is constructed with `FmodSoundDriver` in `GameMainAir.as`; ordinals 1 and up
are constructed with `NullSoundDriver` in the `else` branch of `initWrapper`. `--sound false`
is applied per view in the startup loop and reaches the sound system as the `enabled` flag
`GameConfig.soundSetup` sets, so `FmodSoundSystem.init` skips its
`if(enabled)` block (`:77`) and takes the same `if (!driver)` branch (`:96–99`) as any other
fallback. The scripts are `bsf-server/launch-game-2p.ps1` and `launch-game-2p-quickbattle.ps1`; both
carry the same two workarounds.

## The AIR SDK 33-vs-51 wall

The prerequisites table above lists "HARMAN AIR SDK 33.1+," but the config that actually **runs** the rebuilt client is **SDK 51** — and the gap between those two numbers is a wall with real consequences.

The original SWF was built against **AIR 3.7** (`META-INF/AIR/application.xml:2` declares the `air/application/3.7` namespace; the SWF is version 20, stamped 2013). That 2013-era runtime ships with the Steam install and is what a packaged client would normally run on. But the moment you recompile with a modern SDK, three things bite:

1. **The 2013 captive runtime can't run a modern SWF.** A SWF compiled with SDK 51 links against newer APIs the old runtime lacks, so it fails to load with a silent `VerifyError`. The workaround is `scripts/run-adl.ps1`, which launches the compiled SWF under the **SDK 51 debug runtime** (`adl`) instead of the captive one. To do that it rewrites the descriptor's namespace from `3.7` to `51.0` and **strips the `<extensions>` block** — which is exactly why running under `adl` drops you to `NullSoundDriver` (no ANEs declared, so the audio fallback above fires). `build.ps1` compiles with `-swf-version=20` and flags this same runtime mismatch in a comment beside it.
2. **A plain `.air` package can't carry the sound and Steam add-ons, so it has no sound.** `adt` (the packager) stops with **error 112** when asked to put the FMOD and Steamworks ANEs in a `.air` file. Error 112 means "the target does not support native extensions": the `.air` package type never takes add-ons. **This one is solved.** The "captive runtime bundle" package type does take them. See the measured result below.
3. **The 33→51 jump is *not* the cause of the town crashes.** It is tempting to blame the SDK bump for the gui-SWF crashes, but that was **ruled out** (verified four ways): those crashes are a **symbol-linkage** problem — owned by [`architecture.md`](./architecture.md) → "Resource SWFs and runtime class resolution" — which is version-independent. The gui SWFs ship unchanged as their AIR-33.1 originals; only the app SWF recompiles at 51.

**Measured 2026-10-16: points 1 and 2 are cleared by packaging a bundle with SDK 51. No older SDK is needed.** A bundle carries its own copy of the SDK 51 runtime, so point 1's old runtime is never involved. It also carries both add-ons, so point 2 does not arise. `build.ps1 -Target bundle` built one, and it was started from a clean folder outside both the Steam install and the SDK. Results:
- The automated battle test passed against it (7 of 7).
- The game log shows FMOD starting and its sound banks loading, with no silent-driver fallback.
- The owner heard music and battle sounds.
- With Steam running, the Steam add-on loaded and a real Steam account signed in.
- Ctrl+Shift+A started an offline practice battle.

The earlier plan to try the original SDK 33.1 rested on reading error 112 as a version mismatch. It was not one, so that experiment was never needed. Point 3 is untouched. Recipe and caveats: "Windows self-contained bundle" below. The experiment's plan is in [`../misc/Plan-Issue-12-Player-vs-AI-Public-Release.md`](../misc/Plan-Issue-12-Player-vs-AI-Public-Release.md).

## Common JPEXS artifacts and how to fix them

The decompile is ~95 % compilable as-is. The 5 % that fails almost always falls into these buckets:

| Symptom                                         | Cause                                                                                       | Fix                                                                                                       |
| ----------------------------------------------- | ------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------- |
| `Method must be marked override`                | JPEXS lost an `override` keyword that the bytecode implied.                                 | Add `override` to the offending method, in `src/` (not in `_decompiled/` — patches survive re-decompile). |
| `Incompatible override`                         | Decompiler picked the wrong type for a parameter that was a base class in the bytecode.     | Widen the type in `src/` (`* `, `Object`, or the actual base class).                                      |
| `Cannot resolve attribute` on a `private` field | A method references a private field of another class — decompile artifact, not real source. | Make the field `internal` or add a public getter, in `src/`.                                              |
| Compile loops forever                           | A circular `import` was reconstructed incorrectly.                                          | Move the offending `import` block to the top of the file or fold the class into its caller.               |

Patches **belong in `src/`**, never in `_decompiled/`.

For deeper guidance on AS3 patch hygiene, see [`bsf-client/CLAUDE.md`](../CLAUDE.md) → "AS3 Coding Standards" and "Refactoring Protocol".

## Patching a resource gui SWF (`patch-gui-swf.ps1`)

The three-step flow above only rebuilds `app.game.air.swf`. The **resource gui SWFs** (`great_hall.swf`, `mead_house.swf`, `battle_initiative.swf`, …) ship as Stoic's originals and are never recompiled — so when the bug is in a **symbol-linked** class baked into a resource SWF (or a getter-called-as-a-function, `#1006`), no `src/` overlay can reach it. The only fix is to edit that SWF's bytecode directly with JPEXS. See [`architecture.md`](./architecture.md) → "Resource SWFs and runtime class resolution" for _when_ this is the right mechanism (vs. an app-side shim or a domain reroute).

`scripts/patch-gui-swf.ps1` is the worked example: it fixes the Ranked-match crash (`#1006`) by swapping one AVM2 instruction in `great_hall.swf`. It reads the install SWF **read-only** and writes a patched **copy** to `_build/great_hall.patched.swf` — it does **not** install anything (Ranked is online-only, so that patch stays shelved). Use it as a template for future resource-SWF patches.

The hard-won, reusable parts of the recipe (these cost a session to rediscover the first time):

- **First, find _every_ call site — sibling classes in the same SWF often share the drift.** A method-turned-getter (or a dropped property) is usually called from more than one place. Before patching, `grep -rn` the whole extracted tree (`_decompiled/gui/<swf>/`) for the member and patch each site (or explicitly document the ones you defer). Real example: the Ranked `totalPower()` fix in `GuiGreatHallBannerVersus` has identical, separate twins in `GuiGreatHallBannerTournament` (`onTourneyBannerClick`, `onJoinClick`) — same SWF, different method-body indices — that a Versus-only patch silently misses.
- **`-replace` addresses AS3 method bodies by their _global_ index in the SWF's ABC**, not by class+method: `ffdec -replace <in> <out> "<dotted.class.Name>" <pcode-file> <methodBodyIndex>`. There's no clean CLI way to read that index (`showMethodBodyId` / `-config export.formats=…` are GUI-only — see the last bullet), so derive it once by sweep, then **bake it in with a verification guard** (intrinsic to a fixed asset, so it won't drift — but the guard aborts rather than emit a bad patch if the SWF is ever replaced):
  1. Export the class P-code: `ffdec -selectclass <Class> -format script:pcode -export script <dir> <swf>`.
  2. For a candidate index _i_, `-replace` your edited method block into a throwaway output, re-export, and check whether the target instruction disappeared from the class.
  3. The single _i_ whose patch is the _only_ one that removes the instruction is the method-body index. Narrow the sweep first: replacing an arbitrary index and re-exporting reveals which class that index belongs to, so you can home in on the target class's block (indices run roughly in script order).
- **Import the whole `method … end ; method` block, not just the `body`.** A body-only import silently drops the method's parameter signature (`foo(param1:T)` → `foo()`); a 0-param method later invoked _with_ an argument throws AVM2 `#1063` at call time — you'd trade one crash for another.
- **The getter-as-function fix is `callproperty X, 0` → `getproperty X`.** Identical stack effect (both pop the receiver, push one value). The patched body is one byte shorter (no arg-count operand), so JPEXS renumbers the method's jump-offset labels (`ofs0064` → `ofs0063`); that renumbering is cosmetic, not a behavior change.
- **Verify by re-decompiling the _patched copy_ and diffing its P-code against the original** — the only lines that may differ are the swapped instruction and those `ofs####` labels. Also hash the input SWF before/after to prove it was untouched. `patch-gui-swf.ps1` runs all of these checks itself and deletes its output if any fails.
- **Don't trust the GUI-only knobs from the CLI.** `showMethodBodyId` and `-config export.formats=…` do _not_ annotate the CLI P-code export with method indices (they affect the JPEXS GUI panel only) — which is why the index has to be derived by the sweep above.

## Per-target build notes

### Windows (plain `.air` package)

- Produces a `.air` file. The installer asks the user to install Adobe AIR if not present, then unpacks under `%PROGRAMFILES%`.
- For a one-click installer, build the bundle below and make the setup file from it.
- **A `.air` file cannot carry the sound and Steam add-ons** (error 112). For a build with sound, use the bundle below.

### Windows self-contained bundle (`build.ps1 -Target bundle`)

This produces a game folder that starts from its own `.exe`, with sound. A "captive runtime bundle" is a folder holding the game's `.exe`, its own private copy of the AIR runtime, and both add-ons. It has the same layout as the Steam install's `win32\` folder.

```powershell
$env:AIR_HOME = "C:\AirSDK\AIRSDK_51.3.2"
.\scripts\build.ps1 -Target bundle
```

**Without the crash on closing:** add `-KeepSoundLoaded`. With sound on, the game crashes each time it closes, because Windows removes the sound library while it is still playing. The option packages a changed copy of the sound add-on that stays loaded until the game has ended. `scripts/patch-sound-addon.ps1` makes that copy from your own Steam install and checks its fingerprint before and after. It is off unless you ask, because handing players a changed copy of a 2013 file is the owner's decision. Why it works: [`architecture.md`](./architecture.md) → "Why the game crashes when it closes".

That one command compiles the game, then runs `scripts/build-anes.ps1`, then packages. `build-anes.ps1` repacks the two add-ons from the Steam install into `_build\anes\`; the Steam folder is only read. The finished folder is `_build\bundle\win32\`. Pass `-GamePath` if the Steam install is somewhere else. Like every package, it is signed, and it uses the certificate under [Signing certificate](#signing-certificate). `-StorePass` skips the password prompt, but use it only with a throwaway certificate, since the command line is saved in your shell history.

**What it needs around it.** The game finds its art and sound in `..\assets` and `..\gui`. A working copy therefore looks like this, with the two folders copied from a Steam install:

```
<any folder>\assets\
<any folder>\gui\
<any folder>\win32\        <- _build\bundle\win32
```

**Starting it.** `scripts\run-adl.ps1 -Bundle -GamePath <folder>\win32` starts it with the usual test arguments and checks that the game file is ours. The test driver does the same when `BSF_BUNDLE=1` is set: see [`driving-the-client.md`](./driving-the-client.md) → "1. The launch, in order". To start it by hand, run the `.exe` **from inside `win32\`**, with the same arguments. A double-click passes none, and then the game signs in to the **live** community server: see [`architecture.md`](./architecture.md) → "Boot sequence", step 3. Measured 2026-10-16 with `--steam true`: started from inside `win32\`, the log line is `SteamAPI_RestartAppIfNecessary RESULT 219340 false` and the account signs in. Started from another folder (the repository's) it is `true`, and the game quits and Steam opens the copy in the Steam library instead. The likely reason, not measured, is that Steam reads `steam_appid.txt` from the folder the game was started from.

**What is inside, and why.**
- **32-bit** (`-arch x86`): both add-ons exist only as 32-bit Windows DLLs. The runtime comes from the SDK's `runtimes\air-captive\win` (measured by comparing the files).
- **The descriptor** is a copy of `META-INF/AIR/application.xml` with the namespace set to the SDK's own, read from `airsdk.xml`. It keeps `<extensions>`, which `run-adl.ps1` strips.
- **From the Steam install:** `fmodex.dll`, `fmod_event.dll`, `fmod_event_net.dll` (the sound engine the FMOD add-on calls), `steam_api.dll`, `steam_appid.txt`, and `icon\`.
- **The add-ons**: `build-anes.ps1` zips each one's `catalog.xml` + `library.swf` into a `.swc` (a Flash library file), then has `adt -target ane` rebuild the `.ane` from that `.swc`, the 2013 `extension.xml` (accepted unchanged) and the DLL folder.

**The SDK licence: read it before handing the folder to players.** It is `AIR SDK license.pdf` in the SDK folder (HARMAN's text dated 2019-07-31). Five clauses matter here. These are what the text says, not legal advice:
- Section 3.3(a)(i) allows distributing the runtime files only as copied in by the build tools, which is what a bundle is. (The clause spells the folder `air-captivate`.)
- Section 3.3(a)(iv) forbids distributing the build tools themselves, so never ship `adl.exe` or `adt`.
- Section 4 says a free-tier app shows a HARMAN/Adobe splash screen at start-up.
- Section 6.1 says "you shall not create or distribute any Developer Application that runs without installation". A zip that is unpacked and run may fall under that. The clause covers creating such a program as well as handing it out, and a breach ends all rights under the licence at once. So decide whether the folder needs an installer before building more on it, not only before publishing. **Decided 2026-10-16: it does.** Players get the folder through a setup file; see [Windows installer](#windows-installer-build-installerps1) below.
- Section 6.4 ("Privacy") says you "will conspicuously post a privacy policy that tells users what personal data you are going to use and how you will use, display, share, or transfer that data", and must include the policy's web address in the program. This is why the community server has a public privacy page at `/privacy` (BSF-Custom-Server #377). The game shows its address at the bottom right (`src/game/gui/PrivacyLine.as`). The `/privacy` page is live.

### Windows installer (`build-installer.ps1`)

**Why there is one.** Section 6.1 of the SDK licence (quoted above) rules out handing players a folder that "runs without installation". The SDK's own release notes (51.3.2, §6 "Windows builds") recommend a bundle "packaged up using a third party installer mechanism", which is what this is. It uses Inno Setup, a free, widely used installer maker. The comparison with other installer types, and the owner's choices, are on [BSF-Custom-Server #47](https://github.com/Banner-Saga-Factions/BSF-Custom-Server/issues/47).

**Building it.** Install Inno Setup 6.3 or later once (`winget install JRSoftware.InnoSetup`; free for non-commercial use), build the bundle, then build the setup file:

```powershell
$env:AIR_HOME = "C:\AirSDK\AIRSDK_51.3.2"
.\scripts\build.ps1 -Target bundle
.\scripts\build-installer.ps1 -GamePath "$env:LOCALAPPDATA\Programs\tbs_factions_strand\win32"
```

`-GamePath` here names an installed community copy, whose art and sound match the saved baseline described below. An unmodified Steam copy, the default, does not match, and the script stops.

The script copies the bundle, plus `assets\` and `gui\` from the Steam install or an installed community copy (only read), into `_build\installer-stage\`. It then writes two files into `_build\installer\` and prints both SHA-256 fingerprints:

- `BSF-Client-Setup-<version>.exe`: the full setup file (about 742 MiB), for new installs or after art or sound change.
- `BSF-Client-Update-<version>.exe`: the small update file (about 8 MiB), which replaces only `win32\` on an already-installed copy.

Before building the small update file, the script checks `assets\` and `gui\` against `installer/assets-baseline.json` (which records the minimum base version, file count and combined SHA-256 fingerprint of the art and sound folders). If those folders differ, the script stops so players are never given a small update that would break the game. Each run first deletes an earlier small update file of the same version.

**When a release changes art or sound on purpose,** build it with `-FullOnly`. The script then prints the new `fileCount` and `sha256`. Put both in `installer/assets-baseline.json`, and set `minVersion` to that release's version. Nothing checks that `minVersion` was raised, and if it was not, the next small update file accepts players who still have the old art.

**What the small update file checks.** It shares the same app ID and install folder as the full setup file, and hides the folder-picker page. Before installing, it checks Windows' uninstall record and refuses, giving `https://bsf-server.duckdns.org/download` as the place to get the full setup file, when:
- the game is not installed yet, or its `assets\` or `gui\` folder is missing;
- the installed version is older than `minVersion`, or is not three numbers;
- a newer version than the update is already installed.

It also refuses a folder given on the command line (`/DIR=`) that is not the installed game's.

Reinstalling the same version is allowed for repair. During an update, Setup offers to close the game if it is running, and old contents inside `win32\` are cleared before the new files are copied in (a packaged AIR bundle stops starting if only its game file is swapped), and Windows' reported install size is refreshed to the full game folder size so "Apps & features" does not drop to the size of the update.

**The version** is `NUMBER` in `src/game/cfg/SetupVersion.as`, and nowhere else. The game compares it with the newest one the server names, so a setup file with another number would make the game wrong about itself. `build.ps1` reads it from the source it compiles and writes it to `_build\bundle\setup-version.txt`; `build-installer.ps1` takes it from there and has no option for it. It must be above the original game's `1.10.51`, which the game's descriptor keeps.

**The order when publishing a version.** The server's answer is what makes every installed game say "a newer version is out", so the files must already be there:
1. Raise `NUMBER`, commit, and build the bundle, full setup file, and small update file from that commit (or pass `-FullOnly` if art or sound changed).
2. Publish the setup file (and the small update file, if built) on GitHub Releases.
3. Only then change `bsf-server/src/installerRelease.ts` ([local](../../bsf-server/src/installerRelease.ts) | [GitHub](https://github.com/Banner-Saga-Factions/BSF-Custom-Server/blob/main/bsf-server/src/installerRelease.ts)) with the full setup file's release tag, file name, version and fingerprint, and deploy the server. That file has room for one download only, so it cannot name the small update file.
4. After publishing and deploying, search both repositories for the old version number, the old launch options, and phrases such as "not built yet" or "no released game", and correct what the release made false. The 1.14.0 release made two sentences false that nobody had edited.

The script's options:
- `-LaunchArgs`: what the shortcut passes to the game. The default, `--steam true --server http://localhost:8082/`, is for local tests, so never publish a setup file built without `-LaunchArgs`. From 1.14.0 on, the published setup file is built with `-LaunchArgs ""`: its shortcut passes nothing, and the game then goes to the community server by itself (BSF-Client #135).
- `-PrivacyUrl`: shown before installing. Licence section 6.4 needs a published privacy policy, with its address shown inside the game as well ([BSF-Custom-Server #377](https://github.com/Banner-Saga-Factions/BSF-Custom-Server/issues/377)). The privacy policy is live and the game shows its address; pass `https://bsf-server.duckdns.org/privacy`.
- `-GamePath`: the Steam install's (or installed community copy's) `win32` folder, as for `build.ps1`.
- `-FullOnly`: skips the small update file and asset baseline check (for releases that intentionally change `assets\` or `gui\`).
- `-BaselinePath`: overrides `installer/assets-baseline.json` when testing against another baseline.

**Rebuild the bundle after every commit.** The commit check recompiles the game file, so a bundle built before a commit is out of date. The script refuses a bundle whose game file is older than the last compile. It cannot see source edits that were never compiled.

**What the setup file does.**
- It installs for the current user only, with no admin prompt, into `%LOCALAPPDATA%\Programs\tbs_factions_strand`. The player can change the folder on a first install; an upgrade reuses it.
- It adds a Start-menu entry "Factions (The Banner Saga Community Version)", an optional desktop shortcut (unticked by default), an uninstaller, and a line in "Apps & features". Setup files up to 1.13.0 use the older name "The Banner Saga Factions (Community Server)" (BSF-Client #136).
- The shortcuts, "Apps & features" and the setup file show our own icon, `installer/bsf-community.ico` (two fighters from the game's art), so this copy is told apart from the Steam one. The game's `.exe`, and probably its taskbar button, keep Stoic's icon. The window title is the new name, without a number.
- Installing over an older copy deletes the two shortcuts with the older name. A shortcut the player renamed or moved is left alone.
- The shortcuts start the game **from inside `win32\`**, for the Steam reason given in "Windows self-contained bundle" above.
- Before installing, a page shows the privacy-policy address and a short note explaining the HARMAN logo. Licence section 4 requires that logo on the free tier, and section 3.2 forbids removing it.
- Running a newer setup installs over the old copy in the same folder. A fixed ID inside `installer/bsf-factions.iss` ties the versions together. Never change it.
- Uninstalling removes the files the setup installed, the shortcuts and the "Apps & features" entry, and nothing else. Saved games and the game's logs live in `%APPDATA%\TheBannerSagaFactions`, and they are shared with a Steam copy, because both use the same app ID (see [Distribution & certificate identity](#distribution--certificate-identity)). They are never touched.
- It never includes the SDK's tools (`adl`, `adt`), the test helper in `mods\`, or `bk-app.game.air.swf`. Both the script and the installer script leave them out, and the script also stops if `adl` or `adt` reached its staging folder.
- The setup file is **not signed**, so Windows SmartScreen stops it when it was downloaded. See below.

**Measured on 2026-10-16** (setup 1.11.0, 777,414,682 bytes, from a bundle signed with a throwaway test certificate):
- Installing with the defaults showed no admin prompt. The uninstall entry is under the current user only.
- With Steam running, the Start-menu shortcut started the installed copy. Its log shows `SteamAPI_RestartAppIfNecessary RESULT 219340 false`, the art and sound came from the installed folders, and `FmodSoundDriver initialized` appeared. A Steam account signed in to a local server, the HARMAN logo showed, and music played.
- The game wrote **no files** inside the install folder during that run. Its log went to `%APPDATA%\TheBannerSagaFactions\Local Store\logs\`.
- Running the same setup again over the installed copy reinstalled it in place, in the same folder, with the shortcut kept. It took about 50 seconds.
- Uninstalling removed the folder, both shortcuts and the "Apps & features" entry. The Steam install was unchanged (every file had the same size and date), and the saves were byte-for-byte the same.

**Small update file measured on 2026-12-30** (`BSF-Client #141`, built from `1.14.0` against the shipped `1.13.0` `assets\` and `gui\` of 2,131 files):
- One `build-installer.ps1` run produced both `BSF-Client-Setup-1.14.0.exe` (777,826,996 bytes / 741.79 MiB) and `BSF-Client-Update-1.14.0.exe` (8,690,804 bytes / 8.29 MiB).
- Running `build-installer.ps1` against a Steam copy's `assets\` and `gui\` (2,270 files) stopped with exit code 1 and named `-FullOnly`, without writing an update file.
- Tested in an isolated app ID and folder under `%LOCALAPPDATA%\Programs\` (leaving an existing `1.13.0` copy untouched):
  - Refused when the game was not installed (exit code 1, no folder created).
  - Full install of `1.14.0` reported `DisplayVersion` `1.14.0` and `EstimatedSize` `823440` KB.
  - Refused when the installed version was too old (`1.14.0` against `minVersion` `1.15.0`, exit code 1, version unchanged).
  - Upgrading `1.14.0` → `1.15.0` succeeded (exit code 0), updated `DisplayVersion` to `1.15.0`, kept `EstimatedSize` at the full size (`824144` KB), deleted a test file and folder planted in `win32\`, and left all 2,095 `assets\` files and 36 `gui\` files in place.
  - Reinstalling `1.15.0` over `1.15.0` succeeded (exit code 0, `EstimatedSize` `824171` KB).
  - Refused when a newer version was already installed (`1.14.0` update against `1.15.0`, exit code 1, version unchanged).
  - Uninstalling afterwards exited 0 and removed the entire install folder, the Start-menu shortcut, and the uninstall registry entry with no leftovers.
- After those runs, the way `win32\` is cleared changed and the `/DIR=` check was added. Tried again the same day, silently, with a tiny stand-in program in place of the game:
  - With the program running and impossible to close, Setup stopped and left `win32\` as it was.
  - With it closed, the update removed the planted old files and kept `assets\` and `gui\`.
  - A `/DIR=` naming another folder was refused (exit code 7), and that folder was unchanged.
  - Uninstalling left nothing behind.

**What a player sees from SmartScreen** (measured with the setup file marked as downloaded):
1. A window titled **"Windows protected your PC"**: "Microsoft Defender SmartScreen prevented an unrecognized app from starting. Running this app might put your PC at risk." The only button is **Don't run**.
2. Clicking **More info** shows "App: BSF-Client-Setup-1.11.0.exe" and "Publisher: Unknown publisher", and adds a **Run anyway** button.
3. **Run anyway** starts the setup.

Release notes must explain this and give the SHA-256 fingerprint, so players can check that the file is the one we built.

**Before publishing**, which is a separate step: build the bundle with the real certificate rather than a test one (the setup file itself stays unsigned), and pass `-LaunchArgs ""` and the privacy-policy address.

### Android (`-target apk-debug`)

**Remove the Steamworks ANE before packaging:**

In `META-INF/AIR/application.xml`, delete or comment out the `<extensionID>` block referencing `air.steamworks.ane.SteamworksAneContext` for mobile targets. The Steamworks ANE is Windows/Mac-only — `adt` will fail if you leave it in.

- Sign with the standard Android debug key (`adt -certificate -cn debug 2048-RSA android-debug.p12 debug`) for sideloading; production releases need a real Play Store key.
- The `bsf://` URL scheme registration **would** be added for Android via an `<android><manifestAdditions>` block — **planned; not yet in the committed descriptor** (`META-INF/AIR/application.xml` has no `<android>` block today).

### iOS (`-target ipa-debug`)

- Requires an Apple Developer account, a provisioning profile (`.mobileprovision`), and an `iOS Distribution` `.p12`.
- Same Steamworks-ANE-removal step as Android.
- The `bsf://` URL scheme registration **would** go in the `<iPhone><InfoAdditions>` block as `CFBundleURLSchemes` — **planned; not yet in the committed descriptor** (the current `<iPhone>` block declares only `UIDeviceFamily`).

## "I just want to point the client at my custom server"

You don't need to rebuild anything. Pass `--server` as a launch argument to the AIR executable:

```powershell
& "C:\Program Files (x86)\The Banner Saga Factions\TheBannerSagaFactions.exe" --server "http://localhost:8080/"
```

Always give it. The rest of the build pipeline is only needed if you're actually patching `.as` code. See [`architecture.md`](./architecture.md) → "Configuration hierarchy" and [`wire-protocol.md`](./wire-protocol.md).

## Related reading

- [`README.md`](../README.md) — quick-start version of this doc.
- [`architecture.md`](./architecture.md) — what gets built and why.
- [`bsf-client/CLAUDE.md`](../CLAUDE.md) — AS3 coding standards and patch-file rules.
- [`reference-codebases.md`](./reference-codebases.md) — when to read 2013 source vs decompile.
