# What we measured on this Mac

MacBook Pro 16-inch, M1 Pro (`MacBookPro18,1`), macOS 27.3.1 (26C91), on battery, 2026-12-29.
Raw logs are in `tools/probe/data/`, which git ignores. One run each, so treat the numbers as a first look.

## Apple's fan behaviour

Nine busy cores for 8 minutes, then a cooldown, with nothing else controlling the fans:

| Time | CPU average | Apple's target, left / right |
|---|---|---|
| Load starts | 58°C | off |
| 8 minutes of load | 63 to 68°C | off throughout |
| 18 s after the load stopped | 62°C | 1522 / 1643 RPM |
| The next 3 minutes, cooling | 62 down to 49°C, then about 52°C | 1522 / 1643 RPM, unchanged |
| 206 s after the load stopped | 53°C | off |

- The fans were off for the whole load and started only after it. Apple isn't following the CPU temperature of the moment. We don't know what triggers it: no single sensor explains it in this log.
- So the handoff's idea of estimating Apple's target from CPU temperature won't work as written. At 62°C we saw both "off" and 1522 RPM.

CPU and GPU both busy for 204 s, then 90 s of cooldown (`tools/probe/hotload.sh`):

- Apple started the fans about 52 s in, with the CPU average near 80°C and the GPU near 87°C.
- It asked for 1522 / 1643 RPM and never changed that, up to 82°C CPU and 89°C GPU. It was still asking for it at 56°C, when the log ended.
- So a target of 1650 RPM or more on both fans was at or above Apple's at every moment we have logged. Above 89°C, and under longer loads, we haven't looked. Don't claim "never less than Apple".

## The safety rule we build on

1. Our own curve decides, on the chip temperature: the higher of the CPU and GPU averages.
2. Whenever we hold the fans, each one gets at least 1700 RPM, and never less than Apple's target at takeover.
3. Every preset reaches full speed by 95°C.
4. We hand back to macOS only once the chip is cool, or on quit, crash, sleep or unreadable sensors.

## Fan keys

- There is no `Ftst` key.
- `F0Md`/`F1Md`: 3 with the fans asleep, 0 with Apple running them, 1 when an app holds them (seen with Macs Fan Control).
- Limits: left 1499 to 4296 RPM, right 1499 to 4744 RPM.
- Fan and temperature readings need no admin rights.

## Sensors

- CPU cores appear as ten groups of three `Tp` keys. The middle ones are `Tp01 05 09 0D 0H 0L 0P 0T 0X 0b`; their average is our CPU average for now.
- One snapshot under Macs Fan Control put its "CPU Core Average" at about 46.3°C, worked out from its fan targets. Ours read 46.9°C. That needs a longer comparison.
- CPU and GPU averages stay close: the CPU was about 2°C hotter under a CPU load, and the GPU about 7°C hotter with both busy.
- GPU keys `Tg05` and `Tg0D` read a fake 9.2°C when the GPU is asleep. Ignore such readings, or the average is wrong.
- Battery: `TB0T`, `TB1T`, `TB2T`. It rose from 31.9 to 33.3°C during the load.

## Noise

Cesar can't hear 2222 RPM (his report, 2026-12-29). Mr. Fantastic stays at or below 2200 RPM up to 52°C. To find his real limit, run `tools/probe/fantest.sh listen` in a quiet room.

Later that day he couldn't hear 2700 either, and 2800 was barely audible. So the fan speed turns green at about 2200 RPM and yellow at about 2700.

## Taking and returning the fans

From `tools/probe/fantest.sh`, one run at about 21 W with the fans asleep:

- **The minimum can't be raised.** The Mac refuses writes to `F0Mn` (SMC result 0x86).
- **Taking over works directly** and took 0.05 and 0.19 s. No unlock was needed.
- **From a standstill, the fans need about 2 s to start turning** and about 5.5 s to reach 2500 RPM. They then stayed within about 60 RPM of the target.
- **Handing back a spinning fan stops it** when Apple wants it off: from 2500 to 0 RPM in about a second.
- **After such a stop, a restart is slow.** A new target sent 3.5 s after the stop got no movement for the 8 s we held it. The first movement came about 13 s after the stop, when we had already let go.
- While we hold the fans, `F0Tg` and `F1Tg` show our target, so they no longer tell us what Apple wants. We haven't checked whether another key does.

So handing the fans back regularly to see what Apple wants is out: they would stop and restart each time.

### Sleep

From the system log of four sleeps on 2026-12-29 and 30 with Fantastic running, one of them overnight with the lid closed:

- **The fans go back to macOS before the Mac sleeps.** The helper answered each sleep notice in 0.55 to 0.69 s. It waits for macOS to have held the fans for at least 0.3 s, and a failed hand-back would take about 12 s.
- **Background wake-ups overnight didn't involve the helper.** It logged no power response between closing the lid at 22:37 and opening it at 5:53.
- **The helper takes the fans again after waking.** It did so 12 s after the 12:34 wake, and both fans then ran within about 12 RPM of the target.

This is from logs and from readings after waking. Nobody recorded the fan speeds during the sleep itself.

### Lid closed, Mac kept awake

2026-12-30, from macOS's own power log, on battery. Amphetamine kept the Mac and its screen awake, and Vivid had the screen at about 1600 nits. The lid was shut from 21:48 to 22:16.

- **Fantastic held the fans the whole time**, at 2050 to 2500 RPM, following the chip.
- **The screen stayed lit under the lid.** The `PDBR` sensor, which follows the backlight, read about 19 W of the Mac's 25 W near the end. The CPU and GPU took about 3 W.
- **The battery went from 29.2 to 38.5°C.** It had stayed near 29.5°C for the 45 minutes before, at a similar or higher total power with the lid open.
- **`pmset displaysleepnow` turns the screen off even while Amphetamine holds it on.** `PDBR` went from 16.6 to 0.05 W, and Amphetamine still kept the Mac awake.

So since 1.2.0 the app turns the screen off when the lid closes. In one real lid close, with Amphetamine on, the screen went off 3 s after the lid shut and stayed off for the 73 s until it opened. The Mac stayed awake. How much cooler that keeps the Mac over a longer time isn't measured yet.

### Helper crash

One run on 2026-12-30: the helper was force-quit with `kill -9` while it held both fans at about 3,100 RPM and the app stayed open. Times count from the crash.

- **macOS started the helper again almost at once, and it gave the fans back within about 0.5 s.**
- **macOS then stopped both fans**, which read 0 RPM by 1.4 s.
- **The helper took the fans again at about 12.5 s**, without the app being reopened. About 10 s of that is our own rule that the chip must stay warm for 10 s first.
- **The fans started turning at about 25 s** and were up to speed by about 29 s, so they stood still for about 24 s. Part of that is the slow restart described above.

## Not tested yet

Whether Apple's wish stays visible in some other key, Apple's speeds above 89°C or under longer loads, battery temperature with and without a boost, fan power, and the highest speed Cesar can't hear.

## What published research says

Read on 2026-12-29. "Abstract" means we read only the abstract or an excerpt.

**Batteries.** Heat ages them, and so does cold.

- A Sony LCO/graphite cell lost 4.22% of its capacity after 260 cycles at 25°C and 13.24% at 55°C. One cell at each temperature. [Leng et al. 2015](https://pmc.ncbi.nlm.nih.gov/articles/PMC4526891/)
- LCO/graphite cells lasted longest at 15 to 25°C, and life fell roughly in a straight line from there to 45°C. [Spitthoff et al. 2023](https://discovery.ucl.ac.uk/id/eprint/10169672/1/batteries-09-00249-v2.pdf)
- NMC/LMO 18650 cells aged slowest near 25°C and faster on both sides of it. [Waldmann et al. 2014](https://ui.adsabs.harvard.edu/abs/2014JPS...262..129W) (abstract)
- These are battery temperatures in a lab, for other cells. Ours was 31 to 34°C during the tests. We don't know this Mac's cell chemistry, and we haven't measured whether faster fans cool the battery, so there is no battery preset and the app makes no battery claim.

**Skin.** 43°C was the threshold for significant discomfort with a tablet, in a study of 60 people. [Google, 2026](https://research.google/pubs/an-empirical-study-of-tablet-ergonomics-the-interplay-of-temperature-orientation-and-use-behaviors/) (abstract). That is the surface, not the chip. Notebookcheck measured at most 39°C under this MacBook model at full load in a 20°C room. [Review](https://www.notebookcheck.net/Apple-MacBook-Pro-16-2021-M1-Pro-in-Review-The-best-multimedia-laptop-for-content-creators.579013.0.html). A hot room or a lap makes it warmer. Cesar feels heat once the chip average is around 48 to 52°C, and Mr. Fantastic is tuned to that.

**Power.** A hotter chip leaks more power, and a faster fan uses more, so there is a best point in between. On one server it was near 70°C, at a low 2400 RPM. [Zapater et al. 2013](https://www.bu.edu/peaclab/files/2014/03/zapater_DATE13.pdf). The number doesn't carry over to a laptop; the shape should. By the usual fan rules, power grows with the cube of speed, so 2200 RPM takes about an eighth of what 4400 does.

**Noise.** Rule of thumb: doubling the speed adds about 15 dB. [DigiKey](https://www.digikey.com/en/articles/important-parameters-for-optimizing-dc-fan-operation)

**Fan wear.** Bearing grease ages faster when hot, and higher speed also shortens life. [Electronics Cooling 1996](https://electronics-cooling.com/1996/05/how-to-evaluate-fan-life). We found no study of laptop fans or of starting and stopping them.

## What the presets take from this

| Choice | Based on |
|---|---|
| Mr. Fantastic: 1700 from 45°C, 2200 at 52°C, 3200 at 60°C, full at 70°C | His comfort range: 65°C on the CPU average would alarm him. A preference, not a limit from a study; the cooling isn't measured yet |
| Long stretches at a low speed instead of short fast ones | Power and noise climb steeply with speed |
| At least 2 minutes per hold, and a full minute cool before letting go | Judgement: fewer starts and stops |
| Slowest speed 1700 RPM | Just above Apple's 1522 / 1643 |
