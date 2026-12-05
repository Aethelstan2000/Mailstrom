-- Mailstrom: pure candidate selection (no WoW globals used here).
-- By Aethelstan Eluneweald of The Iceni
local _, ns = ...

-- Backpack (0), equipped bags (1-4) and the reagent bag (5). Empty or absent bags report
-- zero slots, so including 5 is harmless on clients without a reagent bag.
ns.BagIDs = { 0, 1, 2, 3, 4, 5 }

-- getSendItem(index) mirrors GetSendMailItem: name, itemID, texture, count.
-- Returns the occupied attachment slots as { itemID, count, name } in slot order.
function ns.ReadAttachments(getSendItem, maxSlots)
    local attachments = {}
    for index = 1, maxSlots do
        local name, itemID, _, count = getSendItem(index)
        if name then
            attachments[#attachments + 1] = { itemID = itemID, count = count or 1, name = name }
        end
    end
    return attachments
end

function ns.CountAttachments(getSendItem, maxSlots)
    return #ns.ReadAttachments(getSendItem, maxSlots)
end

-- Confirms attempted stacks by identity, not by a change in total count.
--
-- before:   attachments read before the first attempt
-- after:    attachments read later
-- attempts: the stacks that were actually requested (entries with itemID and stackCount)
--
-- Each attempt is matched to a newly appearing attachment with the same itemID and count.
-- Returns confirmed (attempts that are present), unmatched (attempts not seen) and
-- unexpected (count of new attachments that match no attempt, such as manual changes).
function ns.ReconcileAttachments(before, after, attempts)
    local function Key(item)
        return tostring(item.itemID) .. ":" .. tostring(item.count)
    end

    local preexisting = {}
    for _, item in ipairs(before) do
        local key = Key(item)
        preexisting[key] = (preexisting[key] or 0) + 1
    end

    local newItems = {}
    for _, item in ipairs(after) do
        local key = Key(item)
        if (preexisting[key] or 0) > 0 then
            preexisting[key] = preexisting[key] - 1
        else
            newItems[#newItems + 1] = item
        end
    end

    local confirmed, unmatched = {}, {}
    for _, attempt in ipairs(attempts) do
        local found
        for index, item in ipairs(newItems) do
            if item.itemID == attempt.itemID and item.count == attempt.stackCount then
                found = index
                break
            end
        end
        if found then
            table.remove(newItems, found)
            confirmed[#confirmed + 1] = attempt
        else
            unmatched[#unmatched + 1] = attempt
        end
    end
    return confirmed, unmatched, #newItems
end

-- api must provide:
--   getNumSlots(bag) -> number
--   getInfo(bag, slot) -> { itemID, stackCount, isLocked, isBound, hasLoot, isFiltered, itemName } or nil
--   getClass(itemID) -> classID, subClassID
--   getName(itemID) -> name or nil
-- Returns entries in bag order, then slot order.
function ns.BuildSnapshot(api, bagIDs)
    local snapshot = {}
    for _, bag in ipairs(bagIDs) do
        local numSlots = api.getNumSlots(bag) or 0
        for slot = 1, numSlots do
            local info = api.getInfo(bag, slot)
            if info and info.itemID then
                local classID, subClassID = api.getClass(info.itemID)
                snapshot[#snapshot + 1] = {
                    bag = bag,
                    slot = slot,
                    itemID = info.itemID,
                    stackCount = info.stackCount or 1,
                    isLocked = info.isLocked,
                    isBound = info.isBound,
                    hasLoot = info.hasLoot,
                    isFiltered = info.isFiltered,
                    name = info.itemName or api.getName(info.itemID),
                    classID = classID,
                    subClassID = subClassID,
                }
            end
        end
    end
    return snapshot
end

-- Returns up to freeSlots whole, unlocked, mailable stacks matching the category.
-- Snapshot order is preserved. Stacks are never split or merged.
function ns.SelectCandidates(snapshot, category, freeSlots)
    local selected = {}
    if not freeSlots or freeSlots <= 0 then
        return selected
    end
    for _, entry in ipairs(snapshot) do
        if #selected >= freeSlots then
            break
        end
        if not entry.isLocked and not entry.isBound and not entry.hasLoot and not entry.isFiltered
            and ns.Classify(entry) == category then
            selected[#selected + 1] = entry
        end
    end
    return selected
end
