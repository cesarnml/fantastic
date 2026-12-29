# Fantastic: Mac fan control app, ready to start

Written 2026-12-25. Nothing is built yet. Cesar asked for this handoff so development can start on a later day. **Do not write code until he says to start.**

Each claim below is marked where it matters: **[measured]** by us or a named project, **[read]** in source code, **[proposal]** for our own judgement, **[unknown]** for things to test first.

## Goal

A free, MIT-licensed Mac menu bar app that keeps the laptop cool and quiet, with presets people can use without guessing. It started because Macs Fan Control charges for saved presets. It is one of a planned series of small, independent Mac utilities; a combined app may come much later and is out of scope.

What Cesar wants, in his terms:

- **Never hotter than Apple would run it.** Our fans may only spin faster than macOS would at that moment, never slower. He sees Apple as too conservative about cooling.
- **Barely audible, ideally silent, for as long as possible, while staying cool.** 55°C average CPU already feels hot on his lap; lukewarm is the most he likes. He was at 48°C when he wrote this.
- **A few sensors only:** average CPU, average GPU, maybe battery. No long sensor list.
- **Temperature and fan RPM in the menu bar,** in plain monochrome when all is well, then yellow, orange and red as things heat up. Levels come from the app or the user.
- **Ready-made presets based on evidence,** covering battery lifespan, battery life per session and fan wear, with no claims we can't support.
- **As little CPU and battery use as possible** without losing effectiveness.
- **Better than fanfan,** not a copy of it.

## Status

- Finished: search for existing apps, code review of fanfan, first research pass on the "never less than Apple" rule, batteries and fan wear.
- Not started: hardware experiments, app, helper, icon, repo. `/Users/cesar/code/fantastic` is not a git repository and holds only this file.

## Decisions

Made by Cesar:

- Build our own app, inspired by fanfan. Its code may be pulled in with MIT credit where that is effective, and we aren't tied to its design.
- The fans may only be more aggressive than Apple, never less.
- Test only on his own Mac: MacBook Pro 16-inch, `MacBookPro18,1`, M1 Pro, 16 GB, macOS 27.3 (26C62). Say that is what is known to be supported and that other Macs and older macOS versions might work. Don't propose test programmes for other hardware.
- MIT license. Working name: Fantastic.

Ruled out: using fanfan as is, and copying from GPL projects (FanBar, Fanito), which would force us off MIT.

## Proposed architecture [proposal]

A SwiftUI/AppKit menu bar app plus a small root helper registered with `SMAppService`, talking over XPC.

| | fanfan [read] | Fantastic |
|---|---|---|
| Who decides fan speed | The app; the helper obeys | The helper, so the safety rule can't be bypassed or stall with the app |
| Lowest speed allowed | 0 RPM at any temperature | Never below Apple's demand; there is no "stop fan" command |
| Default state | Controls the fans throughout Auto mode; optional Smart Assist waits until extra cooling is needed | Always leaves Apple in charge and steps in only when a preset wants more |
| Presets | Temperature curves only | Sensor, curve or fixed boost, noise cap, and left/right settings together |
| Loops | 2 s sensor timer, 2 s control timer, 3 s lease renewal and a 1 s helper timer | One adaptive loop in the helper |
| Sensors read each tick | Every live CPU and GPU key it discovers | A short fixed list for M1 Pro, plus fallback discovery on other Macs |

Fanfan's Smart Assist is the closest existing idea to our rule, and worth reading. It takes over only when its target beats every fan's current demand by 300 RPM, but once engaged it no longer compares against Apple.

### The "never less than Apple" rule

This is the main design problem. While macOS is in charge, Apple's target is readable (`F0Tg`, `F1Tg`). **[unknown]** Once we take over, those keys hold *our* target, so Apple's live answer may no longer be visible.

The simple fix, raising the minimum speed (`F0Mn`) and letting Apple go above it, looks closed: GlassFan reports that writes to `F0Mn` return success and are discarded. It lists that under its M3 Pro measurements, so confirm it on the M1 Pro.

Proposed rule, enforced in the helper:

1. With Apple in charge, read its target. Step in only when the preset wants clearly more.
2. While boosting, the floor is the highest of: Apple's target at takeover, and an estimate of what Apple would want at the current temperature.
3. Build that estimate by recording temperature and Apple's target whenever Apple is in charge, and use the upper edge of the data, not the average.
4. Hand back to Apple regularly to refresh the estimate, if the experiments show that this is inaudible.
5. When the chip is hot, or macOS reports serious thermal pressure, run at whichever is higher: full speed or Apple's answer. Never drop speed because of an alarm.
6. To go lower, release the fans to macOS. Never command a lower speed.
7. On quit, crash, app disconnect, sleep, stale sensors or helper restart, release the fans to macOS.

Until experiment 2 below succeeds, the rule is exact at takeover and an estimate in between. Don't write "never slower than Apple" in the app or README unless it's proven.

### M1-style Macs and others

- M1 Max (`MacBookPro18,2`) has no `Ftst` key and accepts a direct manual-mode write **[measured by GlassFan]**. macos-smc-fan also reports direct writes on its M1 test machine, and lists a 16-inch M1 Pro `MacBookPro18,1` among its test hardware.
- M3 and M4 Macs may need `Ftst=1`, which GlassFan describes as switching off the Mac's own thermal management.
- Recommendation: v1 uses only the direct write. On Macs that would need `Ftst`, show temperatures and leave the fans to macOS. This is safer and avoids shipping a risky path nobody here can test.

### Low CPU and battery use

- One loop, in the helper. Check about every 2 s while boosting or warming up, and every 5 to 10 s when cool and steady. Use generous timer leeway so macOS can group wake-ups.
- Cache the sensor keys. Don't rescan.
- Update the menu bar only when the displayed number or colour changes.
- Draw nothing while the panel is closed. Stop the loop during sleep.
- Launch the helper to clean up after a crash, but let it exit when no preset is active.
- Goal **[proposal]**: under 0.1% average CPU when idle. Measure it against Macs Fan Control and fanfan on this Mac before claiming anything. For context, a ThermalForge issue reports 4 to 5% idle CPU from polling 50 sensors ten times a second.

## Interface

### Sensors

Show three: **CPU average**, **GPU average**, **Battery**. The user picks which one drives the preset. The helper also watches the hottest CPU/GPU reading for safety without adding it to the interface.

Our CPU average should closely match the "CPU Core Average" in Macs Fan Control, since that is the number Cesar is used to.

### Menu bar

- Show the chosen temperature and the RPM. For two fans, show the average **[proposal]**, with left and right separately in the panel. Cesar wasn't sure which one Macs Fan Control shows.
- **Monochrome** when all is well, then **yellow**, **orange**, **red**. Monochrome must follow the menu bar's light or dark appearance.
- Colour the temperature by heat. Colour the RPM by share of that fan's maximum, because fast fans mean noise and effort, not danger.
- Require a drop of about 3°C before stepping back a colour, so it doesn't flicker.
- Levels are editable, with a reset button. Don't rely on colour alone: the panel should also say the level in words.

Starting levels **[proposal, not from Apple or a study]**:

| | Yellow | Orange | Red |
|---|---|---|---|
| CPU or GPU average | 55°C | 70°C | 85°C |
| Battery | 35°C | 40°C | 45°C |
| Fan RPM, share of maximum | 50% | 70% | 90% |

55°C comes from Cesar's own comfort on his lap. The rest are placeholders to tune.

### Presets

Names are working names. All obey the Apple rule.

| Preset | What it does | What we may honestly say |
|---|---|---|
| **Apple** | No boost | macOS controls the fans |
| **Quiet** (default) | Starts early, stays at or below the highest speed Cesar can't hear | Extra cooling at a speed chosen to stay quiet |
| **Cool Lap** | Aims for about 48°C CPU average and tries to stay under 55°C, accepting some noise | Runs the fans sooner to keep the Mac cooler |
| **Battery Lifespan** | Follows battery temperature, with a moderate speed cap | Batteries age faster when hot, so this keeps the battery cooler, *if* experiment 5 shows it does |
| **Full Blast** | Maximum speed | Maximum cooling, loud |
| **Custom** | User's own, saved and named, as many as they like | |

- **Longest session:** fans use power, so boosting them probably can't extend a single charge. The honest choice is likely "Apple" while on battery. Offer a separate preset only if experiment 6 shows a gain.
- **Fan wear** should shape every preset, not be its own: cap everyday speeds, ramp gently and avoid repeated starts and stops.

## What the research supports

Cesar wants the presets to be factual. Summary so far:

- **Heat ages lithium-ion batteries faster, and so does sitting at high charge.** In Keil et al. 2016, LFP cells in storage lost about 0.2 percentage points a month at 25°C and about 0.5 at 50°C. NCA and NMC cells showed a marked step in ageing near 60% charge. https://iopscience.iop.org/article/10.1149/2.0411609jes (only partly readable; recheck before quoting)
- A 2025 LiFePO4 modelling study found conductivity loss over 36 months of 5.29% at 40°C and 10% charge, versus 10.80% at 40°C and 90% charge. This is not capacity loss. https://pmc.ncbi.nlm.nih.gov/articles/PMC12219620/
- These are other cell types in storage. We don't know this MacBook's cell chemistry, so **never promise a number of extra months or years**.
- **CPU temperature is not battery temperature.** In Cesar's own screenshot the CPU average was 46°C and the battery 30°C. Cooling the CPU helps comfort; the benefit to the battery must be measured.
- Fans can't fix high charge. macOS charge limiting is a separate lever worth mentioning in help text.
- **Fan life** is mostly limited by bearings. An IBM article from 1996 on ball bearings gives a 1.5x change in grease life per 10°C, with speed also shortening life. It doesn't cover fluid bearings, and we don't know which type Apple uses. So: cooler helps, faster hurts, and we can't give a figure. https://electronics-cooling.com/1996/05/how-to-evaluate-fan-life
- **Apple** gives 10 to 35°C as the operating range for the surrounding air, not for the battery or chip. https://support.apple.com/102336
- Not found yet: measured power use and noise of MacBook fans. A Sanyo Denki fan-life PDF returned HTTP 403 and was not read.

## Dead ends

- **Raising `F0Mn`:** reported as silently ignored. Confirm once, then drop it.
- **Copying GlassFan code:** it has no license. Its README is a great source of measurements, but don't take code.
- **A full `git clone` of fanfan:** it stalled for several minutes. Fetching single files by commit from `raw.githubusercontent.com` worked.
- **"fand" project:** claims custom RPM targets are impossible on Apple Silicon. Macs Fan Control, fanfan and GlassFan contradict that.

## Files

In this project:

- `docs/handoffs/2026-12-25-1946-fantastic-fan-app.md`: this file.

In fanfan (https://github.com/hoobnn/fanfan, MIT, commit `ec830ffade812acd6575e0b1b53f5cbd39c3a47a`, v3.0.0). Keep its copyright notice if any code is used:

- `tools/fanfan-smcd/fanfan-smcd.c` and `smc.h`: the helper. The low-level fan access, mode checking and restore/retry logic are worth reusing. The policy is not.
- `scripts/tests/SMCModeTransitionRegression.c`: tests for M1's delayed mode change, a bug they already hit and fixed.
- `fanfan/Core/PermissionsManager.swift`: helper approval and repair.
- `fanfan/Core/FanController.swift`, `struct SmartAssist`: closest idea to our rule.
- `fanfan/Core/SystemMonitor.swift`: sensor keys. The six fixed Apple chip keys read a fake 40.00°C on an M4 Pro, so check ours on the M1 Pro.

Review result: I found nothing malicious in the parts read. The committed helper binary matched its source when rebuilt. The app was not run, the release download was not checked, and most interface files were not read.

Other references:

- https://github.com/agoodkind/macos-smc-fan: `docs/research.md` and `docs/testing.md`, the best explanation of Apple Silicon fan control. Its README says MIT, but GitHub reports the license as "other"; read `LICENSE.md` before using code.
- https://github.com/s1mptom/GlassFan: "Measured on the hardware" in its README, including M1 Max.

## Verification

There is no build or test yet. Known facts about this Mac from Cesar's Macs Fan Control screenshot: left fan 1499 to 4296 RPM, right fan 1499 to 4744 RPM.

## Next steps

Start only when Cesar says so.

1. **Run the experiments with a small throwaway probe.** Ask Cesar to set Macs Fan Control to Automatic and quit it first; it was running a custom setting, and two apps writing the fans will spoil results. Reading needs no admin rights. Writing does, so agree the exact steps with him first. Only write speeds at or above Apple's current target, and restore Apple control on every exit.
   1. Log temperatures, `F0Tg`/`F1Tg`, actual RPM and mode with Apple in charge, from idle to full load. This gives Apple's real curve.
   2. Take over, then look for any key that still shows what Apple wants. This decides how strong the "never less than Apple" promise can be.
   3. Test whether `F0Mn` can be raised, and whether `Ftst` exists.
   4. Release and retake the fans. Time it and listen for a dip or surge.
   5. Compare battery temperature with and without boost, under the same load and room temperature.
   6. Measure fan power at several speeds, on battery.
   7. Have Cesar find the highest RPM he can't hear. That sets the Quiet cap.
2. Write up the results in `docs/research.md` and settle the Apple rule.
3. Set up the repo: `git init`, MIT `LICENSE`, credits file, Xcode project, `CLAUDE.md` with the build and test commands.
4. Build the speed-deciding logic as pure Swift with tests, covering the floor, colours, curves and presets.
5. Build the helper, including crash, sleep and disconnect tests.
6. Build the menu bar and panel, then presets, then settings.
7. Measure CPU and energy use against Macs Fan Control and fanfan.
8. Sign, notarize and publish on GitHub. The README says it's tested on a 16-inch M1 Pro with macOS 27 and might work on others.

## Open questions

None of these block the experiments.

1. **Macs that need `Ftst`:** temperatures only, or try fan control anyway? Recommendation: temperatures only, for safety.
2. **Quiet versus cool:** when Quiet can't hold 55°C silently, should it get louder or let the Mac warm up? Recommendation: stay quiet until about 70°C, then ramp up. Cool Lap is there for people who prefer noise.
3. **Name:** no Mac fan app called Fantastic turned up and Homebrew has no such name, but fantastic.app is taken and Fantastical is a well-known Mac calendar. Suggestion: "Fantastic: Fan Control for Mac". No trademark check was done.

## How Cesar likes to work

- His global rules are in `~/.claude/CLAUDE.md` and override defaults. Discuss first and build only after a clear go, then run through without stopping.
- He dictates, so read for intent. Keep replies short and in plain English, starting with the point.
- Before writing any words users will see, read `~/code/voice/voice.md`, especially "Words in his apps": never make a claim that is only nearly true.
- He cares about polish and low CPU and battery use.
- Never use `pkill` or `killall`. Stage files by explicit path.
