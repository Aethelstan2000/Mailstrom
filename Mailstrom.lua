-- Mailstrom v0.1.1
-- By Aethelstan Eluneweald of The Iceni
-- Quick attachment of trade skill materials for World of Warcraft: Forever.
-- Bootstrap: wires WoW events to the addon modules. Loaded last.
local ADDON, ns = ...

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:RegisterEvent("MAIL_SHOW")
loader:RegisterEvent("MAIL_CLOSED")
loader:RegisterEvent("MAIL_SEND_INFO_UPDATE")
loader:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" then
        -- MailFrame is load-on-demand in some clients.
        if name == "Blizzard_MailUI" or name == ADDON then
            ns.CreatePanel()
        end
    elseif event == "MAIL_SHOW" then
        ns.CreatePanel()
        ns.UpdatePanel()
    elseif event == "MAIL_CLOSED" then
        ns.OnMailClosed()
        ns.UpdatePanel()
    elseif event == "MAIL_SEND_INFO_UPDATE" then
        ns.OnMailSendInfoUpdate()
    end
end)

ns.CreatePanel()
