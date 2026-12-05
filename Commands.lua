-- Mailstrom: slash commands. Read-only diagnostics only.
-- By Aethelstan Eluneweald of The Iceni
local _, ns = ...

local MAX_LINES = 40

local function Audit()
    local snapshot = ns.BuildSnapshot(ns.WowItemApi(), ns.BagIDs)
    local counts, pendingFish, tradeGoods = {}, 0, 0
    local lines = {}

    for _, entry in ipairs(snapshot) do
        if ns.PendingFish[entry.itemID] then
            pendingFish = pendingFish + 1
        end
        if entry.classID == 7 then
            tradeGoods = tradeGoods + 1
            local category = ns.Classify(entry)
            local result = category and ns.LabelFor(category) or "none"
            if category then
                counts[category] = (counts[category] or 0) + 1
            end
            local bound = entry.isBound and " bound" or ""
            lines[#lines + 1] = string.format("%d:%d %s [%d/%s] -> %s%s",
                entry.bag, entry.slot, tostring(entry.name or "?"),
                entry.classID, tostring(entry.subClassID), result, bound)
        end
    end

    ns.Print("Audit: " .. #snapshot .. " bag stack(s), " .. tradeGoods .. " trade good(s).")
    for _, category in ipairs(ns.Categories) do
        ns.Print("  " .. category.label .. ": " .. (counts[category.key] or 0))
    end
    if pendingFish > 0 then
        ns.Print("  Unvalidated raw fish IDs present: " .. pendingFish .. " (not attached)")
    end
    for index, line in ipairs(lines) do
        if index > MAX_LINES then
            ns.Print("  ... " .. (#lines - MAX_LINES) .. " more trade good(s) not shown.")
            break
        end
        ns.Print("  " .. line)
    end
end

local function Help()
    ns.Print("Commands: /mailstrom audit (list bag trade goods and their categories), /mailstrom help")
end

SLASH_MAILSTROM1 = "/mailstrom"
SlashCmdList["MAILSTROM"] = function(message)
    local command = (message or ""):lower():match("^%s*(%S*)") or ""
    if command == "audit" then
        Audit()
    else
        Help()
    end
end
