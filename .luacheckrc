std = "lua51"
max_line_length = 120
exclude_files = { ".kilo" }

-- Test code runs outside WoW and stubs globals; allow it to assign them.
files["tests/"] = {
    ignore = { "11", "212", "631" },
    globals = { "_G", "CreateFrame", "MailFrame", "SendMailFrame", "DEFAULT_CHAT_FRAME", "C_Container",
        "C_Item", "C_Timer", "GetSendMailItem", "GetCursorInfo", "InCombatLockdown",
        "ATTACHMENTS_MAX_SEND", "Enum", "SlashCmdList", "SendMailSubjectEditBox" },
}

globals = {
    -- Blizzard/WoW globals read or written by the addon.
    "CreateFrame", "MailFrame", "SendMailFrame", "DEFAULT_CHAT_FRAME",
    "C_Container", "C_Item", "C_Timer", "GetSendMailItem", "GetCursorInfo",
    "InCombatLockdown", "ATTACHMENTS_MAX_SEND", "Enum", "SlashCmdList",
    "SLASH_MAILSTROM1", "SendMailSubjectEditBox",
}

read_globals = {
    "UIParent",
}
