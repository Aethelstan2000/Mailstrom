-- Mailstrom: attachment engine (WoW API layer).
-- By Aethelstan Eluneweald of The Iceni
--
-- One click performs a bounded sequence of UseContainerItem calls on the Send Mail tab, each
-- revalidated first. Success is never assumed: after each attempt the outgoing attachments are
-- re-read and every requested stack is matched by item ID and stack count
-- (ns.ReconcileAttachments). A result is reported only for stacks that are present in the mail.
-- A guard timeout finalises a pending operation whose confirmations never arrive. No timer
-- drives any attachment, and the addon never picks up or drops an item.
local _, ns = ...

local GUARD_SECONDS = 2
local pending = nil

-- Use the client's constant at runtime; fall back to the documented value of 12.
local function MaxAttachments()
    return _G.ATTACHMENTS_MAX_SEND or 12
end

local function SendItem(index)
    if GetSendMailItem then
        return GetSendMailItem(index)
    end
    return nil
end

local function ReadNow()
    return ns.ReadAttachments(SendItem, MaxAttachments())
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

local function ConfirmedSoFar(state)
    local confirmed = ns.ReconcileAttachments(state.beforeList, ReadNow(), state.attempted)
    return #confirmed
end

-- Builds the player-facing result. Only stacks present in the mail are reported as attached.
-- confirmed, unmatched and unexpected are counts.
local function ResultMessage(state, confirmed, unmatched, unexpected)
    local label = state.label:lower()
    local attempted = #state.attempted
    local message

    if attempted == 0 then
        message = "No stacks were attached. Check that the items can be mailed."
    elseif unmatched == 0 and unexpected == 0 then
        message = "Attached " .. confirmed .. " " .. label .. " stack(s)."
    elseif confirmed > 0 then
        message = "Confirmed " .. confirmed .. " of " .. attempted .. " " .. label .. " stack(s) in the mail."
        if unmatched > 0 then
            message = message .. " Check the mail before sending: " .. unmatched .. " could not be confirmed."
        end
    else
        message = "No stacks were confirmed in the mail. Check that the items can be mailed."
    end

    if unexpected > 0 then
        message = message .. " Other attachments changed during the attempt; review the mail."
    end
    if state.cursorStuck then
        message = message .. " An item is on your cursor and was not moved."
    end
    return message
end

local function Finalize(state)
    if pending ~= state then
        return -- already finalised by the event or the guard timer, or the mailbox closed
    end
    pending = nil

    local confirmed, unmatched, unexpected = ns.ReconcileAttachments(state.beforeList, ReadNow(), state.attempted)
    ns.Print(ResultMessage(state, #confirmed, #unmatched, unexpected))

    if #confirmed > 0 and ns.OnAttachConfirmed then
        ns.OnAttachConfirmed(state.key, #confirmed)
    end
end

-- Called from the MAIL_SEND_INFO_UPDATE event handler. Finalises early once every
-- requested stack is confirmed; partial results wait for the guard timeout, since later
-- events may still confirm the remaining stacks.
function ns.OnMailSendInfoUpdate()
    local state = pending
    if state and #state.attempted > 0 and ConfirmedSoFar(state) == #state.attempted then
        Finalize(state)
    end
end

-- Mailbox closed: drop the pending state without reporting. Late events are then ignored.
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

    local beforeList = ReadNow()
    local free = MaxAttachments() - #beforeList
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

    local state = {
        key = key,
        label = label,
        beforeList = beforeList,
        attempted = {},
        cursorStuck = false,
    }
    pending = state
    local api = ns.WowItemApi()

    for _, candidate in ipairs(candidates) do
        -- Revalidate: the stack may have moved, changed or become locked since the scan.
        local current = api.getInfo(candidate.bag, candidate.slot)
        local stillValid = current ~= nil and current.itemID == candidate.itemID
            and not current.isLocked and not current.isBound
            and (current.stackCount or 1) == candidate.stackCount

        if CursorBusy() then
            state.cursorStuck = true
            break
        end
        if stillValid then
            C_Container.UseContainerItem(candidate.bag, candidate.slot)
            state.attempted[#state.attempted + 1] = candidate
            if CursorBusy() then
                -- The client left an item on the cursor. Stop; never pick up or drop items.
                state.cursorStuck = true
                break
            end
        end
    end

    if #state.attempted == 0 then
        Finalize(state)
        return
    end

    if C_Timer and C_Timer.After then
        C_Timer.After(GUARD_SECONDS, function()
            Finalize(state)
        end)
    end
end
