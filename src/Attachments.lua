local _, ns = ...

local function subjectChoice(before, current, observedNative, label, sameRevision)
    if not sameRevision or type(before) ~= "string" or type(current) ~= "string" then return end
    if before:match("^%s*$") then
        if current:match("^%s*$") or current == observedNative then
            return label == "BOE Gear" and "Unusable BOE gear" or (label .. " materials")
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
        then return false end
    if key == "boeGear" then
        if type(api.playerClass) ~= "function" then return false end
        local class, subclass, bind, quality, equipLoc = api.itemInfo(item.link)
        return ns.IsUnusableBOE(api.playerClass(), quality, class, subclass, bind, equipLoc)
    end
    if not ns.materialIDs[item.id] then return false end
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

    -- Native bag actions choose their own free mail slots. Reconcile newly
    -- occupied slots against the attempted stacks, without using slot count
    -- alone as evidence. Identical stacks are matched one-to-one.
    local function inspectBatch(tx)
        local current, added = api.mail(tx.limit), {}
        for slot = 1, tx.limit do
            local before, after = tx.before[slot], current[slot]
            if before then
                if not same(before, after) then return end
            elseif after then
                added[#added + 1] = after
            end
        end
        if #added > #tx.requests then return end
        local used, vacant, confirmed = {}, {}, 0
        for i, request in ipairs(tx.requests) do
            vacant[i] = api.bagItem(request.bag, request.slot) == nil
        end
        -- Resolve links before link-less observations so weak matches cannot
        -- take a candidate needed by a stronger observation.
        for pass = 1, 2 do
            for _, item in ipairs(added) do
                if (pass == 1) == (item.link ~= nil)
                    and type(item.id) == "number" and type(item.count) == "number" then
                    local match
                    for i, request in ipairs(tx.requests) do
                        if not used[i] and item.id == request.item.id and item.count == request.item.count
                            and (not item.link or item.link == request.item.link) then
                            match = i
                            if vacant[i] then break end
                        end
                    end
                    if not match then return end
                    used[match] = true
                    if vacant[match] then confirmed = confirmed + 1 end
                end
            end
        end
        return confirmed, current
    end

    local function settleBatch(tx, expired)
        if not api.ready() then self:cancel(); return end
        if api.limit() ~= tx.limit or not api.cursorEmpty() then
            finish(tx, "Mailbox or cursor changed; check the draft and bags.")
            return
        end
        local confirmed, current = inspectBatch(tx)
        if not confirmed then
            finish(tx, "Draft changed unexpectedly; check its attachments.")
        elseif confirmed == #tx.requests or expired then
            tx.count = confirmed
            if confirmed > 0 then applySubject(tx, current, tx.limit) end
            if confirmed < #tx.requests then
                finish(tx, ("Only %d of %d attempted stacks could be verified. Check the draft and bags.")
                    :format(confirmed, #tx.requests))
            else
                finish(tx, tx.stopMessage)
            end
        end
    end

    local function attachNative(key, tx, before)
        local budget, candidates = 0, {}
        tx.before, tx.requests = before, {}
        for slot = 1, tx.limit do
            local entry = before[slot]
            if not entry then
                budget = budget + 1
            elseif type(entry.id) ~= "number" or type(entry.count) ~= "number" then
                finish(tx, "Existing attachments could not be read. Check the draft before trying again.")
                return
            end
        end

        -- Snapshot sources before item movements; do not sweep up contents
        -- that moved into another source slot during this hardware click.
        for _, bag in ipairs(api.bags()) do
            for slot = 1, api.bagSize(bag) do
                local item = api.bagItem(bag, slot)
                if eligible(api, key, item) then
                    candidates[#candidates + 1] = { bag = bag, slot = slot, item = item }
                end
            end
        end
        self.activeBatch = tx
        for _, request in ipairs(candidates) do
            if self.activeBatch ~= tx then return end
            if #tx.requests == budget then break end
            if not api.ready() then self:cancel(); return end
            if not api.nativeSafe() or not api.cursorEmpty() or api.limit() ~= tx.limit
                or (#tx.requests == 0 and not api.canMove()) then
                tx.stopMessage = "Mailbox or cursor changed; check the draft before clicking again."
                break
            end
            if not inspectBatch(tx) then
                tx.stopMessage = "Draft changed unexpectedly; check its attachments."
                break
            end
            local current = api.bagItem(request.bag, request.slot)
            if same(request.item, current) and eligible(api, key, current) then
                tx.requests[#tx.requests + 1] = request
                local accepted = api.use(request.bag, request.slot)
                if self.activeBatch ~= tx then return end
                if not accepted or tx.interrupted then
                    tx.stopMessage = "The client stopped the batch; check the draft and bags."
                    break
                end
            end
        end
        self.activeBatch = nil
        if #tx.requests == 0 then finish(tx, tx.stopMessage); return end
        self.pending = tx
        settleBatch(tx, false)
        if self.pending == tx then
            api.report("Checking the attachment batch. No more items will move until you click again.")
            api.wait(function()
                if self.pending == tx then self:poll(true) end
            end)
        end
    end

    -- Read-only candidate preview; the Confirm button performs a fresh scan.
    -- Never retain bag slots or initiate item movement from the preview.
    function self:previewGear()
        if not api.ready() or not api.available() then return nil, "Open the Send Mail tab first." end
        if self.pending or self.activeBatch then return nil, "Wait for the previous attachment." end
        local slots, limit = api.mail(api.limit()), api.limit()
        local free = 0
        for i = 1, limit do
            if not slots[i] then free = free + 1 end
        end
        local found = {}
        for _, bag in ipairs(api.bags()) do
            for slot = 1, api.bagSize(bag) do
                local item = api.bagItem(bag, slot)
                if eligible(api, "boeGear", item) then
                    found[#found + 1] = item
                end
            end
        end
        return { items = found, free = free }
    end

    function self:cancel()
        self.pending, self.activeBatch = nil, nil
    end

    function self:onFailure()
        -- A synchronous refusal stops submissions. An asynchronous refusal
        -- is not a deadline: other requests may still succeed.
        if self.activeBatch then
            self.activeBatch.interrupted = true
        elseif self.pending and self.pending.requests then
            self.pending.stopMessage = "The client reported a mail failure; check the draft and bags."
            self:poll(false)
        else
            self:poll(true)
        end
    end

    function self:poll(expired)
        if self.activeBatch then return end
        local tx = self.pending
        if not tx then return end
        if tx.requests then settleBatch(tx, expired); return end
        local outcome = observe(tx)
        if outcome == "closed" then self:cancel(); return end
        if outcome == "confirmed" then
            finish(tx, "Click again to continue if needed.")
        elseif outcome == "changed" or expired then
            finish(tx, "Could not verify the last move. Check the outgoing slots, bags and cursor.")
        end
    end

    function self:attach(key, label)
        if self.pending or self.activeBatch then api.report("Still checking the previous attachment."); return end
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
        -- Never right-click BOE equipment: UseContainerItem could EQUIP and
        -- bind it rather than attach it. Use explicit pickup/mail-slot clicks.
        if key ~= "boeGear" and batch and api.hasNative and api.hasNative() then
            attachNative(key, tx, before)
            return
        end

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
