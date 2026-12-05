-- Address book tests: dedup, realm handling, sorting, search and Saved persistence.
-- By Aethelstan Eluneweald of The Iceni
return function(H)
    local ns = H.loadAddon({ "Core.lua", "AddressBook.lua" })

    local function Find(sections, key)
        for _, section in ipairs(sections) do
            if section.key == key then return section end
        end
        error("missing section " .. key)
    end

    local function Names(section)
        local out = {}
        for _, entry in ipairs(section.entries) do out[#out + 1] = entry.name end
        return table.concat(out, ",")
    end

    H.add("addresses use the realm without spaces only when known", function()
        H.eq(ns.Address("Arthas", "Silver Moon"), "Arthas-SilverMoon")
        H.eq(ns.Address("Arthas", nil), "Arthas")
        H.eq(ns.Address("Arthas", ""), "Arthas")
        H.eq(ns.Address(nil, "Silvermoon"), nil)
    end)

    H.add("split name separates realm from full character name", function()
        local name, realm = ns.SplitName("Arthas-Silvermoon")
        H.eq(name, "Arthas"); H.eq(realm, "Silvermoon")
        name, realm = ns.SplitName("Jaina")
        H.eq(name, "Jaina"); H.eq(realm, nil)
    end)

    H.add("EnsureDB builds the expected shape and keeps existing data", function()
        local db = ns.EnsureDB(nil)
        H.eq(db.schema, 1); H.truthy(type(db.alts) == "table"); H.truthy(type(db.saved) == "table")
        db.saved[1] = { name = "Bob" }
        local again = ns.EnsureDB(db)
        H.eq(again.saved[1].name, "Bob", "existing saved entries survive reload")
    end)

    H.add("alts are remembered with realm and skip characters without a realm", function()
        local db = ns.EnsureDB(nil)
        H.eq(ns.RecordCharacter(db, "Thrall", "Silvermoon", "Silver Moon", "SHAMAN", 100), "thrall@silvermoon")
        H.eq(db.alts["thrall@silvermoon"].displayRealm, "Silver Moon", "display realm kept")
        H.eq(ns.RecordCharacter(db, "Nobody", nil, nil, "MAGE", 100), nil, "no realm, no alt")
    end)

    H.add("saved recipients add, reject invalid and duplicate, rename and remove", function()
        local db = ns.EnsureDB(nil)
        H.eq(ns.AddSaved(db, "  Bob  "), true)
        H.eq(db.saved[1].name, "Bob", "trimmed")
        local ok, reason = ns.AddSaved(db, "bob")
        H.eq(ok, nil); H.eq(reason, "duplicate", "case-insensitive duplicate")
        _, reason = ns.AddSaved(db, "   ")
        H.eq(reason, "invalid")
        _, reason = ns.AddSaved(db, "Bad|name")
        H.eq(reason, "invalid", "escape characters rejected")
        _, reason = ns.AddSaved(db, string.rep("x", 49))
        H.eq(reason, "invalid", "over-long name rejected")

        H.eq(ns.AddSaved(db, "Carol-Silvermoon"), true)
        H.eq(db.saved[2].realm, "Silvermoon")
        H.eq(ns.RenameSaved(db, 1, "Robert"), true)
        H.eq(db.saved[1].name, "Robert")
        local renameOk, renameReason = ns.RenameSaved(db, 2, "Robert")
        H.eq(renameOk, nil)
        H.eq(renameReason, "duplicate", "renaming onto an existing saved name is refused")
        H.eq(ns.RemoveSaved(db, 1), true)
        H.eq(#db.saved, 1)
        H.eq(select(2, ns.RemoveSaved(db, 9)), "missing")
    end)

    H.add("saved recipients persist across a simulated reload", function()
        local db = ns.EnsureDB(nil)
        ns.AddSaved(db, "Dana-Stormrage")
        local reloaded = ns.EnsureDB(db)
        H.eq(reloaded.saved[1].name, "Dana")
        H.eq(reloaded.saved[1].realm, "Stormrage")
    end)

    H.add("sections appear in order with alphabetical entries", function()
        local sections = ns.BuildRecipients({
            alts = { { name = "zed", realm = "Silvermoon" }, { name = "Amy", realm = "Silvermoon" } },
            guild = { { name = "bob", online = true }, { name = "Carl", online = false } },
            friends = {},
            saved = { { name = "Eve" } },
        })
        H.eq(sections[1].key, "alts"); H.eq(sections[2].key, "guild")
        H.eq(sections[3].key, "friends"); H.eq(sections[4].key, "saved")
        H.eq(Names(sections[1]), "Amy,zed", "case-insensitive sort")
        H.eq(Names(sections[2]), "bob,Carl")
        H.eq(Find(sections, "guild").entries[2].online, false, "offline guild member kept")
    end)

    H.add("current character is excluded from Alts only", function()
        local sections = ns.BuildRecipients({
            alts = { { name = "Me", realm = "Silvermoon" }, { name = "Alt", realm = "Silvermoon" } },
            guild = { { name = "Me", realm = "Silvermoon" } },
        }, { currentKey = "me@silvermoon" })
        H.eq(Names(Find(sections, "alts")), "Alt", "current character removed from Alts")
        H.eq(Names(Find(sections, "guild")), "Me", "current character still shown in Guild")
    end)

    H.add("identical addresses from several sources are shown once with all labels (issue #6)", function()
        local sections = ns.BuildRecipients({
            alts = { { name = "Thrall", realm = "Silvermoon" } },
            guild = { { name = "Thrall", realm = "Silvermoon", online = true } },
            friends = { { name = "Thrall", realm = "Silvermoon", online = false } },
        })
        local alts = Find(sections, "alts")
        H.eq(#alts.entries, 1, "one entry for one address")
        H.eq(alts.entries[1].address, "Thrall-Silvermoon")
        H.eq(alts.entries[1].labels, "Alts, Guild, Friends")
        H.eq(#Find(sections, "guild").entries, 0, "not repeated under Guild")
        H.eq(#Find(sections, "friends").entries, 0, "not repeated under Friends")
    end)

    H.add("a realm-less name is never substituted for a realm-qualified alt (issue #6)", function()
        local sections = ns.BuildRecipients({
            alts = { { name = "Jaina", realm = "Dalaran" } },
            friends = { { name = "Jaina" } },
        })
        local alt = Find(sections, "alts").entries[1]
        local friend = Find(sections, "friends").entries[1]
        H.eq(alt.address, "Jaina-Dalaran", "alt keeps its exact address")
        H.eq(friend.address, "Jaina", "friend stays addressable by the name given")
        H.eq(friend.realm, nil, "no realm is invented for the friend")
    end)

    H.add("realm-less and realm-qualified same-name contacts stay distinct (issue #6)", function()
        local sections = ns.BuildRecipients({
            alts = { { name = "Thrall", realm = "Silvermoon" } },
            guild = { { name = "Thrall" } },
        })
        H.eq(#Find(sections, "alts").entries, 1)
        H.eq(#Find(sections, "guild").entries, 1, "guild contact kept separate")
        H.eq(Find(sections, "guild").entries[1].address, "Thrall", "no fabricated realm")
    end)

    H.add("identical realm-less addresses from two sources still merge (issue #6)", function()
        local sections = ns.BuildRecipients({
            guild = { { name = "Uther" } },
            friends = { { name = "uther" } },
        })
        H.eq(#Find(sections, "guild").entries, 1, "same address, one entry")
        H.eq(Find(sections, "guild").entries[1].labels, "Guild, Friends")
    end)

    H.add("every realm-qualified contact keeps its exact address (issue #6)", function()
        local sections = ns.BuildRecipients({
            alts = { { name = "Arthas", realm = "Silvermoon" } },
            guild = { { name = "Arthas", realm = "Stormrage" } },
        })
        H.eq(Find(sections, "alts").entries[1].address, "Arthas-Silvermoon")
        H.eq(Find(sections, "guild").entries[1].address, "Arthas-Stormrage")
    end)

    H.add("same name on two realms stays as two entries", function()
        local sections = ns.BuildRecipients({
            guild = { { name = "Arthas", realm = "Silvermoon" }, { name = "Arthas", realm = "Stormrage" } },
        })
        H.eq(#Find(sections, "guild").entries, 2)
    end)

    H.add("search filters by name or realm, case-insensitively", function()
        local sources = {
            alts = { { name = "Thrall", realm = "Silvermoon" } },
            guild = { { name = "Uther", realm = "Stormrage" }, { name = "Bob" } },
        }
        local found = ns.BuildRecipients(sources, { query = "STORM" })
        H.eq(Names(Find(found, "guild")), "Uther", "matches realm")
        H.eq(#Find(found, "alts").entries, 0)
        found = ns.BuildRecipients(sources, { query = "  th " })
        H.eq(Names(Find(found, "alts")), "Thrall", "trimmed query matches name")
        found = ns.BuildRecipients(sources, { query = "nomatch" })
        H.eq(#Find(found, "guild").entries, 0)
    end)

    H.add("empty guild and friends sources carry their status note", function()
        local sections = ns.BuildRecipients({
            notes = { guild = "You are not in a guild.", friends = "Friends list unavailable." },
        })
        H.eq(Find(sections, "guild").note, "You are not in a guild.")
        H.eq(Find(sections, "friends").note, "Friends list unavailable.")
        H.eq(#Find(sections, "alts").entries, 0)
    end)

    H.add("Saved entries keep their index for editing", function()
        local db = ns.EnsureDB(nil)
        ns.AddSaved(db, "Zed")
        ns.AddSaved(db, "Amy")
        local sections = ns.BuildRecipients({ saved = ns.SavedSource(db) })
        local entries = Find(sections, "saved").entries
        H.eq(entries[1].name, "Amy")
        H.eq(entries[1].savedIndex, 2, "index points at the stored entry")
        H.eq(entries[2].savedIndex, 1)
    end)

    H.add("alt and saved sources map from SavedVariables", function()
        local db = ns.EnsureDB(nil)
        ns.RecordCharacter(db, "Thrall", "Silvermoon", "Silvermoon", "SHAMAN", 1)
        ns.AddSaved(db, "Bob-Stormrage")
        H.eq(#ns.AltSource(db), 1)
        H.eq(ns.AltSource(db)[1].realm, "Silvermoon")
        H.eq(ns.SavedSource(db)[1].realm, "Stormrage")
    end)
end
