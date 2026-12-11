--!strict
-- Corre todos los *.spec.luau de esta carpeta: `lune run tests/run`.
local fs = require("@lune/fs")
local process = require("@lune/process")

local SPEC_SUFFIX = ".spec.luau"

local function specNames(): { string }
	local names = {}
	for _, file in fs.readDir("tests") do
		if string.sub(file, -#SPEC_SUFFIX) == SPEC_SUFFIX then
			table.insert(names, string.sub(file, 1, -#".luau" - 1))
		end
	end
	table.sort(names)
	return names
end

local passed, failed = 0, 0
for _, specName in specNames() do
	local suite = (require :: any)("./" .. specName) :: { [string]: () -> () }
	local cases = {}
	for caseName in suite do
		table.insert(cases, caseName)
	end
	table.sort(cases)
	for _, caseName in cases do
		local ok, problem = pcall(suite[caseName])
		if ok then
			passed += 1
		else
			failed += 1
			print(`FAIL {specName} > {caseName}\n     {problem}`)
		end
	end
end

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 and passed > 0 then 0 else 1)
