-- Representative material-classification fixtures.
-- By Aethelstan Eluneweald of The Iceni
--
-- Each record: name, classID, subClassID, expected (category key or nil), source, note.
-- classID/subClassID use the standard item numbering (Trade Goods = 7; subclasses as in
-- Classification.lua). Item IDs are deliberately omitted: they have not been validated
-- against Forever. The "source" field states how each record was justified:
--   wiki-example       : appears in Warcraft Wiki documentation (C_Item.GetItemInfoInstant)
--   standard-numbering : follows the standard subclass numbering; not yet seen in-client
--   unverified-client  : name and class are unverified on Forever; check with /mailstrom audit
-- Records marked unverified-client must be confirmed in-game before being treated as fact.
return {
    -- Cloth: raw cloth and bolts of cloth attach; finished tailoring gear does not.
    { name = "Silk Cloth",          classID = 7, subClassID = 5, expected = "cloth", source = "wiki-example" },
    { name = "Linen Cloth",         classID = 7, subClassID = 5, expected = "cloth", source = "standard-numbering" },
    { name = "Bolt of Linen Cloth", classID = 7, subClassID = 5, expected = "cloth", source = "standard-numbering", note = "bolts are intermediate ingredients" },
    { name = "Bolt of Silk Cloth",  classID = 7, subClassID = 5, expected = "cloth", source = "standard-numbering", note = "bolts are intermediate ingredients" },
    { name = "Linen Robe",          classID = 4, subClassID = 1, expected = nil,     source = "standard-numbering", note = "finished armour" },
    { name = "Mageweave Bag",       classID = 1, subClassID = 0, expected = nil,     source = "standard-numbering", note = "container, not trade goods" },

    -- Herbs: raw herbs only; finished alchemy products do not attach.
    { name = "Peacebloom",          classID = 7, subClassID = 9, expected = "herbs", source = "standard-numbering" },
    { name = "Mageroyal",           classID = 7, subClassID = 9, expected = "herbs", source = "standard-numbering" },
    { name = "Bloodthistle",        classID = 7, subClassID = 9, expected = "herbs", source = "standard-numbering" },
    { name = "Minor Healing Potion", classID = 0, subClassID = 1, expected = nil,    source = "standard-numbering", note = "finished consumable" },

    -- Cooking: raw ingredients attach; cooked food (consumable class) does not.
    { name = "Tough Wolf Meat",     classID = 7, subClassID = 8, expected = "cooking", source = "standard-numbering" },
    { name = "Raw Longjaw Mud Snapper", classID = 7, subClassID = 8, expected = "cooking", source = "unverified-client" },
    { name = "Smoked Desert Dumplings", classID = 0, subClassID = 5, expected = nil,  source = "standard-numbering", note = "cooked food" },
    { name = "Cooked Wolf Meat",   classID = 7, subClassID = 8, expected = nil,     source = "standard-numbering", note = "defensive guard: cooked name never attaches" },
    { name = "Raw Brilliant Smallfish", classID = 7, subClassID = 8, expected = "cooking", source = "unverified-client", note = "item ID 6291 found in the wiki Classic item database; Forever class not confirmed" },

    -- Ore: ores only; bars and stone do not.
    { name = "Copper Ore",          classID = 7, subClassID = 7, expected = "ore",   source = "standard-numbering" },
    { name = "Mithril Ore",         classID = 7, subClassID = 7, expected = "ore",   source = "standard-numbering" },
    { name = "Fel Iron Ore",       classID = 7, subClassID = 7, expected = "ore",   source = "standard-numbering" },
    { name = "Rough Stone",         classID = 7, subClassID = 7, expected = nil,     source = "standard-numbering", note = "stone is excluded" },
    { name = "Copper Bar",          classID = 7, subClassID = 7, expected = "bars",  source = "standard-numbering", note = "same subclass as ore; name decides" },

    -- Bars: smelted bars and ingots; ore and unrelated metal items do not.
    { name = "Copper Bar",          classID = 7, subClassID = 7, expected = "bars",  source = "standard-numbering" },
    { name = "Thorium Bar",         classID = 7, subClassID = 7, expected = "bars",  source = "standard-numbering" },
    { name = "Iron Ingot",          classID = 7, subClassID = 7, expected = "bars",  source = "unverified-client" },
    { name = "Iron Helm",           classID = 4, subClassID = 4, expected = nil,     source = "standard-numbering", note = "finished equipment" },
    { name = "Barbed Hook",         classID = 7, subClassID = 7, expected = nil,     source = "unverified-client", note = "name merely contains 'Bar'" },

    -- Leather: leather, hides and scales; finished armour does not.
    { name = "Light Leather",       classID = 7, subClassID = 6, expected = "leather", source = "standard-numbering" },
    { name = "Thick Leather",       classID = 7, subClassID = 6, expected = "leather", source = "standard-numbering" },
    { name = "Leather Belt",        classID = 4, subClassID = 2, expected = nil,     source = "standard-numbering", note = "finished armour" },

    -- Enchanting: dust, essences and shards.
    { name = "Strange Dust",        classID = 7, subClassID = 12, expected = "enchanting", source = "standard-numbering" },
    { name = "Greater Eternal Essence", classID = 7, subClassID = 12, expected = "enchanting", source = "standard-numbering" },
    { name = "Large Glowing Shard", classID = 7, subClassID = 12, expected = "enchanting", source = "standard-numbering" },
    { name = "Ring of Enchanted Fire", classID = 4, subClassID = 4, expected = nil,   source = "standard-numbering", note = "finished jewellery" },

    -- Gems: uncut ("Rough ") gems only; cut gems (class 3) and jewellery do not.
    { name = "Rough Blue Sapphire", classID = 7, subClassID = 4, expected = "gems",  source = "unverified-client", note = "'Rough ' naming unverified" },
    { name = "Rough Bloodstone",    classID = 7, subClassID = 4, expected = "gems",  source = "unverified-client", note = "'Rough ' naming unverified" },
    { name = "Blue Sapphire",       classID = 3, subClassID = 0, expected = nil,     source = "standard-numbering", note = "cut gem" },
    { name = "Shimmering Setting",  classID = 7, subClassID = 4, expected = nil,     source = "unverified-client", note = "jewelcrafting reagent that is not an uncut gem" },
    { name = "Malachite",         classID = 7, subClassID = 4, expected = "gems",  source = "unverified-client", note = "uncut gem without the Rough prefix" },
    { name = "Jade",              classID = 7, subClassID = 4, expected = "gems",  source = "unverified-client", note = "uncut gem without the Rough prefix" },
    { name = "Delicate Copper Wire", classID = 7, subClassID = 4, expected = nil, source = "unverified-client", note = "jewelcrafting reagent, not a gem" },
    { name = "Gold Setting",      classID = 7, subClassID = 4, expected = nil,     source = "unverified-client", note = "jewelcrafting reagent, not a gem" },
    { name = "Star Ruby",         classID = 3, subClassID = 0, expected = nil,     source = "standard-numbering", note = "cut gem, class 3" },
}
