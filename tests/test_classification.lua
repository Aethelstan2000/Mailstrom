-- Classification tests: positive and negative cases for every category.
-- By Aethelstan Eluneweald of The Iceni
return function(H)
    local ns = H.loadAddon({ "Core.lua", "Classification.lua" })
    local fixtures = dofile("tests/fixtures/materials.lua")

    H.add("fixtures classify as expected", function()
        for _, record in ipairs(fixtures) do
            local actual = ns.Classify({ classID = record.classID, subClassID = record.subClassID, name = record.name })
            H.eq(actual, record.expected, record.name .. " (" .. record.source .. ")")
        end
    end)

    H.add("every category has positive and negative coverage", function()
        local positives, negatives = {}, {}
        for _, record in ipairs(fixtures) do
            if record.expected then
                positives[record.expected] = (positives[record.expected] or 0) + 1
            else
                negatives[#negatives + 1] = record
            end
        end
        for _, category in ipairs(ns.Categories) do
            H.truthy((positives[category.key] or 0) >= 2, category.label .. " needs at least two positive fixtures")
        end
        H.truthy(#negatives >= 8, "need several negative fixtures")
    end)

    H.add("bolts of cloth are cloth", function()
        H.eq(ns.Classify({ classID = 7, subClassID = 5, name = "Bolt of Linen Cloth" }), "cloth")
    end)

    H.add("cooked food never classifies as cooking", function()
        H.eq(ns.Classify({ classID = 0, subClassID = 5, name = "Smoked Desert Dumplings" }), nil)
    end)

    H.add("cut gems never classify as gems", function()
        H.eq(ns.Classify({ classID = 3, subClassID = 0, name = "Rough Blue Sapphire" }), nil)
    end)

    H.add("ore and bars are separated by name, sharing one subclass", function()
        H.eq(ns.Classify({ classID = 7, subClassID = 7, name = "Mithril Ore" }), "ore")
        H.eq(ns.Classify({ classID = 7, subClassID = 7, name = "Mithril Bar" }), "bars")
    end)

    H.add("stone and unnamed metal items are skipped", function()
        H.eq(ns.Classify({ classID = 7, subClassID = 7, name = "Rough Stone" }), nil)
        H.eq(ns.Classify({ classID = 7, subClassID = 7, name = nil }), nil)
    end)

    H.add("missing or non-trade-goods input returns nil", function()
        H.eq(ns.Classify(nil), nil)
        H.eq(ns.Classify({ classID = 4, subClassID = 5, name = "Linen Cloth" }), nil)
    end)

    H.add("uncut gems are recognised without the Rough prefix (issue #5)", function()
        H.eq(ns.Classify({ classID = 7, subClassID = 4, name = "Malachite" }), "gems")
        H.eq(ns.Classify({ classID = 7, subClassID = 4, name = "Rough Bloodstone" }), "gems")
    end)

    H.add("jewelcrafting reagents that are not gems are excluded (issue #5)", function()
        H.eq(ns.Classify({ classID = 7, subClassID = 4, name = "Delicate Copper Wire" }), nil)
        H.eq(ns.Classify({ classID = 7, subClassID = 4, name = "Gold Setting" }), nil)
        H.eq(ns.Classify({ classID = 7, subClassID = 4, name = "Silver Chain" }), nil)
    end)

    H.add("nameless jewelcrafting items are skipped rather than guessed (issue #5)", function()
        H.eq(ns.Classify({ classID = 7, subClassID = 4, name = nil }), nil)
        H.eq(ns.Classify({ classID = 7, subClassID = 4, name = "" }), nil)
    end)

    H.add("cooked-named meat never classifies as cooking (issue #4)", function()
        H.eq(ns.Classify({ classID = 7, subClassID = 8, name = "Cooked Wolf Meat" }), nil)
        H.eq(ns.Classify({ classID = 7, subClassID = 8, name = "Tough Wolf Meat" }), "cooking")
    end)

    H.add("raw fish classify by subclass, not by the unvalidated ID list (issue #4)", function()
        H.eq(ns.Classify({ classID = 7, subClassID = 8, name = "Raw Brilliant Smallfish" }), "cooking")
        H.eq(ns.Classify({ classID = 0, subClassID = 0, name = "Raw Brilliant Smallfish" }), nil)
    end)

    H.add("unvalidated raw fish are reported but not classified", function()
        H.truthy(ns.PendingFish[769], "pending fish table keeps the prototype IDs for audit")
        H.eq(ns.Classify({ classID = 0, subClassID = 0, name = "Raw Fish" }), nil)
    end)
end
