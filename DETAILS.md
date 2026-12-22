# Details

## When it prompts

It prompts after any of these, once things have been quiet for `delay` seconds (default 3), so a forming raid gives a single prompt:

- **Roster change** (setting *Prompt when my group or raid changes*): a member joins or leaves, or you are moved to another raid subgroup.
- **Entering an instance** (setting *Prompt when I enter an instance*): a dungeon or raid. Zoning inside the same instance doesn't count, but leaving and coming back does.

What it asks:

| State | Prompt |
|---|---|
| No primary set | "Please select designated DI" |
| Primary or backup not in your group/raid | "Your designated DI (name) is not in your group or raid. Please select a new designated DI." |
| Both present | "Do you want to change your designated DI?" (turn off with *Ask to change...*) |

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

## Settings page

Type `/ddi` (or Esc > Options > AddOns > Designated Divine Intervention) to open it:

| Setting | Default |
|---|---|
| Designated DI: primary/backup, **Choose designated DI...** (picker), **Clear**, **Check now** | none |
| Prompt when my group or raid changes | on |
| Prompt when I enter an instance | on |
| Ask to change even when my designated DI is in the group | on |
| Wait before prompting (- / +, 0-30 s) | 3 s |
| Macro name (Enter renames the existing macro), **Write macro** | `DDI` |
| **Reset options** (keeps primary/backup and macro name) | |

The prompts are on by default, so the addon starts asking as soon as it's installed and you join a group or enter an instance.

Chat shortcuts do the same as the page: `/ddi set`, `check`, `status`, `clear`, `roster|instance|askchange on|off`, `delay <0-30>`, `macro [name]`, `reset`, and `help` lists them.

Settings are per character (`DDI_CharDB`). The addon only works on Paladins; on other classes the settings page just says so.

## Tests and releases

`tests/run.sh` (needs lua5.1, luac5.1, zip, unzip) runs a syntax check, a check that the TOC's file list exists and targets Forever (16001), the `tests/test_ddi.lua` unit tests against a stubbed WoW API, and a package build. CI runs it on every PR.

Each merge to `main` runs the checks again, then publishes GitHub release `vMAJOR.MINOR.PATCH`: MAJOR.MINOR comes from `VERSION`, and PATCH counts up automatically.
