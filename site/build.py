#!/usr/bin/env python3
"""Writes index.html and docs/index.html, which share a head, the tails and a footer. Run it after changing this file."""
import math, pathlib
HERE = pathlib.Path(__file__).parent
URL = "https://getfantastic.vercel.app"
GH = "https://github.com/cesarnml/fantastic"
DMG = f"{GH}/releases/latest/download/Fantastic.dmg"
DESC = "A free Mac menu bar app that starts your fans before macOS does. Three modes, and a shortcut for each."

FLAME = "M-7,-13 C-34,-20 -42,-44 -30,-66 C-28,-58 -24,-54 -19,-53 C-22,-74 -10,-90 8,-102 C6,-86 14,-78 22,-68 C26,-72 27,-76 27,-82 C44,-58 40,-22 7,-13Z"
HEART = "M0,-25 C11,-28 15,-38 10,-47 C8,-51 3,-55 2,-63 C-7,-56 -13,-47 -12,-38 C-11,-31 -7,-26 0,-25Z"
WAG = "M-6,-13 C-26,-24 -38,-40 -31,-62 C-27,-80 -10,-84 -14,-104 C18,-98 40,-76 34,-50 C31,-32 20,-20 6,-13Z"
BOLT = "M56,-5 L29,33 L44,33 L37,61 L66,23 L50,23Z"
COOL = "M-13,-1 C-29,-15 -43,-9 -59,-11 C-77,-13 -86,-25 -86,-42 C-115,-18 -115,29 -90,50 C-56,72 -14,52 -7,11Z"

def flake(x=-58, y=21, r=27):
    d = ""
    for k in range(6):
        a = k * math.pi / 3 + math.pi / 2
        c, s = math.cos(a), math.sin(a)
        d += f"M{x},{y}L{x+r*c:.1f},{y+r*s:.1f}"
        for t in (-.9, .9):
            d += f"M{x+r*.52*c:.1f},{y+r*.52*s:.1f}l{r*.42*math.cos(a+t):.1f},{r*.42*math.sin(a+t):.1f}"
    return d

TAILS = f'''<!-- The app's own tails, from Sources/Fantastic/Tails.swift. -->
<svg width="0" height="0" style="position:absolute" aria-hidden="true">
  <mask id="m-cool" maskUnits="userSpaceOnUse" x="-120" y="-50" width="120" height="120"><rect x="-120" y="-50" width="120" height="120" fill="#fff"/><path d="{flake()}" stroke="#000" stroke-width="5.2" stroke-linecap="round"/></mask>
  <symbol id="cool" viewBox="-114 -46 108 108"><path d="{COOL}" fill="currentColor" mask="url(#m-cool)"/></symbol>
  <symbol id="max" viewBox="-6 -26 112 108"><path fill="currentColor" fill-rule="evenodd" d="{BOLT}" opacity="0"/><mask id="m-max" maskUnits="userSpaceOnUse" x="-10" y="-40" width="130" height="130"><rect x="-10" y="-40" width="130" height="130" fill="#fff"/><path d="{BOLT}"/></mask><g mask="url(#m-max)"><path transform="rotate(120)" d="{WAG}" fill="currentColor"/></g></symbol>
  <symbol id="burn" viewBox="-50 -106 100 96"><path fill="currentColor" fill-rule="evenodd" d="{FLAME} {HEART}"/></symbol>
</svg>'''

def head(title, desc, path, up=""):
    return f'''<!doctype html>
<html lang="en" data-on="cool">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title}</title>
<meta name="description" content="{desc}">
<link rel="canonical" href="{URL}{path}">
<link rel="icon" href="/favicon.png" type="image/png">
<link rel="apple-touch-icon" href="/icon.png">
<meta name="theme-color" content="#7fd6e8">
<meta property="og:type" content="website">
<meta property="og:site_name" content="Fantastic">
<meta property="og:url" content="{URL}{path}">
<meta property="og:title" content="{title}">
<meta property="og:description" content="{desc}">
<meta property="og:image" content="{URL}/og.jpg">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta property="og:image:alt" content="A desk fan with a flame, a snowflake and a lightning bolt on its blades, blowing the words: Keep your lap and your Mac stupidly cool.">
<meta name="twitter:card" content="summary_large_image">
<link rel="preload" href="/recursive.woff2" as="font" type="font/woff2" crossorigin>
<link rel="stylesheet" href="/site.css">
<script defer src="/site.js"></script>
<!-- Vercel Web Analytics: cookieless page counts. -->
<script defer src="/_vercel/insights/script.js"></script>
</head>
<body>
{TAILS}
'''

BLADES = f'''<g class="burn"><path d="{FLAME}"/><path class="heart" d="{HEART}"/></g><g class="max"><path transform="rotate(120)" d="{WAG}"/><path class="cut" d="{BOLT}"/></g><g class="cool"><path d="{COOL}"/><path class="flake" d="{flake()}"/></g>'''

def key(mode, name):
    return f'<button type="button" data-pick="{mode}" aria-pressed="{"true" if mode == "cool" else "false"}"><svg aria-hidden="true"><use href="#{mode}"/></svg><span>{name}</span></button>'

MODES = [("cool", "Mr. Fantastic", "F"), ("max", "Shake It to the MAX", "M"), ("burn", "Let It Burn", "B")]
KEYS = "\n        ".join(key(m, n) for m, n, _ in MODES)
SHORT = "\n      ".join(f'<li><span><kbd>⌃</kbd><kbd>⌥</kbd><kbd>⌘</kbd><kbd>{k}</kbd></span><svg aria-hidden="true"><use href="#{m}"/></svg>{n}</li>' for m, n, k in MODES)

# Chart: chip temperature 40 to 95 across, fan speed 0 to 4,600 RPM up.
X = lambda t: 70 + (t - 40) * 14.2
Y = lambda r: 380 - r * .072
line = lambda pts: "M" + " L".join(f"{X(t):.0f},{Y(r):.0f}" for t, r in pts)
FULL = 4520  # the average of the two fans' top speeds
CHART = f'''<svg class="chart" viewBox="0 0 880 440" role="img" aria-label="Fan speed against chip temperature. macOS keeps the fans off until 87 degrees, then runs them at about 1,600 RPM. Mr. Fantastic starts at 45 degrees with 1,700 RPM and reaches full speed at 70 degrees. Shake It to the MAX runs at full speed at every temperature.">
      <g class="grid">{"".join(f'<path d="M70 {Y(r):.0f}H851"/><text x="58" y="{Y(r)+6:.0f}" text-anchor="end">{r:,}</text>' for r in (0,1000,2000,3000,4000))}
      {"".join(f'<text x="{X(t):.0f}" y="412" text-anchor="middle">{t}°</text>' for t in (40,50,60,70,80,90))}</g>
      <path class="l max" d="{line([(40,FULL),(95,FULL)])}"/>
      <path class="l cool" d="{line([(40,0),(45,0),(45,1700),(52,2200),(60,3200),(70,FULL-60),(95,FULL-60)])}"/>
      <path class="l burn" d="{line([(40,0),(87,0),(87,1583),(95,1583)])}"/>
      <text class="n max" x="{X(41):.0f}" y="{Y(FULL)+30:.0f}">Shake It to the MAX</text>
      <text class="n cool" x="{X(62.5):.0f}" y="{Y(3050):.0f}">Mr. Fantastic</text>
      <text class="n burn" x="{X(86):.0f}" y="{Y(1500):.0f}" text-anchor="end">Let It Burn</text>
    </svg>'''

CREW = [("https://ninjaclipy.vercel.app", "ninjaclipy.svg", "NinjaClipy", "Copy a few screenshots, paste them all at once"),
        ("https://vpnswitch.vercel.app", "vpnswitch.webp", "VPNSwitch", "One switch for NordVPN and Tailscale"),
        ("https://speakit-mod.vercel.app", "speakit.svg", "SpeakIt", "Claude Code reads its replies aloud"),
        ("https://atlasbar.vercel.app", "atlas-bar.svg", "AtlasBar", "Let AtlasBar shoulder your Claude context"),
        ("https://codogotchi.app", "codogotchi.webp", "Codogotchi", "A menu bar pet for your coding agents")]
KIN = "\n    ".join(f'<li><a href="{u}"><img src="/apps/{i}" width="64" height="64" loading="lazy" alt=""><span><b>{n}</b>{d}</span></a></li>' for u, i, n, d in CREW)

def nav(docs=False):
    links = f'<a href="/docs" aria-current="page">Docs</a>' if docs else '<a href="#why">Why</a><a href="/docs">Docs</a>'
    return f'<nav><a class="brand" href="/"><img src="/icon.png" width="44" height="44" alt="">Fantastic</a><div>{links}<a href="{GH}">GitHub</a></div></nav>'

INDEX = head("Fantastic: keep your lap and your Mac stupidly cool", DESC, "/") + f'''
<header class="hero" id="demo"><div class="wrap">
  {nav()}
  <div class="stage">
    <div class="fan">
      <svg class="head" viewBox="-130 -130 260 260" aria-hidden="true"><circle class="cage" r="124"/><circle class="ring" r="114"/><g class="blades">{BLADES}</g><circle class="hub" r="9"/><g class="wires">{"".join(f'<path transform="rotate({a})" d="M0 -13V-114"/>' for a in range(0,360,30))}</g></svg>
      <div class="neck" aria-hidden="true"></div>
      <div class="base" role="group" aria-label="Try the modes. This is a demo and doesn’t touch your fans.">
        {KEYS}
      </div>
    </div>
    <div class="pitch">
      <h1><span class="sr">Keep your lap and your Mac stupidly cool</span><span class="wind" aria-hidden="true">Keep your lap and your Mac stupidly cool</span></h1>
      <p class="says" role="status">Mr. Fantastic starts early and gives full power at 70°.</p>
      <p class="get"><a class="btn" href="{DMG}">Download for Mac</a><span>Free and open source, for Macs with <br>Apple silicon and fans.</span></p>
    </div>
  </div>
</div></header>

<main>
<section class="why" id="why"><div class="wrap">
  <div class="top">
    <h2>macOS left my fans off until 87°</h2>
    <p>I kept the CPU and graphics busy on my 16-inch MacBook Pro. When the fans finally started, macOS ran them at about 1,600 RPM and left them there. Mr. Fantastic starts at 45°, at a speed I can’t hear, and goes all in at 70°.</p>
  </div>
  <figure>
    {CHART}
    <figcaption>Fan speed in RPM, by chip temperature. Let It Burn is what macOS did in one test on an M1 Pro. The other two lines are the speeds those modes ask for. <a href="{GH}/blob/main/docs/research.md">See everything I measured</a></figcaption>
  </figure>
</div></section>

<section class="keys" id="keys"><div class="wrap">
  <div>
    <h2>Switch modes from any app</h2>
    <p>Another fan app wanted money before I could save my own settings. So I made three modes, and each one has a free shortcut. You can change the keys in Settings.</p>
    <p>Do shortcuts slip your mind? In Raycast, type the name of the mode instead. <a href="/docs#raycast">Add the Raycast commands</a></p>
  </div>
  <div>
    <ul>
      {SHORT}
    </ul>
    <div class="ray" role="img" aria-label="Raycast, with “shake” typed in and Shake It to the MAX found"><p>shake<i></i></p><p class="hit"><svg aria-hidden="true"><use href="#max"/></svg><b>Shake It to the MAX</b><span>Fantastic</span></p></div>
  </div>
</div></section>

<section class="more"><div class="wrap">
  <div><p class="bar" aria-hidden="true"><svg><use href="#cool"/></svg><span>52°C<br>2200</span></p><h3>Your menu bar shows the mode</h3><p>The tail is your mode. Next to it are your chip’s temperature and your fan speed.</p></div>
  <div><p class="bar" aria-hidden="true"><svg><use href="#burn"/></svg><span><em>74°C</em><br>1600</span></p><h3>Hot numbers turn yellow, orange, then red</h3><p>Can’t stand color in your menu bar? Tick No colors in Settings, and everything stays monochrome.</p></div>
  <div><p class="bar" aria-hidden="true"><svg><use href="#max"/></svg><span>48°C<br>4500</span></p><h3>Quit, and macOS gets the fans back</h3><p>The same happens when your Mac goes to sleep.</p></div>
</div></section>

<section class="install" id="install"><div class="wrap">
  <div>
    <h2>Install Fantastic</h2>
    <ol>
      <li><a href="{DMG}">Download Fantastic</a>, open it, and drag Fantastic to Applications.</li>
      <li>Open Fantastic and click Open Login Items.</li>
      <li>Turn on Fantastic. macOS asks for your password once, because only an administrator can move the fans.</li>
    </ol>
    <p>Do you use Homebrew?</p>
    <div class="cmd"><code>brew tap cesarnml/fantastic
brew trust cesarnml/fantastic
brew install --cask fantastic</code><button type="button" class="copy">Copy</button></div>
    <h3>What you need</h3>
    <p>A Mac with Apple silicon, fans, and macOS 14 or later. The MacBook Air has no fans, so there’s nothing to run. I’ve tested Fantastic on a 16-inch MacBook Pro with M1 Pro. <a href="{GH}/issues">Tell me how it goes on yours</a>.</p>
  </div>
</div></section>

<section class="kin" id="apps"><div class="wrap">
  <h2>I made these apps because I needed them. Maybe you do too.</h2>
  <ul>
    {KIN}
  </ul>
  <p>All of them are free, open source and MIT licensed. Made by <a href="https://codewithcesar.blog">Cesar</a>.</p>
</div></section>
</main>

<footer><div class="wrap">
  <p>Free and <a href="{GH}">open source</a>. <a href="/docs">Docs</a>. Notarized by Apple, for macOS 14 or later.</p>
  <p>Fantastic isn’t made or endorsed by Apple.</p>
</div></footer>
</body>
</html>
'''

TOC = [("start", "Get started"), ("modes", "The three modes"), ("menubar", "What the menu bar shows"), ("shortcuts", "Keyboard shortcuts"), ("raycast", "Raycast"), ("links", "Links for scripts"), ("colors", "Colors"), ("fans", "How Fantastic runs the fans"), ("lid", "When you close the lid"), ("updates", "Updates"), ("privacy", "Permissions and privacy"), ("help", "If something’s off"), ("remove", "Remove Fantastic")]
DOCS = head("How to use Fantastic", "Install Fantastic, pick a mode, and switch with shortcuts or Raycast.", "/docs") + f'''
<header class="hero small"><div class="wrap">
  {nav(True)}
  <div class="dhead"><h1>How to use Fantastic</h1><p>Turn on fan control, then pick a mode. That’s most of it. Here’s the rest.</p></div>
</div></header>
<main class="docs"><div class="wrap">
<nav class="toc" aria-label="On this page">{"".join(f'<a href="#{i}">{t}</a>' for i, t in TOC)}</nav>
<article>
<section id="start"><h2>Get started</h2>
<p>You need a Mac with Apple silicon, fans, and macOS 14 or later. The MacBook Air has no fans.</p>
<ol>
<li><a href="{DMG}">Download Fantastic</a>, open it, and drag Fantastic to Applications.</li>
<li>Open Fantastic. A tail appears in your menu bar, and its panel opens.</li>
<li>Click Open Login Items and turn on Fantastic. macOS asks for your password once.</li>
</ol>
<p>With Homebrew, these three commands do the first step:</p>
<pre><code>brew tap cesarnml/fantastic
brew trust cesarnml/fantastic
brew install --cask fantastic</code></pre>
<p>To have Fantastic there every time you log in, open Settings and tick Open at login.</p></section>
<section id="modes"><h2>The three modes</h2>
<table class="tails"><tbody>
<tr><td><svg aria-hidden="true"><use href="#cool"/></svg></td><td><b>Mr. Fantastic</b> Starts the fans when the chip reaches 45°, speeds up as it gets warmer, and gives full power at 70°. This is the mode you start with.</td></tr>
<tr><td><svg aria-hidden="true"><use href="#max"/></svg></td><td><b>Shake It to the MAX</b> Full blast, 24/7. Loud.</td></tr>
<tr><td><svg aria-hidden="true"><use href="#burn"/></svg></td><td><b>Let It Burn</b> Apple’s way: quiet first, cool later. macOS runs the fans, and Fantastic only shows you the numbers.</td></tr>
</tbody></table>
<h3>Mr. Fantastic in numbers</h3>
<table><tbody><tr><td>45°</td><td>1,700 RPM</td></tr><tr><td>52°</td><td>2,200 RPM</td></tr><tr><td>60°</td><td>3,200 RPM</td></tr><tr><td>70° and up</td><td>Full speed</td></tr></tbody></table>
<p>In between, the speed climbs evenly.</p></section>
<section id="menubar"><h2>What the menu bar shows</h2>
<p>The tail is your mode. The top number is the chip’s temperature: the CPU’s or the graphics’ average, whichever is hotter. The bottom number is your fan speed in RPM, or “off”.</p></section>
<section id="shortcuts"><h2>Keyboard shortcuts</h2>
<table><tbody>{"".join(f"<tr><td><kbd>⌃</kbd><kbd>⌥</kbd><kbd>⌘</kbd><kbd>{k}</kbd></td><td>{n}</td></tr>" for _, n, k in MODES)}</tbody></table>
<p>The shortcuts work in every app. A message near the bottom of your screen tells you which mode is on.</p>
<p>To change one, open Settings, click it, and press the new keys. To turn them all off, untick Switch modes from any app.</p></section>
<section id="raycast"><h2>Raycast</h2>
<p>There are three commands, named like the modes.</p>
<ol>
<li><a href="{GH}/archive/refs/heads/main.zip">Download the Fantastic code</a> and unzip it. The commands are in its <code>raycast</code> folder.</li>
<li>Move the <code>raycast</code> folder somewhere it can stay, such as Documents.</li>
<li>In Raycast’s settings, open Extensions, click +, and pick Add Script Directory.</li>
<li>Choose the <code>raycast</code> folder.</li>
</ol>
<p>Now type “Mr. Fantastic” in Raycast.</p></section>
<section id="links"><h2>Links for scripts</h2>
<p>Each mode has a link, so anything that can open one can switch modes. If Fantastic isn’t open, the link opens it.</p>
<pre><code>open -g fantastic://fantastic
open -g fantastic://max
open -g fantastic://burn</code></pre></section>
<section id="colors"><h2>Colors</h2>
<p>The temperature and the fan speed turn green, yellow, orange, then red as they climb. In Settings you choose where each color starts.</p>
<p>If you want no color at all, tick No colors.</p></section>
<section id="fans"><h2>How Fantastic runs the fans</h2>
<ul>
<li>When the chip cools down, Fantastic waits a little, then hands the fans back to macOS.</li>
<li>Every mode that runs the fans gives full speed by 95° at the latest.</li>
<li>When you quit Fantastic or your Mac goes to sleep, macOS gets the fans back.</li>
<li>If another app starts running the fans, Fantastic lets go and tells you.</li>
</ul>
<p>The measurements behind the modes are in <a href="{GH}/blob/main/docs/research.md">my notes</a>.</p></section>
<section id="lid"><h2>When you close the lid</h2>
<p>An app like Amphetamine can keep your Mac awake with the lid closed, and the screen can stay on too, which makes heat. Fantastic turns the screen off a few seconds after you close the lid. Your Mac stays awake.</p>
<p>With another screen connected, Fantastic leaves your screens alone. If you want the screen to stay on, untick Turn the screen off when the lid closes in Settings.</p></section>
<section id="updates"><h2>Updates</h2>
<p>Fantastic looks for a new version once a day. When there is one, its panel shows an Install button. You can look any time with Check now in Settings, and turn the daily check off there too.</p></section>
<section id="privacy"><h2>Permissions and privacy</h2>
<p>Only an administrator can move a Mac’s fans, so Fantastic has a small helper that macOS runs with those rights. The helper takes orders only from Fantastic.</p>
<p>Fantastic goes online by itself only to look for updates. It has no account. <a href="{GH}">The code is open</a> if you’d like to check.</p></section>
<section id="help"><h2>If something’s off</h2>
<h3>The fans don’t start</h3><p>In Mr. Fantastic, they start at 45°. If the chip is warmer than that, open Fantastic’s panel. It tells you what’s missing.</p>
<h3>“Another app is running the fans”</h3><p>Quit the other fan app, such as Macs Fan Control. Fantastic takes over by itself.</p>
<h3>“Fantastic’s fan helper isn’t answering”</h3><p>Click Restart the fan helper. If macOS asks, turn on Fantastic in Login Items again.</p>
<h3>A shortcut does nothing</h3><p>Another app may be using the same keys. Pick different ones in Settings.</p>
<h3>The tail isn’t in the menu bar</h3><p>Open Fantastic from your Applications folder. If you use an app that hides menu bar icons, such as Hidden Bar, look for the tail there.</p>
<h3>Something else</h3><p><a href="{GH}/issues">Tell me about it.</a></p></section>
<section id="remove"><h2>Remove Fantastic</h2>
<p>Quit Fantastic from its panel, turn it off in System Settings under Login Items, then drag it to the Trash.</p></section>
</article>
</div></main>
<footer><div class="wrap">
  <p>Free and <a href="{GH}">open source</a>. Notarized by Apple. Made by <a href="https://codewithcesar.blog">Cesar</a>, who also made <a href="/#apps">these free apps</a>.</p>
  <p>Fantastic isn’t made or endorsed by Apple.</p>
</div></footer>
</body>
</html>
'''
(HERE / "index.html").write_text(INDEX)
(HERE / "docs" / "index.html").write_text(DOCS)
