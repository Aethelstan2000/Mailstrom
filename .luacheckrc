std = "lua51"
max_line_length = 120
exclude_files = { ".kilo" }

-- WoW globals the addon reads or writes. Keep this list aligned with the APIs in docs/API_NOTES.md.
globals = {
    "MailstromDB",      -- SavedVariables
    "SLASH_MAILSTROM1", -- slash command registration
    "SlashCmdList",     -- slash command table
}

read_globals = {
    -- Frames and client functions
    "CreateFrame", "MailFrame", "SendMailFrame", "SendMailNameEditBox", "SendMailSubjectEditBox",
    "DEFAULT_CHAT_FRAME", "UIParent",
    -- Containers and items
    "C_Container", "C_Item", "C_Timer", "C_GuildInfo", "C_FriendList", "Enum",
    -- Mail and cursor
    "GetSendMailItem", "GetCursorInfo", "InCombatLockdown", "ATTACHMENTS_MAX_SEND",
    -- Guild, friends and identity
    "IsInGuild", "GetNumGuildMembers", "GetGuildRosterInfo", "GuildRoster",
    "GetNumFriends", "GetFriendInfo", "ShowFriends",
    "UnitName", "UnitClass", "GetNormalizedRealmName", "GetRealmName", "GetTime", "time",
}

files["tests/"] = {
    -- Test code stubs WoW globals and therefore assigns to them.
    globals = {
        "_G",
        "SendMailSubjectEditBox", "ATTACHMENTS_MAX_SEND", "InCombatLockdown", "GetCursorInfo",
        "GetSendMailItem", "C_Timer", "C_Item", "C_Container", "CreateFrame", "MailFrame",
        "SendMailFrame", "DEFAULT_CHAT_FRAME", "Enum", "SlashCmdList",
    },
    ignore = { "11", "212", "631" },
}
