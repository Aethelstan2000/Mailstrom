-- Mailstrom: pure candidate selection (no WoW globals used here).
-- By Aethelstan Eluneweald of The Iceni
local _, ns = ...

-- Backpack (0), equipped bags (1-4) and the reagent bag (5). Empty or absent bags report
-- zero slots, so including 5 is harmless on clients without a reagent bag.
ns.BagIDs = { 0, 1, 2, 3, 4, 5 }

-- getSendItem(index) returns the attached item name, or nil for an empty attachment slot.
function ns.CountAttachments(getSendItem, maxSlots)
    local count = 0
    for index = 1, maxSlots do
        if getSendItem(index) then
            count = count + 1
        end
    end
    return count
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
