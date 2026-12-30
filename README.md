<p align="center"><a href="https://getfantastic.vercel.app"><img src="https://getfantastic.vercel.app/og.jpg" width="720" alt="A desk fan with a flame, a snowflake and a lightning bolt on its blades, blowing the words: Keep your lap and your Mac stupidly cool."></a></p>

<p align="center">
  <a href="https://github.com/cesarnml/fantastic/releases/latest/download/Fantastic.dmg"><b>Download for Mac</b></a>
  &nbsp;·&nbsp; <a href="https://getfantastic.vercel.app">Website</a>
  &nbsp;·&nbsp; <a href="https://getfantastic.vercel.app/docs">Docs</a>
  &nbsp;·&nbsp; Free, macOS 14 or later
</p>

I kept the CPU and graphics busy on my 16-inch MacBook Pro, and macOS left the fans off until the chip reached 87°C. Fantastic starts them earlier. It lives in your menu bar and has three modes:

- **Mr. Fantastic** starts the fans at 45°C and gives full power at 70°C.
- **Shake It to the MAX** is full blast, 24/7. Loud.
- **Let It Burn** is Apple's way. macOS runs the fans.

## Install

[Download Fantastic](https://github.com/cesarnml/fantastic/releases/latest/download/Fantastic.dmg), open it, and drag Fantastic to Applications. Or with Homebrew:

```bash
brew tap cesarnml/fantastic
brew trust cesarnml/fantastic
brew install --cask fantastic
```

Then open Fantastic, click **Open Login Items** and turn on Fantastic. macOS asks for your password once, because only an administrator can move the fans.

You need a Mac with Apple silicon, fans, and macOS 14 or later. I've tested Fantastic on a 16-inch MacBook Pro with M1 Pro. [Tell me how it goes on yours](https://github.com/cesarnml/fantastic/issues).

## Close the lid, and the screen goes off

An app like Amphetamine can keep your Mac awake with the lid closed, and the screen can stay on too. Mine did, and the battery went from 29°C to 38°C in 28 minutes. Fantastic turns the screen off, and your Mac stays awake. With another screen connected, Fantastic leaves your screens alone. You can turn this off in Settings.

## Switch modes from any app

- `⌃⌥⌘F`: Mr. Fantastic
- `⌃⌥⌘M`: Shake It to the MAX
- `⌃⌥⌘B`: Let It Burn

You can change them in Settings. In [Raycast](https://getfantastic.vercel.app/docs#raycast), type the name of the mode instead.

## How it works

`Sources/FanCore` decides the fan speed and has the tests. A small helper, which macOS runs as an administrator, is the only part that moves the fans, and it takes orders only from Fantastic. It hands the fans back to macOS when you quit Fantastic or your Mac sleeps.

[What I measured, and what the modes are based on](docs/research.md)

## Build it

```bash
swift test
```

```bash
./build.sh install
```

The helper only trusts an app signed by my Apple developer team. To run your own build, put your team's ID in `Sources/FanCore/Link.swift`.

MIT license. Made by [Cesar](https://codewithcesar.blog).
