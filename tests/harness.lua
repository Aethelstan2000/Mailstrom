-- Minimal test harness for Mailstrom (Lua 5.1, no dependencies).
-- By Aethelstan Eluneweald of The Iceni
local H = { tests = {} }

function H.add(name, fn)
    H.tests[#H.tests + 1] = { name = name, fn = fn }
end

function H.eq(actual, expected, label)
    if actual ~= expected then
        error((label or "value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
    end
end

function H.truthy(value, label)
    if not value then
        error((label or "value") .. ": expected truthy", 2)
    end
end

-- Loads the named addon files in TOC order with a fresh private namespace.
-- Paths are relative to the repository root.
function H.loadAddon(files)
    local ns = {}
    for _, file in ipairs(files) do
        local chunk, err = loadfile(file)
        if not chunk then
            error(err, 2)
        end
        chunk("Mailstrom", ns)
    end
    return ns
end

return H
