local _, ns = ...
local function secret(value)
    return type(issecretvalue) == "function" and issecretvalue(value)
end

function ns.Readable(value)
    if not secret(value) then return value end
end

local function integer(value)
    return not secret(value) and type(value) == "number" and value >= 0 and value % 1 == 0
end

local function requireInteger(value)
    if integer(value) then return value end
    error("Unreadable numeric mailbox or bag state")
end

local function itemKey(link)
    if not secret(link) and type(link) == "string" then
        return link:match("|H(item:[^|]+)|h") or link:match("^(item:[^|]+)$")
    end
end

local function say(message)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff7ec8e3Mailstrom:|r " .. message) end
end
ns.Report = say

function ns.Try(action)
    local ok = pcall(action)
    if not ok then
        if ns.attachments then ns.attachments:cancel() end
        say("Client state was unavailable. Check the mail, bags and cursor before continuing.")
    end
    return ok
end

function ns.SendTab()
    return MailFrame and MailFrame:IsVisible() and SendMailFrame and SendMailFrame:IsVisible()
end

local function cursorEmpty()
    local kind = GetCursorInfo()
    return not secret(kind) and kind == nil
end

local function inCombat()
    return InCombatLockdown()
end

local function available()
    return C_Container and type(C_Container.PickupContainerItem) == "function"
        and type(C_Container.GetContainerNumSlots) == "function"
        and type(C_Container.GetContainerItemInfo) == "function"
        and C_Item and type(C_Item.GetItemInfo) == "function"
        and type(GetCursorInfo) == "function" and type(InCombatLockdown) == "function"
        and type(ClickSendMailItemButton) == "function" and type(GetSendMailItem) == "function"
        and type(HasSendMailItem) == "function"
        and integer(ATTACHMENTS_MAX_SEND)
        and ATTACHMENTS_MAX_SEND > 0 and ATTACHMENTS_MAX_SEND <= 100
        and SendMailSubjectEditBox and type(SendMailSubjectEditBox.GetText) == "function"
        and C_Timer and type(C_Timer.After) == "function"
end

local function bags()
    local indices = Enum and Enum.BagIndex
    local last = indices and indices.Bag_4 or NUM_BAG_SLOTS
    if not integer(last) or last ~= 4 then error("Unknown portable bag range") end
    local result = { 0, 1, 2, 3, 4 }
    local reagent = indices and indices.ReagentBag
    if reagent == last + 1 then result[#result + 1] = reagent end
    return result
end

local function bagSize(bag)
    local size = requireInteger(C_Container.GetContainerNumSlots(bag))
    if size > 1000 then error("Unexpected bag size") end
    return size
end

local function bagItem(bag, slot)
    local info = C_Container.GetContainerItemInfo(bag, slot)
    if secret(info) then error("Bag item unavailable") end
    if info == nil then return nil end
    local id, count = ns.Readable(info.itemID), ns.Readable(info.stackCount)
    if not integer(id) or not integer(count) then return {} end
    return { id = id, count = count, locked = ns.Readable(info.isLocked),
        bound = ns.Readable(info.isBound), loot = ns.Readable(info.hasLoot),
        link = itemKey(info.hyperlink) }
end

local function itemInfo(link)
    local name, _, quality, _, _, _, _, _, equipLoc, _, _, class, subclass, bind =
        C_Item.GetItemInfo(link)
    return ns.Readable(class), ns.Readable(subclass), ns.Readable(bind),
        ns.Readable(quality), ns.Readable(equipLoc), ns.Readable(name)
end

local function mail(limit)
    local slots = {}
    for slot = 1, limit do
        local present = HasSendMailItem(slot)
        if secret(present) or type(present) ~= "boolean" then error("Unknown attachment occupancy") end
        if present then
            local name, id, _, count = GetSendMailItem(slot)
            local link = type(GetSendMailItemLink) == "function" and itemKey(GetSendMailItemLink(slot)) or nil
            -- Keep occupied but unresolved slots distinct from actual free slots.
            slots[slot] = { name = ns.Readable(name), id = ns.Readable(id), count = ns.Readable(count), link = link }
        end
    end
    return slots
end

local function ownsCursor(tx)
    local kind, id, link = GetCursorInfo()
    return not secret(kind) and not secret(id) and kind == "item" and id == tx.item.id
        and itemKey(link) == tx.item.link
end

local function pendingAPI()
    if C_Mail and type(C_Mail.IsCommandPending) == "function" then return C_Mail.IsCommandPending end
end

local function canMove()
    if not ns.SendTab() or inCombat() then return false end
    local lock = SendMailFrameLockSendMail
    if lock and (type(lock.IsShown) ~= "function" or ns.Readable(lock:IsShown()) ~= false) then
        return false
    end
    local check = pendingAPI()
    if not check then
        -- Source-backed native lock as a weaker observation. Without the
        -- actual busy API, permit at most one attempt per hardware click.
        return lock ~= nil
    end
    local ok, pending = pcall(check)
    return ok and ns.Readable(pending) == false
end

-- UseContainerItem is the native bag right-click action, so other
-- interaction frames or a targeting spell must never get this call.
local exclusiveFrames = { "MerchantFrame", "BankFrame", "GuildBankFrame", "AccountBankPanel",
    "TradeFrame", "AuctionHouseFrame", "ItemUpgradeFrame",
    "ItemSocketingFrame", "AzeriteRespecFrame", "RuneforgeFrame", "ObliterumForgeFrame",
    "ChallengesKeystoneFrame", "ScrappingMachineFrame", "VoidStorageFrame" }

local function nativeSafe()
    if not ns.SendTab() or ns.Readable(inCombat()) ~= false or not cursorEmpty() then return false end
    local lock = SendMailFrameLockSendMail
    if lock and (type(lock.IsShown) ~= "function" or ns.Readable(lock:IsShown()) ~= false) then
        return false
    end
    for _, name in ipairs(exclusiveFrames) do
        local frame = _G[name]
        if frame and (type(frame.IsShown) ~= "function" or ns.Readable(frame:IsShown()) ~= false) then
            return false
        end
    end
    local targeting = C_Spell and C_Spell.SpellIsTargeting or SpellIsTargeting
    if type(targeting) ~= "function" then return false end
    local ok, active = pcall(targeting)
    return ok and ns.Readable(active) == false
end

local function hasNative()
    local targeting = C_Spell and C_Spell.SpellIsTargeting or SpellIsTargeting
    return type(C_Container.UseContainerItem) == "function" and type(targeting) == "function"
end

local function use(bag, slot)
    if not nativeSafe() then return false end
    -- Initial command-pending check belongs to attach(). Once this single
    -- click starts, its own attachments may be pending; only this bounded
    -- loop can place further requests, never a timer or an event.
    return pcall(C_Container.UseContainerItem, bag, slot)
end

local function exactSource(source, tx)
    return source and source.id == tx.item.id and source.link == tx.item.link
        and source.count == tx.item.count and source.bound == false and source.loot == false
end

local function move(tx)
    if not canMove() or not cursorEmpty() or ns.Readable(HasSendMailItem(tx.target)) ~= false then
        return false
    end
    local before = bagItem(tx.bag, tx.slot)
    if not exactSource(before, tx) or before.locked ~= false then return false end
    local picked = pcall(C_Container.PickupContainerItem, tx.bag, tx.slot)
    if not picked or not ownsCursor(tx) or not canMove() then return false end
    local after = bagItem(tx.bag, tx.slot)
    -- A picked stack may vanish or remain as a locked original. A different
    -- stack (or an unlocked copy) means we cannot establish provenance.
    if after and (not exactSource(after, tx) or after.locked ~= true) then return false end
    if ns.Readable(HasSendMailItem(tx.target)) ~= false then return false end
    local dropped = pcall(ClickSendMailItemButton, tx.target, false)
    -- No ClearCursor, and no second pickup to "put it back": these would
    -- depend on how this client handles still-locked or in-flight sources.
    return dropped and cursorEmpty()
end

local revision = 0
function ns.WatchSubject()
    if SendMailSubjectEditBox then
        SendMailSubjectEditBox:HookScript("OnTextChanged", function(_, userInput)
            if userInput then revision = revision + 1 end
        end)
    end
end

ns.attachments = ns.NewAttachments({
    ready = ns.SendTab, available = available, inCombat = inCombat, cursorEmpty = cursorEmpty,
    canMove = canMove, canBatch = function() return pendingAPI() ~= nil end,
    hasNative = hasNative, nativeSafe = nativeSafe, use = use,
    limit = function() return requireInteger(ATTACHMENTS_MAX_SEND) end,
    bags = bags, bagSize = bagSize, bagItem = bagItem, itemInfo = itemInfo, mail = mail, move = move,
    playerClass = function()
        if type(UnitClass) ~= "function" then return end
        local _, token = UnitClass("player")
        return ns.Readable(token)
    end,
    subject = function() return ns.Readable(SendMailSubjectEditBox:GetText()), revision end,
    nativeSubject = function() return ns.Readable(SendMailFrame.previousItem) end,
    setSubject = function(text)
        if ns.SendTab() then SendMailSubjectEditBox:SetText(text) end
    end,
    wait = function(callback) C_Timer.After(1.5, function() ns.Try(callback) end) end,
    report = say,
})
