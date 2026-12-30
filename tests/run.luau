--!nonstrict

local process = require("@lune/process")

local passed = 0
local failed = 0

local function test(name, fn)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("[pass] " .. name)
	else
		failed += 1
		print("[fail] " .. name .. ": " .. tostring(err))
	end
end

require("./pure.spec")(test)
require("./invariants.spec")(test)

print(string.format("\nTotal: %d passed, %d failed", passed, failed))
if failed > 0 then
	process.exit(1)
end
