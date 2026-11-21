-- Offline checks for Dan's Mailbox with a fake WoW API.
-- Run from the repo root: luajit tests/test_mailbox.lua
local failures, checks = 0, 0
local function Expect(cond, msg)
    checks = checks + 1
    if not cond then
        failures = failures + 1
        io.write("FAIL " .. msg .. "\n")
    end
end

-- Fake frames: any method we don't care about is a no-op ---------------------------------------
local frames = {}
local FrameMethods = {}
function FrameMethods:SetScript(name, fn) self.scripts[name] = fn end
function FrameMethods:GetScript(name) return self.scripts[name] end
function FrameMethods:RegisterEvent(e) self.events[e] = true end
function FrameMethods:UnregisterEvent(e) self.events[e] = nil end
function FrameMethods:Show() self.shown = true end
function FrameMethods:Hide() self.shown = false end
function FrameMethods:SetShown(on) self.shown = on and true or false end
function FrameMethods:IsShown() return self.shown end
function FrameMethods:IsVisible() return self.shown end
function FrameMethods:SetText(t) self.text = t end
function FrameMethods:GetText() return self.text or "" end
function FrameMethods:SetEnabled(on) self.enabled = on end
function FrameMethods:SetChecked(on) self.checked = on and true or false end
function FrameMethods:GetChecked() return self.checked end
function FrameMethods:SetID(id) self.id = id end
function FrameMethods:GetID() return self.id end
function FrameMethods:GetName() return self.name end
function FrameMethods:GetFrameLevel() return 1 end
function FrameMethods:GetWidth() return self.width or 300 end
function FrameMethods:SetWidth(w) self.width = w end
function FrameMethods:GetPoint() return "TOPLEFT", nil, "TOPLEFT", 10, -20 end
function FrameMethods:SetPoint(_, _, _, x) self.x = x end
function FrameMethods:CreateFontString() return NewFrame() end
-- Unknown Capitalized keys are methods (no-op); lowercase keys are plain fields (nil).
local function NoOp() end
local FrameMeta = { __index = function(_, k)
    if FrameMethods[k] then return FrameMethods[k] end
    if k ~= "Text" and k:match("^%u") then return NoOp end
end }
function NewFrame(name)
    local f = setmetatable({ scripts = {}, events = {}, shown = true, name = name }, FrameMeta)
    frames[#frames + 1] = f
    if name then _G[name] = f end
    return f
end
CreateFrame = function(kind, name)
    if kind == "CheckButton" and name then NewFrame(name .. "Text") end -- the template's label
    return NewFrame(name)
end

local function Fire(event, ...)
    for _, f in ipairs(frames) do
        if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
    end
end

-- Fake game state ------------------------------------------------------------------------------
local money = 1000
local freeSlots = 10
local pending = false
local cvars = { BlockTrades = "0" }
local printed = {}
-- mail = { sender, subject, money, cod, gm, items = { [slot] = itemID }, text, canDelete }
local inbox = {}

function GetMoney() return money end
function GetInboxNumItems() return #inbox end
function GetInboxHeaderInfo(i)
    local m = inbox[i]
    if not m then return end
    return nil, nil, m.sender, m.subject, m.money, m.cod, nil, nil, nil, nil, nil, nil, m.gm
end
function InboxItemCanDelete(i) return inbox[i].canDelete end
function HasInboxItem(i, slot) return inbox[i].items[slot] ~= nil end
function GetInboxItem(i, slot) return nil, inbox[i].items[slot] end
function GetInboxText(i) inbox[i].read = true end
local function MaybeDelete(i)
    local m = inbox[i]
    if m.money == 0 and next(m.items) == nil and not m.text then table.remove(inbox, i) end
end
function TakeInboxMoney(i) money = money + inbox[i].money; inbox[i].money = 0; MaybeDelete(i) end
function TakeInboxItem(i, slot)
    if inbox[i].items[slot] == 666 then return Fire("MAIL_FAILED", 666) end -- unique item
    inbox[i].items[slot] = nil; freeSlots = freeSlots - 1; MaybeDelete(i)
end
local returned = {}
function ReturnInboxItem(i) returned[#returned + 1] = inbox[i].sender; table.remove(inbox, i) end
C_Mail = { IsCommandPending = function() return pending end }
C_Container = { CalculateTotalNumberOfFreeBagSlots = function() return freeSlots end }
C_CVar = { GetCVar = function(k) return cvars[k] end, SetCVar = function(k, v) cvars[k] = tostring(v) end }
C_Timer = { After = function(_, fn) fn() end }
function UnitName() return "Healy", "Dan" end
function GetRealmName() return "Realm" end
function UnitFactionGroup() return "Horde" end
function UnitClass() return "Priest", "PRIEST" end
function UnitLevel() return 27 end
function IsShiftKeyDown() return false end
function IsControlKeyDown() return false end
function InCombatLockdown() return false end
function HideUIPanel() end
function hooksecurefunc(t, name, fn)
    if type(t) == "string" then t, name, fn = _G, t, name end
    local orig = t[name]
    t[name] = function(...) local r = { orig(...) }; fn(...); return unpack(r) end
end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function strsplit(sep, s)
    local out = {}
    for part in (s .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do out[#out + 1] = part end
    return unpack(out)
end
function geterrorhandler() return function(e) io.write("ERROR " .. tostring(e) .. "\n"); failures = failures + 1 end end
print = (function(real) return function(msg, ...) printed[#printed + 1] = tostring(msg) end end)(print)
local realPrint = io.write
GOLD_AMOUNT_SYMBOL, SILVER_AMOUNT_SYMBOL, COPPER_AMOUNT_SYMBOL = "g", "s", "c"
GRAY_FONT_COLOR = { WrapTextInColorCode = function(_, t) return t end }
INBOXITEMS_TO_DISPLAY = 7

InboxFrame = NewFrame("InboxFrame")
InboxFrame.pageNum = 1
InboxFrame.openMailID = 0
function InboxFrame:Update() end
OpenMailFrame = NewFrame("OpenMailFrame")
SendMailFrame = NewFrame("SendMailFrame")
SendMailNameEditBox = NewFrame("SendMailNameEditBox")
SendMailSubjectEditBox = NewFrame("SendMailSubjectEditBox")
SendMailSendMoneyButton = NewFrame("SendMailSendMoneyButton")
SendMailSendMoneyButton.checked = true
SendMailMoney = NewFrame("SendMailMoney")
local moneyInput = 0
SendMailMoney.onValueChangedFunc = function() end
function MoneyInputFrame_GetCopper() return moneyInput end
function SendMailRadioButton_OnClick(i) SendMailSendMoneyButton.checked = (i == 1) end
function SendMailFrame_SendMail() end
-- Attachments on the send tab, and Blizzard's own subject logic from SendMailFrame_Update (Forever source)
ATTACHMENTS_MAX_SEND = 12
local sendItems = {} -- [slot] = { name, count }
function HasSendMailItem(i) return sendItems[i] ~= nil end
function GetSendMailItem(i)
    local it = sendItems[i]
    if it then return it[1], it[3] or 1, nil, it[2], 1 end
end
SendMailFrame.previousItem = ""
function SendMailFrame_Update()
    local itemCount, itemTitle = 0, nil
    for i = 1, ATTACHMENTS_MAX_SEND do
        local it = sendItems[i]
        if it then
            itemCount = itemCount + 1
            if not itemTitle and it[1] then
                itemTitle = it[2] <= 1 and it[1] or (it[1] .. " (" .. it[2] .. ")")
            end
        end
    end
    if itemCount > 0 then
        if SendMailSubjectEditBox:GetText() == "" or SendMailSubjectEditBox:GetText() == SendMailFrame.previousItem then
            itemTitle = itemTitle or ""
            SendMailSubjectEditBox:SetText(itemTitle)
            SendMailFrame.previousItem = itemTitle
        end
    else
        if SendMailSubjectEditBox:GetText() == SendMailFrame.previousItem then SendMailSubjectEditBox:SetText("") end
        SendMailFrame.previousItem = ""
        SendMailRadioButton_OnClick(1)
    end
end
for i = 1, 7 do
    NewFrame("MailItem" .. i)
    local b = NewFrame("MailItem" .. i .. "Button")
    b.index = i
    b:SetScript("OnClick", function(self) self.blizzardClicked = true end)
end
SLASH_DANSMAILBOX1 = nil
SlashCmdList = {}

-- The user's real 1.0.0 settings, to check the rename -------------------------------------------
DansMailboxDB = {
    tradeBlock = true, select = true, contacts = true, importedPostal = true, ctrlReturn = true,
    wire = false, rake = true, recent = {},
    alts = { ["Healy Dan|Realm"] = { name = "Healy Dan", realm = "Realm", faction = "Horde", class = "PRIEST", level = 27 } },
}

-- Load the addon in TOC order --------------------------------------------------------------------
local ns = {}
for _, file in ipairs({ "Core.lua", "Inbox.lua", "Contacts.lua", "Gold.lua", "Trades.lua", "Options.lua" }) do
    local chunk = assert(loadfile(file))
    chunk("DansMailbox", ns)
end
Fire("PLAYER_LOGIN")

-- Settings -------------------------------------------------------------------------------------
local db = DansMailboxDB
Expect(db.batch == true and db.quickReturn == true and db.goldTally == true and db.blockTrades == true,
    "1.0.0 settings moved to their new names")
Expect(db.goldSubject == false, "a setting turned off in 1.0.0 stays off")
Expect(db.select == nil and db.wire == nil and db.rake == nil and db.tradeBlock == nil and db.ctrlReturn == nil,
    "old setting names removed")
Expect(db.alts["Healy Dan|Realm"] and db.importedPostal, "alts and import flag kept")

-- Gold subject text ----------------------------------------------------------------------------
Expect(ns.GoldSubjectText(255000) == "25g 50s", "25g 50s, got " .. ns.GoldSubjectText(255000))
Expect(ns.GoldSubjectText(10203) == "1g 2s 3c", "1g 2s 3c")
Expect(ns.GoldSubjectText(7) == "7c", "7c")

-- Helpers ----------------------------------------------------------------------------------------
local worker
for _, f in ipairs(frames) do if f.events.MAIL_FAILED then worker = f end end
local function RunWorker(maxTicks)
    for _ = 1, maxTicks or 500 do
        if not ns.Batch:IsBusy() then return end
        worker.scripts.OnUpdate(worker, 0.2)
    end
end
local function Mail(t)
    t.money, t.cod, t.items = t.money or 0, t.cod or 0, t.items or {}
    return t
end
local function OpenMailbox() Fire("MAIL_SHOW") end
local function CloseMailbox() Fire("MAIL_CLOSED") end
local function LastPrint() return printed[#printed] or "" end

-- Take ticked mail -------------------------------------------------------------------------------
db.goldSubject = true
OpenMailbox()
Expect(cvars.BlockTrades == "1", "trades blocked at the mailbox")
inbox = {
    Mail { sender = "AH", subject = "Sold", money = 5000 },                 -- 1: gold only, deleted when taken
    Mail { sender = "Bob", subject = "Hi", items = { [1] = 11, [2] = 12 }, text = true }, -- 2: items + letter
    Mail { sender = "Cod", subject = "Pay", cod = 100, items = { [1] = 13 } }, -- 3: COD, skipped
    Mail { sender = "GM", subject = "Note", gm = true, text = true },       -- 4: GM, skipped
    Mail { sender = "Joe", subject = "Gear", items = { [1] = 666, [3] = 14 } }, -- 5: one unique item
    Mail { sender = "Bob", subject = "More", money = 10 },                  -- 6
}
ns.Batch:Refresh()
for i = 1, 6 do ns.Batch:Tick(i, true) end
Expect(DansMailboxTakeButton.text == "Take (6)", "Take button shows the count, got " .. tostring(DansMailboxTakeButton.text))
ns.Batch:Start("take")
Expect(ns.Batch:IsBusy() and DansMailboxTakeButton.text == "Stop", "Take turns into Stop while working")
RunWorker()
Expect(not ns.Batch:IsBusy(), "take run finished")
Expect(money == 1000 + 5000 + 10, "collected all gold, money " .. money)
Expect(#inbox == 4, "emptied mails without a letter are gone, left " .. #inbox)
Expect(inbox[1].sender == "Bob" and next(inbox[1].items) == nil, "letter mail kept and emptied")
Expect(next(inbox[2].items) ~= nil and inbox[3].gm, "COD and GM mail untouched")
Expect(inbox[4].sender == "Joe" and inbox[4].items[1] == 666 and inbox[4].items[3] == nil,
    "unique item left, other item taken")
Expect(LastPrint():find("Took from 4 mails", 1, true) and LastPrint():find("skipped 2", 1, true),
    "summary: " .. LastPrint())

-- Bags full stops the run -------------------------------------------------------------------------
inbox = { Mail { sender = "A", subject = "x", items = { [1] = 20 } } }
freeSlots = 0
ns.Batch:Refresh()
ns.Batch:Tick(1, true)
ns.Batch:Start("take")
RunWorker()
Expect(LastPrint():find("bags are full", 1, true) and inbox[1].items[1] == 20, "stops when bags are full")
freeSlots = 10

-- New mail arriving mid-run stops it ---------------------------------------------------------------
inbox = { Mail { sender = "A", subject = "1", money = 1 }, Mail { sender = "B", subject = "2", money = 1 } }
ns.Batch:Refresh()
ns.Batch:Tick(1, true); ns.Batch:Tick(2, true)
ns.Batch:Start("take")
pending = true
worker.scripts.OnUpdate(worker, 0.2)
table.insert(inbox, 1, Mail { sender = "New", subject = "!", money = 99 })
pending = false
RunWorker()
Expect(LastPrint():find("New mail arrived", 1, true) and inbox[1].money == 99, "stops when new mail arrives")

-- Return ticked mail -------------------------------------------------------------------------------
inbox = {
    Mail { sender = "Ann", subject = "a" },
    Mail { sender = "AH", subject = "b", canDelete = true },
    Mail { sender = "Cid", subject = "c" },
}
ns.Batch:Refresh()
for i = 1, 3 do ns.Batch:Tick(i, true) end
returned = {}
ns.Batch:Start("return")
RunWorker()
Expect(#returned == 2 and returned[1] == "Cid" and returned[2] == "Ann", "returned the returnable mail, bottom up")
Expect(#inbox == 1 and inbox[1].sender == "AH", "AH mail left alone")
Expect(LastPrint():find("Returned 2 mails, skipped 1", 1, true), "return summary: " .. LastPrint())

-- Ticking ------------------------------------------------------------------------------------------
inbox = {}
for i = 1, 5 do inbox[i] = Mail { sender = (i % 2 == 0) and "Even" or "Odd", subject = tostring(i) } end
ns.Batch:Refresh()
ns.Batch:Tick(2, true); ns.Batch:Tick(4, true, "range")
Expect(ns.Batch:IsTicked(2) and ns.Batch:IsTicked(3) and ns.Batch:IsTicked(4) and not ns.Batch:IsTicked(5), "Shift ticks a range")
ns.Batch:Tick(1, true, "sender")
Expect(ns.Batch:IsTicked(1) and ns.Batch:IsTicked(5), "Ctrl ticks every mail from the sender")
table.remove(inbox, 5)
ns.Batch:Refresh()
Expect(not ns.Batch:IsTicked(1) and not ns.Batch:IsTicked(2), "ticks cleared when the mail count changes")

-- Quick return ---------------------------------------------------------------------------------------
IsControlKeyDown = function() return true end
returned = {}
MailItem1Button.scripts.OnClick(MailItem1Button, "LeftButton")
Expect(returned[1] == "Odd" and not MailItem1Button.blizzardClicked, "Ctrl-click returns the mail")
IsControlKeyDown = function() return false end
MailItem1Button.scripts.OnClick(MailItem1Button, "LeftButton")
Expect(MailItem1Button.blizzardClicked, "plain click still opens the mail")

-- Gold subject ---------------------------------------------------------------------------------------
SendMailSubjectEditBox.text = ""
moneyInput = 255000
SendMailMoney.onValueChangedFunc()
Expect(SendMailSubjectEditBox.text == "25g 50s", "empty subject filled with the amount")
moneyInput = 0
SendMailMoney.onValueChangedFunc()
Expect(SendMailSubjectEditBox.text == "", "our subject cleared when the gold goes")
SendMailSubjectEditBox.text = "Rent"
moneyInput = 500
SendMailMoney.onValueChangedFunc()
Expect(SendMailSubjectEditBox.text == "Rent", "a typed subject is never replaced")
SendMailSubjectEditBox.text = ""
SendMailRadioButton_OnClick(2) -- COD
SendMailMoney.onValueChangedFunc()
Expect(SendMailSubjectEditBox.text == "", "no gold subject for COD")
SendMailRadioButton_OnClick(1)

-- An attached item names the mail, even after gold wrote the subject ------------------------------
SendMailSubjectEditBox.text = ""
moneyInput = 255000
SendMailMoney.onValueChangedFunc()
Expect(SendMailSubjectEditBox.text == "25g 50s", "gold first: amount as subject")
sendItems[1] = { "Linen Cloth", 20 }
SendMailFrame_Update()
Expect(SendMailSubjectEditBox.text == "Linen Cloth (20)", "item dropped after gold names the mail, got " .. SendMailSubjectEditBox.text)
moneyInput = 300000
SendMailMoney.onValueChangedFunc()
Expect(SendMailSubjectEditBox.text == "Linen Cloth (20)", "changing the gold keeps the item name")
sendItems[1] = nil
SendMailFrame_Update()
Expect(SendMailSubjectEditBox.text == "30g", "item taken back: gold subject returns, got " .. SendMailSubjectEditBox.text)
SendMailSubjectEditBox.text = "Rent"
sendItems[1] = { "Copper Ore", 1 }
SendMailFrame_Update()
Expect(SendMailSubjectEditBox.text == "Rent", "a typed subject stays when an item is dropped")
sendItems[1] = nil
SendMailFrame_Update()
moneyInput = 0
SendMailSubjectEditBox.text = ""
SendMailMoney.onValueChangedFunc()

-- Several items name the mail ------------------------------------------------------------------
local function Subject() return SendMailSubjectEditBox.text end
sendItems[1] = { "Linen Cloth", 20 }
SendMailFrame_Update()
Expect(Subject() == "Linen Cloth (20)", "one item: its name, got " .. Subject())
sendItems[2] = { "Linen Cloth", 20 }
SendMailFrame_Update()
Expect(Subject() == "Linen Cloth (40)", "stacks of one item add up, got " .. Subject())
sendItems[3] = { "Copper Ore", 5 }
sendItems[4] = { "Hearthstone", 1 }
SendMailFrame_Update()
Expect(Subject() == "Linen Cloth (40), Copper Ore (5), Hearthstone", "a few items: all named, got " .. Subject())
sendItems[5] = { "Elixir of Lesser Agility", 5 }
sendItems[6] = { "Heavy Leather", 10 }
SendMailFrame_Update()
Expect(Subject() == "Linen Cloth (40), Copper Ore (5), Hearthstone + 2 more", "too many to fit: + N more, got " .. Subject())
Expect(#Subject() <= 64, "fits the 64-letter subject")
for i = 2, 6 do sendItems[i] = nil end
SendMailFrame_Update()
Expect(Subject() == "Linen Cloth (20)", "items taken back: first name again, got " .. Subject())
sendItems[1] = nil
SendMailFrame_Update()
Expect(Subject() == "", "all items gone: subject cleared, got " .. Subject())
-- A long first name is cut, the count of the others stays
local long = { { name = string.rep("Very Long Name ", 5), count = 1 }, { name = "B", count = 1 } }
local text = ns.ItemSubjectText(long)
Expect(#text <= 64 and text:find(" %+ 1 more$"), "long first name cut to fit: " .. text)
-- A typed subject is never replaced
SendMailSubjectEditBox.text = "For your alt"
sendItems[1] = { "Linen Cloth", 20 }; sendItems[2] = { "Copper Ore", 5 }
SendMailFrame_Update()
Expect(Subject() == "For your alt", "typed subject kept with several items")
sendItems[1], sendItems[2] = nil, nil
SendMailFrame_Update()
Expect(Subject() == "For your alt", "typed subject kept when items go")
-- Gold, then items, then items gone: gold text returns
SendMailSubjectEditBox.text = ""
moneyInput = 10000
SendMailMoney.onValueChangedFunc()
sendItems[1] = { "Linen Cloth", 20 }; sendItems[2] = { "Copper Ore", 5 }
SendMailFrame_Update()
Expect(Subject() == "Linen Cloth (20), Copper Ore (5)", "items replace the gold subject, got " .. Subject())
sendItems[1], sendItems[2] = nil, nil
SendMailFrame_Update()
Expect(Subject() == "1g", "items gone: gold subject back, got " .. Subject())
-- Turned off: Blizzard's own first-item name
db.itemSubject = false
SendMailSubjectEditBox.text = ""
moneyInput = 0
SendMailMoney.onValueChangedFunc()
sendItems[1] = { "Linen Cloth", 20 }; sendItems[2] = { "Copper Ore", 5 }
SendMailFrame_Update()
Expect(Subject() == "Linen Cloth (20)", "setting off: Blizzard names the first item only, got " .. Subject())
sendItems[1], sendItems[2] = nil, nil
SendMailFrame_Update()
db.itemSubject = true
SendMailSubjectEditBox.text = ""

-- Gold tally and trades on leaving ---------------------------------------------------------------
money = money + 300
Fire("PLAYER_MONEY")
money = money - 30 -- postage
Fire("PLAYER_MONEY")
CloseMailbox()
Expect(cvars.BlockTrades == "0", "trades unblocked on leaving")
Expect(LastPrint():find("Collected", 1, true), "gold tally printed: " .. LastPrint())

cvars.BlockTrades = "1" -- the player blocks trades themselves
OpenMailbox(); CloseMailbox()
Expect(cvars.BlockTrades == "1", "a block set by the player is left on")

-- Disconnected at the mailbox: cleaned up at next login
cvars.BlockTrades = "0"
OpenMailbox()
ns.atMailbox = false
Fire("PLAYER_LOGIN")
Expect(cvars.BlockTrades == "0" and not db.tradesBlockedByUs, "block undone at login after a disconnect")

-- Options page -------------------------------------------------------------------------------------
Expect(DansMailboxOpt_goldTally and DansMailboxOpt_blockTrades and DansMailboxOpt_batch, "a checkbox per setting")
DansMailboxOpt_contacts.checked = false
DansMailboxOpt_contacts.scripts.OnClick(DansMailboxOpt_contacts)
Expect(db.contacts == false and not DansMailboxContactsButton.shown, "unticking Contacts hides its button")
DansMailboxOpt_batch.checked = false
DansMailboxOpt_batch.scripts.OnClick(DansMailboxOpt_batch)
Expect(not DansMailboxTakeButton.shown and MailItem2.width == 300, "unticking Batch hides it and restores the mail rows")
SlashCmdList.DANSMAILBOX("reset")
Expect(db.contacts and db.batch and db.goldSubject and DansMailboxTakeButton.shown and MailItem2.width == 284,
    "reset turns everything back on")

realPrint(("%d checks, %d failures\n"):format(checks, failures))
os.exit(failures == 0 and 0 or 1)
