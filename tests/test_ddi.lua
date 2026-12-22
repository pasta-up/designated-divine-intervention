-- Offline tests for Core.lua + UI.lua with a stubbed WoW API. Run: lua5.1 tests/test_ddi.lua (from the repo root)
local failures, passed = 0, 0
local function check(cond, label)
    if cond then passed = passed + 1 else failures = failures + 1; print("FAIL: " .. label) end
end

-- Generic widget stub: any method works and returns the widget; state used by the addon is tracked.
local function widget()
    local w = { shown = false, checked = false, scripts = {}, text = nil }
    return setmetatable(w, { __index = function(t, k)
        if k == "Show" then return function(s) s.shown = true end end
        if k == "Hide" then return function(s) s.shown = false end end
        if k == "IsShown" then return function(s) return s.shown end end
        if k == "SetChecked" then return function(s, v) s.checked = v and true or false end end
        if k == "GetChecked" then return function(s) return s.checked end end
        if k == "GetText" then return function(s) return s.text end end
        if k == "HasFocus" then return function() return false end end
        if k == "GetID" then return function() return 42 end end
        if k == "SetText" then return function(s, v) s.text = v end end
        if k == "SetScript" then return function(s, ev, fn) s.scripts[ev] = fn end end
        if k == "CreateFontString" then return function() return widget() end end
        return function(s) return s end
    end })
end

-- World state ------------------------------------------------------------------
local W = {}
local function reset()
    W.raid, W.party, W.inCombat, W.chat, W.popups, W.timers = false, {}, false, {}, {}, {}
    W.macros, W.playerClass, W.instance = {}, "PALADIN", nil
    W.mySubgroup = 1
end
reset()

-- party: list of {name=, class=, online=}; the player is never in it.
function UnitExists(u) return u == "player" or W.unitMap[u] ~= nil end
function UnitIsUnit(a, b) return a == b or (W.unitMap[a] == "PLAYER" and b == "player") end
function GetUnitName(u) local m = W.unitMap[u]; return m and m.name end
function UnitClass(u)
    if u == "player" then return "Paladin", W.playerClass end
    local m = W.unitMap[u]; if m then return m.class:sub(1, 1) .. m.class:sub(2):lower(), m.class end
end
function UnitIsConnected(u) local m = W.unitMap[u]; return m and m.online ~= false end
function IsInRaid() return W.raid end
function IsInGroup() return #W.party > 0 end
function GetNumGroupMembers() return #W.party + 1 end
function GetNumSubgroupMembers() return #W.party end
function GetRaidRosterInfo(i) return nil, nil, (i == #W.party + 1) and W.mySubgroup or 1 end
function InCombatLockdown() return W.inCombat end
function IsInInstance() if W.instance then return true, W.instance.type end return false, "none" end
function GetInstanceInfo() local i = W.instance or {}; return i.name, nil, nil, nil, nil, nil, nil, i.id end
function GetSpellInfo() return "Divine Intervention" end
UNKNOWNOBJECT = "Unknown"
RAID_CLASS_COLORS = setmetatable({}, { __index = function() return { r = 1, g = 1, b = 1 } end })
UISpecialFrames = {}
tinsert = table.insert
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) W.chat[#W.chat + 1] = m end }
C_Timer = { After = function(_, fn) W.timers[#W.timers + 1] = fn end }
local function runTimers() local t = W.timers; W.timers = {}; for _, fn in ipairs(t) do fn() end end
StaticPopupDialogs = {}
function StaticPopup_Show(which, text) W.popups[#W.popups + 1] = { which = which, text = text } end
function StaticPopup_Hide() end
SlashCmdList = {}
W.settingsOpened = {}
Settings = {
    RegisterCanvasLayoutCategory = function(frame, name) W.category = widget(); W.categoryName = name; return W.category end,
    RegisterAddOnCategory = function(cat) W.registered = cat end,
    OpenToCategory = function(id) W.settingsOpened[#W.settingsOpened + 1] = id end,
}
-- macros
function GetMacroIndexByName(name) for i, m in ipairs(W.macros) do if m.name == name then return i end end return 0 end
function GetNumMacros() return 0, #W.macros end
function CreateMacro(name, icon, body, perChar) W.macros[#W.macros + 1] = { name = name, body = body, perChar = perChar } end
function EditMacro(i, name, icon, body) W.macros[i].name, W.macros[i].body = name, body end
local eventFrame
function CreateFrame() local f = widget(); f.RegisterEvent = function() end; eventFrame = eventFrame or f; return f end
UIParent = widget()

local function setParty(list)
    W.party = list
    W.unitMap = {}
    for i, m in ipairs(list) do
        W.unitMap[(W.raid and "raid" or "party") .. i] = m
    end
    if W.raid then W.unitMap["raid" .. (#list + 1)] = "PLAYER" end
end
setParty({})

-- Load the addon -----------------------------------------------------------------
local ns = {}
assert(loadfile("DesignatedDivineIntervention/Core.lua"))("DesignatedDivineIntervention", ns)
assert(loadfile("DesignatedDivineIntervention/UI.lua"))("DesignatedDivineIntervention", ns)
assert(loadfile("DesignatedDivineIntervention/Options.lua"))("DesignatedDivineIntervention", ns)
local DDI = ns
local fire = function(event, ...) eventFrame.scripts.OnEvent(eventFrame, event, ...) end
fire("ADDON_LOADED", "DesignatedDivineIntervention")
fire("PLAYER_LOGIN")
check(DDI.enabled, "enabled for a Paladin")
check(DDI.db.macroName == "DDI" and DDI.db.onRoster and DDI.db.onInstance and DDI.db.askChange, "defaults")
check(SlashCmdList.DDI ~= nil and SLASH_DDI1 == "/ddi", "/ddi registered")
check(W.registered == W.category and W.categoryName == "Designated Divine Intervention", "settings page registered")

-- Settings page: /ddi opens it; defaults prompt on group/raid and instance changes
local S = DDI.UI.settings
SlashCmdList.DDI("")
check(#W.settingsOpened == 1 and W.settingsOpened[1] == 42, "/ddi opens the settings page")
check(S.onRoster.checked and S.onInstance.checked and S.askChange.checked, "prompt checkboxes on by default")
check(S.macroName.text == "DDI" and S.delayText.text == "3 s", "settings show macro name and delay")
S.onRoster:SetChecked(false); S.onRoster.scripts.OnClick(S.onRoster)
check(DDI.db.onRoster == false, "unticking group/raid prompt saves it")
S.onRoster:SetChecked(true); S.onRoster.scripts.OnClick(S.onRoster)
check(DDI.db.onRoster == true, "ticking it again")
S.onInstance:SetChecked(false); S.onInstance.scripts.OnClick(S.onInstance)
check(DDI.db.onInstance == false, "unticking instance prompt saves it")
S.onInstance:SetChecked(true); S.onInstance.scripts.OnClick(S.onInstance)
S.delayPlus.scripts.OnClick(); S.delayPlus.scripts.OnClick()
check(DDI.db.delay == 5 and S.delayText.text == "5 s", "delay + button")
S.delayMinus.scripts.OnClick(); S.delayMinus.scripts.OnClick()
check(DDI.db.delay == 3, "delay - button")
for _ = 1, 5 do S.delayMinus.scripts.OnClick() end
check(DDI.db.delay == 0, "delay floors at 0")
DDI.SetDelay(3)

local function lastPopup() return W.popups[#W.popups] end
local PRI = { name = "Holly", class = "PRIEST" }
local SHA = { name = "Tide", class = "SHAMAN" }
local DRU = { name = "Bark", class = "DRUID" }
local WAR = { name = "Tank", class = "WARRIOR" }

-- Decide (pure) ------------------------------------------------------------------
local present = function(set) return function(n) return set[n] == true end end
check(DDI.Decide({}, present({})) == "select", "no primary -> select")
local k, miss = DDI.Decide({ primary = "A", backup = "B", askChange = true }, present({ B = true }))
check(k == "missing" and miss[1] == "A" and #miss == 1, "primary absent -> missing")
k, miss = DDI.Decide({ primary = "A", backup = "B", askChange = true }, present({ A = true }))
check(k == "missing" and miss[1] == "B", "backup absent -> missing")
check(DDI.Decide({ primary = "A", askChange = true }, present({ A = true })) == "change", "valid -> change")
check(DDI.Decide({ primary = "A", askChange = false }, present({ A = true })) == nil, "askchange off -> no prompt")

-- Macro body ---------------------------------------------------------------------
check(DDI.MacroBody("Divine Intervention", "A", "B") ==
    "#showtooltip Divine Intervention\n/cast [@A,help,nodead] Divine Intervention; [@B,help,nodead] Divine Intervention",
    "macro: primary then backup")
check(DDI.MacroBody("Divine Intervention", "A-Realm", nil) ==
    "#showtooltip Divine Intervention\n/cast [@A-Realm,help,nodead] Divine Intervention", "macro: primary only")
check(DDI.MacroBody("Divine Intervention", nil, nil):find("/ddi set", 1, true) ~= nil, "macro: unset hint")

-- Roster flow: join a party with no designation -> "please select" ------------------
setParty({ PRI, WAR })
fire("GROUP_ROSTER_UPDATE")
check(#W.popups == 0, "prompt waits for the debounce")
fire("GROUP_ROSTER_UPDATE") -- same roster: no new timer
check(#W.timers == 1, "unchanged roster does not reschedule")
runTimers()
check(lastPopup() and lastPopup().which == "DDI_SELECT" and lastPopup().text == "Please select designated DI", "select prompt")

-- Candidates exclude non-res classes, sorted by class
setParty({ SHA, PRI, WAR, DRU })
local c = DDI.Candidates()
check(#c == 3 and c[1].name == "Bark" and c[2].name == "Holly" and c[3].name == "Tide", "candidates: res classes sorted by class")

-- Picker: open, pick, save -> macro created
DDI.UI.OpenSelector()
check(DDI.UI.SelectorShown(), "selector shown")
DDI.UI.Pick("primary", "Holly")
DDI.UI.Pick("backup", "Holly") -- moving Holly to backup clears primary
check(DDI.UI.selection.primary == nil and DDI.UI.selection.backup == "Holly", "same person can't be both")
DDI.UI.Pick("primary", "Tide")
DDI.UI.Pick("backup", "Bark")
check(DDI.UI.Save(), "save")
check(DDI.db.primary == "Tide" and DDI.db.backup == "Bark", "designation stored")
check(#W.macros == 1 and W.macros[1].name == "DDI" and W.macros[1].perChar, "per-character macro created")
check(S.primary.text == "Primary: Tide" and S.backup.text == "Backup: Bark", "settings page shows the designation")
check(W.macros[1].body:find("[@Tide,help,nodead] Divine Intervention; [@Bark,help,nodead]", 1, true), "macro body written")

-- Save needs a backup when more than one candidate
DDI.UI.OpenSelector()
DDI.UI.Pick("backup", "Bark") -- toggles Bark off
check(not DDI.UI.Save(), "save refused without backup")
DDI.UI.selection.backup = "Bark"; DDI.UI.Save()

-- Valid designation + roster change -> "change?" prompt
setParty({ SHA, PRI, DRU })
fire("GROUP_ROSTER_UPDATE"); runTimers()
check(lastPopup().which == "DDI_CHANGE" and lastPopup().text:find("Primary: Tide", 1, true), "change prompt")

-- Primary leaves -> "missing"
setParty({ PRI, DRU })
fire("GROUP_ROSTER_UPDATE"); runTimers()
check(lastPopup().which == "DDI_MISSING" and lastPopup().text:find("(Tide)", 1, true), "missing prompt names the absent DI")

-- Raid: being moved to another subgroup is a roster change
W.raid = true; setParty({ PRI, DRU, SHA })
fire("GROUP_ROSTER_UPDATE"); runTimers()
local n = #W.popups
W.mySubgroup = 3
fire("GROUP_ROSTER_UPDATE"); runTimers()
check(#W.popups == n + 1, "moved between raid groups -> prompt")

-- askchange off -> no prompt when valid
DDI.Slash("askchange off")
W.mySubgroup = 4; n = #W.popups
fire("GROUP_ROSTER_UPDATE"); runTimers()
check(#W.popups == n, "askchange off: valid designation, no prompt")
DDI.Slash("askchange on")

-- roster off
DDI.Slash("roster off"); W.mySubgroup = 5; n = #W.popups
fire("GROUP_ROSTER_UPDATE"); runTimers()
check(#W.popups == n, "roster off: no prompt")
DDI.Slash("roster on")

-- Entering an instance prompts; zoning inside the same one doesn't; re-entering does
n = #W.popups
W.instance = { type = "raid", id = 533, name = "Naxx" }
fire("PLAYER_ENTERING_WORLD", false, false); runTimers()
check(#W.popups == n + 1, "enter instance -> prompt")
fire("PLAYER_ENTERING_WORLD", false, false); runTimers()
check(#W.popups == n + 1, "same instance again -> no prompt")
W.instance = nil; fire("PLAYER_ENTERING_WORLD", false, false)
W.instance = { type = "raid", id = 533 }; fire("PLAYER_ENTERING_WORLD", false, false); runTimers()
check(#W.popups == n + 2, "re-enter instance -> prompt")
fire("PLAYER_ENTERING_WORLD", false, true); runTimers()
check(#W.popups == n + 2, "/reload -> no prompt")
DDI.Slash("instance off"); W.instance = { type = "party", id = 1 }
fire("PLAYER_ENTERING_WORLD", false, false); runTimers()
check(#W.popups == n + 2, "instance off: no prompt")

-- Combat: prompt and macro edits wait for PLAYER_REGEN_ENABLED
W.inCombat = true; n = #W.popups
DDI.Check("roster")
check(#W.popups == n, "no prompt in combat")
DDI.SetDesignation("Holly", "Bark")
check(W.macros[1].body:find("Tide", 1, true), "macro not edited in combat")
W.inCombat = false; fire("PLAYER_REGEN_ENABLED")
check(W.macros[1].body:find("[@Holly,", 1, true) and #W.popups == n + 1, "macro + prompt after combat")

-- Rename macro keeps one macro (through the settings edit box)
S.macroName:SetText("DivInt"); S.macroName.scripts.OnEnterPressed(S.macroName)
check(#W.macros == 1 and W.macros[1].name == "DivInt" and DDI.db.macroName == "DivInt", "macro renamed in place")
DDI.Slash("delay 5"); check(DDI.db.delay == 5, "delay set")
DDI.Slash("delay 99"); check(DDI.db.delay == 5, "delay out of range ignored")
S.macroName:SetText("bad\"name"); S.macroName.scripts.OnEnterPressed(S.macroName)
check(DDI.db.macroName == "DivInt" and S.macroName.text == "DivInt", "invalid macro name refused")
S.reset.scripts.OnClick(); check(DDI.db.delay == 3 and DDI.db.onInstance and DDI.db.primary == "Holly", "reset keeps designation")
S.clear.scripts.OnClick(); check(DDI.db.primary == nil and W.macros[1].body:find("/ddi set", 1, true), "clear")

-- No candidates: chat note instead of a popup
reset(); setParty({ WAR }); n = #W.popups
fire("GROUP_ROSTER_UPDATE"); runTimers()
check(#W.popups == n and W.chat[#W.chat]:find("no priest", 1, true), "no candidates -> chat note")

-- Leaving the group
setParty({}); fire("GROUP_ROSTER_UPDATE")
check(DDI.lastSig == nil, "left group resets roster")

-- Non-Paladin
W.playerClass = "MAGE"; fire("PLAYER_LOGIN")
DDI.Slash("set")
check(not DDI.enabled and W.chat[#W.chat]:find("Paladins only", 1, true), "non-Paladin disabled")
DDI.UI.RefreshSettings()
check(S.notice.shown and not S.controls.shown, "settings page shows Paladin-only notice")

print(("%d passed, %d failed"):format(passed, failures))
os.exit(failures == 0 and 0 or 1)
