-- Mailstrom: subject-line autofill.
-- By Aethelstan Eluneweald of The Iceni
--
-- Rules (design FR-16 to FR-20):
--   * Only after a confirmed successful attachment.
--   * Only when the subject box is empty or whitespace-only.
--   * Never overwrites or appends to a subject the player has entered.
local _, ns = ...

-- Herbs is an already-plural noun; other categories read as "<Label> materials".
local SUBJECT_OVERRIDES = {
    herbs = "Herbs",
}

-- Returns the generated subject for a category key, or nil for an unknown key.
function ns.SubjectFor(key)
    if SUBJECT_OVERRIDES[key] then
        return SUBJECT_OVERRIDES[key]
    end
    local label = ns.LabelFor(key)
    if not label then
        return nil
    end
    return label .. " materials"
end

-- True when autofill is allowed: something was confirmed attached and the subject is blank.
function ns.ShouldAutofill(currentText, confirmedCount)
    if not confirmedCount or confirmedCount <= 0 then
        return false
    end
    if currentText == nil then
        return true
    end
    return currentText:match("^%s*$") ~= nil
end

-- Called by the attachment engine after a confirmed result.
function ns.OnAttachConfirmed(key, confirmedCount)
    local box = SendMailSubjectEditBox
    if not box then
        return
    end
    if not ns.ShouldAutofill(box:GetText(), confirmedCount) then
        return
    end
    local subject = ns.SubjectFor(key)
    if subject then
        box:SetText(subject)
    end
end
