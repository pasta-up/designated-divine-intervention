# Agent notes

- Owner: a single Paladin player on **WoW Forever** (TOC Interface 16001). Forever only: don't add other flavors or CurseForge publishing.
- Changes go through a branch and a PR to `main`, never a direct push and never a stacked PR. Merges auto-release (`release.yml`).
- Docs: `README.md` stays short, `DETAILS.md` is the human reference, and this file is for agents. Keep code comments to one or two lines.
- Owner requirements that `tests/test_ddi.lua` must keep covering:
  1. Triggers: group members change, being moved between raid subgroups, entering an instance.
  2. No primary set: "Please select designated DI". Designated member absent: prompt to select a new designated DI. Otherwise: ask whether to change.
  3. The picker lists group members of the resurrection classes (Priest, Paladin, Shaman, Druid); you pick a primary and a backup.
  4. Macro: cast DI on the primary if not dead, else on the backup.
  5. All options live in a real settings page (`Options.lua`, Settings API with InterfaceOptions fallback), and bare `/ddi` opens it. Subcommands are shortcuts only.
  6. By default, the group/raid-change and instance prompts are on, and each one can be turned off in the settings page.
- WoW constraints: CreateMacro/EditMacro are blocked in combat (queued until PLAYER_REGEN_ENABLED). Macro bodies are limited to 255 characters. DI can't target yourself.
- Not tested in game yet: the Forever client APIs (Settings.RegisterCanvasLayoutCategory/OpenToCategory, BasicFrameTemplateWithInset, `C_Spell.GetSpellName`/`GetSpellInfo`, DI spell 19752) are assumed from the classic client.
