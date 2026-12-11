local _, ns = ...
local book, picker, guild, friends, refresh

local function call(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, a, b = pcall(fn, ...)
    if ok then return ns.Readable(a), ns.Readable(b) end
end

local ALT_LIMIT = 24

local function lookupAlts(query)
    local fetch = C_AutoComplete and C_AutoComplete.GetAutoCompleteResults
    local flags, priorities = Enum and Enum.AutoCompleteEntryFlag, Enum and Enum.AutoCompletePriority
    local account = flags and flags.AccountCharacter
    local alt, same = priorities and priorities.AccountCharacter, priorities and priorities.AccountCharacterSameRealm
    if type(fetch) ~= "function" or type(account) ~= "number"
        or type(alt) ~= "number" or type(same) ~= "number" then
        return nil, "unavailable"
    end
    -- Blizzard passes a UTF-8 character offset, not the byte length.
    local _, cursor = query:gsub("[^\128-\191]", "")
    local cap = ALT_LIMIT
    local matches = call(fetch, query, cap + 1, cursor, true, account, 0)
    if type(matches) ~= "table" then
        -- Stock autocomplete asks for six entries. Retry at its size if a
        -- build rejects the larger request; neither call changes the draft.
        cap = 5
        matches = call(fetch, query, cap + 1, cursor, true, account, 0)
    end
    if type(matches) ~= "table" then return nil, "unavailable" end
    local suggestions = {}
    for i = 1, cap do
        local item = ns.Readable(rawget(matches, i))
        if type(item) == "table" then
            local priority = ns.Readable(rawget(item, "priority"))
            if priority == alt or priority == same then
                local name = ns.Readable(rawget(item, "name"))
                local entry = ns.Address(name)
                -- Keep Blizzard's address exactly; don't clean up a malformed
                -- string or treat a display name as an alternate address.
                if entry and entry.address == name then
                    suggestions[#suggestions + 1] = { entry = entry, sameRealm = priority == same }
                end
            end
        end
    end
    return suggestions, ns.Readable(rawget(matches, cap + 1)) ~= nil and "limited" or nil
end

local function init()
    if book then return end
    if type(MailstromDB) ~= "table" then MailstromDB = {} end
    local db = MailstromDB
    if type(db.alts) ~= "table" then db.alts = {} end
    if type(db.saved) ~= "table" then db.saved = {} end
    book = ns.NewBook(db)
end

local function remember()
    if not book then return end
    -- On Forever UnitFullName returns FIRST NAME, SURNAME (not realm).
    -- GetUnitName with showServerName returns the complete native name.
    local full = call(GetUnitName, "player", true)
    if type(full) ~= "string" or not full:find(" ", 1, true) then
        local first, surname = call(UnitFullName, "player")
        if type(first) == "string" and type(surname) == "string" and surname ~= "" then
            full = first .. " " .. surname
        else
            -- An incomplete first name is not safe to store as a mail address.
            return
        end
    end
    book:remember(full, nil, call(UnitGUID, "player"))
end

local function roster(countFn, nameFn, max)
    local count = call(countFn)
    if type(count) ~= "number" or count < 0 or count > max or count % 1 ~= 0 then return end
    local rows = {}
    for index = 1, count do
        local name = call(nameFn, index)
        if type(name) == "string" and name ~= "" then rows[#rows + 1] = name end
    end
    if count > 0 and #rows == 0 then return end
    return rows
end

local function collect()
    guild = call(IsInGuild) == true and roster(GetNumGuildMembers, GetGuildRosterInfo, 1500) or nil
    friends = C_FriendList and roster(C_FriendList.GetNumFriends, function(index)
        local info = C_FriendList.GetFriendInfoByIndex(index)
        return info and info.name
    end, 1000) or nil
end

function ns.addressEvent(event, arg)
    if event == "ADDON_LOADED" and arg == "Mailstrom" then init()
    elseif event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
        init()
        remember()
    elseif event == "GUILD_ROSTER_UPDATE" or event == "PLAYER_GUILD_UPDATE" or event == "FRIENDLIST_UPDATE" then
        if picker and picker:IsShown() then collect(); refresh() end
    end
end

function ns.hideBook()
    if picker then picker:Hide() end
end

local function button(parent, label, width, height, left, top, click)
    local control = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    control:SetSize(width, height)
    control:SetPoint("TOPLEFT", left, top)
    control:SetText(label)
    control:SetScript("OnClick", click)
    return control
end

local function edit(parent, width, left, top, length)
    local control = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    control:SetSize(width, 22)
    control:SetPoint("TOPLEFT", left, top)
    control:SetAutoFocus(false)
    control:SetMaxLetters(length)
    control:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    return control
end

local function build(panel)
    picker = CreateFrame("Frame", nil, MailFrame, "BackdropTemplate")
    picker:SetSize(364, 370)
    picker:SetFrameStrata("DIALOG")
    picker:SetFrameLevel(panel:GetFrameLevel() + 2)
    picker:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    picker:EnableMouse(true)
    local title = picker:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", 13, -12)
    title:SetText("Mailstrom address book")
    button(picker, "Close", 64, 21, 285, -8, ns.hideBook)

    local selectedGroup, editKey, removeKey, editLegacy
    local altQuery, liveAlts, altStatus
    local page, pageSize = 1, 7
    local search, manual = edit(picker, 238, 92, -65, 96), edit(picker, 205, 14, -317, 96)
    local searchLabel = picker:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    searchLabel:SetPoint("TOPLEFT", 15, -70)
    searchLabel:SetText("Find address:")
    local status = picker:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    status:SetPoint("TOPLEFT", 15, -94)
    status:SetPoint("TOPRIGHT", -15, -94)
    status:SetJustifyH("LEFT")
    status:SetWordWrap(false)

    local tabs = {}
    for i, tab in ipairs({ "All", "Alts", "Guild", "Friends", "Saved" }) do
        local group = tab ~= "All" and tab or nil
        tabs[i] = button(picker, tab, 66, 23, 13 + (i - 1) * 68, -34, function()
            selectedGroup, page, removeKey = group, 1, nil
            if group == "Alts" then altQuery = nil end
            refresh()
        end)
    end

    local function selectRow(row)
        if not row or not ns.SendTab() then return end
        if row.sources.Saved then
            editKey, removeKey, editLegacy = row.savedKey, nil, row.legacy ~= nil
            manual:SetText(row.savedText)
            refresh()
        end
        if row.blocked then ns.Report(row.blocked); return end
        local field = SendMailNameEditBox
        if field then
            local max = call(field.GetMaxLetters, field)
            if type(max) == "number" and max > 0 and #row.address > max then
                ns.Report("This address may not fit the recipient field. Please enter it manually.")
                return
            end
            local previous = ns.Readable(field:GetText())
            if type(previous) ~= "string" then
                ns.Report("The client recipient field is unavailable.")
                return
            end
            local written = pcall(field.SetText, field, row.address)
            if written and call(field.GetText, field) == row.address then return end
            if ns.SendTab() then
                pcall(field.SetText, field, previous)
                if call(field.GetText, field) == previous then
                    ns.Report("The exact address was not accepted. The previous To text was restored.")
                    return
                end
            end
            ns.Report("The client did not accept the exact address. Check To before sending.")
        end
    end

    local controls = {}
    for i = 1, pageSize do
        local row = button(picker, "", 338, 21, 13, -111 - (i - 1) * 22, function(self)
            ns.Try(function() selectRow(self.entry) end)
        end)
        row:SetScript("OnEnter", function(self)
            if not GameTooltip or not self.entry then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText("To: " .. self.entry.address)
            if self.entry.blocked then GameTooltip:AddLine(self.entry.blocked, 1, 1, 1, true) end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        row:GetFontString():ClearAllPoints()
        row:GetFontString():SetWordWrap(false)
        row:GetFontString():SetPoint("LEFT", 6, 0)
        row:GetFontString():SetPoint("RIGHT", -6, 0)
        row:GetFontString():SetJustifyH("LEFT")
        controls[i] = row
    end
    local prev = button(picker, "Previous", 75, 22, 13, -269, function() page = page - 1; refresh() end)
    local nextPage = button(picker, "Next", 75, 22, 276, -269, function() page = page + 1; refresh() end)

    local indicator = picker:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    indicator:SetPoint("TOP", 0, -276)
    local hint = picker:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hint:SetPoint("TOPLEFT", 14, -300)
    local function clearEdit()
        editKey, removeKey, editLegacy = nil, nil, nil
        manual:SetText("")
    end
    local save = button(picker, "Add", 63, 22, 221, -317, function()
        local ok, message = book:save(manual:GetText(), editKey)
        if not ok then ns.Report(message); return end
        clearEdit()
        selectedGroup, page = "Saved", 1
        refresh()
    end)
    local remove = button(picker, "Remove", 66, 22, 285, -317, function()
        if not editKey then return end
        if removeKey ~= editKey then removeKey = editKey; refresh(); return end
        book:remove(editKey)
        clearEdit()
        refresh()
    end)
    button(picker, "New saved address", 124, 20, 13, -343, function() clearEdit(); refresh(); manual:SetFocus() end)

    refresh = function()
        local term = search:GetText()
        local suggestions, lookupState
        if selectedGroup == "Alts" then
            local query = term:match("^%s*(.-)%s*$")
            if altQuery ~= query then
                altQuery = query
                liveAlts, altStatus = lookupAlts(query)
            end
            suggestions, lookupState = liveAlts, altStatus
        end
        local entries = book:rows(guild, friends, selectedGroup, term, suggestions)
        local pages = math.max(1, math.ceil(#entries / pageSize))
        page = math.max(1, math.min(pages, page))
        for i, tab in ipairs(tabs) do
            tab:SetEnabled((ns.groups[i - 1] or "All") ~= (selectedGroup or "All"))
        end
        for i, row in ipairs(controls) do
            local entry = entries[(page - 1) * pageSize + i]
            row.entry = entry
            if entry then
                local realmLabels = { unknown = "; realm unknown", inferred = "; realm inferred",
                    verified = "; realm observed" }
                local marker = entry.legacy and "; confirm realm" or (realmLabels[entry.realmOrigin] or "")
                if entry.native then marker = marker .. "; Blizzard" end
                row:SetText((entry.previousAddress or entry.address) .. "  (" .. entry.tags .. marker .. ")")
                row:Show()
            else
                row:Hide()
            end
        end
        prev:SetEnabled(page > 1)
        nextPage:SetEnabled(page < pages)
        indicator:SetText(("%d / %d"):format(page, pages))
        if selectedGroup == "Guild" and not guild then
            status:SetText("Guild roster unavailable or not loaded.")
        elseif selectedGroup == "Friends" and not friends then
            status:SetText("Friends list unavailable or not loaded.")
        elseif selectedGroup == "Alts" and lookupState == "limited" then
            status:SetText("Blizzard results limited. Refine your search.")
        elseif selectedGroup == "Alts" and (altQuery or "") == "" then
            status:SetText("Type an alt's name to find more.")
        elseif selectedGroup == "Alts" and lookupState == "unavailable" then
            status:SetText("Blizzard lookup unavailable; showing remembered alts.")
        elseif #entries == 0 then
            status:SetText("No matching addresses.")
        else
            status:SetText(("%d matching address%s"):format(#entries, #entries == 1 and "" or "es"))
        end
        hint:SetText(editLegacy and "Confirm the address, including realm if known"
            or (editKey and "Editing saved address" or "Save a character name or Name-Realm"))
        save:SetText(editKey and "Rename" or "Add")
        remove:SetText(removeKey and "Confirm" or "Remove")
        remove:SetEnabled(editKey ~= nil)
    end
    search:SetScript("OnTextChanged", function() page = 1; refresh() end)
    picker:HookScript("OnHide", function()
        altQuery, liveAlts, altStatus = nil, nil, nil
        search:ClearFocus(); manual:ClearFocus(); clearEdit()
    end)
    picker:Hide()

    picker.position = function()
        local rootScale = UIParent:GetEffectiveScale()
        local ratio = panel:GetEffectiveScale() / rootScale
        local right, top = panel:GetRight(), panel:GetTop()
        local left, mailTop, bottom = MailFrame:GetLeft(), MailFrame:GetTop(), MailFrame:GetBottom()
        if not right or not top or not left or not mailTop or not bottom then return false end
        local screenW, screenH = UIParent:GetWidth() / ratio, UIParent:GetHeight() / ratio
        local function place(anchor, parent, point, x, y, w, h)
            local scale = math.min(1, w / picker:GetWidth(), h / picker:GetHeight())
            if scale < 0.75 then return false end
            picker:SetScale(scale)
            picker:ClearAllPoints()
            picker:SetPoint(anchor, parent, point, x, y)
            return true
        end
        return place("TOPLEFT", panel, "TOPRIGHT", 6, 0, screenW - right - 12, top - 8)
            or place("TOPLEFT", MailFrame, "BOTTOMLEFT", 0, -6, screenW - left - 8, bottom - 12)
            or place("BOTTOMLEFT", MailFrame, "TOPLEFT", 0, 6, screenW - left - 8, screenH - mailTop - 12)
    end
end

function ns.createBook(panel)
    button(panel, "Address book", 114, 23, 9, -274, function()
        if not ns.SendTab() then return end
        if picker and picker:IsShown() then ns.hideBook(); return end
        init()
        remember()
        if not picker then build(panel) end
        if call(IsInGuild) and C_GuildInfo then call(C_GuildInfo.GuildRoster) end
        if C_FriendList then call(C_FriendList.ShowFriends) end
        collect()
        if not picker.position() then
            ns.Report("Not enough room beside the mailbox for the address book. Try a smaller UI scale.")
            return
        end
        picker:Show()
        refresh()
    end)
end
