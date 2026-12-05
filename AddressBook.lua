-- Mailstrom: recipient address book data (pure logic, no WoW globals used here).
-- By Aethelstan Eluneweald of The Iceni
--
-- Sections: Alts (characters played on this account), Guild, Friends, Saved (manual).
-- Guild and Friends are a refreshed view and are never persisted. Alts and Saved are stored
-- in the account-wide MailstromDB SavedVariable.
local _, ns = ...

ns.SECTION_ORDER = { "alts", "guild", "friends", "saved" }
ns.SECTION_LABELS = { alts = "Alts", guild = "Guild", friends = "Friends", saved = "Saved" }

local MAX_NAME_LENGTH = 48

local function Lower(text)
    return text and text:lower() or nil
end

local function Trim(text)
    return (text or ""):match("^%s*(.-)%s*$")
end

function ns.NormalizeRealm(realm)
    if not realm or realm == "" then
        return nil
    end
    return (realm:gsub("%s", ""))
end

-- Address as typed into the Send Mail To field: "Name" or "Name-RealmNoSpaces".
function ns.Address(name, realm)
    if not name or name == "" then
        return nil
    end
    local normalized = ns.NormalizeRealm(realm)
    if normalized then
        return name .. "-" .. normalized
    end
    return name
end

-- "Arthas-Silvermoon" -> "Arthas", "Silvermoon". A bare name returns the name and nil.
function ns.SplitName(fullName)
    if not fullName or fullName == "" then
        return nil, nil
    end
    local name, realm = fullName:match("^([^%-]+)%-(.+)$")
    if name then
        return name, ns.NormalizeRealm(realm)
    end
    return fullName, nil
end

-- Key that identifies one character: lowercase name plus lowercase realm (may be empty).
function ns.CharacterKey(name, realm)
    return (Lower(name) or "") .. "@" .. (Lower(ns.NormalizeRealm(realm)) or "")
end

-- Ensures the SavedVariables table has the expected shape. Safe on a fresh or old table.
function ns.EnsureDB(db)
    if type(db) ~= "table" then
        db = {}
    end
    db.schema = db.schema or 1
    if type(db.alts) ~= "table" then db.alts = {} end
    if type(db.saved) ~= "table" then db.saved = {} end
    return db
end

-- Records a character seen at login. Returns the stored key, or nil when data is incomplete.
function ns.RecordCharacter(db, name, realm, displayRealm, classFile, now)
    if not name or name == "" or not ns.NormalizeRealm(realm) then
        return nil
    end
    local key = ns.CharacterKey(name, realm)
    db.alts[key] = {
        name = name,
        realm = ns.NormalizeRealm(realm),
        displayRealm = displayRealm or realm,
        class = classFile,
        lastSeen = now,
    }
    return key
end

-- Validates a character name typed by the player. Returns the trimmed text or nil.
function ns.ValidName(text)
    local trimmed = Trim(text)
    if trimmed == "" or #trimmed > MAX_NAME_LENGTH then
        return nil
    end
    if trimmed:find("[|%%]") then
        return nil
    end
    return trimmed
end

-- Splits typed input into name and realm. Returns name, realm or nil when invalid.
local function ParseSavedInput(text)
    local trimmed = ns.ValidName(text)
    if not trimmed then
        return nil
    end
    local name, realm = ns.SplitName(trimmed)
    name = ns.ValidName(name)
    if not name then
        return nil
    end
    return name, realm
end

local function SavedKeyUsed(db, name, realm, ignoreIndex)
    local wanted = ns.CharacterKey(name, realm)
    for index, entry in ipairs(db.saved) do
        if index ~= ignoreIndex and ns.CharacterKey(entry.name, entry.realm) == wanted then
            return true
        end
    end
    return false
end

-- Returns true on success, or nil and a reason ("invalid" or "duplicate").
function ns.AddSaved(db, text)
    local name, realm = ParseSavedInput(text)
    if not name then return nil, "invalid" end
    if SavedKeyUsed(db, name, realm) then return nil, "duplicate" end
    db.saved[#db.saved + 1] = { name = name, realm = realm }
    return true
end

function ns.RenameSaved(db, index, text)
    local entry = db.saved[index]
    if not entry then return nil, "missing" end
    local name, realm = ParseSavedInput(text)
    if not name then return nil, "invalid" end
    if SavedKeyUsed(db, name, realm, index) then return nil, "duplicate" end
    entry.name = name
    entry.realm = realm
    return true
end

function ns.RemoveSaved(db, index)
    if not db.saved[index] then return nil, "missing" end
    table.remove(db.saved, index)
    return true
end

-- Builds the grouped, deduplicated, sorted recipient view.
--
-- sources: { alts = {...}, guild = {...}, friends = {...}, saved = {...} }
--   each entry: { name, realm?, online? }. Guild and friends lists may be empty.
-- options: { query = text or nil, currentKey = key of the current character (excluded from Alts) }
--
-- Returns a list of sections in display order:
--   { key, label, note = nil or string, entries = { { name, realm, address, online, labels, savedIndex } } }
function ns.BuildRecipients(sources, options)
    options = options or {}
    local query = Lower(Trim(options.query))
    local byKey = {}
    local byName = {}
    local merged = {}

    local function Merge(section, source, index)
        local name, realm = source.name, ns.NormalizeRealm(source.realm)
        if not name or name == "" then
            return
        end
        if section == "alts" and options.currentKey and ns.CharacterKey(name, realm) == options.currentKey then
            return
        end

        local key = ns.CharacterKey(name, realm)
        local entry = byKey[key]

        -- Same character without a realm from one source and with a realm from another:
        -- keep one entry and prefer the address that includes the realm.
        if not entry then
            local candidates = byName[Lower(name)] or {}
            for _, candidate in ipairs(candidates) do
                if (not realm and candidate.realm) or (realm and not candidate.realm) then
                    entry = candidate
                    break
                end
            end
            if entry and realm and not entry.realm then
                byKey[ns.CharacterKey(entry.name, nil)] = nil
                entry.realm = realm
                entry.address = ns.Address(entry.name, realm)
                byKey[ns.CharacterKey(entry.name, realm)] = entry
            end
        end

        if not entry then
            entry = {
                name = name,
                realm = realm,
                address = ns.Address(name, realm),
                online = source.online,
                sources = {},
                primary = section,
                savedIndex = nil,
            }
            merged[#merged + 1] = entry
            byKey[key] = entry
            byName[Lower(name)] = byName[Lower(name)] or {}
            table.insert(byName[Lower(name)], entry)
        end

        if section == "saved" and index then
            entry.savedIndex = index
        end
        if entry.sources[section] == nil then
            entry.sources[section] = true
        end
        if entry.online == nil then
            entry.online = source.online
        end
    end

    for _, section in ipairs(ns.SECTION_ORDER) do
        for index, source in ipairs(sources[section] or {}) do
            Merge(section, source, index)
        end
    end

    local matches = function(entry)
        if not query or query == "" then return true end
        local haystack = (Lower(entry.name) or "") .. " " .. (Lower(entry.realm) or "")
        return haystack:find(query, 1, true) ~= nil
    end

    local buckets = {}
    for _, section in ipairs(ns.SECTION_ORDER) do
        buckets[section] = {}
    end
    for _, entry in ipairs(merged) do
        if matches(entry) then
            table.insert(buckets[entry.primary], entry)
        end
    end

    local result = {}
    for _, section in ipairs(ns.SECTION_ORDER) do
        local entries = buckets[section]
        table.sort(entries, function(a, b)
            local an, bn = Lower(a.name), Lower(b.name)
            if an ~= bn then return an < bn end
            return (Lower(a.realm) or "") < (Lower(b.realm) or "")
        end)

        local output = {}
        for _, entry in ipairs(entries) do
            local tags = {}
            for _, other in ipairs(ns.SECTION_ORDER) do
                if entry.sources[other] then
                    tags[#tags + 1] = ns.SECTION_LABELS[other]
                end
            end
            output[#output + 1] = {
                name = entry.name,
                realm = entry.realm,
                address = entry.address,
                online = entry.online,
                labels = table.concat(tags, ", "),
                savedIndex = entry.savedIndex,
            }
        end
        result[#result + 1] = {
            key = section,
            label = ns.SECTION_LABELS[section],
            note = (sources.notes or {})[section],
            entries = output,
        }
    end
    return result
end

-- Builds the alt source list from SavedVariables, newest-logged first is not required.
function ns.AltSource(db)
    local list = {}
    for _, alt in pairs(db.alts or {}) do
        if alt.name and alt.realm then
            list[#list + 1] = { name = alt.name, realm = alt.realm }
        end
    end
    return list
end

function ns.SavedSource(db)
    local list = {}
    for _, entry in ipairs(db.saved or {}) do
        list[#list + 1] = { name = entry.name, realm = entry.realm }
    end
    return list
end
