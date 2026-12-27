# Controller Dot Customizer

Customize or hide the white controller reticle dot in WoW Forever (build 1.60.1+).

Since build 1.60.1 the game shows a small white dot (`GamepadReticle`) in controller mode.
This addon lets you style it your way, or turn it off completely.

## Features

- Turn the reticle off completely (hidden by default; use `/dot on` or the settings window to show it)
- Shape: default, square, diamond, circle, ring, plus (+), cross (x), crosshair (plus with a gap)
- Color picker, plus optional color by target: red for hostile, yellow for neutral, green for friendly
- Optional black outline (0-4 px) so the dot stays visible on bright backgrounds
- Show the reticle always, only in combat, only out of combat, or only with a target
- Transparency, size and line thickness sliders, plus an optional other opacity in combat
- Own settings per character, or one set shared by all of them
- Settings page under Options > AddOns, plus a small movable window (`/dot`) that leaves the screen center free so you can see the reticle while editing
- Hover icons (opt-in): show the same icon the mouse cursor would show (herb, ore, mail, repair, vendor, quest, ...) when you look at something, with a checkbox per kind. Set their size and opacity. Works even when the dot is turned off
- Works in combat (uses `SetAlpha`, never `Hide()`)

## Usage

| Command | Effect |
| --- | --- |
| `/dot` | Open the small settings window |
| `/dot options` | Open the page in the Blizzard options window |
| `/dot off` | Hide the reticle |
| `/dot on` | Show the reticle |
| `/dot toggle` | Toggle the reticle |
| `/dot show always\|combat\|outofcombat\|target` | Choose when the reticle is shown |
| `/dot reset` | Restore the style settings (the reticle stays on or off as you set it) |
| `/dot char on\|off` | Own settings for this character (they start as a copy of the shared ones) |
| `/dot icons on\|off` | Turn hover icons on or off |
| `/dot probe` | Print what the game reports for the thing under the reticle |
| `/dot probe watch` | Keep printing that every time you look at something else |
| `/dot debug` | Print reticle state (for bug reports) |

"Show when" only has an effect while the reticle is turned on. In the settings, left-click a shape or "show when" button for the next value and right-click for the previous one. The outline only applies to custom shapes, not to the default shape.

Hover icons have their own column in the `/dot` window and their own page under Options > AddOns > Controller Dot. By default the dot is hidden while an icon shows, like the mouse cursor. The game decides which icon to show; the checkboxes only choose which kinds you want to see.

**Note:** do not run this together with other addons that hide the reticle (such as NoDot), or the settings will have no visible effect.

## License

MIT
