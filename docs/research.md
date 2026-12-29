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

Cesar can't hear 2222 RPM (his report, 2026-12-29). The Quiet preset is capped at 2200 RPM until `tools/probe/fantest.sh listen` is run in a quiet room.

## Taking and returning the fans

From `tools/probe/fantest.sh`, one run at about 21 W with the fans asleep:

- **The minimum can't be raised.** The Mac refuses writes to `F0Mn` (SMC result 0x86).
- **Taking over works directly** and took 0.05 and 0.19 s. No unlock was needed.
- **From a standstill, the fans need about 2 s to start turning** and about 5.5 s to reach 2500 RPM. They then stayed within about 60 RPM of the target.
- **Handing back a spinning fan stops it** when Apple wants it off: from 2500 to 0 RPM in about a second.
- **After such a stop, a restart is slow.** A new target sent 3.5 s after the stop got no movement for the 8 s we held it. The first movement came about 13 s after the stop, when we had already let go.
- While we hold the fans, `F0Tg` and `F1Tg` show our target, so they no longer tell us what Apple wants. We haven't checked whether another key does.

So handing the fans back regularly to see what Apple wants is out: they would stop and restart each time.

## Not tested yet

Whether Apple's wish stays visible in some other key, Apple's speeds above 89°C or under longer loads, sleep and crash recovery, battery temperature with and without a boost, fan power, and the highest speed Cesar can't hear.
