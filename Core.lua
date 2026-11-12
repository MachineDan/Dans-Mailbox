-- Dan's Mailbox: core
-- Settings, a small module system, and knowing when you're at a mailbox.
--
-- Every feature is a module made with ns.NewModule(key, setting). A module can define
--   :OnLogin()      once, after settings are loaded
--   :OnMailOpen()   when you open a mailbox
--   :OnMailClose()  when you leave it
--   :Apply()        whenever its setting changes (and at login)
-- and read its on/off setting with :IsEnabled().
local _, ns = ...

ns.TITLE = "Dan's Mailbox"
ns.modules = {}
ns.atMailbox = false

-- Settings names used by 1.0.0, moved to their current names on login.
local RENAMED = {
    select = "batch",
    ctrlReturn = "quickReturn",
    rake = "goldTally",
    wire = "goldSubject",
    tradeBlock = "blockTrades",
    tradeBlockActive = "tradesBlockedByUs",
}

function ns.Print(msg)
    print("|cff00ccffDan's Mailbox:|r " .. msg)
end

function ns.MoneyText(copper)
    if GetMoneyString then return GetMoneyString(copper, true) end
    if GetCoinTextureString then return GetCoinTextureString(copper) end
    return tostring(copper)
end

-- WoW Forever characters have a first name and a surname ("Healy Dan").
-- UnitName("player") returns them separately, but mail needs the full name.
function ns.PlayerFullName()
    local name, surname = UnitName("player")
    if name and surname and surname ~= "" then
        local consts = Constants and Constants.CharacterNameSeparatorConsts
        return name .. (consts and consts.CHARACTERNAME_SURNAME_SEPARATOR or " ") .. surname
    end
    return name
end

local Module = {}
Module.__index = Module

function Module:IsEnabled()
    return ns.db ~= nil and ns.db[self.key] == true
end

-- setting = { label = ..., desc = ..., default = true }, or nil for modules without an option
function ns.NewModule(key, setting)
    local module = setmetatable({ key = key, setting = setting }, Module)
    if setting and setting.default == nil then setting.default = true end
    ns.modules[#ns.modules + 1] = module
    return module
end

function ns.CallModules(method)
    for _, module in ipairs(ns.modules) do
        if module[method] then
            local ok, err = pcall(module[method], module)
            if not ok then geterrorhandler()(err) end
        end
    end
end

function ns.ResetSettings()
    for _, module in ipairs(ns.modules) do
        if module.setting then ns.db[module.key] = module.setting.default end
    end
    ns.CallModules("Apply")
end

function ns.LoadSettings()
    local db = type(DansMailboxDB) == "table" and DansMailboxDB or {}
    DansMailboxDB = db
    for old, new in pairs(RENAMED) do
        if db[old] ~= nil then
            if db[new] == nil then db[new] = db[old] end
            db[old] = nil
        end
    end
    for _, module in ipairs(ns.modules) do
        if module.setting and db[module.key] == nil then db[module.key] = module.setting.default end
    end
    db.alts = db.alts or {}
    db.recent = db.recent or {}
    ns.db = db
end

local function SetAtMailbox(open)
    if ns.atMailbox == open then return end
    ns.atMailbox = open
    ns.CallModules(open and "OnMailOpen" or "OnMailClose")
end

-- Newer clients report the mailbox through the interaction manager; older ones
-- only send MAIL_SHOW / MAIL_CLOSED. Listening to both is harmless.
local MAIL_PANE = Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.MailInfo

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("MAIL_SHOW")
events:RegisterEvent("MAIL_CLOSED")
if MAIL_PANE then
    events:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW")
    events:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE")
end
events:SetScript("OnEvent", function(_, event, pane)
    if event == "PLAYER_LOGIN" then
        ns.LoadSettings()
        ns.CallModules("OnLogin")
        ns.CallModules("Apply")
    elseif event == "MAIL_SHOW" then
        SetAtMailbox(true)
    elseif event == "MAIL_CLOSED" then
        SetAtMailbox(false)
    elseif pane == MAIL_PANE then
        SetAtMailbox(event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW")
    end
end)
