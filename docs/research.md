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
- Still unknown: Apple's speeds under a heavier or longer load, or with the GPU busy.

## Fan keys

- There is no `Ftst` key.
- `F0Md`/`F1Md`: 3 with the fans asleep, 0 with Apple running them, 1 when an app holds them (seen with Macs Fan Control).
- Limits: left 1499 to 4296 RPM, right 1499 to 4744 RPM.
- Fan and temperature readings need no admin rights.

## Sensors

- CPU cores appear as ten groups of three `Tp` keys. The middle ones are `Tp01 05 09 0D 0H 0L 0P 0T 0X 0b`; their average is our CPU average for now.
- One snapshot under Macs Fan Control put its "CPU Core Average" at about 46.3°C, worked out from its fan targets. Ours read 46.9°C. That needs a longer comparison.
- GPU keys `Tg05` and `Tg0D` read a fake 9.2°C when the GPU is asleep. Ignore such readings, or the average is wrong.
- Battery: `TB0T`, `TB1T`, `TB2T`. It rose from 31.9 to 33.3°C during the load.

## Not tested yet

Raising `F0Mn`, taking and returning the fans, whether Apple's wish stays visible while we hold them, battery temperature with and without a boost, fan power, and the highest speed Cesar can't hear.
