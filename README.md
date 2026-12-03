# WoW Handheld

Rotation helper, practice coach and one-tap button presets for controller play on **WoW Forever**
(interface 16001). Built on a ROG Xbox Ally X. It adds to the native Gamepad UI and is meant to run
next to Controller Forever; it does not replace either.

## Install

Copy the `WoWHandheld` folder to `World of Warcraft\_forever_\Interface\AddOns\`.

## What it does

- **Rotation prompt** – shows the next spell and the controller button that casts it, with the two
  after it. Built from what the game lets addons read in combat (usable, in range, own cast timers).
- **Upkeep reminders** – weapon imbue, shield and missing totems.
- **Quick setup** – puts the preset for your spec on your buttons in one tap, with undo.
- **Class guide** – the priority in plain words, how the buttons are laid out, and practice stats.
- **Practice coach** – counts how often your press matched the prompt.
- **Healer legend** – as a healer in a group, a cheat sheet of which button is which heal.
- **Threat bar** – in groups, your threat on the current target.
- **Handheld tweaks** – UI, chat and tooltip scale, and the native gamepad map's scroll/zoom speed.

## With Controller Forever

If Controller Forever is installed, the prompt reads its binds (A/B/X/Y alone, LB/RB, sticks and
paddles) as well as the game's slots, and quick setup puts your four main spells on A, X, B, Y with
no trigger. When Controller Forever's combat set is on, they go there, so those buttons keep Jump
and Interact outside a fight.

Controller Forever has no published API, so `Bridge_ControllerForever.lua` calls a few of its
internal functions (the ones its own Easy Setup uses). If an update renames them the bridge turns
itself off and the addon falls back to the game's bars. None of Controller Forever's code is
included in this repository.

Presets so far: **Shaman – Enhancement and Restoration**. The spec is picked from your talents, or
set it in options.

## Opening it

- Addon compartment button, or
- Key Bindings > AddOns > *Toggle handheld options* / *Toggle class guide*, or
- `/wh` (avoid with Chat Style = Classic: addon slash commands can freeze the Forever client)

## Adding a class

Presets are plain tables in `WoWHandheld/Data/`. Copy `Shaman.lua`, list spells by name, and add
the file to `WoWHandheld.toc`.

## Development

`python3 tests/run.py` runs an offline smoke test against a stubbed WoW API (needs `pip install lupa`).
