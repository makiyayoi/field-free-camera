# Field Free Camera

A free camera for the field in *Shin Megami Tensei V: Vengeance*, like the one in the Demon Haunt.

This is a fan-made mod and has nothing to do with the makers of the game.

## Features

- Works with keyboard and mouse or a gamepad
- The HUD is hidden while you use it. You can hide the list of controls too
- You can hide the hero and the demon navigator too, for pictures of the land or your demons
- Enemies and the moon stop while you use it (you can turn this off)
- Settings for the key, the speed and the maximum distance
- With the mod [Demon Followers](https://github.com/makiyayoi/demon-followers) (optional), your demons stay in view and you can play their motions

## Requirements

- Shin Megami Tensei V: Vengeance (Steam, version 1.0.3a)
- [Infinifusion](https://github.com/mugenrei/infinifusion/releases) (tested with 2026.0453)
- [Yayoi MCM](https://github.com/makiyayoi/yayoi-mcm/releases) 1.0.0 or newer, the settings menu (folder name `yayoi-mcm`)

## Installation

1. Install [Infinifusion](https://github.com/mugenrei/infinifusion/releases) (see its own instructions)
2. Put the `field-free-camera` folder into `Project\Content\Paks\~mods\Infinifusion` in the game folder
3. Do the same with the `yayoi-mcm` folder from Yayoi MCM, if you don't have it yet
4. Restart the game

Press F8 on the field (Da'at). If you see **Field Free Camera** in the list, it's working.

## Getting started

Stand on the ground on the field, then:

| | Keyboard and mouse | Gamepad (Xbox names) |
|---|---|---|
| Start | F7 | Hold the right stick down for about 0.5 seconds |
| Move | W A S D or arrow keys | Left stick |
| Up / down | E / Q | D-pad up / down |
| Look | Mouse or I J K L | Right stick |
| Fast / slow | Right click / Left Shift | RT / LT |
| Hide more (see below) | Tab | Y |
| End | F7 or Esc | B, or hold the right stick down |

Each press of Tab or Y goes one step further:

1. Everything is shown
2. The list of controls is hidden
3. The hero and the demon navigator are hidden too
4. Only the hero is hidden
5. Only the demon navigator is hidden

Then it starts again. In steps 3 to 5 the list of controls stays hidden. Without a navigator, steps 4 and 5 are left out.

### Settings

Press F8 or hold D-pad Right to open Yayoi MCM and select **Field Free Camera**.

| Setting | What it does |
|---|---|
| Start / End Key | The key that starts and ends it, F7 at first. From Yayoi MCM 1.1.0 on, you can also put **Free Camera** into its radial menu |
| Camera Speed | 20 to 300% |
| Maximum Distance | How far the camera can go from you, 5 to 100 m. Far away, the land and enemies may look rough or be missing |
| Stop Enemies and Moon | On at first. If it is off, an enemy that reaches you starts a battle and ends the free camera |

### Motions of your demons

You need Demon Followers for this. Bring a demon that follows you to the middle of the screen.

| | Keyboard | Gamepad (Xbox names) |
|---|---|---|
| Previous / next motion | Z / X | LB / RB |
| Play again | R | A |
| Back to idle | C | X |

## Updating

Close the game, delete the old `field-free-camera` folder and put the new one there. Your settings are in your save data, so you won't lose them.

## Uninstalling

Close the game and delete the `field-free-camera` folder from `Project\Content\Paks\~mods\Infinifusion`.

## Good to know

- The camera stops at walls and at the ground
- Demons that follow you with Demon Followers are never hidden. When the free camera ends, everyone is back
- It won't start during talks, menus, battles and events

## For mod authors

You can add your own buttons to the free camera: [docs/ACTIONS.md](docs/ACTIONS.md).

## License

[GPL-3.0-only](LICENSE). `src/mcm.lua` is a copy of a file of Yayoi MCM and is MIT. Copyright (c) 2026 makiyayoi

The game and everything in it belong to their owners.
