-- Subject autofill tests (pure rules plus wiring through the confirmed-result hook).
-- By Aethelstan Eluneweald of The Iceni
return function(H)
    local ns = H.loadAddon({ "Core.lua", "Classification.lua", "Subject.lua" })

    H.add("generated subjects follow the design examples", function()
        H.eq(ns.SubjectFor("cloth"), "Cloth materials")
        H.eq(ns.SubjectFor("herbs"), "Herbs")
        H.eq(ns.SubjectFor("ore"), "Ore materials")
        H.eq(ns.SubjectFor("gems"), "Gems materials")
        H.eq(ns.SubjectFor("unknown"), nil)
    end)

    H.add("blank or whitespace subject autofills after a confirmed attachment", function()
        H.eq(ns.ShouldAutofill("", 2), true, "empty")
        H.eq(ns.ShouldAutofill("   ", 1), true, "whitespace only")
        H.eq(ns.ShouldAutofill(nil, 1), true, "nil treated as blank")
    end)

    H.add("a manually entered subject is never overwritten", function()
        H.eq(ns.ShouldAutofill("Birthday present", 3), false)
        H.eq(ns.ShouldAutofill(" Herbs for Bob ", 3), false, "text with padding is still player text")
    end)

    H.add("no confirmed attachment never changes the subject", function()
        H.eq(ns.ShouldAutofill("", 0), false)
        H.eq(ns.ShouldAutofill("", nil), false)
    end)

    H.add("subject box is set once, then preserved across categories", function()
        local box = { text = "" }
        function box:GetText() return self.text end
        function box:SetText(value) self.text = value end
        _G.SendMailSubjectEditBox = box

        ns.OnAttachConfirmed("cloth", 2)
        H.eq(box.text, "Cloth materials", "first confirmed attachment fills blank subject")

        ns.OnAttachConfirmed("herbs", 1)
        H.eq(box.text, "Cloth materials", "a different category keeps the generated subject")

        box.text = ""
        ns.OnAttachConfirmed("herbs", 1)
        H.eq(box.text, "Herbs", "a deliberately cleared subject can autofill again")

        box.text = "Mine"
        ns.OnAttachConfirmed("cloth", 4)
        H.eq(box.text, "Mine", "manual subject untouched")

        _G.SendMailSubjectEditBox = nil
    end)

    H.add("no subject box is handled without error", function()
        _G.SendMailSubjectEditBox = nil
        ns.OnAttachConfirmed("cloth", 1)
    end)
end
