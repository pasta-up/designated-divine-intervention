-- Designated Divine Intervention: the settings page (Esc > Options > AddOns, or /ddi). Details: DETAILS.md
local _, DDI = ...
local UI = DDI.UI

local panel = CreateFrame("Frame", "DDISettingsPanel")
panel.name = "Designated Divine Intervention"
local W = {} -- widgets, also used by the tests
UI.settings = W

local function label(parent, text, font, ...)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
    fs:SetPoint(...)
    fs:SetJustifyH("LEFT")
    fs:SetText(text)
    return fs
end

local function button(parent, text, w, ...)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w, 22)
    b:SetPoint(...)
    b:SetText(text)
    return b
end

local function checkbox(parent, key, text, desc, y)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(26, 26)
    cb:SetPoint("TOPLEFT", 16, y)
    label(cb, text, "GameFontHighlight", "LEFT", cb, "RIGHT", 4, 1)
    label(parent, desc, "GameFontNormalSmall", "TOPLEFT", 48, y - 22)
    cb:SetScript("OnClick", function(self) DDI.SetOption(key, self:GetChecked()) end)
    return cb
end

local function build()
    label(panel, "Designated Divine Intervention", "GameFontNormalLarge", "TOPLEFT", 16, -16)
    W.notice = label(panel, "Divine Intervention is a Paladin spell: this addon only works on Paladins.",
        "GameFontRed", "TOPLEFT", 16, -44)

    local c = CreateFrame("Frame", nil, panel)
    c:SetAllPoints()
    W.controls = c

    -- Designation
    label(c, "Designated DI", "GameFontNormal", "TOPLEFT", 16, -48)
    W.primary = label(c, "", "GameFontHighlight", "TOPLEFT", 24, -70)
    W.backup = label(c, "", "GameFontHighlight", "TOPLEFT", 24, -88)
    W.choose = button(c, "Choose designated DI...", 180, "TOPLEFT", 20, -110)
    W.choose:SetScript("OnClick", function() UI.OpenSelector() end)
    W.clear = button(c, "Clear", 90, "LEFT", W.choose, "RIGHT", 8, 0)
    W.clear:SetScript("OnClick", function() DDI.SetDesignation(nil, nil) end)
    W.check = button(c, "Check now", 110, "LEFT", W.clear, "RIGHT", 8, 0)
    W.check:SetScript("OnClick", function()
        if IsInGroup() then DDI.Check("manual") else DDI.Print("you are not in a group.") end
    end)

    -- Prompts
    label(c, "Prompts", "GameFontNormal", "TOPLEFT", 16, -150)
    W.onRoster = checkbox(c, "onRoster", "Prompt when my group or raid changes",
        "Members join or leave, or I am moved to another raid group.", -168)
    W.onInstance = checkbox(c, "onInstance", "Prompt when I enter an instance",
        "Entering a dungeon or raid.", -214)
    W.askChange = checkbox(c, "askChange", "Ask to change even when my designated DI is in the group",
        "Off: only prompt when none is set or one has left.", -260)

    label(c, "Wait before prompting:", "GameFontHighlight", "TOPLEFT", 24, -316)
    W.delayMinus = button(c, "-", 26, "TOPLEFT", 180, -312)
    W.delayText = label(c, "", "GameFontHighlight", "LEFT", W.delayMinus, "RIGHT", 10, 0)
    W.delayPlus = button(c, "+", 26, "LEFT", W.delayMinus, "RIGHT", 50, 0)
    W.delayMinus:SetScript("OnClick", function() DDI.SetDelay(math.max(0, DDI.db.delay - 1)) end)
    W.delayPlus:SetScript("OnClick", function() DDI.SetDelay(math.min(30, DDI.db.delay + 1)) end)

    -- Macro
    label(c, "Macro", "GameFontNormal", "TOPLEFT", 16, -352)
    label(c, "Name:", "GameFontHighlight", "TOPLEFT", 24, -376)
    W.macroName = CreateFrame("EditBox", nil, c, "InputBoxTemplate")
    W.macroName:SetSize(140, 22)
    W.macroName:SetPoint("TOPLEFT", 74, -371)
    W.macroName:SetAutoFocus(false)
    W.macroName:SetMaxLetters(16)
    W.macroName:SetScript("OnEnterPressed", function(self)
        DDI.RenameMacro(self:GetText())
        self:ClearFocus()
    end)
    W.macroName:SetScript("OnEscapePressed", function(self)
        self:SetText(DDI.db.macroName)
        self:ClearFocus()
    end)
    W.rewrite = button(c, "Write macro", 110, "TOPLEFT", 230, -371)
    W.rewrite:SetScript("OnClick", function()
        if W.macroName:GetText() ~= DDI.db.macroName then DDI.RenameMacro(W.macroName:GetText()) end
        if DDI.WriteMacro() then DDI.Print("macro '" .. DDI.db.macroName .. "' written.") end
    end)
    label(c, "Press Enter to rename. Drag the macro to a bar from /macro.", "GameFontNormalSmall", "TOPLEFT", 24, -400)

    W.reset = button(c, "Reset options", 120, "TOPLEFT", 16, -436)
    W.reset:SetScript("OnClick", function() DDI.ResetOptions() end)
end

function UI.RefreshSettings()
    if not DDI.db then return end
    local db = DDI.db
    if DDI.enabled == false then W.controls:Hide(); W.notice:Show() return end
    W.controls:Show(); W.notice:Hide()
    local function who(n)
        if not n then return "none" end
        return n .. ((IsInGroup() and not DDI.IsPresent(n)) and " |cff999999(not in group)|r" or "")
    end
    W.primary:SetText("Primary: " .. who(db.primary))
    W.backup:SetText("Backup: " .. who(db.backup))
    W.onRoster:SetChecked(db.onRoster)
    W.onInstance:SetChecked(db.onInstance)
    W.askChange:SetChecked(db.askChange)
    W.delayText:SetText(db.delay .. " s")
    if not W.macroName:HasFocus() then W.macroName:SetText(db.macroName) end
end

build()
panel:SetScript("OnShow", UI.RefreshSettings)

if Settings and Settings.RegisterCanvasLayoutCategory then
    UI.category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
    Settings.RegisterAddOnCategory(UI.category)
elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(panel)
end

function UI.OpenSettings()
    if UI.category and Settings.OpenToCategory then
        Settings.OpenToCategory(UI.category:GetID())
    elseif InterfaceOptionsFrame_OpenToCategory then
        InterfaceOptionsFrame_OpenToCategory(panel)
        InterfaceOptionsFrame_OpenToCategory(panel) -- the first call can land on the wrong page
    end
    UI.RefreshSettings()
end
UI.settingsPanel = panel
