-- Dan's Mailbox: inbox
--   Batch        a checkbox on every mail, with Take and Return buttons for the ticked ones
--   Quick return Ctrl-click a mail to send it back
local _, ns = ...

local PER_PAGE = INBOXITEMS_TO_DISPLAY or 7
local MAX_ATTACH = ATTACHMENTS_MAX_RECEIVE or 16
local PACE = 0.15     -- seconds between two mail actions, like Blizzard's Open All
local MAX_TRIES = 20  -- attempts on one mail before skipping it
local INDENT = 16     -- room made for the checkboxes left of the mails

local Batch = ns.NewModule("batch", {
    label = "Tick mail to take or return",
    desc = "A checkbox on each mail, with Take and Return buttons that work through every ticked mail. "
        .. "Shift-click ticks a range, Ctrl-click ticks everything from one sender.",
})
ns.Batch = Batch

local function HeaderInfo(index)
    local _, _, sender, subject, money, cod, _, _, _, _, _, _, isGM = GetInboxHeaderInfo(index)
    return sender, subject, money or 0, cod or 0, isGM
end

-- Identifies a mail well enough to notice it moved or vanished under us.
local function Fingerprint(index)
    local sender, subject, _, cod, isGM = HeaderInfo(index)
    return table.concat({ tostring(sender), tostring(subject), tostring(cod), tostring(isGM) }, "\031")
end

-- Mail the game would delete instead of returning: GM mail and mail that can't
-- go back (auction house, NPCs, already returned).
function ns.CanReturn(index)
    local _, _, _, _, isGM = HeaderInfo(index)
    return not isGM and not InboxItemCanDelete(index)
end

local function Plural(n, word)
    return ("%d %s%s"):format(n, word, n == 1 and "" or "s")
end

---------------------------------------------------------------------------
-- Ticks
-- Mails are ticked by inbox position. If the number of mails changes, the
-- positions shift, so all ticks are cleared rather than land on another mail.
---------------------------------------------------------------------------
local ticked = {}   -- [inbox index] = true
local anchor        -- last ticked index, for Shift-click ranges
local seenCount     -- mail count the ticks were made with

local function ClearTicks()
    wipe(ticked)
    anchor = nil
end

local function TickCount()
    local n = 0
    for _ in pairs(ticked) do n = n + 1 end
    return n
end

-- how: nil (one mail), "range" (Shift) or "sender" (Ctrl)
function Batch:Tick(index, on, how)
    on = on or nil
    if how == "range" and anchor and anchor ~= index then
        for i = math.min(anchor, index), math.max(anchor, index) do ticked[i] = on end
    elseif how == "sender" then
        local sender = HeaderInfo(index)
        for i = 1, GetInboxNumItems() do
            if HeaderInfo(i) == sender then ticked[i] = on end
        end
    else
        ticked[index] = on
    end
    anchor = index
    self:Refresh()
end

function Batch:IsTicked(index)
    return ticked[index] == true
end

---------------------------------------------------------------------------
-- Working through the ticked mails
---------------------------------------------------------------------------
local run          -- the run in progress, or nil
local worker = CreateFrame("Frame")
worker:Hide()

function Batch:IsBusy()
    return run ~= nil
end

function Batch:Start(mode)
    local queue = {}
    for index in pairs(ticked) do queue[#queue + 1] = index end
    if #queue == 0 then return end
    -- Bottom up: when a mail disappears only the mails below it move, and
    -- those are already done.
    table.sort(queue, function(a, b) return a > b end)

    run = {
        mode = mode, queue = queue, pos = 1, tries = 0, wait = 0,
        prints = {}, touched = {}, refused = {},
        done = 0, skipped = 0,
        count = GetInboxNumItems(), startMoney = GetMoney(),
    }
    for _, index in ipairs(queue) do run.prints[index] = Fingerprint(index) end

    if InboxFrame.openMailID and InboxFrame.openMailID > 0 then
        InboxFrame.openMailID = 0
        HideUIPanel(OpenMailFrame)
    end
    ClearTicks()
    worker:Show()
    self:Refresh()
end

function Batch:Stop(reason)
    if not run then return end
    local finished = run
    run = nil
    worker:Hide()

    local parts = { (finished.mode == "take" and "Took from " or "Returned ") .. Plural(finished.done, "mail") }
    local gained = GetMoney() - finished.startMoney
    if finished.mode == "take" and gained > 0 then parts[#parts + 1] = "collected " .. ns.MoneyText(gained) end
    if finished.skipped > 0 then parts[#parts + 1] = "skipped " .. finished.skipped end
    if ns.atMailbox or reason then
        ns.Print(table.concat(parts, ", ") .. "." .. (reason and (" " .. reason) or ""))
    end

    seenCount = GetInboxNumItems()
    if InboxFrame:IsVisible() then InboxFrame:Update() else self:Refresh() end
end

local function Advance(result)
    run[result] = run[result] + 1 -- "done" or "skipped"
    run.pos, run.tries = run.pos + 1, 0
end

-- Takes one thing (gold first, then an item) from the mail.
-- Returns true if something was taken, false if it's empty, or nil plus a reason to stop.
local function TakeOne(index)
    local _, _, money = HeaderInfo(index)
    if money > 0 then
        TakeInboxMoney(index)
        return true
    end
    for slot = MAX_ATTACH, 1, -1 do
        if HasInboxItem(index, slot) then
            local _, itemID = GetInboxItem(index, slot)
            if not (itemID and run.refused[itemID]) then
                if C_Container.CalculateTotalNumberOfFreeBagSlots() == 0 then
                    return nil, "Your bags are full."
                end
                TakeInboxItem(index, slot)
                return true
            end
        end
    end
    return false
end

function Batch:Step()
    local index = run.queue[run.pos]
    if not index then return self:Stop() end

    local count = GetInboxNumItems()
    if count > run.count then
        return self:Stop("New mail arrived, so I stopped to avoid touching the wrong mail. Tick again to carry on.")
    end
    run.count = count

    if index > count or Fingerprint(index) ~= run.prints[index] then
        -- The mail is gone. The game deletes a mail once it's emptied, so if we
        -- were taking from it, that's a success.
        return Advance(run.touched[index] and "done" or "skipped")
    end

    if run.mode == "return" then
        if not ns.CanReturn(index) then return Advance("skipped") end
        ReturnInboxItem(index)
        run.wait = PACE
        return Advance("done")
    end

    local _, _, _, cod, isGM = HeaderInfo(index)
    if isGM or cod > 0 then return Advance("skipped") end

    run.tries = run.tries + 1
    if run.tries > MAX_TRIES then return Advance("skipped") end

    local took, problem = TakeOne(index)
    if problem then return self:Stop(problem) end
    if took then
        run.touched[index] = true
        run.wait = PACE
        return
    end

    -- Nothing left to take. A mail with a letter in it stays in the inbox.
    if not run.touched[index] then GetInboxText(index) end -- marks it as read
    Advance("done")
end

worker:SetScript("OnUpdate", function(_, elapsed)
    if not run then return worker:Hide() end
    run.wait = run.wait - elapsed
    if run.wait > 0 then return end
    if C_Mail.IsCommandPending() then
        run.wait = PACE
        return
    end
    Batch:Step()
end)

-- An item that can't be taken (unique, etc.): skip it instead of retrying.
worker:RegisterEvent("MAIL_FAILED")
worker:SetScript("OnEvent", function(_, _, itemID)
    if run and itemID then run.refused[itemID] = true end
end)

---------------------------------------------------------------------------
-- Inbox widgets
---------------------------------------------------------------------------
local checkboxes = {}
local takeButton, returnButton
local mailPoint, mailWidth
local shown = false

local function ShowTooltip(owner, title, ...)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(title)
    for i = 1, select("#", ...) do
        GameTooltip:AddLine((select(i, ...)), 1, 1, 1, true)
    end
    GameTooltip:Show()
end

local function PageOffset()
    return ((InboxFrame.pageNum or 1) - 1) * PER_PAGE
end

local function UpdateButton(button, mode, label, count)
    if run then
        button:SetText(run.mode == mode and "Stop" or label)
        button:SetEnabled(run.mode == mode)
    else
        button:SetText(count > 0 and ("%s (%d)"):format(label, count) or label)
        button:SetEnabled(count > 0)
    end
end

function Batch:Refresh()
    if not shown then return end
    local count = GetInboxNumItems()
    if not run and seenCount and count ~= seenCount then ClearTicks() end
    seenCount = count

    local offset = PageOffset()
    for i, box in ipairs(checkboxes) do
        local index = offset + i
        box:SetShown(index <= count and not run)
        box:SetChecked(ticked[index] == true)
    end
    local n = TickCount()
    UpdateButton(takeButton, "take", "Take", n)
    UpdateButton(returnButton, "return", "Return", n)
end

local function MakeButton(name, mode, label, side, x, tip1, tip2)
    local button = CreateFrame("Button", name, InboxFrame, "UIPanelButtonTemplate")
    button:SetSize(110, 24)
    button:SetPoint(side, InboxFrame, "TOP", x, -42)
    button:SetFrameLevel(button:GetFrameLevel() + 2)
    button:SetText(label)
    button:SetScript("OnClick", function()
        if run then Batch:Stop("Stopped.") else Batch:Start(mode) end
    end)
    button:SetScript("OnEnter", function(self) ShowTooltip(self, label .. " ticked mail", tip1, tip2) end)
    button:SetScript("OnLeave", GameTooltip_Hide)
    return button
end

local function OnCheckboxClick(box)
    local how = (IsShiftKeyDown() and "range") or (IsControlKeyDown() and "sender") or nil
    Batch:Tick(PageOffset() + box:GetID(), box:GetChecked(), how)
end

local function Build()
    if takeButton then return end
    takeButton = MakeButton("DansMailboxTakeButton", "take", "Take", "RIGHT", -4,
        "Takes the gold and items from every ticked mail.",
        "COD and GM mail are skipped. Stops when your bags are full.")
    returnButton = MakeButton("DansMailboxReturnButton", "return", "Return", "LEFT", 4,
        "Sends every ticked mail back to its sender.",
        "Mail that can't be returned (auction house, NPCs, already returned) is skipped.")

    for i = 1, PER_PAGE do
        local item = _G["MailItem" .. i]
        local box = CreateFrame("CheckButton", "DansMailboxCheck" .. i, item, "UICheckButtonTemplate")
        box:SetID(i)
        box:SetSize(24, 24)
        box:SetPoint("RIGHT", item, "LEFT", 1, -5)
        box:SetHitRectInsets(0, 0, 0, 0) -- the template's click area reaches over the mail
        box:SetScript("OnClick", OnCheckboxClick)
        box:SetScript("OnEnter", function(self)
            ShowTooltip(self, "Tick mail", "Shift-click: tick everything between this and the last one you clicked.",
                "Ctrl-click: tick every mail from this sender.")
        end)
        box:SetScript("OnLeave", GameTooltip_Hide)
        checkboxes[i] = box
    end

    mailPoint = { MailItem1:GetPoint(1) }
    mailWidth = MailItem1:GetWidth()
    hooksecurefunc(InboxFrame, "Update", function() Batch:Refresh() end)
end

-- Shift the mails right to make room for the checkboxes, or put them back.
local function SetShown(on)
    if shown == on then return end
    shown = on
    local point, relativeTo, relativePoint, x, y = unpack(mailPoint)
    MailItem1:SetPoint(point, relativeTo, relativePoint, (x or 0) + (on and INDENT or 0), y or 0)
    for i = 1, PER_PAGE do
        _G["MailItem" .. i]:SetWidth(on and (mailWidth - INDENT) or mailWidth)
        if not on then checkboxes[i]:Hide() end
    end
    takeButton:SetShown(on)
    returnButton:SetShown(on)
end

function Batch:Apply()
    if self:IsEnabled() then
        Build()
        SetShown(true)
        self:Refresh()
    elseif takeButton then
        self:Stop()
        ClearTicks()
        SetShown(false)
    end
end

function Batch:OnMailOpen()
    ClearTicks()
    seenCount = nil
    self:Refresh()
end

function Batch:OnMailClose()
    self:Stop()
    ClearTicks()
    seenCount = nil
end

---------------------------------------------------------------------------
-- Quick return
---------------------------------------------------------------------------
local QuickReturn = ns.NewModule("quickReturn", {
    label = "Ctrl-click to return",
    desc = "Ctrl-click a mail in the inbox to send it back to its sender. "
        .. "(Shift-click to take everything is already built into the game.)",
})

local function ReturnFromList(index)
    local sender = HeaderInfo(index)
    if not ns.CanReturn(index) then
        ns.Print("That mail can't be returned, the game would delete it instead.")
        return
    end
    if InboxFrame.openMailID == index then
        InboxFrame.openMailID = 0
        HideUIPanel(OpenMailFrame)
    end
    ReturnInboxItem(index)
    ns.Print("Returned a mail to " .. (sender or "its sender") .. ".")
end

function QuickReturn:OnLogin()
    for i = 1, PER_PAGE do
        local mailButton = _G["MailItem" .. i .. "Button"]
        local blizzardClick = mailButton and mailButton:GetScript("OnClick")
        if blizzardClick then
            mailButton:SetScript("OnClick", function(button, mouseButton, down)
                if QuickReturn:IsEnabled() and IsControlKeyDown() and not IsShiftKeyDown() and not Batch:IsBusy() then
                    -- Undo the highlight the click just toggled on.
                    button:SetChecked(InboxFrame.openMailID == button.index)
                    return ReturnFromList(button.index)
                end
                return blizzardClick(button, mouseButton, down)
            end)
        end
    end
end
