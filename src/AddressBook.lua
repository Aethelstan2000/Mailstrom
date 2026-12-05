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

-- verifiedRealm is only supplied for the player whose identity was read
-- directly from the client, never for a bare roster or manually typed name.
function ns.Address(value, verifiedRealm)
    local raw = trim(value)
    if not raw or raw == "" or #raw > 96 then return end
    local name, explicit = raw:match("^([^-]+)%-([^-]+)$")
    name = name or raw
    if name:find("[^%a '\128-\255]") or not name:find("[%a\128-\255]")
        or name:sub(1, 1) == " " or name:sub(-1) == " " then return end
    local realm = realmName(explicit or verifiedRealm)
    if explicit and (not realm or explicit ~= trim(explicit)) then return end
    local origin = explicit and "explicit" or (realm and "inferred" or "unknown")
    local address = origin == "inferred" and (name .. "-" .. realm) or raw
    local nameKey = fold(name)
    return { key = realm and fold(name .. "-" .. realm) or nil,
        nameKey = nameKey, name = name, realm = realm, realmOrigin = origin, address = address }
end

local function savedKey(entry)
    return entry.key and ("qualified:" .. entry.key) or ("bare:" .. entry.nameKey)
end

function ns.NewBook(storage)
    local self = { storage = storage }

    function self:remember(name, realm, guid)
        local own = ns.Address(name, realm)
        if not own then return end
        local record = type(guid) == "string" and guid ~= "" and ("player:" .. guid)
            or (own.key and ("qualified:" .. own.key) or ("observed:" .. own.nameKey))
        self.own, self.ownRecord = own, record
        self.storage.alts[record] = { name = own.name, realm = own.realm }
    end

    function self:save(text, replaceKey)
        local entry = ns.Address(text)
        if not entry then return false, "Enter a character name, optionally followed by -Realm." end
        local saved = self.storage.saved
        local key = savedKey(entry)
        if replaceKey and not saved[replaceKey] then return false, "That saved address no longer exists." end
        if key ~= replaceKey and saved[key] then return false, "That address is already saved." end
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

    function self:rows(guild, friends, group, search)
        local byKey, all, result, nameCounts = {}, {}, {}, {}
        local function add(entry, source, recordKey, legacy)
            if not entry then return end
            if source == "Alts" and self.own and
                (self.ownRecord == recordKey or (entry.key and self.own.key == entry.key)) then
                return
            end
            local row = entry.key and byKey[entry.key]
            local score = source == "Saved" and 4 or
                (entry.realmOrigin == "explicit" and (source == "Guild" and 3 or 2) or 1)
            if not row then
                row = { key = entry.key or (source .. ":" .. tostring(recordKey)),
                    name = entry.name, nameKey = entry.nameKey, sources = {}, origins = {} }
                if entry.key then byKey[entry.key] = row end
                all[#all + 1] = row
                nameCounts[row.nameKey] = (nameCounts[row.nameKey] or 0) + 1
            end
            if not row.score or score > row.score or (score == row.score and entry.address < row.address) then
                row.score, row.address, row.realm, row.realmOrigin = score, entry.address, entry.realm, entry.realmOrigin
            end
            if legacy then row.legacy, row.previousAddress = true, legacy end
            if source == "Saved" then
                row.savedKey, row.savedText = recordKey, entry.address
                if legacy then
                    row.savedText = entry.name
                end
            end
            row.sources[source], row.origins[source] = true, entry.realmOrigin
        end

        for key, value in pairs(self.storage.alts) do
            if type(value) == "table" then
                add(ns.Address(value.name, value.realm), "Alts", key)
            else
                -- The previous fallback realm API could have returned a layer
                -- label. Keep the old value for reference, never use it as To.
                local old = ns.Address(value)
                if old and not (self.own and self.own.nameKey == old.nameKey) then
                    add(ns.Address(old.name), "Alts", key, old.address)
                end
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
            elseif row.realmOrigin == "unknown" and nameCounts[row.nameKey] > 1 then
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
                if a.score == b.score and a.address == b.address then return a.key < b.key end
                if a.address == b.address then return a.score > b.score end
                return a.address < b.address
            end
            return a.nameKey < b.nameKey
        end)
        return result
    end
    return self
end
