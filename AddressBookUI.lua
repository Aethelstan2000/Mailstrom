-- Mailstrom: recipient popup. Selecting a recipient fills the To field only; it never sends.
-- By Aethelstan Eluneweald of The Iceni
local _, ns = ...

local ROW_HEIGHT = 16
local POPUP_WIDTH = 260
local POPUP_HEIGHT = 380
local MAX_ROWS = 400

local popup, searchBox, nameBox, statusText, scrollFrame, content
local rowPool = {}
local selectedSaved = nil -- index into db.saved when editing a Saved entry

local function FillRecipient(address)
    if not address or not SendMailNameEditBox or not ns.IsSendTabOpen() then
        return
    end
    -- SetText only: no focus change to Send, no subject, body, money or COD changes.
    SendMailNameEditBox:SetText(address)
end

local function ReportEditorResult(ok, reason)
    if ok then
        ns.Print("Saved recipient updated.")
    elseif reason == "duplicate" then
        ns.Print("That recipient is already in your saved list.")
    elseif reason == "missing" then
        ns.Print("Select a saved recipient to edit first.")
    else
        ns.Print("Enter a character name, optionally Name-Realm.")
    end
end

local function AcquireRow(index)
    local row = rowPool[index]
    if row then
        return row
    end
    row = CreateFrame("Button", nil, content)
    row:SetSize(POPUP_WIDTH - 40, ROW_HEIGHT)
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.text:SetPoint("LEFT", row, "LEFT", 4, 0)
    row.text:SetJustifyH("LEFT")
    row.edit = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    row.edit:SetSize(36, ROW_HEIGHT)
    row.edit:SetPoint("RIGHT", row, "RIGHT", -2, 0)
    row.edit:SetText("Edit")
    row.edit:SetScript("OnClick", function()
        selectedSaved = row.entry and row.entry.savedIndex
        if selectedSaved and nameBox then
            nameBox:SetText(row.entry.address or "")
        end
    end)
    row:SetScript("OnClick", function()
        if row.entry and row.entry.address then
            FillRecipient(row.entry.address)
        end
    end)
    rowPool[index] = row
    return row
end

local function ShowRow(row, text, entry)
    row.entry = entry
    row.text:SetText(text)
    row.text:SetTextColor(1, 1, 1)
    if entry and entry.savedIndex then
        row.edit:Show()
    else
        row.edit:Hide()
    end
    if entry then
        row:Enable()
    end
end

local function HeaderRow(row, text)
    row.entry = nil
    row.text:SetText(text)
    row.text:SetTextColor(1, 0.82, 0)
    row.edit:Hide()
    row:Disable()
end

-- Rebuilds the visible list from current data.
function ns.RefreshRecipients()
    if not popup or not ns.db then return end

    local sources = ns.GatherSources(ns.db)
    local sections = ns.BuildRecipients(sources, {
        query = searchBox and searchBox:GetText() or "",
        currentKey = ns.CurrentCharacterKey(),
    })

    local rowIndex, y = 0, 0
    local function NextRow()
        rowIndex = rowIndex + 1
        if rowIndex > MAX_ROWS then return nil end
        local row = AcquireRow(rowIndex)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
        row:Show()
        y = y + ROW_HEIGHT
        return row
    end

    for _, section in ipairs(sections) do
        local header = NextRow()
        if header then HeaderRow(header, section.label) end
        if section.note and #section.entries == 0 then
            local note = NextRow()
            if note then HeaderRow(note, "   " .. section.note) end
        elseif #section.entries == 0 then
            local none = NextRow()
            if none then HeaderRow(none, "   (none)") end
        end
        for _, entry in ipairs(section.entries) do
            local row = NextRow()
            if row then
                local status = entry.online == false and " (offline)" or ""
                -- A missing realm is shown as unknown, never filled in (issue #6).
                local realmText = entry.realm and (" - " .. entry.realm) or " (realm not given)"
                ShowRow(row, "   " .. entry.name .. realmText .. status, entry)
            end
        end
    end

    for index = rowIndex + 1, #rowPool do
        rowPool[index]:Hide()
    end
    content:SetHeight(math.max(1, y))
end

local function EditorAction(action)
    if not ns.db then return end
    local text = nameBox and nameBox:GetText() or ""
    local ok, reason
    if action == "add" then
        ok, reason = ns.AddSaved(ns.db, text)
    elseif action == "save" then
        if selectedSaved then
            ok, reason = ns.RenameSaved(ns.db, selectedSaved, text)
        else
            ok, reason = ns.AddSaved(ns.db, text)
        end
    elseif action == "delete" then
        if selectedSaved then
            ok, reason = ns.RemoveSaved(ns.db, selectedSaved)
            if ok then
                selectedSaved = nil
                nameBox:SetText("")
                ns.Print("Saved recipient removed.")
                ns.RefreshRecipients()
                return
            end
        else
            reason = "missing"
        end
    elseif action == "clear" then
        selectedSaved = nil
        if nameBox then nameBox:SetText("") end
        return
    end
    ReportEditorResult(ok, reason)
    if ok then
        selectedSaved = nil
        if nameBox then nameBox:SetText("") end
    end
    ns.RefreshRecipients()
end

local function CreatePopup(anchor)
    popup = CreateFrame("Frame", "MailstromRecipients", anchor, "BackdropTemplate")
    popup:SetSize(POPUP_WIDTH, POPUP_HEIGHT)
    popup:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 6, 0)
    popup:SetFrameStrata(anchor:GetFrameStrata())
    popup:SetFrameLevel(anchor:GetFrameLevel() + 10)
    popup:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    popup:EnableMouse(true)

    local title = popup:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOP", popup, "TOP", 0, -10)
    title:SetText("Recipients")

    searchBox = CreateFrame("EditBox", "MailstromRecipientSearch", popup, "InputBoxTemplate")
    searchBox:SetSize(POPUP_WIDTH - 40, 20)
    searchBox:SetPoint("TOPLEFT", popup, "TOPLEFT", 16, -30)
    searchBox:SetAutoFocus(false)
    searchBox:SetScript("OnTextChanged", function() ns.RefreshRecipients() end)
    searchBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

    scrollFrame = CreateFrame("ScrollFrame", "MailstromRecipientScroll", popup, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", popup, "TOPLEFT", 12, -58)
    scrollFrame:SetPoint("BOTTOMRIGHT", popup, "BOTTOMRIGHT", -30, 92)
    content = CreateFrame("Frame", nil, scrollFrame)
    content:SetSize(POPUP_WIDTH - 40, 1)
    scrollFrame:SetScrollChild(content)

    statusText = popup:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    statusText:SetPoint("BOTTOMLEFT", popup, "BOTTOMLEFT", 14, 70)
    statusText:SetText("Click a name to fill To. Nothing is sent.")

    nameBox = CreateFrame("EditBox", "MailstromSavedName", popup, "InputBoxTemplate")
    nameBox:SetSize(POPUP_WIDTH - 40, 20)
    nameBox:SetPoint("BOTTOMLEFT", popup, "BOTTOMLEFT", 16, 42)
    nameBox:SetAutoFocus(false)
    nameBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

    local buttons = {
        { text = "Add", action = "add", x = 14 },
        { text = "Save", action = "save", x = 66 },
        { text = "Delete", action = "delete", x = 118 },
        { text = "Clear", action = "clear", x = 178 },
    }
    for _, spec in ipairs(buttons) do
        local button = CreateFrame("Button", nil, popup, "UIPanelButtonTemplate")
        button:SetSize(50, 22)
        button:SetPoint("BOTTOMLEFT", popup, "BOTTOMLEFT", spec.x, 12)
        button:SetText(spec.text)
        button:SetScript("OnClick", function() EditorAction(spec.action) end)
    end

    popup:Hide()
end

-- Shows or hides the popup beside the Mailstrom panel.
function ns.ToggleRecipients(anchor)
    if not popup then
        CreatePopup(anchor)
    end
    if popup:IsShown() then
        popup:Hide()
        return
    end
    ns.RequestGuildRoster()
    ns.RequestFriends()
    popup:Show()
    ns.RefreshRecipients()
end

function ns.HideRecipients()
    if popup and popup:IsShown() then
        popup:Hide()
    end
end

-- Roster and friends events refresh the list while it is open.
function ns.OnRosterChanged()
    if popup and popup:IsShown() then
        ns.RefreshRecipients()
    end
end
