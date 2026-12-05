-- Mailstrom: shared namespace and helpers.
-- By Aethelstan Eluneweald of The Iceni
-- Loaded first. Each file receives the addon name and a private namespace table.
local ADDON, ns = ...

ns.ADDON = ADDON

function ns.Print(message)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cff7ec8e3" .. ADDON .. ":|r " .. message)
    end
end

-- True only while the Send Mail tab of an open mailbox is visible.
function ns.IsSendTabOpen()
    return MailFrame ~= nil and SendMailFrame ~= nil
        and MailFrame:IsShown() and SendMailFrame:IsShown()
end
