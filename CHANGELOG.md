# Changelog

## 1.6
- New settings box: **Ctrl + Alt + Shift + click** the launcher (or `/mbs settings`).
  Shape, lock position, snap to minimap edge / free placement, opacity, size and a reset button.
- *Lock position* makes the launcher immovable; *Snap to minimap edge* brings back the
  circular placement from 1.3.
- New size setting (50% – 200%).
- Shorter, colour-coded tooltip with a bit of flavour text.
- `/mbs reset` also resets size.

## 1.5
- New icon shape option: round badge (default) or rounded square, with a matching hover
  glow. Switch with `/mbs shape` (or `/mbs shape circle|square`); the choice is saved.

## 1.4.2
- The launcher is now locked in place: it can only be dragged while Ctrl + Alt is held, so
  clicking it in combat can't move it by accident.
- Added WoW Forever support (`MinimapButtonStash_Forever.toc`, Interface 16001).
- Fixed the dropdown frame on newer clients (BackdropTemplate) and icon detection when
  textures are file IDs.
- Added an addon-list icon.

## 1.4
- Duplicate buttons are filtered: an addon with two buttons (e.g. "Bug Tabs" and
  "BugTabsMinimapButton") is now listed once. Suggested by ckbcowboy on CurseForge.
- The launcher button can be dragged anywhere instead of only around a circle, so it works
  with square minimaps. Existing positions are migrated automatically; `/mbs reset`
  restores the default spot. Suggested by ckbcowboy on CurseForge.

## 1.3
- Ctrl + Alt + mouse wheel over the launcher changes its opacity; hovering restores full
  opacity unless Ctrl + Alt is held. Opacity is saved.
- Tooltip explains the opacity controls and shows the current value.
- `/mbs reset` also resets opacity.

## 1.2
- Fixed stretched / "dripping" icons in the list (icon texture coordinates were not
  copied correctly).

## 1.1
- Custom round launcher icon.
- Finds buttons nested one level deep (for example Atlas) and checks minimap
  replacement frames such as DragonUI.
- Launcher is placed on the minimap edge based on the minimap's actual size.
- Added `/mbs list`.

## 1.0
- Initial release: collects minimap buttons into a single dropdown.
