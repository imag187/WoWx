# WoWX

WoWX is a WotLK 3.3.5a addon aimed at couch play, reduced-button control surfaces, and accessibility-focused input. It treats controller mappings as ordinary WoW key presses so Linux tools like AntiMicroX or Steam Input can stay outside the addon.

## CoA installation

Extract the release ZIP into your client's `Interface/AddOns` folder so that `Interface/AddOns/WoWX/WoWX.toc` exists. Restart the client, enable WoWX in the AddOns list, and use `/wowx enable` in game to activate it for your character. Open `/wowx config` to configure the bar, mappings, and optional unit frames. Controller buttons must be mapped to keyboard keys by an external mapper; this client does not provide native controller input to WoWX.

The player and target frames are under active development. Templar's Oath Chain was tested on a CoA server; other suggested class resources and mechanics need verification on your server. Party and raid replacements are not included in this release.

## Build an addon ZIP

With Python 3 installed, run `python tools/package_addon.py --addon . --output dist/WoWX.zip` from the addon checkout. The script checks TOC entries and packages runtime files under `WoWX/`, leaving development files and handoff notes out. Point `--addon` at another WoWX checkout, such as Forever, to package that flavor's files; validate that build on its target client before release.

## Practical Hardware Note

For truly keyboardless couch play, a small attachable Bluetooth keyboard is strongly recommended as a fallback input device. This is especially useful for occasional text entry, edge-case UI interactions, and recovery actions when protected Blizzard panels cannot be safely opened from secure controller bindings.

## Accessibility Policy

WoWX is an accessibility surface first.

- No aim assist.
- No rotation automation.
- No gameplay automation.
- No hidden decision systems that play for the player.

WoWX only exposes clearer, lower-friction input and UI interaction over standard WoW actions that the player still performs directly.

## Current Scope

- Visual setup wizard for input capture
- WoWX visual action bar with modifier pages
- Drag-and-drop placement onto underlying Blizzard action slots
- SpellRing support for secure cast-sequence style buttons
- Dispel prompts and player or party frame dispel cues
- Control center window and minimap launcher
- UI mode with focus navigation across WoWX windows
- WoWX spellbook window for assigning spells to the focused WoWX bar button without mouse dependence

## Core Commands

- `/wowx init` opens the visual setup wizard
- `/wowx recal` reruns calibration
- `/wowx config` opens the control center
- `/wowx bar toggle` shows or hides the visual bar
- `/wowx bar lock` locks the bar
- `/wowx bar unlock` unlocks the bar for dragging
- `/wowx bar reset` resets the bar position
- `/wowx enable` enables bindings for this session
- `/wowx disable` disables bindings for this session
- `/wowx out window` opens the selectable WoWX output mirror

## Input Model

WoWX currently assumes:

- 12 action buttons on the base page
- 3 single-modifier pages
- 1 stock combo page using `SHIFT+ALT`

Base page:

- 12 action keys -> `ACTIONBUTTON1` through `ACTIONBUTTON12`

Modifier pages:

- Modifier + action keys -> page slots 1 through 12

Current stock page mapping:

- Modifier 1 -> `MULTIACTIONBAR2BUTTON`
- Modifier 2 -> `MULTIACTIONBAR1BUTTON`
- Modifier 3 -> `MULTIACTIONBAR4BUTTON`
- Modifier 1 + Modifier 2 -> `MULTIACTIONBAR3BUTTON`

## UI Mode

When a WoWX-owned window is active, WoWX temporarily overrides the mapped inputs for UI navigation.

- Directional inputs navigate focus
- Confirm uses the captured jump button
- Cancel uses the first captured action-side key plus `ESCAPE`
- Next or previous window uses modifier 2 and modifier 3

Current focusable windows:

- Control Center
- Action Bar
- Spellbook

The UI-mode banner at the top of the screen shows the active window and the live navigation bindings.

## Suggested Linux Test Flow

1. Install the addon and reload the UI.
2. Run `/wowx init`.
3. Choose a device family that matches the labels you want on screen.
4. Capture modifiers and the 12 action buttons.
5. Click `Apply Setup`.
6. Open `/wowx config`.
7. Use `Focus Bar` to enter bar UI mode.
8. Confirm on a bar button to open the WoWX spellbook.
9. Confirm on a spell to assign it to that WoWX button.
10. Exit UI mode and test the action in the world.

## Debug Checklist

- If bindings do not fire, run `/wowx status` and confirm WoWX is enabled.
- If the bar is missing, run `/wowx bar show` or `/wowx bar toggle`.
- If the minimap icon is missing, open `/wowx config` and toggle the minimap button.
- If spell assignment fails, verify you are not in combat.
- If modifier pages look wrong, confirm your modifier buttons are mapped to real WoW modifiers: `SHIFT`, `ALT`, or `CTRL`.
- If UI mode seems stuck, close the active WoWX window with the cancel key or `ESCAPE`.
- For copyable non-devconsole logs, use `/wowx out window`, then `Select All` and `Ctrl+C`.

## Known Current Limits

- WoWX UI mode currently governs WoWX-owned windows, not the entire Blizzard UI.
- The spellbook flow is WoWX-owned and is not yet a full cursorless wrapper around Blizzard's default spellbook.
- Only one stock combo page is currently wired by default: `SHIFT+ALT`.
- Full controller navigation for arbitrary Blizzard windows, bags, quest panes, and other addons is not done yet.

## Practical Direction

The next major milestone is broadening the WoWX focus and window manager so more gameplay and configuration surfaces can be traversed without free mouse movement.

## Attribution And Credits

WoWX references established action-bar addon design patterns from the World of Warcraft addon community.

- Bartender4 and its authors are credited for architectural inspiration around action-bar behavior, secure interaction patterns, and configuration ergonomics.
- Any retained or adapted code must keep original copyright and license notices from the source project.
- WoWX should continue to document upstream inspiration clearly in release notes and repository documentation.
