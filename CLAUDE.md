# Fantastic

Menu bar fan control. `Sources/FanCore` decides (pure, tested), `Sources/FanHardware` and `CSMC` read and write the SMC, `Sources/FantasticHelper` is the root daemon that alone moves the fans, `Sources/Fantastic` is the app.

- Gate: `swift test`, then `./build.sh`. There is no formatter.
- Try it: `./build.sh install`, then open `/Applications/Fantastic.app`. Run from `build/`, macOS 27 doesn't place its menu bar icon.
- Raise `Link.version` whenever the helper's behaviour or messages change.
- Read `docs/research.md` before changing a curve or a safety limit, and before making any claim in the app or README. Never claim "never less than Apple".
- Not published yet: no GitHub repo, release script or app icon.
- `tools/probe/fanwrite` and `fantest.sh` move the fans. Quit Fantastic and Macs Fan Control first.
