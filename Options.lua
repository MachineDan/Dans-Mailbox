-- Dan's Mailbox: options page (Esc > Options > AddOns) and slash commands
-- The page lists every module that has a setting, in load order.
local _, ns = ...

local Options = ns.NewModule("options")
local panel
local checks = {}

local function Refresh()
    for key, check in pairs(checks) do check:SetChecked(ns.db[key] == true) end
end

local function AddCheck(module, y)
    local check = CreateFrame("CheckButton", "DansMailboxOpt_" .. module.key, panel, "UICheckButtonTemplate")
    check:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, y)
    local label = check.Text or _G[check:GetName() .. "Text"]
    label:SetFontObject("GameFontNormal")
    label:SetText(module.setting.label)

    local desc = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    desc:SetPoint("TOPLEFT", check, "BOTTOMLEFT", 28, -2)
    desc:SetPoint("RIGHT", panel, "RIGHT", -20, 0)
    desc:SetJustifyH("LEFT")
    desc:SetTextColor(0.72, 0.72, 0.72)
    desc:SetText(module.setting.desc)

    check:SetScript("OnClick", function(self)
        ns.db[module.key] = self:GetChecked() and true or false
        if module.Apply then module:Apply() end
    end)
    checks[module.key] = check
end

local function Reset()
    ns.ResetSettings()
    Refresh()
    ns.Print("All settings reset to defaults.")
end

function Options:OnLogin()
    panel = CreateFrame("Frame", "DansMailboxOptionsPanel", UIParent)
    panel.name = ns.TITLE

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(ns.TITLE)

    local intro = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    intro:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    intro:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    intro:SetJustifyH("LEFT")
    intro:SetText("Mailbox helpers. Each one can be turned off on its own.")

    local y = -70
    for _, module in ipairs(ns.modules) do
        if module.setting then
            AddCheck(module, y)
            y = y - 62
        end
    end

    local defaults = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    defaults:SetSize(120, 24)
    defaults:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, y - 10)
    defaults:SetText("Defaults")
    defaults:SetScript("OnClick", Reset)

    panel:SetScript("OnShow", Refresh)

    if Settings and Settings.RegisterCanvasLayoutCategory then
        panel.category = Settings.RegisterCanvasLayoutCategory(panel, ns.TITLE)
        Settings.RegisterAddOnCategory(panel.category)
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end
end

-- The game doesn't let addons open the Options window in combat (and the
-- error can't be caught), so say so instead.
local function OpenOptions()
    if InCombatLockdown() then
        ns.Print("Can't open the options during combat. Try again when combat ends.")
    elseif panel.category and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(panel.category:GetID())
    elseif InterfaceOptionsFrame_OpenToCategory then
        InterfaceOptionsFrame_OpenToCategory(panel)
        InterfaceOptionsFrame_OpenToCategory(panel) -- the first call only opens the window
    end
end

local function OnOff(on)
    return on and "|cff00ff00on|r" or "|cffff0000off|r"
end

SLASH_DANSMAILBOX1 = "/dmb"
SLASH_DANSMAILBOX2 = "/dansmailbox"
SlashCmdList.DANSMAILBOX = function(msg)
    local cmd = strtrim((msg or ""):lower())
    if cmd == "" or cmd == "options" or cmd == "config" then
        OpenOptions()
    elseif cmd == "status" then
        for _, module in ipairs(ns.modules) do
            if module.setting then ns.Print(module.setting.label .. ": " .. OnOff(module:IsEnabled())) end
        end
    elseif cmd == "reset" then
        Reset()
    else
        ns.Print("Commands: |cffffd100/dmb|r options, |cffffd100/dmb status|r, |cffffd100/dmb reset|r")
    end
end
