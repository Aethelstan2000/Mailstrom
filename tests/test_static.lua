-- Static checks: every TOC file parses, and no source sends mail or changes money/COD.
-- By Aethelstan Eluneweald of The Iceni
return function(H)
    -- Lua files listed in the TOC, in load order.
    local function TocFiles()
        local files = {}
        local handle = assert(io.open("Mailstrom.toc", "r"))
        for line in handle:lines() do
            local trimmed = line:match("^%s*(.-)%s*$")
            if trimmed ~= "" and not trimmed:match("^#") then
                files[#files + 1] = trimmed
            end
        end
        handle:close()
        return files
    end

    -- Patterns that must never appear in addon code: sending mail, money or COD fields.
    local FORBIDDEN = {
        "SendMail%(",
        "SendMailMailButton",
        "SendMailCODButton",
        "SendMailMoneyButton",
        "SendMailMoney",
        "SetSendMailMoney",
        "SetSendMailCOD",
        "ClickSendMailItemButton",
    }

    local function ReadFile(path)
        local handle = assert(io.open(path, "r"))
        local text = handle:read("*a")
        handle:close()
        return text
    end

    H.add("every TOC file exists and compiles", function()
        local files = TocFiles()
        H.truthy(#files > 0, "TOC lists files")
        for _, file in ipairs(files) do
            local chunk, err = loadfile(file)
            H.truthy(chunk, "syntax error: " .. tostring(err))
        end
    end)

    H.add("no source sends mail or touches money/COD fields", function()
        for _, file in ipairs(TocFiles()) do
            local text = ReadFile(file)
            for _, pattern in ipairs(FORBIDDEN) do
                H.truthy(not text:find(pattern), file .. " must not match " .. pattern)
            end
        end
    end)

    H.add("TOC targets Forever interface 16001 and version 0.2.0", function()
        local text = ReadFile("Mailstrom.toc")
        H.truthy(text:find("## Interface: 16001", 1, true), "interface")
        H.truthy(text:find("## Version: 0.2.0", 1, true), "version")
        H.truthy(text:find("## Author: Aethelstan Eluneweald of The Iceni", 1, true), "author")
    end)
end
