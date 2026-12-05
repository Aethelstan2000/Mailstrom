-- Attachment engine tests against a stubbed WoW API. These exercise control flow only;
-- they do not establish in-client behaviour (see docs/IN_GAME_TEST_CHECKLIST.md).
-- By Aethelstan Eluneweald of The Iceni
return function(H)
    local GLOBALS = {
        "CreateFrame", "MailFrame", "SendMailFrame", "DEFAULT_CHAT_FRAME", "C_Container",
        "C_Item", "C_Timer", "GetSendMailItem", "GetCursorInfo", "InCombatLockdown",
        "ATTACHMENTS_MAX_SEND", "Enum", "SlashCmdList",
    }

    -- Stub frame: any unknown method is a no-op returning the frame.
    local function StubFrame(extra)
        local object = setmetatable(extra or {}, { __index = function(_, key)
            return function(self) return self end
        end })
        return object
    end

    local state

    local function Reset(bagStacks, fullAt)
        state = {
            bags = bagStacks,
            attached = {},            -- list of names in mail slots
            cursor = nil,
            messages = {},
            timers = {},
            maxAttach = 12,
            refuseUse = false,        -- simulate the client refusing attachments
            cursorOnUse = false,      -- simulate the client leaving an item on the cursor
            confirmed = nil,
        }
        if fullAt then
            for index = 1, fullAt do state.attached[index] = "Filler" end
        end
    end

    local function Install()
        _G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) state.messages[#state.messages + 1] = text end }
        _G.ATTACHMENTS_MAX_SEND = 12
        _G.InCombatLockdown = function() return false end
        _G.GetCursorInfo = function() return state.cursor end
        _G.GetSendMailItem = function(index)
            local name = state.attached[index]
            if name then return name, 0, nil, 1, nil end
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
                if state.refuseUse then return end
                local stack = state.bags[bag][slot]
                state.attached[#state.attached + 1] = stack.itemName
                state.bags[bag][slot] = nil
                if state.cursorOnUse then state.cursor = "item" end
            end,
        }
        local mailFrame = StubFrame({ IsShown = function() return true end, GetFrameStrata = function() return "HIGH" end, GetFrameLevel = function() return 5 end })
        local sendFrame = StubFrame({ IsShown = function() return true end })
        _G.MailFrame = mailFrame
        _G.SendMailFrame = sendFrame
        _G.CreateFrame = function() return StubFrame({ IsShown = function() return false end }) end
        _G.Enum = nil
        _G.SlashCmdList = {}
    end

    local function Fire(callbackList)
        for _, callback in ipairs(callbackList) do callback() end
        state.timers = {}
    end

    -- Returns the last chat line without the "|cff...Mailstrom:|r " colour prefix.
    local function LastMessage()
        local line = state.messages[#state.messages] or ""
        return (line:gsub("^|cff%x+Mailstrom:|r ", ""))
    end

    local function Addon()
        -- Re-load fresh so module state (pending) starts clean for each test.
        local ns = H.loadAddon({
            "Core.lua", "Classification.lua", "Selection.lua", "Attach.lua", "Subject.lua",
            "AddressBook.lua", "AddressBookSources.lua", "AddressBookUI.lua",
            "Commands.lua", "Panel.lua", "Mailstrom.lua",
        })
        return ns
    end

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

    H.add("attaches only matching stacks and confirms from the mail event", function()
        WithStubs(function()
            Reset(Bags())
            local ns = Addon()
            state.classes = classes
            local confirmed
            ns.OnAttachConfirmed = function(key, count) confirmed = { key = key, count = count } end

            ns.AttachCategory("cloth")
            H.eq(#state.attached, 2, "two cloth stacks attempted")
            H.eq(state.attached[1], "Linen Cloth")
            H.eq(state.attached[2], "Silk Cloth")
            H.eq(#state.messages, 0, "no result is reported until the mail confirms")

            ns.OnMailSendInfoUpdate()
            H.eq(confirmed.count, 2, "confirmed by mail event")
            H.eq(confirmed.key, "cloth")
            H.eq(LastMessage(), "Attached 2 cloth stack(s).")
        end)
    end)

    H.add("full mail attaches nothing and says so", function()
        WithStubs(function()
            Reset(Bags(), 12)
            local ns = Addon()
            state.classes = classes
            ns.AttachCategory("cloth")
            H.eq(#state.attached, 12, "no new attachments")
            H.eq(LastMessage(), "Mail attachments are full.")
        end)
    end)

    H.add("items on the cursor block attachment", function()
        WithStubs(function()
            Reset(Bags())
            state.cursor = "held"
            local ns = Addon()
            state.classes = classes
            ns.AttachCategory("cloth")
            H.eq(#state.attached, 0)
            H.eq(LastMessage(), "Put down the item on your cursor first.")
        end)
    end)

    H.add("a second click while pending is refused", function()
        WithStubs(function()
            Reset(Bags())
            local ns = Addon()
            state.classes = classes
            ns.AttachCategory("cloth")
            ns.AttachCategory("cloth")
            H.eq(#state.attached, 2, "no duplicate attachment while pending")
            H.eq(LastMessage(), "Still updating the previous attachment. Try again in a moment.")
        end)
    end)

    H.add("client refusal is reported and nothing is counted", function()
        WithStubs(function()
            Reset(Bags())
            state.refuseUse = true
            local ns = Addon()
            state.classes = classes
            ns.AttachCategory("cloth")
            Fire(state.timers)
            H.eq(LastMessage(), "No stacks were attached. Check that the items can be mailed.")
        end)
    end)

    H.add("guard timeout finalises a partial result", function()
        WithStubs(function()
            Reset(Bags())
            local ns = Addon()
            state.classes = classes
            ns.AttachCategory("cloth")
            -- Only one stack appears in the mail before the timeout.
            state.attached = { "Linen Cloth" }
            Fire(state.timers)
            H.eq(LastMessage(), "Attached 1 of 2 cloth stack(s). Click again for more.")
        end)
    end)

    H.add("an item left on the cursor stops the loop and is reported", function()
        WithStubs(function()
            Reset(Bags())
            state.cursorOnUse = true
            local ns = Addon()
            state.classes = classes
            ns.AttachCategory("cloth")
            H.eq(#state.attached, 1, "stops after the cursor is occupied")
            ns.OnMailSendInfoUpdate()
            H.truthy(LastMessage():find("cursor and was not moved", 1, true), "cursor warning shown")
        end)
    end)

    H.add("no matching stacks changes nothing", function()
        WithStubs(function()
            Reset({ [0] = { [1] = { itemID = 2, itemName = "Linen Robe", stackCount = 1 } } })
            local ns = Addon()
            state.classes = classes
            ns.AttachCategory("cloth")
            H.eq(#state.attached, 0)
            H.eq(LastMessage(), "No eligible cloth stacks found.")
        end)
    end)

    H.add("closing the mailbox clears a pending operation silently", function()
        WithStubs(function()
            Reset(Bags())
            local ns = Addon()
            state.classes = classes
            ns.AttachCategory("cloth")
            ns.OnMailClosed()
            local count = #state.messages
            ns.AttachCategory("cloth")
            H.truthy(#state.messages > count, "new attachment operation allowed after close")
        end)
    end)
end
