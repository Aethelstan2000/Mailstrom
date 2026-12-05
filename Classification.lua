-- Mailstrom: pure material classification (no WoW globals used here).
-- By Aethelstan Eluneweald of The Iceni
--
-- Classification uses the item class/subclass numbers from C_Item.GetItemInfoInstant
-- (classID 7 = Trade Goods) and, only where subclasses are shared, a name suffix or
-- prefix. Unknown items return nil so they are never attached by mistake.
local _, ns = ...

local ITEM_CLASS_TRADEGOODS = (Enum and Enum.ItemClass and Enum.ItemClass.Tradegoods) or 7

local SUBCLASS = {
    jewelcrafting = 4,
    cloth = 5,
    leather = 6,
    metal = 7,       -- Metal & Stone: ores, bars and stone share this subclass
    meat = 8,        -- Meat: raw ingredients used for cooking
    herb = 9,
    enchanting = 12,
}

ns.Categories = {
    { key = "cloth",      label = "Cloth" },
    { key = "herbs",      label = "Herbs" },
    { key = "cooking",    label = "Cooking" },
    { key = "ore",        label = "Ore" },
    { key = "bars",       label = "Bars" },
    { key = "leather",    label = "Leather" },
    { key = "enchanting", label = "Enchanting" },
    { key = "gems",       label = "Gems" },
}

local labels = {}
for _, category in ipairs(ns.Categories) do
    labels[category.key] = category.label
end

function ns.LabelFor(key)
    return labels[key]
end

local function EndsWith(text, suffix)
    return text ~= nil and #text >= #suffix and text:sub(-#suffix) == suffix
end

local function StartsWith(text, prefix)
    return text ~= nil and text:sub(1, #prefix) == prefix
end

-- Jewelcrafting trade goods that are not uncut gems. This list is a heuristic and is
-- the main remaining uncertainty for the Gems category; see docs/API_NOTES.md.
local NON_GEM_JEWELCRAFTING = { " Setting", " Wire", " Chain", " Thread", " Clasp", " Band" }

local function ContainsAny(text, words)
    if not text then return false end
    for _, word in ipairs(words) do
        if text:find(word, 1, true) then return true end
    end
    return false
end

-- item: { classID, subClassID, name }. Returns a category key or nil.
function ns.Classify(item)
    if not item or item.classID ~= ITEM_CLASS_TRADEGOODS then
        return nil
    end
    local sub = item.subClassID
    local name = item.name

    if sub == SUBCLASS.cloth then return "cloth" end        -- raw cloth and bolts of cloth
    if sub == SUBCLASS.herb then return "herbs" end
    if sub == SUBCLASS.leather then return "leather" end
    if sub == SUBCLASS.enchanting then return "enchanting" end
    if sub == SUBCLASS.meat then
        -- Raw meat and fish share the Meat subclass. Cooked food is a consumable (class 0)
        -- and should never reach this point; the name check is a defensive second guard.
        if StartsWith(name, "Cooked ") then return nil end
        return "cooking"
    end

    if sub == SUBCLASS.metal then
        -- Ores are named "<Metal> Ore". Bars and ingots are named "<Metal> Bar"/"Ingot".
        -- Stone and other metal items match neither suffix and are skipped.
        if EndsWith(name, " Ore") then return "ore" end
        if EndsWith(name, " Bar") or EndsWith(name, " Ingot") then return "bars" end
        return nil
    end

    if sub == SUBCLASS.jewelcrafting then
        -- Uncut gems are Jewelcrafting trade goods whose names do not follow one pattern
        -- (for example "Rough Blue Sapphire" and "Malachite"). Cut gems are class 3 and are
        -- excluded above. Jewelcrafting trade goods that are not gems are excluded by
        -- name (settings, wire, chains, thread, clasps, bands). A nameless item is skipped.
        if not name or name == "" then return nil end
        if ContainsAny(name, NON_GEM_JEWELCRAFTING) then return nil end
        return "gems"
    end

    return nil
end

-- Raw fish IDs from the v0.1.0 prototype. NOT used for matching: none of them has been
-- validated against the Forever client. Kept so the audit command can report them.
ns.PendingFish = {
    [769] = true, [2674] = true, [2675] = true,
    [6291] = true, [6303] = true, [6308] = true, [6317] = true,
    [6358] = true, [6359] = true, [6361] = true, [6362] = true,
    [8365] = true, [12238] = true, [13754] = true, [13755] = true,
    [13756] = true, [13758] = true, [13759] = true, [13760] = true,
    [13888] = true, [13889] = true, [21153] = true,
}
