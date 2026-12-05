local ns = {}
local ran = 0
local function loadAddon(path)
    assert(loadfile(path))("Mailstrom", ns)
end
for _, f in ipairs({ "MaterialsData", "Materials", "Attachments", "AddressBook" }) do
    loadAddon("src/" .. f .. ".lua")
end
local function eq(a, b)
    assert(a == b, ("expected %s, got %s"):format(tostring(b), tostring(a)))
end
local function test(name, fn)
    local ok, message = pcall(fn)
    if not ok then error(name .. ": " .. message, 0) end
    ran = ran + 1
    print("ok - " .. name)
end

test("all catalogue rows map the intended IDs and reject metadata mismatches", function()
    local distinct = 0
    for id, d in pairs(ns.materialIDs) do
        distinct = distinct + 1
        for _, c in ipairs(ns.categories) do
            eq(ns.Classify(c.key, id, d[1], d[2]), d[c.key] == true)
            eq(ns.Classify(c.key, id, d[1] + 100, d[2]), false)
            eq(ns.Classify(c.key, id, d[1], d[2] + 100), false)
        end
    end
    assert(distinct > 250)
end)

test("strict classification fixtures for all eight categories", function()
    local fixtures = {
        {"cloth", 2589, 7, 5, true}, {"cloth", 2996, 7, 5, true}, {"cloth", 2570, 4, 1, false},
        {"cloth", 2320, 7, 5, false}, {"herbs", 2447, 7, 9, true}, {"herbs", 118, 0, 1, false},
        {"cooking", 769, 7, 8, true}, {"cooking", 13755, 0, 5, true},
        {"cooking", 2678, 7, 11, true}, {"cooking", 249796, 0, 5, true},
        {"cooking", 6888, 0, 5, false}, {"cooking", 13929, 0, 5, false},
        {"ore", 2770, 7, 7, true}, {"ore", 249426, 7, 7, true}, {"ore", 2836, 7, 7, false},
        {"ore", 2840, 7, 7, false}, {"bars", 17203, 7, 7, true}, {"bars", 251291, 7, 7, true},
        {"bars", 2770, 7, 7, false}, {"bars", 7966, 7, 7, false},
        {"leather", 4231, 7, 6, true}, {"leather", 249429, 7, 6, true},
        {"leather", 2304, 0, 6, false}, {"leather", 4289, 7, 6, false},
        {"enchanting", 10940, 7, 12, true}, {"enchanting", 20725, 7, 12, true},
        {"enchanting", 6218, 7, 12, false}, {"enchanting", 20746, 7, 12, false},
        {"gems", 774, 7, 11, true}, {"gems", 12364, 7, 11, true}, {"gems", 12811, 7, 11, false},
        {"gems", 23094, 3, 0, false}, {"gems", 774, 3, 0, false}, {"ore", 999999, 7, 7, false},
    }
    for _, row in ipairs(fixtures) do eq(ns.Classify(row[1], row[2], row[3], row[4]), row[5]) end
end)

test("audited special materials accept ingredients, not same-name or incidental products", function()
    for _, case in ipairs({
        {"cooking",159,0,5,true}, {"cooking",4536,0,5,true}, {"cooking",1179,0,5,true},
        {"cooking",1205,0,5,false}, {"cooking",4608,0,5,false}, {"cooking",6888,0,5,false},
        {"cooking",273295,7,8,false}, {"cooking",13890,12,0,false},
        {"gems",4611,7,11,true}, {"gems",248819,7,11,true}, {"gems",248819,3,0,false},
        {"gems",248820,7,11,false}, {"gems",11754,12,0,false}, {"gems",20475,0,8,false},
        {"ore",248820,7,11,true}, {"ore",248820,7,7,false},
        {"ore",11370,7,7,true}, {"ore",11099,7,7,false}, {"bars",17771,7,7,true},
        {"leather",15410,7,6,true}, {"leather",17967,7,6,false},
        {"enchanting",247884,7,12,false}, {"enchanting",247883,7,12,false},
    }) do eq(ns.Classify(case[1],case[2],case[3],case[4]),case[5]) end
end)

test("only recipe-backed elemental essences expand enchanting, not all elemental goods", function()
    for _, id in ipairs({7076,7078,7080,7082,12803,12808}) do
        eq(ns.Classify("enchanting",id,7,10),true)
        eq(ns.Classify("enchanting",id,7,12),false)
        eq(ns.Classify("gems",id,7,10),false)
    end
    eq(ns.Classify("enchanting",7067,7,10),false) -- Elemental Earth is not an approved essence.
    eq(ns.Classify("cooking",227813,0,5),false) -- Incomplete source identity.
    eq(ns.Classify("cooking",252948,12,0),false)
end)

local function item(id, count, changes)
    local i = { id=id, name="Item" .. id, count=count, link="item:" .. id .. ":0",
        locked=false, bound=false, loot=false }
    for k, v in pairs(changes or {}) do i[k] = v end
    return i
end

local function fixture()
    local s = { open=true, combat=false, cursor=false, available=true, limit=4,
        bags={[0]={},[1]={}}, slots={}, subject="", revision=0, moved={}, reports={}, writes=0 }
    local api = {
        available=function() return s.available end, ready=function() return s.open end,
        inCombat=function() return s.combat end, cursorEmpty=function() return not s.cursor end,
        canMove=function() return not s.mailBusy end,
        canBatch=function() return not s.single end,
        limit=function() return s.limit end, bags=function() return {0,1} end,
        bagSize=function() return 5 end, bagItem=function(b,i) return s.bags[b][i] end,
        itemInfo=function(link)
            local d = ns.materialIDs[tonumber(link:match("item:(%d+)"))]
            if not s.noInfo and d then return d[1], d[2], s.bind or 0 end
        end,
        mail=function()
            local copy = {}
            for k, v in pairs(s.slots) do copy[k] = v end
            return copy
        end,
        move=function(tx)
            s.moved[#s.moved+1] = ("%d:%d>%d"):format(tx.bag,tx.slot,tx.target)
            if s.blocked then return false end
            s.bags[tx.bag][tx.slot] = nil
            if s.deferred then
                s.deferredTarget, s.deferredItem = tx.target, tx.item
            else
                s.slots[tx.target] = tx.item
            end
            if s.auto then
                local t = tx.item
                s.native = t.name .. (t.count > 1 and (" ("..t.count..")") or "")
                s.subject = s.native
            end
            return true
        end,
        subject=function() return s.subject,s.revision end,
        nativeSubject=function() return s.native end,
        setSubject=function(t) s.subject=t; s.writes=s.writes+1 end,
        wait=function(fn) s.timer=fn end,
        report=function(t) s.reports[#s.reports+1]=t end,
    }
    return s, ns.NewAttachments(api), api
end

test("attach in bag order, whole stacks into holes; preserve mail, stop at capacity", function()
    local s, a = fixture()
    local old = item(9999, 3)
    s.slots[2] = old
    s.bags[0][2], s.bags[0][4] = item(2589, 9), item(2996, 2)
    s.bags[1][1], s.bags[1][2] = item(2592, 5), item(2589, 3)
    a:attach("cloth", "Cloth")
    eq(table.concat(s.moved, ","), "0:2>1,0:4>3,1:1>4")
    eq(s.slots[2], old)
    eq(s.slots[1].count,9)
    eq(s.bags[1][2].count,3)
    eq(s.subject,"Cloth materials")
    eq(#s.reports,1)
    eq(s.reports[1],"Attached 3 cloth stacks.")
    a:attach("cloth","Cloth")
    eq(s.reports[2],"No free attachment slots.")
end)

test("compatibility mode never batches a second stack after success", function()
    local s,a=fixture()
    s.single=true
    s.bags[0][1],s.bags[0][2]=item(2589,1),item(2996,1)
    a:attach("cloth","Cloth")
    eq(#s.moved,1);eq(s.slots[1].id,2589);eq(s.slots[2],nil)
    assert(s.reports[1]:find("compatibility mode",1,true))
    a:attach("cloth","Cloth")
    eq(#s.moved,2);eq(s.slots[2].id,2996)
end)

test("multiple categories retain existing contents and first subject", function()
    local s,a=fixture()
    s.bags[0][1],s.bags[0][2]=item(2589,3),item(2447,10)
    a:attach("cloth","Cloth");a:attach("herbs","Herbs")
    eq(s.slots[1].id,2589);eq(s.slots[2].id,2447)
    eq(s.subject,"Cloth materials");eq(s.writes,1)
end)

test("busy cursor, missing APIs, combat, closed tab and prohibited items do not move", function()
    for _, field in ipairs({"open","combat","cursor","available","bind","noInfo","mailBusy"}) do
        local s,a=fixture()
        s.bags[0][1]=item(2589,3)
        local values={open=false,combat=true,cursor=true,available=false,bind=1,noInfo=true,mailBusy=true}
        s[field]=values[field]
        a:attach("cloth","Cloth")
        eq(#s.moved,0);eq(s.subject,"")
    end
    local s,a=fixture()
    s.bags[0][1]=item(2589,1,{bound=true})
    s.bags[0][2]=item(2589,1,{locked=true})
    s.bags[0][3]=item(2589,1,{loot=true})
    s.bags[0][4]=item(999999,1)
    a:attach("cloth","Cloth")
    eq(#s.moved,0);eq(s.writes,0)
end)

test("candidate is revalidated before moving", function()
    local s,a,api=fixture()
    local reads=0
    api.bagItem=function(bag,slot)
        if bag ~= 0 then return end
        if slot==1 and reads==0 then reads=reads+1;return item(2589,1) end
        if slot==1 then return item(2589,2) end
    end
    a:attach("cloth","Cloth")
    eq(#s.moved,0)
end)

test("failed move does not count, autosubject, or try the next stack", function()
    local s,a=fixture()
    s.bags[0][1],s.bags[0][2]=item(2589,3),item(2996,1)
    s.blocked=true
    a:attach("cloth","Cloth")
    eq(#s.moved,1);eq(s.timer,nil);eq(s.writes,0);eq(s.slots[1],nil)
    assert(s.reports[1]:find("blocked",1,true))
end)

test("deferred move is observed, not retried; cannot fill a changed draft", function()
    local s,a=fixture()
    s.bags[0][1],s.bags[0][2]=item(2589,3),item(2996,1)
    s.deferred=true
    a:attach("cloth","Cloth")
    eq(#s.moved,1);eq(s.subject,"");assert(s.timer)
    a:attach("cloth","Cloth");eq(#s.moved,1)
    s.slots[s.deferredTarget]={}
    a:poll(false);eq(s.writes,0)
    s.slots[s.deferredTarget]=s.deferredItem
    a:poll(false);eq(s.subject,"Cloth materials");eq(#s.moved,1)
    s.timer();eq(s.writes,1)
    local t,b=fixture()
    t.bags[0][1]=item(2589,3);t.deferred=true
    b:attach("cloth","Cloth")
    b:cancel()
    t.slots[t.deferredTarget]=t.deferredItem;t.timer()
    eq(t.writes,0)
end)

test("unverified, mismatched or externally changed mail never confirms", function()
    for _, variant in ipairs({"timeout","wrongStack","differentSlot"}) do
        local s,a=fixture()
        s.bags[0][1]=item(2589,3);s.deferred=true
        a:attach("cloth","Cloth")
        if variant=="wrongStack" then s.slots[1]=item(2589,2) end
        if variant=="differentSlot" then s.slots[1]=item(2589,3);s.slots[2]=item(2447,1) end
        s.timer()
        eq(s.writes,0);eq(#s.moved,1)
        assert(s.reports[#s.reports]:find("Could not verify",1,true))
    end
end)

test("existing stack change or an unresolved source stops synchronous batching", function()
    local s,a,api=fixture()
    s.bags[0][1],s.bags[0][2]=item(2589,3),item(2996,1)
    local move=api.move
    api.move=function(tx)
        move(tx)
        s.bags[0][1]={} -- unreadable is not vacant
        return true
    end
    a:attach("cloth","Cloth")
    eq(#s.moved,1);eq(s.writes,0)
    s.timer();eq(s.writes,0)
end)

test("autofill respects whitespace, native default, original text and user edits", function()
    eq(ns.SubjectChoice("   ","   ",nil,"Cloth",true),"Cloth materials")
    eq(ns.SubjectChoice("","Raw cloth (2)","Raw cloth (2)","Cloth",true),"Cloth materials")
    eq(ns.SubjectChoice("","Other text","Raw cloth (2)","Cloth",true),nil)
    eq(ns.SubjectChoice("custom","custom",nil,"Cloth",true),nil)
    eq(ns.SubjectChoice("custom","Raw cloth (2)","Raw cloth (2)","Cloth",true),"custom")
    eq(ns.SubjectChoice("","",nil,"Cloth",false),nil)
    local s,a=fixture()
    s.bags[0][1]=item(2589,8);s.auto=true
    a:attach("cloth","Cloth");eq(s.subject,"Cloth materials")
    local t,b=fixture()
    t.bags[0][1]=item(2589,3);t.deferred=true
    b:attach("cloth","Cloth")
    t.subject,t.revision="Player edit",1
    t.slots[t.deferredTarget]=t.deferredItem
    b:poll()
    eq(t.subject,"Player edit");eq(t.writes,0)
end)

test("address keys preserve multiword names and distinguish realms", function()
    local a=ns.Address("  Ana Light -Other ", "Suramar")
    eq(a,nil)
    eq(ns.Address("Ana Light-Other Realm","Home").address,"Ana Light-Other Realm")
    eq(ns.Address("  Ana Light  ","Home").key,"ana light-home")
    eq(ns.Address("Ana Light","Other").key,"ana light-other")
    eq(ns.Address("A |Hfake","Home"),nil)
    eq(ns.Address("A-X-Y","Home"),nil)
    eq(ns.Address("A-B, C","Home"),nil)
    eq(ns.Address("Äna Lumière-Home","Other").address,"Äna Lumière-Home")
end)

test("qualified records merge only when the outgoing spelling is identical", function()
    local b=ns.NewBook({alts={},saved={}})
    b:remember("Ana Light-Home","Home")
    b:remember("Current Character","Home")
    assert(b:save("Ana Light-Home"))
    local rows=b:rows({"Ana Light-Home","Ana Light-Other","Zed"}, {"Ana Light-Home","Bob"})
    eq(#rows,4)
    eq(rows[1].tags,"Alts, Guild, Friends, Saved")
    eq(rows[1].origins.Alts,"explicit")
    eq(rows[1].origins.Friends,"explicit")
    eq(rows[1].address,"Ana Light-Home")
    eq(rows[2].address,"Ana Light-Other")
    eq(rows[3].name,"Bob")
    eq(rows[3].realmOrigin,"unknown")
    eq(rows[3].address,"Bob")
    eq(#b:rows(nil,nil,"Alts","Current"),0)
    eq(#b:rows(nil,nil,"Guild",""),0)
    eq(#b:rows({"Ana Light-Other"},nil,"Guild","OTHER"),1)
end)

test("source order cannot pick a different spelling or promote a bare alt", function()
    local book=ns.NewBook({alts={legacy={name="Ana Light",realm="Other Realm"}},saved={}})
    book:remember("Ana Light","Home","Player-1")
    book:remember("Current Character","Home","Player-2")
    assert(book:save("Ana Light-Other Realm"))
    for _, guild in ipairs({
        {"Ana Light", "Ana Light-OtherRealm", "ANA LIGHT-Home", "Ana Light-Other Realm"},
        {"Ana Light-Other Realm", "ANA LIGHT-Home", "Ana Light-OtherRealm", "Ana Light"},
    }) do
        local friends={"Ana Light-Home","Ana Light-Other Realm"}
        local rows=book:rows(guild,friends)
        eq(#rows,7)
        local found={}
        for _, row in ipairs(rows) do
            if not row.qualified then
                eq(row.address,"Ana Light")
                assert(row.blocked)
                found[row.realmOrigin]=true
            else
                found[row.address]=row
                assert(not row.blocked)
            end
        end
        assert(found.verified and found.inferred and found.unknown)
        eq(found["Ana Light-Other Realm"].tags,"Guild, Friends, Saved")
        eq(found["Ana Light-OtherRealm"].tags,"Guild")
        eq(found["ANA LIGHT-Home"].tags,"Guild")
        eq(found["Ana Light-Home"].tags,"Friends")
        local function destinations(records)
            local output={}
            for _, row in ipairs(records) do
                output[#output+1]=row.address .. (row.blocked and ":blocked" or ":allowed")
            end
            table.sort(output)
            return table.concat(output,"|")
        end
        eq(destinations(book:rows(friends,guild)),destinations(rows))
        local onlyAlt=book:rows(guild,{"Ana Light-Home"},"Alts")
        eq(#onlyAlt,2)
        for _, row in ipairs(onlyAlt) do assert(row.blocked);eq(row.address,"Ana Light") end
    end
end)

test("bare contacts stay separate and ambiguous even when a group hides the other records", function()
    local b=ns.NewBook({alts={},saved={}})
    b:remember("Current","Home")
    assert(b:save("Ana Light"))
    local guild={"Ana Light","Ana Light-Home","Ana Light-Other"}
    local friends={"Ana Light","Ana Light"}
    local rows=b:rows(guild,friends)
    eq(#rows,6)
    for _, row in ipairs(rows) do
        if row.realmOrigin == "unknown" then
            eq(row.address,"Ana Light")
            assert(row.blocked)
            eq(row.realm,nil)
        else
            assert(not row.blocked)
        end
    end
    assert(b:rows(guild,friends,"Saved")[1].blocked)
    eq(ns.Address("Ana Light").key,nil)
end)

test("client-observed bare alts are recorded without inventing a realm", function()
    local db={alts={},saved={}}
    local b=ns.NewBook(db)
    b:remember("Ana Light",nil,"Player-1")
    eq(#b:rows(nil,nil,"Alts"),0)
    b:remember("Other Alt",nil,"Player-2")
    local row=b:rows(nil,nil,"Alts")[1]
    eq(row.address,"Ana Light"); eq(row.realmOrigin,"unknown")
    b:remember("Ana Light","Provided Realm","Player-1")
    b:remember("Other Alt",nil,"Player-2")
    eq(#b:rows(nil,nil,"Alts"),1)
    local observed=b:rows(nil,nil,"Alts")[1]
    eq(observed.address,"Ana Light")
    eq(observed.realmOrigin,"verified");eq(observed.realm,"ProvidedRealm")
end)

test("legacy addresses are visible for correction but not trusted for To", function()
    local db={alts={old="Old Alt-Layer"},saved={old="Ana Light-Guessed"}}
    local b=ns.NewBook(db)
    local rows=b:rows(nil,nil)
    eq(#rows,2)
    assert(rows[1].blocked and rows[2].blocked)
    eq(rows[1].previousAddress,"Ana Light-Guessed")
    eq(rows[1].savedText,"Ana Light")
    assert(b:save("Ana Light-Actual",rows[1].savedKey))
    local row=b:rows(nil,nil,"Saved")[1]
    assert(not row.blocked)
    eq(row.address,"Ana Light-Actual")
end)

test("manual entries add, rename and remove without modifying live contacts", function()
    local storage={alts={},saved={}}
    local b=ns.NewBook(storage);b:remember("Current","Home")
    assert(b:save("A Name"));eq(b:save("a name"),false)
    assert(b:save("B Name-Elsewhere"))
    eq(b:save("B Name-Elsewhere","bare:a name"),false)
    assert(b:save("C Name-Elsewhere","bare:a name"))
    local reloaded=ns.NewBook(storage);reloaded:remember("Other Alt","Other")
    local guild={"B Name-Elsewhere"}
    local rows=reloaded:rows(guild,nil,"Saved")
    eq(#rows,2);eq(rows[2].address,"C Name-Elsewhere")
    assert(reloaded:remove(rows[1].savedKey))
    eq(#reloaded:rows(guild,nil,"Saved"),1);eq(#guild,1)
    eq(reloaded:rows(guild,nil,"Guild")[1].address,"B Name-Elsewhere")
end)

local function suggested(address, sameRealm)
    return {entry=assert(ns.Address(address)),sameRealm=sameRealm}
end

test("Blizzard suggestions preserve exact address and do not persist", function()
    local storage={alts={},saved={}}
    local b=ns.NewBook(storage)
    b:remember("Current Alt","Home","Player-1")
    local list={suggested("Spangle Fangle",true), suggested("Far Alt-Other Realm",false),
        suggested("Current Alt",true)}
    local rows=b:rows({"Far Alt-Other Realm"},nil,"Alts","",list)
    eq(#rows,2)
    eq(rows[1].address,"Far Alt-Other Realm"); eq(rows[1].tags,"Alts, Guild")
    eq(rows[1].realmOrigin,"explicit")
    eq(rows[2].address,"Spangle Fangle"); eq(rows[2].realm,nil)
    eq(rows[2].native,true); eq(rows[2].blocked,nil)
    eq(#b:rows(nil,nil,"Alts"),0)
    eq(next(storage.alts),"player:Player-1")
    eq(next(storage.alts,"player:Player-1"),nil)
end)

test("Blizzard bare matches need corroboration and never inherit a suffix", function()
    local b=ns.NewBook({alts={},saved={}})
    b:remember("Local Alt","Home","Player-1")
    b:remember("Current Alt","Home","Player-2")
    local localAlt=suggested("Local Alt",true)
    local rows=b:rows(nil,nil,"Alts","",{localAlt})
    eq(#rows,1);eq(rows[1].address,"Local Alt");eq(rows[1].blocked,nil)
    rows=b:rows(nil,nil,"Alts","",{localAlt,localAlt})
    eq(#rows,3)
    for _, row in ipairs(rows) do eq(row.address,"Local Alt");assert(row.blocked) end
    rows=b:rows(nil,nil,"Alts","",{suggested("Local Alt",false)})
    eq(#rows,2);assert(rows[1].blocked and rows[2].blocked)
    rows=b:rows({"Another Alt-Other"},nil,"Alts","Another",{suggested("Another Alt",true)})
    eq(#rows,1);eq(rows[1].address,"Another Alt");assert(rows[1].blocked)
    rows=b:rows(nil,nil,"Alts","",{suggested("Local Alt-Other",false),localAlt})
    eq(#rows,2);assert(rows[1].blocked);eq(rows[2].blocked,nil)
end)

print(("%d test cases passed"):format(ran))
