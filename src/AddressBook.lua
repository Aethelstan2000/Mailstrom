local _, ns = ...

ns.groups = { "Alts", "Guild", "Friends", "Saved" }

local function trim(value)
    if type(value) ~= "string" then return end
    return value:match("^%s*(.-)%s*$")
end

local function fold(value)
    return (strlower or string.lower)(value)
end

local function realmName(value)
    value = trim(value)
    if not value or not value:find("[%w\128-\255]") or value:find("[^%w '\128-\255]") then return end
    return (value:gsub(" ", ""))
end
ns.RealmName = realmName

-- Observed realm metadata is not recipient text. Only the player observation
-- has current verification; pre-0.2.2 split alt records are inferred.
function ns.Address(value, observedRealm, originHint)
    local raw = trim(value)
    if not raw or raw == "" or #raw > 96 then return end
    local name, explicit = raw:match("^([^-]+)%-([^-]+)$")
    name = name or raw
    if name:find("[^%a '\128-\255]") or not name:find("[%a\128-\255]")
        or name:sub(1, 1) == " " or name:sub(-1) == " " then return end
    local realm = realmName(explicit or observedRealm)
    if explicit and (not realm or explicit ~= trim(explicit)) then return end
    local origin = explicit and "explicit" or
        (realm and (originHint == "verified" and "verified" or "inferred") or "unknown")
    local nameKey = fold(name)
    return { key = realm and fold(name .. "-" .. realm) or nil,
        nameKey = nameKey, name = name, realm = realm, realmOrigin = origin,
        address = raw, qualified = explicit ~= nil }
end

local function savedKey(entry)
    return entry.qualified and ("qualified:" .. entry.address) or ("bare:" .. entry.nameKey)
end

function ns.NewBook(storage)
    local self = { storage = storage }

    function self:remember(name, realm, guid)
        local own = ns.Address(name, realm, "verified")
        if not own then return end
        local record = type(guid) == "string" and guid ~= "" and ("player:" .. guid)
            or (own.key and ("qualified:" .. own.key) or ("observed:" .. own.nameKey))
        self.own, self.ownRecord = own, record
        self.storage.alts[record] = { address = own.address, realm = own.realm }
    end

    function self:save(text, replaceKey)
        local entry = ns.Address(text)
        if not entry then return false, "Enter a character name, optionally followed by -Realm." end
        local saved = self.storage.saved
        local key = savedKey(entry)
        if replaceKey and not saved[replaceKey] then return false, "That saved address no longer exists." end
        for existingKey, record in pairs(saved) do
            local existing = type(record) == "table" and ns.Address(record.address)
            if existingKey ~= replaceKey and (existingKey == key or (existing and savedKey(existing) == key)) then
                return false, "That address is already saved."
            end
        end
        if replaceKey then saved[replaceKey] = nil end
        saved[key] = { address = entry.address }
        return true
    end

    function self:remove(key)
        if key and self.storage.saved[key] then
            self.storage.saved[key] = nil
            return true
        end
        return false
    end

    function self:rows(guild, friends, group, search, liveAlts)
        local byKey, all, result, nameCounts = {}, {}, {}, {}
        local function add(entry, source, recordKey, legacy, native)
            if not entry then return end
            if source == "Alts" and self.own and
                (self.ownRecord == recordKey or (entry.key and self.own.key == entry.key)) then
                return
            end
            -- A row's destination is immutable. Even realm-qualified
            -- spelling variants do not collapse into somebody else's text.
            -- Bare observations never identify another source's contact.
            local exact = entry.qualified and entry.address or nil
            local row = exact and byKey[exact]
            if not row then
                row = { key = exact and ("exact:" .. exact) or (source .. ":" .. tostring(recordKey)),
                    name = entry.name, nameKey = entry.nameKey, sources = {}, origins = {},
                    address = entry.address, realm = entry.realm, realmOrigin = entry.realmOrigin,
                    qualified = entry.qualified }
                if exact then byKey[exact] = row end
                all[#all + 1] = row
                nameCounts[row.nameKey] = (nameCounts[row.nameKey] or 0) + 1
            end
            if native then row.native = true end
            if legacy then row.legacy, row.previousAddress = true, legacy end
            if source == "Saved" then
                row.savedKey, row.savedText = recordKey, entry.address
                if legacy then
                    row.savedText = entry.name
                end
            end
            row.sources[source], row.origins[source] = true, entry.realmOrigin
        end

        local knownLocal = {}
        for key, value in pairs(self.storage.alts) do
            if type(value) == "table" then
                local entry = ns.Address(value.address, value.realm, "verified")
                -- 0.2.1 stored components and synthesised their destination.
                -- Keep the observed name; don't re-create that suffix.
                if not entry and not value.address then entry = ns.Address(value.name, value.realm) end
                add(entry, "Alts", key)
                if value.address and entry and not entry.qualified and entry.realmOrigin == "verified"
                    and self.own and self.own.realm and fold(entry.realm) == fold(self.own.realm) then
                    knownLocal[entry.address] = (knownLocal[entry.address] or 0) + 1
                end
            else
                -- The previous fallback realm API could have returned a layer
                -- label. Keep the old value for reference, never use it as To.
                local old = ns.Address(value)
                if old and not (self.own and self.own.nameKey == old.nameKey) then
                    add(ns.Address(old.name), "Alts", key, old.address)
                end
            end
        end
        local liveBare = {}
        for _, item in ipairs(liveAlts or {}) do
            if not item.entry.qualified then
                local address = item.entry.address
                liveBare[address] = (liveBare[address] or 0) + 1
            end
        end
        for i, item in ipairs(liveAlts or {}) do
            local entry = item.entry
            local ownLocal = item.sameRealm and self.own and self.own.nameKey == entry.nameKey
                and (not entry.qualified or (self.own.key and entry.key == self.own.key))
            -- Suppress a redundant suggestion only with exact text and two
            -- corroborating same-realm observations. Never synthesize a suffix.
            local alreadyKnown = item.sameRealm and not entry.qualified
                and knownLocal[entry.address] == 1 and liveBare[entry.address] == 1
            if not ownLocal and not alreadyKnown then
                add(entry, "Alts", "blizzard:" .. i, nil, true)
            end
        end
        for i, value in ipairs(guild or {}) do add(ns.Address(value), "Guild", i) end
        for i, value in ipairs(friends or {}) do add(ns.Address(value), "Friends", i) end
        for key, value in pairs(self.storage.saved) do
            if type(value) == "table" then
                add(ns.Address(value.address), "Saved", key)
            else
                -- 0.2.0 lost the distinction between typed and guessed realms.
                -- Preserve the old entry for editing but do not address mail to it.
                local old = ns.Address(value)
                if old then add(ns.Address(old.name), "Saved", key, old.address) end
            end
        end

        local needle = fold(trim(search) or "")
        for _, row in ipairs(all) do
            if row.legacy then
                row.blocked = row.savedKey and "Confirm this older saved address before using it."
                    or "Log into this alt again to record its current address."
            elseif not row.qualified and (nameCounts[row.nameKey] > 1
                or (self.own and self.own.nameKey == row.nameKey)) then
                row.blocked = "More than one contact has this name. Choose a realm-qualified entry."
            end
            if (not group or row.sources[group]) and fold(row.previousAddress or row.address):find(needle, 1, true) then
                local tags = {}
                for _, label in ipairs(ns.groups) do
                    if row.sources[label] then tags[#tags + 1] = label end
                end
                row.tags = table.concat(tags, ", ")
                result[#result + 1] = row
            end
        end
        table.sort(result, function(a, b)
            if a.nameKey == b.nameKey then
                if a.address == b.address then return a.key < b.key end
                return a.address < b.address
            end
            return a.nameKey < b.nameKey
        end)
        return result
    end
    return self
end
