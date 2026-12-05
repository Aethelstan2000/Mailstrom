local _, ns = ...

ns.categories = {
    { key = "cloth", name = "Cloth" },
    { key = "herbs", name = "Herbs" },
    { key = "cooking", name = "Cooking" },
    { key = "ore", name = "Ore" },
    { key = "bars", name = "Bars" },
    { key = "leather", name = "Leather" },
    { key = "enchanting", name = "Enchanting" },
    { key = "gems", name = "Gems" },
}

function ns.Classify(category, id, class, subclass)
    local material = ns.materialIDs[id]
    return material ~= nil and material[category] == true
        and material[1] == class and material[2] == subclass
end
