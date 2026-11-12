-- Dan's Mailbox: contacts
-- A button next to the To: field listing your alts first (so mailing yourself
-- is two clicks), then people you mailed recently, friends and guild mates.
local _, ns = ...

local MAX_RECENT = 10
local MENU_HEIGHT = 400 -- long friend and guild lists scroll past this

local Contacts = ns.NewModule("contacts", {
    label = "Contacts button",
    desc = "A button next to the To: field listing your alts, people you mailed recently, friends and guild.",
})

local button
local sendingTo -- recipient of the mail being sent, saved once the game confirms it

local function Grey(text)
    return GRAY_FONT_COLOR:WrapTextInColorCode(text)
end

local function ClassColored(text, classFile)
    local color = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
    return (color and color.WrapTextInColorCode) and color:WrapTextInColorCode(text) or text
end

local function ByName(a, b) return a.name < b.name end

---------------------------------------------------------------------------
-- Saved lists
---------------------------------------------------------------------------
-- Recent recipients are kept per realm and faction: you can only mail your own side.
local function RecentKey()
    return (GetRealmName() or "?") .. "|" .. (UnitFactionGroup("player") or "?")
end

local function SaveAlt(name, realm, faction, classFile, level)
    ns.db.alts[name .. "|" .. realm] = { name = name, realm = realm, faction = faction, class = classFile, level = level }
end

local function RememberThisCharacter()
    local name, realm, faction = ns.PlayerFullName(), GetRealmName(), UnitFactionGroup("player")
    if name and realm and faction then
        SaveAlt(name, realm, faction, select(2, UnitClass("player")), UnitLevel("player"))
    end
end

-- One-time import of the alts Postal knew about, so characters you haven't
-- logged into since switching addons still show up. Postal stores them as
-- "name|realm|faction|level|class" strings.
local function ImportPostalAlts()
    if ns.db.importedPostal then return end
    local postal = rawget(_G, "Postal3DB")
    local book = postal and postal.global and postal.global.BlackBook
    if type(book) ~= "table" or type(book.alts) ~= "table" then return end
    for _, entry in ipairs(book.alts) do
        local name, realm, faction, level, classFile = strsplit("|", entry)
        if name and realm and faction and not ns.db.alts[name .. "|" .. realm] then
            SaveAlt(name, realm, faction, classFile, tonumber(level))
        end
    end
    ns.db.importedPostal = true
end

-- Your other characters on this realm and faction, by name.
local function OtherAlts()
    local me, realm, faction = ns.PlayerFullName(), GetRealmName(), UnitFactionGroup("player")
    local list = {}
    for key, alt in pairs(ns.db.alts) do
        if alt.name ~= me and alt.realm == realm and alt.faction == faction then
            list[#list + 1] = { key = key, name = alt.name, class = alt.class, level = alt.level }
        end
    end
    table.sort(list, ByName)
    return list
end

local function IsAlt(name)
    local realm, lower = GetRealmName(), name:lower()
    for _, alt in pairs(ns.db.alts) do
        if alt.realm == realm and alt.name:lower() == lower then return true end
    end
    return false
end

local function RememberRecipient(name)
    if name == "" or IsAlt(name) then return end
    local key, lower = RecentKey(), name:lower()
    local list = { name }
    for _, old in ipairs(ns.db.recent[key] or {}) do
        if old:lower() ~= lower and #list < MAX_RECENT then list[#list + 1] = old end
    end
    ns.db.recent[key] = list
end

---------------------------------------------------------------------------
-- Menu
---------------------------------------------------------------------------
local function SetRecipient(name)
    SendMailNameEditBox:SetText(name)
    SendMailNameEditBox:ClearFocus()
    if SendMailSubjectEditBox:GetText() == "" then SendMailSubjectEditBox:SetFocus() end
    if SendMailFrame_CanSend then SendMailFrame_CanSend() end
end

-- Adds a submenu of people, online ones first (class colored), offline ones greyed out.
local function AddPeople(root, title, online, offline, emptyText)
    local sub = root:CreateButton(title)
    table.sort(online, ByName)
    table.sort(offline, ByName)
    for _, p in ipairs(online) do sub:CreateButton(ClassColored(p.name, p.class), SetRecipient, p.name) end
    for _, p in ipairs(offline) do sub:CreateButton(Grey(p.name), SetRecipient, p.name) end
    if #online + #offline == 0 then sub:CreateButton(emptyText):SetEnabled(false) end
    if sub.SetScrollMode then sub:SetScrollMode(MENU_HEIGHT) end
end

local function AddFriends(root)
    local online, offline = {}, {}
    local count = C_FriendList and C_FriendList.GetNumFriends and C_FriendList.GetNumFriends() or 0
    for i = 1, count do
        local info = C_FriendList.GetFriendInfoByIndex(i)
        if info and info.name then
            table.insert(info.connected and online or offline, { name = info.name })
        end
    end
    AddPeople(root, "Friends", online, offline, "No friends on this list")
end

local function AddGuild(root)
    if not (IsInGuild and IsInGuild() and GetNumGuildMembers and GetGuildRosterInfo) then return end
    local me = ns.PlayerFullName()
    local online, offline = {}, {}
    for i = 1, GetNumGuildMembers() do
        local name, _, _, _, _, _, _, _, isOnline, _, classFile = GetGuildRosterInfo(i)
        if name then
            name = Ambiguate and Ambiguate(name, "mail") or name:gsub("%-.*$", "")
            if name ~= me then
                table.insert(isOnline and online or offline, { name = name, class = classFile })
            end
        end
    end
    AddPeople(root, "Guild", online, offline, "Nobody else in the guild")
end

local function AddManage(root, alts)
    local manage = root:CreateButton(Grey("Manage list"))
    local forget = manage:CreateButton("Forget an alt")
    for _, alt in ipairs(alts) do
        forget:CreateButton(alt.name, function()
            ns.db.alts[alt.key] = nil
            ns.Print("Forgot " .. alt.name .. ". They'll be added back next time you log in on them.")
        end)
    end
    if #alts == 0 then forget:CreateButton("No other alts saved"):SetEnabled(false) end
    manage:CreateButton("Clear recently mailed", function()
        ns.db.recent[RecentKey()] = nil
        ns.Print("Cleared the recently mailed list.")
    end)
end

local function BuildMenu(_, root)
    local alts = OtherAlts()
    root:CreateTitle("Your alts")
    for _, alt in ipairs(alts) do
        local label = ClassColored(alt.name, alt.class)
        if alt.level then label = label .. Grey(" (" .. alt.level .. ")") end
        root:CreateButton(label, SetRecipient, alt.name)
    end
    if #alts == 0 then
        root:CreateButton("Log in on your other characters once to list them here"):SetEnabled(false)
    end

    local recent = ns.db.recent[RecentKey()]
    if recent and #recent > 0 then
        root:CreateDivider()
        root:CreateTitle("Recently mailed")
        for _, name in ipairs(recent) do root:CreateButton(name, SetRecipient, name) end
    end

    root:CreateDivider()
    AddFriends(root)
    AddGuild(root)

    root:CreateDivider()
    AddManage(root, alts)
end

---------------------------------------------------------------------------
-- Button
---------------------------------------------------------------------------
local function Build()
    button = CreateFrame("Button", "DansMailboxContactsButton", SendMailFrame)
    button:SetSize(25, 25)
    button:SetPoint("LEFT", SendMailNameEditBox, "RIGHT", -2, 2)
    button:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
    button:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Down")
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Round")
    button:SetScript("OnClick", function(self)
        -- Ask for a fresh guild roster; the menu shows whatever the game has right now.
        if IsInGuild and IsInGuild() and C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end
        MenuUtil.CreateContextMenu(self, BuildMenu)
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Contacts")
        GameTooltip:AddLine("Your alts, people you mailed recently, friends and guild.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", GameTooltip_Hide)

    hooksecurefunc("SendMailFrame_SendMail", function()
        sendingTo = strtrim(SendMailNameEditBox:GetText() or "")
    end)
end

function Contacts:Apply()
    if self:IsEnabled() and not button then Build() end
    if button then button:SetShown(self:IsEnabled()) end
end

function Contacts:OnLogin()
    ImportPostalAlts()
    RememberThisCharacter()
end

Contacts.OnMailOpen = RememberThisCharacter

local events = CreateFrame("Frame")
events:RegisterEvent("MAIL_SEND_SUCCESS")
events:RegisterEvent("PLAYER_LEVEL_UP")
events:SetScript("OnEvent", function(_, event)
    if not ns.db then return end
    if event == "PLAYER_LEVEL_UP" then
        C_Timer.After(1, RememberThisCharacter) -- UnitLevel catches up a moment later
    elseif sendingTo then
        RememberRecipient(sendingTo)
        sendingTo = nil
    end
end)
