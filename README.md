# Mob Kill Goal

Mob Kill Goal is a World of Warcraft: Forever addon for tracking personal PvE kill goals. The on-screen counter shows your progress, kills remaining, and the last mob name when it can identify the kill. Your goal and progress are saved per character.

## Install

1. Download [Mob Kill Goal 1.1.0](releases/1.1.0/MobKillGoal-1.1.0-forever.zip) and extract it.
2. Place the extracted `MobKillGoal` folder in your Forever client's `Interface/AddOns` folder. The Lua and TOC files go directly inside `MobKillGoal`.
3. Launch WoW or type `/reload` if you're already logged in.

The counter opens on login. It defaults to the top center in Forever's native gamepad mode. Drag it with the mouse or use a position command.

The separate XP bar shows level progress, turns blue while rested XP is available, and estimates kills to level based on the last mob XP sample. Select **Use XP Estimate** to start a goal for the estimated remaining kills.

## Commands

| Command | What it does |
| --- | --- |
| `/mobgoal` | Show command help. |
| `/mobgoal 200` | Start a new goal of 200 kills across all mob types. |
| `/mobgoal target 200` | Select a mob, then start a new goal of 200 kills of that NPC type. |
| `/mobgoal goal 200` | Change the goal and keep your progress. |
| `/mobgoal kills 37` | Set your recorded kill count to 37. |
| `/mobgoal level` | Use the XP estimate as your kill goal. |
| `/mobgoal add` | Add one kill manually. |
| `/mobgoal reset` | Zero the count and keep the goal and mob filter. |
| `/mobgoal show` | Show the counter and report whether the kill event is registered. |
| `/mobgoal hide` | Hide the counter until the next login or reload. |
| `/mobgoal position topcenter` | Show and move the counter. Other presets are `topleft`, `topright`, `center`, and `auto`. |

Automatic tracking uses killing blows credited to you or your pet when the client exposes the event data. You can correct the count with `/mobgoal kills` if a kill is missed.

## License

[GNU General Public License v3.0](LICENSE).
