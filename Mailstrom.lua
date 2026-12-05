-- Mailstrom v0.1.0
-- By Aethelstan Eluneweald of The Iceni
-- Quick attachment of trade skill materials for World of Warcraft: Forever.

local ADDON = "Mailstrom"
local MAX_ATTACH = ATTACHMENTS_MAX_SEND or 12
local TRADEGOODS = (Enum and Enum.ItemClass and Enum.ItemClass.Tradegoods) or 7
local GEM_CLASS = (Enum and Enum.ItemClass and Enum.ItemClass.Gem) or 3
local SUBCLASS = {
    jewelcrafting = 4, cloth = 5, leather = 6,
    metal = 7, meat = 8, herb = 9, enchanting = 12,
}

local categories = {
    { key = "cloth",      text = "Cloth" },
    { key = "herbs",      text = "Herbs" },
    { key = "cooking",    text = "Cooking" },
    { key = "ore",        text = "Ore" },
    { key = "bars",       text = "Bars" },
    { key = "leather",    text = "Leather" },
    { key = "enchanting", text = "Enchanting" },
    { key = "gems",       text = "Gems" },
}

-- Common vanilla-era uncooked fish. These are needed because not every fish is
-- classified as a trade good. This is an intentionally conservative list.
local rawFish = {
    [769] = true, [2674] = true, [2675] = true,
    [6291] = true, [6303] = true, [6308] = true, [6317] = true,
    [6358] = true, [6359] = true, [6361] = true, [6362] = true,
    [8365] = true, [12238] = true, [13754] = true, [13755] = true,
    [13756] = true, [13758] = true, [13759] = true, [13760] = true,
    [13888] = true, [13889] = true, [21153] = true,
}

local function Say(message)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cff7ec8e3" .. ADDON .. ":|r " .. message)
    end
end

local function IsMatchingItem(category, itemID, itemLink)
    if not itemID or not C_Item or not C_Item.GetItemInfoInstant then
        return false
    end
    local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(itemID)
    if category == "cooking" and rawFish[itemID] then
        return true
    end
    if classID ~= TRADEGOODS then
        return false
    end

    if category == "cloth" then return subClassID == SUBCLASS.cloth end
    if category == "herbs" then return subClassID == SUBCLASS.herb end
    if category == "leather" then return subClassID == SUBCLASS.leather end
    if category == "enchanting" then return subClassID == SUBCLASS.enchanting end
    if category == "cooking" then return subClassID == SUBCLASS.meat end
    if category == "gems" then
        -- Uncut gems are trade goods; cut/socketable gems generally have class 3.
        return subClassID == SUBCLASS.jewelcrafting and classID ~= GEM_CLASS
    end
    if category == "ore" or category == "bars" then
        if subClassID ~= SUBCLASS.metal then return false end
        -- Ore and bars share a subclass: use recognisable names rather than
        -- accidentally attaching stone and engineering materials.
        local name = (C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID))
        if not name and C_Item.GetItemInfo then
            name = C_Item.GetItemInfo(itemID)
        end
        if not name then return false end
        name = name:lower()
        if category == "ore" then
            return name:find(" ore", 1, true) ~= nil
        end
        return name:find(" bar", 1, true) ~= nil or name:find(" ingot", 1, true) ~= nil
    end
    return false
end

local function AttachmentCount()
    local count = 0
    if not GetSendMailItem then return count end
    for i = 1, MAX_ATTACH do
        local name = GetSendMailItem(i)
        if name then count = count + 1 end
    end
    return count
end

local function OnSendTab()
    return MailFrame and MailFrame:IsShown() and SendMailFrame and SendMailFrame:IsShown()
end

local function AttachCategory(key, label)
    if not OnSendTab() then return end
    if InCombatLockdown and InCombatLockdown() then
        Say("Cannot attach items during combat.")
        return
    end
    if CursorHasItem and CursorHasItem() then
        Say("Put down the item on your cursor first.")
        return
    end
    if not C_Container or not C_Container.GetContainerNumSlots
       or not C_Container.GetContainerItemInfo or not C_Container.UseContainerItem then
        Say("The required bag API is unavailable on this client.")
        return
    end

    local before = AttachmentCount()
    local free = MAX_ATTACH - before
    if free <= 0 then
        Say("No free attachment slots.")
        return
    end

    -- Gather candidates first; only then touch the mail. Do not split stacks.
    local candidates = {}
    for bag = 0, 4 do
        local numSlots = C_Container.GetContainerNumSlots(bag) or 0
        for slot = 1, numSlots do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID and not info.isLocked and not info.isBound
               and not info.hasLoot and IsMatchingItem(key, info.itemID, info.hyperlink) then
                candidates[#candidates + 1] = { bag = bag, slot = slot, itemID = info.itemID }
            end
        end
    end

    if #candidates == 0 then
        Say("No eligible " .. label:lower() .. " materials found.")
        return
    end

    -- UseContainerItem while the Send tab is open is the same attachment route
    -- as right-clicking a bag item. Calls happen in the hardware click handler;
    -- we never send mail or run further item-use calls from a timer.
    local tried = 0
    for _, candidate in ipairs(candidates) do
        if tried >= free then break end
        if not (CursorHasItem and CursorHasItem()) then
            local current = C_Container.GetContainerItemInfo(candidate.bag, candidate.slot)
            if current and current.itemID == candidate.itemID and not current.isLocked and not current.isBound then
                C_Container.UseContainerItem(candidate.bag, candidate.slot)
                tried = tried + 1
            end
        end
    end

    -- Count actual attachments after the game has handled inventory updates.
    if C_Timer and C_Timer.After then
        C_Timer.After(0.3, function()
            if not OnSendTab() then return end
            local attached = math.max(0, AttachmentCount() - before)
            if attached == 0 then
                Say("No stacks were attached. Check that the items can be mailed.")
            else
                Say("Attached " .. attached .. " " .. label:lower() .. " stack(s).")
            end
        end)
    end
end

local panel
local function UpdatePanel()
    if not panel then return end
    if OnSendTab() then panel:Show() else panel:Hide() end
end

local function CreatePanel()
    if panel or not MailFrame or not SendMailFrame then return end
    panel = CreateFrame("Frame", "MailstromPanel", MailFrame, "BackdropTemplate")
    panel:SetSize(120, 267)
    panel:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", 6, -35)
    panel:SetFrameStrata("DIALOG")
    panel:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })

    local heading = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    heading:SetPoint("TOP", panel, "TOP", 0, -9)
    heading:SetText("Mailstrom")

    for index, category in ipairs(categories) do
        local button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        button:SetSize(102, 25)
        button:SetPoint("TOP", panel, "TOP", 0, -25 - ((index - 1) * 29))
        button:SetText(category.text)
        button:SetScript("OnClick", function()
            AttachCategory(category.key, category.text)
        end)
    end
    panel:Hide()

    MailFrame:HookScript("OnShow", UpdatePanel)
    MailFrame:HookScript("OnHide", UpdatePanel)
    SendMailFrame:HookScript("OnShow", UpdatePanel)
    SendMailFrame:HookScript("OnHide", UpdatePanel)
    UpdatePanel()
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:RegisterEvent("MAIL_SHOW")
loader:RegisterEvent("MAIL_CLOSED")
loader:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" then
        -- MailFrame is load-on-demand in some clients.
        if name == "Blizzard_MailUI" or name == ADDON then
            CreatePanel()
        end
    elseif event == "MAIL_SHOW" then
        CreatePanel()
        UpdatePanel()
    elseif event == "MAIL_CLOSED" then
        UpdatePanel()
    end
end)
CreatePanel()
