--!strict
-- Chequeo de tipos estricto con luau-lsp (mismo comando en local y en CI).
local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")

-- Debe coincidir con la versión de luau-lsp fijada en rokit.toml.
local TYPES_URL =
	"https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/1.70.1/scripts/globalTypes.d.luau"
local TYPES_FILE = "globalTypes.d.luau"

local function run(program: string, args: { string })
	local result = process.exec(program, args, { stdio = "forward" })
	if not result.ok then
		process.exit(result.code)
	end
end

if not fs.isFile(TYPES_FILE) then
	local response = net.request(TYPES_URL)
	assert(response.ok, "could not download Roblox global types")
	fs.writeFile(TYPES_FILE, response.body)
end

run("rojo", { "sourcemap", "default.project.json", "-o", "sourcemap.json" })
run("luau-lsp", {
	"analyze",
	"--sourcemap=sourcemap.json",
	"--definitions=@roblox=" .. TYPES_FILE,
	"--ignore=**/_Index/**",
	"src",
})
