# Minimap Button Stash
[![ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/M8K423K344)

A World of Warcraft **3.3.5a (WotLK, Interface 30300)** addon that collects all the
round addon buttons around your minimap into **one** minimap button. Click it to get a
simple dropdown list:

```
[icon] Addon name
[icon] Addon name
[icon] Addon name
```

![Minimap Button Stash dropdown](screenshots/dropdown.png)

## Features

- **One button instead of many** – addon minimap buttons are hidden from the minimap and
  listed in a single dropdown (icon + addon name, sorted alphabetically).
- **Buttons keep working** – clicking a row triggers the original button (left and right
  click), and hovering a row shows that addon's own tooltip.
- **Finds buttons automatically** – LibDBIcon buttons, plain `Minimap...Button` frames, and
  buttons nested inside container frames (for example Atlas). Buttons created late are
  picked up by a rescan every few seconds.
- **Leaves Blizzard's own elements alone** – zoom buttons, tracking, mail, calendar, clock,
  battleground/LFG eyes and similar are never touched.
- **Works with minimap replacements** such as DragonUI.
- **No duplicates** – addons that own two buttons (for example a LibDBIcon button and a
  legacy `...MinimapButton` frame) are listed once.
- **Settings box, no commands needed** – **Ctrl + Alt + Shift + click** the launcher to change
  everything in one place (see below).
- **Two icon shapes** – round badge or rounded square.
- **Safe positioning** – the launcher can only be dragged while **Ctrl + Alt** is held (or not
  at all when locked), so a stray click in combat never moves it. Place it freely (works with
  square minimaps too) or snap it to the round minimap edge.
- **Adjustable opacity and size.**
- **Short, colour-coded tooltip** that tells you what each key combo does (with a little
  flavour text).

## Installation

1. Download this repository (**Code → Download ZIP**) or clone it.
2. Copy the **`MinimapButtonStash`** folder (the one containing `MinimapButtonStash.toc`,
   `MinimapButtonStash.lua` and `icon.tga`) into:

   ```
   World of Warcraft\Interface\AddOns\
   ```

   You should end up with `Interface\AddOns\MinimapButtonStash\MinimapButtonStash.toc`.
   Do not copy the whole repository folder, and do not rename the addon folder.
3. Start the game (or `/reload` if it is already running) and make sure the addon is
   enabled on the character select screen's **AddOns** list.

![Launcher tooltip](screenshots/tooltip.png)

## Usage

| Action | Result |
| --- | --- |
| **Click a row** | Runs the original button's click (left or right) |
| **Hover a row** | Shows the original addon's tooltip |
| **Left- or right-click** the launcher | Same thing: open / close the list |
| **Ctrl + Alt + drag** the launcher | Move it (locked without the keys, or when *Lock position* is on) |
| **Ctrl + Alt + Shift + click** the launcher | Open the settings box |
| **Ctrl + Alt + mouse wheel** over the launcher | Change opacity in 10% steps (10% – 100%) |
| **Esc** or click elsewhere | Close the list |

### Settings box

**Ctrl + Alt + Shift + click** the launcher (or type `/mbs settings`). It opens away from the
screen edge, like the list, and closes with **Esc** or a click elsewhere.

| Setting | What it does |
| --- | --- |
| **Shape** | Circle or rounded square |
| **Lock position** | The launcher cannot be moved at all, even with Ctrl + Alt |
| **Snap to minimap edge** | On: stays on the round edge of the minimap. Off: place it anywhere |
| **Opacity** | 10% – 100% |
| **Size** | 50% – 200% |
| **Reset defaults** | Resets position, opacity and size |

### Opacity

Hold **Ctrl + Alt** while scrolling the mouse wheel over the launcher to make it more
transparent or fully visible. When it is transparent, hovering over it restores it to full
opacity so it is easy to use. While **Ctrl + Alt** is held, the real opacity is shown even
under the mouse so you can see how much you are changing it. The current value is shown
in the tooltip, and the setting is saved between sessions.

### Slash commands

| Command | Description |
| --- | --- |
| `/mbs` | Rescan and print how many buttons were found |
| `/mbs list` | Print every stashed button with its frame name |
| `/mbs show` | Put all buttons back on the minimap (until `/reload`) |
| `/mbs hide` | Stash the buttons again |
| `/mbs shape` | Switch the launcher icon between circle and rounded square (`/mbs shape circle` or `/mbs shape square` to set one directly) |
| `/mbs settings` | Open the settings box |
| `/mbs reset` | Reset launcher position, opacity and size |

## Troubleshooting

- **A button is missing from the list** – run `/mbs list` to see what was found. For a
  button that isn't detected, find its frame name with `/fstack` (hover the button) and
  open an issue with that name and the addon it belongs to.
- **A name looks odd or says "Unknown"** – names are taken from the addon's button (LibDBIcon
  addons provide a proper label); otherwise they are derived from the frame name.
- **The launcher is in an awkward place** – `/mbs reset`.

## Compatibility

- Built for the **3.3.5a** client (Interface `30300`).
- **WoW Forever** (Interface `16001`) is supported through `MinimapButtonStash_Forever.toc`.
- Uses only standard 3.3.5 API; no libraries are required.

## Saved variables

`MinimapButtonStashDB` stores the launcher position (`x`, `y`, or `angle` when snapped), opacity (`alpha`), size (`scale`),
shape (`shape`) and the lock / snap switches (`locked`, `snap`).

## Contributing

Bug reports and pull requests are welcome – please include the addon name and its frame
name (`/fstack`) when reporting a button that isn't picked up.
