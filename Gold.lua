-- Dan's Mailbox: gold
--   Gold tally    say how much gold you collected when you leave the mailbox
--   Gold subject  sending gold with an empty subject writes the amount as the subject
--                 (an attached item's name wins, as in Blizzard's own mail UI)
local _, ns = ...

---------------------------------------------------------------------------
-- Gold tally
---------------------------------------------------------------------------
local Tally = ns.NewModule("goldTally", {
    label = "Gold collected",
    desc = "When you leave the mailbox, says how much gold you collected.",
})

local lastMoney, collected = 0, 0
local moneyWatcher = CreateFrame("Frame")
moneyWatcher:SetScript("OnEvent", function()
    local now = GetMoney()
    -- Only count gains: postage you pay while sending isn't "collected".
    if now > lastMoney then collected = collected + (now - lastMoney) end
    lastMoney = now
end)

function Tally:OnMailOpen()
    lastMoney, collected = GetMoney(), 0
    moneyWatcher:RegisterEvent("PLAYER_MONEY")
end

function Tally:OnMailClose()
    moneyWatcher:UnregisterEvent("PLAYER_MONEY")
    if self:IsEnabled() and collected > 0 then
        ns.Print("Collected " .. ns.MoneyText(collected) .. " from the mailbox.")
    end
    collected = 0
end

---------------------------------------------------------------------------
-- Gold subject
---------------------------------------------------------------------------
local Subject = ns.NewModule("goldSubject", {
    label = "Gold subject",
    desc = "Sending gold with an empty subject fills it in with the amount, like \"25g 50s\", so you don't have to type one.",
})

-- The short coin letters ("g", "s", "c") are plain text in every language,
-- unlike the long forms, which carry escape codes mail subjects can't hold.
local COIN_LETTERS = {
    { 10000, GOLD_AMOUNT_SYMBOL or "g" },
    { 100, SILVER_AMOUNT_SYMBOL or "s" },
    { 1, COPPER_AMOUNT_SYMBOL or "c" },
}

function ns.GoldSubjectText(copper)
    local parts = {}
    for _, coin in ipairs(COIN_LETTERS) do
        local amount = math.floor(copper / coin[1])
        copper = copper % coin[1]
        if amount > 0 then parts[#parts + 1] = amount .. coin[2] end
    end
    return table.concat(parts, " ")
end

local written -- the subject we wrote last, so only our own text is ever replaced

local function HasAttachment()
    for i = 1, ATTACHMENTS_MAX_SEND or 12 do
        if HasSendMailItem(i) then return true end
    end
    return false
end

local function UpdateSubject()
    if not Subject:IsEnabled() then return end
    local subject = SendMailSubjectEditBox:GetText()
    if subject ~= "" and subject ~= written then return end -- the player typed their own (or an item named it)

    -- Blizzard names the mail after its first item, but only over an empty subject.
    -- If our gold text is in the way, clear it and let Blizzard write the item name.
    if HasAttachment() then
        if written and subject == written then
            written = nil
            SendMailSubjectEditBox:SetText("")
            SendMailFrame_Update()
        end
        return
    end

    local copper = MoneyInputFrame_GetCopper(SendMailMoney) or 0
    local sendingGold = not SendMailSendMoneyButton or SendMailSendMoneyButton:GetChecked()
    local wanted = (sendingGold and copper > 0) and ns.GoldSubjectText(copper) or ""
    if wanted ~= subject then SendMailSubjectEditBox:SetText(wanted) end
    written = wanted ~= "" and wanted or nil
    if SendMailFrame_CanSend then SendMailFrame_CanSend() end
end

function Subject:OnLogin()
    if SendMailMoney and SendMailMoney.onValueChangedFunc then
        hooksecurefunc(SendMailMoney, "onValueChangedFunc", UpdateSubject)
    end
    -- Switching between sending gold and COD
    if SendMailRadioButton_OnClick then
        hooksecurefunc("SendMailRadioButton_OnClick", UpdateSubject)
    end
    -- Items dropped into or taken out of the attachment slots
    if SendMailFrame_Update then
        hooksecurefunc("SendMailFrame_Update", UpdateSubject)
    end
end
