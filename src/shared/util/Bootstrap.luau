--!strict
-- Arranque en dos fases y en orden explícito: todos los init, después todos los start.

export type Module = {
	name: string,
	-- init: preparar estado y conexiones. Solo la carga de assets puede esperar.
	init: (() -> ())?,
	-- start: lógica que puede depender de otros módulos ya inicializados.
	start: (() -> ())?,
}

export type Report = (message: string) -> ()

local Bootstrap = {}

local function runPhase(modules: { Module }, phase: "init" | "start", report: Report): boolean
	local succeeded = true
	for _, module in modules do
		local callback = if phase == "init" then module.init else module.start
		if callback then
			local ok, problem = pcall(callback)
			if not ok then
				succeeded = false
				report(`[Boot] {module.name}.{phase} failed: {problem}`)
			end
		end
	end
	return succeeded
end

function Bootstrap.run(modules: { Module }, report: Report): boolean
	local initialized = runPhase(modules, "init", report)
	local started = runPhase(modules, "start", report)
	return initialized and started
end

return Bootstrap
