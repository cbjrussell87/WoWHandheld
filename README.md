# WoW Handheld

Controller and handheld quality-of-life addon for **WoW Forever** (interface 16001), built for the
ROG Xbox Ally X. It works alongside the native Gamepad UI instead of replacing it.

## Install

Copy the `WoWHandheld` folder to `World of Warcraft\_forever_\Interface\AddOns\`.

## Features (v0.1)

- **Radial menu** – map, bags, character, spellbook, quests, sort bags, mark spot, options.
  Aim with the stick or D-pad, A selects, B closes. Not available in combat.
- **Handheld scaling** – UI scale, chat font size, tooltip scale.
- **Map speed** – multipliers for the native gamepad map scroll and zoom speed.
- **Vendor automation** – sell grey items, auto-repair. Auto-loot toggle.
- **Options panel** – D-pad and touchscreen friendly.

## Opening it

- Key Bindings > AddOns > *Toggle radial menu* / *Toggle handheld options*
- Addon compartment button
- `/wh` (avoid with Chat Style = Classic: addon slash commands can freeze the Forever client)

In the options panel, *Radial button* captures a pad button directly.

## Development

`python3 tests/run.py` runs an offline smoke test against a stubbed WoW API (needs `pip install lupa`).
