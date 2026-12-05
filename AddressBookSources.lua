-- Mailstrom: WoW data sources for the address book (guild, friends, current character).
-- By Aethelstan Eluneweald of The Iceni
--
-- Guild and friends data is read live and never persisted. Every call is guarded so an
-- unavailable or empty API produces a status message instead of a Lua error.
local _, ns = ...

local ROSTER_REQUEST_INTERVAL = 15
local lastRosterRequest = -math.huge

-- Current character's key (used to exclude it from Alts).
function ns.CurrentCharacterKey()
    local name = UnitName and UnitName("player")
    local realm = GetNormalizedRealmName and GetNormalizedRealmName()
    if not name or not realm then
        return nil
    end
    return ns.CharacterKey(name, realm)
end

-- Called at login to remember this character as an alt.
function ns.RecordCurrentCharacter(db)
    local name = UnitName and UnitName("player")
    local normalized = GetNormalizedRealmName and GetNormalizedRealmName()
    local displayRealm = GetRealmName and GetRealmName()
    local classFile = select(2, UnitClass("player"))
    return ns.RecordCharacter(db, name, normalized, displayRealm, classFile, time and time() or 0)
end

-- Returns list, status. status is nil when the list is usable.
function ns.GatherGuild()
    if not IsInGuild or not IsInGuild() then
        return {}, "You are not in a guild."
    end
    local total = GetNumGuildMembers and GetNumGuildMembers() or 0
    if total == 0 then
        return {}, "The guild roster has not loaded yet."
    end
    local list = {}
    for index = 1, total do
        local fullName, _, _, _, _, _, _, _, isOnline = GetGuildRosterInfo(index)
        local name, realm = ns.SplitName(fullName)
        if name then
            list[#list + 1] = { name = name, realm = realm, online = isOnline and true or false }
        end
    end
    return list, nil
end

-- Asks the server for a fresh guild roster, at most once per interval.
function ns.RequestGuildRoster()
    local now = GetTime and GetTime() or 0
    if now - lastRosterRequest < ROSTER_REQUEST_INTERVAL then
        return
    end
    lastRosterRequest = now
    if C_GuildInfo and C_GuildInfo.GuildRoster then
        C_GuildInfo.GuildRoster()
    elseif GuildRoster then
        GuildRoster()
    end
end

-- Returns list, status for the friends list. Offline friends are included.
function ns.GatherFriends()
    local list = {}
    if C_FriendList and C_FriendList.GetNumFriends and C_FriendList.GetFriendInfoByIndex then
        local total = C_FriendList.GetNumFriends() or 0
        for index = 1, total do
            local info = C_FriendList.GetFriendInfoByIndex(index)
            if info and info.name then
                local name, realm = ns.SplitName(info.name)
                list[#list + 1] = { name = name, realm = realm, online = info.connected and true or false }
            end
        end
        return list, nil
    end
    if GetNumFriends and GetFriendInfo then
        local total = GetNumFriends() or 0
        for index = 1, total do
            local name, _, _, _, connected = GetFriendInfo(index)
            if name then
                local friendName, realm = ns.SplitName(name)
                list[#list + 1] = { name = friendName, realm = realm, online = connected and true or false }
            end
        end
        return list, nil
    end
    return {}, "The friends list is not available on this client."
end

function ns.RequestFriends()
    if C_FriendList and C_FriendList.ShowFriends then
        C_FriendList.ShowFriends()
    elseif ShowFriends then
        ShowFriends()
    end
end

-- Builds the full sources table for the address book view.
function ns.GatherSources(db)
    local guild, guildNote = ns.GatherGuild()
    local friends, friendsNote = ns.GatherFriends()
    return {
        alts = ns.AltSource(db),
        guild = guild,
        friends = friends,
        saved = ns.SavedSource(db),
        notes = { guild = guildNote, friends = friendsNote },
    }
end
