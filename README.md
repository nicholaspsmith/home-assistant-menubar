# Homestead

<p align="center"><img src="docs/mascot.png" width="160" alt="Gertie, Homestead's menu-bar character, on its app icon"></p>

<p align="center">Part of <strong><a href="https://menumon.nicksmith.software">Menumon</a></strong>.</p>

<p align="center"><img src="docs/animation.png" alt="Gertie opening her front door a crack"></p>

**Version 1.27.2** · [Changelog](https://github.com/nicholaspsmith/home-assistant-menubar/releases)

Home Assistant in the menu bar. The first row picks a dashboard; the rest of the
menu is that dashboard's devices: switches, sliders for brightness, warmth, fan
speed, blind position and target temperature, a colour picker for colour bulbs,
transport controls for media players, lock buttons and option lists. Using a control does not close the
menu.

<p align="center"><img src="docs/menubar-icon.png" width="440" alt="The menu-bar glyph: a cottage with dark windows, one window lit, both lit, a fan turning in one, and hollow when unreachable"></p>

## The menu-bar icon

The icon is a cottage:

- **Windows light** with the number of lights on in the selected dashboard.
- **A fan turns** in the right window while any fan is running.
- **The house is hollow** when Home Assistant cannot be reached (expected while
  a VPN blocks the route to it). It reconnects by itself: Homestead pings Home
  Assistant every 30 seconds and after every network change or wake, so a
  connection that died silently is noticed and replaced within seconds.
- **Weather** from a Home Assistant `weather` entity is drawn around the house:
  sun or moon behind the roof (`sun.sun` decides night), clouds over it, rain,
  snow, sleet or lightning beside the walls, fog and wind. The menu's first
  line under the dashboard gives the conditions and temperature.
- **The weather moves**, subtly and continuously: the sun gleams and slowly
  turns, the moon glows and a star twinkles, clouds drift or pass behind the
  roof, rain and snow fall beside the walls, fog banks slide, gusts blow out
  and fade, and a storm's bolt flickers now and then. Rain falls harder — more
  drops, falling faster — the more Home Assistant expects: the chance of rain
  this hour from the entity's hourly forecast (NWS), else the amount expected
  (Met.no's Forecast Home), else the conditions alone. The sky holds still
  under Reduce Motion, and the motion stops whenever Home Assistant is
  unreachable.

Now and then Gertie welcomes you: the front door swings open a crack and
shuts again (1.2 s), lamplight showing in the gap when a light is on. Only a
house that is answering does it. When several Menumon mascots are running they
take turns, a second apart: Archimedes (Claude Usage), Menu Pimp (Mac Daddy),
Carol (SoundChain), Iguanamous, Armonitor (Panes), Volta
(Battery Time), Apollo (Apollo Monitor), Lumen (KeyLight), Manny (MacRecorder),
then Gertie, counting only the ones that are running. Skipped when Reduce
Motion is on.

**Preferences… ▸ Menu Bar Icon ▸ Dot** replaces the cottage with a plain dot (green while Home Assistant answers); **House** restores it.

## Requirements

- macOS 13+
- Xcode Command Line Tools (Swift 5.9+)
- [StatusItemKit](https://github.com/nicholaspsmith/StatusItemKit) cloned
  beside this repo (`../StatusItemKit`; `Package.swift` uses it by path)
- A Home Assistant server reachable over HTTP(S)

## Install

```bash
./install.sh
```

This builds `Homestead.app`, symlinks it into `~/Applications`, asks whether to
turn on Start at Login, arms the release `pre-push` hook, then (re)launches the
app.

## First run

1. Choose **Connect to Home Assistant…** (the only way in while signed out;
   once signed in it is **Preferences… ▸ Connection…**). A server
   that announces itself over Bonjour (`_home-assistant._tcp`) is filled in;
   otherwise enter its address, e.g. `http://homeassistant.local:8123`.
2. **Sign In with Browser** opens Home Assistant's login page. Log in; the tab
   says "Signed in" and Homestead connects. The sign-in waits five minutes, even
   if you close the Connection window. **Reopen Login Page** shows the same page
   again; a tab from an earlier attempt is rejected without cancelling the
   current one.
3. Optional: **Dashboards…** (in the menu, and in Preferences) chooses which
   dashboards the picker offers and in what order: click a row to tick it, drag
   it from anywhere on the row to move it. They are alphabetical until you drag
   one; **Sort Alphabetically** goes back.

### Home network address (VPNs)

If the server address is a Tailscale one, a VPN such as Mullvad cuts Homestead
off while it is connected: it blocks apps from Tailscale's `100.x` addresses
but lets the local network through (with Mullvad's **Local network sharing**
on). So the Connection window has an optional **Home** field for the same
server's LAN address, e.g. `http://192.168.1.20:8123`. Homestead tries it first,
for four seconds, then falls back to the server address; **Preferences** says
which one it is connected through. It needs no new sign-in: both addresses are
the same Home Assistant, and it is saved when the window closes. Away from home
with the VPN on, neither answers, as before.

### Sign-in and tokens

Sign-in returns a 30-minute access token and a refresh token; Homestead uses
the refresh token to get a new access token on each reconnect. Both are stored
in the login Keychain. **Sign Out** (in **Preferences… ▸ Connection…**) deletes them and
revokes the refresh token on the server; you can also revoke it in Home
Assistant under your profile ▸ Security ▸ Refresh tokens. A long-lived token
stored by an older version keeps working until you sign in again.

The login page redirects to `http://127.0.0.1:47815/auth/callback`, a
loopback-only listener that is open only while a sign-in is waiting, so Home
Assistant's login page names the app "127.0.0.1".

**Use `https://` across untrusted networks.** With `http://` the WebSocket is
unencrypted and the access token is its first frame. That is fine on your LAN
or over a Tailscale/WireGuard tunnel; over the internet use `https://` (Nabu
Casa or a reverse proxy). Homestead uses the scheme you give it and never
upgrades or downgrades it.

## The menu

Homestead renders the selected dashboard's own configuration rather than a
layout of its own. Cards are walked structurally, not by type, so stacks,
grids, sections, conditionals and custom cards all work. Heading cards title
the rows that follow them.

- **Sections fold.** Every section of the dashboard (a section's title, a
  heading card, a card's title) is a row with its name and a chevron, folded
  every time the menu opens; click it to show its rows beneath it, and
  again to fold them away. A section's padlock and battery stay on its row
  either way. Cards with no section of their own sit under the view's name
  in grey. A view with a single section (a Thermostat dashboard) does not
  fold: its rows show straight away, with no heading unless a padlock or
  battery lives on it, in which case the heading stays, grey.
- **Views.** The dashboard's first view is the menu. Each later view is a row
  with its title and a chevron, folded the same way; its sections fold inside
  it, except that a view with a single section (Patio) shows that section's
  rows straight under the view's row rather than folding twice.
- **Horizontal stacks** of switches, locks, option lists and sensors share
  one line, as on the dashboard (e.g. a switch and the option list beside it).
- **Card visibility** is followed live: a card whose `visibility` (or whose
  `conditional` card's `conditions`) does not hold is hidden, and appears as
  soon as it does, without reopening the menu. `state` (`state`/`state_not`,
  one value or a list), `numeric_state` (`above`/`below`, a number or an
  entity) and `and`/`or`/`not` are checked; anything else (screen size, user)
  counts as met.

A card whose tap calls a service (`tap_action: perform-action`, or the older
`call-service`) becomes a **button**, not a row for the entity it names: fifteen
tiles on one `remote` entity, each sending a different command, are fifteen
buttons. Buttons from the same grid card keep its columns, so a D-pad stays a
D-pad. Arrows, transport, volume and power show as glyphs, anything else by
name. A card with `confirmation` asks inline: the first press shows
**Confirm?**, the second acts. A tap that only toggles the card's own entity is
that entity's normal row.

| Entity | Row shows | Controls |
|---|---|---|
| `light` | brightness % | switch, brightness slider, warmth slider in kelvin (tunable white), colour swatch opening the system picker (colour bulbs, once on and reporting a colour) |
| `switch`, `input_boolean`, `remote`, `group` | — | switch |
| `automation` | when it next runs, for one on a clock or the sun (`5:28 PM`, `Tomorrow 6:20 AM`); blank while it is off or when it waits on events | switch |
| `button`, `input_button`, `script`, `scene` | — | Press / Run / Activate; a script with input fields shows **Run…**, which closes the menu and opens a small form for them (text, password, choice, number, checkbox), then runs it with what you entered |
| `lock` | Locked/Unlocked/Locking/Unlocking/Jammed/Open | one button that does the opposite, **Lock** or **Unlock**, on the first press; off while the lock is moving. The only lock in a section with a heading is a **padlock on the heading** instead: click it to unlock (locked, green, closed) or lock (unlocked or open, red, open); red with a warning badge when jammed (a click locks again); orange and unclickable while moving, grey and unclickable when unavailable. A section with two or more locks keeps them as rows |
| `input_select`, `select` | — | the current option as a button: click it to expand the options under the row, click one to choose it |
| `fan` | speed % | switch, speed slider snapped to the fan's own step |
| `cover` | Open, Closed, or how far it is closed ("40% closed", "Closing · 40%") | open / stop / close, position slider where supported (shown even while closed): an empty bar is fully open, a full bar fully closed |
| `climate`, `water_heater` | reading · current action (Heating, Cooling, Idle) | mode picker from the entity's `hvac_modes` (in place of the switch); the target, or both ends of a heat/cool range, as buttons: click one, then ▲▼ step it |
| `media_player` | what's playing, or the source | power, volume slider or volume ▼ mute ▲, ⏮ ⏯ ⏭ — each only if the player supports it |
| `sensor`, `binary_sensor` | value worded as HA does (OK/Problem, 6 h ago, 14 d) | read-only; hidden unless **Preferences… ▸ Show Sensors** is on |
| any entity on a `gauge` card | a small arc filled between the card's `min` and `max` (0–100 by default), and the value | read-only; always shown. At the end of its section's heading when the section has one, else a row of its own. Coloured by the card's `severity` with Home Assistant's colours, blending smoothly from green through yellow to red; blue with no severity |

Anything else (to-do lists, cameras, weather cards) is skipped.

### Clicking in the menu

Clicking a control, a dashboard, a fold heading or **Retry Now** acts and
leaves the menu open, updated in place. Only items ending in "…" (they open a
window) and **Quit** close it. Rows you cannot click — the view's name over
cards that have no section, the status line ("Connecting…", "Can't reach Home Assistant — retrying"), the
dashboard heading while there is nothing to pick — are grey.

### Dashboard order

The picker lists dashboards **alphabetically** (ignoring case, numbers by
value: "Dashboard 2" before "Dashboard 10") until you arrange them. Drag rows
in **Dashboards…** and the picker follows that order at once. A dashboard
added in Home Assistant later goes after the arranged ones, alphabetically
among any others not yet arranged. **Sort Alphabetically** in Dashboards…
forgets the dragged order.

### Preferences…

The menu ends with **Dashboards…**, **Preferences…** (⌘,) and **Quit
Homestead** (⌘Q). The dashboard picker, status rows and device controls stay
at the top level; every setting is in the **Homestead Preferences** window
(StatusItemKit's shared `PreferencesPane`; Esc or ⌘W closes it), with the
version at the bottom in grey.

| Section | Setting | Does |
|---|---|---|
| General | **Start at Login** | Registers the app with `SMAppService` |
| Menu | **Show Sensors** | Shows `sensor` and `binary_sensor` rows |
| Menu | **Dashboards…** | Which dashboards the picker offers, and their order |
| Menu Bar Icon | **House** / **Dot** | The icon, as tiles drawn as they look in the bar |
| Menu Bar Icon | **Weather** | Weather entity for the house: Automatic (prefers `weather.forecast_home`), a specific entity, or None. Absent when HA has no weather entity |
| Home Assistant | **Server**, **Home network**, **Status**, **Connection…** | The server address, the home-network one if set, and which one the connection uses; Connection… changes them, signs in or out |

## Development

```bash
swift test                    # the HomesteadCore test suite
./scripts/build-app.sh        # build build/Homestead.app
./art/render-art.sh           # redraw docs/menubar-icon.png
./scripts/make-icon.sh        # redraw the app icon and docs/mascot.png
```

- `HomesteadCore` holds everything testable without a screen: the WebSocket
  protocol, auth, the dashboard parser, the state store, unit conversions and
  service calls.
- `Homestead` is the AppKit app, built on
  [StatusItemKit](https://github.com/nicholaspsmith/StatusItemKit).
- The menu-bar glyph is drawn in code (`CharacterIcon` in StatusItemKit, used
  by `HouseIcon.swift`) because it changes with live state.
  `art/render-art.sh` renders the README strip from that same code.
- The app icon (`Resources/bundle/AppIcon.icns`) and `docs/mascot.png` are
  the same house, drawn by the same `CharacterIcon` code, large on a dark
  macOS tile. `scripts/make-icon.sh` runs the Menumon site's renderer
  (`widgets.nicksmith.software/art/glyphs/app-icons.sh homestead`), which
  draws every Menumon app's icon this way.
- Logs use subsystem `com.nicholaspsmith.Homestead`. Dashboard titles and
  entity ids are logged `.private`; counts are public.

### The Keychain prompt, and the file token store

macOS pins a Keychain item to the code signature of the binaries that touched
it. With a self-signed certificate that is the binary's cdhash, which changes
on every build, so each rebuild asks for your login password before the app
can read its token ("Always Allow" covers only that build). A self-signed app
has no way around this.

If you rebuild often, store the token in a file instead:

```bash
defaults write com.nicholaspsmith.Homestead UseFileTokenStore -bool true
```

The token then lives at `~/Library/Application Support/Homestead/ha-token`
(mode `0600`) and is moved out of the Keychain on the next launch. **This is
weaker**: the file is readable by anything running as you and is backed up as
plaintext, so the setting is off by default and not in the UI. To return to the
Keychain, set it to `false` and sign in again in **Preferences… ▸ Connection…**.

### Implementation notes

- **The dashboard picker expands inside the menu.** An `NSPopUpButton` cannot be
  clicked while a menu is tracking, and a submenu would dismiss the menu on
  selection. View-based rows do neither.
- **Option lists expand inside the menu too**, for the same reason: an
  `input_select` or `select` row's options are view-based rows under it. So
  do sections and later dashboard views.
- **Gauges reuse the menu-bar icon's arc** (`MeterIcon.arc` in
  StatusItemKit, the Icon ▸ Arc style). Severity colours are Home
  Assistant's default theme's `--success-color` `#43a047`, `--warning-color`
  `#ffa600` and `--error-color` `#db4437` (`--info-color` `#039be5` without
  one), the colours its gauge card uses; values between thresholds blend
  linearly in sRGB.
- **A heading carries its section's padlock and battery**, padlock first, so
  a section that is one door reads as one line: its name, whether it is
  locked, how much battery is left. Both sit in fixed-width columns against
  the trailing edge (the value right-aligned in a slot that fits "100%" in
  monospaced digits, the padlock drawn on the arc's 18 pt canvas), and a
  heading missing one keeps its slot empty, so every heading's padlocks and
  arcs line up. Lock colours are exactly Home
  Assistant's `--state-lock-*-color` defaults: `--green-color` `#4caf50`
  locked; `--red-color` `#f44336` unlocked, open and jammed;
  `--orange-color` `#ff9800` locking, unlocking and opening; and
  `--state-unavailable-color` (`--disabled-text-color` `#bdbdbd`) when
  unavailable.
- **Visibility conditions can read entities no row shows**, so those are
  added to the dashboard's state subscription.
- **A script's form is a window.** A tracking menu keeps key events to
  itself, so nothing in it can be typed into. Which scripts take input comes
  from `get_services`, read on connect, on a dashboard switch and when a
  script is re-registered; its fields keep the order the script declares,
  which is read from the reply's text because a parsed JSON object loses it.
  What is typed is never logged and is cleared when the window closes.
- **An automation's next run is worked out in Homestead.** Home Assistant
  keeps no "next run" for an automation, so its triggers are read with
  `automation/config` (on each dashboard load and after `automation_reloaded`)
  and the soonest one is computed: sun triggers from the house's location in
  `get_config`, snapped to `sun.sun`'s own `next_rising`/`next_setting`
  when they agree (they differ by seconds, enough to tip a time over the
  minute); clock and time-pattern triggers in the house's time zone. A time
  held in a helper (`at: input_datetime.…`) is not read. Conditions are not
  checked, so the time is when it triggers, not a promise that it acts.
- **Sliders show only while a device is on**, except a cover's: setting a
  closed shade to half-way is how you open it half-way.
- **A cover's slider fills as the shade closes.** Home Assistant's
  `current_position` counts the other way (100 is fully open), which made a
  full bar an uncovered window. The slider and the row's percentage are
  `100 - current_position`; the call still sends Home Assistant's number.
- **Thermostat targets are stepped with buttons.** Presses collect briefly and
  go as one service call, and the row shows the sent value until the
  thermostat confirms it. Keyboard arrows cannot be used: a tracking menu keeps
  key events to itself.
- **Drags are paced.** A dragged slider or colour wheel sends at most about
  three service calls a second per device, always the newest value, and always
  the final one. Home Assistant replies before a Wi-Fi bulb has acted, so
  waiting for its reply alone let a drag flood a bulb until it stopped
  answering.
- **A cover's slider sends once, when it is let go.** The row shows the
  position while dragging, but a motorised shade fed a stream of
  `set_cover_position` calls can jitter on its own until it is stopped. The
  slider's `mouseDown` returns only at mouse-up, menu or not, so that is
  where the call is made.
- **The token file is created `0600` in one step**, not written and then
  chmod-ed, so it is never briefly readable by other accounts.

The original design and plan are in `docs/superpowers/specs/` and
`docs/superpowers/plans/`; the shipped app has outgrown them.

## Releasing

Every push to `main` is a release. Before pushing, add a dated
`## [X.Y.Z] - YYYY-MM-DD` section to the top of [`CHANGELOG.md`](CHANGELOG.md)
(minor for features, patch for fixes; turn a waiting `## [Unreleased]` into
it). When it reaches `main`, GitHub tags `vX.Y.Z` and publishes the section as
a release titled `vX.Y.Z`. Without a new version:

- the `pre-push` hook refuses the push;
- a pull request **cannot merge** — `release / check` is required on `main`;
- a push that reaches `main` anyway fails the release workflow.

The one exception is `[no release]` in the tip commit's message, for changes
nothing a user runs (setup, CI, developer docs): it passes every check with no
version bump and no tag. Never tag or create a release by hand, and never
`gh pr merge --admin` past a failing check — fix the PR. After merging,
`git pull` for the tag and rebuild. `install.sh` re-arms the hook on a fresh
clone. See [StatusItemKit — Releases](https://github.com/nicholaspsmith/StatusItemKit#releases-every-push-is-one)
for the full rule.

## License

Copyright (c) 2026 Nicholas Smith. Licensed under the
[Mozilla Public License 2.0](LICENSE). You may use, modify, sell and
redistribute this software, including inside proprietary products, provided
the copyright notice and license stay on these files and any modified
versions of them are made available under the same license.

