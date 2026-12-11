local _, ns = ...

-- WoW Forever 1.60 class proficiencies, including skills learned at a later
-- level or from weapon masters. This is deliberately NOT a current-level test.
-- Sources and omissions are described in docs/BOE_GEAR.md.
local weapons = {
    WARRIOR = {0,1,2,3,4,5,6,7,8,10,13,15,16,18},
    PALADIN = {0,1,4,5,6,7,8},
    HUNTER = {0,1,2,3,6,7,8,10,13,15,16,18},
    ROGUE = {0,2,3,4,7,13,15,16,18},
    PRIEST = {4,10,15,19},
    SHAMAN = {0,1,4,5,10,13,15},
    MAGE = {7,10,15,19},
    WARLOCK = {7,10,15,19},
    DRUID = {4,5,6,10,13,15},
}
local armour = {
    WARRIOR=4, PALADIN=4, HUNTER=3, ROGUE=2, PRIEST=1,
    SHAMAN=3, MAGE=1, WARLOCK=1, DRUID=2,
}
local shield = { WARRIOR=true, PALADIN=true, SHAMAN=true }
local relic = { [7]="PALADIN", [8]="DRUID", [9]="SHAMAN" }
local armourSlots = {
    INVTYPE_HEAD=true, INVTYPE_SHOULDER=true, INVTYPE_CHEST=true,
    INVTYPE_ROBE=true, INVTYPE_WAIST=true, INVTYPE_LEGS=true,
    INVTYPE_FEET=true, INVTYPE_WRIST=true, INVTYPE_HAND=true,
}
local weaponSlots = {
    INVTYPE_WEAPON=true, INVTYPE_2HWEAPON=true, INVTYPE_WEAPONMAINHAND=true,
    INVTYPE_WEAPONOFFHAND=true, INVTYPE_RANGED=true,
    INVTYPE_RANGEDRIGHT=true, INVTYPE_THROWN=true,
}
local recognisedWeapons = {}
for _, subclass in ipairs({0,1,2,3,4,5,6,7,8,10,13,15,16,18,19}) do
    recognisedWeapons[subclass] = true
end
local permitted = {}
for class, list in pairs(weapons) do
    permitted[class] = {}
    for _, subclass in ipairs(list) do permitted[class][subclass] = true end
end

-- Return true ONLY for class-incompatible gear. Unknown types fail closed.
-- Jewellery, capes, training/level restrictions and stats are not reasons.
function ns.IsUnusableBOE(class, quality, classID, subclass, bind, equipLoc)
    if not armour[class] or (quality ~= 2 and quality ~= 3) or bind ~= 2 then return false end
    if classID == 2 and weaponSlots[equipLoc] then
        return recognisedWeapons[subclass] == true and not permitted[class][subclass]
    end
    if classID == 4 then
        if armourSlots[equipLoc] and type(subclass) == "number"
            and subclass >= 1 and subclass <= 4 then
            return subclass > armour[class]
        elseif subclass == 6 and equipLoc == "INVTYPE_SHIELD" then
            return not shield[class]
        elseif relic[subclass] and equipLoc == "INVTYPE_RELIC" then
            return relic[subclass] ~= class
        end
    end
    return false
end
