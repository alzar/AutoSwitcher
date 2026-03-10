# AutoSwitcher

AutoSwitcher is a World of Warcraft addon that automatically switches your Blizzard Edit Mode layout based on the type of content you're in.

It can apply different layouts for:

- Default/world content
- Dungeons
- Raids
- Arenas
- Battlegrounds
- Delves

The addon supports two mapping modes:

- Character-wide mappings shared across all specializations
- Per-spec mappings for separate layouts per specialization

AutoSwitcher uses Blizzard's Edit Mode APIs and will defer layout changes when switching is blocked, such as during combat or while Edit Mode is open. It also includes an in-game settings panel, optional chat notifications, and debug/status slash commands.

Slash commands:

- `/as` opens settings
- `/as apply` forces an evaluation
- `/as status` prints the current state
- `/as probe` prints instance detection details
- `/as debug` toggles debug logging
