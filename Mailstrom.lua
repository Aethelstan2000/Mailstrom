-- Mailstrom 0.3.0 • Aethelstan Eluneweald of The Iceni
local addon, ns = ...
local panel, gearPreview

local function sync()
    if not panel then return end
    if ns.SendTab() then
        panel:Show()
    else
        panel:Hide()
        if ns.hideBook then ns.hideBook() end
        if gearPreview then gearPreview:Hide() end
        ns.attachments:cancel()
    end
end

local function previewBOE()
    if not ns.SendTab() then return end
    if gearPreview and gearPreview:IsShown() then gearPreview:Hide(); return end
    local preview, message = ns.attachments:previewGear()
    if not preview then ns.Report(message or "Could not inspect gear."); return end
    if not gearPreview then
        local popup = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
        popup:SetSize(380, 292)
        popup:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        popup:SetFrameStrata("FULLSCREEN_DIALOG")
        popup:SetBackdrop({
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 12,
            insets = {left=3,right=3,top=3,bottom=3},
        })
        popup:EnableMouse(true)
        popup.header = popup:CreateFontString(nil,"OVERLAY","GameFontNormal")
        popup.header:SetPoint("TOP",0,-15)
        popup.header:SetText("Unusable BOE gear")
        popup.lines = {}
        for i=1,8 do
            local line = popup:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
            line:SetPoint("TOPLEFT",20,-38-(i-1)*23)
            line:SetPoint("RIGHT",-16,0)
            line:SetJustifyH("LEFT")
            line:SetWordWrap(false)
            popup.lines[i] = line
        end
        popup.summary = popup:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
        popup.summary:SetPoint("BOTTOM",0,48)
        popup.summary:SetText("")
        local confirm = CreateFrame("Button",nil,popup,"UIPanelButtonTemplate")
        confirm:SetSize(126,24)
        confirm:SetPoint("BOTTOMLEFT",42,14)
        confirm:SetText("Attach gear")
        confirm:SetScript("OnClick",function()
            popup:Hide()
            ns.Try(function() ns.attachments:attach("boeGear","BOE Gear") end)
        end)
        popup.confirm = confirm
        local cancel = CreateFrame("Button",nil,popup,"UIPanelButtonTemplate")
        cancel:SetSize(100,24)
        cancel:SetPoint("BOTTOMRIGHT",-42,14)
        cancel:SetText("Cancel")
        cancel:SetScript("OnClick",function() popup:Hide() end)
        local previous = CreateFrame("Button",nil,popup,"UIPanelButtonTemplate")
        previous:SetSize(70,21)
        previous:SetPoint("BOTTOMLEFT",20,67)
        previous:SetText("Previous")
        popup.previous = previous
        local nextPage = CreateFrame("Button",nil,popup,"UIPanelButtonTemplate")
        nextPage:SetSize(70,21)
        nextPage:SetPoint("BOTTOMRIGHT",-20,67)
        nextPage:SetText("Next")
        popup.nextPage = nextPage
        popup.page = 1
        popup.render = function()
            local total = #popup.items
            local pages = math.max(1,math.ceil(total/8))
            popup.page = math.max(1,math.min(popup.page,pages))
            for i,line in ipairs(popup.lines) do
                local item = popup.items[(popup.page-1)*8+i]
                if item then
                    local name = C_Item.GetItemInfo(item.link)
                    if type(name) ~= "string" or name == "" then name = "Item #" .. item.id end
                    line:SetText(("%d. %s x%d"):format((popup.page-1)*8+i,name,item.count))
                else
                    line:SetText("")
                end
            end
            popup.summary:SetText(("%d eligible stack%s; %d free slot%s; page %d/%d"):format(
                total,total==1 and "" or "s",popup.free,popup.free==1 and "" or "s",
                popup.page,pages))
            popup.confirm:SetEnabled(total>0 and popup.free>0)
            popup.previous:SetEnabled(popup.page>1)
            popup.nextPage:SetEnabled(popup.page<pages)
        end
        previous:SetScript("OnClick",function() popup.page=popup.page-1;popup.render() end)
        nextPage:SetScript("OnClick",function() popup.page=popup.page+1;popup.render() end)
        popup:Hide()
        gearPreview = popup
    end
    gearPreview.items,gearPreview.free,gearPreview.page = preview.items,preview.free,1
    gearPreview.render()
    gearPreview:Show()
end

local function setup()
    if panel or not MailFrame or not SendMailFrame then return end
    panel = CreateFrame("Frame", nil, MailFrame, "BackdropTemplate")
    panel:SetSize(132, 310)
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
            GameTooltip:AddLine("Attaches whole stacks in bag order, up to the free mail slots.", 1, 1, 1, true)
            GameTooltip:AddLine("Wait for confirmation before clicking again.", 1, 1, 1, true)
            GameTooltip:AddLine("Some clients may require another click when confirmation is delayed.", 1, 1, 1, true)
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        button:SetScript("OnClick", function()
            ns.Try(function() ns.attachments:attach(key, name) end)
        end)
    end
    local gearButton = CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
    gearButton:SetSize(114,24)
    gearButton:SetPoint("TOP",0,-244)
    gearButton:SetText("BOE Gear")
    gearButton:SetScript("OnClick",function() ns.Try(previewBOE) end)
    gearButton:SetScript("OnEnter",function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetText("Unusable BOE Gear")
        GameTooltip:AddLine("Green and blue Bind-on-Equip armour and weapons your class can never use.",1,1,1,true)
        GameTooltip:AddLine("Shows a preview before attaching. Temporary level or skill restrictions do not count.",1,1,1,true)
        GameTooltip:Show()
    end)
    gearButton:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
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
        ns.Try(function() ns.attachments:onFailure() end)
    elseif event == "MAIL_SEND_INFO_UPDATE" or event == "BAG_UPDATE_DELAYED" then
        ns.Try(function() ns.attachments:poll(false) end)
    end
end)
setup()
