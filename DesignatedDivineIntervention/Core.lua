-- Designated Divine Intervention: saved options, group tracking, prompt decisions, the macro and /ddi. Details: DETAILS.md
local ADDON, DDI = ...
DDI.name = ADDON

DDI.DI_SPELL_ID = 19752
DDI.MACRO_ICON = "INV_MISC_QUESTIONMARK" -- #showtooltip replaces it with the spell icon
DDI.RES_CLASSES = { PRIEST = true, PALADIN = true, SHAMAN = true, DRUID = true }
DDI.DEFAULTS = {
    macroName = "DDI",
    onRoster = true,   -- prompt when members change or I move subgroup
    onInstance = true, -- prompt when I enter a dungeon/raid instance
    askChange = true,  -- also ask "change?" when the designation is still valid
    delay = 3,         -- seconds of roster quiet before prompting
}
-- db.primary / db.backup hold "Name" or "Name-Realm" (GetUnitName(unit, true)).

function DDI.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cfff58cbaDDI|r: " .. tostring(msg))
end

function DDI.InitDB()
    DDI_CharDB = DDI_CharDB or {}
    for k, v in pairs(DDI.DEFAULTS) do
        if DDI_CharDB[k] == nil then DDI_CharDB[k] = v end
    end
    DDI.db = DDI_CharDB
    return DDI.db
end

function DDI.SpellName()
    local name
    if C_Spell and C_Spell.GetSpellName then name = C_Spell.GetSpellName(DDI.DI_SPELL_ID) end
    if not name and GetSpellInfo then name = GetSpellInfo(DDI.DI_SPELL_ID) end
    return name or "Divine Intervention"
end

-- Group ----------------------------------------------------------------------

function DDI.GroupUnits()
    local units = {}
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do units[#units + 1] = "raid" .. i end
    elseif IsInGroup() then
        for i = 1, GetNumSubgroupMembers() do units[#units + 1] = "party" .. i end
    end
    return units
end

-- Other group members (never the player: DI can't target yourself).
function DDI.Members()
    local list = {}
    for _, unit in ipairs(DDI.GroupUnits()) do
        if UnitExists(unit) and not UnitIsUnit(unit, "player") then
            local name = GetUnitName(unit, true)
            local className, class = UnitClass(unit)
            if name and name ~= UNKNOWNOBJECT then
                list[#list + 1] = {
                    unit = unit, name = name, class = class, className = className or class,
                    online = UnitIsConnected(unit) and true or false,
                }
            end
        end
    end
    return list
end

function DDI.Candidates()
    local list = {}
    for _, m in ipairs(DDI.Members()) do
        if DDI.RES_CLASSES[m.class] then list[#list + 1] = m end
    end
    table.sort(list, function(a, b)
        if a.className ~= b.className then return a.className < b.className end
        return a.name < b.name
    end)
    return list
end

function DDI.IsPresent(name)
    if not name then return false end
    for _, m in ipairs(DDI.Members()) do
        if m.name == name then return true end
    end
    return false
end

function DDI.MySubgroup()
    if not IsInRaid() then return 0 end
    for i = 1, GetNumGroupMembers() do
        if UnitIsUnit("raid" .. i, "player") then
            local _, _, subgroup = GetRaidRosterInfo(i)
            return subgroup or 0
        end
    end
    return 0
end

-- Changes when members join/leave or when I am moved to another raid subgroup.
function DDI.RosterSignature()
    if not IsInGroup() then return nil end
    local names = {}
    for _, m in ipairs(DDI.Members()) do names[#names + 1] = m.name end
    table.sort(names)
    return (IsInRaid() and "raid" or "party") .. ":" .. DDI.MySubgroup() .. ":" .. table.concat(names, ",")
end

-- Decision ---------------------------------------------------------------------

-- Returns "select" | "missing" | "change" | nil, plus the list of absent designated names.
function DDI.Decide(db, isPresent)
    if not db.primary then return "select", {} end
    local missing = {}
    if not isPresent(db.primary) then missing[#missing + 1] = db.primary end
    if db.backup and not isPresent(db.backup) then missing[#missing + 1] = db.backup end
    if #missing > 0 then return "missing", missing end
    if db.askChange then return "change", {} end
    return nil, {}
end

function DDI.Check(reason)
    if not DDI.enabled or not IsInGroup() then return end
    if InCombatLockdown() then
        DDI.pendingCheck = reason or DDI.pendingCheck or "combat"
        return
    end
    DDI.pendingCheck = nil
    if DDI.UI and DDI.UI.SelectorShown() then
        DDI.UI.RefreshSelector()
        return
    end
    local kind, missing = DDI.Decide(DDI.db, DDI.IsPresent)
    if not kind then return end
    if kind ~= "change" and #DDI.Candidates() == 0 then
        if DDI.lastNoCandidates ~= DDI.lastSig then
            DDI.lastNoCandidates = DDI.lastSig
            DDI.Print("no priest, paladin, shaman or druid in your group to designate.")
        end
        return
    end
    DDI.lastKind = kind
    if DDI.UI then DDI.UI.ShowPrompt(kind, missing) end
end

-- Debounced: bursts of roster events (raid forming, instance zone-in) give one prompt.
function DDI.Schedule(reason)
    DDI.token = (DDI.token or 0) + 1
    local token = DDI.token
    C_Timer.After(DDI.db.delay or 3, function()
        if token == DDI.token then DDI.Check(reason) end
    end)
end

local function refreshSettings()
    if DDI.UI and DDI.UI.RefreshSettings then DDI.UI.RefreshSettings() end
end

-- Macro ------------------------------------------------------------------------

function DDI.MacroBody(spell, primary, backup)
    local clauses = {}
    if primary then clauses[#clauses + 1] = "[@" .. primary .. ",help,nodead] " .. spell end
    if backup then clauses[#clauses + 1] = "[@" .. backup .. ",help,nodead] " .. spell end
    local body = "#showtooltip " .. spell .. "\n"
    if #clauses == 0 then
        return body .. "/run DEFAULT_CHAT_FRAME:AddMessage(\"DDI: no designated DI set, type /ddi set\")"
    end
    return body .. "/cast " .. table.concat(clauses, "; ")
end

-- Macros can't be created or edited in combat: queued until PLAYER_REGEN_ENABLED.
function DDI.WriteMacro(oldName)
    if InCombatLockdown() then
        DDI.pendingMacro = oldName or DDI.pendingMacro or true
        DDI.Print("in combat, the macro will be updated when combat ends.")
        return false
    end
    DDI.pendingMacro = nil
    local name = DDI.db.macroName
    local body = DDI.MacroBody(DDI.SpellName(), DDI.db.primary, DDI.db.backup)
    local index = GetMacroIndexByName(type(oldName) == "string" and oldName or name)
    if (not index or index == 0) and type(oldName) == "string" then index = GetMacroIndexByName(name) end
    if index and index > 0 then
        EditMacro(index, name, DDI.MACRO_ICON, body)
        return true
    end
    local numAccount, numChar = GetNumMacros()
    local perChar = (numChar or 0) < (MAX_CHARACTER_MACROS or 18)
    if not perChar and (numAccount or 0) >= (MAX_ACCOUNT_MACROS or 120) then
        DDI.Print("no free macro slot: delete a macro, then type /ddi macro")
        return false
    end
    CreateMacro(name, DDI.MACRO_ICON, body, perChar)
    DDI.Print(("created macro '%s' (%s macros): drag it to a bar from /macro."):format(name, perChar and "character" or "general"))
    return true
end

function DDI.SetDesignation(primary, backup)
    if backup == primary then backup = nil end
    DDI.db.primary, DDI.db.backup = primary, backup
    DDI.WriteMacro()
    refreshSettings()
    DDI.Print(("designated DI: primary %s, backup %s"):format(primary or "none", backup or "none"))
end

-- Options (shared by the settings page and /ddi) ----------------------------------

DDI.TOGGLES = { roster = "onRoster", instance = "onInstance", askchange = "askChange" }

function DDI.SetOption(key, value)
    DDI.db[key] = value and true or false
    refreshSettings()
end

function DDI.SetDelay(n)
    n = tonumber(n)
    if not n or n < 0 or n > 30 then return false end
    DDI.db.delay = math.floor(n + 0.5)
    refreshSettings()
    return true
end

function DDI.RenameMacro(name)
    name = (name or ""):match("^%s*(.-)%s*$")
    if name == "" or #name > 16 or name:find("[\"\\]") then
        DDI.Print("macro name must be 1-16 characters, without quotes or backslashes.")
        refreshSettings()
        return false
    end
    if name == DDI.db.macroName then return true end
    local old = DDI.db.macroName
    DDI.db.macroName = name
    refreshSettings()
    if DDI.WriteMacro(old) then DDI.Print("macro renamed to '" .. name .. "'.") end
    return true
end

function DDI.ResetOptions()
    for k, v in pairs(DDI.DEFAULTS) do if k ~= "macroName" then DDI.db[k] = v end end
    DDI.Print("options reset.")
    refreshSettings()
end

-- /ddi -------------------------------------------------------------------------

local function onOff(v) return v and "on" or "off" end

function DDI.Status()
    local db = DDI.db
    local function who(n)
        if not n then return "none" end
        return n .. ((IsInGroup() and not DDI.IsPresent(n)) and " (not in group)" or "")
    end
    DDI.Print(("primary %s, backup %s, macro '%s'"):format(who(db.primary), who(db.backup), db.macroName))
    DDI.Print(("prompts: roster %s, instance %s, askchange %s, delay %ss"):format(
        onOff(db.onRoster), onOff(db.onInstance), onOff(db.askChange), db.delay))
end

local HELP = {
    "/ddi - open the settings page",
    "/ddi set - pick primary and backup",
    "/ddi check - run the prompt now",
    "/ddi status - show the designation and options in chat",
    "Shortcuts: /ddi clear, roster|instance|askchange on|off, delay <0-30>, macro [name], reset",
}

function DDI.Slash(msg)
    local cmd, arg = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = cmd:lower()
    if not DDI.enabled then
        DDI.Print("this addon is for Paladins only (Divine Intervention).")
        return
    end
    local db = DDI.db
    if cmd == "" or cmd == "config" or cmd == "settings" or cmd == "options" then
        DDI.UI.OpenSettings()
    elseif cmd == "help" then
        for _, line in ipairs(HELP) do DDI.Print(line) end
    elseif cmd == "status" then
        DDI.Status()
    elseif cmd == "set" or cmd == "select" or cmd == "change" then
        DDI.UI.OpenSelector()
    elseif cmd == "check" then
        if not IsInGroup() then DDI.Print("you are not in a group.") else DDI.Check("manual") end
    elseif cmd == "clear" then
        DDI.SetDesignation(nil, nil)
    elseif DDI.TOGGLES[cmd] then
        local key, a = DDI.TOGGLES[cmd], arg:lower()
        if a == "on" then DDI.SetOption(key, true) elseif a == "off" then DDI.SetOption(key, false)
        elseif a == "" then DDI.SetOption(key, not db[key])
        else DDI.Print("usage: /ddi " .. cmd .. " on|off") return end
        DDI.Print(cmd .. " " .. onOff(db[key]))
    elseif cmd == "delay" then
        if DDI.SetDelay(arg) then DDI.Print("delay " .. db.delay .. "s") else DDI.Print("usage: /ddi delay <0-30>") end
    elseif cmd == "macro" then
        if arg == "" then
            if DDI.WriteMacro() then DDI.Print("macro '" .. db.macroName .. "' written.") end
        else
            DDI.RenameMacro(arg)
        end
    elseif cmd == "reset" then
        DDI.ResetOptions()
    else
        DDI.Print("unknown command '" .. cmd .. "', type /ddi help.")
    end
end

SLASH_DDI1 = "/ddi"
SlashCmdList.DDI = function(msg) DDI.Slash(msg) end

-- Events -----------------------------------------------------------------------

function DDI.OnRoster()
    local sig = DDI.RosterSignature()
    if not sig then
        DDI.lastSig = nil
        if DDI.UI then DDI.UI.HidePrompts() end
        return
    end
    if DDI.UI and DDI.UI.SelectorShown() then DDI.UI.RefreshSelector() end
    if sig == DDI.lastSig then return end
    DDI.lastSig = sig
    if DDI.enabled and DDI.db.onRoster then DDI.Schedule("roster") end
end

function DDI.CurrentInstance()
    local inInstance, instanceType = IsInInstance()
    if not inInstance or (instanceType ~= "party" and instanceType ~= "raid") then return nil end
    local name, _, _, _, _, _, _, instanceID = GetInstanceInfo()
    return instanceID or name
end

function DDI.OnEnteringWorld(isInitialLogin, isReload)
    local instance = DDI.CurrentInstance()
    if isReload then
        -- don't nag after /reload: remember where we are and who is here
        DDI.lastInstance = instance
        DDI.lastSig = DDI.RosterSignature()
        return
    end
    local entered = instance and instance ~= DDI.lastInstance
    DDI.lastInstance = instance
    if entered and DDI.enabled and DDI.db.onInstance then DDI.Schedule("instance") end
end

local events = CreateFrame("Frame")
DDI.events = events
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("GROUP_ROSTER_UPDATE")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        if ... == ADDON then DDI.InitDB() end
    elseif event == "PLAYER_LOGIN" then
        local _, class = UnitClass("player")
        DDI.enabled = class == "PALADIN"
    elseif event == "PLAYER_ENTERING_WORLD" then
        DDI.OnEnteringWorld(...)
    elseif event == "GROUP_ROSTER_UPDATE" then
        DDI.OnRoster()
    elseif event == "PLAYER_REGEN_ENABLED" then
        if DDI.pendingMacro then DDI.WriteMacro(DDI.pendingMacro) end
        if DDI.pendingCheck then DDI.Check(DDI.pendingCheck) end
    end
end)
