# Details

## When it prompts

It prompts after any of these, once things have been quiet for `delay` seconds (default 3), so a forming raid gives a single prompt:

- **Roster change** (`/ddi roster`): a member joins or leaves, or you are moved to another raid subgroup.
- **Entering an instance** (`/ddi instance`): a dungeon or raid. Zoning inside the same instance doesn't count, but leaving and coming back does.

What it asks:

| State | Prompt |
|---|---|
| No primary set | "Please select designated DI" |
| Primary or backup not in your group/raid | "Your designated DI (name) is not in your group or raid. Please select a new designated DI." |
| Both present | "Do you want to change your designated DI?" (turn off with `/ddi askchange off`) |

It never prompts in combat: the prompt waits until combat ends. There's no prompt after a `/reload`, while you're solo, or when no one in the group can resurrect (you get a chat note instead).

## Picker

The picker lists the other group members (you can't DI yourself) whose class can resurrect: Druid (Rebirth), Paladin, Priest and Shaman, sorted by class. Offline members are shown in grey. Tick one **Primary** and one **Backup**; the same person can't be both. A backup is required when more than one candidate is available. **Clear** forgets both.

## Macro

The macro is a per-character macro named `DDI` (or a general one if your character macros are full):

```
#showtooltip Divine Intervention
/cast [@Primary,help,nodead] Divine Intervention; [@Backup,help,nodead] Divine Intervention
```

If the primary is dead, offline or not in the group, the cast goes to the backup. The macro is only written when you save or clear a designation, or run `/ddi macro`; in combat that write waits until combat ends. Rename it with `/ddi macro <name>`: the existing macro is renamed, so it stays on your bars.

## /ddi

| Command | Effect |
|---|---|
| `/ddi` | status and help |
| `/ddi set` | open the picker |
| `/ddi check` | run the prompt logic now |
| `/ddi clear` | forget primary and backup |
| `/ddi roster on\|off` | prompt on roster changes (default on) |
| `/ddi instance on\|off` | prompt on entering an instance (default on) |
| `/ddi askchange on\|off` | ask "change?" when the designation is still valid (default on) |
| `/ddi delay <0-30>` | seconds of quiet before prompting (default 3) |
| `/ddi macro [name]` | rewrite the macro, or rename it |
| `/ddi reset` | default options (keeps primary/backup and macro name) |

Settings are per character (`DDI_CharDB`). The addon only works on Paladins.

## Tests and releases

`tests/run.sh` (needs lua5.1, luac5.1, zip, unzip) runs a syntax check, a check that the TOC's file list exists and targets Forever (16001), the `tests/test_ddi.lua` unit tests against a stubbed WoW API, and a package build. CI runs it on every PR.

Each merge to `main` runs the checks again, then publishes GitHub release `vMAJOR.MINOR.PATCH`: MAJOR.MINOR comes from `VERSION`, and PATCH counts up automatically.
