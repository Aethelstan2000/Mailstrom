-- Mailstrom: category panel shown beside the Send Mail tab.
-- By Aethelstan Eluneweald of The Iceni
local _, ns = ...

local panel

function ns.UpdatePanel()
    if not panel then return end
    if ns.IsSendTabOpen() then
        panel:Show()
    else
        panel:Hide()
        ns.HideRecipients()
    end
end

-- Creates the panel once. Returns false until the Blizzard mail frames exist.
function ns.CreatePanel()
    if panel then return true end
    if not MailFrame or not SendMailFrame then return false end

    panel = CreateFrame("Frame", "MailstromPanel", MailFrame, "BackdropTemplate")
    panel:SetSize(120, 296)
    panel:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", 6, -35)
    -- Match the mailbox strata so the panel does not cover other essential UI.
    panel:SetFrameStrata(MailFrame:GetFrameStrata())
    panel:SetFrameLevel(MailFrame:GetFrameLevel() + 10)
    panel:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })

    local heading = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    heading:SetPoint("TOP", panel, "TOP", 0, -9)
    heading:SetText("Mailstrom")

    for index, category in ipairs(ns.Categories) do
        local button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        button:SetSize(102, 25)
        button:SetPoint("TOP", panel, "TOP", 0, -25 - ((index - 1) * 29))
        button:SetText(category.label)
        button:SetScript("OnClick", function()
            ns.AttachCategory(category.key)
        end)
    end

    -- Address book sits below the material buttons so they keep their positions.
    local recipients = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    recipients:SetSize(102, 22)
    recipients:SetPoint("TOP", panel, "TOP", 0, -262)
    recipients:SetText("Recipients")
    recipients:SetScript("OnClick", function()
        ns.ToggleRecipients(panel)
    end)

    panel:Hide()

    MailFrame:HookScript("OnShow", ns.UpdatePanel)
    MailFrame:HookScript("OnHide", ns.UpdatePanel)
    SendMailFrame:HookScript("OnShow", ns.UpdatePanel)
    SendMailFrame:HookScript("OnHide", ns.UpdatePanel)
    ns.UpdatePanel()
    return true
end
