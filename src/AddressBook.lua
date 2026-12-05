local _, ns = ...

ns.groups = { "Alts", "Guild", "Friends", "Saved" }

local function trim(value)
    if type(value) ~= "string" then return end
    return value:match("^%s*(.-)%s*$")
end

local function fold(value)
    -- Use the client's case conversion when available. Keep the actual
    -- spelling for display and the To field.
    return (strlower or string.lower)(value)
end

local function realmName(value)
    value = trim(value)
    if not value or value == "" or value:find("[^%w '\128-\255]") then return end
    return (value:gsub(" ", ""))
end
ns.RealmName = realmName

function ns.Address(value, localRealm)
    local raw = trim(value)
    if not raw or raw == "" or #raw > 96 then return end
    local name, realm = raw:match("^([^-]+)%-([^-]+)$")
    local explicit = realm ~= nil
    if not name then name = raw end
    if name:find("[^%a '\128-\255]") or not name:find("[%a\128-\255]")
        or name:sub(1, 1) == " " or name:sub(-1) == " " then return end
    realm = realmName(realm or localRealm)
    if explicit and not realm then return end
    local full = name .. (realm and ("-" .. realm) or "")
    return { key = fold(full), name = name, realm = realm, full = full,
        address = explicit and full or name }
end

function ns.NewBook(storage)
    local self = { storage = storage }

    function self:remember(name, realm)
        local own = ns.Address(name, realm)
        if own then
            self.storage.alts[own.key] = own.full
            self.own, self.realm = own, own.realm
        end
    end

    function self:save(text, replaceKey)
        local entry = ns.Address(text, self.realm)
        if not entry then return false, "Enter a character name, optionally followed by -Realm." end
        local saved = self.storage.saved
        if replaceKey and not saved[replaceKey] then return false, "That saved address no longer exists." end
        if entry.key ~= replaceKey and saved[entry.key] then return false, "That address is already saved." end
        if replaceKey then saved[replaceKey] = nil end
        saved[entry.key] = entry.full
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
        local byKey, result = {}, {}
        local function add(value, source)
            local entry = ns.Address(value, self.realm)
            if not entry then return end
            if source == "Alts" and self.own and self.own.key == entry.key then return end
            local row = byKey[entry.key]
            if not row then
                row = entry
                -- Use the unqualified native form only when the local realm is
                -- known to match. Explicit cross-realm addressing is preserved.
                if row.realm and self.realm and fold(row.realm) == fold(self.realm) then
                    row.address = row.name
                end
                row.sources = {}
                byKey[entry.key] = row
            end
            row.sources[source] = true
        end

        for _, value in pairs(self.storage.alts) do add(value, "Alts") end
        for _, value in ipairs(guild or {}) do add(value, "Guild") end
        for _, value in ipairs(friends or {}) do add(value, "Friends") end
        for _, value in pairs(self.storage.saved) do add(value, "Saved") end
        local needle = fold(trim(search) or "")
        for _, row in pairs(byKey) do
            if (not group or row.sources[group]) and fold(row.full):find(needle, 1, true) then
                local tags = {}
                for _, label in ipairs(ns.groups) do
                    if row.sources[label] then tags[#tags + 1] = label end
                end
                row.tags = table.concat(tags, ", ")
                result[#result + 1] = row
            end
        end
        table.sort(result, function(a, b)
            local an, bn = fold(a.name), fold(b.name)
            if an == bn then return a.key < b.key end
            return an < bn
        end)
        return result
    end
    return self
end
