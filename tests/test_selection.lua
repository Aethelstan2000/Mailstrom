-- Candidate selection and attachment-capacity tests (pure logic, fake bag API).
-- By Aethelstan Eluneweald of The Iceni
return function(H)
    local ns = H.loadAddon({ "Core.lua", "Classification.lua", "Selection.lua" })

    -- Builds a fake bag API from a table: bags[bag] = { [slot] = info }, with item classes
    -- looked up by name in classes[name] = { classID, subClassID }.
    local function FakeApi(bags, classes)
        return {
            getNumSlots = function(bag)
                local count = 0
                for slot in pairs(bags[bag] or {}) do
                    if slot > count then count = slot end
                end
                return count
            end,
            getInfo = function(bag, slot)
                return bags[bag] and bags[bag][slot]
            end,
            getClass = function(itemID)
                local info = classes[itemID]
                return info.classID, info.subClassID
            end,
            getName = function(itemID)
                return classes[itemID].name
            end,
        }
    end

    local classes = {
        [1] = { name = "Linen Cloth", classID = 7, subClassID = 5 },
        [2] = { name = "Linen Robe", classID = 4, subClassID = 1 },
        [3] = { name = "Copper Ore", classID = 7, subClassID = 7 },
        [4] = { name = "Silk Cloth", classID = 7, subClassID = 5 },
        [5] = { name = "Bolt of Silk Cloth", classID = 7, subClassID = 5 },
        [6] = { name = "Peacebloom", classID = 7, subClassID = 9 },
    }

    local function Stack(itemID, stackCount, extra)
        local info = { itemID = itemID, stackCount = stackCount, itemName = classes[itemID].name }
        for key, value in pairs(extra or {}) do info[key] = value end
        return info
    end

    H.add("snapshot is ordered by bag then slot and includes class data", function()
        local api = FakeApi({
            [0] = { [1] = Stack(1, 5), [3] = Stack(2, 1) },
            [2] = { [1] = Stack(4, 3) },
        }, classes)
        local snapshot = ns.BuildSnapshot(api, { 0, 1, 2 })
        H.eq(#snapshot, 3)
        H.eq(snapshot[1].bag, 0); H.eq(snapshot[1].slot, 1)
        H.eq(snapshot[2].slot, 3)
        H.eq(snapshot[3].bag, 2)
        H.eq(snapshot[3].classID, 7)
        H.eq(snapshot[3].subClassID, 5)
    end)

    H.add("reagent bag and absent bags are harmless", function()
        local api = FakeApi({ [0] = { [1] = Stack(1, 2) } }, classes)
        local snapshot = ns.BuildSnapshot(api, ns.BagIDs)
        H.eq(#snapshot, 1, "only the backpack contains an item")
    end)

    H.add("selects only matching category stacks", function()
        local api = FakeApi({ [0] = { [1] = Stack(1, 2), [2] = Stack(2, 1), [3] = Stack(3, 4), [4] = Stack(6, 1) } }, classes)
        local snapshot = ns.BuildSnapshot(api, { 0 })
        local selected = ns.SelectCandidates(snapshot, "cloth", 12)
        H.eq(#selected, 1, "only Linen Cloth is cloth here")
        H.eq(selected[1].itemID, 1)
    end)

    H.add("fills at most the free slots and keeps bag order", function()
        local api = FakeApi({ [0] = { [1] = Stack(1, 1), [2] = Stack(4, 1), [3] = Stack(5, 1) } }, classes)
        local snapshot = ns.BuildSnapshot(api, { 0 })
        local selected = ns.SelectCandidates(snapshot, "cloth", 2)
        H.eq(#selected, 2)
        H.eq(selected[1].slot, 1)
        H.eq(selected[2].slot, 2)
    end)

    H.add("no free slots selects nothing", function()
        local api = FakeApi({ [0] = { [1] = Stack(1, 1) } }, classes)
        H.eq(#ns.SelectCandidates(ns.BuildSnapshot(api, { 0 }), "cloth", 0), 0)
    end)

    H.add("locked, soulbound, looted and filtered stacks are skipped", function()
        local api = FakeApi({ [0] = {
            [1] = Stack(1, 1, { isLocked = true }),
            [2] = Stack(4, 1, { isBound = true }),
            [3] = Stack(5, 1, { hasLoot = true }),
            [4] = Stack(1, 1, { isFiltered = true }),
            [5] = Stack(1, 3),
        } }, classes)
        local selected = ns.SelectCandidates(ns.BuildSnapshot(api, { 0 }), "cloth", 12)
        H.eq(#selected, 1, "only the unrestricted stack")
        H.eq(selected[1].slot, 5)
        H.eq(selected[1].stackCount, 3, "stacks are never split")
    end)

    H.add("bolts are included and finished armour is excluded", function()
        local api = FakeApi({ [0] = { [1] = Stack(2, 1), [2] = Stack(5, 2) } }, classes)
        local selected = ns.SelectCandidates(ns.BuildSnapshot(api, { 0 }), "cloth", 12)
        H.eq(#selected, 1)
        H.eq(selected[1].itemID, 5)
    end)

    H.add("counts attachments and never exceeds the limit", function()
        local attached = { "a", nil, "b", nil, "c" }
        H.eq(ns.CountAttachments(function(i) return attached[i] end, 12), 3)
        H.eq(ns.CountAttachments(function() return "x" end, 12), 12)
        H.eq(ns.CountAttachments(function() return nil end, 12), 0)
    end)

    H.add("a full mail leaves no free capacity", function()
        local full = ns.CountAttachments(function() return "x" end, 12)
        H.eq(12 - full, 0)
    end)
end
