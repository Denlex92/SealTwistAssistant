# SealTwistAssistant

A lightweight World of Warcraft addon for **TBC 2.5.5 Retribution Paladin** seal twisting.

It helps time **Seal of Command -> Seal of the Martyr** swaps by showing a swing timer bar, a twist-ready visual window, range/facing warnings, the currently active seal icon, and a success banner.

## Features

- Swing timer bar for melee auto attacks.
- Twist window highlight near the end of the swing.
- `NICE TWIST TONY!` banner on a successful Martyr swap inside the twist window.
- `OUT OF RANGE` warning on the bar when the target is not in valid range.
- Facing protection with red-bar feedback when the target is not in front.
- Active seal icon display.
- Empty seal icon frame when no seal is active.
- Windfury reminder/timer icon when a shaman is in party or raid.
- Movable and scalable UI.
- Minimal slash commands.

## Range Logic

The addon checks target range in this order:

1. `Crusader Strike`, if the spell exists in the character spellbook.
2. `Judgement`, if `Crusader Strike` is not available but `Judgement` exists.
3. `Attack`.
4. `Auto Attack`.

This fallback order is used because different 2.5.5 clients and private server cores can behave differently with range APIs.

## How It Works

The addon starts or refreshes the swing timer from player melee swing combat log events.

When the remaining swing time enters the configured twist window and the target is:

- attackable,
- in front,
- and in valid range,

the bar turns ready for the twist.

If **Seal of the Martyr** is cast while the twist window is armed, the addon shows the success banner.

## Installation

1. Create a folder named `SealTwistAssistant` inside your WoW `Interface/AddOns/` directory.
2. Put the addon files into that folder.
3. Restart the game or reload the UI.
4. Make sure the addon is enabled on the character selection screen.

Example path:

```text
World of Warcraft\_classic_\Interface\AddOns\SealTwistAssistant\
```

## Files

Typical addon structure:

```text
SealTwistAssistant/
├── SealTwistAssistant.toc
└── SealTwistAssistant.lua
```

## Slash Commands

- `/sta` — open addon settings.
- `/sta lock` — lock the bar position.
- `/sta unlock` — unlock the bar for dragging.
- `/sta reset` — reset settings to default.

## Settings

The addon includes options for:

- Twist window size.
- Pre-warning window.
- Bar width.
- Scale.
- Alpha/transparency.
- Sound on twist-ready.
- Lock/unlock.
- Show only when a seal is active.

## Intended Use

This addon is designed for players using a manual seal twist setup such as:

```lua
/stopattack
/cast Seal of Command(Rank 1)
```

and

```lua
/cast Seal of the Martyr(Rank 1)
/startattack
```

It does **not** automate gameplay, press buttons, or cast spells for the player. It only provides visual timing and state feedback.

## Notes

- The addon is intended for **TBC 2.5.5** environments.
- Behavior may vary across private servers because combat log names, spell availability, and range checks are not always identical.
- If range still feels inaccurate on a specific server core, the range logic can be adjusted further.

## License

Use, modify, and share freely for personal WoW UI projects unless you want to apply a different license.
