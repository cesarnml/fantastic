# Fantastic

Menu bar fan control. `Sources/FanCore` decides (pure, tested), `Sources/FanHardware` and `CSMC` read and write the SMC, `Sources/FantasticHelper` is the root daemon that alone moves the fans, `Sources/Fantastic` is the app.

- Gate: `swift test`, then `./build.sh`. There is no formatter.
- Try it: `./build.sh install`, then open `/Applications/Fantastic.app`. Run from `build/`, macOS 27 doesn't place its menu bar icon.
- Raise `Link.version` whenever the helper's behaviour or messages change.
- Read `docs/research.md` before changing a curve or a safety limit, and before making any claim in the app or README. Never claim "never less than Apple".
- The app icon is `assets/icon/Fantastic.svg`; run `assets/icon/make-icon.sh` after changing it. The menu bar and panel tails are drawn in `Sources/Fantastic/Tails.swift`.
- The site is `site/`, for getfantastic.vercel.app: edit `site/build.py` and run it, never the HTML. The DMG window's art comes from `assets/dmg/make-background.sh`.
- Release: raise both versions in `Info.plist`, commit, push, then `./release.sh "What changed"`. `./release.sh --dry` makes a notarized DMG and publishes nothing.
- Not published yet: no GitHub repo, Homebrew tap or live site. The other five sites have the Fantastic link ready on a local `crew/fantastic` branch each; merge those only once the site is live.
- `tools/probe/fanwrite` and `fantest.sh` move the fans. Quit Fantastic and Macs Fan Control first.
