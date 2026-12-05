-- Test runner. Run from the repository root:  lua5.1 tests/run.lua
-- By Aethelstan Eluneweald of The Iceni
local H = dofile("tests/harness.lua")

local suites = {
    "tests/test_classification.lua",
    "tests/test_selection.lua",
    "tests/test_attach.lua",
    "tests/test_subject.lua",
    "tests/test_address_book.lua",
    "tests/test_static.lua",
}
for _, suite in ipairs(suites) do
    dofile(suite)(H)
end

local passed, failed = 0, 0
for _, test in ipairs(H.tests) do
    local ok, err = pcall(test.fn)
    if ok then
        passed = passed + 1
        print("PASS  " .. test.name)
    else
        failed = failed + 1
        print("FAIL  " .. test.name .. "\n      " .. tostring(err))
    end
end

print(string.format("\n%d passed, %d failed", passed, failed))
os.exit(failed == 0 and 0 or 1)
