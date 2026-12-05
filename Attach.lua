-- Mailstrom: attachment engine (WoW API layer).
-- By Aethelstan Eluneweald of The Iceni
--
-- One click performs a bounded sequence of UseContainerItem calls on the Send Mail tab,
-- each revalidated first. Success is never assumed: the result is counted from the
-- outgoing attachment slots after MAIL_SEND_INFO_UPDATE, with a short guard timeout that
-- only clears the pending state. No timer drives any attachment.
local _, ns = ...

local GUARD_SECONDS = 2
local pending = nil

-- Use the client's constant at runtime; fall back to the documented value of 12.
local function MaxAttachments()
    return _G.ATTACHMENTS_MAX_SEND or 12
end

local function SendItemName(index)
    if GetSendMailItem then
        return (GetSendMailItem(index))
    end
    return nil
end

local function CountNow()
    return ns.CountAttachments(SendItemName, MaxAttachments())
end

function ns.WowItemApi()
    return {
        getNumSlots = function(bag)
            return C_Container.GetContainerNumSlots(bag)
        end,
        getInfo = function(bag, slot)
            return C_Container.GetContainerItemInfo(bag, slot)
        end,
        getClass = function(itemID)
            local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(itemID)
            return classID, subClassID
        end,
        getName = function(itemID)
            if C_Item and C_Item.GetItemNameByID then
                return C_Item.GetItemNameByID(itemID)
            end
            return nil
        end,
    }
end

local function ApiAvailable()
    return C_Container ~= nil and C_Item ~= nil and C_Item.GetItemInfoInstant ~= nil
        and C_Container.GetContainerNumSlots ~= nil and C_Container.GetContainerItemInfo ~= nil
        and C_Container.UseContainerItem ~= nil and GetSendMailItem ~= nil
end

local function CursorBusy()
    return GetCursorInfo ~= nil and GetCursorInfo() ~= nil
end

local function Finalize(state)
    if pending ~= state then
        return -- already finalised by the event or the guard timer
    end
    pending = nil

    local confirmed = math.min(math.max(0, CountNow() - state.before), state.attempts)
    local label = state.label:lower()
    local message
    if state.attempts == 0 then
        message = "No stacks were attached. Check that the items can be mailed."
    elseif confirmed == state.attempts then
        message = "Attached " .. confirmed .. " " .. label .. " stack(s)."
    elseif confirmed > 0 then
        message = "Attached " .. confirmed .. " of " .. state.attempts .. " " .. label
            .. " stack(s). Click again for more."
    else
        message = "No stacks were attached. Check that the items can be mailed."
    end
    if state.cursorStuck then
        message = message .. " An item is on your cursor and was not moved."
    end
    ns.Print(message)

    if confirmed > 0 and ns.OnAttachConfirmed then
        ns.OnAttachConfirmed(state.key, confirmed)
    end
end

-- Called from the MAIL_SEND_INFO_UPDATE event handler.
function ns.OnMailSendInfoUpdate()
    local state = pending
    if state and state.attempts > 0 and CountNow() - state.before >= state.attempts then
        Finalize(state)
    end
end

-- Mailbox closed: drop the pending state without reporting.
function ns.OnMailClosed()
    pending = nil
end

function ns.AttachCategory(key)
    local label = ns.LabelFor(key)
    if not label then
        return
    end
    if not ns.IsSendTabOpen() then
        return
    end
    if pending then
        ns.Print("Still updating the previous attachment. Try again in a moment.")
        return
    end
    if InCombatLockdown and InCombatLockdown() then
        ns.Print("Cannot attach items during combat.")
        return
    end
    if CursorBusy() then
        ns.Print("Put down the item on your cursor first.")
        return
    end
    if not ApiAvailable() then
        ns.Print("The required bag or mail API is unavailable on this client.")
        return
    end

    local before = CountNow()
    local free = MaxAttachments() - before
    if free <= 0 then
        ns.Print("Mail attachments are full.")
        return
    end

    local snapshot = ns.BuildSnapshot(ns.WowItemApi(), ns.BagIDs)
    local candidates = ns.SelectCandidates(snapshot, key, free)
    if #candidates == 0 then
        ns.Print("No eligible " .. label:lower() .. " stacks found.")
        return
    end

    local state = { key = key, label = label, before = before, attempts = 0, cursorStuck = false }
    pending = state
    local api = ns.WowItemApi()

    for _, candidate in ipairs(candidates) do
        -- Revalidate: the stack may have moved, changed or become locked since the scan.
        local current = api.getInfo(candidate.bag, candidate.slot)
        local stillValid = current ~= nil and current.itemID == candidate.itemID
            and not current.isLocked and not current.isBound
            and (current.stackCount or 1) == candidate.stackCount

        if stillValid and not CursorBusy() then
            C_Container.UseContainerItem(candidate.bag, candidate.slot)
            state.attempts = state.attempts + 1
            if CursorBusy() then
                -- The client left something on the cursor. Stop; never pick up or drop items.
                state.cursorStuck = true
                break
            end
        elseif CursorBusy() then
            state.cursorStuck = true
            break
        end
    end

    if state.attempts == 0 then
        Finalize(state)
        return
    end

    if C_Timer and C_Timer.After then
        C_Timer.After(GUARD_SECONDS, function()
            Finalize(state)
        end)
    end
end
