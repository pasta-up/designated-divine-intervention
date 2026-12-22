-- Designated Divine Intervention: the three prompts and the primary/backup picker. Details: DETAILS.md
local _, DDI = ...
local UI = {}
DDI.UI = UI

local ROW_H, VISIBLE_ROWS, WIDTH = 22, 10, 380

-- Prompts ----------------------------------------------------------------------

local PROMPTS = { select = "DDI_SELECT", missing = "DDI_MISSING", change = "DDI_CHANGE" }

local function popup(button1, button2)
    return {
        text = "%s", button1 = button1, button2 = button2,
        OnAccept = function() UI.OpenSelector() end,
        timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    }
end
StaticPopupDialogs.DDI_SELECT = popup("Select", "Later")
StaticPopupDialogs.DDI_MISSING = popup("Select", "Later")
StaticPopupDialogs.DDI_CHANGE = popup("Change", "Keep")

function UI.PromptText(kind, missing, db)
    if kind == "select" then
        return "Please select designated DI"
    elseif kind == "missing" then
        return ("Your designated DI (%s) is not in your group or raid.\nPlease select a new designated DI.")
            :format(table.concat(missing, ", "))
    end
    return ("Do you want to change your designated DI?\nPrimary: %s\nBackup: %s")
        :format(db.primary or "none", db.backup or "none")
end

function UI.HidePrompts()
    for _, which in pairs(PROMPTS) do StaticPopup_Hide(which) end
end

function UI.ShowPrompt(kind, missing)
    UI.HidePrompts()
    StaticPopup_Show(PROMPTS[kind], UI.PromptText(kind, missing or {}, DDI.db))
end

-- Picker -----------------------------------------------------------------------

UI.selection = { primary = nil, backup = nil }

local frame, content, emptyText, summary, rows = nil, nil, nil, nil, {}

local function setColor(fs, member)
    if not member.online then fs:SetTextColor(0.5, 0.5, 0.5) return end
    local c = (CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS or {})[member.class]
    if c then fs:SetTextColor(c.r, c.g, c.b) else fs:SetTextColor(1, 1, 1) end
end

-- Radio behaviour across two columns: one primary, one backup, never the same person.
function UI.Pick(role, name)
    local sel = UI.selection
    if role == "primary" then
        sel.primary = (sel.primary ~= name) and name or nil
        if sel.backup == name then sel.backup = nil end
    else
        sel.backup = (sel.backup ~= name) and name or nil
        if sel.primary == name then sel.primary = nil end
    end
    UI.RefreshChecks()
end

function UI.RefreshChecks()
    local sel = UI.selection
    for _, row in ipairs(rows) do
        if row:IsShown() and row.member then
            row.primary:SetChecked(sel.primary == row.member.name)
            row.backup:SetChecked(sel.backup == row.member.name)
        end
    end
    if summary then
        summary:SetText(("Primary: %s   Backup: %s"):format(sel.primary or "-", sel.backup or "-"))
    end
end

local function makeRow(i)
    local row = CreateFrame("Frame", nil, content)
    row:SetSize(WIDTH - 50, ROW_H)
    row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.name:SetPoint("LEFT", 6, 0)
    row.name:SetWidth(150)
    row.name:SetJustifyH("LEFT")
    row.class = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.class:SetPoint("LEFT", 160, 0)
    row.primary = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
    row.primary:SetSize(ROW_H, ROW_H)
    row.primary:SetPoint("LEFT", 238, 0)
    row.primary:SetScript("OnClick", function() UI.Pick("primary", row.member.name) end)
    row.backup = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
    row.backup:SetSize(ROW_H, ROW_H)
    row.backup:SetPoint("LEFT", 290, 0)
    row.backup:SetScript("OnClick", function() UI.Pick("backup", row.member.name) end)
    rows[i] = row
    return row
end

local function button(text, w, ...)
    local b = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    b:SetSize(w, 22)
    b:SetPoint(...)
    b:SetText(text)
    return b
end

function UI.Save()
    local sel, n = UI.selection, #UI.candidates
    if not sel.primary then DDI.Print("pick a primary.") return false end
    if n > 1 and not sel.backup then DDI.Print("pick a backup.") return false end
    DDI.SetDesignation(sel.primary, sel.backup)
    frame:Hide()
    return true
end

local function build()
    frame = CreateFrame("Frame", "DDISelector", UIParent, "BasicFrameTemplateWithInset")
    frame:SetSize(WIDTH, 130 + ROW_H * VISIBLE_ROWS)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    tinsert(UISpecialFrames, "DDISelector") -- Escape closes it

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title:SetPoint("TOP", 0, -5)
    title:SetText("Designated Divine Intervention")

    local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hint:SetPoint("TOPLEFT", 16, -32)
    hint:SetText("Group members who can resurrect:")
    for label, x in pairs({ Primary = 236, Backup = 290 }) do
        local h = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        h:SetPoint("TOPLEFT", 10 + x, -50)
        h:SetText(label)
    end

    local scroll = CreateFrame("ScrollFrame", "DDISelectorScroll", frame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 10, -66)
    scroll:SetPoint("BOTTOMRIGHT", -32, 64)
    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(WIDTH - 50, ROW_H)
    scroll:SetScrollChild(content)

    emptyText = frame:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    emptyText:SetPoint("TOP", 0, -90)
    emptyText:SetText("No priests, paladins, shamans or druids in your group.")

    summary = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    summary:SetPoint("BOTTOMLEFT", 16, 42)

    button("Save", 90, "BOTTOMRIGHT", -12, 12):SetScript("OnClick", function() UI.Save() end)
    button("Cancel", 90, "BOTTOMRIGHT", -108, 12):SetScript("OnClick", function() frame:Hide() end)
    button("Clear", 90, "BOTTOMLEFT", 12, 12):SetScript("OnClick", function()
        DDI.SetDesignation(nil, nil)
        frame:Hide()
    end)
end

function UI.SelectorShown()
    return frame ~= nil and frame:IsShown() and true or false
end

function UI.RefreshSelector()
    if not frame then return end
    UI.candidates = DDI.Candidates()
    local present = {}
    for i, m in ipairs(UI.candidates) do
        present[m.name] = true
        local row = rows[i] or makeRow(i)
        row.member = m
        row.name:SetText(m.name .. (m.online and "" or " (offline)"))
        setColor(row.name, m)
        row.class:SetText(m.className)
        row:Show()
    end
    for i = #UI.candidates + 1, #rows do rows[i]:Hide(); rows[i].member = nil end
    content:SetHeight(math.max(1, #UI.candidates) * ROW_H)
    if #UI.candidates == 0 then emptyText:Show() else emptyText:Hide() end
    local sel = UI.selection
    if sel.primary and not present[sel.primary] then sel.primary = nil end
    if sel.backup and not present[sel.backup] then sel.backup = nil end
    UI.RefreshChecks()
end

function UI.OpenSelector()
    if not frame then build() end
    UI.HidePrompts()
    UI.selection.primary, UI.selection.backup = DDI.db.primary, DDI.db.backup
    frame:Show()
    UI.RefreshSelector()
end
