# Changelog

Every push to `main` is a release. Before pushing, add a `## [X.Y.Z] - YYYY-MM-DD`
section at the top with `- ` entries (minor for features, patch for fixes); if an
`## [Unreleased]` section is waiting, turn it into that section. GitHub tags it
and publishes the section as the release notes; a push or pull request
without one is refused (`[no release]` in the tip commit is the only exception).
Versions follow [Semantic Versioning](https://semver.org/). The full rule:
[StatusItemKit — Releases](https://github.com/nicholaspsmith/StatusItemKit#releases-every-push-is-one).

## [1.27.2] - 2026-12-28

- Dragging a slider no longer overwhelms a Wi-Fi bulb. Homestead sent changes
  as fast as Home Assistant accepted them, and a long drag could leave a lamp
  not answering for a while. Brightness, warmth, colour, fan speed and volume
  now go out about three times a second while you drag, and the position you
  stop at is always sent.
- Switching a device off, or pressing a shade's buttons, right after a drag is
  no longer undone by the drag's last change.

## [1.27.1] - 2026-12-09

- Updated StatusItemKit to 0.40.1
- Nothing noticeable to the user.

## [1.27.0] - 2026-12-03

- Stays connected with Mullvad on at home. The Connection window takes an
  optional home-network address for the same server (its LAN address), which
  Homestead tries first, for four seconds, before the server address. Mullvad
  blocks Tailscale addresses while it is connected but lets the local network
  through, so a Tailscale server address alone dropped every time it connected.
- Preferences shows the home-network address and whether the connection went
  through it or through the server address.

## [1.26.0] - 2026-11-18

- A blind or shade's slider now runs the way the shade does: slide it all the
  way and the shade closes all the way, slide it back to an empty bar and the
  shade is fully open. It was the other way round, following Home Assistant's
  position, where 100% is open.
- The shade's row counts the same way: "Open", "Closed", or how far it is
  closed ("40% closed", "Closing · 40%"), in place of "Open · 60%".

## [1.25.1] - 2026-11-10

- The weather's conditions and temperature ("Partly cloudy · 60°F") are now a
  line in the menu, under the dashboard's name. They were the icon's tooltip,
  which could stay on screen after the pointer had moved away.

## [1.25.0] - 2026-11-10

- Updated StatusItemKit to 0.40.0
- `IconTilePicker` can space its tiles evenly: given a `columnWidth` (`IconTilePicker.columnWidth(for:)` spreads them across the form) each tile sits in a column of that width whatever its name, and a long name shrinks slightly to fit instead of being cut off.

## [1.24.0] - 2026-11-10

- Updated StatusItemKit to 0.39.0
- New `MeterColor.healthAdaptive` (and `healthOnDark`): the usage ramp for a menu's bars and text. It is bright on a dark menu and deep on a light one, so it reads on both.
- The owl's pupils stand out from his eyes at every usage. The green-to-red ramp is now a brighter green (`#00860B`) deepening through orange to a strong red (`#A50000`), in place of a light orange-red that washed out against a tired, pink eye.

## [1.23.1] - 2026-11-04

- A dashboard with a single section (Thermostat) no longer folds it: its rows
  show as soon as the menu opens, with no heading. If that section's heading
  carries a padlock or a battery, the heading stays, grey and unfoldable.

## [1.23.0] - 2026-11-04

- Every section of a dashboard now folds, the way a later view already did:
  Kitchen, Living Room and Hall each open with a click and start folded every
  time the menu opens, so a long dashboard is a short list of names until you
  pick one. A section's padlock and battery stay on its row whether it is
  open or folded.
- A later view with a single section (Patio) shows its rows straight under the
  view's row, instead of a second fold with the same name.

## [1.22.3] - 2026-11-03

- Updated StatusItemKit to 0.38.4
- A folding menu section with read-only rows (Battery Stats) no longer widens the menu when it opens. The menu starts just wide enough for the section's longest line, so its width stays the same whether the section is open or folded.

## [1.22.2] - 2026-11-03

- Updated StatusItemKit to 0.38.3
- Fixed a bug where clicking a folding menu heading did nothing.

## [1.22.1] - 2026-11-03

- Dragging a dashboard in Dashboards… works from anywhere on its row. Before, a
  drag that started on the name or the checkbox did nothing, so rows seemed to
  move only some of the time. Clicking a row still ticks or unticks it.

## [1.22.0] - 2026-11-03

- The status dot in keep-open menu rows now aligns with other items instead of being pushed to the right.
- Keep-open menu rows with status dots are no longer clipped at the end when the title is long.
- The Settings submenu has been replaced by a standard Preferences window (⌘,) that includes a Start at Login toggle and icon picker.
- Menus now stay open when you select an option, allowing you to make multiple changes without reopening the menu.
- Menu sections can now be folded away to hide their contents, and read-only information rows are always displayed in grey.

## [1.21.0] - 2026-11-03

- Settings have moved to a **Homestead Preferences** window (menu ▸
  Preferences…, ⌘,), like Mac Daddy's. The Settings and Icon submenus are
  gone; the menu now ends with Dashboards…, Preferences… and Quit Homestead.
  The window holds Start at Login, Show Sensors, Dashboards…, the menu-bar
  icon (House or Dot, drawn as tiles), the weather the house shows, and the
  server with its Connection… button. Esc or ⌘W closes it. Your choices
  carry over.
- The icon's colour presets and Custom Colour… are gone: neither the house
  nor the dot ever used them.
- Retry Now keeps the menu open, so you can watch it reconnect.
- Rows you can't click look like it: the "Connecting…" and "Can't reach Home
  Assistant" lines are grey, and so is the dashboard heading while there are
  no dashboards to pick (it no longer highlights or shows a chevron).
- Dashboards are listed alphabetically until you arrange them ("Dashboard 2"
  before "Dashboard 10"), in the menu's picker and in Dashboards…. Dragging
  them in Dashboards… changes the picker straight away, and a dashboard added
  in Home Assistant later slots in alphabetically after the ones you
  arranged. A new **Sort Alphabetically** button in Dashboards… goes back to
  alphabetical order.

## [1.20.2] - 2026-11-02

- The Apollo Monitor icon now displays the current level in grey when it cannot be controlled (e.g., due to missing permissions or connectivity issues), instead of appearing dark.

## [1.20.1] - 2026-11-02

- A folded dashboard view (TV, say) has the same chevron as the dashboard
  picker: pointing down while folded and up while open, where it used to
  point right and then down.

## [1.20.0] - 2026-11-02

- An automation's row shows when it runs next: "Close shades at sunset"
  reads 5:28 PM, "Open shades at sunrise" Tomorrow 6:20 AM. Sun triggers
  (sunrise, sunset, dawn, dusk, solar noon, with any offset), times of day
  (with their weekdays) and time patterns (every hour, every five minutes)
  all count; when there are several, the soonest shows. The time follows
  Home Assistant's own sunrise and sunset, moves on while the menu is open,
  and is blank while the automation is switched off or when it only waits
  on events. Editing an automation in Home Assistant updates it.

## [1.19.0] - 2026-11-02

- No user-visible changes.

## [1.18.0] - 2026-11-01

- No user-visible changes.

## [1.17.2] - 2026-10-31

- Homestead no longer gets stuck on Connecting… after the Mac sleeps in the
  middle of a reconnect. The 15-second handshake limit now always ends the
  attempt and retries; before, a connection opened just as the Mac went back
  to sleep could hang for good, and the menu stayed empty until you quit and
  reopened it.

## [1.17.1] - 2026-10-29

- Homestead reconnects on its own when the connection to Home Assistant dies
  silently (a VPN switching routes, sleep): it pings Home Assistant every 30
  seconds and right after a network change or wake, and a write the socket
  refuses now counts as a drop. Before, the menu could sit there looking
  connected while nothing worked, until you quit and reopened it.
- A server that accepts the connection but never answers no longer leaves the
  menu on Connecting…: the handshake gives up after 15 seconds and retries.

## [1.17.0] - 2026-10-21

- Gauge cards show as a small arc meter with their value, coloured like Home Assistant's gauge (green to yellow to red, blending smoothly), at the end of their section's heading — a lock's battery beside the lock's name.
- Rows the dashboard puts side by side in a horizontal stack share one line in the menu.
- Cards with visibility conditions appear and disappear live as the conditions change, without reopening the menu.
- Lock and Unlock both act on the first press.
- A section's only lock becomes a padlock on its heading, beside the battery: coloured as Home Assistant colours locks — green and closed when locked, red and open when not, red when jammed, orange while moving; click it to lock or unlock.
- A dashboard's later views fold under their titles; click one to show its rows.

## [1.16.0] - 2026-10-20

- The Icon picker has moved from the Settings submenu to the main menu, appearing directly below the Settings item and above Quit.

## [1.15.0] - 2026-10-20

- Locks appear in the menu with their state (Locked, Unlocked, Jammed…) and a Lock or Unlock button; Unlock asks for a second press to confirm.
- Option lists (`input_select` and `select`) show their current option; click it to pick another without leaving the menu.
- Scripts that ask for input show Run…, which opens a small form for their fields — including password fields — and runs the script with what you enter.

### Fixed

- Dragging a blind or shade's position slider now moves it once, when you let go, instead of sending a stream of positions that could leave a motorised shade jittering until stopped.

## [1.14.0] - 2026-10-20

- Menu bar icons now update more smoothly with significantly less impact on system performance.

## [1.13.0] - 2026-10-15

- The owl menu bar icon now supports custom pupil colors, allowing users to choose their preferred color instead of the default green-to-red gradient.

## [1.12.0] - 2026-10-15

- Carol now sleeps in the menu bar, with her eyes closing, body breathing, and Zs floating above her.

## [1.11.0] - 2026-10-15

- Carol's headband no longer gets cut off at the top of the icon, and her head movement stays within the menu bar space.
- Carol's walking animation is smoother and more responsive to changes in her pace.

## [1.10.0] - 2026-10-15

- Carol now has a new walking animation that moves her across the menu bar at a slower pace than her running motion.

## [1.9.0] - 2026-10-09

- Carol's caterpillar icon now shows her headphones around her neck when SoundChain is not keeping them connected to this Mac.

## [1.8.0] - 2026-10-08

- Mendoza now performs a grab animation once a minute, opening and closing its bucket before lifting it back home.
- The Menu Crane and Panes now appear in the menu after Homestead.

## [1.7.0] - 2026-10-07

- No user-visible changes.

## [1.6.3] - 2026-10-06

- Switching dashboards always shows the dashboard you picked: a slow reply for one you'd already switched away from could replace its devices, so the picker said one dashboard while the menu showed another's

## [1.6.2] - 2026-10-06

- Ticking a checkbox in the menu no longer closes it: Settings ▸ Show Sensors stays open, and the sensor rows appear or go above it at once

## [1.6.1] - 2026-10-05

- New app icon: Gertie as she looks in the menu bar

## [1.6.0] - 2026-10-05

- The menu ends with a **Settings** submenu, the same one every Menumon app now has: Show Sensors, Weather, Dashboards… and Connection… moved there, along with Icon, Start at Login and the version. The dashboard picker and your devices stay at the top

## [1.5.0] - 2026-10-05

- The weather around the house moves, gently and all the time: the sun gleams and slowly turns, the moon glows while a star twinkles, clouds drift or pass behind the roof, rain and snow fall beside the walls, fog banks slide, gusts blow out and fade, and a thunderstorm's bolt flickers every so often. The windows stay clear, and the sky holds still under Reduce Motion
- Rain falls as hard as Home Assistant says it is: from a few slow drops to a downpour, by the chance of rain this hour (from providers that give one, such as NWS) or the amount expected (such as Met.no's Forecast Home), else by the conditions. Snow thickens the same way

## [1.4.0] - 2026-10-05

- Once a minute Gertie welcomes you: the house's front door swings open a crack and shuts again, with lamplight in the gap when a light is on. Only while Home Assistant is reachable. She takes her turn last, after Manny, when several Menumon mascots are running, and sits still under Reduce Motion

## [1.3.0] - 2026-10-05

- The house shows the weather outside: sun or moon behind the roof, clouds, rain, heavy rain, thunderstorms, snow, sleet, fog and wind, drawn around the house so the lit windows still count your lights. The moon replaces the sun after sunset.
- Hover the icon for the conditions and temperature ("Rainy · 69°F").
- **Weather ▸** chooses which weather entity to follow — Automatic (Forecast Home, when there is one), any other, or None. It only appears when Home Assistant has a weather entity.

## [1.2.0] - 2026-10-05

### Controls that match the device

- Dashboard buttons are buttons. A card that sends a command when tapped — a remote's Back key, "switch to YouTube", a restart — now presses that command instead of showing the entity's on/off switch. The Studio TV remote, fifteen keys on one remote entity, used to collapse into a single "Back" switch.
- Button cards with no `entity` of their own (the Master TV remote) used to be left out entirely; they now appear.
- Buttons from one dashboard grid stay together in its columns, so a D-pad reads as a D-pad. Arrows, transport, volume and power show as their glyph; anything else by name.
- A card that asks for confirmation asks inline: the first press shows **Confirm?**, the second acts.
- Thermostats show the current reading and what they are doing (Heating, Cooling, Idle), a mode picker (Off / Heat / Cool / Heat·Cool, from the thermostat's own modes) in place of the switch, and the target — or both ends of the heat/cool band — as buttons. Click one, then use the arrows to move it a degree (or the thermostat's own step) at a time. Quick presses go as one change.
- Shades get open / stop / close instead of a switch, and their position slider stays visible while they are closed.
- Media players: volume down / mute / up for players that step their volume (Roku, Xbox), mute for players with a volume slider, and no power switch on a player that cannot be turned on or off.
- `button`, `input_button`, `script` and `scene` entities appear with a Press / Run / Activate button; automations and groups appear with a switch.

### Tidier menu

- Heading cards title the rows after them, so a dashboard's Kitchen / Living Room / Hall sections appear as such instead of one block.
- Sensors read the way Home Assistant words them: a drive's health is OK, not Off; a backup was 6 h ago, not an ISO timestamp; uptime is 14 d.
- A dashboard is only suffixed with its URL path when another *visible* dashboard shares its title ("Hot Tub", not "Hot Tub (hot-tub)").
- A light that has just been switched on no longer shows 1% before it reports its brightness.

## [1.1.0] - 2026-09-30

### Sign in with your browser

- Connection… now signs in through Home Assistant's own login page: enter the server address (or pick one Homestead found on your network), press Sign In with Browser, and log in there. No long-lived token to create and paste.
- Homestead keeps the refresh token it is given and gets a new access token whenever it reconnects. Sign Out deletes both and revokes the refresh token on the server.
- A long-lived token saved by an earlier version keeps working until you sign in again.
- One menu item to connect: **Connect to Home Assistant…** at the top while signed out (including after a refused refresh token), **Connection…** in the settings section once signed in. Previously both showed while signed out.
- Closing the Connection window no longer cancels a sign-in in progress, so finishing the login in the browser still connects. While it waits, the button reads **Reopen Login Page** and reopens the same page rather than starting over.
- A callback from an older login tab gets an "Out of date" page and no longer aborts the sign-in that is waiting.
- The menu-bar icon no longer goes missing when the Keychain asks for your password at launch (it does after every local build). The read now happens off the main thread, so the icon appears at once and the menu says Connecting… until the prompt is answered.

## [1.0.1] - 2026-09-28

- `install.sh` now asks whether to turn on Start at Login (skipped when it is already on, or when there is no terminal to ask in), then relaunches the app, quitting any running copy first so the new build takes over
- `Homestead --login on|off|status` turns Start at Login on or off from the shell, or reports it, and exits without opening the app

## [1.0.0] - 2026-09-23

- feat: the menu shows the version it was built from
- LICENSE: name the copyright holder above the MPL text
- License: Mozilla Public License 2.0
- docs: bring the README in line with what shipped
- fix: hide the colour swatch when a light has no colour to show
- security: pre-publication review fixes
- docs: take the states strip from the shared glyph pipeline
- docs: the glyph's new states strip, drawn at 2x
- feat: generated app icon and mascot, solid menu-bar glyph
- docs: README, mascot, and the app icon
- feat: developer escape hatch for the per-rebuild keychain prompt
- feat: media players and remotes
- fix: stop the keychain asking for a password on every rebuild
- feat: warmth slider for tunable-white bulbs; thermostat sliders always shown
- feat: thermostats — current reading, target, and a temperature slider
- feat: reorderable dashboards, colour control for lights
- fix: the Dashboards window laid itself out to nothing
- feat: choose which dashboards the picker offers, and expand it in place
- fix: submenu dashboard picker, and draw the house glyph
- fix: install a main menu so ⌘V works in the Connection window
- feat: keychain token, connection window, connection lifecycle, and menu
- feat: app scaffold, settings, and build scripts
- feat: Home Assistant WebSocket client with reconnect policy
- feat: device kinds, level math, and service calls
- feat: entity state and compressed state diffs
- feat: parse dashboard listings and dashboard configs
- feat: package scaffold and HA WebSocket frame decoding
- Add Homestead implementation plan
- Add Homestead design spec
