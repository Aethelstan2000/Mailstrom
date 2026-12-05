-- Mailstrom 0.2.2 • Aethelstan Eluneweald of The Iceni
local addon, ns = ...
local panel

local function sync()
    if not panel then return end
    if ns.SendTab() then
        panel:Show()
    else
        panel:Hide()
        if ns.hideBook then ns.hideBook() end
        ns.attachments:cancel()
    end
end

local function setup()
    if panel or not MailFrame or not SendMailFrame then return end
    panel = CreateFrame("Frame", nil, MailFrame, "BackdropTemplate")
    panel:SetSize(132, 278)
    panel:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", 6, -34)
    panel:SetFrameStrata("DIALOG")
    panel:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    title:SetPoint("TOP", 0, -10)
    title:SetText("Mailstrom")

    for index, category in ipairs(ns.categories) do
        local button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        button:SetSize(114, 24)
        button:SetPoint("TOP", 0, -28 - (index - 1) * 27)
        button:SetText(category.name)
        local key, name = category.key, category.name
        button:SetScript("OnEnter", function(self)
            if not GameTooltip then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(name)
            GameTooltip:AddLine("Attaches whole stacks while each move is confirmed immediately.", 1, 1, 1, true)
            GameTooltip:AddLine("If confirmation is delayed, wait for it and click again.", 1, 1, 1, true)
            GameTooltip:AddLine("Without the mail-busy API, each click attempts one stack.", 1, 1, 1, true)
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        button:SetScript("OnClick", function()
            ns.Try(function() ns.attachments:attach(key, name) end)
        end)
    end
    if ns.createBook then ns.createBook(panel) end
    ns.WatchSubject()
    MailFrame:HookScript("OnShow", sync)
    MailFrame:HookScript("OnHide", sync)
    SendMailFrame:HookScript("OnShow", sync)
    SendMailFrame:HookScript("OnHide", sync)
    sync()
end

local events = CreateFrame("Frame")
for _, name in ipairs({ "ADDON_LOADED", "MAIL_SHOW", "MAIL_CLOSED", "MAIL_SEND_INFO_UPDATE",
    "MAIL_SEND_SUCCESS", "MAIL_FAILED", "BAG_UPDATE_DELAYED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD",
    "GUILD_ROSTER_UPDATE", "PLAYER_GUILD_UPDATE", "FRIENDLIST_UPDATE" }) do
    -- An unavailable event must not prevent the other features from loading.
    pcall(events.RegisterEvent, events, name)
end

events:SetScript("OnEvent", function(_, event, arg)
    if ns.addressEvent then ns.addressEvent(event, arg) end
    if event == "ADDON_LOADED" and (arg == addon or arg == "Blizzard_MailFrame") then
        setup()
    elseif event == "MAIL_SHOW" then
        setup()
        sync()
    elseif event == "MAIL_CLOSED" or event == "MAIL_SEND_SUCCESS" then
        ns.attachments:cancel()
        if ns.hideBook then ns.hideBook() end
        sync()
    elseif event == "MAIL_FAILED" then
        ns.Try(function() ns.attachments:poll(true) end)
    elseif event == "MAIL_SEND_INFO_UPDATE" or event == "BAG_UPDATE_DELAYED" then
        ns.Try(function() ns.attachments:poll(false) end)
    end
end)
setup()
