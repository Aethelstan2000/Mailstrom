-- Mailstrom v0.3.0
-- By Aethelstan Eluneweald of The Iceni
-- Quick attachment of trade skill materials for World of Warcraft: Forever.
-- Bootstrap: wires WoW events to the addon modules. Loaded last.
local ADDON, ns = ...

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:RegisterEvent("PLAYER_LOGIN")
loader:RegisterEvent("MAIL_SHOW")
loader:RegisterEvent("MAIL_CLOSED")
loader:RegisterEvent("MAIL_SEND_INFO_UPDATE")
loader:RegisterEvent("GUILD_ROSTER_UPDATE")
loader:RegisterEvent("FRIENDLIST_UPDATE")
loader:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" then
        if name == ADDON then
            -- SavedVariables are available once this addon has loaded.
            MailstromDB = ns.EnsureDB(MailstromDB)
            ns.db = MailstromDB
        end
        -- MailFrame is load-on-demand in some clients.
        if name == "Blizzard_MailUI" or name == ADDON then
            ns.CreatePanel()
        end
    elseif event == "PLAYER_LOGIN" then
        if ns.db then
            ns.RecordCurrentCharacter(ns.db)
        end
    elseif event == "MAIL_SHOW" then
        ns.CreatePanel()
        ns.UpdatePanel()
    elseif event == "MAIL_CLOSED" then
        ns.OnMailClosed()
        ns.UpdatePanel()
    elseif event == "MAIL_SEND_INFO_UPDATE" then
        ns.OnMailSendInfoUpdate()
    elseif event == "GUILD_ROSTER_UPDATE" or event == "FRIENDLIST_UPDATE" then
        ns.OnRosterChanged()
    end
end)

ns.CreatePanel()
