local _, ns = ...

local function subjectChoice(before, current, observedNative, label, sameRevision)
    if not sameRevision or type(before) ~= "string" or type(current) ~= "string" then return end
    if before:match("^%s*$") then
        if current:match("^%s*$") or current == observedNative then
            return label .. " materials"
        end
    elseif current ~= before and current == observedNative then
        -- Blizzard can replace text equal to its previous default when a
        -- hole is filled ahead of an existing attachment. Preserve our snapshot.
        return before
    end
end
ns.SubjectChoice = subjectChoice

local function same(a, b)
    if a == nil or b == nil then return a == b end
    return a.id == b.id and a.count == b.count and a.link == b.link
end

local function firstFree(slots, limit)
    for slot = 1, limit do
        if slots[slot] == nil then return slot end
    end
end

local function eligible(api, key, item)
    if not item or item.locked ~= false or item.bound ~= false or item.loot ~= false
        or type(item.count) ~= "number" or item.count < 1 or type(item.link) ~= "string"
        or not ns.materialIDs[item.id] then return false end
    local class, subclass, bind = api.itemInfo(item.link)
    return bind == 0 and ns.Classify(key, item.id, class, subclass)
end

-- api is the thin client boundary. No timer or event path calls move/restore.
function ns.NewAttachments(api)
    local self = {}

    local function finish(tx, message)
        self.pending = nil
        local count = tx.count
        local success = count > 0 and ("Attached " .. count .. " " .. tx.label:lower() ..
            (count == 1 and " stack." or " stacks.")) or nil
        if success and message then message = success .. " " .. message end
        api.report(message or success or "No eligible stacks found.")
    end

    local function applySubject(tx, slots, limit)
        if tx.subjectHandled then return end
        tx.subjectHandled = true
        local current, revision = api.subject()
        local first
        for slot = 1, limit do
            if slots[slot] then first = slots[slot]; break end
        end
        local title
        if first and type(first.name) == "string" then
            title = first.name .. (first.count > 1 and (" (" .. first.count .. ")") or "")
        end
        local native = title and title == api.nativeSubject() and title or nil
        local desired = subjectChoice(tx.subject, current, native, tx.label, tx.revision == revision)
        if desired and desired ~= current then api.setSubject(desired) end
    end

    local function observe(tx)
        if not api.ready() then return "closed" end
        if api.limit() ~= tx.limit then return "changed" end
        local current = api.mail(tx.limit)
        for slot = 1, tx.limit do
            if slot ~= tx.target and not same(current[slot], tx.before[slot]) then
                return "changed"
            end
        end
        local result = current[tx.target]
        if not result or type(result.id) ~= "number" or type(result.count) ~= "number" then
            return "waiting"
        end
        if result.id ~= tx.item.id or result.count ~= tx.item.count
            or (result.link and result.link ~= tx.item.link) then
            return "changed"
        end
        -- Whole-stack movement should leave its old slot vacant. Don't
        -- mistake an unresolved read or an unrelated replacement for proof.
        if not api.cursorEmpty() or api.bagItem(tx.bag, tx.slot) ~= nil then
            return "waiting"
        end
        tx.count = tx.count + 1
        applySubject(tx, current, tx.limit)
        return "confirmed"
    end

    function self:cancel()
        self.pending = nil
    end

    function self:poll(expired)
        local tx = self.pending
        if not tx then return end
        local outcome = observe(tx)
        if outcome == "closed" then self:cancel(); return end
        if outcome == "confirmed" then
            finish(tx, "Click again to continue if needed.")
        elseif outcome == "changed" or expired then
            finish(tx, "Could not verify the last move. Check the outgoing slots, bags and cursor.")
        end
    end

    function self:attach(key, label)
        if self.pending then api.report("Still checking the previous attachment."); return end
        if not api.ready() then return end
        if not api.available() then api.report("Required mailbox or bag APIs are unavailable."); return end
        if api.inCombat() then api.report("Cannot attach items during combat."); return end
        if not api.cursorEmpty() then api.report("Put down what you are holding first."); return end
        if not api.canMove() then api.report("Wait for Blizzard's mailbox action to finish."); return end
        local limit = api.limit()
        local before = api.mail(limit)
        if not firstFree(before, limit) then api.report("No free attachment slots."); return end
        local batch = api.canBatch()
        local tx = { limit = limit, label = label, count = 0 }
        tx.subject, tx.revision = api.subject()

        for _, bag in ipairs(api.bags()) do
            for slot = 1, api.bagSize(bag) do
                if not api.ready() then return end
                if api.inCombat() or not api.cursorEmpty() then
                    finish(tx, "Stopped because combat started or the cursor is busy.")
                    return
                end
                if not api.canMove() or api.limit() ~= limit then
                    finish(tx, "Mailbox state changed; check the draft before clicking again.")
                    return
                end
                local item = api.bagItem(bag, slot)
                if eligible(api, key, item) then
                    before = api.mail(limit)
                    local target = firstFree(before, limit)
                    if not target then finish(tx); return end
                    local current = api.bagItem(bag, slot)
                    if same(item, current) and eligible(api, key, current) then
                        tx.bag, tx.slot, tx.item, tx.before, tx.target = bag, slot, current, before, target
                        local placed = api.move(tx)
                        local outcome = observe(tx)
                        if outcome == "closed" then return end
                        if outcome ~= "confirmed" then
                            if placed and outcome == "waiting" and api.cursorEmpty() then
                                self.pending = tx
                                api.report("Waiting for confirmation. No more stacks will move on this click.")
                                api.wait(function()
                                    if self.pending == tx then self:poll(true) end
                                end)
                            else
                                if api.cursorEmpty() then
                                    finish(tx, "The move was blocked or changed unexpectedly. Check the bags and mail.")
                                else
                                    finish(tx, "An item is still held. Put it down in a free bag slot before retrying.")
                                end
                            end
                            return
                        elseif not batch or not api.canBatch() then
                            finish(tx, "Mailbox compatibility mode: click again for another stack.")
                            return
                        elseif not placed or not firstFree(api.mail(limit), limit) then
                            finish(tx)
                            return
                        end
                    end
                end
            end
        end
        finish(tx)
    end
    return self
end
