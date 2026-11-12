-- Dan's Mailbox: block trades
-- Turns on the game's "Block Trades" setting while you're at a mailbox, so a
-- trade window can't pop up over your mail, and turns it back off when you leave.
local _, ns = ...

local BlockTrades = ns.NewModule("blockTrades", {
    label = "Block trades at the mailbox",
    desc = "Turns on trade blocking while the mailbox is open and restores your setting when you leave.",
})

local GetCVar = C_CVar and C_CVar.GetCVar or GetCVar
local SetCVar = C_CVar and C_CVar.SetCVar or SetCVar

-- Only undo what we changed: if you block trades yourself, it stays on.
-- The flag is saved, so a disconnect at the mailbox is cleaned up on next login.
local function Restore()
    if ns.db.tradesBlockedByUs then
        SetCVar("BlockTrades", "0")
        ns.db.tradesBlockedByUs = nil
    end
end

function BlockTrades:OnMailOpen()
    if self:IsEnabled() and GetCVar("BlockTrades") == "0" then
        SetCVar("BlockTrades", "1")
        ns.db.tradesBlockedByUs = true
    end
end

BlockTrades.OnMailClose = Restore

function BlockTrades:OnLogin()
    if not ns.atMailbox then Restore() end
end

-- Turned off while at the mailbox: give trades back right away.
function BlockTrades:Apply()
    if not self:IsEnabled() then Restore() end
end
