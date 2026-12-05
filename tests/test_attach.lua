-- Attachment engine tests against a stubbed WoW API. They exercise event order and control
-- flow only. They do NOT establish in-client behaviour (see docs/IN_GAME_TEST_CHECKLIST.md).
-- By Aethelstan Eluneweald of The Iceni
return function(H)
    local GLOBALS = {
        "CreateFrame", "MailFrame", "SendMailFrame", "DEFAULT_CHAT_FRAME", "C_Container",
        "C_Item", "C_Timer", "GetSendMailItem", "GetCursorInfo", "InCombatLockdown",
        "ATTACHMENTS_MAX_SEND", "Enum", "SlashCmdList",
    }

    -- Stub frame: any unknown method is a no-op returning the frame.
    local function StubFrame(extra)
        return setmetatable(extra or {}, { __index = function()
            return function(self) return self end
        end })
    end

    local state

    local classes = {
        [1] = { name = "Linen Cloth", classID = 7, subClassID = 5 },
        [2] = { name = "Linen Robe", classID = 4, subClassID = 1 },
        [3] = { name = "Peacebloom", classID = 7, subClassID = 9 },
        [4] = { name = "Silk Cloth", classID = 7, subClassID = 5 },
    }

    local function Bags()
        return {
            [0] = {
                [1] = { itemID = 1, itemName = "Linen Cloth", stackCount = 3 },
                [2] = { itemID = 2, itemName = "Linen Robe", stackCount = 1 },
                [3] = { itemID = 4, itemName = "Silk Cloth", stackCount = 2 },
                [4] = { itemID = 3, itemName = "Peacebloom", stackCount = 5 },
            },
        }
    end

    local function Reset(bags)
        state = {
            bags = bags or Bags(),
            attached = {},   -- { itemID, count, name } in mail slot order
            cursor = nil,
            messages = {},
            timers = {},
            useCalls = 0,
            refuseUse = false,   -- the client refuses every attachment
            skipCall = {},       -- [n] = true: the nth UseContainerItem call silently does nothing
            cursorOnCall = nil,  -- the nth call leaves an item on the cursor
            classes = classes,
        }
    end

    local function Install()
        _G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) state.messages[#state.messages + 1] = text end }
        _G.ATTACHMENTS_MAX_SEND = 12
        _G.InCombatLockdown = function() return false end
        _G.GetCursorInfo = function() return state.cursor end
        _G.GetSendMailItem = function(index)
            local item = state.attached[index]
            if item then return item.name, item.itemID, nil, item.count, nil end
            return nil
        end
        _G.C_Timer = { After = function(_, callback) state.timers[#state.timers + 1] = callback end }
        _G.C_Item = {
            GetItemInfoInstant = function(itemID)
                local info = state.classes[itemID]
                return itemID, "t", "s", "", nil, info.classID, info.subClassID
            end,
            GetItemNameByID = function(itemID) return state.classes[itemID].name end,
        }
        _G.C_Container = {
            GetContainerNumSlots = function(bag)
                local count = 0
                for slot in pairs(state.bags[bag] or {}) do if slot > count then count = slot end end
                return count
            end,
            GetContainerItemInfo = function(bag, slot)
                return state.bags[bag] and state.bags[bag][slot]
            end,
            UseContainerItem = function(bag, slot)
                state.useCalls = state.useCalls + 1
                local n = state.useCalls
                if state.refuseUse or state.skipCall[n] then return end
                local stack = state.bags[bag][slot]
                state.attached[#state.attached + 1] = { itemID = stack.itemID, count = stack.stackCount, name = stack.itemName }
                state.bags[bag][slot] = nil
                if state.cursorOnCall == n then state.cursor = "item" end
            end,
        }
        local mailFrame = StubFrame({
            IsShown = function() return true end,
            GetFrameStrata = function() return "HIGH" end,
            GetFrameLevel = function() return 5 end,
        })
        _G.MailFrame = mailFrame
        _G.SendMailFrame = StubFrame({ IsShown = function() return true end })
        _G.CreateFrame = function() return StubFrame({ IsShown = function() return false end }) end
        _G.Enum = nil
        _G.SlashCmdList = {}
    end

    -- Returns the last chat line without the "|cff...Mailstrom:|r " colour prefix.
    local function LastMessage()
        local line = state.messages[#state.messages] or ""
        return (line:gsub("^|cff%x+Mailstrom:|r ", ""))
    end

    local function FireTimers()
        local callbacks = state.timers
        state.timers = {}
        for _, callback in ipairs(callbacks) do callback() end
    end

    -- Loads exactly the files the TOC lists, so this test works on every milestone branch.
    local function Addon()
        local files = {}
        local handle = assert(io.open("Mailstrom.toc", "r"))
        for line in handle:lines() do
            local trimmed = line:match("^%s*(.-)%s*$")
            if trimmed ~= "" and not trimmed:match("^#") then
                files[#files + 1] = trimmed
            end
        end
        handle:close()
        return H.loadAddon(files)
    end

    local function WithStubs(run)
        local originals = {}
        for _, name in ipairs(GLOBALS) do originals[name] = rawget(_G, name) end
        local ok, err = pcall(function()
            Install()
            run()
        end)
        for _, name in ipairs(GLOBALS) do _G[name] = originals[name] end
        if not ok then error(err, 0) end
    end

    H.add("confirms both stacks by identity once the mail event arrives", function()
        WithStubs(function()
            Reset()
            local ns = Addon()
            local confirmed
            ns.OnAttachConfirmed = function(key, count) confirmed = { key = key, count = count } end

            ns.AttachCategory("cloth")
            H.eq(state.attached[1].itemID, 1, "Linen Cloth attempted")
            H.eq(state.attached[2].itemID, 4, "Silk Cloth attempted")
            H.eq(#state.messages, 0, "no result until the mail confirms")

            ns.OnMailSendInfoUpdate()
            H.eq(confirmed.count, 2, "confirmed by identity")
            H.eq(confirmed.key, "cloth")
            H.eq(LastMessage(), "Attached 2 cloth stack(s).")
            H.eq(#state.messages, 1, "reported once, finalised early")
        end)
    end)

    H.add("full mail attaches nothing and says so", function()
        WithStubs(function()
            Reset()
            for index = 1, 12 do
                state.attached[index] = { itemID = 3, count = 1, name = "Filler" }
            end
            local ns = Addon()
            ns.AttachCategory("cloth")
            H.eq(#state.attached, 12, "no new attachments")
            H.eq(LastMessage(), "Mail attachments are full.")
        end)
    end)

    H.add("items on the cursor block attachment", function()
        WithStubs(function()
            Reset()
            state.cursor = "held"
            local ns = Addon()
            ns.AttachCategory("cloth")
            H.eq(#state.attached, 0)
            H.eq(LastMessage(), "Put down the item on your cursor first.")
        end)
    end)

    H.add("a second click while pending is refused", function()
        WithStubs(function()
            Reset()
            local ns = Addon()
            ns.AttachCategory("cloth")
            ns.AttachCategory("cloth")
            H.eq(#state.attached, 2, "no duplicate attachment while pending")
            H.eq(LastMessage(), "Still updating the previous attachment. Try again in a moment.")
        end)
    end)

    H.add("client refusal is reported and nothing is counted as attached", function()
        WithStubs(function()
            Reset()
            state.refuseUse = true
            local ns = Addon()
            local confirmed = false
            ns.OnAttachConfirmed = function() confirmed = true end
            ns.AttachCategory("cloth")
            FireTimers()
            H.eq(LastMessage(), "No stacks were confirmed in the mail. Check that the items can be mailed.")
            H.eq(confirmed, false, "subject hook not triggered")
        end)
    end)

    H.add("partial success reports only the confirmed stack (issue #7)", function()
        WithStubs(function()
            Reset()
            state.skipCall[2] = true -- the second stack is silently not attached
            local ns = Addon()
            ns.AttachCategory("cloth")
            ns.OnMailSendInfoUpdate()
            H.eq(#state.timers, 1, "waits for the guard because only one of two confirmed")
            FireTimers()
            H.eq(LastMessage(), "Confirmed 1 of 2 cloth stack(s) in the mail. Check the mail before sending: 1 could not be confirmed.")
        end)
    end)

    H.add("an unrelated count change is never reported as a category attachment (issue #7)", function()
        WithStubs(function()
            Reset()
            state.skipCall[2] = true
            local ns = Addon()
            ns.AttachCategory("cloth")
            -- A manual drag adds a herb to the mail while the operation is pending.
            state.attached[#state.attached + 1] = { itemID = 3, count = 5, name = "Peacebloom" }
            ns.OnMailSendInfoUpdate()
            FireTimers()
            H.truthy(not LastMessage():find("Attached 2", 1, true), "must not claim two attached")
            H.eq(LastMessage(), "Confirmed 1 of 2 cloth stack(s) in the mail. Check the mail before sending: 1 could not be confirmed. Other attachments changed during the attempt; review the mail.")
        end)
    end)

    H.add("a late event after the guard does not produce a second report (issue #7)", function()
        WithStubs(function()
            Reset()
            state.skipCall[2] = true
            local ns = Addon()
            ns.AttachCategory("cloth")
            FireTimers()
            local reported = #state.messages
            -- The second stack appears late; the operation is already finalised.
            state.attached[#state.attached + 1] = { itemID = 4, count = 2, name = "Silk Cloth" }
            ns.OnMailSendInfoUpdate()
            H.eq(#state.messages, reported, "late event is ignored")
        end)
    end)

    H.add("mailbox closed mid-operation reports nothing and blocks no later attempt", function()
        WithStubs(function()
            Reset()
            local ns = Addon()
            state.skipCall[2] = true -- keep Silk Cloth in the bag for the next operation
            ns.AttachCategory("cloth")
            ns.OnMailClosed()
            FireTimers()
            H.eq(#state.messages, 0, "no report after the mailbox closed")
            ns.AttachCategory("cloth")
            ns.OnMailSendInfoUpdate()
            H.eq(LastMessage(), "Attached 1 cloth stack(s).", "a new operation is allowed after close")
        end)
    end)

    H.add("an item left on the cursor stops further attempts and is reported (issue #7)", function()
        WithStubs(function()
            Reset()
            state.cursorOnCall = 1
            local ns = Addon()
            ns.AttachCategory("cloth")
            H.eq(state.useCalls, 1, "no second attempt while the cursor is occupied")
            ns.OnMailSendInfoUpdate()
            FireTimers()
            H.truthy(LastMessage():find("cursor and was not moved", 1, true), "cursor warning shown")
            H.truthy(LastMessage():find("Confirmed 1 of 1", 1, true) or LastMessage():find("Attached 1", 1, true),
                "only the confirmed stack is reported")
        end)
    end)

    H.add("no matching stacks changes nothing", function()
        WithStubs(function()
            Reset({ [0] = { [1] = { itemID = 2, itemName = "Linen Robe", stackCount = 1 } } })
            local ns = Addon()
            ns.AttachCategory("cloth")
            H.eq(#state.attached, 0)
            H.eq(LastMessage(), "No eligible cloth stacks found.")
        end)
    end)

    H.add("stacks that changed after the scan are revalidated and skipped (issue #7)", function()
        WithStubs(function()
            Reset()
            local ns = Addon()
            -- The first stack changes count between the scan (read 1) and revalidation (read 2).
            local originalInfo = C_Container.GetContainerItemInfo
            local reads = 0
            C_Container.GetContainerItemInfo = function(bag, slot)
                if bag == 0 and slot == 1 then
                    reads = reads + 1
                    if reads == 2 then state.bags[0][1].stackCount = 1 end
                end
                return originalInfo(bag, slot)
            end
            ns.AttachCategory("cloth")
            H.eq(state.useCalls, 1, "only the unchanged Silk Cloth stack is attempted")
            H.eq(state.attached[1].itemID, 4, "the changed Linen Cloth stack is not moved")
        end)
    end)
end
